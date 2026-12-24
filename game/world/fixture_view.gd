class_name FixtureView
extends Node
## Draws a map's placeables other than the altar (M3a): the surface's dungeon entrance, the dungeon's
## exit stairs and heretic shrine, decorative wall torches and placed torches, with the torches'
## lights. Sprites go under the y-sorted Entities (node = the footprint's bottom edge, like the altar,
## so characters south of it are drawn in front), ground decals under Decals (below the entities),
## lights under Lighting's Torches node. GameWorld rebuilds it on load_data and updates the tile a
## PLACEABLE edit touches (a torch placed, a wall torch falling with its wall).
##
## Art (04-env, adoption candidates; README "그림 출처"):
##   entrance  dungeon_entrance_v02 + dungeon_entrance_stairs_v01 (steps down) on the footprint, its
##             debris (dungeon_entrance_debris_v01) as a ground decal around it
##   exit      PLACEHOLDER: the same arch with the stairs overlay flipped upside down (steps going up
##             toward the light), set into the wall face above its footprint. No exit art exists
##   shrine    heretic_shrine_v02. M12a (● brief §5.7 R49 heretic-side fire = demon orange): it burns while it stands with the candB
##             flames (04-env flame_heretic_large_candB_v01 on its two front corners, flame_heretic_small_candB_v01 on its top skull, where
##             the 04-env candidates sheet put them: SHRINE_FLAMES), 4 frames looped, each drawn on the world light with its glowing
##             pixels (its _emissive mask) again unshaded, and an orange point light (Config.HERETIC_FIRE_LIGHT_*: light only, never
##             safety); broken, its fire is out (M4a's broken picture, no flame, no light)
##   wall torch  prop_wall_torch_a_v02 with the shared large flame (flame_large_v01 frames 1-4,
##             unshaded, at the 04-env mockup's anchor) and a small light
##   torch     prop_lantern_ground_v03_lit (the ground lantern a player sets down in the 04-env mockup;
##             no torch art exists), its glowing pixels (prop_lantern_ground_v03_emissive) unshaded
## M4a:
##   bag       a death bag: PLACEHOLDER 04-env prop_sack_small_v03 (no death bag art exists) on its tile
##   broken shrine  PLACEHOLDER composed from our art: heretic_shrine_v02's slab (its rows from
##             SHRINE_SLAB_TOP down, the skull stack gone) with 04-env prop_bone_pile_a_v02 tumbled on it
## M6a:
##   alchemy table  04-env alchemy_table_v05 (adoption candidate) on its footprint (Config.ALCHEMY_FOOTPRINT),
##             its opaque bottom row on the footprint's bottom, centred; its back half over the tile behind
## M7a (the same rule for each: FURNITURE, its opaque bottom row on the footprint's bottom, centred):
##   workbench    04-env workbench_v03 (the latest touch-up: a mallet and a saw drawn by hand on the top)
##   anvil        04-env anvil_v03 (the iron brightened: v02 read as a black lump at 1x, its known weak spot)
##   relic bench  04-env relic_bench_v03 (its candle's flame is the shared flame_small_v01 at (37, -4) of the picture,
##             4 frames looped, unshaded, like the wall torch's large flame; no light of its own: PROVISIONAL)
##   storage chest  04-env storage_chest_v02 (the long low chest, adoption candidate)
## M7b (one tile each, the node at the tile's bottom edge for the y-sort):
##   tree     04-env tree_v02 (64x80, adoption candidate): its opaque bottom row 72 on the tile's bottom row of pixels, its
##            column 32 on the tile's centre (the art notes' rule: top-left = (x*16 + 8 - 32, (y+1)*16 - 1 - 72)); the crown
##            rises about 4.4 tiles and is only drawn (it blocks nothing). World light. A chop shakes it (shake(): the
##            picture 1 px aside for a few frames, a PLACEHOLDER drawn in code: no shake or fall frames exist)
##   stump    04-env stump_v01 (the same canvas and place as the tree: felling swaps the texture)
##   lantern  04-env prop_lantern_post_c_v03_lit (the lantern post with a stone base, lit) with its glowing pixels
##            (prop_lantern_post_c_v03_emissive) unshaded and a light like the placed torch's (Config.LANTERN_LIGHT_*)
## M8a (one tile):
##   merchant  03-pixel merchant_v02_idle (M8: the pilgrim merchant's breathing idle, rows south / east / north, west mirrored;
##            world/merchant_view.gd), a MerchantView node at his feet (Merchant.feet_of)

const ARCH: Texture2D = preload("res://art/env/dungeon_entrance_v02.png")
const STAIRS: Texture2D = preload("res://art/env/dungeon_entrance_stairs_v01.png")
const DEBRIS: Texture2D = preload("res://art/env/dungeon_entrance_debris_v01.png")
const SHRINE: Texture2D = preload("res://art/env/heretic_shrine_v02.png")
const WALL_TORCH: Texture2D = preload("res://art/env/prop_wall_torch_a_v02.png")
const FLAME: Texture2D = preload("res://art/env/flame_large_v01.png")
const LANTERN: Texture2D = preload("res://art/env/prop_lantern_ground_v03_lit.png")
const LANTERN_EMISSIVE: Texture2D = preload("res://art/env/prop_lantern_ground_v03_emissive.png")
const SACK: Texture2D = preload("res://art/env/prop_sack_small_v03.png")
## M6a: the alchemy table (04-env alchemy_table_v05, 48x32: opaque rows 3..27, columns 4..43, centred).
const TABLE: Texture2D = preload("res://art/env/alchemy_table_v05.png")
const TABLE_BOTTOM_ROW: int = 27
## M7a: the station and chest pictures and their opaque bottom rows (measured: workbench_v03 rows 4..25, anvil_v03 3..27,
## relic_bench_v03 2..30, storage_chest_v02 7..25); the relic bench's flame (flame_small_v01: 5 frames of 4x7, the 5th the
## ember) and where its frame's top-left sits in the bench's picture.
const WORKBENCH: Texture2D = preload("res://art/env/workbench_v03.png")
const ANVIL: Texture2D = preload("res://art/env/anvil_v03.png")
const RELIC_BENCH: Texture2D = preload("res://art/env/relic_bench_v03.png")
const CHEST: Texture2D = preload("res://art/env/storage_chest_v02.png")
const SMALL_FLAME: Texture2D = preload("res://art/env/flame_small_v01.png")
const RELIC_FLAME_AT: Vector2i = Vector2i(37, -4)
## M12a: the heretic-side flames (● brief §5.7 R49 candB, demon orange): strips of 5 frames (4 looped + the 5th an ember) of 8x13 (large)
## and 5x8 (small), and their emissive masks (A=255 where a pixel glows).
const HERETIC_FLAME_LARGE: Texture2D = preload("res://art/env/flame_heretic_large_candB_v01.png")
const HERETIC_FLAME_LARGE_EMISSIVE: Texture2D = preload("res://art/env/flame_heretic_large_candB_v01_emissive.png")
const HERETIC_FLAME_SMALL: Texture2D = preload("res://art/env/flame_heretic_small_candB_v01.png")
const HERETIC_FLAME_SMALL_EMISSIVE: Texture2D = preload("res://art/env/flame_heretic_small_candB_v01_emissive.png")
## M12a (IMPL, measured on the 04-env candidates sheet stage4_candidates_v01, candB panel: frame 1 of each matches there exactly): the
## standing shrine's flames [large?, the frame's top-left in heretic_shrine_v02's picture, node name] and where its light sits (picture px).
const SHRINE_FLAMES: Array[Array] = [[true, Vector2i(3, 22), "FlameLeft"], [true, Vector2i(37, 22), "FlameRight"],
	[false, Vector2i(21, 3), "FlameTop"]]
