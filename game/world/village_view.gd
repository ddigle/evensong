class_name VillageView
extends Node2D
## 2-2c (● R68, R92, R93): draws the village (world/village.gd: the front one or the oak one) of a map that holds it. The front village's tall piece the local player walks behind turns see-through (show_behind), so he sees himself, and what lies
## there (a death bag, a drop), on his own screen.
##
## The front village (old worlds): ground tiles (Village.Layout.cells), decor stamps, shade and the flat bridge lie on this node, which GameWorld
## puts above the fields and below the decals; its pieces stand in the y-sorted entities by their feet. Its two still villagers are no longer drawn.
##
## R93, the oak village: solid models (SolidArt) in the entities, listed in GameWorld's SolidStage (view3d/ draws them); its painted
## floor is VillageFloor's; the mill's sails and the smoke hang on their house; the small
## plants stand by their feet and go when something is put on their cell. Some pieces and lights belong to a plot (Village.Plot) and show
## once it stands, others (the stakes on it) until then: update_cell reads that back from the cells after every edit, here and on a session's
## client, with a short moment (_rise) when it changes. Its lamps and windows shine by the hour as the torches do (Lighting.show_daylight: by the hour; light
## only, never safety).

const ART: String = Village.DIRS[Village.Kind.FRONT]
## The plants (layout "pictures"), one set for every village that has them.
const PICTURES: String = "res://art/oak_village/pictures/%s.png"
const SETS: PackedStringArray = ["dg", "cg", "cd", "wg"]
## A piece the local player is behind: how much of it stays, how much changes a tick, the least height (feet to top, px) that hides anyone (the
## fences, benches and walls are lower), and how far round its picture it starts. PROVISIONAL (not in docs; by eye).
const BEHIND_ALPHA: float = 0.4
const BEHIND_STEP: float = 0.08
const BEHIND_MIN_PX: float = 45.0
const BEHIND_GROW_PX: float = 8.0
## The shade's colour (its alpha is the layout's) and how wide its dithered edge is (px). PROVISIONAL (art review 2026-12-11 (2), by eye:
## the north star's shadows are warm brown-black, brief §4 / §5.6, and black greyed the grass and the stream).
const SHADE_COLOR: Color = Color8(0x3f, 0x22, 0x1f)
const SHADE_EDGE_PX: float = 2.0
## Over the stream's water the shade is cool (review of quality 12-11: the warm brown made a mauve-grey band over the blue). PROVISIONAL (by eye:
## the water's deep blue-black, the same alpha).
const SHADE_WATER: Color = Color8(0x14, 0x1c, 0x2a)
## R92, R94: a village lamp's light at night and a window's or a fire's. PROVISIONAL (by eye: under the altar's light too the grass keeps its
## colour; a placed lantern's 0.95 burnt it to yellow there).
const LAMP_ENERGY: float = 0.6
const GLOW_ENERGY: float = 0.5
## R92: a plot that rises: its pieces fade in over this long, with up to this many puffs of dust at its foot. PROVISIONAL (not in docs; about as
## long as the altar's ring of light takes to pass, AltarRaise).
const RISE_SEC: float = 1.2
const RISE_PUFFS: int = 10
## R93: which plant cells keep their plants.
const PLANT_ON: Array[int] = [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_VILLAGE, WorldData.PLACEABLE_VILLAGE_FLOOR]
## What the villagers' tales bring (VillageTales): the flat picture of each one's body (Cards3D), and where in it its foot is (props.json, "origin").
const TALES: Dictionary[StringName, Texture2D] = {
	&"farmer": preload("res://art/env/scarecrow_f01.png"), &"smith": preload("res://art/env/grindstone_f01.png"),
	&"miller": preload("res://art/env/pinwheel_f01.png"),  # its sails turn in the 3D picture alone (Cards3D.WHEELS)
	&"innkeeper": preload("res://art/env/long_table_f01.png"),
}
const TALE_FOOT: Vector2 = Vector2(24, 45)
const TABLE_FOOT: Vector2 = Vector2(32, 45)
## The bell tower's stand-ins (_build_tower): how many piles of logs lie on each other at each stage, how high one is, and how far apart the shares lie (px).
const TOWER_LOGS: Array[int] = [0, 0, 1, 3, 5]
const TOWER_LOG_PX: float = 14.0
const TOWER_PILE_PX: float = 12.0


