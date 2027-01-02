class_name FixtureView
extends Node
## Draws a map's placeables other than the altar (M3a): the surface's dungeon entrance, the dungeon's
## exit stairs and heretic shrine, decorative wall torches and placed torches, with the torches'
## lights. Sprites go under the y-sorted Entities (node = the footprint's bottom edge, like the altar,
## so characters south of it are drawn in front), ground decals under Decals (below the entities),
## lights under Lighting's Torches node. GameWorld rebuilds it on load_data and updates the tile a
## PLACEABLE edit touches (a torch placed, a wall torch falling with its wall).
##
## Art (res://art/fable/: the dungeons' and torches' from assets/concept/04-env/fable-dungeon1, the entrance from fable-structures, the second
## entrance from fable-dungeon2, the stations, the chest, the lantern post and the sack from fable-stations):
##   entrance  the arch with its steps drawn in (FABLE_ENTRANCE) on the footprint, its ash dust (FABLE_DEBRIS) as a ground decal around it
##   exit      the same arch with its steps going up toward the light, each dungeon its own (FABLE_EXITS), set into the wall face above its
##             footprint
##   shrine    M12a (● brief §5.7 R49 heretic-side fire = demon orange): it burns while it stands: a flame in each of its two stone bowls and
##             one between the skull's horns (SHRINE_FLAMES), 4 frames looped, each drawn on the world light with its glowing
##             pixels (its _emissive mask) again unshaded, and an orange point light (Config.HERETIC_FIRE_LIGHT_*: light only, never
##             safety); broken (M4a), its own picture: the same shrine knocked over, no flame, no light
##   wall torch  its picture with the torches' flame (FLAME, frames 1-4, unshaded, at FLAME_AT) and a small light
##   torch     R83: a pole in a stone (FABLE_FLOOR_TORCH) with the same flame over its wrapped head
## M4a:
##   bag       a death bag: the sack on its tile
## M6a, M7a, R89: the stations, the storage chest and the magic circle (FABLE_FURNITURE): each on its footprint, centred, its opaque bottom row
##   on the footprint's bottom; the relic bench's candle has the shared flame_small_v01 (4 frames looped, unshaded; no light of its own:
##   PROVISIONAL)
## M7b (one tile each, the node at the tile's bottom edge for the y-sort):
##   tree, stump  R93: solid models (SolidArt: tree_0 .. tree_9 by tile, stump), the trunk's foot in the middle of the tile's bottom edge, turned
##            by the map's SolidStage, which holds their shadows. The crown is only drawn (it blocks nothing). World light. A chop shakes it
##            (shake(): the picture 1 px aside for a few frames, a PLACEHOLDER drawn in code: no shake or fall frames exist)
##   lantern  the lantern post with its glowing pixels unshaded and a light like the placed torch's (Config.LANTERN_LIGHT_*)
## M8a (one tile):
##   merchant  world/merchant_view.gd, a MerchantView node at his feet (Merchant.feet_of)

## The relic bench's flame (flame_small_v01: 5 frames of 4x7, the 5th the ember) and where its frame's top-left sits in the bench's picture.
const SMALL_FLAME: Texture2D = preload("res://art/env/flame_small_v01.png")
const RELIC_FLAME_AT: Vector2i = Vector2i(36, 12)
## M12a: the heretic-side flames (● brief §5.7 R49, demon orange): strips of 5 frames (4 looped + the 5th an ember) of 8x13 (large)
## and 5x8 (small), and their emissive masks (A=255 where a pixel glows). A looped flame's lower part is the same in every frame.
const HERETIC_FLAME_LARGE: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_large_f01.png")
const HERETIC_FLAME_LARGE_EMISSIVE: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_large_f01_emissive.png")
const HERETIC_FLAME_SMALL: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_small_f01.png")
const HERETIC_FLAME_SMALL_EMISSIVE: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_small_f01_emissive.png")
const FABLE_SHRINE: Texture2D = preload("res://art/fable/dungeon1/heretic_shrine_f01.png")
const FABLE_SHRINE_BROKEN: Texture2D = preload("res://art/fable/dungeon1/heretic_shrine_broken_f01.png")
## M12a: the standing shrine's flames [large?, the frame's top-left in its picture, node name] and where its light sits (picture px).
const SHRINE_FLAMES: Array[Array] = [[true, Vector2i(5, 16), "FlameLeft"], [true, Vector2i(36, 16), "FlameRight"],
	[false, Vector2i(22, 8), "FlameTop"]]
const SHRINE_LIGHT_AT: Vector2i = Vector2i(24, 26)
const FABLE_WALL_TORCH: Texture2D = preload("res://art/fable/dungeon1/wall_torch_f01.png")
const FLAME: Texture2D = preload("res://art/fable/dungeon1/flame_torch_f01.png")
## R83 (dungeon1-11): the torch put down on the floor (the lantern was the hand lantern's look): a pole in a stone with the wall torch's
## flame over its wrapped head.
const FABLE_FLOOR_TORCH: Texture2D = preload("res://art/fable/dungeon1/floor_torch_f01.png")
const FLOOR_FLAME_AT: Vector2i = Vector2i(8, -4)
const FABLE_EXITS: Dictionary[int, Texture2D] = {
	Config.MAP_DUNGEON: preload("res://art/fable/dungeon1/exit_f01.png"),
	Config.MAP_DUNGEON2: preload("res://art/fable/dungeon1/exit2_f01.png"),
	Config.MAP_DUNGEON3: preload("res://art/fable/dungeon1/exit2_f01.png"),
}
## Placeable -> its node's name prefix.
const FURNITURE_NAMES: Dictionary[int, String] = {
	WorldData.PLACEABLE_ALCHEMY: "AlchemyTable",
	WorldData.PLACEABLE_WORKBENCH: "Workbench",
	WorldData.PLACEABLE_ANVIL: "Anvil",
	WorldData.PLACEABLE_RELIC: "RelicBench",
	WorldData.PLACEABLE_CHEST: "StorageChest",
	WorldData.PLACEABLE_CIRCLE: "MagicCircle",
}
## 2-3 (● R70): the stations, the chest and the circle (assets/concept/04-env/fable-stations, its src/build.py). The canvas is 48x48 for all.
## Every picture, the open chest too, is at most 29 px tall, so a player right behind it (about 17 px) stays in sight.
const FURNITURE_BOTTOM_ROW: int = 45
const FABLE_FURNITURE: Dictionary[int, Texture2D] = {
	WorldData.PLACEABLE_ALCHEMY: preload("res://art/fable/stations/alchemy_table_f01.png"),
	WorldData.PLACEABLE_WORKBENCH: preload("res://art/fable/stations/workbench_f01.png"),
	WorldData.PLACEABLE_ANVIL: preload("res://art/fable/stations/anvil_f01.png"),
	WorldData.PLACEABLE_RELIC: preload("res://art/fable/stations/relic_bench_f01.png"),
	WorldData.PLACEABLE_CHEST: preload("res://art/fable/stations/storage_chest_f01.png"),
	WorldData.PLACEABLE_CIRCLE: preload("res://art/fable/stations/magic_circle_f01.png"),
}
## The middle of the top of the anvil, of the circle and of the smith's grindstone (VillageTales): so far north of its foot over the ground, and so high (px, as Cards3D's models
## of them are: art/hd2d/props.bin).
const ANVIL_TOP: Vector2i = Vector2i(6, 19)
const ANVIL_TOP_MA: Vector2i = Vector2i(6, 12)  # of the lower one of the look of whole dots (Solids3D.OF_DOTS)
const CIRCLE_TOP: Vector2i = Vector2i(8, 9)
const ALCHEMY_TOP: Vector2i = Vector2i(7, 14)  # PROVISIONAL (by eye): of the pot on it
const GRINDSTONE_TOP: Vector2i = Vector2i(5, 16)
## The chest with its lid thrown back (the same box, pixel for pixel): while this machine's player has its window open (show_chest_open).
const FABLE_CHEST_OPEN: Texture2D = preload("res://art/fable/stations/storage_chest_open_f01.png")
const FABLE_POST: Texture2D = preload("res://art/fable/stations/lantern_post_f01.png")
const POST_EMISSIVE: Texture2D = preload("res://art/fable/stations/lantern_post_f01_emissive.png")
const FABLE_SACK: Texture2D = preload("res://art/fable/stations/sack_f01.png")
## What a pilgrim who went before set down in the second dungeon: his pack, strapped shut, and his staff leaning on it. It does not blink as the dead
## one's sack does: it is found by looking. LOAD_FOOT_AT: where it stands in its picture.
const LOAD: Texture2D = preload("res://art/env/pilgrim_load_f01.png")
const LOAD_FOOT_AT: Vector2i = Vector2i(12, 32)
## M4a: the sack's opaque bottom row and centre.
const SACK_BOTTOM_ROW: int = 20
## Playtest craft-13: the start village's lamp post (VillageView draws it) is lit at night like a lantern (light only, never safety: the rules
## read the data), at its glass in the village picture (props/lamp.png). PROVISIONAL: a lantern's light (Config.LANTERN_LIGHT_*).
const VILLAGE_LAMP_GLASS: Vector2i = Vector2i(10, 22)
## Playtest dungeon1-3: a death bag's glint, two unshaded pixels on top of the sack (light-independent, so the bag shows on a black dungeon
## floor) lit BAG_GLINT_ON_MS of every BAG_GLINT_PERIOD_MS. PROVISIONAL: a slow blink that reads as "something here" without calling.
const BAG_GLINT_PERIOD_MS: int = 1800
const BAG_GLINT_ON_MS: int = 500
const BAG_GLINT: Color = Color8(0xff, 0xf1, 0xc8)
const SACK_CENTER_X: int = 12

