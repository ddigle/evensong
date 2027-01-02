class_name GameWorld
extends Node2D
## Root of scenes/world.tscn: the surface world of one seed and what stands on it.
##   Ground        GroundView (chunked dual grid floor)
##   Entities      y-sorted by feet: the Altar (created by generate()), the gatherables and drops
##                 (ItemView, M2b) and the characters that scenes add (main.tscn adds the players)
##   Lighting      evening darkness + the altar light (F4 toggles, --no-evening starts off)
##   DebugOverlay  F3
##   FreeCamera    map viewer camera; removed when `free_camera` is off (main.tscn uses PlayerCamera)
##
## is_in_safe_zone() is the one safe-zone rule (light/safe_zone.gd); the altar light textures are
## built from the same SafeZone.
##
## M3a, maps: one GameWorld per map (`map_id`, Config.MAP_SURFACE / MAP_DUNGEON). main.tscn's World is
## the surface; offline, Main adds a second instance of world.tscn for the dungeon and shows one at a
## time (a hidden world's darkness and lights do not apply). A dungeon world generates with
## DungeonGen, draws its walls with a CaveView (Cave, in place of Ground, which stays empty), is dark
## (Config.DUNGEON_DARK_COLOR) and has no altar. Both draw their other placeables with a FixtureView
## (entrance, exit stairs, shrine, torches; ground decals in Decals, between the ground and the
## entities) and their gatherables and drops with an ItemView.
## M5a: the fields (watered soil right above the ground, crops among the entities) with a FieldView (Fields).
## M5b: purification's effects with a PurifyView (Purify, above the decals); the altar follows its footprint in the
## world: an edit that picks it up or puts it down (WorldData.refresh_altar_rect) moves the safe zone, the altar's node and
## its light here (_altar_moved) and says so (altar_moved).
## M12a: the world's altar tier (WorldProgress on the data) sets the safe zone's radius and the altar's picture (candA at tier 1); a raise
## (altar_tier_changed) rebuilds both and the light like a move does, and says so (tier_changed). 2-3 (● R79): the moment a player raises it
## also shows (show_altar_raise: a ring of light to the new light's edge, world/altar_raise.gd; altar_raised tells Main's HUD).
## M7b: built pieces (walls, doors, floor pieces: the WALL layer's built kinds; M7-rf: floor pieces are the FLOOR_PIECE
## layer, under the walls) with a BuildView (Builds, right above the
## decals, below the entities, on both maps; a dungeon's own walls stay the CaveView's). Trees, stumps and lantern posts
## are placeables the FixtureView draws. `revision` counts the edits applied (the build ghost works its answer out again
## only when it moves or the world changed).

signal generated
## M5b: the altar was picked up or put down (its footprint changed through world edits).
signal altar_moved
## M12a: the world's altar went up a tier (altar_tier_changed): a wider light and safe zone, the tier's picture.
signal tier_changed
## 2-3: a player raised the altar just now to tier `tier` (here or in the session), `cleansed` tiles going clean with it (-1: not known here).
signal altar_raised(tier: int, cleansed: int)
## The rock was struck near a room in it (BuriedRoom), whose middle is `at` (px).
signal wall_rang(at: Vector2)

## Generate in _ready from the --seed flag (Config.DEFAULT_SEED without it). Tests turn this off
## and call generate() themselves.
@export var auto_generate: bool = true
## Keep the free camera (world.tscn on its own). main.tscn turns it off.
@export var free_camera: bool = true
## M3a: which map this world shows and generates (Config.MAP_SURFACE or MAP_DUNGEON).
@export var map_id: int = Config.MAP_SURFACE

## R112: by which numbers a dungeon made here is laid out: its surface's (Main.add_dungeon).
var dungeons: DungeonSet = DungeonSet.OLD

## A dungeon's flat picture is not made while it is loaded hidden, but a little at a time (Main._draw_caves) or, what is left, as it is shown.
## Main.add_dungeon sets it, alone; in a session it is made at once.
var cave_later: bool = false