## Something drawn or lit that comes or goes with a plot (`group`: from it on, `until`: before it; &"" = always).
class Part:
	var node: CanvasItem
	var group: StringName = &""
	var until: StringName = &""
	## R93: the model it shows (null: a picture) and where that stands (world px).
	var spec: SolidArt.Spec
	var foot: Vector2 = Vector2.ZERO


var data: WorldData
## The standing pieces (children of the entities node, freed with this view's next setup), those of plots that do not stand (hidden) too.
var standing: Array[Node2D] = []
## What the villagers' tales have brought, by whose it is (none: the old one stands, where there was one), and whose old one the scene drawn here has and
## cannot take away (Town3D): then the new one does not come. `tales_on`: those that are here, with a thing of their own or in the old one (VillageTales.STAYS).
var tale_things: Dictionary[StringName, Node2D] = {}
var tales_on: Array[StringName] = []
var tales_held: Array[StringName] = []
## The tiles of those of them that F does something at (VillageTales.PRESSED), and whose each is.
var tale_tiles: Dictionary[Vector2i, StringName] = {}
var kind: int = Village.Kind.NONE
var _layout: Village.Layout
var _origin: Vector2i = Vector2i.ZERO
var _entities: Node2D
var _stage: SolidStage
var _floor: VillageFloor
## R93: what turns with the camera (SolidStage), and where the flat models lie (GameWorld puts it over the shadows).
var _seen: Array[SolidStage.Seen] = []
## Which plots stand, as shown now; what belongs to one; the pieces tall enough to hide someone; the lights (Lighting.torches').
var _raised: Dictionary[StringName, bool] = {}
var _parts: Array[Part] = []
var _tall: Array[Part] = []
var _lights: Array[PointLight2D] = []
var _burning: PackedFloat32Array = []  # show_lamps' last
## R93: the oak village's plants by map cell (their feet).
var _plants: Dictionary[Vector2i, Array] = {}
## The bell tower (Belfry) as it is shown: its stage, whose shares lie there, and what draws them.
var _tower: int = 0
var _tower_given: Array[StringName] = []
var _tower_seen: Array[SolidStage.Seen] = []
var _tower_piles: Array[Node2D] = []
var _tweens: Array[Tween] = []
var _puffs: Array[Node2D] = []
## The ground drawn by _build_ground and its sets' pictures, read by wet_at (the shade over the stream).
var _ground_layer: TileMapLayer
var _ground_images: Dictionary[int, Image] = {}
var _flat_images: Dictionary[Rect2i, Image] = {}  # the flat pieces' pictures (open_water_at)


## `lights`: where its lamps' and windows' lights go (GameWorld: Lighting.torches; null: none). `stage` and `floor_view`: what turns the oak
## village's models and what paints its floor.
func setup(p_data: WorldData, entities: Node2D, lights: Node2D = null, stage: SolidStage = null, floor_view: VillageFloor = null) -> void:
	_clear()
	data = p_data
	_entities = entities
	_stage = stage
	_floor = floor_view
	kind = Village.kind_of(data)
	_layout = Village.layout(kind)
	if kind == Village.Kind.NONE:
		return
	_origin = Village.origin_of(data)
	for p: Village.Plot in _layout.plots:
		_raised[p.id] = Village.raised(data, p.id)
	var at: Vector2 = Vector2(_origin * Config.TILE)
	if kind == Village.Kind.FRONT:
		_build_ground(_layout, at)
		_build_flat(_layout, at)
		_build_pieces(at)
	elif stage != null:
		_build_solids(at)
		_build_plants(at)
		if lights != null:
			_build_lights(at, lights)
	for part: Part in _parts:
		part.node.visible = _shown(part)


func _clear() -> void:
	settle()
	_ground_layer = null
	_ground_images.clear()
	_flat_images.clear()
	_raised.clear()
	_parts.clear()
	_tall.clear()
	_plants.clear()
	tale_things.clear()
	tales_on.clear()
	tale_tiles.clear()
	for e: SolidStage.Seen in _seen:
		_stage.drop(e)
	_seen.clear()
	_clear_tower()
	_tower_given.clear()
	for n: Node2D in _tower_piles:
		if is_instance_valid(n):
			n.free()
	_tower_piles.clear()
	for n: Node in get_children():
		n.free()
	for list: Array in [standing, _lights]:
		for v: Variant in list:
			if is_instance_valid(v):
				var n: Node = v
				n.free()
	standing.clear()
	_lights.clear()
	_burning.clear()