## Arch art (48x48): opaque rows end at 42, the arch is centred.
const ARCH_BOTTOM_ROW: int = 42
const SHRINE_BOTTOM_ROW: int = 47
## Wall torch (32x32): opaque bottom row 30, centre column 16; its flame's frame top-left, 5 frames of 8x12, the 5th the ember (not looped).
const WALL_TORCH_BOTTOM_ROW: int = 30
const FLAME_AT: Vector2i = Vector2i(12, 1)
const FLAME_FRAMES: int = 5
const FLAME_LOOP: int = 4
const FLAME_FRAME_MS: int = 140
## The torch on the floor (24x24): opaque bottom row 21, centre column 12.
const FLOOR_TORCH_BOTTOM_ROW: int = 21
## M7b: the lantern post (32x48): opaque bottom row 46, centre column 16, glass centre (16, 14).
const POST_BOTTOM_ROW: int = 46
const POST_CENTRE_X: int = 16
const POST_GLOW_AT: Vector2i = Vector2i(16, 14)
## M7b, PLACEHOLDER: a chopped tree's picture moves this many px aside, one step every SHAKE_STEP_MS (then stands).
const SHAKE_STEPS: PackedInt32Array = [1, -1, 1, 0]
const SHAKE_STEP_MS: int = 40
## 2-3 (● gameplay-design §3.7 R70): the ash zones' small heretic shrine (WorldData.PLACEABLE_ASH_SHRINE, one tile; PixelLab in the
## picture style, assets/concept/04-env/heretic-shrine): standing, cracked (CombatView swaps it in at half its HP or
## less: show_ash_shrine_cracked), broken (PLACEABLE_ASH_SHRINE_BROKEN). The 32 px picture stands on its tile's middle (opaque bottom row
## 30, middle column 16; its stones overhang the tile like a tree's crown). While it stands its fire bowl's pixels (the _emissive mask) are
## drawn unshaded and a small demon-orange light (Config.ASH_SHRINE_LIGHT_*) burns at the bowl.
const ASH_SHRINE: Texture2D = preload("res://art/env/ash_shrine_f01.png")
const ASH_SHRINE_EMISSIVE: Texture2D = preload("res://art/env/ash_shrine_f01_emissive.png")
const ASH_SHRINE_CRACKED: Texture2D = preload("res://art/env/ash_shrine_cracked_f01.png")
const ASH_SHRINE_CRACKED_EMISSIVE: Texture2D = preload("res://art/env/ash_shrine_cracked_f01_emissive.png")
const ASH_SHRINE_BROKEN: Texture2D = preload("res://art/env/ash_shrine_broken_f01.png")
const ASH_SHRINE_BOTTOM_ROW: int = 30
const ASH_SHRINE_CENTRE_X: int = 16
const ASH_SHRINE_FIRE_AT: Vector2i = Vector2i(23, 10)
## The sealed tomb (Tomb; drawn from its model, assets/concept/04-env/hd2d-props), shut and open (fought over or empty): 64x48, the foot of its steps at
## TOMB_FOOT_AT, on the middle of its footprint's front edge. Shut, its candles give one small light between the front two.
const TOMB_SEALED: Texture2D = preload("res://art/env/tomb_sealed_f01.png")
const TOMB_OPEN: Texture2D = preload("res://art/env/tomb_open_f01.png")
const TOMB_FOOT_AT: Vector2i = Vector2i(32, 40)
const TOMB_LIGHT_UP_PX: int = 12
## Playtest dungeon1-1 / dungeon2-2: a small light at each dungeon's arrival (under the exit stairs), so the first screen is never black when
## the wall torches stand far off. View only (light, never safety; no tile, so the generated dungeon stays), with the torches' lights (Lighting's
## Torches: dimmed, hidden with the darkness), but not one of light_nodes (verify counts the torches'). PROVISIONAL (by eye): a little under a
## wall torch's reach, pale like the day coming down the stairs, centred this far over the arrival feet.
const ARRIVAL_LIGHT_RADIUS_PX: int = 44
const ARRIVAL_LIGHT_ENERGY: float = 0.7
const ARRIVAL_LIGHT_COLOR: Color = Color(0.92, 0.9, 1.0)
const ARRIVAL_LIGHT_UP_PX: float = 8.0
## Playtest start-12: a standing tree's crown hides whoever is behind it, so it turns see-through (VillageView's fade and covers(), the
## village pieces' rule) while this machine's player or an awake heretic stands behind it (within its model's crown or trunk, north of its trunk's
## foot). PROVISIONAL: how often (ticks) the entities are looked through again for the player and the heretics.
const TREE_SCAN_TICKS: int = 6
## R93: how many tiles to a side and below him a solid tree can stand and still hide someone (the widest 105 px, the tallest 86).
const TREE_REACH: Vector2i = Vector2i(5, 7)
## trunk_before: how far its middle is at the most to a side of him and before him (px, as the camera has it), and the tiles that is. PROVISIONAL (by eye).
const TRUNK_NEAR: Vector2 = Vector2(20.0, 2.4 * Config.TILE)
const TRUNK_REACH: int = 3
## Placeables drawn one tile at a time (update_cell).
const TILE_FIXTURES: Array[int] = [WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_WALL_TORCH, WorldData.PLACEABLE_BAG,
	WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP, WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_LANTERN_OUT, WorldData.PLACEABLE_MERCHANT,
	WorldData.PLACEABLE_ASH_SHRINE, WorldData.PLACEABLE_ASH_SHRINE_BROKEN, WorldData.PLACEABLE_LOAD]

var data: WorldData
var entities: Node2D
var decals: Node2D
var lights: Node2D
## Nodes by anchor tile (footprint top-left, or the torch's tile), lights and debris by the same.
var nodes: Dictionary[Vector2i, Node2D] = {}
var light_nodes: Dictionary[Vector2i, PointLight2D] = {}
var debris: Dictionary[Vector2i, Sprite2D] = {}
## Playtest dungeon1-1: the arrival lights (one per exit stairs).
var arrival_lights: Array[PointLight2D] = []
## Playtest craft-13: the village lamp post's light (null without the village).
var lamp_light: PointLight2D = null
## CrystalLight: the placed lamps a crystal colours (tile -> its drop's id), and those whose light is changing (tile -> 0..1, from the colour and
## the share of it that they had).
var tinted: Dictionary[Vector2i, int] = {}
var _tinting: Dictionary[Vector2i, float] = {}
var _tint_from: Dictionary[Vector2i, Color] = {}
var _flames: Array[Sprite2D] = []
## R84: whether the second entrance was last drawn cleansed (_process redraws it when the saint's death changes it).
var _entrance2_clean: Array[bool] = []  # by SEALED_WAYS
## Playtest dungeon1-3: the death bags' glints (blinked in _process).
var _glints: Array[Sprite2D] = []
static var _glint_texture: ImageTexture
## 2-3: the chest drawn open (its footprint; no area = none).
var chest_open: Rect2i = Rect2i()