var data: WorldData
var safe_zone: SafeZone
var altar: Altar
## M5-fix: the footprint the altar last stood on (it stays while the altar is carried; empty when this world never had
## one, e.g. a joiner's world received while it was carried). The set-downs' last fallback (AltarMove.set_down_fallback)
## and where a client playing on after losing the host puts it back (Main.restore_altar).
var last_altar_rect: Rect2i = Rect2i()
## Gatherables and drops (M2b, world/item_view.gd).
var items: ItemView
## M3a: the dungeon's walls (null on the surface), the placeables other than the altar, ground decals.
var cave: CaveView
var fixtures: FixtureView
var lava_view: LavaView  # the third dungeon's only
var decals: Node2D
## M5a: the fields (watered soil over the ground, crops among the entities; world/field_view.gd).
var fields: FieldView
## 2-2b: small ground decor (world/decor_view.gd), right above the fields (decor is on grass, fields on soil).
var decor: DecorView
## 2-2c (● R68): the start village (world/village_view.gd), above the fields and below the ground decor.
var village: VillageView
## R93: the oak village's painted floor, and the list of the solid models.
var village_floor: VillageFloor
var solids: SolidStage
## M5b: purification's effects (world/purify_view.gd), above the decals, below the entities.
var purify_view: PurifyView
## R89: ice, burnt ground and sensed ore (world/dust_view.gd), beside it.
var dust_view: DustView
## M7b: the built pieces (world/build_view.gd), above the decals, below the purification view and the entities.
var builds: BuildView
## M11b: the rare zone's picture (show_rare_zone, once the herd has placed it).
var rare_view: RareZoneView
var zone_stands: bool = false
## A rare creature's tracks this morning (show_tracks), beside it.
var tracks: TracksView
## 2-3: the last raise being shown (null or freed: none).
var raise_view: AltarRaise
## M7b: edits applied since this world was loaded. M7c: chest slot edits applied (an open chest panel redraws on them).
var revision: int = 0
var chest_edits: int = 0
## M8b: shop stock edits applied (an open shop panel redraws on them).
var shop_edits: int = 0
## Something that lay on the ground was laid elsewhere (Village.raise_edits, the one thing that does) and has not been told of (Main._note_moved).
var drops_moved: bool = false
var generation_ms: float = 0.0
var view_ms: float = 0.0

@onready var ground: GroundView = $Ground
@onready var entities: Node2D = $Entities
@onready var lighting: Lighting = $Lighting
@onready var overlay: DebugOverlay = $DebugOverlay
@onready var camera: FreeCamera = $FreeCamera


func _ready() -> void:
	if not free_camera:
		remove_child(camera)
		camera.free()
		camera = null
	if auto_generate:
		generate(CliOptions.current().world_seed)
		overlay.visible = CliOptions.current().overlay
		lighting.set_evening(not CliOptions.current().no_evening)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and cave != null:
		cave.draw_all()


## Generates this world's map from `world_seed` (`size` = the surface's; the dungeons have their own, `dungeons`').
func generate(world_seed: int, size: Vector2i = Config.MAP_SIZE) -> void:
	var t0: int = Time.get_ticks_usec()
	var generated_data: WorldData = DungeonGen.fresh(world_seed, dungeons.sizes[map_id], map_id) if map_id != Config.MAP_SURFACE \
		else SurfaceGen.generate(world_seed, size, Village.new_kind)  # 2-2c (● R68, R92): a new world starts in a village
	generation_ms = (Time.get_ticks_usec() - t0) / 1000.0
	Opening.at("made", map_id)
	load_data(generated_data)