## The new thing of `id`'s tale (VillageTales) in the old one's place, or that one again.
func show_tale(id: StringName, on: bool) -> void:
	var plot: StringName = VillageTales.PLOT.get(id, &"")
	on = on and not tales_held.has(id) and kind != Village.Kind.NONE and VillageTales.foot(data, id).is_finite() and Village.raised(data, plot)
	if on == tales_on.has(id):
		return
	if on:
		tales_on.append(id)
	else:
		tales_on.erase(id)
	if VillageTales.stays(id, kind):
		pass  # the old one serves
	elif on:
		var thing: Node2D = Node2D.new()
		thing.name = "Tale_%s" % id
		thing.position = VillageTales.foot(data, id)
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = TALES[id]
		sp.centered = false
		sp.position = -(TABLE_FOOT if id == &"innkeeper" else TALE_FOOT)
		sp.light_mask = Config.LIGHT_LAYER_ACTORS
		thing.add_child(sp)
		_entities.add_child(thing)
		standing.append(thing)
		tale_things[id] = thing
	else:
		standing.erase(tale_things[id])
		tale_things[id].queue_free()
		tale_things.erase(id)
	if VillageTales.PRESSED.has(id):
		for c: Vector2i in VillageTales.tiles(data, id):
			if on:
				tale_tiles[c] = id
			else:
				tale_tiles.erase(c)
	for part: Part in _parts:
		if part.spec != null and part.spec.what == VillageTales.OLD_MODEL.get(id, &""):
			part.node.visible = _shown(part)


## The bell tower at the stage `p` has it at, with this stage's shares lying before it, once its site is staked out (Belfry). A stage that came while it is
## looked at rises like a house.
func show_belfry(p: WorldProgress) -> void:
	var at: int = maxi(Belfry.stage(p), 1) if kind != Village.Kind.NONE and _raised.get(Belfry.PLOT, false) else 0  # (a session's guest is not told the stage yet)
	var given: Array[StringName] = []
	if at > 0:
		given = Belfry.given_by(p)
	if at == _tower and given == _tower_given:
		return
	var rises: bool = at > _tower and _tower > 0 and is_visible_in_tree()
	if at != _tower:
		_clear_tower()
		_tower = at
		if at > 0:
			_build_tower(at)
		if rises:
			var nodes: Array[CanvasItem] = []
			nodes.assign(_tower_seen.map(func(e: SolidStage.Seen) -> CanvasItem: return e.sprite))
			_rise(_layout.plot(Belfry.PLOT), nodes)
	_tower_given = given
	for n: Node2D in _tower_piles:
		n.queue_free()
	_tower_piles.clear()
	var foot: Vector2 = Belfry.foot(data) if at > 0 else Vector2.ZERO
	for id: StringName in given:
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = ItemIcons.texture_for(Belfry.ASKS[id])
		sp.offset = Vector2(0.0, -sp.texture.get_height() / 2.0)
		sp.light_mask = Config.LIGHT_LAYER_ACTORS
		var pile: Node2D = Node2D.new()
		pile.name = "Belfry_%s" % id
		pile.position = foot + Vector2((VillagerTalk.IDS.find(id) - 1.5) * TOWER_PILE_PX, -1.0)
		pile.add_child(sp)
		_entities.add_child(pile)
		_tower_piles.append(pile)


## Stand-ins till it has pictures of its own: stakes round the site and logs piled higher at each stage, and the mill's body for the tower.
func _build_tower(at: int) -> void:
	var foot: Vector2 = Belfry.foot(data) - Vector2(0.0, Belfry.SIZE.y * Config.TILE / 2.0)
	if at > Belfry.STAGES:
		_tower_seen.append(_stage.make(&"mill", foot))
	else:
		_tower_seen.append(_stage.make(&"stakes_mill", foot, -40.0))
		for i: int in TOWER_LOGS[at]:
			_tower_seen.append(_stage.make(&"logpile", foot, float(i)))
			_tower_seen[0].hang(_tower_seen[-1].sprite, Vector3(0.0, 0.0, i * TOWER_LOG_PX))
	for e: SolidStage.Seen in _tower_seen:
		e.sprite.name = "Belfry_%d" % _tower_seen.find(e)
		_entities.add_child(e.sprite)


func _clear_tower() -> void:
	for e: SolidStage.Seen in _tower_seen:
		_stage.drop(e)
		if is_instance_valid(e.sprite):
			e.sprite.queue_free()
	_tower_seen.clear()
	_tower = 0


