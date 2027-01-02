class_name Smoke
extends RefCounted
## Smoke checks for --smoke (also in the exported exe): the engine version, the display settings
## that reached the root window, the input map, the committed surface TileSet, and one generated
## world drawn with the ground view (corners, fallbacks, soil/ash, its hash = SurfaceGen.GOLDEN_HASH,
## the x86_64 result), the character art and rig tables, the body action sheets, item icons and M2a
## input actions, the safe-zone light texture against the rule, the flame mask, and the run scene.
## M3a: the surface world's dungeon entrance, the committed dungeon TileSet, the seed-1 dungeon (its
## hash = DungeonGen.GOLDEN_HASH, exit stairs, arrival point, shrine) drawn with the cave view.
## M3b: the dungeons of seeds 1..8 (DungeonGen.SEEDS_GOLDEN, printed as dungeon_seeds= for comparing
## another machine), wire v4 (a state with its map, a request aimed on a map, an edit naming its map,
## the map entry) and a mined dungeon (cracks, a break, a torch, a drop) through the map snapshot path
## into a cave view that draws it exactly.
## M6a: the recipes (six: three potions x two grades, who may brew them), a craft, the alchemy table art and
## its placement, a drink, a poison tick to down, a thrown poison potion that splashes a heretic. Printed as
## potions=<recipes>/<splash heretics>.
## M6b: wire v6: a THROW and a CRAFT on frames, a state with its effects block, a host arena's thrown potion as
## its thrown / broke events flown by a client's NetCombat on the host's points, the heretic's poison flag drawn
## on the client. Printed as potion_wire=<a state with effects>B/<a throw's two events>B.
## M5a: the seed items, the crops sheet and the watered soil art, and a crop on the seed-1 world's first lit soil tile:
## planted by the herbalist, kept wet, ripe after four stages at the herbalist's speed, harvested for FINE herbs and a
## seed. Printed as farm=<ticks to ripe>/<herbs>.
## M5b: holy water and the ash smear art; on the seed-1 world a finished channel at the first corrupted tile purifies
## its disc (the tiles turn to grass, no soil next to ash, the corruption count and the spawn tiles shrink), holy water
## purifies its 3x3; the altar picked up (no altar, no safe zone) and put down elsewhere (the light, the spawn slots and
## the reserved spots follow). Printed as purify=<channel tiles>+<holy water tiles>/<spawn tiles after> altar=<x>,<y>.
## M5c: wire v7: the CHANNEL, ALTAR_LIFT and ALTAR_PLACE requests on frames, a state with the channel and the carried altar,
## and a farm's growth on a host world reaching a client world as encoded edits (the same world). Printed as
## fields_wire=<a channelling carrier's state>B/<a crop's stage edit>B.
## M8a: money (the item, its kind and stack) and the merchant: on the seed-1 world he comes down beside the altar (the preferred
## tile, blocking, the panel's eleven offers), a healing potion bought and a stone sold back, no recipe that makes a thing worth
## more to him than its inputs. Printed as shop=<x>,<y>/<offers>/<money left>.
## M8b: wire v10: BUY and SELL on frames, a host world with the merchant and a holy water sold reaching a client as its snapshot
## (the same hash: the stock is part of it) and the next buy's shop stock edit after it. Printed as shop_wire=<a BUY on a
## frame>B/<a SELL on a frame>B/<a shop stock edit>B/<that world's packed snapshot>B.
## R130: the river village and the wide dungeons under it (their hashes), and a step to each side as the turned look has it. Printed as new_map=<its hash>.
## The pictures the public repository does not have (HeldArt): each that is there can be read. Printed as art=<town><belfry><deep><title>/<sheets>.
## Any mismatch -> exit code 1.
##
## Output: "EVENSONG_SMOKE ok key=value ..." or "EVENSONG_SMOKE FAIL <n> failure(s): a; b; ...".

const EXPECTED_VERSION: Vector3i = Vector3i(4, 7, 2)
const EXPECTED_SOURCES: int = 1        # perf [1]: one packed atlas
const EXPECTED_TILES: int = 56
const EXPECTED_EXACT_KEYS: int = 31    # 16 grass/soil + 16 grass/ash - 1 shared all-grass
const MOVE_KEYS: Dictionary[String, Array] = {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
}


class Report:
	extends RefCounted
	var checks: int = 0
	var failures: PackedStringArray = []
	var fields: PackedStringArray = []

	func ok() -> bool:
		return failures.is_empty()

	func expect(condition: bool, message: String) -> bool:
		checks += 1
		if not condition:
			failures.append(message)
		return condition

	func expect_eq(actual: Variant, expected: Variant, what: String) -> bool:
		var same: bool = typeof(actual) == typeof(expected) and actual == expected
		return expect(same, "%s: expected %s, got %s" % [what, var_to_str(expected), var_to_str(actual)])

	func line() -> String:
		if ok():
			return "EVENSONG_SMOKE ok %s checks=%d" % [" ".join(fields), checks]
		return "EVENSONG_SMOKE FAIL %d failure(s) of %d checks: %s" % [failures.size(), checks, "; ".join(failures)]


static func run(tree: SceneTree) -> Report:
	var r: Report = Report.new()
	_check_engine(r)
	_check_window(r, tree.root)
	_check_input(r)
	var table: WangTable = _check_tileset(r)
	if table != null:
		_check_world(r, table)
	_check_dungeon(r)
	_check_dungeon2(r)  # 2-3 R75
	_check_altar2(r)  # 2-3 R79
	_check_new_map(r)  # R130
	_check_held_art(r)
	_check_actors(r)
	_check_items(r)
	_check_combat(r)
	_check_potions(r)
	_check_farm(r)
	_check_purify(r)
	_check_chain(r)
	_check_build(r)
	_check_shop(r)
	_check_skills(r)  # M9a
	_check_prayer(r)  # M10a
	_check_hunt(r)  # M11a
	_check_net_wild(r)  # M11c
	_check_collection(r)  # M11b
	_check_boss(r)  # M12a
	_check_saint(r)  # 2-3
	_check_net_boss(r)  # M12c
	_check_light(r)
	_check_net(r)
	r.fields.insert(0, "exported=%s" % str(OS.has_feature("template")))
	return r


static func _check_engine(r: Report) -> void:
	var info: Dictionary = Engine.get_version_info()
	var major: int = info.get("major", 0)
	var minor: int = info.get("minor", 0)
	var patch: int = info.get("patch", 0)
	r.expect_eq(Vector3i(major, minor, patch), EXPECTED_VERSION, "engine version")
	r.fields.append("godot=%s" % str(info.get("string", "?")))
	r.fields.append("display=%s" % DisplayServer.get_name())
	r.expect_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "forward_plus", "renderer")


static func _check_window(r: Report, root: Window) -> void:
	r.expect_eq(root.content_scale_size, Config.VIEW_SIZE, "root content_scale_size")
	r.expect_eq(root.content_scale_mode, Window.CONTENT_SCALE_MODE_VIEWPORT, "root content_scale_mode")
	r.expect_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, "root content_scale_stretch")
	r.expect_eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_EXPAND, "root content_scale_aspect")
	r.expect_eq(root.canvas_item_default_texture_filter, Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST,
		"root default texture filter")
	r.expect(root.snap_2d_transforms_to_pixel, "root snap_2d_transforms_to_pixel is off")
	r.expect(root.snap_2d_vertices_to_pixel, "root snap_2d_vertices_to_pixel is off")
	var window_w: int = ProjectSettings.get_setting("display/window/size/window_width_override", 0)
	var window_h: int = ProjectSettings.get_setting("display/window/size/window_height_override", 0)
	r.expect_eq(Vector2i(window_w, window_h), Config.WINDOW_SIZE, "default window size")
	r.fields.append("base=%dx%d" % [root.content_scale_size.x, root.content_scale_size.y])


static func _check_input(r: Report) -> void:
	for action: String in MOVE_KEYS:
		if not r.expect(InputMap.has_action(action), "input action %s missing" % action):
			continue
		var keys: Array[int] = []
		for event: InputEvent in InputMap.action_get_events(action):
			var key: InputEventKey = event as InputEventKey
			if key != null:
				keys.append(key.physical_keycode)
		var want: Array[int] = []
		want.assign(MOVE_KEYS[action])
		r.expect_eq(keys, want, "keys of %s" % action)


static func _check_tileset(r: Report) -> WangTable:
	# as the file is: a map already drawn has added the big grass picture to the shared one
	var ts: TileSet = ResourceLoader.load(TilesetBuilder.SURFACE_FABLE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	if not r.expect(ts != null, "cannot load %s" % TilesetBuilder.SURFACE_FABLE_PATH):
		return null
	r.expect_eq(ts.get_source_count(), EXPECTED_SOURCES, "tileset sources")
	r.expect_eq(TilesetBuilder.count_tiles(ts), EXPECTED_TILES, "tileset tiles")
	for i: int in ts.get_source_count():
		var source: TileSetAtlasSource = ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		r.expect(source != null and source.texture != null, "tileset source %d has no texture" % ts.get_source_id(i))
	var table: WangTable = WangTable.from_tile_set(ts)
	if not r.expect(table != null, "no Wang table from the tileset"):
		return null
	r.expect_eq(table.exact_keys, EXPECTED_EXACT_KEYS, "corner keys with art")
	for key: int in Terrain.KEY_COUNT:
		if table.entries[key].exact != Terrain.key_has_art(key):
			r.expect(false, "corner key %d: art=%s but table exact=%s" % [key, Terrain.key_has_art(key),
				table.entries[key].exact])
	return table


static func _check_world(r: Report, table: WangTable) -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	r.expect_eq(data.size, Config.MAP_SIZE, "world size")
	r.expect_eq(data.altar_rect, Rect2i((Config.MAP_SIZE - Config.ALTAR_FOOTPRINT) / 2, Config.ALTAR_FOOTPRINT),
		"altar footprint")
	r.expect(data.count_value(WorldData.Layer.FLOOR, Terrain.SOIL) > 0, "no tilled soil generated")
	r.expect(data.count_value(WorldData.Layer.FLOOR, Terrain.ASH) > 0, "no ash generated")
	r.expect_eq(data.soil_ash_contacts(), 0, "display cells mixing soil and ash")
	var gatherables: int = WorldItems.gatherable_cells(data).size()
	var wanted: int = 0
	for counts: Dictionary[StringName, int] in [Config.GATHER_ON_GRASS, Config.GATHER_ON_ASH]:
		for id: StringName in counts:
			wanted += counts[id]
	r.expect_eq(gatherables, wanted, "gatherables placed (M2b)")
	# Same world as the x86_64 desktop? A different hash here means this machine's generator makes
	# another world from the same seed (late join still works: the host sends its world), or the
	# generator changed without updating GOLDEN_HASH.
	r.expect_eq(data.content_hash(), SurfaceGen.GOLDEN_HASH, "seed %d world hash (SurfaceGen.GOLDEN_HASH)" %
		Config.DEFAULT_SEED)
	var view: GroundView = GroundView.new()
	view.setup(data, table)
	var v: Dictionary[String, int] = view.verify()
	var cells: int = (data.size.x + 1) * (data.size.y + 1)
	r.expect_eq(v["cells"], cells, "display cells checked")
	r.expect_eq(v["missing"], 0, "display cells not drawn")
	r.expect_eq(v["mismatches"], 0, "display cells whose drawn corners differ from the data")
	r.expect_eq(v["fallbacks"], 0, "display cells drawn with a fallback tile")
	r.fields.append("seed=%d world=%dx%d hash=%s cells=%d chunks=%d gatherables=%d" % [data.world_seed, data.size.x,
		data.size.y, data.content_hash().left(12), cells, view.chunk_count(), gatherables])
	view.free()


## 2-3 (R75): the second dungeon of seed 1 (hash, exit stairs, boss 2's room kept, silver, corrupted floor), drawn; its spawn mix's kinds.
static func _check_dungeon2(r: Report) -> void:
	var data: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	r.expect_eq(data.content_hash(), DungeonGen.GOLDEN_HASH2, "seed %d second dungeon hash (DungeonGen.GOLDEN_HASH2)" % Config.DEFAULT_SEED)
	r.expect_eq(DungeonGen.exit_rect(data).size, Config.EXIT_FOOTPRINT, "second dungeon exit stairs")
	r.expect_eq(DungeonGen.boss2_room(Config.DEFAULT_SEED).size, Config.DUNGEON2_BOSS_ROOM_SIZE, "second dungeon: boss 2's room")
	r.expect(Movement.can_stand(data, DungeonGen.arrival_point(data)), "second dungeon arrival point open")
	var view: CaveView = CaveView.new()
	view.setup(data)
	var v: Dictionary[String, int] = view.verify()
	r.expect_eq(v["missing"] + v["mismatches"] + v["overlay_mismatches"], 0, "second dungeon display cells / overlays against the data")
	var silver: int = 0
	for c: Vector2i in Walls.ore_cells(data):
		silver += 1 if Walls.ore_at(data, c) == Walls.ORE_SILVER else 0
	r.expect(silver > 0, "second dungeon: silver veins")
	r.expect_eq(view.patches.size(), Purify.corrupted_count(data), "second dungeon: corrupted floor drawn")
	r.fields.append("dungeon2=%dx%d hash=%s silver=%d corrupted=%d kinds=%s" % [data.size.x, data.size.y, data.content_hash().left(12), silver,
		view.patches.size(), ",".join(Config.HERETIC_MIX["dungeon2"].keys())])
	view.free()


## R130: what a new world gets where nobody says, whether or not its picture is here.
static func _check_new_map(r: Report) -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.RIVER)
	r.expect_eq(Village.kind_of(data), int(Village.Kind.RIVER), "new map: the river village stands")
	r.expect_eq(data.content_hash(), SurfaceGen.RIVER_HASH, "seed %d new map hash (SurfaceGen.RIVER_HASH)" % Config.DEFAULT_SEED)
	var by: DungeonSet = DungeonSet.under(data)
	r.expect(by.wide, "new map: wide dungeons under it")
	for map: int in by.sizes:
		var under: WorldData = DungeonGen.build(Config.DEFAULT_SEED, by.sizes[map], map)[0]
		r.expect_eq(under.content_hash(), DungeonGen.WIDE_GOLDEN[map], "seed %d wide dungeon %d hash (DungeonGen.WIDE_GOLDEN)" % [Config.DEFAULT_SEED, map])
		r.expect(Movement.can_stand(under, DungeonGen.arrival_point(under)), "wide dungeon %d arrival point open" % map)
	var from: Vector2 = AltarMove.slot_feet(data.altar_rect, data)[0]
	r.expect(Movement.can_stand(data, from), "new map: a player's place by the altar")
	for key: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var seen: Vector2 = MapCam.MA.in_picture(MapCam.MA.key(key))
		r.expect(seen.normalized().dot(key) > 0.9, "turned look: %s goes that way in the picture (%s)" % [key, seen])
	r.fields.append("new_map=%s" % data.content_hash().left(12))


static func _check_held_art(r: Report) -> void:
	var there: String = ""
	for what: String in HeldArt.PLACES:
		var path: String = HeldArt.PLACES[what]
		var is_there: bool = ResourceLoader.exists(path)
		there += str(int(is_there))
		r.expect(not is_there or load(path) != null, "art %s: %s cannot be read" % [what, path])
	var bad: PackedStringArray = HeldArt.broken()
	r.expect(bad.is_empty(), "art tall: cannot be shown: %s" % ", ".join(bad))
	r.fields.append("art=%s/%d" % [there, HeldArt.sheets().size()])