const SHRINE_LIGHT_AT: Vector2i = Vector2i(24, 26)
## The new set's dungeon fixtures (ArtStyle.fable; assets/concept/04-env/fable-dungeon1, its src/build.py): the shrine standing and broken,
## its flames, the wall torch and its flame, and the way out of each dungeon. The old pictures' canvases, bottom rows and frames (5: 4
## looped + the ember); only the torch's flame is wider (8x12, was 6x10). Measured in build.py: a looped flame's lower part is the same in
## every frame.
const FABLE_SHRINE: Texture2D = preload("res://art/fable/dungeon1/heretic_shrine_f01.png")
const FABLE_SHRINE_BROKEN: Texture2D = preload("res://art/fable/dungeon1/heretic_shrine_broken_f01.png")
const FABLE_HERETIC_FLAME_LARGE: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_large_f01.png")
const FABLE_HERETIC_FLAME_LARGE_EMISSIVE: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_large_f01_emissive.png")
const FABLE_HERETIC_FLAME_SMALL: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_small_f01.png")
const FABLE_HERETIC_FLAME_SMALL_EMISSIVE: Texture2D = preload("res://art/fable/dungeon1/flame_heretic_small_f01_emissive.png")
## SHRINE_FLAMES for the new picture: in its two stone bowls and between the skull's horns.
const FABLE_SHRINE_FLAMES: Array[Array] = [[true, Vector2i(5, 16), "FlameLeft"], [true, Vector2i(36, 16), "FlameRight"],
	[false, Vector2i(22, 8), "FlameTop"]]
const FABLE_WALL_TORCH: Texture2D = preload("res://art/fable/dungeon1/wall_torch_f01.png")
const FABLE_FLAME: Texture2D = preload("res://art/fable/dungeon1/flame_torch_f01.png")
## R83 (dungeon1-11): the torch put down on the floor (the lantern was the hand lantern's look): a pole in a stone with the wall torch's
## flame over its wrapped head. Same 24x24 canvas and bottom row as the lantern (torch_origin). assets/concept/04-env/fable-dungeon1.
const FABLE_FLOOR_TORCH: Texture2D = preload("res://art/fable/dungeon1/floor_torch_f01.png")
const FABLE_FLOOR_FLAME_AT: Vector2i = Vector2i(8, -4)
const FABLE_FLAME_AT: Vector2i = Vector2i(12, 1)
const FABLE_EXITS: Dictionary[int, Texture2D] = {
	Config.MAP_DUNGEON: preload("res://art/fable/dungeon1/exit_f01.png"),
	Config.MAP_DUNGEON2: preload("res://art/fable/dungeon1/exit2_f01.png"),
}
## R89: the magic circle, one picture in both sets (assets/concept/05-ui/fable-icons/src/elements.py).
const MAGIC_CIRCLE: Texture2D = preload("res://art/env/magic_circle_f01.png")
## Placeable -> [picture, opaque bottom row, node name prefix] (the alchemy table's row is M6a's).
const FURNITURE: Dictionary[int, Array] = {
	WorldData.PLACEABLE_ALCHEMY: [TABLE, TABLE_BOTTOM_ROW, "AlchemyTable"],
	WorldData.PLACEABLE_WORKBENCH: [WORKBENCH, 25, "Workbench"],
	WorldData.PLACEABLE_ANVIL: [ANVIL, 27, "Anvil"],
	WorldData.PLACEABLE_RELIC: [RELIC_BENCH, 30, "RelicBench"],
	WorldData.PLACEABLE_CHEST: [CHEST, 25, "StorageChest"],
	WorldData.PLACEABLE_CIRCLE: [MAGIC_CIRCLE, FABLE_BOTTOM_ROW, "MagicCircle"],
}
## 2-3 (● R70, ArtStyle.fable): the new set's stations, chest, lanterns and sack (assets/concept/04-env/fable-stations, its src/build.py).
## The footprints and the bottom row's place are the old ones; the canvas is 48x48 for all (the old one 48x32, the anvil's 32x32). Every picture,
## the open chest too, is at most 29 px tall, so a player right behind it (about 17 px) stays in sight.
const FABLE_BOTTOM_ROW: int = 45
const FABLE_FURNITURE: Dictionary[int, Texture2D] = {
	WorldData.PLACEABLE_ALCHEMY: preload("res://art/fable/stations/alchemy_table_f01.png"),
	WorldData.PLACEABLE_WORKBENCH: preload("res://art/fable/stations/workbench_f01.png"),
	WorldData.PLACEABLE_ANVIL: preload("res://art/fable/stations/anvil_f01.png"),
	WorldData.PLACEABLE_RELIC: preload("res://art/fable/stations/relic_bench_f01.png"),
	WorldData.PLACEABLE_CHEST: preload("res://art/fable/stations/storage_chest_f01.png"),
	WorldData.PLACEABLE_CIRCLE: preload("res://art/fable/stations/magic_circle_f01.png"),
}
## The chest with its lid thrown back (the same box, pixel for pixel): while this machine's player has its window open (show_chest_open).
const FABLE_CHEST_OPEN: Texture2D = preload("res://art/fable/stations/storage_chest_open_f01.png")
const FABLE_RELIC_FLAME_AT: Vector2i = Vector2i(36, 12)
const FABLE_LANTERN: Texture2D = preload("res://art/fable/stations/lantern_f01.png")
const FABLE_LANTERN_EMISSIVE: Texture2D = preload("res://art/fable/stations/lantern_f01_emissive.png")
const FABLE_POST: Texture2D = preload("res://art/fable/stations/lantern_post_f01.png")
const FABLE_POST_EMISSIVE: Texture2D = preload("res://art/fable/stations/lantern_post_f01_emissive.png")
const FABLE_SACK: Texture2D = preload("res://art/fable/stations/sack_f01.png")
const BONES: Texture2D = preload("res://art/env/prop_bone_pile_a_v02.png")
## M4a: the shrine art's slab starts at this row (the skull stack is above it); the bone pile's opaque
## bottom row and where it lands on the slab (shrine image row); the sack's opaque bottom row and centre.
const SHRINE_SLAB_TOP: int = 33
const BONES_BOTTOM_ROW: int = 27
const BONES_ON_ROW: int = 40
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