func _part(node: CanvasItem, group: Variant, until: Variant = "") -> Part:
	var part: Part = Part.new()
	part.node = node
	part.group = StringName(str(group))
	part.until = StringName(str(until))
	_parts.append(part)
	return part


func _shown(part: Part) -> bool:
	if part.spec != null and tale_things.keys().any(func(id: StringName) -> bool: return VillageTales.OLD_MODEL.get(id, &"") == part.spec.what):
		return false  # the new one stands there
	return (part.group.is_empty() or _raised.get(part.group, false)) and (part.until.is_empty() or not _raised.get(part.until, false))


## The front village's pieces.
func _build_pieces(at: Vector2) -> void:
	for e: Variant in _layout.sprites:
		var p: Dictionary = e
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Village_%s" % str(p["name"])
		sp.texture = load(_layout.art + "props/%s.png" % str(p["name"])) as Texture2D
		sp.centered = false
		sp.light_mask = Config.LIGHT_LAYER_WORLD
		var foot: int = Village.num(p["foot"])
		sp.offset = Vector2(0.0, -foot)  # the feet at the origin, so the y-sort goes by them
		sp.position = at + Vector2(Village.num(p["x"]), Village.num(p["y"]) + foot)
		var part: Part = _part(sp, "")
		if p.get("flat", false) == true:
			sp.offset = Vector2.ZERO
			sp.position.y -= foot
			add_child(sp)  # the bridge: characters walk on it
			continue
		_entities.add_child(sp)
		standing.append(sp)
		if foot >= BEHIND_MIN_PX:
			_tall.append(part)


## R93: the oak village's models with their shadows, then what hangs on its houses.
func _build_solids(at: Vector2) -> void:
	for e: Variant in _layout.pieces:
		var p: Dictionary = e
		_add_solid(p, at + _spot(p), Village.num(p.get("sort", 0)))
	if not _layout.sails.is_empty():
		var sails: Dictionary = _layout.sails
		var mill: Part = _bearer(StringName(str(sails.get("group", ""))), at + _spot(sails), Village.real(sails["z"]))
		var part: Part = _add_solid(sails, at + _spot(sails), Village.num(sails.get("sort", 0)))
		if mill != null and part != null:
			_seen_of(mill).hang(part.node as Sprite2D, Vector3(part.foot.x - mill.foot.x, part.foot.y - mill.foot.y, Village.real(sails["z"])))
	for e: Variant in _layout.smoke:
		var a: Array = e
		var from: Vector2 = at + Vector2(Village.num(a[0]), Village.num(a[1]))
		var house: Part = _bearer(StringName(str(a[3])), from, Village.real(a[2]))
		if house == null:
			continue
		var smoke: VillageSmoke = VillageSmoke.new()
		var line: Vector2 = Vector2(from.x, (house.node as Node2D).position.y + 1.0)
		smoke.name = "VillageSmoke"
		smoke.position = line
		_entities.add_child(smoke)
		standing.append(smoke)
		_part(smoke, a[3])
		_seen_of(house).hang(smoke, Vector3(from.x - house.foot.x, from.y - house.foot.y, Village.real(a[2])))


static func _spot(p: Dictionary) -> Vector2:
	return Vector2(Village.num(p["x"]), Village.num(p["y"]))


## Model `p["solid"]` with its foot on world px `foot` (null: there is no such model).
func _add_solid(p: Dictionary, foot: Vector2, sort: int) -> Part:
	var key: StringName = StringName(str(p["solid"]))
	if not SolidArt.has(key):
		push_error("VillageView: no solid '%s'" % key)
		return null
	var seen: SolidStage.Seen = _stage.make(key, foot, float(sort))
	seen.sprite.name = "Village_%s" % seen.spec.what
	_seen.append(seen)
	_entities.add_child(seen.sprite)
	standing.append(seen.sprite)
	var part: Part = _part(seen.sprite, p.get("group", ""), p.get("until", ""))
	part.spec = seen.spec
	part.foot = foot
	return part


func _seen_of(part: Part) -> SolidStage.Seen:
	for e: SolidStage.Seen in _seen:
		if e.sprite == part.node:
			return e
	return null


## The model of plot `group` that bears something `z` px above ground point `at`: the nearest one tall enough.
func _bearer(group: StringName, at: Vector2, z: float) -> Part:
	var best: Part = null
	for part: Part in _parts:
		if part.spec != null and part.group == group and part.until.is_empty() and part.spec.top >= z * 0.6 \
				and (best == null or part.foot.distance_to(at) < best.foot.distance_to(at)):
			best = part
	return best