## M3a: the dungeon TileSet (1 packed source, 45 tiles, 36 corner keys), the seed-1 dungeon (hash, exit
## stairs, arrival point open, shrine) drawn with the cave view (every display cell by the rule), and
## the surface's entrance.
static func _check_dungeon(r: Report) -> void:
	# from the file: the one the game shares gets its floor painting as a second source (TilesetBuilder.add_cave_macro)
	var ts: TileSet = ResourceLoader.load(TilesetBuilder.DUNGEON1_FABLE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	if not r.expect(ts != null, "dungeon tileset missing"):
		return
	r.expect_eq(ts.get_source_count(), 1, "dungeon tileset sources")
	r.expect_eq(TilesetBuilder.count_tiles(ts), 45, "dungeon tileset tiles")
	var table: CaveTable = CaveTable.from_tile_set(ts)
	r.expect_eq(table.exact_keys, 36, "dungeon corner keys with art")
	var data: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	r.expect_eq(data.size, Config.DUNGEON_SIZE, "dungeon size")
	r.expect_eq(data.content_hash(), DungeonGen.GOLDEN_HASH, "seed %d dungeon hash (DungeonGen.GOLDEN_HASH)" % Config.DEFAULT_SEED)
	r.expect_eq(DungeonGen.exit_rect(data).size, Config.EXIT_FOOTPRINT, "dungeon exit stairs")
	r.expect_eq(DungeonGen.shrine_rect(data).size, Config.SHRINE_FOOTPRINT, "dungeon shrine spot")
	r.expect(Movement.can_stand(data, DungeonGen.arrival_point(data)), "dungeon arrival point open")
	var view: CaveView = CaveView.new()
	view.setup(data, table)
	var v: Dictionary[String, int] = view.verify()
	r.expect_eq(v["missing"] + v["mismatches"] + v["overlay_mismatches"], 0, "dungeon display cells / overlays against the data")
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	r.expect_eq(SurfaceGen.entrance_rect(surface).size, Config.ENTRANCE_FOOTPRINT, "surface dungeon entrance")
	r.fields.append("dungeon=%dx%d hash=%s ores=%d" % [data.size.x, data.size.y, data.content_hash().left(12),
		Walls.ore_cells(data).size()])
	# M3b: more seeds, for comparing machines (the generator is integer math only).
	var digest: String = DungeonGen.seeds_digest()
	r.expect_eq(digest, DungeonGen.SEEDS_GOLDEN, "dungeons of seeds 1..%d (DungeonGen.SEEDS_GOLDEN)" % DungeonGen.SEEDS_DIGEST_COUNT)
	r.fields.append("dungeon_seeds=%s" % digest.left(12))
	# M3b: a mined dungeon through the map snapshot path, drawn by a fresh cave view.
	var mined: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var feet: Vector2 = DungeonGen.arrival_point(mined) + Vector2(3 * Config.TILE, 0)
	var inv: Inventory = Inventory.new()
	var hits: int = 0
	for i: int in 3:
		var res: Mining.Result = Mining.strike(mined, feet, Mining.MINER_CLASS, inv, Aim.feet_cell(feet) + Vector2i(1, 0))
		for e: EditLog.WorldEdit in res.edits:
			EditLog.apply_to_data(mined, e)
		hits += res.hit.size()
	mined.set_value(WorldData.Layer.PLACEABLE, Aim.feet_cell(feet) + Vector2i(0, 1), WorldData.PLACEABLE_TORCH)
	mined.drops[1] = WorldData.Drop.new(1, &"ore_copper", 2, ItemDB.Grade.NONE, Vector2i(feet))
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(mined)
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		rx.add(packed.chunk(i))
	var got: WorldData = rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size, packed.world_md5,
		Config.MAP_DUNGEON)
	if r.expect(got != null and got.content_hash() == mined.content_hash() and got.map_id == Config.MAP_DUNGEON and hits > 0,
			"mined dungeon map snapshot round trip: %s" % rx.error):
		view.setup(got, table)
		var mv: Dictionary[String, int] = view.verify()
		r.expect_eq(mv["missing"] + mv["mismatches"] + mv["overlay_mismatches"], 0, "mined dungeon drawn = data")
		r.fields.append("dungeon_map=%dB" % packed.bytes.size())
	view.free()


## Character sheets, one signature layer per slice class, anchor table shape, a rig per class.
static func _check_actors(r: Report) -> void:
	r.expect_eq(Vector2i(RigData.WALK_SHEET.get_size()), Vector2i(192, 96), "walk sheet size")
	r.expect_eq(Vector2i(RigData.IDLE_SHEET.get_size()), Vector2i(128, 96), "idle sheet size")
	for class_id: String in Config.CLASSES:
		var sig: RigData.Signature = RigData.signature_for(class_id)
		if not r.expect(sig != null and sig.texture != null, "no signature layer for %s" % class_id):
			continue
		var c: Character = Character.new()
		c.class_id = class_id
		r.expect(c.signature_sprite() != null and c.signature_sprite().visible, "%s signature not shown" % class_id)
		c.free()
	for table: Array[Array] in [RigAnchorsFable.TORSO, RigAnchorsFable.HEAD]:
		for anim: int in RigData.ANIM_NAMES.size():
			var rows: Array = table[anim]
			r.expect_eq(rows.size(), RigData.ROWS, "anchor rows")
			for frames: Variant in rows:
				var list: Array = frames
				r.expect_eq(list.size(), RigData.frame_count(anim), "anchor frames of %s" % RigData.ANIM_NAMES[anim])
	r.expect(ResourceLoader.exists("res://scenes/main.tscn"), "main.tscn missing")
	var main: PackedScene = load("res://scenes/main.tscn") as PackedScene
	r.expect(main != null and main.can_instantiate(), "main.tscn does not load")


## M2a: the body action sheets (sizes from their cells and frames), every item's icon (16x16; art or
## drawn in code) and world picture, each tool's action, and the M2a input actions.
static func _check_items(r: Report) -> void:
	for i: int in RigData.ANIM_NAMES.size() * Config.CLASSES.size():  # R108: every class's clothes, every animation
		var worn: Texture2D = RigData.sheet(i % RigData.ANIM_NAMES.size(), Config.CLASSES[i / RigData.ANIM_NAMES.size()])
		r.expect(worn != null and worn.get_size() == RigData.sheet(i % RigData.ANIM_NAMES.size()).get_size(), "clothes sheet %d missing or another size" % i)
	for anim: int in RigData.ACTION_ANIMS:
		var tex: Texture2D = RigData.sheet(anim)
		var c: int = RigData.cell(anim)
		var want: Vector2i = Vector2i(c * (RigData.FIRST_COLUMN[anim] + RigData.frame_count(anim)), c * RigData.ROWS)
		r.expect(tex != null and Vector2i(tex.get_size()) == want, "%s sheet missing or not %s" % [RigData.ANIM_NAMES[anim], want])
	var tools: int = 0
	for id: StringName in ItemDB.ids():
		var icon: Texture2D = ItemIcons.texture_for(id)
		r.expect(icon != null and Vector2i(icon.get_size()) == Vector2i(16, 16), "icon of %s missing or not 16x16" % id)
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		if def.kind == ItemDB.Kind.GATHERABLE:
			r.expect(ItemView.world_picture(id) != null, "world picture of %s missing" % id)
		if def.is_tool():
			tools += 1
			r.expect(RigData.is_action(def.action), "tool %s has no body action" % id)
	r.expect_eq(tools, 69, "tools (M4a: + holy_light; M7a: + 5 tier-1 weapons; M7b: + the axe; R79: + 5 silver weapons; R89: the 10 with an element; the silver axe; the third dungeon's: 5, and 15 with an element)")
	for action: String in ["use_item", "hotbar_prev", "hotbar_next", "toggle_inventory", "debug_give", "debug_action",
			"interact", "drop", "dash", "skill_1", "demolish", "craft_hand", "skill_2", "skill_3", "skill_signature", "collection",
			"hotbar_swap", "drink_heal", "walk"]:
		r.expect(InputMap.has_action(action), "input action %s missing" % action)
	# M2b: every gatherable's world picture (the gatherable count is checked with the world).
	for id: StringName in WorldItems.GATHERABLES:
		r.expect(ItemView.world_picture(id) != null, "world picture of gatherable %s" % id)
	r.fields.append("items=%d actions=%d" % [ItemDB.ids().size(), RigData.ACTION_ANIMS.size()])


## M4a: the hurt / death and heretic sheets (sizes from their cells and frames), every class weapon's
## attack, the surface spawn tiles all outside the light, and a short fight in the seed's dungeon: a
## heretic next to a player outside any light attacks after its telegraph and the hit lands; a sword
## kills it; the dungeon spawns stop when the shrine breaks.
static func _check_combat(r: Report) -> void:
	for anim: int in RigData.POSE_ANIMS:
		var tex: Texture2D = RigData.sheet(anim)
		var want: Vector2i = Vector2i(RigData.cell(anim) * RigData.frame_count(anim), RigData.cell(anim) * RigData.ROWS)
		r.expect(tex != null and Vector2i(tex.get_size()) == want, "%s sheet missing or not %s" % [RigData.ANIM_NAMES[anim], want])
	for class_id: String in Config.CLASSES:
		var weapon: StringName = Combat.class_weapon(class_id)
		r.expect(ItemDB.has(weapon) and Combat.attack_for(weapon) != null, "class weapon of %s" % class_id)
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var zone: SafeZone = SafeZone.for_world(surface)
	var cells: Array[Vector2i] = Arena.surface_spawn_cells(surface, zone)
	var inside: int = 0
	for c2: Vector2i in cells:
		if zone.is_in_safe_zone(Arena.spawn_feet(c2)):
			inside += 1
	r.expect(not cells.is_empty() and inside == 0, "surface spawn tiles outside the light (%d, %d inside)" % [cells.size(), inside])
	var dungeon: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var arena: Arena = Arena.new()
	arena.setup(dungeon, Config.DEFAULT_SEED)
	arena.spawning = false
	var p: Player = Player.new()
	p.setup(dungeon, "paladin", DungeonGen.arrival_point(dungeon))
	var players: Array[Player] = [p]
	var h: HereticSim = arena.spawn_heretic(p.sim_position + Vector2(14, 0))
	var hit_at: int = -1
	for t: int in 120:
		p.begin_tick()
		p.step_frame(NetProtocol.InputFrame.new(), Config.NET_TICK)
		arena.step(players)
		if hit_at < 0 and p.vitals.hp < Config.PLAYER_HP_MAX:
			hit_at = t
	r.expect_eq(p.vitals.hp, Config.PLAYER_HP_MAX - Config.HERETIC_DAMAGE, "the heretic's knife lands once")
	r.expect(hit_at == Config.HERETIC_TELEGRAPH_TICKS, "the knife lands after the telegraph (tick %d)" % hit_at)
	var swings: int = 0
	while h.alive() and swings < 10:
		arena.player_attack(p, &"sword", Combat.aim_code(h.pos - p.sim_position))
		swings += 1
	r.expect(not h.alive() and swings == ceili(float(Config.HERETIC_HP) / Combat.attack_for(&"sword").damage),
		"a sword kills the heretic (%d swings)" % swings)
	r.expect(arena.spawns_now(), "the dungeon spawns while the shrine stands")
	for e: EditLog.WorldEdit in arena.damage_shrine(Config.SHRINE_HP):
		EditLog.apply_to_data(dungeon, e)
	r.expect(arena.spawns_now() and dungeon.footprints(WorldData.PLACEABLE_SHRINE_BROKEN).size() == 1,
		"the shrine breaks and the dungeon still spawns")
	p.free()
	r.fields.append("combat=%d/%d spawn_tiles=%d" % [hit_at, swings, cells.size()])


## M6a: recipes, a craft, the table art and placement, a drink, a poison down, a thrown poison potion.
static func _check_potions(r: Report) -> void:
	r.expect_eq(Crafting.recipes_for(Crafting.ALCHEMY).size(), 6, "recipes (3 potions x 2 grades)")
	var inv: Inventory = Inventory.new()
	inv.add(&"wild_healing", 2)
	var miner_fine: Crafting.Recipe = Crafting.recipe(&"potion_healing_fine")
	var common: Crafting.Recipe = Crafting.recipe(&"potion_healing_common")
	r.expect(miner_fine != null and not miner_fine.allows("miner") and miner_fine.allows("herbalist"), "FINE potions are the herbalist's")
	var o: Crafting.Outcome = Crafting.craft(common, "miner", inv)
	r.expect(o.ok() and inv.count_of(&"potion_healing", ItemDB.Grade.COMMON) == 1 and inv.count_of(&"wild_healing") == 0,
		"a COMMON healing potion from two herbs (%s)" % o.why)
	var tex: Texture2D = load("res://art/fable/stations/alchemy_table_f01.png") as Texture2D
	r.expect(tex != null and Vector2i(tex.get_size()) == Vector2i(48, 48), "alchemy table art 48x48")
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var feet: Vector2 = Vector2(surface.altar_center_px()) + Vector2(0, 80)
	var kit: Inventory = Inventory.new()
	kit.add(&"alchemy_table", 1)
	var put: WorldItems.Outcome = WorldItems.place(surface, feet, kit, 0, Aim.feet_cell(feet) + Vector2i(0, 1))
	for e: EditLog.WorldEdit in put.edits:
		EditLog.apply_to_data(surface, e)
	r.expect(put.ok() and put.edits.size() == 3 and Crafting.station_near(surface, feet) != null,
		"the alchemy table goes down south of the feet and is a station (%s)" % put.why)
	var sim: PlayerSim = PlayerSim.new()
	sim.vit.hp = 50
	r.expect(Potions.apply(sim, &"potion_healing", ItemDB.Grade.COMMON) == PlayerSim.HEALED
		and sim.vit.hp == 50 + Config.POTION_HEAL_HP[ItemDB.Grade.COMMON], "a healing potion heals")
	sim.vit.hp = 1
	Potions.apply(sim, &"potion_poison", ItemDB.Grade.COMMON)
	var downed: bool = false
	for t: int in Config.POISON_INTERVAL_TICKS:
		downed = downed or sim.step(surface, Vector2i.ZERO, -1, -1, Vector2i.ZERO, Config.NET_TICK) & PlayerSim.DOWNED != 0
	r.expect(downed and sim.vit.life == Vitals.Life.DOWN and not sim.vit.poisoned(), "a poison tick takes a player down")
	var arena: Arena = Arena.new()
	arena.setup(surface, Config.DEFAULT_SEED)
	arena.spawning = false
	var at: Vector2 = Arena.spawn_feet(Vector2i(40, 30))
	var h: HereticSim = arena.spawn_heretic(at)
	var thrower: Player = Player.new()
	thrower.setup(surface, "herbalist", at + Vector2(-60, 0))
	arena.throw_potion(thrower, &"potion_poison", ItemDB.Grade.FINE, Combat.body_centre(at))
	var no_players: Array[Player] = []
	for t2: int in 60:
		arena.step(no_players)
	r.expect(arena.stat("splash_heretics") == 1 and h.poisoned(), "a thrown poison potion splashes the heretic")
	thrower.free()
	r.fields.append("potions=%d/%d" % [Crafting.recipes_for(Crafting.ALCHEMY).size(), arena.stat("splash_heretics")])