static var _glows: Dictionary[Texture2D, ImageTexture] = {}
static var _unshaded: CanvasItemMaterial
## M12a: the heretic flames' glowing pixels, by flame strip (large, small).
static var _heretic_glows: Dictionary[Texture2D, ImageTexture] = {}
## 2-3: the small shrine's fire pixels (standing, cracked).
static var _ash_glows: Dictionary[bool, ImageTexture] = {}
## M7b: trees being shaken (tile -> the msec the shake started).
var _shakes: Dictionary[Vector2i, int] = {}
## Playtest start-12: the trees not whole now (fading or faded) and what is looked for behind them (found every TREE_SCAN_TICKS).
var _faded: Dictionary[Vector2i, bool] = {}
## R93: what turns the solid trees, and those (tile -> what it turns, and its shadow).
var solids: SolidStage
var _turning: Dictionary[Vector2i, SolidStage.Seen] = {}
var _awake: Array[Heretic] = []
var _scan_in: int = 0


func setup(p_data: WorldData, p_entities: Node2D, p_decals: Node2D, p_lights: Node2D, p_solids: SolidStage = null) -> void:
	clear()
	if p_solids != null:
		solids = p_solids
	elif solids == null:
		solids = SolidStage.new()  # a view by itself (tests)
	data = p_data
	entities = p_entities
	decals = p_decals
	lights = p_lights
	for rect: Rect2i in data.footprints(WorldData.PLACEABLE_ENTRANCE):
		_add_entrance(rect)
	for rect: Rect2i in data.footprints(WorldData.PLACEABLE_EXIT):
		_add_exit(rect)
	refresh_entrance2()  # 2-3
	_add_shrines()
	_add_tables()
	refresh_tomb()
	_add_village_lamp()
	var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
	for i: int in grid.size():
		if TILE_FIXTURES.has(grid[i]):
			_draw_cell(Vector2i(i % data.size.x, i / data.size.x))
	for c: Vector2i in light_nodes:
		_tint(c)
	_step_tints(CrystalLight.SEC)  # a world that opens with them has them from the start


func clear() -> void:
	for c: Vector2i in _turning.keys():
		_stop_turning(c)
	for c: Vector2i in nodes.keys():
		_free(nodes[c])
	for c: Vector2i in light_nodes.keys():
		_free(light_nodes[c])
	for c: Vector2i in debris.keys():
		_free(debris[c])
	for l: PointLight2D in arrival_lights:
		_free(l)
	arrival_lights.clear()
	if lamp_light != null:
		_free(lamp_light)
		lamp_light = null
	nodes.clear()
	light_nodes.clear()
	tinted.clear()
	_tinting.clear()
	_tint_from.clear()
	debris.clear()
	_flames.clear()
	_glints.clear()
	_shakes.clear()
	_faded.clear()
	_awake.clear()
	chest_open = Rect2i()


## Shows what the data has on torch tile `c` now (a placed torch or a wall torch, or nothing). M4a: a
## death bag tile the same way; a shrine tile redraws the shrine (standing or broken).
func update_cell(c: Vector2i) -> void:
	_draw_cell(c)
	for near: Vector2i in CrystalLight.around(c):  # a lamp there now, or a bag over a crystal beside one
		_tint(near)


## A drop came, went or changed (GameWorld): the lamps its crystal colours, or did.
func update_drop(id: int) -> void:
	for c: Vector2i in tinted.keys():
		if tinted[c] == id:
			_tint(c)
	if data.drops.has(id) and CrystalLight.shines(data, data.drops[id]):
		for c: Vector2i in CrystalLight.around(data.drops[id].cell()):
			_tint(c)


## The light on tile `c` turns to the colour the world's data gives it now (CrystalLight), if it has not.
func _tint(c: Vector2i) -> void:
	if not light_nodes.has(c) or not CrystalLight.is_lamp(data, c):
		tinted.erase(c)
		_tinting.erase(c)
		_tint_from.erase(c)
		return
	var d: WorldData.Drop = CrystalLight.of_lamp(data, c)
	var l: PointLight2D = light_nodes[c]
	var to: Color = Config.TORCH_LIGHT_COLOR if d == null else CrystalLight.light(data, d.item)
	var now: Color = l.get_meta(&"turns_to", Config.TORCH_LIGHT_COLOR)
	if d == null:
		tinted.erase(c)
	else:
		tinted[c] = d.id
	if to != now:
		l.set_meta(&"turns_to", to)
		_colour_flame(c, &"" if d == null else d.item)
		_tint_from[c] = Color(l.color, HearthLight.own_share(l))
		_tinting[c] = 0.0


## The flame and the pane of the lamp on tile `c` in the hue of crystal `item` (&"": their own).
func _colour_flame(c: Vector2i, item: StringName) -> void:
	var n: Node2D = nodes[c]
	n.set_meta(CrystalLight.GLASS, item)
	var f: Sprite2D = n.get_node_or_null(^"Flame") as Sprite2D
	if f != null:
		f.texture = CrystalLight.flame(FLAME, item)
	var g: Sprite2D = n.get_node_or_null(^"Glow") as Sprite2D
	if g != null:
		g.texture = CrystalLight.flame(post_glow_texture(), item)


## `delta` more of every change of colour. The share is how much of its colour the 3D view keeps where its lamps have one of theirs.
func _step_tints(delta: float) -> void:
	for c: Vector2i in _tinting.keys():
		_tinting[c] = minf(_tinting[c] + delta / CrystalLight.SEC, 1.0)
		var l: PointLight2D = light_nodes[c]
		var to: Color = l.get_meta(&"turns_to", Config.TORCH_LIGHT_COLOR)
		var now: Color = _tint_from[c].lerp(Color(to, float(tinted.has(c))), smoothstep(0.0, 1.0, _tinting[c]))
		l.color = Color(now, 1.0)
		l.set_meta(HearthLight.OWN_COLOUR, now.a)
		if _tinting[c] >= 1.0:
			_tinting.erase(c)
			_tint_from.erase(c)


func _draw_cell(c: Vector2i) -> void:
	var p: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	if p == WorldData.PLACEABLE_SHRINE or p == WorldData.PLACEABLE_SHRINE_BROKEN or _shrine_anchor_of(c) != Walls.NO_CELL:
		_add_shrines()
		return
	if SEALED_WAYS.values().has(p) or _anchor_with(&"entrance2_rect", c) != Walls.NO_CELL:
		refresh_entrance2()  # 2-3: put down as two tile edits; each redraws it
		return
	if Tomb.VALUES.has(p) or _anchor_with(&"tomb_rect", c) != Walls.NO_CELL:
		refresh_tomb()
		return
	if FURNITURE_NAMES.has(p) or _anchor_with(&"table_rect", c) != Walls.NO_CELL:
		_add_tables()  # M6a: a table is three tile edits; each redraws the tables (M7a: every station and chest)
		return
	if nodes.has(c) and (TILE_FIXTURES.has(p) or p == WorldData.PLACEABLE_NONE or p == WorldData.PLACEABLE_VILLAGE_FLOOR \
			or p == WorldData.PLACEABLE_BURNT):
		var old_flame: Sprite2D = nodes[c].get_node_or_null(^"Flame") as Sprite2D
		if old_flame != null:
			_flames.erase(old_flame)
		_stop_turning(c)
		_free(nodes[c])
		nodes.erase(c)
		if light_nodes.has(c):
			_free(light_nodes[c])
			light_nodes.erase(c)
			_tinting.erase(c)
			_tint_from.erase(c)
	match p:
		WorldData.PLACEABLE_TORCH:
			_add_torch(c)
		WorldData.PLACEABLE_WALL_TORCH:
			_add_wall_torch(c)
		WorldData.PLACEABLE_BAG:
			_add_bag(c)
		WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP:
			_add_tree(c, p == WorldData.PLACEABLE_STUMP)
		WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_LANTERN_OUT:
			_add_lantern(c, p == WorldData.PLACEABLE_LANTERN_OUT)
		WorldData.PLACEABLE_LOAD:
			_add_load(c)
		WorldData.PLACEABLE_MERCHANT:
			_add_merchant(c)
		WorldData.PLACEABLE_ASH_SHRINE, WorldData.PLACEABLE_ASH_SHRINE_BROKEN:
			_add_ash_shrine(c, p == WorldData.PLACEABLE_ASH_SHRINE_BROKEN)  # 2-3


## M4a: the anchor (top-left) of a shrine node whose footprint holds tile `c`, or Walls.NO_CELL.
func _shrine_anchor_of(c: Vector2i) -> Vector2i:
	for anchor: Vector2i in nodes:
		var n: Node2D = nodes[anchor]
		if is_instance_valid(n) and n.has_meta(&"shrine_rect"):
			var r: Rect2i = n.get_meta(&"shrine_rect")
			if r.has_point(c):
				return anchor
	return Walls.NO_CELL