## R93: the small plants (layout "pictures"), standing by their feet, swaying in the wind.
func _build_plants(at: Vector2) -> void:
	for e: Variant in _layout.pictures:
		var p: Dictionary = e
		var foot: Vector2 = at + _spot(p)
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "VillagePlant_%d" % standing.size()  # the 3D view knows them by it
		sp.texture = load(PICTURES % str(p["name"])) as Texture2D
		sp.centered = false
		sp.offset = Vector2(-(sp.texture.get_width() / 2), -sp.texture.get_height())
		sp.position = foot
		sp.light_mask = Config.LIGHT_LAYER_WORLD
		_entities.add_child(sp)
		standing.append(sp)
		var c: Vector2i = Vector2i(foot - Vector2(0.0, 1.0)) / Config.TILE
		var on: Array = _plants.get_or_add(c, [])
		on.append(sp)
		sp.visible = _plants_on(c)


## Whether the plants of map cell `c` still stand: grass, with nothing put, built or growing on it, and not under the face of the wall above.
func _plants_on(c: Vector2i) -> bool:
	return data.terrain_at(c) == Terrain.GRASS and PLANT_ON.has(data.get_value(WorldData.Layer.PLACEABLE, c)) \
		and data.get_value(WorldData.Layer.VEGETATION, c) == 0 and data.get_value(WorldData.Layer.WALL, c) == 0 \
		and data.get_value(WorldData.Layer.FLOOR_PIECE, c) == 0 and not Walls.is_built(data, c + Vector2i(0, -1))


## R92: a light for each lamp and window of the oak village, on with the plot it is of (the front village's one lamp is FixtureView's).
func _build_lights(at: Vector2, lights: Node2D) -> void:
	for lamp: bool in [true, false] as Array[bool]:
		for e: Variant in _layout.lamps if lamp else _layout.glows:
			var a: Array = e
			var foot: Vector2 = at + Vector2(Village.num(a[0]), Village.num(a[1]))
			var l: PointLight2D = TorchLight.make(Village.num(a[3]), LAMP_ENERGY if lamp else GLOW_ENERGY, foot)
			l.texture = TorchLight.soft_texture_for(Village.num(a[3]))
			l.name = "VillageLamp" if lamp else "VillageGlow"
			lights.add_child(l)
			_lights.append(l)
			_part(l, a[4])
			var seen: SolidStage.Seen = _stage.make_point(foot)
			seen.hang(l, Vector3(0.0, 0.0, Village.real(a[2])))
			l.position.y -= roundf(SolidArt.B_MID * Village.real(a[2]))
			_seen.append(seen)


## The lights of the lamps alone, in the order of the layout's (they come first: _build_lights).
func lamps() -> Array[PointLight2D]:
	return _lights.slice(0, _layout.lamps.size() if _layout != null else 0)


## View only: how bright each lamp burns by its own light, in the order of the layout's (LampEvening.bright; empty: all as ever). Whether that is new: then
## Lighting has to look at them again.
func show_lamps(bright: PackedFloat32Array) -> bool:
	if bright == _burning or _lights.is_empty():
		return false
	_burning = bright
	for i: int in mini(_layout.lamps.size(), _lights.size()):  # they come first (_build_lights)
		_lights[i].set_meta(&"burns", bright[i] if i < bright.size() else 1.0)
	return true


# --- R92: what changes with the cells --------------------------------------------------------------------------------------------------

## Map tile `c` was edited (GameWorld.apply_edit; its placeable, or what lies or grows on it): its plants, and its plot when that now stands.
func update_cell(c: Vector2i) -> void:
	if kind == Village.Kind.NONE:
		return
	var v: Vector2i = c - _origin
	for at: Vector2i in [c, c + Vector2i(0, 1)] as Array[Vector2i]:
		if _plants.has(at):
			var on: bool = _plants_on(at)
			for sp: Sprite2D in _plants[at]:
				sp.visible = on
	var p: Village.Plot = _layout.plot_at.get(v, null)
	if p == null:
		return
	var now: bool = Village.raised(data, p.id)
	if now == _raised[p.id]:
		return
	_raised[p.id] = now
	var fresh: Array[Part] = []
	for part: Part in _parts:
		if part.group == p.id or part.until == p.id:
			part.node.visible = _shown(part)
			if part.node.visible and part.group == p.id:
				fresh.append(part)
	if now and is_visible_in_tree():
		var nodes: Array[CanvasItem] = []
		nodes.assign(fresh.map(func(part: Part) -> CanvasItem: return part.node))
		_rise(p, nodes)