## The actor light texture of the default world's zone equals is_in_safe_zone() at every texel,
## and the flame mask has the 81 lamp pixels.
## M5a: the farming art and one crop from seed to harvest (see the header).
static func _check_farm(r: Report) -> void:
	for id: StringName in Farming.SEEDS.slice(1):
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		r.expect(def != null and def.kind == ItemDB.Kind.SEED, "seed item %s" % id)
	var sheet: Texture2D = FieldView.crop_sheet(false)
	r.expect(sheet != null and Vector2i(sheet.get_size()) == Vector2i(112, 48), "crops sheet 112x48")
	for part: int in FieldView.WET_PATHS:
		r.expect(FieldView.wet_texture(part) != null, "watered soil art for ground part %d" % part)
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var farm: Farm = Farm.new(data)
	var c: Vector2i = Vector2i(-1, -1)
	for i: int in data.layers[WorldData.Layer.FLOOR].size():
		var t: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
		if data.terrain_at(t) == Terrain.SOIL and Farming.in_light(data, t):
			c = t
			break
	if not r.expect(c.x >= 0, "a lit soil tile in the seed-1 world"):
		return
	var feet: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
	var inv: Inventory = Inventory.new()
	inv.add(&"seed_healing", 1)
	var ripe_at: int = -1
	var edits: Array[EditLog.WorldEdit] = farm.plant(feet, "herbalist", inv, 0, c).edits
	for tick: int in range(1, 6 * Config.CROP_STAGE_TICKS):
		# Every result's edits go into the data before the next call reads it (as GameWorld.apply_edit does).
		for e: EditLog.WorldEdit in edits:
			EditLog.apply_to_data(data, e)
		for e: EditLog.WorldEdit in farm.water(feet, c).edits:
			EditLog.apply_to_data(data, e)
		edits = farm.step()
		for e: EditLog.WorldEdit in edits:
			EditLog.apply_to_data(data, e)
		edits = []
		var f: Farming.Field = Farming.field_at(data, c)
		if f != null and f.ripe():
			ripe_at = tick
			break
	# Written out (not Farming.stage_ticks): four stages at the herbalist's percent of the common speed.
	r.expect_eq(ripe_at, 4 * Config.CROP_STAGE_TICKS * 100 / Config.CROP_HERBALIST_GROWTH_PCT, "the herbalist's crop ripe after four stages")
	var got: Farm.Result = farm.harvest(feet, "herbalist", inv, c)
	r.expect(got.ok() and inv.count_of(&"wild_healing", ItemDB.Grade.FINE) == Config.CROP_HARVEST_HERBS
		and inv.count_of(&"seed_healing") == Config.CROP_HARVEST_SEEDS, "harvest: FINE herbs and a seed (%s)" % got.why)
	r.fields.append("farm=%d/%d" % [ripe_at, got.count])


## M5b: purification and moving the altar (see the header).
static func _check_purify(r: Report) -> void:
	var def: ItemDB.ItemDef = ItemDB.get_def(Purify.HOLY_WATER)
	r.expect(def != null and def.kind == ItemDB.Kind.CONSUMABLE and ItemIcons.texture_for(Purify.HOLY_WATER) != null,
		"holy water item and icon")
	for i: int in PurifyView.ASH_PATHS.size():
		r.expect(PurifyView.ash_texture(i) != null, "ash smear %d" % (i + 1))
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var before: int = Purify.corrupted_count(data)
	var spawn_before: int = Arena.surface_spawn_cells(data, SafeZone.for_world(data)).size()
	var c: Vector2i = Vector2i(-1, -1)
	for i: int in data.layers[WorldData.Layer.CORRUPTION].size():
		if data.layers[WorldData.Layer.CORRUPTION][i] != 0:
			c = Vector2i(i % data.size.x, i / data.size.x)
			break
	if not r.expect(c.x >= 0 and before > 0, "corruption on the seed-1 world"):
		return
	# Written out (not Purify.channel_area): corrupted tiles whose centre lies within the radius of c's centre.
	var want: int = 0
	var rad: int = Config.PURIFY_RADIUS_TILES
	for y: int in range(c.y - rad, c.y + rad + 1):
		for x: int in range(c.x - rad, c.x + rad + 1):
			if (x - c.x) * (x - c.x) + (y - c.y) * (y - c.y) <= rad * rad and data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				want += 1
	var done: Purify.Result = Purify.channel_done(data, c)
	for e: EditLog.WorldEdit in done.edits:
		EditLog.apply_to_data(data, e)
	r.expect(done.ok() and done.cells.size() == want and want > 0, "a channel purifies its disc (%d of %d)" % [done.cells.size(), want])
	var grass: bool = true
	for t: Vector2i in done.cells:
		grass = grass and data.terrain_at(t) == Terrain.GRASS and data.get_value(WorldData.Layer.CORRUPTION, t) == 0
	r.expect(grass, "purified tiles are clean grass")
	r.expect_eq(data.soil_ash_contacts(), 0, "no soil next to ash after purifying")
	var c2: Vector2i = Vector2i(-1, -1)
	for i2: int in data.layers[WorldData.Layer.CORRUPTION].size():
		if data.layers[WorldData.Layer.CORRUPTION][i2] != 0:
			c2 = Vector2i(i2 % data.size.x, i2 / data.size.x)
			break
	var inv: Inventory = Inventory.new()
	inv.add(Purify.HOLY_WATER, 2)
	var poured: Purify.Result = Purify.pour(data, Arena.spawn_feet(c2 + Vector2i(0, 1)), inv, 0, c2)
	for e2: EditLog.WorldEdit in poured.edits:
		EditLog.apply_to_data(data, e2)
	r.expect(poured.ok() and poured.cells.size() >= 1 and poured.cells.size() <= 9 and inv.count_of(Purify.HOLY_WATER) == 1,
		"holy water purifies a few tiles and is used (%s)" % poured.why)
	r.expect_eq(Purify.corrupted_count(data), before - done.cells.size() - poured.cells.size(), "the corruption count")
	var spawn_after: int = Arena.surface_spawn_cells(data, SafeZone.for_world(data)).size()
	r.expect(spawn_after < spawn_before, "fewer spawn tiles around the zones (%d -> %d)" % [spawn_before, spawn_after])
	r.fields.append("purify=%d+%d/%d" % [done.cells.size(), poured.cells.size(), spawn_after])
	# The altar: picked up (no altar, no light), put down elsewhere (everything that reads it follows).
	var old_rect: Rect2i = data.altar_rect
	for e3: EditLog.WorldEdit in AltarMove.pickup_edits(data):
		EditLog.apply_to_data(data, e3)
	r.expect(not data.altar_rect.has_area() and SafeZone.for_world(data).radius == 0.0, "picked up: no altar, no safe zone")
	var to: Rect2i = AltarMove.set_down_rect(data, (Vector2(old_rect.position) + Vector2(-12, 1)) * Config.TILE)
	if not r.expect(to.has_area() and to != old_rect, "a place to put it down"):
		return
	for e4: EditLog.WorldEdit in AltarMove.place_edits(to):
		EditLog.apply_to_data(data, e4)
	var centre: Vector2 = (Vector2(to.position) + Vector2(1.5, 1.5)) * Config.TILE
	r.expect(data.altar_rect == to and SafeZone.for_world(data).center == centre, "put down: the altar and its light there")
	r.expect(WorldItems.reserved_feet(data).has(centre + Vector2(Config.SPAWN_SLOTS[0])), "the spawn slots follow it")
	r.fields.append("altar=%d,%d" % [to.position.x, to.position.y])


## M7a: the workbench chain from logs to a tier-1 sword (the recipes as Crafting has them), the stations' pictures and
## one placed south of the seed's altar (drawn by its footprint), the tier-1 damage, the armour's defence, the death wear,
## a chest in the light holding something (the content hash covers it). Field `chain=<recipes>/<crafts> gear=<sword_t1
## damage>/<knife through armour>/<sword after a death> chest=<slots>`.
static func _check_chain(r: Report) -> void:
	for path: String in ["res://art/fable/stations/workbench_f01.png", "res://art/fable/stations/anvil_f01.png",
			"res://art/fable/stations/relic_bench_f01.png", "res://art/fable/stations/storage_chest_f01.png", "res://art/env/flame_small_v01.png"]:
		r.expect(ResourceLoader.exists(path), "%s missing" % path)
	var inv: Inventory = Inventory.new()
	inv.add(&"log", 9)
	inv.add(&"stone_a", 10)
	inv.add(&"ore_iron", 4)
	var crafts: int = 0
	for id: StringName in [&"workbench", &"planks", &"planks", &"anvil", &"ingot_iron", &"ingot_iron", &"sword_t1"]:
		var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(id), "paladin", inv)
		r.expect(o.ok(), "chain step %s refused: %s" % [id, o.why])
		crafts += 1 if o.ok() else 0
	r.expect_eq(inv.count_of(&"sword_t1"), 1, "logs and ore -> a tier-1 sword")
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var bench: Inventory = Inventory.new()
	bench.add(&"workbench", 1)
	var placed: WorldItems.Outcome = WorldItems.place(data, Arena.spawn_feet(Vector2i(63, 52)), bench, 0, Vector2i(63, 51))
	r.expect(placed.ok(), "workbench south of the altar refused: %s" % placed.why)
	var sword: ItemStack = inv.stack_at(0)
	for s: ItemStack in inv.slots:
		if s != null and s.id == &"sword_t1":
			sword = s
	var dmg: int = Gear.attack_damage(sword, Combat.attack_for(&"sword_t1").damage)
	r.expect_eq(dmg, 21, "tier-1 sword damage")
	var armour: Inventory = Inventory.new()
	armour.wear(ItemStack.new(&"armor_t1", 1, 0))
	var knife: int = Gear.after_armor(Config.HERETIC_DAMAGE, armour)
	r.expect_eq(knife, 9, "a knife through armour")
	armour.wear(ItemStack.new(&"hat_t1", 1, 0))
	r.expect_eq(Gear.after_armor(Config.HERETIC_DAMAGE, armour), 8, "and with its hat, as it was before there were hats")
	inv.wear(ItemStack.new(&"armor_t1", 1, 0))
	inv.select(inv.slots.find(sword))
	Gear.wear_on_death(inv, Gear.in_use(inv, "paladin"))
	r.expect_eq(sword.durability, 96, "the sword after a death")
	var chest_inv: Inventory = Inventory.new()
	chest_inv.add(&"storage_chest", 1)
	var before: String = data.content_hash()
	var put: WorldItems.Outcome = WorldItems.place(data, Arena.spawn_feet(Vector2i(63, 45)), chest_inv, 0, Vector2i(63, 44))
	r.expect(put.ok(), "a chest north of the altar refused: %s" % put.why)
	for e: EditLog.WorldEdit in put.edits:
		EditLog.apply_to_data(data, e)
	var empty_chest: String = data.content_hash()
	var c: WorldData.Chest = data.chest_at(Vector2i(63, 44))
	var ore: Inventory = Inventory.new()
	ore.add(&"ore_copper", 3)
	r.expect(c != null and Storage.store(c, ore, 0).ok(), "storing in the chest")
	r.expect(before != empty_chest and empty_chest != data.content_hash(), "the chest and its contents are in the hash")
	r.fields.append("chain=%d/%d gear=%d/%d/%d chest=%d" % [Crafting.recipes().size() - Crafting.recipes_for(Crafting.ALCHEMY).size(),
		crafts, dmg, knife, sword.durability, c.slots.size() if c != null else 0])


## M7b: the build and tree art, the seed's trees (count, trunks block), a stone wall and a door south of the altar (one piece
## each in the light, two outside), the wall and its face block and the closed door blocks until opened, right-click
## gives a piece back, an axe fells a tree in Config.TREE_CHOP_HITS swings into logs and a stump that grows back. Field
## `build=<pieces put down>/<cost in the light>/<cost outside> trees=<count>/<logs from one>`.
## M7-rf: the wall stands on a floor piece laid first (three pieces put down); right-click takes the wall down and leaves the
## floor piece, a second takes the floor piece up.
static func _check_build(r: Report) -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var trees: Array[Vector2i] = Forest.tree_cells(data)
	r.expect_eq(trees.size(), Config.TREE_COUNT, "the seed's trees")
	r.expect(not trees.is_empty() and Movement.is_blocked(data, trees[0]), "a trunk blocks")
	var inv: Inventory = Inventory.new()
	inv.add(&"stone_wall", 4)
	inv.add(&"door", 1)
	inv.add(&"stone_floor", 2)
	var feet: Vector2 = Arena.spawn_feet(Vector2i(62, 51))
	var placed: int = 0
	var floor_o: WorldItems.Outcome = Building.build(data, feet, inv, 2, Vector2i(61, 52))  # M7-rf: the floor first
	r.expect(floor_o.ok() and floor_o.edits.size() == 1 and floor_o.edits[0].layer == WorldData.Layer.FLOOR_PIECE,
		"a floor piece south-west of the altar refused: %s" % floor_o.why)
	for e0: EditLog.WorldEdit in floor_o.edits:
		EditLog.apply_to_data(data, e0)
	placed += 1 if floor_o.ok() else 0
	var wall: WorldItems.Outcome = Building.build(data, feet, inv, 0, Vector2i(61, 52))
	r.expect(wall.ok(), "a wall on the floor piece south-west of the altar refused (M7-rf): %s" % wall.why)
	for e: EditLog.WorldEdit in wall.edits:
		EditLog.apply_to_data(data, e)
	placed += 1 if wall.ok() else 0
	r.expect(Movement.is_blocked(data, Vector2i(61, 52)) and Movement.is_blocked(data, Vector2i(61, 53)), "the wall and its face block")
	var door: WorldItems.Outcome = Building.build(data, feet, inv, 1, Vector2i(62, 52))
	r.expect(door.ok(), "a door next to it refused: %s" % door.why)
	for e2: EditLog.WorldEdit in door.edits:
		EditLog.apply_to_data(data, e2)
	placed += 1 if door.ok() else 0
	r.expect(Movement.is_blocked(data, Vector2i(62, 52)), "a closed door blocks")
	var opened: WorldItems.Outcome = Building.toggle_door(data, feet, Vector2i(62, 52))
	for e3: EditLog.WorldEdit in opened.edits:
		EditLog.apply_to_data(data, e3)
	r.expect(opened.ok() and not Movement.is_blocked(data, Vector2i(62, 52)) and not Movement.is_blocked(data, Vector2i(62, 53)),
		"an open door and its face let through")
	var cost_in: int = Building.cost_at(data, Vector2i(61, 52))
	var cost_out: int = Building.cost_at(data, trees[0] + Vector2i(1, 0)) if not trees.is_empty() else 0
	r.expect(cost_in < cost_out, "cheaper in the light (%d) than outside (%d)" % [cost_in, cost_out])
	var down: WorldItems.Outcome = Building.demolish(data, feet, inv, Vector2i(61, 52))
	r.expect(down.ok() and down.item == &"stone_wall", "right-click takes the wall down: %s" % down.why)
	for e6: EditLog.WorldEdit in down.edits:
		EditLog.apply_to_data(data, e6)
	r.expect(data.has_floor_piece(Vector2i(61, 52)) and not Movement.is_blocked(data, Vector2i(61, 52)),
		"the floor piece stays under the wall taken down (M7-rf)")
	var up: WorldItems.Outcome = Building.demolish(data, feet, inv, Vector2i(61, 52))
	for e7: EditLog.WorldEdit in up.edits:
		EditLog.apply_to_data(data, e7)
	r.expect(up.ok() and up.item == &"stone_floor" and not data.has_floor_piece(Vector2i(61, 52)),
		"a second right-click takes the floor piece up (M7-rf): %s" % up.why)
	var logs: int = 0
	if not trees.is_empty():
		var t: Vector2i = trees[0]
		var forest: Forest = Forest.new(data)
		forest.regrow_ticks = 3
		var axe: Inventory = Inventory.new()
		axe.add(&"axe", 1)
		var at: Vector2 = Arena.spawn_feet(t + Vector2i(0, 1))
		var res: Forest.Result = null
		for i: int in Config.TREE_CHOP_HITS:
			res = forest.chop(at, axe, &"axe", t)
			for e4: EditLog.WorldEdit in res.edits:
				EditLog.apply_to_data(data, e4)
		r.expect(res != null and res.felled and data.get_value(WorldData.Layer.PLACEABLE, t) == WorldData.PLACEABLE_STUMP,
			"felled in %d swings: a stump" % Config.TREE_CHOP_HITS)
		logs = axe.count_of(&"log")
		r.expect_eq(logs, Config.TREE_LOGS, "logs from a tree")
		for i2: int in 3:
			for e5: EditLog.WorldEdit in forest.step():
				EditLog.apply_to_data(data, e5)
		r.expect_eq(data.get_value(WorldData.Layer.PLACEABLE, t), WorldData.PLACEABLE_TREE, "the stump grows back")
	r.expect(data.blocked_grid_fresh(), "perf [7]: after the floor, wall, door and tree edits the kept blocked bytes match a fresh build")
	r.fields.append("build=%d/%d/%d trees=%d/%d" % [placed, cost_in, cost_out, trees.size(), logs])