## M4a: (re)draws every shrine footprint, standing or broken (one shrine per dungeon; a break is six
## tile edits, each redraws it).
func _add_shrines() -> void:
	for anchor: Vector2i in nodes.keys():
		var n: Node2D = nodes[anchor]
		if is_instance_valid(n) and n.has_meta(&"shrine_rect"):
			for child: Node in n.get_children():
				if child is Sprite2D and _flames.has(child):
					_flames.erase(child)  # M12a: its flames stop animating with it
			_free(n)
			nodes.erase(anchor)
	for rect: Rect2i in data.footprints(WorldData.PLACEABLE_SHRINE):
		_add_shrine(rect)
	for rect: Rect2i in data.footprints(WorldData.PLACEABLE_SHRINE_BROKEN):
		_add_broken_shrine(rect)


## M6a: the anchor of a node whose footprint (meta `key`) holds tile `c`, or Walls.NO_CELL.
func _anchor_with(key: StringName, c: Vector2i) -> Vector2i:
	for anchor: Vector2i in nodes:
		var n: Node2D = nodes[anchor]
		if is_instance_valid(n) and n.has_meta(key):
			var r: Rect2i = n.get_meta(key)
			if r.has_point(c):
				return anchor
	return Walls.NO_CELL


## M6a: (re)draws every alchemy table footprint. M7a: every footprint of FURNITURE_NAMES (the stations, the chest).
func _add_tables() -> void:
	for anchor: Vector2i in nodes.keys():
		var n: Node2D = nodes[anchor]
		if is_instance_valid(n) and n.has_meta(&"table_rect"):
			var old_flame: Sprite2D = n.get_node_or_null(^"Flame") as Sprite2D
			if old_flame != null:
				_flames.erase(old_flame)
			_free(n)
			nodes.erase(anchor)
	for p: int in FURNITURE_NAMES:
		var tex: Texture2D = furniture_texture(p)
		for rect: Rect2i in data.footprints(p):
			var foot: Vector2 = foot_of(rect)
			var n2: Node2D = _node(rect.position, "%s_%d_%d" % [FURNITURE_NAMES[p], rect.position.x, rect.position.y], foot)
			n2.set_meta(&"table_rect", rect)
			var origin: Vector2i = furniture_origin(p, rect)
			_sprite(n2, FABLE_CHEST_OPEN if _drawn_open(p, rect) else tex, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
			if p == WorldData.PLACEABLE_RELIC:
				var f: Sprite2D = _sprite(n2, SMALL_FLAME, Vector2(origin + RELIC_FLAME_AT), foot, Config.LIGHT_LAYER_WORLD)
				f.name = &"Flame"
				f.hframes = FLAME_FRAMES
				f.material = unshaded_material()
				f.set_meta(&"phase", posmod(rect.position.x * 7 + rect.position.y * 3, FLAME_LOOP))
				_flames.append(f)


## The top of the anvil that stands there in the look of now (ANVIL_TOP).
static func anvil_top() -> Vector2i:
	return ANVIL_TOP_MA if MapCam.now.dotted else ANVIL_TOP


## M6a: top-left (world px) of the table art on footprint `rect`: centred, its opaque bottom row on the
## footprint's bottom row of pixels.
static func table_origin(rect: Rect2i) -> Vector2i:
	return furniture_origin(WorldData.PLACEABLE_ALCHEMY, rect)


## M7a: top-left (world px) of placeable `p`'s picture (furniture_texture) on footprint `rect` (centred, its opaque bottom row on the
## footprint's bottom row of pixels).
static func furniture_origin(p: int, rect: Rect2i) -> Vector2i:
	var tex: Texture2D = furniture_texture(p)
	return Vector2i(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2 - tex.get_width() / 2,
		rect.end.y * Config.TILE - 1 - FURNITURE_BOTTOM_ROW)


## 2-3: the chest on footprint `rect` is drawn open (no area: none is). View only.
func show_chest_open(rect: Rect2i) -> void:
	if rect == chest_open:
		return
	chest_open = rect
	_add_tables()


func _drawn_open(p: int, rect: Rect2i) -> bool:
	return p == WorldData.PLACEABLE_CHEST and rect == chest_open


## 2-3: placeable `p`'s picture (the chest's shut).
static func furniture_texture(p: int) -> Texture2D:
	return FABLE_FURNITURE[p]


func _process(delta: float) -> void:
	if data != null and _ways_clean() != _entrance2_clean:
		refresh_entrance2()  # R84: the saint died (or a loaded world says it did); a hidden map too (verify reads it)
	if entities != null and entities.is_inside_tree() and not entities.is_visible_in_tree():
		if not _tinting.is_empty():
			_step_tints(CrystalLight.SEC)  # nobody sees it change
		return  # perf [11]: a hidden map's flames, glints and shakes wait (all by the wall clock: right again on the frame it shows)
	if not _tinting.is_empty():
		_step_tints(delta)
	var now: int = Time.get_ticks_msec()
	var t: int = now / FLAME_FRAME_MS
	for f: Sprite2D in _flames:
		if is_instance_valid(f):
			var phase: int = f.get_meta(&"phase", 0)
			f.frame = (t + phase) % FLAME_LOOP
	for i: int in range(_glints.size() - 1, -1, -1):
		var v: Variant = _glints[i]
		if not is_instance_valid(v):
			_glints.remove_at(i)  # its bag was taken
			continue
		var g: Sprite2D = v
		var offset: int = g.get_meta(&"phase", 0)
		g.visible = glint_on(now + offset)
	for c: Vector2i in _shakes.keys():
		var tree: SolidStage.Seen = _turning.get(c, null)
		var step: int = (now - _shakes[c]) / SHAKE_STEP_MS
		if tree == null or step >= SHAKE_STEPS.size():
			_shakes.erase(c)
			if tree != null:
				solids.push(tree, 0.0)
			continue
		solids.push(tree, SHAKE_STEPS[step])


func _physics_process(_delta: float) -> void:
	fade_trees()


## Playtest start-12: one tick of the trees' fade (the village's BEHIND_STEP a tick): every standing tree whose crown hides an
## awake heretic fades to VillageView.BEHIND_ALPHA, the others come back (this machine's player has the 3D view's hole: solid.gdshader). Only
## on the map shown.
func fade_trees() -> void:
	if data == null or entities == null or not entities.is_visible_in_tree():
		return
	if _faded.is_empty() and data.map_id != Config.MAP_SURFACE:
		return
	_scan_in -= 1
	if _scan_in <= 0:
		_scan_behind()
	var feet: Array[Vector2] = []
	for h: Heretic in _awake:
		if is_instance_valid(h) and h.visible and (h.anim == HereticSim.Anim.WALK or h.anim == HereticSim.Anim.ATTACK
				or h.anim == HereticSim.Anim.HURT):
			feet.append(h.position)
	var behind: Dictionary[Vector2i, bool] = {}
	for f: Vector2 in feet:
		for c: Vector2i in trees_hiding(data, f):
			behind[c] = true
	for c: Vector2i in behind:
		_faded[c] = true
	for c: Vector2i in _faded.keys():
		var sprite: Sprite2D = _tree_sprite(c) if data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE else null
		if sprite == null:
			_faded.erase(c)
			continue
		VillageView.fade(sprite, behind.has(c))
		if sprite.modulate.a >= 1.0:
			_faded.erase(c)


## The heretics among the entities.
func _scan_behind() -> void:
	_scan_in = TREE_SCAN_TICKS
	_awake.clear()
	for n: Node in entities.get_children():
		if n is Heretic:
			_awake.append(n as Heretic)


## The standing trees that hide a figure with its feet at `feet`, by their models' crowns and trunks (SolidArt.Spec.covers).
static func trees_hiding(d: WorldData, feet: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2i = Aim.cell_of(feet)
	var look: MapCam = MapCam.of(d)
	var deep: float = look.along / MapCam.OLD.rise  # px of the ground behind a px of the tree's picture
	var near: Rect2i = Rect2i(at.x - TREE_REACH.x, at.y, 2 * TREE_REACH.x, ceili(TREE_REACH.y * deep))  # its last row and column too
	if look.turns != 0:  # the same tiles before him, as the camera has them
		var box: Rect2 = Rect2(Vector2(at), Vector2.ZERO)
		for corner: Vector2 in [Vector2(-TREE_REACH.x, 0.0), Vector2(TREE_REACH.x, 0.0), Vector2(-TREE_REACH.x, near.size.y), Vector2(TREE_REACH.x, near.size.y)] as Array[Vector2]:
			box = box.expand(Vector2(at) + look.on_map(corner))
		near = Rect2i(Vector2i(box.position.floor()), Vector2i(box.size.ceil()) + Vector2i.ONE)
	var grid: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE]  # loop 12-23: read once (every tick, 120 tiles a foot)
	for y: int in range(maxi(near.position.y, 0), mini(near.end.y + 1, d.size.y)):
		var row: int = y * d.size.x
		for x: int in range(maxi(near.position.x, 0), mini(near.end.x + 1, d.size.x)):
			if grid[row + x] != WorldData.PLACEABLE_TREE:
				continue
			var c: Vector2i = Vector2i(x, y)
			var s: SolidArt.Spec = SolidArt.spec(SolidArt.tree_key(c, d.size))
			var foot: Vector2 = tree_foot(c)
			var off: Vector2 = look.in_picture(feet - foot)
			if s != null and off.y < 0.0 and s.covers(off / Vector2(1.0, deep) - Vector2(0.0, 8.0)):
				out.append(c)
	return out


## Whether a trunk stands right before who has the feet at `feet`, or a little to a side, as the camera has it: it hides his sword or an arm. Not with a wall or another thing
## before him too: what that hides of him would be drawn over it as well.
static func trunk_before(d: WorldData, feet: Vector2) -> bool:
	var at: Vector2i = Aim.cell_of(feet)
	var there: bool = false
	for y: int in range(maxi(at.y - TRUNK_REACH, 0), mini(at.y + TRUNK_REACH + 1, d.size.y)):
		for x: int in range(maxi(at.x - TRUNK_REACH, 0), mini(at.x + TRUNK_REACH + 1, d.size.x)):
			var c: Vector2i = Vector2i(x, y)
			var what: int = d.get_value(WorldData.Layer.PLACEABLE, c)
			var wall: bool = d.get_value(WorldData.Layer.WALL, c) != 0
			if what == 0 and not wall:
				continue
			var off: Vector2 = MapCam.now.in_picture(tree_foot(c) - Vector2(0.0, Config.TILE / 2) - feet)
			if absf(off.x) >= TRUNK_NEAR.x or off.y <= 0.0 or off.y >= TRUNK_NEAR.y:
				continue
			if wall or what != WorldData.PLACEABLE_TREE:
				return false
			there = true
	return there


## M7b: a chop landed on the tree on tile `c`: its picture shakes (PLACEHOLDER, SHAKE_STEPS).
func shake(c: Vector2i) -> void:
	if _tree_sprite(c) != null:
		_shakes[c] = Time.get_ticks_msec()


func _tree_sprite(c: Vector2i) -> Sprite2D:
	if not nodes.has(c) or not is_instance_valid(nodes[c]):
		return null
	return nodes[c].get_node_or_null(^"Sprite") as Sprite2D


## Where the trunk of the tree or stump on tile `c` stands (world px): its node, the y-sort's line.
static func tree_foot(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)


func _tree_key(c: Vector2i, stump: bool) -> StringName:
	return &"stump" if stump else SolidArt.tree_key(c, data.size)


func _add_tree(c: Vector2i, stump: bool) -> void:
	var foot: Vector2 = tree_foot(c)
	var n: Node2D = _node(c, "%s_%d_%d" % ["Stump" if stump else "Tree", c.x, c.y], foot)
	var key: StringName = _tree_key(c, stump)
	if not SolidArt.has(key):
		return
	var seen: SolidStage.Seen = solids.make(key, foot, 0.0, foot)
	seen.sprite.name = &"Sprite"
	n.add_child(seen.sprite)
	_turning[c] = seen


func _stop_turning(c: Vector2i) -> void:
	if _turning.has(c):
		solids.drop(_turning[c])
		_turning.erase(c)


## M8a: the merchant on tile `c` (a MerchantView at his feet, in the y-sorted entities).
func _add_merchant(c: Vector2i) -> void:
	var v: MerchantView = MerchantView.new()
	v.name = StringName("Merchant_%d_%d" % [c.x, c.y])
	v.position = Merchant.feet_of(c)
	v.face = Villagers.face_of(data.world_seed, &"merchant")
	entities.add_child(v)
	nodes[c] = v


## M8a: the merchant's view on tile `c`, or null.
func merchant_at(c: Vector2i) -> MerchantView:
	if not nodes.has(c) or not is_instance_valid(nodes[c]):
		return null
	return nodes[c] as MerchantView


## M7b: top-left (world px) of the lantern post picture on tile `c`.
static func post_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - POST_CENTRE_X, (c.y + 1) * Config.TILE - 1 - POST_BOTTOM_ROW)