## Arch art (48x48): opaque rows end at 42, the arch is centred; the stairs overlay's opaque box.
const ARCH_BOTTOM_ROW: int = 42
const STAIRS_BOX: Rect2i = Rect2i(15, 20, 18, 15)
## The debris image has the arch at (24, 12).
const DEBRIS_ARCH_AT: Vector2i = Vector2i(24, 12)
const SHRINE_BOTTOM_ROW: int = 47
## Wall torch (32x32): opaque bottom row 30, centre column 16; flame frame top-left at (9, -4) (the
## 04-env mockup's LIGHT_ANCHORS), 5 frames of 6x10, the 5th the ember (not looped).
const WALL_TORCH_BOTTOM_ROW: int = 30
const FLAME_AT: Vector2i = Vector2i(9, -4)
const FLAME_FRAMES: int = 5
const FLAME_LOOP: int = 4
const FLAME_FRAME_MS: int = 140
## Ground lantern (24x24): opaque bottom row 21, centre column 12, glass centre (12, 14).
const LANTERN_BOTTOM_ROW: int = 21
const LANTERN_GLOW_AT: Vector2i = Vector2i(12, 14)
## M7b: the tree and its stump (64x80, one canvas): opaque bottom row 72, the trunk on column 32 (the art notes: the trunk's
## outline x 30-36); the lantern post (32x48): opaque bottom row 46, centre column 16, glass centre (16, 14).
const TREE: Texture2D = preload("res://art/env/tree_v02.png")
const STUMP: Texture2D = preload("res://art/env/stump_v01.png")
const TREE_BOTTOM_ROW: int = 72
const TREE_CENTRE_X: int = 32
## R93 (ArtStyle.fable): the new set's trees and stumps are solid models (SolidArt: tree_0 .. tree_9 by tile, stump), the trunk's foot in the middle of
## the tile's bottom edge, turned by the map's SolidStage, which holds their shadows.
const POST: Texture2D = preload("res://art/env/prop_lantern_post_c_v03_lit.png")
const POST_EMISSIVE: Texture2D = preload("res://art/env/prop_lantern_post_c_v03_emissive.png")
const POST_BOTTOM_ROW: int = 46
const POST_CENTRE_X: int = 16
const POST_GLOW_AT: Vector2i = Vector2i(16, 14)
## M7b, PLACEHOLDER: a chopped tree's picture moves this many px aside, one step every SHAKE_STEP_MS (then stands).
const SHAKE_STEPS: PackedInt32Array = [1, -1, 1, 0]
const SHAKE_STEP_MS: int = 40
## 2-3 (● gameplay-design §3.7 R70): the ash zones' small heretic shrine (WorldData.PLACEABLE_ASH_SHRINE, one tile; PixelLab in the
## new picture style, assets/concept/04-env/heretic-shrine, both picture sets): standing, cracked (CombatView swaps it in at half its HP or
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
## Playtest dungeon1-1 / dungeon2-2: a small light at each dungeon's arrival (under the exit stairs), so the first screen is never black when
## the wall torches stand far off. View only (light, never safety; no tile, so the generated dungeon stays), with the torches' lights (Lighting's
## Torches: dimmed, hidden with the darkness), but not one of light_nodes (verify counts the torches'). PROVISIONAL (by eye): a little under a
## wall torch's reach, pale like the day coming down the stairs, centred this far over the arrival feet.
const ARRIVAL_LIGHT_RADIUS_PX: int = 44
const ARRIVAL_LIGHT_ENERGY: float = 0.7
const ARRIVAL_LIGHT_COLOR: Color = Color(0.92, 0.9, 1.0)
const ARRIVAL_LIGHT_UP_PX: float = 8.0
## Playtest start-12: a standing tree's crown hides whoever is behind it, so it turns see-through (VillageView's fade and covers(), the
## village pieces' rule) while this machine's player or an awake heretic stands behind it (in its picture's opaque box, north of its trunk's
## foot). PROVISIONAL: how often (ticks) the entities are looked through again for the player and the heretics.
const TREE_SCAN_TICKS: int = 6
## R93: how many tiles to a side and below him a solid tree can stand and still hide someone (the widest 105 px, the tallest 86).
const FABLE_REACH: Vector2i = Vector2i(5, 7)
## Placeables drawn one tile at a time (update_cell).
const TILE_FIXTURES: Array[int] = [WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_WALL_TORCH, WorldData.PLACEABLE_BAG,
	WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP, WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_MERCHANT,
	WorldData.PLACEABLE_ASH_SHRINE, WorldData.PLACEABLE_ASH_SHRINE_BROKEN]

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
var _flames: Array[Sprite2D] = []
## R84: whether the second entrance was last drawn cleansed (_process redraws it when the saint's death changes it).
var _entrance2_clean: bool = false
## Playtest dungeon1-3: the death bags' glints (blinked in _process).
var _glints: Array[Sprite2D] = []
static var _glint_texture: ImageTexture
## 2-3: the chest drawn open (its footprint; no area = none).
var chest_open: Rect2i = Rect2i()