## M8a: money, the merchant beside the seed-1 altar, a buy and a sale, no recipe that adds worth (see the header).
static func _check_shop(r: Report) -> void:
	var def: ItemDB.ItemDef = ItemDB.get_def(ItemDB.MONEY)
	r.expect(def != null and def.is_money() and def.stack_max == Config.STACK_MONEY and Config.STACK_MONEY <= 255
		and ItemIcons.texture_for(ItemDB.MONEY) != null, "the money item (kind, stack, icon)")
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	for e: EditLog.WorldEdit in Merchant.settle_edits(data):
		EditLog.apply_to_data(data, e)
	var at: Vector2i = Merchant.tile_of(data)
	r.expect_eq(at, Merchant.preferred_tile(data), "the merchant on his preferred tile beside the seed's altar")
	r.expect(Movement.is_blocked(data, at) and Farming.in_light(data, at), "he blocks and stands in the light")
	var shop: Shop = Shop.new()
	var inv: Inventory = Inventory.new()
	inv.add(ItemDB.MONEY, 20)
	inv.add(&"stone_a", 5)
	var bought: Shop.Deal = shop.buy(inv, 0)
	r.expect(bought.ok() and inv.count_of(&"potion_healing") == 1, "a healing potion bought: %s" % bought.why)
	var sold: Shop.Deal = shop.sell(inv, 1, false)
	r.expect(sold.ok() and sold.money == Shop.pays_for(&"stone_a"), "a stone sold: %s" % sold.why)
	var adds: int = 0
	for rec: Crafting.Recipe in Crafting.recipes():
		var inputs: int = 0
		for ing: Crafting.Ingredient in rec.inputs:
			inputs += ing.count * Shop.pays_for(ing.item)
		var made: int = Shop.pays_for(rec.repair) if rec.is_repair() else rec.out_count * Shop.pays_for(rec.output)
		if made > inputs:
			adds += 1
	r.expect_eq(adds, 0, "recipes that make a thing worth more than its inputs")
	r.fields.append("shop=%d,%d/%d/%d" % [at.x, at.y, Shop.offers().size(), Shop.money_in(inv)])


## M9a: the skill kit: every class has four slots, the slice's fifteen skills are named and the five identity skills built; on a
## bare map with threat on, the near-cursor pick takes the ally nearest the cursor, damage turns a heretic onto its dealer, the
## paladin's taunt forces it onto him and the miner's slam pushes it away. Field `skills=<built>/<named> pick=<ok> taunt=<n>
## slam=<px pushed>`. M9b: every weapon skill and signature built; a rockfall strike lands after its warning (damage, stun), the
## oath's ward softens a knife hit, a healing mist pulse heals: ` rock=<damage>/<stun ticks> ward=<HP taken of 12> mist=<HP>`.
static func _check_skills(r: Report) -> void:
	var named: Dictionary[StringName, bool] = {}
	for c: String in Config.CLASSES:
		for slot: int in SkillState.SLOT_COUNT:
			var id: StringName = Skills.kit_skill(c, slot)
			if not id.is_empty():
				named[id] = true
		r.expect(Skills.built(Skills.kit_skill(c, Skills.Slot.IDENTITY)), "%s's identity skill built" % c)
	r.expect_eq(named.size(), 15, "the slice's named skills (● R42 count)")
	var d: WorldData = WorldData.new(Vector2i(40, 30))
	d.map_id = Config.MAP_DUNGEON
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	var pal: Player = Player.new()
	pal.setup(d, "paladin", Vector2(200, 200))
	var arc: Player = Player.new()
	arc.setup(d, "archer", Vector2(240, 200))
	var both: Array[Player] = [pal, arc]
	var pick: bool = Skills.pick_ally(both, pal, arc.sim_position + Vector2(4, -10), 112.0) == arc
	r.expect(pick, "the near-cursor pick")
	var h: HereticSim = a.spawn_heretic(Vector2(210, 160))
	a.hit_heretic(h, 10, arc.get_instance_id())
	r.expect(a.pick_target(h, both) == arc, "damage turns the heretic onto its dealer")
	var taunted: int = a.taunt(pal, Skills.num_f(Skills.TAUNT, "radius_px"), Skills.num_i(Skills.TAUNT, "taunt_ticks"))
	r.expect(taunted == 1 and a.pick_target(h, both) == pal, "the taunt forces it onto the paladin")
	arc.teleport(h.pos + Vector2(0, 25))
	var before: float = h.pos.distance_to(arc.sim_position)
	a.slam(arc, Skills.num_f(Skills.GROUND_SLAM, "radius_px"), 1, Skills.num_f(Skills.GROUND_SLAM, "push_px"))
	var pushed: float = h.pos.distance_to(arc.sim_position) - before
	r.expect(pushed > 0.0, "the slam pushes it away")
	# M9b: every slot's skill built; a rockfall lands after its warning (damage + stun), the oath halves a hit, a mist heals.
	for c2: String in Config.CLASSES:
		for slot2: int in [Skills.Slot.WEAPON, Skills.Slot.SIGNATURE]:
			r.expect(Skills.built(Skills.kit_skill(c2, slot2)), "%s's %s skill built" % [c2, Skills.SLOT_NAMES[slot2]])
	var foe: HereticSim = a.spawn_heretic(Vector2(400, 400))
	var nobody: Array[Player] = []
	a.add_strike(Arena.StrikeKind.ROCKS, foe.pos, Skills.num_f(Skills.ROCKFALL, "radius_px"), Skills.num_i(Skills.ROCKFALL, "delay_ticks"),
		Skills.num_i(Skills.ROCKFALL, "damage"), Skills.num_i(Skills.ROCKFALL, "stun_ticks"), pal.get_instance_id())
	for t: int in Skills.num_i(Skills.ROCKFALL, "delay_ticks"):
		a.step(nobody)
	var rock: int = Config.HERETIC_HP - foe.hp
	var stun_left: int = foe.stun_ticks
	r.expect(rock == Skills.num_i(Skills.ROCKFALL, "damage") and foe.stunned(), "the rockfall lands after its warning: damage and a stun")
	pal.skills_on = true
	pal.skills.add_ward(Skills.num_i(Skills.GUARDIAN_OATH, "ward_pct"), 60)
	var hp0: int = pal.vitals.hp
	pal.take_hit(Config.HERETIC_DAMAGE)
	var warded: int = hp0 - pal.vitals.hp
	r.expect(warded < Config.HERETIC_DAMAGE, "the oath's ward softens a hit")
	arc.teleport(Vector2(560, 80))  # out of every heretic's sight
	arc.vitals.hp = 50
	a.add_zone(Arena.ZoneKind.MIST, arc.sim_position, 32.0, 30, 30, Skills.num_i(Skills.HEALING_MIST, "heal_hp"), 0)
	var near: Array[Player] = [arc]
	for t2: int in 30:
		a.step(near)
	var mist: int = arc.vitals.hp - 50
	r.expect(mist == Skills.num_i(Skills.HEALING_MIST, "heal_hp"), "the mist heals")
	pal.free()
	arc.free()
	r.fields.append("skills=%d/%d pick=%s taunt=%d slam=%.0f rock=%d/%d ward=%d mist=%d" % [Config.SKILLS.size(), named.size(), str(pick),
		taunted, pushed, rock, stun_left, warded, mist])


## M10a: the group prayer on the seed-1 surface: the nine lamp spots hold the altar picture's 81 flame pixels; a cleric with faith
## taps in the circle with two others there (it starts), they tap to join, the nine turns go round (the cleric and the first ally
## answer right, the second wrong), the end gives all three zeal (6 lamps, three: 21%) and spends the cost; a sword hit at that zeal;
## a meditation's small zeal. Field `prayer=<lit>/<participants>/<zeal %> faith=<spent> zeal_hit=<sword damage> meditate=<zeal %>`.
static func _check_prayer(r: Report) -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var flames: Image = Altar.flame_image()
	var in_spots: int = 0
	for f: Vector2i in Config.PRAYER_LAMP_FLAMES:
		for y: int in Altar.FLAME_SIZE.y:
			for x: int in Altar.FLAME_SIZE.x:
				if flames.get_pixelv(f + Vector2i(x, y)).a8 > 0:
					in_spots += 1
	r.expect_eq(in_spots, 81, "the lamp spots hold the 81 flame pixels")
	var pr: Prayer = Prayer.new()
	pr.setup(d, Config.DEFAULT_SEED)
	var ps: Array[Player] = []
	var classes: PackedStringArray = ["cleric", "paladin", "archer"]
	for i: int in 3:
		var p: Player = Player.new()
		p.setup(d, classes[i], Arena.spawn_feet(Vector2i(62 + i, 49)))
		p.skills_on = true
		ps.append(p)
	ps[0].skills.resource = 100
	var none: Array[HereticSim] = []
	var started: bool = pr.tap(ps[0], ps, none).ok() and pr.running()
	var joined: bool = pr.tap(ps[1], ps, none).ok() and pr.tap(ps[2], ps, none).ok()
	r.expect(started and joined and pr.members.size() == 3, "a cleric starts in the circle, two join")
	var guard: int = 0
	while pr.running() and guard < 3000:
		var lamp: int = pr.current_lamp()
		for p2: Player in ps:
			var key: Vector2i = Vector2i.ZERO
			if lamp >= 0 and pr.turn_ticks == 9 and pr.turn_owner == p2.get_instance_id():
				key = Prayer.DIR_VECTORS[(pr.directions[lamp] + (2 if p2 == ps[2] else 0)) % 4]
			p2.begin_tick()
			p2.step_frame(NetProtocol.InputFrame.new(0, key), 1.0 / Config.NET_TICK_RATE)
		pr.step(ps)
		guard += 1
	var res: Prayer.Result = pr.last
	var lit: int = res.lit if res != null else -1
	var count: int = res.participants if res != null else -1
	r.expect(lit == 6 and count == 3, "nine turns round three: six lit")
	var zeal: int = ps[1].skills.zeal_pct
	r.expect(zeal == Prayer.zeal_pct(6, 3) and ps[0].skills.zealous() and ps[2].skills.zealous(), "every participant's zeal")
	var spent: int = 100 - ps[0].skills.resource
	r.expect_eq(spent, Config.PRAYER_FAITH_COST, "the faith spent")
	var open: WorldData = WorldData.new(Vector2i(40, 30))
	open.map_id = Config.MAP_DUNGEON
	var a: Arena = Arena.new()
	a.setup(open, 1)
	a.spawning = false
	ps[1].setup(open, "paladin", Vector2(200, 200))
	ps[1].skills.add_zeal(zeal, 100)
	var h: HereticSim = a.spawn_heretic(Vector2(218, 200))
	a.player_attack(ps[1], &"sword", Combat.aim_code(Vector2.RIGHT))
	var hit: int = Config.HERETIC_HP - h.hp
	r.expect_eq(hit, Prayer.zeal_hit(Combat.attack_for(&"sword").damage, zeal), "a sword hit at that zeal")
	var med: Player = Player.new()
	med.setup(d, "miner", Arena.spawn_feet(Vector2i(63, 49)))
	med.skills_on = true
	var solo: Array[Player] = [med]
	r.expect(pr.tap(med, solo, none).ok(), "anyone meditates")
	for t: int in Config.MEDITATE_TICKS:
		pr.step(solo)
	var meditated: int = med.skills.zeal_pct
	r.expect_eq(meditated, Config.MEDITATE_ZEAL_PCT, "a meditation's small zeal")
	for p3: Player in ps:
		p3.free()
	med.free()
	r.fields.append("prayer=%d/%d/%d faith=%d zeal_hit=%d meditate=%d" % [lit, count, zeal, spent, hit, meditated])


## M11a: the surface's herd fills to its caps from its own stream (twice the same), a walking player sets a hare off and a kill's drops
## go by the class of the killing blow (a bare arena, an arrow's damage on a hare and a deer). Field `herd=<alive>/<kinds> hunt=<archer's
## items>/<anyone else's items>`.
static func _check_hunt(r: Report) -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var a: Creatures = Creatures.new()
	a.setup(data, Config.DEFAULT_SEED)
	var b: Creatures = Creatures.new()
	b.setup(data, Config.DEFAULT_SEED)
	var want: int = 0
	for kind: StringName in Config.CREATURES:
		want += Creatures.cap_of(kind)  # M11b: the rare kinds too (the rare zone)
	r.expect_eq(a.alive_count(), want, "creatures at the start")
	var same: bool = a.list.size() == b.list.size()
	for i: int in mini(a.list.size(), b.list.size()):
		same = same and a.list[i].pos == b.list[i].pos and a.list[i].kind == b.list[i].kind
	r.expect(same, "the same seed spawns the same creatures")
	var archer: Player = Player.new()
	archer.setup(data, Config.HUNTER_CLASS, data.altar_center_px())
	var miner: Player = Player.new()
	miner.setup(data, "miner", data.altar_center_px())
	var got: Array[int] = []
	for p: Player in [archer, miner]:
		var h: CreatureSim = a.list[0]
		a.hit(h, h.hp, p.get_instance_id())
		var items: int = 0
		for e: EditLog.WorldEdit in a.take_edits():
			r.expect(ItemDB.has(e.drop.item), "a kill's drop is an item")
			items += e.drop.count
		got.append(items)
		for i: int in Config.CREATURE_CORPSE_TICKS:
			a.step([] as Array[Player])
	r.expect(got[0] > got[1], "the archer's kill yields more than anyone else's")
	archer.free()
	miner.free()
	r.fields.append("herd=%d/%d hunt=%d/%d" % [want, Config.CREATURES.size(), got[0], got[1]])