## Shows `p_data` (generated here, or a late joiner's world received from the host): draws the
## ground, places the altar and its light, resets the free camera and the overlay.
func load_data(p_data: WorldData) -> void:
	data = p_data
	map_id = data.map_id
	var t1: int = Time.get_ticks_usec()
	if map_id != Config.MAP_SURFACE:
		if cave == null:
			cave = CaveView.new()
			cave.name = &"Cave"
			add_child(cave)
			move_child(cave, ground.get_index() + 1)
		if cave_later and not visible:
			cave.begin(data)
		else:
			cave.setup(data)
		lighting.set_dark_color(Config.DUNGEON2_DARK_COLOR if Config.look_of(map_id) == Config.MAP_DUNGEON2 else Config.DUNGEON_DARK_COLOR)
	else:
		ground.setup(data)
	view_ms = (Time.get_ticks_usec() - t1) / 1000.0
	Opening.at("laid out flat", map_id)
	safe_zone = SafeZone.for_world(data)
	last_altar_rect = data.altar_rect  # M5-fix (empty when it is carried in the world received)
	if items == null:
		items = ItemView.new(entities)
	if decals == null:
		decals = Node2D.new()
		decals.name = &"Decals"
		add_child(decals)
		move_child(decals, entities.get_index())
	if fields == null:
		fields = FieldView.new()
		fields.name = &"Fields"
		add_child(fields)
		move_child(fields, decals.get_index())  # right above the ground, below the decals and the entities
	fields.setup(data, ground, entities)
	if decor == null:
		decor = DecorView.new()
		decor.name = &"Decor"
		add_child(decor)
		move_child(decor, fields.get_index() + 1)  # above the fields, below the decals
	if village == null:
		village = VillageView.new()
		village.name = &"Village"
		add_child(village)
		move_child(village, fields.get_index() + 1)  # above the fields, below the ground decor
	if builds == null:
		builds = BuildView.new()
		add_child(builds)
		move_child(builds, decals.get_index() + 1)  # above the decals (entrance debris), below the entities
	builds.setup(data)
	if solids == null:
		solids = SolidStage.new()
		village_floor = VillageFloor.new()
		add_child(village_floor)
		move_child(village_floor, ground.get_index() + 1)
	village_floor.setup(data, ground)
	village.setup(data, entities, lighting.torches, solids, village_floor)
	Opening.at("fields, builds, village", map_id)
	_place_altar()
	decor.setup(data)
	Opening.at("decor", map_id)
	if purify_view == null:
		purify_view = PurifyView.new()
		add_child(purify_view)
		move_child(purify_view, entities.get_index())  # above the decals, below the entities
	purify_view.clear()
	if dust_view == null:
		dust_view = DustView.new()
		add_child(dust_view)
		move_child(dust_view, purify_view.get_index())  # above the decals, below its embers
	dust_view.setup(data, village, purify_view)
	if fixtures == null:
		fixtures = FixtureView.new()
		fixtures.name = &"Fixtures"
		add_child(fixtures)
	fixtures.setup(data, entities, decals, lighting.torches, solids)
	if lava_view == null and map_id == Config.MAP_DUNGEON3:
		lava_view = LavaView.new()
		decals.add_child(lava_view)
	if lava_view != null:
		lava_view.setup(data)
	items.setup(data)  # after the fixtures, as apply_edit adds them: at the same y (logs on a stump's tile) the drop lies in front
	lighting.setup(safe_zone, lighting.evening_on)
	Opening.at("fixtures, items, light", map_id)
	if camera != null:
		camera.bounds = map_rect_px()
		camera.position = camera.clamp_to_bounds(data.altar_center_px())
		camera.reset_smoothing()
	overlay.setup(data)
	if rare_view != null:
		rare_view.setup(data)  # M11b
	generated.emit()
	Opening.at("told to who listens", map_id)


## M11b: shows this map's rare zone (data.rare_zone; the herd places it when the world starts): above the fields, below the decals.
func show_rare_zone() -> void:
	if rare_view == null:
		rare_view = RareZoneView.new()
		add_child(rare_view)
		move_child(rare_view, decals.get_index())
	rare_view.setup(data)
	rare_view.stand(entities if zone_stands else null)