static var _glows: Dictionary[Texture2D, ImageTexture] = {}
static var _unshaded: CanvasItemMaterial
## M12a: the heretic flames' glowing pixels, by flame strip (large, small; each picture set's own).
static var _heretic_glows: Dictionary[Texture2D, ImageTexture] = {}
## 2-3: the small shrine's fire pixels (standing, cracked).
static var _ash_glows: Dictionary[bool, ImageTexture] = {}
## M7b: trees being shaken (tile -> the msec the shake started).
var _shakes: Dictionary[Vector2i, int] = {}
## Playtest start-12: the trees not whole now (fading or faded), what is looked for behind them (found every TREE_SCAN_TICKS) and the
## standing tree's opaque box in its picture (by picture set).
var _faded: Dictionary[Vector2i, bool] = {}
## R93: what turns the solid trees, and those (tile -> what it turns, and its shadow).
var solids: SolidStage
var _turning: Dictionary[Vector2i, SolidStage.Seen] = {}
var _shadows: Dictionary[Vector2i, Sprite2D] = {}
var _me: Player = null
var _awake: Array[Heretic] = []
var _scan_in: int = 0
static var _tree_boxes: Dictionary[Texture2D, Rect2i] = {}
## Playtest p2-menus-7: the dungeon entrances' nodes (the arch with its steps and seal, both entrances), faded the trees' way.
var _arches: Array[Node2D] = []


func setup(p_data: WorldData, p_entities: Node2D, p_decals: Node2D, p_lights: Node2D, p_solids: SolidStage = null) -> void:
	clear()
	if p_solids != null:
		solids = p_solids
	elif solids == null:
		solids = SolidStage.new()  # a view by itself (tests)
		add_child(solids)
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
	_add_village_lamp()
	var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
	for i: int in grid.size():
		if TILE_FIXTURES.has(grid[i]):
			update_cell(Vector2i(i % data.size.x, i / data.size.x))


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
	debris.clear()
	_flames.clear()
	_glints.clear()
	_shakes.clear()
	_faded.clear()
	_arches.clear()
	_me = null
	_awake.clear()
	chest_open = Rect2i()


## Shows what the data has on torch tile `c` now (a placed torch or a wall torch, or nothing). M4a: a
## death bag tile the same way; a shrine tile redraws the shrine (standing or broken).
func update_cell(c: Vector2i) -> void:
	var p: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	if p == WorldData.PLACEABLE_SHRINE or p == WorldData.PLACEABLE_SHRINE_BROKEN or _shrine_anchor_of(c) != Walls.NO_CELL:
		_add_shrines()
		return
	if p == WorldData.PLACEABLE_ENTRANCE2 or _anchor_with(&"entrance2_rect", c) != Walls.NO_CELL:
		refresh_entrance2()  # 2-3: put down as two tile edits; each redraws it
		return
	if FURNITURE.has(p) or _anchor_with(&"table_rect", c) != Walls.NO_CELL:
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
	match p:
		WorldData.PLACEABLE_TORCH:
			_add_torch(c)
		WorldData.PLACEABLE_WALL_TORCH:
			_add_wall_torch(c)
		WorldData.PLACEABLE_BAG:
			_add_bag(c)
		WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP:
			_add_tree(c, p == WorldData.PLACEABLE_STUMP)
		WorldData.PLACEABLE_LANTERN:
			_add_lantern(c)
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