## M11b: the generated surface has its rare zone with the three rare kinds in it, a snare takes a hurt one (one snare out, the material
## in, the entry registered), and a world's collection starts empty. Field `rare_zone=<x>,<y>/<r> rare=<n> capture=<snares left>/<material>
## collection=<n>/<total>`.
static func _check_collection(r: Report) -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	data.collection = Collection.new()
	var herd: Creatures = Creatures.new()
	herd.setup(data, Config.DEFAULT_SEED)
	r.expect(data.rare_zone != null, "the surface has a rare zone")
	if data.rare_zone == null:
		return
	r.expect_eq(data.collection.count(), 0, "a new world's collection is empty")
	var rare: int = 0
	for c: CreatureSim in herd.list:
		if c.rare():
			rare += 1
			r.expect(data.rare_zone.holds(c.pos), "%s lives in the zone" % c.kind)
	r.expect_eq(rare, 3, "the rare creatures")
	var fox: CreatureSim = null
	for c2: CreatureSim in herd.list:
		if c2.kind == &"lamp_fox":
			fox = c2
	var archer: Player = Player.new()
	archer.setup(data, Config.HUNTER_CLASS, fox.pos + Vector2(Config.CAPTURE_TEST_NEAR_PX, 0.0))
	archer.inventory.add(Capture.SNARE, 2)
	fox.hp = 1
	r.expect_eq(Capture.refusal(archer, fox), "", "a hurt rare creature in reach may be snared")
	var landed: Capture.Landed = Capture.land(archer, herd, fox.id)
	r.expect(landed.ok(), "the snare takes it: %s" % landed.why)
	r.expect(herd.by_id(fox.id) == null, "the creature is gone")
	r.expect(data.collection.has(&"take_lamp_fox"), "its entry is registered")
	var snares: int = archer.inventory.count_of(Capture.SNARE)
	var material: int = archer.inventory.count_of(Config.RARE_MATERIAL)
	r.expect(snares == 1 and material == Config.CAPTURE_MATERIAL_COUNT, "one snare out, the material in")
	archer.free()
	r.fields.append("rare_zone=%s rare=%d capture=%d/%d collection=%d/%d" % [data.rare_zone.describe(), rare, snares, material,
		data.collection.count(), data.collection.there_are()])


## 2-3 (R77): the corrupted saint of seed 1 in the second dungeon: its room and pillars, asleep, a scatter that leaves pools, half damage on one
## and whole off it, the kill: its relic, its flag (not the leader's), its pools gone; 2-4c: a session's arena (logging) gets the same saint.
static func _check_saint(r: Report) -> void:
	var d: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, Config.DEFAULT_SEED)
	a.spawning = false
	a.kinds_on = true
	a.logging = true
	var hosted: BossFight = BossFight.new()
	hosted.setup_for(a, Config.MAP_DUNGEON2, Config.DEFAULT_SEED)
	r.expect(hosted.saint() and hosted.sim != null and d.boss_fight == hosted, "2-4c: a session's arena gets the saint, on its map's data")
	a.logging = false
	a.boss = BossFight.new()
	a.boss.setup_saint(a, Config.DEFAULT_SEED)
	var f: BossFight = a.boss
	if not r.expect(f.sim != null and f.pillars.size() >= roundi(Config.BOSS_PILLARS["min_count"]), "R77: the saint and its pillars on seed 1"):
		return
	r.expect_eq(f.room.room, DungeonGen.boss2_room(Config.DEFAULT_SEED), "R77: in the kept room")
	r.expect(hosted.site().describe() == f.site().describe(), "2-4c: the session's saint has the same room, home and pillars")
	r.expect(d.content_hash() == DungeonGen.GOLDEN_HASH2, "R77: nothing of it in the map's tiles")
	var p: Player = Player.new()
	p.setup(d, "paladin", f.sim.home + Vector2(0, 20))
	var players: Array[Player] = [p]
	a.step(players)
	r.expect(f.sim.awake(), "R77: a player in its room wakes it")
	f.frozen = true
	f.begin_attack(BossSim.Attack.SCATTER, p, players)
	for t: int in BossSim.attack_int(BossSim.Attack.SCATTER, "telegraph") + 1:
		a.step(players)
	var pools: int = a.saint_pools()
	r.expect_eq(pools, BossSim.attack_int(BossSim.Attack.SCATTER, "circles"), "R77: a pool under every circle")
	f.sim.pos = a.pools[0].pos
	var on: int = f.hit(20, p.get_instance_id())
	a.cleanse_pools(f.sim.pos, 400.0)
	var off: int = f.hit(20, p.get_instance_id())
	r.expect(on == 10 and off == 20, "R77: half damage on a pool, whole off it")
	f.hit(f.sim.hp_max, p.get_instance_id())
	r.expect(not f.sim.alive() and d.progress.boss2_defeated and not d.progress.boss_defeated, "R77: killed, its own flag")
	r.expect_eq(p.inventory.count_of(Config.SAINT_RELIC), 1, "R77: one relic of the saint")
	r.fields.append("saint=%dx%d pillars=%d hp=%d pools=%d on_pool=%d/%d art=%s" % [f.room.room.size.x, f.room.room.size.y, f.pillars.size(),
		f.sim.hp_max, pools, on, off, ResourceLoader.exists(SaintArt.DIR + "saint_f01_walk.png")])
	p.free()


## M12a: the seed-1 boss room (not the shrine's or the arrival room, its pillars blocking with no tile edit: the dungeon still hashes golden),
## the art it brings (candA 56x64 with 109 flame px, the heretic flames' strips), the relic item and its icon, a cleave's telegraph (no
## damage a tick before, its damage on the tick), a kill's relic (one player: one), and the altar upgrade raising the light to tier 1's
## radius. Output `boss=<room x>,<y>/<w>x<h>/<pillars> cleave=<ticks>/<damage> relic=<n> tier1=<radius px>`.
static func _check_boss(r: Report) -> void:
	var built: Array = DungeonGen.build(Config.DEFAULT_SEED)
	var dungeon: WorldData = built[0]
	var gen: DungeonGen.Layout = built[1]
	var room: BossRoom.Layout = BossRoom.for_seed(Config.DEFAULT_SEED)
	if not r.expect(room.has_room(), "M12a: a boss room on seed 1"):
		return
	r.expect(room.room_index != gen.shrine_room and room.room_index != gen.arrival_room, "M12a: not the shrine's or the arrival room")
	r.expect(room.pillars.size() >= 3 and room.pillars.size() <= 4, "M12a: 3 or 4 pillars")
	dungeon.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(dungeon, Config.DEFAULT_SEED)
	a.spawning = false
	a.threat_on = true
	a.boss = BossFight.new()
	a.boss.setup(a, Config.DEFAULT_SEED)
	r.expect_eq(dungeon.content_hash(), DungeonGen.GOLDEN_HASH, "M12a: the dungeon hashes golden with the fight on it")
	r.expect(Movement.is_blocked(dungeon, room.pillars[0]), "M12a: a pillar blocks")
	r.expect_eq(Altar.LIT_UP1.get_size(), Vector2(56, 64), "M12a: candA 56x64")
	# Measured with the game's own rule (LightGen.emissive_mask, Config.FLAME_MIN_LUMA): the 9 lamps' 81 px and 16 of the candles'.
	r.expect_eq(LightGen.count_opaque(Altar.tier_flame_image(1)), 97, "M12a: candA's 9 lamps and 4 candles")
	r.expect_eq(FixtureView.HERETIC_FLAME_LARGE.get_size(), Vector2(40, 13), "M12a: the large heretic flame strip")
	r.expect_eq(FixtureView.HERETIC_FLAME_SMALL.get_size(), Vector2(25, 8), "M12a: the small heretic flame strip")
	r.expect_eq(LeaderArt.pillar(0).get_size(), Vector2(PillarArt.SIZE), "M12a: the pillar picture")
	var icon: Texture2D = ItemIcons.texture_for(Config.BOSS_RELIC)
	r.expect(icon != null and icon.get_width() == 16, "M12a: the relic's icon")
	var p: Player = Player.new()
	p.setup(dungeon, "paladin", a.boss.sim.home + Vector2(0, 20))
	var players: Array[Player] = [p]
	a.step(players)
	r.expect(a.boss.sim.awake(), "M12a: a player in its room wakes it")
	a.boss.begin_attack(BossSim.Attack.CLEAVE, p, players)
	var tele: int = BossSim.strike_tick(BossSim.Attack.CLEAVE)
	for t: int in tele - 1:
		p.begin_tick()
		p.step_frame(NetProtocol.InputFrame.new(), Config.NET_TICK)
		a.step(players)
	r.expect_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "M12a: no damage before the telegraph ends")
	p.begin_tick()
	p.step_frame(NetProtocol.InputFrame.new(), Config.NET_TICK)
	a.step(players)
	var cleave: int = Config.PLAYER_HP_MAX - p.vitals.hp
	r.expect_eq(cleave, BossSim.attack_int(BossSim.Attack.CLEAVE, "damage"), "M12a: the cleave on its tick")
	a.boss.frozen = true
	a.boss.hit(a.boss.sim.hp_max, p.get_instance_id())
	var relics: int = p.inventory.count_of(Config.BOSS_RELIC)
	r.expect(not a.boss.sim.alive() and dungeon.progress.boss_defeated and relics == 1, "M12a: killed, the flag, one relic")
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	surface.progress = dungeon.progress
	var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(Config.ALTAR_UPGRADE), "paladin", p.inventory, surface.progress)
	r.expect(o.ok() and p.inventory.count_of(Config.BOSS_RELIC) == 0, "M12a: the upgrade takes the relic")
	var radius: float = SafeZone.for_world(surface).radius
	r.expect_eq(radius, float(Config.ALTAR_TIER_RADIUS_TILES[1] * Config.TILE), "M12a: tier 1's light")
	p.free()
	r.fields.append("boss=%d,%d/%dx%d/%d cleave=%d/%d relic=%d tier1=%d" % [room.room.position.x, room.room.position.y, room.room.size.x,
		room.room.size.y, room.pillars.size(), tele, cleave, relics, roundi(radius)])


## 2-3 (● gameplay-design §7 R79): silver from ore to the sword and the armour at the anvil, what they do, and the saint's relic raising a tier-1
## altar with the corruption at its new light's edge going clean. Field `altar2=<light px>/<tiles cleansed> silver=<sword>/<knife through it>/
## <steady>`.
static func _check_altar2(r: Report) -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	d.progress = WorldProgress.new()
	var inv: Inventory = Inventory.new()
	inv.add(&"ore_silver", 10)
	inv.add(&"planks", 1)
	inv.add(Config.SAINT_RELIC, 1)
	for i: int in 10:
		r.expect(Crafting.craft(Crafting.recipe(&"ingot_silver"), "paladin", inv, d.progress, d).ok(), "R79: silver smelts")
	for id: StringName in [&"sword_t2", &"armor_t2"]:
		r.expect(Crafting.craft(Crafting.recipe(id), "paladin", inv, d.progress, d).ok(), "R79: %s at any altar tier" % id)
	var sword: int = Gear.attack_damage(ItemStack.new(&"sword_t2", 1, 0), Combat.attack_for(&"sword_t2").damage)
	r.expect_eq(sword, 28, "R79: the silver sword")
	inv.wear(ItemStack.new(&"armor_t2", 1, 0))
	var knife: int = Gear.after_armor(Config.HERETIC_DAMAGE, inv)
	r.expect_eq(knife, 9, "R79: a knife through the silver armour")
	inv.wear(ItemStack.new(&"hat_t2", 1, 0))
	r.expect_eq(Gear.after_armor(Config.HERETIC_DAMAGE, inv), 7, "and with its hat, as it was before there were hats")
	var up: Crafting.Recipe = Crafting.recipe(Config.ALTAR_UPGRADE2)
	r.expect_eq(Crafting.craft(up, "paladin", inv, d.progress, d).why, Crafting.WHY_TIER_LOW, "R79: not from tier 0")
	d.progress.raise_altar()
	var c: Vector2i = Aim.feet_cell(d.altar_center_px()) + Vector2i(13, 0)  # past the light, within a crop's reach of it
	d.layers[WorldData.Layer.CORRUPTION][c.y * d.size.x + c.x] = 1
	var o: Crafting.Outcome = Crafting.craft(up, "paladin", inv, d.progress, d)
	var radius: float = SafeZone.for_world(d).radius
	r.expect(o.ok() and inv.count_of(Config.SAINT_RELIC) == 0 and o.cleansed.has(c), "R79: the saint's relic raises it and cleans the edge")
	r.expect_eq(radius, float(12 * Config.TILE), "R79: tier 2's light")
	r.fields.append("altar2=%d/%d silver=%d/%d/%s" % [roundi(radius), o.cleansed.size(), sword, knife, Gear.steady(inv)])


static func _check_light(r: Report) -> void:
	var zone: SafeZone = SafeZone.for_world(SurfaceGen.generate(Config.DEFAULT_SEED))
	var img: Image = LightGen.zone_light_image(zone, LightGen.Edge.HARD, 0)
	var size: int = LightGen.texture_size(zone)
	var origin: Vector2i = LightGen.texture_origin(zone)
	var data: PackedByteArray = img.get_data()
	var mismatches: int = 0
	for y: int in size:
		for x: int in size:
			var inside: bool = zone.is_in_safe_zone(Vector2(origin + Vector2i(x, y)) + Vector2(0.5, 0.5))
			if inside != (data[(y * size + x) * 4 + 3] == 255):
				mismatches += 1
	r.expect_eq(mismatches, 0, "light texels different from the safe-zone rule")
	r.expect_eq(LightGen.count_opaque(Altar.flame_image()), 81, "flame mask pixels")
	r.fields.append("zone=%s/%d light=%dx%d" % [zone.center, roundi(zone.radius), size, size])