## View only: whether the stones round it stand among what stands here (View3D), now and once there is one.
func stand_zone(on: bool) -> void:
	zone_stands = on
	if rare_view != null:
		rare_view.stand(entities if on else null)


## A rare creature's tracks (RareTracks): above the fields, below the decals.
func show_tracks(kind: StringName, prints: Array[RareTracks.Print], plain: float) -> void:
	if tracks == null:
		if prints.is_empty():
			return
		tracks = TracksView.new()
		add_child(tracks)
		move_child(tracks, decals.get_index())
	tracks.show_prints(kind, prints, plain)


func _place_altar() -> void:
	if altar != null:
		entities.remove_child(altar)
		altar.free()
		altar = null
	if not data.altar_rect.has_area():
		return
	altar = Altar.new()
	altar.name = &"Altar"
	altar.setup(data.altar_rect, Village.origin_of(data) if Village.present(data) else Altar.NO_VILLAGE, Village.kind_of(data),  # polish 3: its halo there
		solids)
	altar.set_tier(WorldProgress.tier_of(data))  # M12a: candA at tier 1
	entities.add_child(altar)
	entities.move_child(altar, 0)


## M5b: the altar left its place or came down on a new one (WorldData.altar_rect changed through edits): the safe zone,
## the altar's node and its light (on as the evening is), the debug lines follow; `altar_moved` tells the rest (Main:
## the arena, the dummies).
func _altar_moved() -> void:
	safe_zone = SafeZone.for_world(data)
	_place_altar()
	lighting.altar_light.setup(safe_zone)
	lighting.altar_light.set_lit(lighting.evening_on)
	overlay.queue_redraw()
	altar_moved.emit()


## M12a: the world's altar went up a tier (WorldProgress.raise_altar, the relic bench's upgrade): the safe zone's radius, the altar's
## picture and its light follow as after a move (the rules that cache the zone, the arena and the herd, see the tier themselves).
func altar_tier_changed() -> void:
	safe_zone = SafeZone.for_world(data)
	_place_altar()
	lighting.altar_light.setup(safe_zone)
	lighting.altar_light.set_lit(lighting.evening_on)
	overlay.queue_redraw()
	if fixtures != null:
		fixtures.refresh_entrance2()  # 2-3 (● R75): its seal breaks at the altar's tier 1 (the third's: Config.ENTRANCE3_TIER)
	tier_changed.emit()


## 2-3 (● R79, view only): the altar was raised just now (call after altar_tier_changed and the cleanse's edits; never for a load or a test
## flag): the ring of light and, at tier 2, the flare over the altar; the cleansed tiles' flashes wait for the ring.
func show_altar_raise() -> void:
	var tier: int = WorldProgress.tier_of(data)
	var cleansed: int = 0  # as the screen shows it: a client has the edits, not the craft
	if data.altar_rect.has_area():
		if raise_view != null and is_instance_valid(raise_view):
			raise_view.free()
		raise_view = AltarRaise.new(data.altar_center_px(), safe_zone.radius, tier >= 2)
		raise_view.light = lighting.altar_light
		raise_view.halo_shift = func() -> Vector2: return altar.halo_shift() if altar != null else Vector2.ZERO
		raise_view.from_radius = Config.ALTAR_TIER_RADIUS_TILES[maxi(tier - 1, 0)] * Config.TILE
		add_child(raise_view)
		move_child(raise_view, entities.get_index())  # on the ground, below the characters
		raise_view.stand(entities)
		raise_view.advance(0)
		if purify_view != null:
			cleansed = purify_view.wait_for(raise_view.arrives, AltarRaise.FRESH_TICKS)
	altar_raised.emit(tier, cleansed)