## M6a: (re)draws every alchemy table footprint. M7a: every FURNITURE footprint (the stations, the chest).
func _add_tables() -> void:
	for anchor: Vector2i in nodes.keys():
		var n: Node2D = nodes[anchor]
		if is_instance_valid(n) and n.has_meta(&"table_rect"):
			var old_flame: Sprite2D = n.get_node_or_null(^"Flame") as Sprite2D
			if old_flame != null:
				_flames.erase(old_flame)
			_free(n)
			nodes.erase(anchor)
	for p: int in FURNITURE:
		var row: Array = FURNITURE[p]
		var tex: Texture2D = furniture_texture(p)
		for rect: Rect2i in data.footprints(p):
			var foot: Vector2 = foot_of(rect)
			var n2: Node2D = _node(rect.position, "%s_%d_%d" % [row[2], rect.position.x, rect.position.y], foot)
			n2.set_meta(&"table_rect", rect)
			var origin: Vector2i = furniture_origin(p, rect)
			_sprite(n2, FABLE_CHEST_OPEN if _drawn_open(p, rect) else tex, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
			if p == WorldData.PLACEABLE_RELIC:
				var flame_at: Vector2i = FABLE_RELIC_FLAME_AT if ArtStyle.fable else RELIC_FLAME_AT
				var f: Sprite2D = _sprite(n2, SMALL_FLAME, Vector2(origin + flame_at), foot, Config.LIGHT_LAYER_WORLD)
				f.name = &"Flame"
				f.hframes = FLAME_FRAMES
				f.material = unshaded_material()
				f.set_meta(&"phase", posmod(rect.position.x * 7 + rect.position.y * 3, FLAME_LOOP))
				_flames.append(f)


## M6a: top-left (world px) of the table art on footprint `rect`: centred, its opaque bottom row on the
## footprint's bottom row of pixels.
static func table_origin(rect: Rect2i) -> Vector2i:
	return furniture_origin(WorldData.PLACEABLE_ALCHEMY, rect)


## M7a: top-left (world px) of placeable `p`'s FURNITURE picture on footprint `rect` (centred, its opaque bottom row on the
## footprint's bottom row of pixels).
static func furniture_origin(p: int, rect: Rect2i) -> Vector2i:
	var row: Array = FURNITURE[p]
	var tex: Texture2D = furniture_texture(p)
	var bottom: int = FABLE_BOTTOM_ROW if ArtStyle.fable else row[1]
	return Vector2i(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2 - tex.get_width() / 2,
		rect.end.y * Config.TILE - 1 - bottom)


## 2-3: the chest on footprint `rect` is drawn open (no area: none is). View only, new set only (the old one has no open chest).
func show_chest_open(rect: Rect2i) -> void:
	if rect == chest_open:
		return
	chest_open = rect
	_add_tables()


func _drawn_open(p: int, rect: Rect2i) -> bool:
	return ArtStyle.fable and p == WorldData.PLACEABLE_CHEST and rect == chest_open


## 2-3: placeable `p`'s picture in the current picture set.
static func furniture_texture(p: int) -> Texture2D:
	if ArtStyle.fable:
		return FABLE_FURNITURE[p]
	var row: Array = FURNITURE[p]
	return row[0]


func _process(_delta: float) -> void:
	if data != null and entrance2_cleansed(data) != _entrance2_clean:
		refresh_entrance2()  # R84: the saint died (or a loaded world says it did); a hidden map too (verify reads it)
	if entities != null and entities.is_inside_tree() and not entities.is_visible_in_tree():
		return  # perf [11]: a hidden map's flames, glints and shakes wait (all by the wall clock: right again on the frame it shows)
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
		var sprite: Sprite2D = _tree_sprite(c)
		var step: int = (now - _shakes[c]) / SHAKE_STEP_MS
		if sprite == null or step >= SHAKE_STEPS.size():
			_shakes.erase(c)
			if sprite != null:
				sprite.position.x = tree_rest_x(c)
			continue
		sprite.position.x = tree_rest_x(c) + SHAKE_STEPS[step]


func _physics_process(_delta: float) -> void:
	fade_trees()


## Playtest start-12: one tick of the trees' fade (the village's BEHIND_STEP a tick): every standing tree whose crown hides this machine's
## player or an awake heretic fades to VillageView.BEHIND_ALPHA, the others come back. Only on the map shown.
func fade_trees() -> void:
	if data == null or entities == null or not entities.is_visible_in_tree():
		return
	if _faded.is_empty() and data.map_id != Config.MAP_SURFACE:
		return
	_scan_in -= 1
	if _scan_in <= 0 or (_me != null and not is_instance_valid(_me)):
		_scan_behind()
	var feet: Array[Vector2] = []
	if _me != null and is_instance_valid(_me) and _me.visible:
		feet.append(_me.sim_position)
	for h: Heretic in _awake:
		if is_instance_valid(h) and h.visible and (h.anim == HereticSim.Anim.WALK or h.anim == HereticSim.Anim.ATTACK
				or h.anim == HereticSim.Anim.HURT):
			feet.append(h.position)
	_fade_arches(feet)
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


## Playtest p2-menus-7: one tick of the entrances' fade, the trees' rule (VillageView.covers) on the arch picture's opaque box, its foot the
## footprint's bottom edge (the row above is walkable and the 48 px arch hid whoever stood there).
func _fade_arches(feet: Array[Vector2]) -> void:
	for i: int in range(_arches.size() - 1, -1, -1):
		var n: Node2D = _arches[i]
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			_arches.remove_at(i)  # the second entrance redrawn (refresh_entrance2)
			continue
		var arch: Sprite2D = n.get_node(^"Arch") as Sprite2D
		var box: Rect2i = tree_box(arch.texture)
		var drawn: Rect2 = Rect2(n.position + arch.position + Vector2(box.position), Vector2(box.size))
		var behind: bool = false
		for f: Vector2 in feet:
			behind = behind or VillageView.covers(drawn, n.position.y, f, 0.0)
		VillageView.fade(n, behind)


## This machine's player (`controls`) and the heretics among the entities.
func _scan_behind() -> void:
	_scan_in = TREE_SCAN_TICKS
	_me = null
	_awake.clear()
	for n: Node in entities.get_children():
		if n is Player and (n as Player).controls:
			_me = n as Player
		elif n is Heretic:
			_awake.append(n as Heretic)


## The standing trees that hide a figure with its feet at `feet`: the old set's by its picture's opaque box (VillageView.covers), the new set's by
## its model's crown and trunk (SolidArt.Spec.covers).
static func trees_hiding(d: WorldData, feet: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var fable: bool = ArtStyle.fable
	var box: Rect2i = tree_box(TREE)
	var reach_x: int = FABLE_REACH.x if fable else ceili(float(TREE.get_width()) / Config.TILE) + 1
	var reach_y: int = FABLE_REACH.y if fable else ceili(float(TREE.get_height()) / Config.TILE) + 1
	var at: Vector2i = Aim.cell_of(feet)
	var grid: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE]  # loop 12-23: read once (every tick, 120 tiles a foot)
	for y: int in range(maxi(at.y, 0), mini(at.y + reach_y + 1, d.size.y)):
		var row: int = y * d.size.x
		for x: int in range(maxi(at.x - reach_x, 0), mini(at.x + reach_x + 1, d.size.x)):
			if grid[row + x] != WorldData.PLACEABLE_TREE:
				continue
			var c: Vector2i = Vector2i(x, y)
			if fable:
				var s: SolidArt.Spec = SolidArt.spec(SolidArt.tree_key(c, d.size))
				var foot: Vector2 = tree_foot(c)
				if s != null and foot.y > feet.y and s.covers(feet - Vector2(0.0, 8.0) - foot):
					out.append(c)
			elif VillageView.covers(Rect2(Vector2(tree_origin(c) + box.position), Vector2(box.size)), (c.y + 1) * Config.TILE, feet, 0.0):
				out.append(c)
	return out


## The opaque part of tree picture `tex` (its used rect, measured once).
static func tree_box(tex: Texture2D) -> Rect2i:
	if not _tree_boxes.has(tex):
		_tree_boxes[tex] = tex.get_image().get_used_rect()
	return _tree_boxes[tex]


## M7b: a chop landed on the tree on tile `c`: its picture shakes (PLACEHOLDER, SHAKE_STEPS).
func shake(c: Vector2i) -> void:
	if _tree_sprite(c) != null:
		_shakes[c] = Time.get_ticks_msec()


func _tree_sprite(c: Vector2i) -> Sprite2D:
	if not nodes.has(c) or not is_instance_valid(nodes[c]):
		return null
	return nodes[c].get_node_or_null(^"Sprite") as Sprite2D


## The tree sprite's x (relative to its node) when it stands still.
static func tree_rest_x(c: Vector2i) -> float:
	return 0.0 if ArtStyle.fable else tree_origin(c).x - tree_foot(c).x


## Where the trunk of the tree or stump on tile `c` stands (world px): its node, the y-sort's line.
static func tree_foot(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)


## M7b: top-left (world px) of the old set's tree / stump picture on tile `c`.
static func tree_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - TREE_CENTRE_X, (c.y + 1) * Config.TILE - 1 - TREE_BOTTOM_ROW)


## 2-2b: the tree or stump picture on tile `c` in the current picture set (R93: the new set's is its model's atlas; null: no such model).
func tree_texture(c: Vector2i, stump: bool) -> Texture2D:
	if ArtStyle.fable:
		var key: StringName = _tree_key(c, stump)
		return SolidArt.texture(key) if SolidArt.has(key) else null
	return STUMP if stump else TREE