## Session pieces: the physics tick the net code assumes, the transports (ENet works in this build:
## a host on a free loopback port opens and closes; Steam follows GodotSteam), the wire format,
## the late join world snapshot (zstd in this build: packed, chunked, received, same world), the
## real player cap, and the Net node in main.tscn.
static func _check_net(r: Report) -> void:
	r.expect_eq(int(Engine.physics_ticks_per_second), Config.NET_TICK_RATE, "physics ticks per second")
	r.expect_eq(Config.NET_TICK_RATE % Config.NET_STATE_HZ, 0, "state batches on whole ticks")
	var enet: NetTransport = Transports.make("enet")
	r.expect(enet != null and enet.is_available(), "ENet transport unavailable")
	var steam: NetTransport = Transports.make("steam")
	r.expect(steam != null and steam.is_available() == (ClassDB.class_exists(&"SteamMultiplayerPeer")
		and Engine.has_singleton("Steam")), "Steam transport availability")
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")  # loopback only: no firewall prompt
	var err: Error = peer.create_server(0, 1)
	r.expect_eq(err, OK, "ENet host on a free loopback port")
	if err == OK:
		r.fields.append("enet_port=%d" % peer.host.get_local_port())
	peer.close()
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	s.slot = 8
	s.pos = Vector2(987.0, 804.000366)
	s.facing = RigData.Dir.WEST
	s.walking = true
	s.ack = 123456
	var batch: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(77,
		[s] as Array[NetProtocol.PlayerState]))
	r.expect(batch.ok and batch.tick == 77 and batch.states.size() == 1 and batch.states[0].same_as(s),
		"state batch round trip")
	var world: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	world.drops[1] = WorldData.Drop.new(1, &"stone_a", 5, ItemDB.Grade.NONE, Vector2i(808, 840))  # M2b: drops travel too
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(world)
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		rx.add(packed.chunk(i))
	var received: WorldData = rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size,
		packed.world_md5)
	r.expect(received != null and received.content_hash() == world.content_hash() and received.drops.size() == 1,
		"world snapshot round trip (with a drop): %s" % rx.error)
	var frame: NetProtocol.InputFrame = NetProtocol.InputFrame.new(9, Vector2i(1, -1))
	frame.look = RigData.Dir.EAST
	frame.op = NetProtocol.Op.PICKUP
	frame.cell = Vector2i(61, 50)
	var inputs: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([frame] as Array[NetProtocol.InputFrame]))
	r.expect(inputs.ok and inputs.frames.size() == 1 and inputs.frames[0].same_request(frame) and inputs.frames[0].look == frame.look,
		"input frame with a request round trip (M2b)")
	# M3b: maps on the wire.
	s.map = Config.MAP_DUNGEON
	var dbatch: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(78, [s] as Array[NetProtocol.PlayerState]))
	r.expect(dbatch.ok and dbatch.states[0].map == Config.MAP_DUNGEON, "state with its map round trip (M3b)")
	var travel: NetProtocol.InputFrame = NetProtocol.InputFrame.new(10, Vector2i.ZERO)
	travel.op = NetProtocol.Op.TRAVEL
	travel.map = Config.MAP_DUNGEON
	travel.cell = Vector2i(37, 14)
	var tp: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([travel] as Array[NetProtocol.InputFrame]))
	r.expect(tp.ok and tp.frames[0].same_request(travel) and tp.frames[0].map == Config.MAP_DUNGEON, "travel request round trip (M3b)")
	var edit: Array = EditLog.decode_one(EditLog.encode_one(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(42, 15), 0), 9,
		Config.MAP_DUNGEON))
	var edit_map: int = edit[2]
	r.expect_eq(edit_map, Config.MAP_DUNGEON, "edit names its map (M3b)")
	var entry: NetProtocol.MapEntry = NetProtocol.MapEntry.new()
	entry.map = Config.MAP_DUNGEON
	entry.packed_size = 300
	entry.chunk_count = 1
	entry.state = s
	var eb: NetProtocol.MapEntry = NetProtocol.decode_map_entry(NetProtocol.encode_map_entry(entry))
	r.expect(eb.ok and eb.map == Config.MAP_DUNGEON and eb.state.same_as(s), "map entry round trip (M3b)")
	r.fields.append("snapshot=%dB/%dB" % [packed.bytes.size(), packed.raw_size])
	var roster: Roster = Roster.new(Config.MAX_PLAYERS, true)  # M13b: the 9-player structure needs duplicates (the test flag)
	for i: int in Config.MAX_PLAYERS:
		roster.admit(i + 1, Config.CLASSES[i % Config.CLASSES.size()])
	r.expect(roster.is_full() and roster.admit(100, "miner") == -1, "a tenth player is refused")
	var main: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var has_net: bool = false
	if main != null:
		var state: SceneState = main.get_state()
		for i: int in state.get_node_count():
			if state.get_node_name(i) == &"Net":
				has_net = true
	r.expect(has_net, "main.tscn has no Net node")
	_check_net_combat(r, s)
	_check_net_potions(r, s)
	_check_net_fields(r)
	_check_net_builds(r)
	_check_net_shop(r)
	_check_net_skills(r)  # M9c
	_check_net_prayer(r)  # M10b
	_check_saves(r)  # M13b
	r.fields.append("net=v%d" % NetProtocol.VERSION)


## M13a / M13b: a world file and a character file written and read back (in memory: nothing is written to disk), a character on the wire
## (the sheet a joiner sends before its hello) and the ● R54 class rule (Roster): one player per class, a leaver frees its class.
## Fields: save=<world file>B/<character file>B, sheet=<B>, class_rule=<admitted>/<refused as taken>/<admitted after a leave>.
static func _check_saves(r: Report) -> void:
	var live: WorldSave.Live = WorldSave.Live.new()
	live.name = "smoke"
	live.maps = {Config.MAP_SURFACE: SurfaceGen.generate(Config.DEFAULT_SEED), Config.MAP_DUNGEON: DungeonGen.generate(Config.DEFAULT_SEED)}
	var file: PackedByteArray = WorldSave.capture(live)
	var back: WorldSave.Saved = WorldSave.read(file)
	r.expect(back.ok() and back.maps[Config.MAP_SURFACE].content_hash() == SurfaceGen.GOLDEN_HASH
		and back.maps[Config.MAP_DUNGEON].content_hash() == DungeonGen.GOLDEN_HASH, "world file round trip: %s" % back.error)
	var inv: Inventory = Inventory.new()
	inv.add(&"money", 37)
	inv.add(&"wild_healing", 3, ItemDB.Grade.FINE)
	inv.add_stack(ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 50))
	inv.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 40)
	inv.seen[&"armor_t1"] = true
	var sheet: CharacterSave.Sheet = CharacterSave.from_inventory("smoke", "archer", inv)
	var cfile: PackedByteArray = CharacterSave.encode(sheet)
	var cback: CharacterSave.Result = CharacterSave.read(cfile)
	r.expect(cback.ok() and cback.character.class_id == "archer" and cback.character.money() == 37 and cback.character.item_count() == 3
		and cback.character.armor != null and cback.character.armor.durability == 40 and cback.character.seen == sheet.seen,
		"character file round trip: %s" % cback.error)
	var wire: PackedByteArray = NetProtocol.encode_sheet(sheet)
	var got: NetProtocol.SheetMsg = NetProtocol.decode_sheet(wire)
	var same_seen: bool = got.seen.size() == sheet.seen.size()
	for id: StringName in sheet.seen:
		same_seen = same_seen and got.seen.has(id)  # the wire's bits come in ItemDB order, the file's names sorted
	r.expect(got.ok and got.class_id() == "archer" and got.to_sheet().money() == 37 and got.armor != null and got.armor.durability == 40
		and same_seen and got.name == "smoke", "character on the wire round trip: %s" % got.why)
	var rule: Roster = Roster.new()
	var admitted: int = 0
	for i: int in Config.CLASSES.size():
		if rule.admit(i + 1, Config.CLASSES[i]) >= 0:
			admitted += 1
	var refused: int = 0
	for c: String in Config.CLASSES:
		if rule.refusal_for(c) == NetProtocol.Refusal.CLASS_TAKEN:
			refused += 1
	rule.release(3)
	var again: int = 1 if rule.admit(99, Config.CLASSES[2]) >= 0 else 0
	r.expect(admitted == Config.CLASSES.size() and refused == Config.CLASSES.size() and again == 1, "one player per class (● R54)")
	r.fields.append("save=%dB/%dB sheet=%dB class_rule=%d/%d/%d" % [file.size(), cfile.size(), wire.size(), admitted, refused, again])


## M4b: combat on the wire: a frame's dash, F held and a USE's aim, a state's vitals block, a map's enemy
## batch from a real arena drawn by a client's NetCombat where the host has it, shot events.
static func _check_net_combat(r: Report, s: NetProtocol.PlayerState) -> void:
	var use: NetProtocol.InputFrame = NetProtocol.InputFrame.new(11, Vector2i(-1, 0))
	use.dash = true
	use.interact = true
	use.op = NetProtocol.Op.USE
	use.slot = Config.START_WEAPON_SLOT
	use.cell = Vector2i(40, 30)
	use.aim = 173
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([use] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames[0].same_request(use) and up.frames[0].dash and up.frames[0].interact and up.frames[0].aim == 173,
		"a frame's dash, F held and a USE's aim round trip (M4b)")
	var v: Vitals = Vitals.new()
	v.hp = 30
	v.life = Vitals.Life.DOWN
	v.life_ticks = 77
	v.revive_ticks = 12
	s.vitals = v
	var vb: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(79, [s] as Array[NetProtocol.PlayerState]))
	r.expect(vb.ok and vb.states[0].same_as(s) and vb.states[0].vitals != null and vb.states[0].vitals.life == Vitals.Life.DOWN,
		"a state's vitals block round trip (M4b)")
	s.vitals = null
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var arena: Arena = Arena.new()
	arena.setup(d, Config.DEFAULT_SEED)
	var feet: Vector2 = DungeonGen.arrival_point(d) + Vector2(40, 16)
	var h: HereticSim = arena.spawn_heretic(feet)
	h.state = HereticSim.State.ATTACK
	h.state_ticks = 12
	h.hp = 26
	var payload: PackedByteArray = NetProtocol.encode_enemies(500, Config.MAP_DUNGEON, arena.shrine_hp_now(), arena.enemy_states(500))
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_DUNGEON, d)
	var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(payload)
	nc.on_batch(b, payload, true)
	nc.sample(500.0, 6.0)
	var shown: HereticSim = nc.arena.heretics[0] if nc.arena.heretics.size() == 1 else null
	r.expect(b.ok and shown != null and shown.pos == feet and shown.hp == 26 and shown.state == HereticSim.State.ATTACK
		and shown.state_ticks == 12 and nc.arena.shrine_hp == Config.SHRINE_HP,
		"an enemy batch drawn by a client where the host has it, its wind-up at once (M4b)")
	var shot: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	shot.id = 9
	shot.item = &"bow"
	shot.owner = 1
	shot.tick = 499
	shot.pos = feet
	shot.aim = 0
	var se: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON, [shot] as Array[NetProtocol.ShotEvent]))
	r.expect(se.ok and se.events.size() == 1 and se.events[0].same_as(shot), "shot events round trip (M4b)")
	r.fields.append("combat_wire=%dB" % payload.size())


## M6b: potions on the wire: THROW and CRAFT frames, a state's effects block, a host's thrown potion (its events
## flown by a client where the host has it), a poisoned heretic drawn with its flag.
static func _check_net_potions(r: Report, s: NetProtocol.PlayerState) -> void:
	var throw: NetProtocol.InputFrame = NetProtocol.InputFrame.new(21, Vector2i.ZERO)
	throw.op = NetProtocol.Op.THROW
	throw.slot = 1
	throw.cell = Vector2i(40, 31)
	throw.aim = 64
	throw.throw_to = Vector2(648, 520)
	var craft: NetProtocol.InputFrame = NetProtocol.InputFrame.new(22, Vector2i.ZERO)
	craft.op = NetProtocol.Op.CRAFT
	craft.recipe = Crafting.index_of(&"potion_poison_fine")
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([throw, craft] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames.size() == 2 and up.frames[0].same_request(throw) and up.frames[1].same_request(craft),
		"a THROW and a CRAFT round trip (M6b)")
	var v: Vitals = Vitals.new()
	v.buff_pct = Config.BUFF_SPEED_PCT[ItemDB.Grade.FINE]
	v.buff_ticks = 100
	v.poison_damage = Config.POISON_DAMAGE[ItemDB.Grade.COMMON]
	v.poison_ticks = 50
	v.poison_timer = 7
	s.vitals = v
	var state_bytes: int = NetProtocol.state_size(s)
	var vb: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(80, [s] as Array[NetProtocol.PlayerState]))
	r.expect(vb.ok and vb.states[0].same_as(s) and state_bytes == NetProtocol.STATE_SIZE + NetProtocol.VITALS_SIZE + NetProtocol.EFFECTS_SIZE,
		"a state's effects block round trip (M6b)")
	s.vitals = null
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var arena: Arena = Arena.new()
	arena.setup(surface, Config.DEFAULT_SEED)
	arena.spawning = false
	arena.logging = true
	var at: Vector2 = Arena.spawn_feet(Vector2i(40, 30))
	var h: HereticSim = arena.spawn_heretic(at)
	var thrower: Player = Player.new()
	thrower.setup(surface, "herbalist", at + Vector2(-60, 0))
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, surface)
	var no_players: Array[Player] = []
	var off: int = 0
	var flying: int = 0
	var wire: int = 0
	arena.now = 1000
	var f: Arena.Flask = arena.throw_potion(thrower, &"potion_poison", ItemDB.Grade.FINE, Combat.body_centre(at), 3)
	for t: int in 40:
		arena.now = 1000 + t
		arena.step(no_players)
		if not arena.shot_events.is_empty():
			var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, arena.shot_events)
			wire += bytes.size() - 2
			nc.on_shots(NetProtocol.decode_shots(bytes))
			arena.shot_events.clear()
		if not f.done:
			flying += 1
			var tr: NetCombat.FlaskTrack = nc.flasks.get(f.id, null)
			if tr == null or tr.pos_at(float(arena.now)) != f.pos:
				off += 1
	r.expect(flying > 5 and off == 0 and h.poisoned() and nc.flask_events == 2,
		"a thrown potion's events: the client flies it on the host's points (%d ticks, %d off), it breaks on the heretic (M6b)" % [
		flying, off])
	var payload: PackedByteArray = NetProtocol.encode_enemies(1040, Config.MAP_SURFACE, 0, arena.enemy_states(1040))
	nc.on_batch(NetProtocol.decode_enemies(payload), payload, true)
	nc.sample(1040.0, 6.0)
	r.expect(nc.arena.heretics.size() == 1 and nc.arena.heretics[0].poisoned() and nc.poisoned_seen.has(h.id),
		"a poisoned heretic is drawn poisoned by a client (M6b)")
	thrower.free()
	r.fields.append("potion_wire=%dB/%dB" % [state_bytes, wire])