## R79 (view only): the moment show_altar_raise began waits `ticks` (Main's camera goes over to the altar first): the old picture and light till then.
func hold_altar_raise(ticks: int) -> void:
	if raise_view == null or not is_instance_valid(raise_view) or ticks <= 0:
		return
	altar.set_tier(WorldProgress.tier_of(data) - 1)
	raise_view.hold(ticks, _show_altar_tier)
	if purify_view != null:
		purify_view.wait_more(ticks)


## The wait is over: the altar that stands now (the node may be another one, or none: lifted meanwhile) shows the world's tier.
func _show_altar_tier() -> void:
	if altar != null:
		altar.set_tier(WorldProgress.tier_of(data))


## THE safe-zone rule for game logic (the light shows the same zone).
func is_in_safe_zone(pos: Vector2) -> bool:
	return safe_zone != null and safe_zone.is_in_safe_zone(pos)


## M3a: where a player arrives on this map from the other one (feet, px): south of the dungeon's exit
## stairs, or south of the surface's entrance. 2-3: `from`: the map they come from (each dungeon: its own entrance).
func arrival_point(from: int = Config.MAP_DUNGEON) -> Vector2:
	if map_id != Config.MAP_SURFACE:
		return DungeonGen.arrival_point(data)
	var way: Rect2i = SurfaceGen.way_to(data, from)
	return DungeonGen.arrival_below(way if way.has_area() else SurfaceGen.entrance_rect(data))


## Feet position of spawn slot i (Config.SPAWN_SLOTS around the altar; 2-2c: the village's own on its plaza, Village.slot_offsets).
func spawn_point(slot: int) -> Vector2:
	var slots: Array[Vector2i] = Village.slot_offsets(data, data.altar_rect)
	return data.altar_center_px() + Vector2(slots[slot % slots.size()])


## Sets the floor terrain at vertex v; returns the redrawn display cells (see GroundView).
func set_terrain(v: Vector2i, terrain: int) -> Array[Vector2i]:
	return ground.set_terrain(v, terrain)