func _add_lantern(c: Vector2i, out: bool = false) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, "Lantern_%d_%d" % [c.x, c.y], foot)
	var origin: Vector2i = post_origin(c)
	_sprite(n, FABLE_POST, Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
	if out:
		n.set_meta(CrystalLight.GLASS, CrystalLight.OUT)
		return
	var g: Sprite2D = _sprite(n, post_glow_texture(), Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS)
	g.name = &"Glow"
	g.material = unshaded_material()
	var l: PointLight2D = TorchLight.make(Config.LANTERN_LIGHT_RADIUS_PX, Config.LANTERN_LIGHT_ENERGY,
		Vector2(origin + POST_GLOW_AT))
	l.name = StringName("LanternLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


## M7b: the lantern post's glowing pixels (where its emissive mask is opaque), drawn unshaded.
static func post_glow_texture() -> ImageTexture:
	return _glow_of(FABLE_POST, POST_EMISSIVE)


## The pixels of `picture` where its mask `emissive` is opaque (cached by picture).
static func _glow_of(picture: Texture2D, emissive: Texture2D) -> ImageTexture:
	if not _glows.has(picture):
		var lit: Image = LightGen.to_rgba8(picture.get_image())
		var em: Image = LightGen.to_rgba8(emissive.get_image())
		var out: Image = Image.create_empty(lit.get_width(), lit.get_height(), false, Image.FORMAT_RGBA8)
		for y: int in lit.get_height():
			for x: int in lit.get_width():
				if em.get_pixel(x, y).a8 >= 128:
					out.set_pixel(x, y, lit.get_pixel(x, y))
		_glows[picture] = ImageTexture.create_from_image(out)
	return _glows[picture]


## Top-left (world px) of an arch drawn on footprint `rect` with its bottom row at `bottom_y`.
static func arch_origin(rect: Rect2i, bottom_y: int) -> Vector2i:
	return Vector2i(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2 - FABLE_ENTRANCE.get_width() / 2,
		bottom_y - ARCH_BOTTOM_ROW)


func _node(anchor: Vector2i, node_name: String, foot: Vector2) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = node_name
	n.position = foot
	entities.add_child(n)
	nodes[anchor] = n
	return n


func _sprite(parent: Node, tex: Texture2D, world_pos: Vector2, origin: Vector2, mask: int) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = world_pos - origin
	s.light_mask = mask
	parent.add_child(s)
	return s


static func foot_of(rect: Rect2i) -> Vector2:
	return Vector2(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2.0, rect.end.y * Config.TILE)


## 2-3 (● R70): the first dungeon's entrance (assets/concept/04-env/fable-structures entrance_f01: the
## arch with its steps drawn in, on the fable ash ramp; 48x48 with its opaque bottom row 42, so arch_origin
## places it) and its ash-dust decal (entrance_debris_f01, the entrance picture's top-left at DEBRIS_AT in it). The way out below
## is the same arch with its steps going up (FABLE_EXITS).
const FABLE_ENTRANCE: Texture2D = preload("res://art/fable/entrance_f01.png")
const FABLE_DEBRIS: Texture2D = preload("res://art/fable/entrance_debris_f01.png")
const DEBRIS_AT: Vector2i = Vector2i(24, -12)


func _add_entrance(rect: Rect2i) -> void:
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "Entrance", foot)
	var origin: Vector2i = arch_origin(rect, rect.end.y * Config.TILE - 1)
	_sprite(n, FABLE_ENTRANCE, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"
	var d: Sprite2D = _sprite(decals, FABLE_DEBRIS, Vector2(origin - DEBRIS_AT), Vector2.ZERO, Config.LIGHT_LAYER_WORLD)
	d.name = StringName("EntranceDebris_%d_%d" % [rect.position.x, rect.position.y])
	debris[rect.position] = d


## 2-3 (● gameplay-design §7 R75): the second dungeon's entrance, sealed (the altar below Config.ENTRANCE2_TIER) or open: its own
## pictures (assets/concept/04-env/fable-dungeon2 entrance2_*_f01, the first entrance's canvas and place), the gold seal glowing over the
## closed way.
const FABLE_ENTRANCE2_SEALED: Texture2D = preload("res://art/fable/dungeon2/entrance2_sealed_f01.png")
const FABLE_ENTRANCE2_SEAL: String = "res://art/fable/dungeon2/entrance2_sealed_f01_emissive.png"
const FABLE_ENTRANCE2_OPEN: Texture2D = preload("res://art/fable/dungeon2/entrance2_open_f01.png")
const ENTRANCE2_DEBRIS: Texture2D = preload("res://art/fable/dungeon2/entrance2_debris_f01.png")
## The ways in that are sealed first, by the map they lead to.
const SEALED_WAYS: Dictionary[int, int] = {Config.MAP_DUNGEON2: WorldData.PLACEABLE_ENTRANCE2, Config.MAP_DUNGEON3: WorldData.PLACEABLE_ENTRANCE3}


## 2-3: the second entrance's whole picture, sealed or open (placed by arch_origin: 48x48, opaque bottom row ARCH_BOTTOM_ROW).
static func entrance2_texture(open: bool) -> Texture2D:
	return FABLE_ENTRANCE2_OPEN if open else FABLE_ENTRANCE2_SEALED


## The third's (○ docs/design/foes.md 8, "갈라진 땅"): black columns that broke up through the meadow and lean together over the dark, on the same canvas and place.
## They go with that dungeon's art (no part of the repository): without them it has the second's.
const WAY3: String = "res://art/deep/way3"
const WAY3_STATES: Array[StringName] = [&"sealed", &"open", &"clean"]


static func has_way3() -> bool:
	return ResourceLoader.exists(WAY3 + "_open.png")


## What stands over the way down to `map`, and what lies round it (`under`).
static func way_texture(map: int, open: bool, clean: bool, under: bool = false) -> Texture2D:
	if map == Config.MAP_DUNGEON3 and has_way3():
		return load("%s_%s%s.png" % [WAY3, WAY3_STATES[2 if clean else int(open)], "_under" if under else ""]) as Texture2D
	var t: Texture2D = ENTRANCE2_DEBRIS if under else entrance2_texture(open)
	return cleansed(t) if clean else t


## R84 (사람이 정함: the spread stopped but the entrance looked the same): once the corrupted saint is dead (WorldProgress.boss2_dead) the open
## second entrance is drawn cleansed: its violet growths and the green and violet specks round it go to grey-brown stone and ash (cleansed:
## hue CLEANSE_HUE, saturation CLEANSE_S, value times CLEANSE_V), made in code from the same pictures.
const CLEANSE_HUE: float = 30.0 / 360.0
const CLEANSE_S: float = 0.12
const CLEANSE_V: float = 0.85
## Violet or green pixels at least this saturated are the corruption's (the arch's stone is a low-saturation warm grey).
const CLEANSE_MIN_S: float = 0.2
static var _cleansed: Dictionary[String, Texture2D] = {}


## Whether the second entrance in `d` (the third: `map`) is drawn cleansed (open, its boss dead).
static func entrance2_cleansed(d: WorldData, map: int = Config.MAP_DUNGEON2) -> bool:
	return d != null and d.open_to(map) and (WorldProgress.boss3_dead(d) if map == Config.MAP_DUNGEON3 else WorldProgress.boss2_dead(d))


func _ways_clean() -> Array[bool]:
	var out: Array[bool] = []
	for map: int in SEALED_WAYS:
		out.append(entrance2_cleansed(data, map))
	return out


## `tex` with its corruption's colours (violet and green, saturated) turned to grey-brown. Cached by picture.
static func cleansed(tex: Texture2D) -> Texture2D:
	var key: String = tex.resource_path
	if _cleansed.has(key):
		return _cleansed[key]
	var img: Image = LightGen.to_rgba8(tex.get_image())
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a == 0.0 or c.s < CLEANSE_MIN_S:
				continue
			var hue: float = c.h * 360.0
			if (hue >= 250.0 and hue <= 345.0) or (hue >= 55.0 and hue <= 150.0):
				img.set_pixel(x, y, Color.from_hsv(CLEANSE_HUE, CLEANSE_S, c.v * CLEANSE_V, c.a))
	_cleansed[key] = ImageTexture.create_from_image(img)
	return _cleansed[key]


static func entrance2_name(d: WorldData, map: int = Config.MAP_DUNGEON2) -> StringName:
	return StringName("Entrance%d%s" % [map, "Sealed" if not d.open_to(map) else "Cleansed" if entrance2_cleansed(d, map) else "Open"])


## 2-3: the second entrance and the third as the data has them now (none, sealed, open). GameWorld calls it when the altar's tier rises.
func refresh_entrance2() -> void:
	if data == null:
		return
	for anchor: Vector2i in nodes.keys():
		if is_instance_valid(nodes[anchor]) and nodes[anchor].has_meta(&"entrance2_rect"):
			_free(nodes[anchor])
			nodes.erase(anchor)
			if debris.has(anchor):
				_free(debris[anchor])
				debris.erase(anchor)
	_entrance2_clean = _ways_clean()
	for map: int in SEALED_WAYS:
		for rect: Rect2i in data.footprints(SEALED_WAYS[map]):
			_add_entrance2(rect, map)


func _add_entrance2(rect: Rect2i, map: int) -> void:
	var foot: Vector2 = foot_of(rect)
	var open: bool = data.open_to(map)
	var clean: bool = entrance2_cleansed(data, map)  # R84
	var n: Node2D = _node(rect.position, String(entrance2_name(data, map)), foot)
	n.set_meta(&"entrance2_rect", rect)
	var origin: Vector2i = arch_origin(rect, rect.end.y * Config.TILE - 1)
	_sprite(n, way_texture(map, open, clean), Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"
	if not open:
		var lit: Texture2D = load(WAY3 + "_seal.png") as Texture2D if map == Config.MAP_DUNGEON3 and has_way3() else HereticArt.glow(FABLE_ENTRANCE2_SEALED.resource_path, FABLE_ENTRANCE2_SEAL)
		var seal: Sprite2D = _sprite(n, lit, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD)
		seal.name = &"Seal"
		seal.material = unshaded_material()
	var d: Sprite2D = _sprite(decals, way_texture(map, open, clean, true), Vector2(origin - DEBRIS_AT),
		Vector2.ZERO, Config.LIGHT_LAYER_WORLD)
	d.name = StringName("Entrance%dDebris_%d_%d" % [map, rect.position.x, rect.position.y])
	debris[rect.position] = d


func _add_exit(rect: Rect2i) -> void:
	# The footprint is the wall face; the arch stands in it with its base on the face's bottom (2 px
	# past the face tiles, where the cliff tiles' face shadow ends).
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "Exit", foot)
	var origin: Vector2i = arch_origin(rect, rect.end.y * Config.TILE + 2)
	var l: PointLight2D = TorchLight.make(ARRIVAL_LIGHT_RADIUS_PX, ARRIVAL_LIGHT_ENERGY,
		DungeonGen.arrival_below(rect) - Vector2(0.0, ARRIVAL_LIGHT_UP_PX))  # playtest dungeon1-1
	l.name = &"ArrivalLight"
	l.color = ARRIVAL_LIGHT_COLOR
	lights.add_child(l)
	arrival_lights.append(l)
	_sprite(n, FABLE_EXITS[data.map_id], Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"


static func shrine_origin(rect: Rect2i) -> Vector2i:
	return Vector2i(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2 - FABLE_SHRINE.get_width() / 2,
		rect.end.y * Config.TILE - 1 - SHRINE_BOTTOM_ROW)


func _add_shrine(rect: Rect2i) -> void:
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "Shrine", foot)
	n.set_meta(&"shrine_rect", rect)
	var origin: Vector2i = shrine_origin(rect)
	_sprite(n, FABLE_SHRINE, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
	for i: int in SHRINE_FLAMES.size():
		var spec: Array = SHRINE_FLAMES[i]  # M12a: its demon-orange fire while it stands
		var large: bool = spec[0]
		var at: Vector2i = spec[1]
		var flame_name: String = spec[2]
		var phase: int = posmod(rect.position.x * 7 + rect.position.y * 3 + i * 2, FLAME_LOOP)
		var f: Sprite2D = _sprite(n, heretic_flame(large), Vector2(origin + at), foot, Config.LIGHT_LAYER_WORLD)
		f.name = StringName(flame_name)
		f.hframes = FLAME_FRAMES
		f.set_meta(&"phase", phase)
		_flames.append(f)
		var g: Sprite2D = _sprite(n, heretic_glow_texture(large), Vector2(origin + at), foot, Config.LIGHT_LAYER_WORLD)
		g.name = StringName(flame_name + "Glow")
		g.hframes = FLAME_FRAMES
		g.material = unshaded_material()
		g.set_meta(&"phase", phase)
		_flames.append(g)
	var l: PointLight2D = TorchLight.make(Config.HERETIC_FIRE_LIGHT_RADIUS_PX, Config.HERETIC_FIRE_LIGHT_ENERGY,
		Vector2(origin + SHRINE_LIGHT_AT) - foot)
	l.color = Config.HERETIC_FIRE_LIGHT_COLOR
	l.name = &"FireLight"
	n.add_child(l)


## A heretic flame strip.
static func heretic_flame(large: bool) -> Texture2D:
	return HERETIC_FLAME_LARGE if large else HERETIC_FLAME_SMALL


static func _heretic_flame_mask(large: bool) -> Texture2D:
	return HERETIC_FLAME_LARGE_EMISSIVE if large else HERETIC_FLAME_SMALL_EMISSIVE


## M12a: a heretic flame strip's glowing pixels (its _emissive mask's opaque pixels, the flame's own colours), the same 5-frame layout:
## drawn unshaded over the flame so the fire glows in the dark dungeon (like the lanterns' glow_texture).
static func heretic_glow_texture(large: bool) -> ImageTexture:
	var strip: Texture2D = heretic_flame(large)
	if not _heretic_glows.has(strip):
		var lit: Image = LightGen.to_rgba8(strip.get_image())
		var em: Image = LightGen.to_rgba8(_heretic_flame_mask(large).get_image())
		var out: Image = Image.create_empty(lit.get_width(), lit.get_height(), false, Image.FORMAT_RGBA8)
		for y: int in lit.get_height():
			for x: int in lit.get_width():
				if em.get_pixel(x, y).a8 >= 128:
					out.set_pixel(x, y, lit.get_pixel(x, y))
		_heretic_glows[strip] = ImageTexture.create_from_image(out)
	return _heretic_glows[strip]


## M4a: the broken shrine: its own picture (the same shrine knocked over).
func _add_broken_shrine(rect: Rect2i) -> void:
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "ShrineBroken", foot)
	n.set_meta(&"shrine_rect", rect)
	var origin: Vector2i = shrine_origin(rect)
	_sprite(n, FABLE_SHRINE_BROKEN, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"


## 2-3: top-left (world px) of the small shrine's picture on tile `c`.
static func ash_shrine_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - ASH_SHRINE_CENTRE_X, (c.y + 1) * Config.TILE - 1 - ASH_SHRINE_BOTTOM_ROW)


## 2-3: the small heretic shrine on tile `c`: standing (its fire glowing, its light) or broken (the rubble, dark).
func _add_ash_shrine(c: Vector2i, broken: bool) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, ("AshShrineBroken_%d_%d" if broken else "AshShrine_%d_%d") % [c.x, c.y], foot)
	var origin: Vector2i = ash_shrine_origin(c)
	_sprite(n, ASH_SHRINE_BROKEN if broken else ASH_SHRINE, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
	if broken:
		return
	var g: Sprite2D = _sprite(n, ash_glow_texture(false), Vector2(origin), foot, Config.LIGHT_LAYER_WORLD)
	g.name = &"Glow"
	g.material = unshaded_material()
	# Its fire's small light goes with the torches' (Lighting/Torches): the day clock's torch share (DayClock), off with the evening (F4).
	var l: PointLight2D = TorchLight.make(Config.ASH_SHRINE_LIGHT_RADIUS_PX, Config.ASH_SHRINE_LIGHT_ENERGY, Vector2(origin + ASH_SHRINE_FIRE_AT))
	l.color = Config.HERETIC_FIRE_LIGHT_COLOR
	l.name = StringName("AshShrineLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


## (Re)draws the tomb as its first tile says (its edits come a tile at a time).
func refresh_tomb() -> void:
	var rect: Rect2i = Tomb.on(data)
	for old: Vector2i in nodes.keys():
		if nodes[old].has_meta(&"tomb_rect"):
			_free(nodes[old])
			nodes.erase(old)
			if light_nodes.has(old):
				_free(light_nodes[old])
				light_nodes.erase(old)
	if not rect.has_area():
		return
	var foot: Vector2 = foot_of(rect)
	var shut: bool = Tomb.sealed_at(data, rect.position)
	var n: Node2D = _node(rect.position, "TombSealed" if shut else "TombOpen", foot)
	n.set_meta(&"tomb_rect", rect)
	_sprite(n, TOMB_SEALED if shut else TOMB_OPEN, foot - Vector2(TOMB_FOOT_AT), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
	if shut:
		var l: PointLight2D = TorchLight.make(Config.TOMB_LIGHT_RADIUS_PX, Config.TOMB_LIGHT_ENERGY, foot - Vector2(0, TOMB_LIGHT_UP_PX))
		l.name = &"TombLight"
		lights.add_child(l)
		light_nodes[rect.position] = l


## 2-3: the small shrine node `n` (a standing one: _add_ash_shrine) shows its cracked picture (`cracked`) or its whole one. CombatView
## calls it every frame from the shrine's HP (idempotent).
static func show_ash_shrine_cracked(n: Node2D, cracked: bool) -> void:
	var s: Sprite2D = n.get_node_or_null(^"Sprite") as Sprite2D
	var g: Sprite2D = n.get_node_or_null(^"Glow") as Sprite2D
	if s == null or g == null:
		return
	var want: Texture2D = ASH_SHRINE_CRACKED if cracked else ASH_SHRINE
	if s.texture != want:
		s.texture = want
		g.texture = ash_glow_texture(cracked)


## 2-3: the small shrine's fire pixels (its _emissive mask's opaque pixels, the picture's own colours), standing or cracked.
static func ash_glow_texture(cracked: bool) -> ImageTexture:
	if not _ash_glows.has(cracked):
		var lit: Image = LightGen.to_rgba8((ASH_SHRINE_CRACKED if cracked else ASH_SHRINE).get_image())
		var em: Image = LightGen.to_rgba8((ASH_SHRINE_CRACKED_EMISSIVE if cracked else ASH_SHRINE_EMISSIVE).get_image())
		var out: Image = Image.create_empty(lit.get_width(), lit.get_height(), false, Image.FORMAT_RGBA8)
		for y: int in lit.get_height():
			for x: int in lit.get_width():
				if em.get_pixel(x, y).a8 >= 128:
					out.set_pixel(x, y, lit.get_pixel(x, y))
		_ash_glows[cracked] = ImageTexture.create_from_image(out)
	return _ash_glows[cracked]


## Playtest craft-13: where the front village's lamp post's glass is (world px), or Vector2.INF without it.
static func village_lamp_at(d: WorldData) -> Vector2:
	if Village.kind_of(d) != Village.Kind.FRONT:
		return Vector2.INF  # R92: the oak village's lamps are VillageView's
	for e: Variant in Village.layout(Village.Kind.FRONT).sprites:
		var p: Dictionary = e
		if str(p["name"]) == "lamp":
			return Vector2(Village.origin_of(d) * Config.TILE) + Vector2(Village.num(p["x"]), Village.num(p["y"])) \
				+ Vector2(VILLAGE_LAMP_GLASS)
	return Vector2.INF


func _add_village_lamp() -> void:
	var at: Vector2 = village_lamp_at(data)
	if at == Vector2.INF or lights == null:
		return
	lamp_light = TorchLight.make(Config.LANTERN_LIGHT_RADIUS_PX, Config.LANTERN_LIGHT_ENERGY, at)
	lamp_light.name = &"VillageLamp"
	lights.add_child(lamp_light)


## M4a: where the sack sits on bag tile `c` (its opaque bottom row 2 px above the tile's bottom edge).
static func bag_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - SACK_CENTER_X, (c.y + 1) * Config.TILE - 3 - SACK_BOTTOM_ROW)


func _add_bag(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, "Bag_%d_%d" % [c.x, c.y], foot)
	_sprite(n, FABLE_SACK, Vector2(bag_origin(c)), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
	var g: Sprite2D = _sprite(n, glint_texture(), Vector2(bag_origin(c) + glint_at(FABLE_SACK)), foot, Config.LIGHT_LAYER_ACTORS)
	g.name = &"Glint"
	g.material = unshaded_material()
	var phase: int = int(WangTable.hash01(c.x, c.y) * BAG_GLINT_PERIOD_MS)
	g.set_meta(&"phase", phase)
	g.visible = glint_on(Time.get_ticks_msec() + phase)
	_glints.append(g)


## The pilgrim's pack on tile `c`: a step before the tile's lower edge, as the sack.
func _add_load(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, "Load_%d_%d" % [c.x, c.y], foot)
	_sprite(n, LOAD, foot - Vector2(LOAD_FOOT_AT) - Vector2(0, 2), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"


## Playtest dungeon1-3: where the glint sits in sack picture `tex`: the middle of its top row, one row down (on the knot).
static func glint_at(tex: Texture2D) -> Vector2i:
	var used: Rect2i = tex.get_image().get_used_rect()
	return Vector2i(used.position.x + used.size.x / 2 - 1, used.position.y + 1)


## Whether a glint is lit at `msec` (its own phase added).
static func glint_on(msec: int) -> bool:
	return posmod(msec, BAG_GLINT_PERIOD_MS) < BAG_GLINT_ON_MS


static func glint_texture() -> ImageTexture:
	if _glint_texture == null:
		var im: Image = Image.create(2, 1, false, Image.FORMAT_RGBA8)
		im.fill(BAG_GLINT)
		_glint_texture = ImageTexture.create_from_image(im)
	return _glint_texture


## A wall torch on wall tile `c` hangs on its face: sorted at the face tile's bottom edge.
static func wall_torch_origin(c: Vector2i) -> Vector2i:
	var face_bottom: int = c.y * Config.TILE + Config.TILE / 2 + Config.FACE_TOP_PX + Config.FACE_HEIGHT_PX - 1
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - FABLE_WALL_TORCH.get_width() / 2, face_bottom - WALL_TORCH_BOTTOM_ROW)


func _add_wall_torch(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 2) * Config.TILE)
	var n: Node2D = _node(c, "WallTorch_%d_%d" % [c.x, c.y], foot)
	var origin: Vector2i = wall_torch_origin(c)
	_sprite(n, FABLE_WALL_TORCH, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
	var at: Vector2i = origin + FLAME_AT
	var f: Sprite2D = _sprite(n, FLAME, Vector2(at), foot, Config.LIGHT_LAYER_WORLD)
	f.name = &"Flame"
	f.hframes = FLAME_FRAMES
	f.material = unshaded_material()
	f.set_meta(&"phase", posmod(c.x * 7 + c.y * 3, FLAME_LOOP))
	_flames.append(f)
	var l: PointLight2D = TorchLight.make(Config.WALL_TORCH_LIGHT_RADIUS_PX, Config.WALL_TORCH_LIGHT_ENERGY,
		Vector2(at + Vector2i(FLAME.get_width() / FLAME_FRAMES / 2, 6)))
	l.name = StringName("WallTorchLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


static func torch_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - FABLE_FLOOR_TORCH.get_width() / 2, (c.y + 1) * Config.TILE - 1 - FLOOR_TORCH_BOTTOM_ROW)


func _add_torch(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, "Torch_%d_%d" % [c.x, c.y], foot)
	var origin: Vector2i = torch_origin(c)
	_sprite(n, FABLE_FLOOR_TORCH, Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
	var at: Vector2i = origin + FLOOR_FLAME_AT
	var f: Sprite2D = _sprite(n, FLAME, Vector2(at), foot, Config.LIGHT_LAYER_ACTORS)
	f.name = &"Flame"
	f.hframes = FLAME_FRAMES
	f.material = unshaded_material()
	f.set_meta(&"phase", posmod(c.x * 5 + c.y * 3, FLAME_LOOP))
	_flames.append(f)
	var l: PointLight2D = TorchLight.make(Config.TORCH_LIGHT_RADIUS_PX, Config.TORCH_LIGHT_ENERGY, TorchThrow.middle(c) + torch_light_off())
	l.name = StringName("TorchLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


## Where a floor torch's light is from the middle of its tile (one in the air has it there too: TorchThrow).
static func torch_light_off() -> Vector2:
	return Vector2(torch_origin(Vector2i.ZERO) + FLOOR_FLAME_AT + Vector2i(FLAME.get_width() / FLAME_FRAMES / 2, 6)) - TorchThrow.middle(Vector2i.ZERO)


static func unshaded_material() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


## Nodes against the data: every footprint and torch tile drawn, nothing extra.
func verify() -> Dictionary[String, int]:
	var bad: int = 0
	var want: int = 0
	for p: int in [WorldData.PLACEABLE_ENTRANCE, WorldData.PLACEABLE_EXIT, WorldData.PLACEABLE_SHRINE,
			WorldData.PLACEABLE_SHRINE_BROKEN, WorldData.PLACEABLE_ALCHEMY, WorldData.PLACEABLE_WORKBENCH,
			WorldData.PLACEABLE_ANVIL, WorldData.PLACEABLE_RELIC, WorldData.PLACEABLE_CHEST, WorldData.PLACEABLE_CIRCLE]:
		for rect: Rect2i in data.footprints(p):
			want += 1
			if not nodes.has(rect.position) or nodes[rect.position].position != foot_of(rect) \
					or (p == WorldData.PLACEABLE_SHRINE_BROKEN) != (nodes[rect.position].name == &"ShrineBroken"):
				bad += 1
	for map: int in SEALED_WAYS:  # 2-3
		for rect: Rect2i in data.footprints(SEALED_WAYS[map]):
			want += 1
			if not nodes.has(rect.position) or nodes[rect.position].position != foot_of(rect) or nodes[rect.position].name != entrance2_name(data, map):
				bad += 1
	for v: int in Tomb.VALUES:
		for rect: Rect2i in data.footprints(v):
			want += 1
			var shut: bool = v == WorldData.PLACEABLE_TOMB_SEALED
			if not nodes.has(rect.position) or nodes[rect.position].name != (&"TombSealed" if shut else &"TombOpen") or light_nodes.has(rect.position) != shut:
				bad += 1
	var torches: int = 0
	var bags: int = 0
	var trees: int = 0
	var merchants: int = 0
	var ash_shrines: int = 0
	var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
	for i: int in grid.size():
		var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
		if grid[i] == WorldData.PLACEABLE_TORCH or grid[i] == WorldData.PLACEABLE_WALL_TORCH \
				or grid[i] == WorldData.PLACEABLE_LANTERN:
			want += 1
			torches += 1
			if not nodes.has(c) or not light_nodes.has(c):
				bad += 1
		elif grid[i] == WorldData.PLACEABLE_LANTERN_OUT:
			want += 1
			torches += 1
			if not nodes.has(c) or light_nodes.has(c):
				bad += 1
		elif grid[i] == WorldData.PLACEABLE_TREE or grid[i] == WorldData.PLACEABLE_STUMP:
			want += 1
			trees += 1  # M7b
			var key: StringName = _tree_key(c, grid[i] == WorldData.PLACEABLE_STUMP)
			if not nodes.has(c) or light_nodes.has(c) or not _turning.has(c) or _turning[c].spec.key != key:
				bad += 1
		elif grid[i] in WorldData.BAGS:
			want += 1
			bags += 1
			if not nodes.has(c) or light_nodes.has(c):
				bad += 1
		elif grid[i] == WorldData.PLACEABLE_MERCHANT:
			want += 1
			merchants += 1  # M8a
			if merchant_at(c) == null or light_nodes.has(c) or merchant_at(c).position != Merchant.feet_of(c):
				bad += 1
		elif grid[i] == WorldData.PLACEABLE_ASH_SHRINE or grid[i] == WorldData.PLACEABLE_ASH_SHRINE_BROKEN:
			want += 1
			ash_shrines += 1  # 2-3: a standing one's light is with the torches' (none once broken)
			var broken: bool = grid[i] == WorldData.PLACEABLE_ASH_SHRINE_BROKEN
			if not nodes.has(c) or light_nodes.has(c) == broken or String(nodes[c].name).begins_with("AshShrineBroken") != broken:
				bad += 1
	bad += maxi(nodes.size() - want, 0)
	return {"fixtures": nodes.size(), "torches": torches, "bags": bags, "trees": trees, "merchants": merchants,
		"ash_shrines": ash_shrines, "lights": light_nodes.size(), "mismatches": bad}


func _free(n: Node) -> void:
	if is_instance_valid(n):
		n.get_parent().remove_child(n)
		n.free()