## M5c: farming, purification and the altar on the wire: the three new requests on frames, a state with the channel in
## its action bits and the carrier bit, a host farm's edits (a crop growing and withering after the altar left) applied to
## a client's copy of the world through the edit encoding.
static func _check_net_fields(r: Report) -> void:
	var ch: NetProtocol.InputFrame = NetProtocol.InputFrame.new(31, Vector2i.ZERO)
	ch.op = NetProtocol.Op.CHANNEL
	var lift: NetProtocol.InputFrame = NetProtocol.InputFrame.new(32, Vector2i.ZERO)
	lift.op = NetProtocol.Op.ALTAR_LIFT
	lift.cell = Vector2i(62, 47)
	lift.interact = true
	var put: NetProtocol.InputFrame = NetProtocol.InputFrame.new(33, Vector2i.ZERO)
	put.op = NetProtocol.Op.ALTAR_PLACE
	put.cell = Vector2i(50, 47)
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([ch, lift, put] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames.size() == 3 and up.frames[0].channel and up.frames[1].same_request(lift)
		and up.frames[2].same_request(put), "CHANNEL, ALTAR_LIFT and ALTAR_PLACE round trip (M5c)")
	var st: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	st.slot = 2
	st.pos = Vector2(968.0, 254.0)
	st.channel = 77
	st.carrying = true
	var bytes: PackedByteArray = NetProtocol.encode_states(90, [st] as Array[NetProtocol.PlayerState])
	var back: NetProtocol.StateBatch = NetProtocol.decode_states(bytes)
	var state_bytes: int = bytes.size() - NetProtocol.STATE_HEADER
	r.expect(back.ok and back.states[0].same_as(st) and state_bytes == NetProtocol.STATE_SIZE,
		"a channelling carrier's state round trips in %d B (M5c)" % state_bytes)
	var host: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var client: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var farm: Farm = Farm.new(host)
	farm.stage_ticks_base = 2
	var soil: Vector2i = Vector2i(-1, -1)
	for y: int in host.size.y:
		for x: int in host.size.x:
			if soil.x < 0 and Farming.is_tilled(host, Vector2i(x, y)) and Farming.in_light(host, Vector2i(x, y)):
				soil = Vector2i(x, y)
	var edit_bytes: int = 0
	var index: int = 0
	var crop: Farming.Field = Farming.Field.new(Farming.KIND_HEALING, 0, true, false)
	var seed_edit: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, soil, crop.value())
	var all: Array[EditLog.WorldEdit] = [seed_edit]
	EditLog.apply_to_data(host, seed_edit)
	farm.sync_cell(soil)
	for t: int in 12:
		all.append_array(_applied(host, farm.step()))
	all.append_array(_applied(host, AltarMove.pickup_edits(host)))
	all.append_array(_applied(host, farm.step()))
	for e: EditLog.WorldEdit in all:
		var wire: PackedByteArray = EditLog.encode_one(e, index, Config.MAP_SURFACE)
		edit_bytes = wire.size()
		var decoded: Array = EditLog.decode_one(wire)
		var got: EditLog.WorldEdit = decoded[1]
		EditLog.apply_to_data(client, got)
		index += 1
	var f: Farming.Field = Farming.field_at(client, soil)
	r.expect(f != null and f.ripe() and f.withered and client.content_hash() == host.content_hash() and not client.altar_rect.has_area(),
		"a farm's growth and its withering once the altar left reach a client's world as edits (M5c: %s)" % (
		f.describe() if f != null else "none"))
	r.fields.append("fields_wire=%dB/%dB" % [state_bytes, edit_bytes])


## M7c: stations, gear, the chest, building and trees on the wire: the four new requests round trip, an inventory with a
## worn tier-1 sword and the armour, and a host world with a built wall, an open door, a stump, an anvil and a chest holding
## something reaches a client as the snapshot (the same hash) and the edits after it (a chest slot, the door closing).
## M7-rf (protocol v9): the wall stands on a floor piece in the snapshot, and a floor piece laid under the open door is an
## edit (the floor piece layer) before the door closes on it.
static func _check_net_builds(r: Report) -> void:
	var frames: Array[NetProtocol.InputFrame] = []
	for op: int in [NetProtocol.Op.DEMOLISH, NetProtocol.Op.DOOR, NetProtocol.Op.ARMOR, NetProtocol.Op.CHEST]:
		var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(40 + frames.size(), Vector2i.ZERO)
		f.op = op
		f.cell = Vector2i(61, 61) if op != NetProtocol.Op.ARMOR else Vector2i.ZERO  # ARMOR names a slot, no tile
		f.slot = 3 if op == NetProtocol.Op.ARMOR or op == NetProtocol.Op.CHEST else 0  # DEMOLISH and DOOR carry no slot
		f.chest_take = op == NetProtocol.Op.CHEST
		if op == NetProtocol.Op.DEMOLISH:
			f.piece = Building.piece_code(Building.STONE_WALL)  # M7-rf review: the piece its sender saw on top
		frames.append(f)
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs(frames))
	var same: bool = up.ok and up.frames.size() == frames.size()
	for i: int in frames.size():
		same = same and up.frames[i].same_request(frames[i])
	r.expect(same, "DEMOLISH, DOOR, ARMOR and CHEST round trip (M7c)")
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	inv.stack_at(0).durability = 57
	inv.wear(ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 33))
	var inv_bytes: PackedByteArray = NetProtocol.encode_inventory(inv, 5)
	var ib: NetProtocol.InventoryState = NetProtocol.decode_inventory(inv_bytes)
	r.expect(ib.ok and ib.stacks[0] != null and ib.stacks[0].durability == 57 and ib.armor != null and ib.armor.durability == 33,
		"an inventory with durability and the armour round trips (M7c)")
	var host: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var tree: Vector2i = Forest.tree_cells(host)[0]
	for e: EditLog.WorldEdit in [Building.edit_for(Building.STONE_FLOOR, Vector2i(66, 56)),
			Building.edit_for(Building.STONE_WALL, Vector2i(66, 56)),
			EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(64, 56), Walls.pack(Walls.KIND_DOOR_OPEN, 0)),
			EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_STUMP),
			EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(62, 51), WorldData.PLACEABLE_ANVIL),
			EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(63, 51), WorldData.PLACEABLE_ANVIL)]:
		EditLog.apply_to_data(host, e)
	host.put_placeable(Rect2i(62, 44, 3, 1), WorldData.PLACEABLE_CHEST)
	host.chest_at(Vector2i(62, 44)).slots[2] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 9)
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(host)
	var client: WorldData = WorldSnapshot.unpack(packed.bytes, packed.raw_size)
	r.expect(client != null and client.content_hash() == host.content_hash(),
		"a built world (wall, open door, stump, anvil, a chest holding a worn sword) reaches a client as its snapshot (M7c)")
	if client == null:
		return
	var later: Array[EditLog.WorldEdit] = [EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 2, null),
		Building.edit_for(Building.STONE_FLOOR, Vector2i(64, 56)),
		EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(64, 56), Walls.pack(Walls.KIND_DOOR, 0))]
	var edit_bytes: int = 0
	for i: int in later.size():
		EditLog.apply_to_data(host, later[i])
		var wire: PackedByteArray = EditLog.encode_one(later[i], i, Config.MAP_SURFACE)
		edit_bytes += wire.size()
		var got: Array = EditLog.decode_one(wire)
		var ge: EditLog.WorldEdit = got[1]
		EditLog.apply_to_data(client, ge)
	r.expect(client.content_hash() == host.content_hash() and Walls.is_door(client, Vector2i(64, 56))
		and not Walls.is_open_door(client, Vector2i(64, 56)) and client.chest_at(Vector2i(62, 44)).is_empty(),
		"a chest slot edit and the door closing follow (M7c)")
	r.expect(client.has_floor_piece(Vector2i(66, 56)) and Walls.is_built(client, Vector2i(66, 56))
		and client.has_floor_piece(Vector2i(64, 56)) and Walls.is_door(client, Vector2i(64, 56)),
		"a wall and a door each on a floor piece: one in the snapshot, one through an edit (M7-rf, v9)")
	r.fields.append("builds_wire=%dB/%dB/%dB" % [inv_bytes.size(), packed.bytes.size(), edit_bytes])


## M8b: the merchant and his shop on the wire (protocol v10): BUY and SELL round trip, and a host world with the merchant beside
## the altar and a holy water sold reaches a client as its snapshot (the same hash: the stock is in it) and the next buy's shop
## stock edit after it.
static func _check_net_shop(r: Report) -> void:
	var buy: NetProtocol.InputFrame = NetProtocol.InputFrame.new(50, Vector2i.ZERO)
	buy.op = NetProtocol.Op.BUY
	buy.cell = Vector2i(67, 50)
	buy.slot = 2
	var sell: NetProtocol.InputFrame = NetProtocol.InputFrame.new(51, Vector2i.ZERO)
	sell.op = NetProtocol.Op.SELL
	sell.cell = Vector2i(67, 50)
	sell.slot = 5
	sell.sell_all = true
	NetProtocol.seen_in(sell, ItemStack.new(&"potion_healing", 3, 2))  # M8 review: what the sender shows in the slot
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([buy, sell] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames.size() == 2 and up.frames[0].same_request(buy) and up.frames[1].same_request(sell)
		and up.frames[1].sell_all and up.frames[1].item_index == ItemDB.index_of(&"potion_healing") and up.frames[1].grade == 2,
		"BUY and SELL round trip (M8b; M8 review: the SELL names the item and grade seen)")
	var host: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	host.shop = Shop.new()
	for e: EditLog.WorldEdit in Merchant.settle_edits(host):
		EditLog.apply_to_data(host, e)
	var inv: Inventory = Inventory.new()
	inv.add(ItemDB.MONEY, 100)
	var d: Shop.Deal = host.shop.buy(inv, 2)
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(host)
	var client: WorldData = WorldSnapshot.unpack(packed.bytes, packed.raw_size)
	r.expect(d.ok() and client != null and client.content_hash() == host.content_hash() and client.shop != null
		and client.shop.stock_bytes() == host.shop.stock_bytes() and Merchant.tile_of(client) == Merchant.tile_of(host),
		"a host world with the merchant and a holy water sold reaches a client as its snapshot (M8b)")
	if client == null:
		return
	var later: Shop.Deal = host.shop.buy(inv, 2)
	var wire: PackedByteArray = EditLog.encode_one(EditLog.WorldEdit.shop_stock(2, later.left), 0, Config.MAP_SURFACE)
	var got: Array = EditLog.decode_one(wire)
	var ge: EditLog.WorldEdit = got[1]
	r.expect(later.ok() and ge != null and EditLog.apply_to_data(client, ge) and client.content_hash() == host.content_hash()
		and client.shop.left_at(2) == 0, "the next buy's shop stock edit follows: sold out on both (M8b)")
	var buy_bytes: int = NetProtocol.OP_SIZES[NetProtocol.Op.BUY] + 2
	var sell_bytes: int = NetProtocol.OP_SIZES[NetProtocol.Op.SELL] + 2
	r.fields.append("shop_wire=%dB/%dB/%dB/%dB" % [buy_bytes, sell_bytes, wire.size(), packed.bytes.size()])


## M9c: the class skills on the wire (protocol v11): a SKILL request and a THROW carry the cursor in whole px; a host arena's skills
## (a paladin's taunt and crushing blow on a heretic, an arrow rain on its way, a healing mist, the oath's ward) reach a client as
## shot events and batch marks, and its mirror holds them as the host has them on the same tick; the owner's skills message round
## trips. Field `skills_wire=<a SKILL request>B/<the skills message>B/<a heretic in a batch>B/<this tick's skill events>B
## landed=<skills landed> events=<events drawn>`.
static func _check_net_skills(r: Report) -> void:
	var skill: NetProtocol.InputFrame = NetProtocol.InputFrame.new(60, Vector2i.ZERO)
	skill.op = NetProtocol.Op.SKILL
	skill.skill_slot = Skills.Slot.SIGNATURE
	skill.cell = Vector2i(40, 31)
	skill.aim = 99
	skill.cursor = Vector2(700.4, 513.6)
	var throw: NetProtocol.InputFrame = NetProtocol.InputFrame.new(61, Vector2i.ZERO)
	throw.op = NetProtocol.Op.THROW
	throw.slot = 2
	throw.cursor = Vector2(-3.4, 1200.5)
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([skill, throw] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames.size() == 2 and up.frames[0].same_request(skill) and up.frames[0].skill_slot == Skills.Slot.SIGNATURE
		and up.frames[0].cursor == Vector2(700, 514) and up.frames[0].aim == 99 and up.frames[1].cursor == Vector2(-3, 1201),
		"a SKILL and a THROW carry the cursor in whole px (M9c)")
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var arena: Arena = Arena.new()
	arena.setup(surface, Config.DEFAULT_SEED)
	arena.spawning = false
	arena.logging = true
	arena.threat_on = true
	var at: Vector2 = Arena.spawn_feet(Vector2i(40, 30))
	var h: HereticSim = arena.spawn_heretic(at)
	var pal: Player = Player.new()
	pal.skills_on = true
	pal.setup(surface, "paladin", at + Vector2(-20, 0), RigData.Dir.EAST)
	pal.skills.resource = 100
	var arc: Player = Player.new()
	arc.skills_on = true
	arc.setup(surface, "archer", at + Vector2(-40, 30), RigData.Dir.EAST)
	arc.skills.resource = 60
	var herb: Player = Player.new()
	herb.skills_on = true
	herb.setup(surface, "herbalist", at + Vector2(-40, -30), RigData.Dir.EAST)
	herb.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 3)
	var party: Array[Player] = [pal, arc, herb]
	arena.slots = {pal.get_instance_id(): 0, arc.get_instance_id(): 1, herb.get_instance_id(): 2}
	arena.now = 2000
	var landed: int = 0
	for q: Array in [[pal, Skills.TAUNT], [pal, Skills.CRUSHING_BLOW], [pal, Skills.GUARDIAN_OATH], [arc, Skills.ARROW_RAIN],
			[herb, Skills.HEALING_MIST]]:
		var who: Player = q[0]
		var id: StringName = q[1]
		who.action_aim = Combat.aim_code(at - who.sim_position)
		who.action_target = at
		who.action_slot = Config.START_WEAPON_SLOT
		var got: Skills.Landed = Skills.land(who, id, arena, party, arena.slot_of(who.get_instance_id()))
		if got.ok():
			landed += 1
	arena.step(party)
	arena.announce_skill_events()
	var events: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, arena.shot_events)
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, surface)
	nc.local_slot = 1
	var se: NetProtocol.ShotEvents = NetProtocol.decode_shots(events)
	nc.on_shots(se)
	var batch: PackedByteArray = NetProtocol.encode_enemies(arena.now, Config.MAP_SURFACE, 0, arena.enemy_states(arena.now))
	nc.on_batch(NetProtocol.decode_enemies(batch), batch, true)
	var positions: Dictionary[int, Vector2] = {0: pal.sim_position, 1: arc.sim_position, 2: herb.sim_position}
	nc.sample(float(arena.now), 0.0, positions)
	var same: bool = nc.arena.bursts.size() == arena.bursts.size() and nc.arena.strikes.size() == arena.strikes.size() \
		and nc.arena.zones.size() == arena.zones.size()
	for i: int in mini(nc.arena.bursts.size(), arena.bursts.size()):
		same = same and nc.arena.bursts[i].age == arena.bursts[i].age and nc.arena.bursts[i].kind == arena.bursts[i].kind
	for i: int in mini(nc.arena.strikes.size(), arena.strikes.size()):
		same = same and nc.arena.strikes[i].age == arena.strikes[i].age and nc.arena.strikes[i].delay == arena.strikes[i].delay
	for i: int in mini(nc.arena.zones.size(), arena.zones.size()):
		same = same and nc.arena.zones[i].age == arena.zones[i].age and nc.arena.zones[i].pos == arena.zones[i].pos
	var shown: HereticSim = nc.arena.heretics[0] if nc.arena.heretics.size() == 1 else null
	r.expect(landed == 5 and se.ok and same and shown != null and shown.stunned() and shown.taunted() and h.stunned() and h.taunted()
		and nc.ward_at(0, float(arena.now)).y > 0,
		"a host arena's skills reach a client as events and marks, drawn as the host has them (M9c: %d landed)" % landed)
	var st: SkillState = SkillState.new()
	st.resource = 42
	st.start_cooldown(Skills.Slot.SIGNATURE, 1200)
	var msg: PackedByteArray = NetProtocol.encode_skills(2000, st, true, true)
	var k: NetProtocol.SkillsState = NetProtocol.decode_skills(msg)
	r.expect(k.ok and k.state.same_clock(st) and k.moving and k.alive, "the owner's skills message round trips (M9c)")
	for p: Player in party:
		p.free()
	r.fields.append("skills_wire=%dB/%dB/%dB/%dB landed=%d events=%d" % [NetProtocol.OP_SIZES[NetProtocol.Op.SKILL] + 2, msg.size(),
		NetProtocol.ENEMY_SIZE, events.size() - 2, landed, se.events.size()])