## Applies a world edit the host has checked (net/edit_log.gd) and redraws what it touches. The host
## and every client apply edits through here, so the same log gives the same world. False when the
## edit does not fit the data.
func apply_edit(edit: EditLog.WorldEdit) -> bool:
	var altar_before: Rect2i = data.altar_rect
	# 2-1a (Feel): a dungeon wall that takes a swing (its hits go up, or it breaks) shows a chip, on every player's screen (not a
	# built piece taken down or a door opening).
	var mined: bool = edit.kind == EditLog.Kind.CELL and edit.layer == WorldData.Layer.WALL and Walls.is_natural(data, edit.cell)
	var hits_before: int = Walls.hits_at(data, edit.cell) if mined else 0
	var was: int = 0  # 2-3 (Sfx): the cell before (a layer that is none is refused below)
	if edit.kind == EditLog.Kind.CELL and edit.layer >= 0 and edit.layer < data.layers.size():
		was = data.get_value(edit.layer, edit.cell)
	elif edit.kind == EditLog.Kind.DROP_PUT and data.drops.has(edit.drop_id):
		was = 1
		drops_moved = drops_moved or edit.drop.pos != data.drops[edit.drop_id].pos
	Takes3D.edited(self, edit)
	if not EditLog.apply_to_data(data, edit):
		return false
	if mined and (not Walls.is_wall(data, edit.cell) or Walls.hits_at(data, edit.cell) > hits_before):
		Feel.chip(self, edit.cell, false)
	Sfx.edited(self, edit, was)  # 2-3: doors, building, trees, ore, fields
	Debris3D.edited(self, edit, was)
	BuriedRoom.edited(self, edit, was)
	revision += 1
	if data.altar_rect != altar_before:
		# M5-fix: where it stood (picked up: the place it left; put down: the new one).
		last_altar_rect = data.altar_rect if data.altar_rect.has_area() else altar_before
		_altar_moved()  # M5b: picked up (no altar now) or put down (a whole footprint again)
	match edit.kind:
		EditLog.Kind.DROP_PUT, EditLog.Kind.DROP_REMOVE:
			items.update_drop(edit.drop_id)
			fixtures.update_drop(edit.drop_id)
		EditLog.Kind.CHEST:
			chest_edits += 1  # M7c: a chest's slot (nothing drawn in the world; an open chest panel reads WorldData.chests)
		EditLog.Kind.SHOP:
			shop_edits += 1  # M8b: the shop's stock (nothing drawn in the world; an open shop panel reads WorldData.shop)
		_:
			if edit.layer == WorldData.Layer.FLOOR:
				if cave == null:
					ground.redraw_vertex(edit.cell)
					fields.update_floor(edit.cell)  # M5a: wet tiles take their quadrants from the redrawn cells
					decor.update_around(edit.cell)
					village.update_around(edit.cell)  # R92
			elif edit.layer == WorldData.Layer.CORRUPTION:
				if cave != null:
					cave.redraw_patch(edit.cell)  # 2-3: the second dungeon's corrupted floor (the surface's ash is its FLOOR)
			elif edit.layer == WorldData.Layer.VEGETATION:
				items.update_cell(edit.cell)
				fields.update_cell(edit.cell)  # M5a: crops and wet soil
				decor.update_cell(edit.cell)
				village.update_cell(edit.cell)
			elif edit.layer == WorldData.Layer.WALL or edit.layer == WorldData.Layer.ORE:
				# loop 12-23: most mining edits only count a hit up (or empty an ore): the tiles, the floor patches and the decor look at the
				# kind of a wall alone, so they stay.
				var same_kind: bool = edit.layer == WorldData.Layer.ORE or (was & Walls.KIND_MASK) == (edit.value & Walls.KIND_MASK)
				if cave != null:
					cave.redraw_wall(edit.cell, same_kind)
				if edit.layer == WorldData.Layer.WALL:
					builds.update_cell(edit.cell)  # M7b: built walls, doors, floor pieces
					if not same_kind:
						decor.update_cell(edit.cell)
						village.update_cell(edit.cell)
			elif edit.layer == WorldData.Layer.PLACEABLE:
				if cave != null:
					cave.redraw_placeable(edit.cell)  # the decor in the walls' faces keeps clear of torches
				fixtures.update_cell(edit.cell)
				dust_view.update_cell(edit.cell, was)
				if lava_view != null:
					lava_view.update_cell(edit.cell)
				items.update_bag_cell(edit.cell)
				decor.update_cell(edit.cell)
				village.update_cell(edit.cell)  # R92: a plot of the oak village that stands now
			elif edit.layer == WorldData.Layer.FLOOR_PIECE:
				builds.update_cell(edit.cell)  # M7-rf: a floor piece laid or taken up (under a wall or not)
				decor.update_cell(edit.cell)
				village.update_cell(edit.cell)
	return true


## Perf [6]: a list of edits (one strike's, Mining.strike) through apply_edit in their order, the cave redrawn once for all of them
## (CaveView.begin_batch): the data, the chips, the sounds and the other views as one by one.
func apply_edits(edits: Array[EditLog.WorldEdit]) -> void:
	if cave != null:
		cave.begin_batch()
	for e: EditLog.WorldEdit in edits:
		apply_edit(e)
	if cave != null:
		cave.end_batch()


## M3b: md5 of what this map draws (the surface's ground, the dungeon's cave walls and overlays).
func view_hash() -> String:
	return cave.view_hash() if cave != null and map_id != Config.MAP_SURFACE else ground.view_hash()


## M3b: this map's drawing against its data (GroundView.verify / CaveView.verify).
func view_check() -> Dictionary[String, int]:
	return cave.verify() if cave != null and map_id != Config.MAP_SURFACE else ground.verify()


func map_rect_px() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(data.size * Config.TILE))