## The terrain at vertex `c` was edited: its plants, and the painted floor over it.
func update_around(c: Vector2i) -> void:
	if _plants.has(c):
		update_cell(c)
	if _floor != null:
		_floor.update_vertex(c)


## View only: plot `p`'s pieces come up (their self_modulate.a tells how far: Solids3D._lift, and View3D lights its lamps after) while dust goes up
## along its foot.
func _rise(p: Village.Plot, fresh: Array[CanvasItem]) -> void:
	var t: Tween = create_tween().set_parallel(true)
	_tweens.append(t)
	for node: CanvasItem in fresh:
		node.self_modulate.a = 0.0  # not modulate: show_behind's
		t.tween_property(node, ^"self_modulate:a", 1.0, RISE_SEC)
	var foot: Array[Vector2i] = []
	for c: Vector2i in p.cells:
		if not p.cells.has(c + Vector2i.DOWN):
			foot.append(c)
	var step: int = maxi(1, ceili(float(foot.size()) / RISE_PUFFS))
	for i: int in range(0, foot.size(), step):
		var puff: VillageSmoke.DustPuff = VillageSmoke.DustPuff.new()
		puff.name = "VillageDust"
		puff.light_mask = Config.LIGHT_LAYER_WORLD
		puff.position = Vector2((_origin + foot[i]) * Config.TILE) + Vector2(Config.TILE / 2.0, Config.TILE + 2.0)
		_entities.add_child(puff)
		_puffs.append(puff)
		t.tween_property(puff, ^"age", 1.0, RISE_SEC * 0.6).set_delay(RISE_SEC * 0.05 * (i % 5))
	t.chain().tween_callback(_risen.bind(t))


## A rise is over: its tween goes, and the dust once no plot rises any more.
func _risen(t: Tween) -> void:
	_tweens.erase(t)
	if _tweens.is_empty():
		settle()


## The plots that stand, as shown (VillagerFolk: whose people are here).
func standing_plots() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _raised:
		if _raised[id]:
			out.append(id)
	return out


## Every plot as it stands, no moment left (a world just opened shows its houses as they are).
func settle() -> void:
	for t: Tween in _tweens:
		t.kill()
	_tweens.clear()
	for part: Part in _parts:
		if is_instance_valid(part.node):
			part.node.self_modulate.a = 1.0
	for e: SolidStage.Seen in _tower_seen:
		if is_instance_valid(e.sprite):
			e.sprite.self_modulate.a = 1.0
	for puff: Node2D in _puffs:
		if is_instance_valid(puff):
			puff.queue_free()
	_puffs.clear()


## The box piece `piece` is drawn in (world px).
static func box_of(piece: Sprite2D) -> Rect2:
	return Rect2(piece.position + piece.offset, piece.texture.get_size())


## Whether picture `piece` hides a player with his feet at `feet`: tall, drawn in front of him, its picture over his middle.
static func hides(piece: Sprite2D, feet: Vector2) -> bool:
	return -piece.offset.y >= BEHIND_MIN_PX and covers(box_of(piece), piece.position.y, feet, BEHIND_GROW_PX)


## Whether a picture drawn in box `box` (world px) with its feet line at `foot_y` hides a figure with its feet at `feet`: drawn in front of
## it (its feet line lower), the figure's middle inside the box grown by `grow`. Shared with FixtureView's trees (playtest start-12).
static func covers(box: Rect2, foot_y: float, feet: Vector2, grow: float) -> bool:
	var seen: Vector2 = feet
	if MapCam.now.turns != 0:  # behind it by the camera, not by the map
		var foot: Vector2 = Vector2(box.get_center().x, foot_y)
		seen = foot + MapCam.now.in_picture(feet - foot)
	return foot_y > seen.y and box.grow(grow).has_point(seen - Vector2(0.0, 8.0))


## One tick of a covering picture's fade: toward BEHIND_ALPHA while it hides someone (`behind`), back to whole after.
static func fade(piece: CanvasItem, behind: bool, ticks: int = 1) -> void:
	piece.modulate.a = move_toward(piece.modulate.a, BEHIND_ALPHA if behind else 1.0, BEHIND_STEP * ticks)