func _tree_key(c: Vector2i, stump: bool) -> StringName:
	return &"stump" if stump else SolidArt.tree_key(c, data.size)


func _add_tree(c: Vector2i, stump: bool) -> void:
	var foot: Vector2 = tree_foot(c)
	var n: Node2D = _node(c, "%s_%d_%d" % ["Stump" if stump else "Tree", c.x, c.y], foot)
	if not ArtStyle.fable:
		_sprite(n, tree_texture(c, stump), Vector2(tree_origin(c)), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
		return
	var key: StringName = _tree_key(c, stump)
	if not SolidArt.has(key):
		return
	var seen: SolidStage.Seen = solids.make(key, foot, 0.0, foot)
	seen.sprite.name = &"Sprite"
	n.add_child(seen.sprite)
	_turning[c] = seen
	var shadow: Sprite2D = solids.shadow(key, foot)
	if shadow != null:
		_shadows[c] = shadow


func _stop_turning(c: Vector2i) -> void:
	if _turning.has(c):
		solids.drop(_turning[c])
		_turning.erase(c)
	if _shadows.has(c):
		_free(_shadows[c])
		_shadows.erase(c)


## M8a: the merchant on tile `c` (a MerchantView at his feet, in the y-sorted entities).
func _add_merchant(c: Vector2i) -> void:
	var v: MerchantView = MerchantView.new()
	v.name = StringName("Merchant_%d_%d" % [c.x, c.y])
	v.position = Merchant.feet_of(c)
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


## 2-3: the lantern post's picture in the current picture set (the same canvas, bottom row and glass in both).
static func post_texture() -> Texture2D:
	return FABLE_POST if ArtStyle.fable else POST


func _add_lantern(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, "Lantern_%d_%d" % [c.x, c.y], foot)
	var origin: Vector2i = post_origin(c)
	_sprite(n, post_texture(), Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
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
	return _glow_of(post_texture(), FABLE_POST_EMISSIVE if ArtStyle.fable else POST_EMISSIVE)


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
	return Vector2i(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2 - ARCH.get_width() / 2,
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


## 2-3 (● R70 새 화풍, ArtStyle.fable): the front-village dungeon entrance (assets/concept/04-env/fable-structures entrance_f01: the
## arch with its steps drawn in, on the fable ash ramp; 48x48 with its opaque bottom row 42 like dungeon_entrance_v02, so arch_origin
## places it) and its ash-dust decal (entrance_debris_f01, the entrance picture's top-left at FABLE_DEBRIS_AT in it). The way out below
## is the same arch with its steps going up (FABLE_EXITS).
const FABLE_ENTRANCE: Texture2D = preload("res://art/fable/entrance_f01.png")
const FABLE_DEBRIS: Texture2D = preload("res://art/fable/entrance_debris_f01.png")
const FABLE_DEBRIS_AT: Vector2i = Vector2i(24, -12)


func _add_entrance(rect: Rect2i) -> void:
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "Entrance", foot)
	_arches.append(n)  # playtest p2-menus-7
	var origin: Vector2i = arch_origin(rect, rect.end.y * Config.TILE - 1)
	if ArtStyle.fable:
		_sprite(n, FABLE_ENTRANCE, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"
		var fd: Sprite2D = _sprite(decals, FABLE_DEBRIS, Vector2(origin - FABLE_DEBRIS_AT), Vector2.ZERO, Config.LIGHT_LAYER_WORLD)
		fd.name = StringName("EntranceDebris_%d_%d" % [rect.position.x, rect.position.y])
		debris[rect.position] = fd
		return
	_sprite(n, ARCH, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"
	_sprite(n, STAIRS, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Stairs"
	var d: Sprite2D = _sprite(decals, DEBRIS, Vector2(origin - DEBRIS_ARCH_AT), Vector2.ZERO, Config.LIGHT_LAYER_WORLD)
	d.name = StringName("EntranceDebris_%d_%d" % [rect.position.x, rect.position.y])
	debris[rect.position] = d


## 2-3 (● gameplay-design §7 R75): the second dungeon's entrance, sealed (the altar below Config.ENTRANCE2_TIER) or open. The new set: its own
## pictures (assets/concept/04-env/fable-dungeon2 entrance2_*_f01, the first entrance's canvas and place), the gold seal glowing over the
## closed way. The old set, PLACEHOLDER: the first entrance's in ENTRANCE2_TINT, sealed with a code-drawn slab and a blood cross (SEAL_*).
const FABLE_ENTRANCE2_SEALED: Texture2D = preload("res://art/fable/dungeon2/entrance2_sealed_f01.png")
const FABLE_ENTRANCE2_SEAL: String = "res://art/fable/dungeon2/entrance2_sealed_f01_emissive.png"
const FABLE_ENTRANCE2_OPEN: Texture2D = preload("res://art/fable/dungeon2/entrance2_open_f01.png")
const FABLE_ENTRANCE2_DEBRIS: Texture2D = preload("res://art/fable/dungeon2/entrance2_debris_f01.png")
const ENTRANCE2_TINT: Color = Color(1.0, 0.66, 0.60)
const SEAL_STONE: Color = Color8(0x3a, 0x33, 0x2e)
const SEAL_EDGE: Color = Color8(0x5c, 0x50, 0x46)
const SEAL_MARK: Color = Color8(0xb8, 0x2e, 0x24)


## 2-3: the second entrance's whole picture, sealed or open (placed by arch_origin: 48x48, opaque bottom row ARCH_BOTTOM_ROW), and the decal
## round it. The old set's stairs overlay goes on separately (_add_entrance2).
static func entrance2_texture(open: bool) -> Texture2D:
	if not ArtStyle.fable:
		return ARCH
	return FABLE_ENTRANCE2_OPEN if open else FABLE_ENTRANCE2_SEALED


static func entrance2_debris() -> Texture2D:
	return FABLE_ENTRANCE2_DEBRIS if ArtStyle.fable else DEBRIS


## R84 (사람이 정함: the spread stopped but the entrance looked the same): once the corrupted saint is dead (WorldProgress.boss2_dead) the open
## second entrance is drawn cleansed: its violet growths and the green and violet specks round it go to grey-brown stone and ash (cleansed:
## hue CLEANSE_HUE, saturation CLEANSE_S, value times CLEANSE_V), made in code from the same pictures. The old set: no tint.
const CLEANSE_HUE: float = 30.0 / 360.0
const CLEANSE_S: float = 0.12
const CLEANSE_V: float = 0.85
## Violet or green pixels at least this saturated are the corruption's (the arch's stone is a low-saturation warm grey).
const CLEANSE_MIN_S: float = 0.2
static var _cleansed: Dictionary[String, Texture2D] = {}


## Whether the second entrance in `d` is drawn cleansed (open, its saint dead).
static func entrance2_cleansed(d: WorldData) -> bool:
	return d != null and d.entrance2_open() and WorldProgress.boss2_dead(d)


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


static func entrance2_name(d: WorldData) -> StringName:
	if not d.entrance2_open():
		return &"Entrance2Sealed"
	return &"Entrance2Cleansed" if entrance2_cleansed(d) else &"Entrance2Open"


## 2-3: the second entrance as the data has it now (none, sealed, open). GameWorld calls it when the altar's tier rises.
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
	_entrance2_clean = entrance2_cleansed(data)
	for rect: Rect2i in data.footprints(WorldData.PLACEABLE_ENTRANCE2):
		_add_entrance2(rect, data.entrance2_open())


func _add_entrance2(rect: Rect2i, open: bool) -> void:
	var foot: Vector2 = foot_of(rect)
	var clean: bool = open and entrance2_cleansed(data)  # R84
	var n: Node2D = _node(rect.position, String(entrance2_name(data)), foot)
	n.set_meta(&"entrance2_rect", rect)
	_arches.append(n)  # playtest p2-menus-7
	var origin: Vector2i = arch_origin(rect, rect.end.y * Config.TILE - 1)
	var arch_tex: Texture2D = cleansed(entrance2_texture(open)) if clean and ArtStyle.fable else entrance2_texture(open)
	var arch: Sprite2D = _sprite(n, arch_tex, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD)
	arch.name = &"Arch"
	if ArtStyle.fable:
		if not open:
			var seal: Sprite2D = _sprite(n, HereticArt.glow(FABLE_ENTRANCE2_SEALED.resource_path, FABLE_ENTRANCE2_SEAL), Vector2(origin), foot,
				Config.LIGHT_LAYER_WORLD)
			seal.name = &"Seal"
			seal.material = unshaded_material()
	else:
		arch.modulate = Color.WHITE if clean else ENTRANCE2_TINT
		var steps: Sprite2D = _sprite(n, STAIRS, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD)
		steps.name = &"Stairs"
		steps.modulate = Color.WHITE if clean else ENTRANCE2_TINT
		if not open:
			_sprite(n, seal_texture(), Vector2(origin + STAIRS_BOX.position), foot, Config.LIGHT_LAYER_WORLD).name = &"Seal"
	var debris_tex: Texture2D = cleansed(entrance2_debris()) if clean and ArtStyle.fable else entrance2_debris()
	var d: Sprite2D = _sprite(decals, debris_tex, Vector2(origin - (FABLE_DEBRIS_AT if ArtStyle.fable else DEBRIS_ARCH_AT)),
		Vector2.ZERO, Config.LIGHT_LAYER_WORLD)
	d.name = StringName("Entrance2Debris_%d_%d" % [rect.position.x, rect.position.y])
	if not ArtStyle.fable and not clean:
		d.modulate = ENTRANCE2_TINT
	debris[rect.position] = d


static var _seal: ImageTexture


## 2-3 PLACEHOLDER: the seal's slab over the way down (the size of the stairs' box), a blood cross on it.
static func seal_texture() -> ImageTexture:
	if _seal == null:
		var s: Vector2i = STAIRS_BOX.size
		var img: Image = Image.create_empty(s.x, s.y, false, Image.FORMAT_RGBA8)
		img.fill(SEAL_STONE)
		for x: int in s.x:
			img.set_pixel(x, 0, SEAL_EDGE)
		for y: int in s.y:
			img.set_pixel(0, y, SEAL_EDGE)
			img.set_pixel(s.x - 1, y, SEAL_EDGE)
		img.fill_rect(Rect2i(s.x / 2 - 1, 2, 2, s.y - 4), SEAL_MARK)
		img.fill_rect(Rect2i(s.x / 2 - 4, 5, 8, 2), SEAL_MARK)
		_seal = ImageTexture.create_from_image(img)
	return _seal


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
	if ArtStyle.fable:
		_sprite(n, FABLE_EXITS[data.map_id], Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"
		return
	_sprite(n, ARCH, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Arch"
	var up: Sprite2D = _sprite(n, STAIRS, Vector2(origin + STAIRS_BOX.position), foot, Config.LIGHT_LAYER_WORLD)
	up.name = &"StairsUp"
	up.region_enabled = true
	up.region_rect = Rect2(STAIRS_BOX)
	up.flip_v = true


static func shrine_origin(rect: Rect2i) -> Vector2i:
	return Vector2i(rect.position.x * Config.TILE + rect.size.x * Config.TILE / 2 - SHRINE.get_width() / 2,
		rect.end.y * Config.TILE - 1 - SHRINE_BOTTOM_ROW)


func _add_shrine(rect: Rect2i) -> void:
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "Shrine", foot)
	n.set_meta(&"shrine_rect", rect)
	var origin: Vector2i = shrine_origin(rect)
	_sprite(n, FABLE_SHRINE if ArtStyle.fable else SHRINE, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
	var flames: Array[Array] = FABLE_SHRINE_FLAMES if ArtStyle.fable else SHRINE_FLAMES
	for i: int in flames.size():
		var spec: Array = flames[i]  # M12a: its demon-orange fire while it stands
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


## A heretic flame strip of the current picture set.
static func heretic_flame(large: bool) -> Texture2D:
	if ArtStyle.fable:
		return FABLE_HERETIC_FLAME_LARGE if large else FABLE_HERETIC_FLAME_SMALL
	return HERETIC_FLAME_LARGE if large else HERETIC_FLAME_SMALL


static func _heretic_flame_mask(large: bool) -> Texture2D:
	if ArtStyle.fable:
		return FABLE_HERETIC_FLAME_LARGE_EMISSIVE if large else FABLE_HERETIC_FLAME_SMALL_EMISSIVE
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


## M4a: the broken shrine. The new set: its own picture (the same shrine knocked over). The old set: PLACEHOLDER, see the class comment: the
## slab, the bones on it.
func _add_broken_shrine(rect: Rect2i) -> void:
	var foot: Vector2 = foot_of(rect)
	var n: Node2D = _node(rect.position, "ShrineBroken", foot)
	n.set_meta(&"shrine_rect", rect)
	var origin: Vector2i = shrine_origin(rect)
	if ArtStyle.fable:
		_sprite(n, FABLE_SHRINE_BROKEN, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
		return
	var slab: Sprite2D = _sprite(n, SHRINE, Vector2(origin + Vector2i(0, SHRINE_SLAB_TOP)), foot, Config.LIGHT_LAYER_WORLD)
	slab.name = &"Slab"
	slab.region_enabled = true
	slab.region_rect = Rect2(0, SHRINE_SLAB_TOP, SHRINE.get_width(), SHRINE.get_height() - SHRINE_SLAB_TOP)
	var bones_at: Vector2i = origin + Vector2i(SHRINE.get_width() / 2 - BONES.get_width() / 2, BONES_ON_ROW - BONES_BOTTOM_ROW)
	_sprite(n, BONES, Vector2(bones_at), foot, Config.LIGHT_LAYER_WORLD).name = &"Bones"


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
	var tex: Texture2D = FABLE_SACK if ArtStyle.fable else SACK
	_sprite(n, tex, Vector2(bag_origin(c)), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
	var g: Sprite2D = _sprite(n, glint_texture(), Vector2(bag_origin(c) + glint_at(tex)), foot, Config.LIGHT_LAYER_ACTORS)
	g.name = &"Glint"
	g.material = unshaded_material()
	var phase: int = int(WangTable.hash01(c.x, c.y) * BAG_GLINT_PERIOD_MS)
	g.set_meta(&"phase", phase)
	g.visible = glint_on(Time.get_ticks_msec() + phase)
	_glints.append(g)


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
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - WALL_TORCH.get_width() / 2, face_bottom - WALL_TORCH_BOTTOM_ROW)


func _add_wall_torch(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 2) * Config.TILE)
	var n: Node2D = _node(c, "WallTorch_%d_%d" % [c.x, c.y], foot)
	var origin: Vector2i = wall_torch_origin(c)
	_sprite(n, FABLE_WALL_TORCH if ArtStyle.fable else WALL_TORCH, Vector2(origin), foot, Config.LIGHT_LAYER_WORLD).name = &"Sprite"
	var flame: Texture2D = FABLE_FLAME if ArtStyle.fable else FLAME
	var at: Vector2i = origin + (FABLE_FLAME_AT if ArtStyle.fable else FLAME_AT)
	var f: Sprite2D = _sprite(n, flame, Vector2(at), foot, Config.LIGHT_LAYER_WORLD)
	f.name = &"Flame"
	f.hframes = FLAME_FRAMES
	f.material = unshaded_material()
	f.set_meta(&"phase", posmod(c.x * 7 + c.y * 3, FLAME_LOOP))
	_flames.append(f)
	var l: PointLight2D = TorchLight.make(Config.WALL_TORCH_LIGHT_RADIUS_PX, Config.WALL_TORCH_LIGHT_ENERGY,
		Vector2(at + Vector2i(flame.get_width() / FLAME_FRAMES / 2, 6)))
	l.name = StringName("WallTorchLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


static func torch_origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - LANTERN.get_width() / 2, (c.y + 1) * Config.TILE - 1 - LANTERN_BOTTOM_ROW)


func _add_torch(c: Vector2i) -> void:
	var foot: Vector2 = Vector2(c.x * Config.TILE + Config.TILE / 2, (c.y + 1) * Config.TILE)
	var n: Node2D = _node(c, "Torch_%d_%d" % [c.x, c.y], foot)
	var origin: Vector2i = torch_origin(c)
	if ArtStyle.fable:
		_add_floor_torch(n, c, origin, foot)
		return
	_sprite(n, LANTERN, Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
	var g: Sprite2D = _sprite(n, glow_texture(), Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS)
	g.name = &"Glow"
	g.material = unshaded_material()
	var l: PointLight2D = TorchLight.make(Config.TORCH_LIGHT_RADIUS_PX, Config.TORCH_LIGHT_ENERGY, Vector2(origin + LANTERN_GLOW_AT))
	l.name = StringName("TorchLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


func _add_floor_torch(n: Node2D, c: Vector2i, origin: Vector2i, foot: Vector2) -> void:
	_sprite(n, FABLE_FLOOR_TORCH, Vector2(origin), foot, Config.LIGHT_LAYER_ACTORS).name = &"Sprite"
	var at: Vector2i = origin + FABLE_FLOOR_FLAME_AT
	var f: Sprite2D = _sprite(n, FABLE_FLAME, Vector2(at), foot, Config.LIGHT_LAYER_ACTORS)
	f.name = &"Flame"
	f.hframes = FLAME_FRAMES
	f.material = unshaded_material()
	f.set_meta(&"phase", posmod(c.x * 5 + c.y * 3, FLAME_LOOP))
	_flames.append(f)
	var l: PointLight2D = TorchLight.make(Config.TORCH_LIGHT_RADIUS_PX, Config.TORCH_LIGHT_ENERGY,
		Vector2(at + Vector2i(FABLE_FLAME.get_width() / FLAME_FRAMES / 2, 6)))
	l.name = StringName("TorchLight_%d_%d" % [c.x, c.y])
	lights.add_child(l)
	light_nodes[c] = l


## The lit lantern's glowing pixels (where the emissive mask is opaque), drawn unshaded.
static func glow_texture() -> ImageTexture:
	return _glow_of(FABLE_LANTERN, FABLE_LANTERN_EMISSIVE) if ArtStyle.fable else _glow_of(LANTERN, LANTERN_EMISSIVE)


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
	for rect: Rect2i in data.footprints(WorldData.PLACEABLE_ENTRANCE2):  # 2-3
		want += 1
		if not nodes.has(rect.position) or nodes[rect.position].position != foot_of(rect) \
				or nodes[rect.position].name != entrance2_name(data):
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
		elif grid[i] == WorldData.PLACEABLE_TREE or grid[i] == WorldData.PLACEABLE_STUMP:
			want += 1
			trees += 1  # M7b
			var tex: Texture2D = tree_texture(c, grid[i] == WorldData.PLACEABLE_STUMP)
			if not nodes.has(c) or light_nodes.has(c) or _tree_sprite(c) == null or _tree_sprite(c).texture != tex:
				bad += 1
		elif grid[i] == WorldData.PLACEABLE_BAG:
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