## M10b: the prayer on the wire (protocol v12): PRAY and ANSWER round trip; a host's prayer of three on the seed-1 surface (answers
## by request, SessionHost's mode: the cleric right 30 ticks into each of its turns, the paladin right 100 ticks into them (past the
## 90-tick window, inside the lag allowance), the archer wrong), whose wire events round trip; an answer to a past turn is refused.
## Field `prayer_wire=<PRAY>B/<ANSWER>B/<one prayer's events>B/<a turn's events>B lit=<lamps> lag=<allowance ticks>`.
static func _check_net_prayer(r: Report) -> void:
	var pray: NetProtocol.InputFrame = NetProtocol.InputFrame.new(80, Vector2i.ZERO)
	pray.op = NetProtocol.Op.PRAY
	var ans: NetProtocol.InputFrame = NetProtocol.InputFrame.new(81, Vector2i.ZERO)
	ans.op = NetProtocol.Op.ANSWER
	ans.prayer_no = 3
	ans.turn = 4
	ans.answer = Prayer.Dir.DOWN
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([pray, ans] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames.size() == 2 and up.frames[0].same_request(pray) and up.frames[1].same_request(ans),
		"PRAY and ANSWER round trip (M10b)")
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var pr: Prayer = Prayer.new()
	pr.setup(d, Config.DEFAULT_SEED)
	pr.answers_from_keys = false
	pr.lag_ticks = Config.PRAYER_ANSWER_LAG_TICKS
	var ps: Array[Player] = []
	var slots: Dictionary[int, int] = {}
	var classes: PackedStringArray = ["cleric", "paladin", "archer"]
	for i: int in 3:
		var p: Player = Player.new()
		p.setup(d, classes[i], Arena.spawn_feet(Vector2i(62 + i, 49)))
		p.skills_on = true
		ps.append(p)
		slots[p.get_instance_id()] = i
	ps[0].skills.resource = 100
	var none: Array[HereticSim] = []
	var wire: Array[NetProtocol.PrayerEvent] = []
	var answer_at: PackedInt32Array = [30, 100, 30]
	var past_refused: String = ""
	for i2: int in 3:
		pr.tap(ps[i2], ps, none)
		_wire_prayer(pr, slots, wire)
	var guard: int = 0
	while pr.running() and guard < 4000:
		var owner: int = slots.get(pr.turn_owner, -1)
		if pr.current_lamp() >= 0 and owner >= 0 and pr.turn_ticks + 1 == answer_at[owner]:
			var dir: int = pr.directions[pr.turn] if owner != 2 else (pr.directions[pr.turn] + 2) % 4
			pr.submit(pr.turn_owner, pr.number(), pr.turn, dir)
		if pr.turn == 3 and pr.turn_ticks == 1 and past_refused.is_empty():
			past_refused = pr.submit(ps[0].get_instance_id(), pr.number(), 0, Prayer.Dir.UP)
		pr.step(ps)
		_wire_prayer(pr, slots, wire)
		guard += 1
	var lit: int = pr.last.lit if pr.last != null else -1
	r.expect(lit == 6 and pr.last.zeal_pct == Prayer.zeal_pct(6, 3) and past_refused == Prayer.WHY_TURN_OVER,
		"a host's prayer of three: the paladin's answers 100 ticks in are taken (lag allowance), the archer's wrong: 6 lit; an answer " +
		"to a past turn refused (%s)" % past_refused)
	var bytes: PackedByteArray = NetProtocol.encode_prayer(wire)
	var back: NetProtocol.PrayerEvents = NetProtocol.decode_prayer(bytes)
	var same: bool = back.ok and back.events.size() == wire.size()
	for i3: int in mini(back.events.size(), wire.size()):
		same = same and back.events[i3].describe() == wire[i3].describe()
	r.expect(same and wire.size() == 1 + 2 + 2 * Config.PRAYER_TURNS + 1, "its %d events round trip (start, two joins, nine turns " % [
		wire.size()] + "and results, the end; M10b)")
	for p2: Player in ps:
		p2.free()
	var turn_bytes: int = NetProtocol.PRAYER_EVENT_SIZES[NetProtocol.PrayerEvent.Kind.TURN] \
		+ NetProtocol.PRAYER_EVENT_SIZES[NetProtocol.PrayerEvent.Kind.RESULT]
	r.fields.append("prayer_wire=%dB/%dB/%dB/%dB lit=%d lag=%d" % [NetProtocol.OP_SIZES[NetProtocol.Op.PRAY] + 2,
		NetProtocol.OP_SIZES[NetProtocol.Op.ANSWER] + 2, bytes.size() - 1, turn_bytes, lit, Config.PRAYER_ANSWER_LAG_TICKS])


## M11c: hunting on the wire (protocol v13): a CAPTURE round trip, a batch of every creature of the caps, the collection message, the rare
## zone and the collection through a snapshot of the seed-1 surface (the same world hash on the other side; a generated world's stays
## golden). Field `wild_wire=<CAPTURE>B/<a creature>B/<a batch at the caps>B/<the collection message naming every row>B zone_snapshot=<bytes they add>B`.
static func _check_net_wild(r: Report) -> void:
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(90, Vector2i.ZERO)
	f.op = NetProtocol.Op.CAPTURE
	f.slot = 1
	f.cell = Vector2i(40, 40)
	f.capture_id = 7
	var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame]))
	r.expect(up.ok and up.frames.size() == 1 and up.frames[0].same_request(f), "CAPTURE round trips (M11c)")
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	r.expect_eq(data.content_hash(), SurfaceGen.GOLDEN_HASH, "the generated world has no zone or collection yet")
	var bare: int = WorldSnapshot.raw_bytes(data).size()
	var herd: Creatures = Creatures.new()
	herd.setup(data, Config.DEFAULT_SEED)
	var states: Array[NetProtocol.CreatureState] = []
	for c: CreatureSim in herd.list:
		states.append(NetProtocol.creature_of(c, NetProtocol.NO_SLOT))
	var batch: PackedByteArray = NetProtocol.encode_creatures(1234, states)
	var back: NetProtocol.CreatureBatch = NetProtocol.decode_creatures(batch)
	var same: bool = back.ok and back.tick == 1234 and back.creatures.size() == states.size()
	for i: int in mini(back.creatures.size(), states.size()):
		same = same and back.creatures[i].id == states[i].id and back.creatures[i].kind == states[i].kind \
			and back.creatures[i].pos.distance_to(states[i].pos) <= 0.5 / NetProtocol.CREATURE_POS_UNITS + 0.001
	r.expect(same, "a batch of the caps round trips, each creature within the wire's quarter px")
	data.collection = Collection.new()
	data.collection.put_test(5, 9)
	var col: NetProtocol.CollectionState = NetProtocol.decode_collection(NetProtocol.encode_collection(data.collection))
	r.expect(col.ok and col.bits == Collection.bits_from(31) and col.kills == 9, "the collection's block of a snapshot round trips")
	var told: PackedByteArray = NetProtocol.encode_rows(data.collection, Collection.all_rows())  # format-29: the message, every row of the table
	var rows: NetProtocol.RowsState = NetProtocol.decode_rows(told)
	var copy: Collection = Collection.new()
	r.expect(rows.ok and copy.take_rows(rows.kills, rows.chosen, rows.rows, rows.registered, rows.counts) and copy.describe() == data.collection.describe(),
		"the collection message round trips")
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(data)
	var got: WorldData = WorldSnapshot.decode_raw(raw)
	r.expect(got != null and got.content_hash() == data.content_hash() and got.rare_zone.describe() == data.rare_zone.describe() \
		and got.collection.describe() == data.collection.describe(), "the zone and the collection come with the surface's snapshot")
	r.fields.append("wild_wire=%dB/%dB/%dB/%dB zone_snapshot=%dB" % [NetProtocol.OP_SIZES[NetProtocol.Op.CAPTURE] + 2, NetProtocol.CREATURE_SIZE,
		batch.size(), told.size(), raw.size() - bare])


## M12c: wire v14 on a host-side fight (an arena with its events on): the seed-1 dungeon's snapshot brings the boss site to a client's NetCombat,
## which draws the host's fight from its batch and events: a cleave's telegraph at its age, a pillar broken by the miner (its dust, its debris on
## the boss: 12% of its max HP, its rubble), the kill (dead, one relic for the one player) and the world message's tier after the altar upgrade.
## Field `boss_wire=<the boss block>B/<an attack event>B/<a bolt>B/<a circle>B/<a pillar event>B/<the world message>B site=<the site in the
## snapshot>B boss_net=<hp drawn>/<hp host>/<pillar looks drawn>:<host> relic=<n> tier=<n>`.
static func _check_net_boss(r: Report) -> void:
	var dungeon: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	dungeon.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(dungeon, Config.DEFAULT_SEED)
	a.logging = true
	a.boss = BossFight.new()
	a.boss.setup(a, Config.DEFAULT_SEED)
	var bare: int = WorldSnapshot.raw_bytes(DungeonGen.generate(Config.DEFAULT_SEED)).size()
	var got: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(dungeon))
	r.expect(got != null and got.boss_site != null and got.content_hash() == DungeonGen.GOLDEN_HASH, "M12c: the dungeon's snapshot brings the boss site (golden hash)")
	if got == null or got.boss_site == null:
		return
	var site: int = WorldSnapshot.raw_bytes(dungeon).size() - bare
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_DUNGEON, got)
	r.expect(nc.boss != null and nc.arena.boss != null and got.blockers.size() == dungeon.blockers.size(), "M12c: a client's mirror fight, its pillars blocking")
	var f: BossFight = a.boss
	var p: Player = Player.new()
	p.setup(dungeon, "miner", f.sim.home + Vector2(0, 24))
	p.inventory.add(Mining.PICKAXE, 1)
	var players: Array[Player] = [p]
	var t: int = 100
	t = _boss_steps(a, nc, players, t, 1)
	f.begin_attack(BossSim.Attack.CLEAVE, p, players)
	_boss_feed(a, nc, t)
	t = _boss_steps(a, nc, players, t, 10)
	nc.sample(float(t), SessionClient.interp_delay_ticks())
	var drawn: BossSim = nc.arena.boss.sim
	r.expect(drawn.state == BossSim.State.ATTACK and drawn.attack == BossSim.Attack.CLEAVE and drawn.state_ticks == f.sim.state_ticks,
		"M12c: the client draws the cleave's telegraph at the host's age (%d)" % f.sim.state_ticks)
	f.frozen = true
	t = _boss_steps(a, nc, players, t, 60)
	f.set_pillar_hits(0, BossFight.Pillar.hits_per_state() * 3 - 1)
	f.sim.pos = f.pillars[0].centre() + Vector2(8, 4)
	f.blow(0, p.get_instance_id(), true)
	_boss_feed(a, nc, t)
	var hp0: int = f.sim.hp
	t = _boss_steps(a, nc, players, t, roundi(Config.BOSS_PILLARS["telegraph_ticks"]) + 2)
	nc.sample(float(t), SessionClient.interp_delay_ticks())
	r.expect(f.pillars[0].fallen and hp0 - f.sim.hp == maxi(ceili(f.sim.hp_max * Config.BOSS["debris_damage_pct"] / 100.0), 1)
		and nc.boss.debris_on_boss == 1 and nc.boss.last.hp == f.sim.hp and nc.boss.looks() == SessionHost._looks(f)
		and not got.blockers.has(f.pillars[0].tile), "M12c: the miner's pillar falls on the boss on both sides (12%, rubble walkable)")
	f.hit(f.sim.hp, p.get_instance_id())
	t = _boss_steps(a, nc, players, t, 12)
	nc.sample(float(t), SessionClient.interp_delay_ticks())
	var relics: int = p.inventory.count_of(Config.BOSS_RELIC)
	r.expect(not f.sim.alive() and nc.arena.boss.sim.state == BossSim.State.DEAD and relics == 1 and dungeon.progress.boss_defeated,
		"M12c: killed: drawn dead, one relic, the flag")
	var progress: WorldProgress = WorldProgress.new()
	var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(Config.ALTAR_UPGRADE), "miner", p.inventory, progress)
	var world_bytes: PackedByteArray = NetProtocol.encode_world(progress, t, DayClock.new(), 0)
	var world: NetProtocol.WorldState = NetProtocol.decode_world(world_bytes)
	r.expect(o.ok() and world.ok and world.tier == 1, "M12c: the upgrade's tier in the world message")
	var sizes: PackedInt32Array = []
	for kind: int in [NetProtocol.ShotEvent.Kind.BOSS_ATTACK, NetProtocol.ShotEvent.Kind.BOLT, NetProtocol.ShotEvent.Kind.CIRCLE,
			NetProtocol.ShotEvent.Kind.PILLAR]:
		sizes.append(NetProtocol.boss_event_size(kind))
	r.fields.append("boss_wire=%dB/%dB/%dB/%dB/%dB/%dB site=%dB boss_net=%d/%d/%s:%s relics=%d tier=%d" % [NetProtocol.BOSS_SIZE, sizes[0], sizes[1],
		sizes[2], sizes[3], world_bytes.size(), site, nc.boss.last.hp if nc.boss.last != null else -1, f.sim.hp, nc.boss.looks(),
		SessionHost._looks(f), relics, world.tier])
	p.free()


## M12c: arena `a`'s batch with its boss block and its events since the last call at host tick `tick`, into client combat `nc`.
static func _boss_feed(a: Arena, nc: NetCombat, tick: int) -> void:
	var batch: PackedByteArray = NetProtocol.encode_enemies(tick, Config.MAP_DUNGEON, a.shrine_hp_now(), a.enemy_states(tick),
		NetProtocol.boss_of(a.boss, tick))
	nc.on_batch(NetProtocol.decode_enemies(batch), batch, false)
	if not a.shot_events.is_empty():
		nc.on_shots(NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON, a.shot_events)))
		a.shot_events.clear()


## M12c: `n` host ticks of arena `a` from `tick` (its events and batch fed to `nc` each one). Returns the tick after them.
static func _boss_steps(a: Arena, nc: NetCombat, players: Array[Player], tick: int, n: int) -> int:
	var t: int = tick
	for i: int in n:
		t += 1
		a.now = t
		a.step(players)
		_boss_feed(a, nc, t)
	return t


## M10b: prayer `pr`'s events since the last call as the host's wire events (its players' slots `slots`) into `out`; cleared.
static func _wire_prayer(pr: Prayer, slots: Dictionary[int, int], out: Array[NetProtocol.PrayerEvent]) -> void:
	for e: Prayer.Event in pr.events:
		var slot: int = slots.get(e.who, 0)
		var ev: NetProtocol.PrayerEvent = SessionHost.wire_event(pr, e, slot)
		if ev != null:
			out.append(ev)
	pr.events.clear()


## Applies `edits` to `data` and returns them.
static func _applied(data: WorldData, edits: Array[EditLog.WorldEdit]) -> Array[EditLog.WorldEdit]:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(data, e)
	return edits