## One tick (Main, the local player's feet): the pieces that hide him fade to BEHIND_ALPHA, the others come back. A piece fades whole: with what
## is drawn over it, and behind the mill's sails too.
func show_behind(feet: Vector2) -> void:
	for part: Part in _tall:
		_fade_part(part, part.node.visible and hides(part.node as Sprite2D, feet))


func _fade_part(part: Part, behind: bool) -> void:
	if not behind and part.node.modulate.a >= 1.0:
		return
	fade(part.node, behind)


## perf [11]: one tick of the pieces coming back while the surface is hidden (no one of this machine is behind them there). Returns whether
## all are whole again: then Main stops calling until the surface shows.
func rest() -> bool:
	var whole: bool = true
	for part: Part in _tall:
		_fade_part(part, false)
		whole = whole and part.node.modulate.a >= 1.0
	return whole


func _exit_tree() -> void:
	settle()
	for s: Node2D in standing:
		if is_instance_valid(s):
			s.queue_free()
	standing.clear()
	_parts.clear()
	_tall.clear()


## The paths, the cobble and the stream: Wang tiles whose corners are village cells (the dual grid, as GroundView), so a tile sits
## half a cell right and down of its cell. All-grass tiles are left to the surface's own ground. Art review 2026-12-11 (1): each set's
## picture is 4x4 blocks of tiles one under the other, the straight edges different in each (start-village build.py), and every cell
## draws the block edge_block picks for it, so a long border does not repeat one edge.
func _build_ground(l: Village.Layout, at: Vector2) -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(Config.TILE, Config.TILE)
	var blocks: int = 0
	for i: int in SETS.size():
		var src: TileSetAtlasSource = TileSetAtlasSource.new()
		src.texture = load(ART + "tiles/%s.png" % SETS[i]) as Texture2D
		src.texture_region_size = Vector2i(Config.TILE, Config.TILE)
		var rows: int = src.texture.get_height() / Config.TILE
		blocks = rows / 4 if i == 0 else mini(blocks, rows / 4)
		for y: int in rows:
			for x: int in 4:
				src.create_tile(Vector2i(x, y))
		ts.add_source(src, i)
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = "VillageGround"
	layer.tile_set = ts
	layer.light_mask = Config.LIGHT_LAYER_WORLD
	layer.position = at + Vector2(Config.TILE, Config.TILE) / 2.0
	for e: Variant in l.cells:
		var c: Array = e
		var alt: int = TileSetAtlasSource.TRANSFORM_FLIP_H if Village.num(c[5]) == 1 else 0
		var cell: Vector2i = Vector2i(Village.num(c[0]), Village.num(c[1]))
		layer.set_cell(cell, SETS.find(str(c[2])), Vector2i(Village.num(c[3]), Village.num(c[4]) + 4 * edge_block(cell, blocks)), alt)
	add_child(layer)
	_ground_layer = layer


## Which of `blocks` tile blocks village cell `c` draws: an integer hash of the cell (view only; every machine draws the same).
static func edge_block(c: Vector2i, blocks: int) -> int:
	var h: int = ((c.x * 73856093) ^ (c.y * 19349663)) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) % maxi(blocks, 1)


## Flowers, pebbles and leaves of the scene (one atlas), and its shade (the chapel's shadow, the oak's): warm, with a dithered edge.
func _build_flat(l: Village.Layout, at: Vector2) -> void:
	var atlas: Texture2D = load(l.art + "decor.png") as Texture2D
	for e: Variant in l.decor:
		var d: Array = e
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = atlas
		sp.centered = false
		sp.region_enabled = true
		sp.region_rect = Rect2(Village.num(d[2]), Village.num(d[3]), Village.num(d[4]), Village.num(d[5]))
		sp.position = at + Vector2(Village.num(d[0]), Village.num(d[1]))
		sp.light_mask = Config.LIGHT_LAYER_WORLD
		add_child(sp)
	for e: Variant in l.shade:
		var entry: Array = e
		var flat: Array = entry[0]
		var pts: PackedVector2Array = []
		for k: int in range(0, flat.size() - 1, 2):
			pts.append(Vector2(Village.num(flat[k]), Village.num(flat[k + 1])))
		var box: Rect2i = shade_box(pts)
		var alpha: float = entry[1]
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Shade"
		sp.texture = ImageTexture.create_from_image(shade_image(pts, alpha, box, wet_at))
		sp.centered = false
		sp.position = at + Vector2(box.position)
		add_child(sp)


## The village px whole-pixel box round shade polygon `pts`.
static func shade_box(pts: PackedVector2Array) -> Rect2i:
	var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		r = r.expand(p)
	var lo: Vector2i = Vector2i(floori(r.position.x), floori(r.position.y))
	return Rect2i(lo, Vector2i(ceili(r.end.x), ceili(r.end.y)) - lo)


## Whether village px `v` of the ground drawn here is the stream's water (a blue pixel of the tile over it: the water-grass set's water is
## the only ground with more blue than red). The tile of cell c covers village px c * TILE + TILE / 2 on (_build_ground).
func wet_at(v: Vector2i) -> bool:
	if Village.is_modelled(kind) or Town3D.is_drawn(kind):
		return _floor != null and _floor.wet_at(v)
	if _ground_layer == null:
		return false
	var t: int = Config.TILE
	var half: int = t >> 1
	var cell: Vector2i = Vector2i(floori((v.x - half) / float(t)), floori((v.y - half) / float(t)))
	var src: int = _ground_layer.get_cell_source_id(cell)
	if src < 0:
		return false
	var atlas: TileSetAtlasSource = _ground_layer.tile_set.get_source(src) as TileSetAtlasSource
	if not _ground_images.has(src):
		_ground_images[src] = atlas.texture.get_image()
	var inside: Vector2i = v - (cell * t + Vector2i(half, half))
	if _ground_layer.get_cell_alternative_tile(cell) & TileSetAtlasSource.TRANSFORM_FLIP_H:
		inside.x = t - 1 - inside.x
	var px: Color = _ground_images[src].get_pixelv(_ground_layer.get_cell_atlas_coords(cell) * t + inside)
	return px.a > 0.5 and px.b > px.r


## The flat pieces (the bridge), by their boxes in village px: _flat_images, filled once.
func _flat_boxes() -> Array[Rect2i]:
	if _flat_images.is_empty():
		for e: Variant in _layout.sprites:
			var p: Dictionary = e
			if p.get("flat", false) == true:
				var img: Image = LightGen.to_rgba8((load(_layout.art + "props/%s.png" % str(p["name"])) as Texture2D).get_image())
				_flat_images[Rect2i(Vector2i(Village.num(p["x"]), Village.num(p["y"])), img.get_size())] = img
		for e: Variant in _layout.pieces:
			var p: Dictionary = e
			if str(p["solid"]).trim_prefix(SolidArt.NEAR) == "jetty":  # the dock
				var s: SolidArt.Spec = SolidArt.spec(StringName(str(p["solid"])))
				_flat_images[Rect2i(Vector2i(_spot(p)) - s.foot, s.size)] = LightGen.to_rgba8((load(_layout.art + "jetty.png") as Texture2D).get_image())
	return _flat_images.keys()


## Whether village px `v` is water with nothing lying over it: not under the bridge (the ice of DustView is drawn above the flat pieces).
func open_water_at(v: Vector2i) -> bool:
	if not wet_at(v):
		return false
	for box: Rect2i in _flat_boxes():
		if box.has_point(v) and _flat_images[box].get_pixelv(v - box.position).a > 0.5:
			return false
	return true


## Art review 2026-12-11 (2): a shade polygon (village px) as a picture over box `box`: SHADE_COLOR at `alpha` on every pixel whose
## centre lies inside, a checkerboard (by village px, so two shades agree) on those within SHADE_EDGE_PX of its side, so the edge is
## dithered and not a hard line across the grass and the stream. Review of quality 12-11: over water (`wet`, village px -> bool) it is
## SHADE_WATER, so the stream goes deeper blue under the chapel's shade and not mauve-grey.
static func shade_image(pts: PackedVector2Array, alpha: float, box: Rect2i, wet: Callable = Callable()) -> Image:
	var img: Image = Image.create_empty(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
	var c: Color = Color(SHADE_COLOR, alpha)
	var cw: Color = Color(SHADE_WATER, alpha)
	for y: int in box.size.y:
		for x: int in box.size.x:
			var v: Vector2i = box.position + Vector2i(x, y)
			var p: Vector2 = Vector2(v) + Vector2(0.5, 0.5)
			if not Geometry2D.is_point_in_polygon(p, pts):
				continue
			var edge: float = INF
			for k: int in pts.size():
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[k], pts[(k + 1) % pts.size()])
				edge = minf(edge, p.distance_to(q))
			if edge >= SHADE_EDGE_PX or posmod(v.x + v.y, 2) == 0:
				img.set_pixel(x, y, cw if wet.is_valid() and wet.call(v) else c)
	return img
