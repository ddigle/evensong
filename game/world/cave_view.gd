class_name CaveView
extends Node2D
## Draws a dungeon's walls (M3a) with the dual grid, like GroundView draws the surface floor: display
## cell (dx, dy) covers world px [dx*16+8, dx*16+24) x [dy*16+8, dy*16+24) and its corners are the
## vertices (= world tiles) (dx, dy) .. (dx+1, dy+1). A vertex's value is Walls.vertex(): wall, face
## (the floor tile under a wall, where its 24 px front face hangs) or floor. The tiles are the 04-env
## cliff set (TilesetBuilder.build_dungeon, CaveTable picks by corners + context). Chunks of
## Config.GROUND_CHUNK display cells, one TileMapLayer each.
##
## Over the tiles (still under the y-sorted entities):
##   Ores    the ore pixels of 04-env tiles_ore_<kind>_<a|b>_v02 (their difference from the plain wall
##           top they were painted on), on the wall tile (rows above the face only on a faced wall)
##   Cracks  a partly mined wall shows stage 1-3 (Walls.crack_stage) of 04-env wall_crack_top_v01 on its
##           top and, when its face shows, wall_crack_face_v01 on the face (offsets of the 04-env
##           dungeon mockup: face from FACE_TOP_PX below the wall's centre row, top crack just above it)
##
## With ArtStyle.fable the first dungeon has its own pictures too (res://art/fable/dungeon1/, assets/concept/04-env/fable-dungeon1: a dry
## burial cave): its tileset, its copper and iron (FABLE_ORES: the ore pixels alone, like the silver), the cracks (FABLE_CRACK_*: both dungeons)
## and what hangs or lies in its walls' faces (FACE_DECOR: niches with bones, torn cloth; view only, by tile, under the cracks; fallen in once
## the wall is cracked).
##
## 2-3 (● gameplay-design §7 R75): the second dungeon (Config.MAP_DUNGEON2). With ArtStyle.fable its own pictures (res://art/fable/dungeon2/,
## assets/concept/04-env/fable-dungeon2): its tileset (tileset_path), its silver (FABLE_ORES) and its corrupted floor (the CORRUPTION
## layer): a second dual grid over the tiles, tiles_corrupt_f01_overlay picked by which of a display cell's corners are corrupted
## (fable_patch), never over a wall or its face. The old set's PLACEHOLDERS: the first dungeon's tileset in DUNGEON2_TINT, its silver the
## iron tiles bleached (ore_texture), its corrupted floor drawn in code (patch_texture), one sprite a tile. The floor's sprites lie under
## the ores.

## R98: rock came or went on tile `c` (view3d/cave3d.gd).
signal edited(c: Vector2i)
## R100: what is in the face on tile `c` was drawn anew, or went.
signal faced(c: Vector2i)

## What the old set's second dungeon is multiplied by.
const DUNGEON2_TINT: Color = Color(1.0, 0.80, 0.76)
const ORE_TILES: Dictionary[int, Array] = {
	Walls.ORE_COPPER: ["res://art/tiles/tiles_ore_copper_a_v02.png", "res://art/tiles/tiles_ore_copper_b_v02.png"],
	Walls.ORE_IRON: ["res://art/tiles/tiles_ore_iron_a_v02.png", "res://art/tiles/tiles_ore_iron_b_v02.png"],
	Walls.ORE_SILVER: ["res://art/tiles/tiles_ore_iron_a_v02.png", "res://art/tiles/tiles_ore_iron_b_v02.png"],  # 2-3 PLACEHOLDER
}
## 2-3: the new set's ores (the ore pixels alone, nothing behind them). Quality pass 1211 (art review #11: a seam read as one stamp
## repeated): four variants each, and the picture mirrored by tile (ore_flipped).
const FABLE_SILVER: Array[String] = [TilesetBuilder.DUNGEON2_DIR + "tiles_ore_silver_a_f01.png",
	TilesetBuilder.DUNGEON2_DIR + "tiles_ore_silver_b_f01.png", TilesetBuilder.DUNGEON2_DIR + "tiles_ore_silver_c_f01.png",
	TilesetBuilder.DUNGEON2_DIR + "tiles_ore_silver_d_f01.png"]
const FABLE_ORES: Dictionary[int, Array] = {
	Walls.ORE_COPPER: [TilesetBuilder.DUNGEON1_DIR + "tiles_ore_copper_a_f01.png", TilesetBuilder.DUNGEON1_DIR + "tiles_ore_copper_b_f01.png",
		TilesetBuilder.DUNGEON1_DIR + "tiles_ore_copper_c_f01.png", TilesetBuilder.DUNGEON1_DIR + "tiles_ore_copper_d_f01.png"],
	Walls.ORE_IRON: [TilesetBuilder.DUNGEON1_DIR + "tiles_ore_iron_a_f01.png", TilesetBuilder.DUNGEON1_DIR + "tiles_ore_iron_b_f01.png",
		TilesetBuilder.DUNGEON1_DIR + "tiles_ore_iron_c_f01.png", TilesetBuilder.DUNGEON1_DIR + "tiles_ore_iron_d_f01.png"],
	Walls.ORE_SILVER: FABLE_SILVER,
}
## 2-3: the new set's corrupted floor: the overlay and its corners ("lower" = corrupted).
const PATCH_PNG: String = TilesetBuilder.DUNGEON2_DIR + "tiles_corrupt_f01_overlay.png"
const PATCH_JSON: String = TilesetBuilder.DUNGEON2_DIR + "tiles_corrupt_f01.json"
## Perf [15]: places a row in the corrupted floor's picture atlas (_build_patch_atlas: 189 pictures, 16 x 12 places of a tile).
const PATCH_ATLAS_COLUMNS: int = 16
## The corners of a display cell (NW, NE, SW, SE) from its cell.
const CORNERS: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
## 2-3 PLACEHOLDER: silver = the iron pixels without their colour, this much brighter (1 = as they are; the old set).
const SILVER_BLEACH: float = 1.9
## 2-3 PLACEHOLDER (the old set): the corrupted floor's colours (brief §4: blood and near-black, never blue).
const PATCH_DARK: Color = Color8(0x2a, 0x12, 0x12, 0xd0)
const PATCH_VEIN: Color = Color8(0x7a, 0x22, 0x1c, 0xe0)
const CRACK_TOP: Texture2D = preload("res://art/tiles/wall_crack_top_v01.png")
const CRACK_FACE: Texture2D = preload("res://art/tiles/wall_crack_face_v01.png")
## The new set's cracks by map (the second dungeon's: a duller edge on its grey stones).
const FABLE_CRACK_TOPS: Dictionary[int, Texture2D] = {
	Config.MAP_DUNGEON: preload("res://art/fable/dungeon1/wall_crack_top_f01.png"),
	Config.MAP_DUNGEON2: preload("res://art/fable/dungeon1/wall_crack_top2_f01.png"),
}
const FABLE_CRACK_FACES: Dictionary[int, Texture2D] = {
	Config.MAP_DUNGEON: preload("res://art/fable/dungeon1/wall_crack_face_f01.png"),
	Config.MAP_DUNGEON2: preload("res://art/fable/dungeon1/wall_crack_face2_f01.png"),
}
## The first dungeon's face decor (new set): 16x24 pictures, the face over one tile (below each: the same once its wall is cracked, the niches
## fallen in so the crack can be read), and how often each is taken (the last: the cloth).
const FACE_DECOR: Texture2D = preload("res://art/fable/dungeon1/decor_face_f01.png")
const FACE_DECOR_WEIGHTS: PackedFloat32Array = [0.26, 0.22, 0.16, 0.27, 0.09]
## PROVISIONAL (not in docs; picked by eye in the game): the share of free faces with decor.
const FACE_DECOR_DENSITY: float = 0.2
## The plain wall top the ore tiles were painted on (tiles_dungeon_v02.png, t1_5 at (0, 96)).
const PLAIN_TOP_AT: Vector2i = Vector2i(0, 96)
## Playtest dungeon1-14: the new set's cracks differ by tile, so a 3x3 blow no longer stamps one picture in a grid: mirrored on about half
## the tiles and moved up to CRACK_JITTER_PX sideways, the top and the face crack alike (by Sprite2D.offset and flip_h: their place,
## crack_position, stays). PROVISIONAL: one pixel.
const CRACK_JITTER_PX: int = 1
## Playtest dungeon2-11: the new set's silver twinkles so it is told from iron under a warm torch: a white-blue pixel and a paler one beside it
## on the ore's brightest pixel, unshaded (no light needed), lit SILVER_GLINT_ON_MS of every SILVER_GLINT_PERIOD_MS, each tile out of step.
## PROVISIONAL: a slow, rare twinkle.
const SILVER_GLINT_PERIOD_MS: int = 2600
const SILVER_GLINT_ON_MS: int = 350
const SILVER_GLINT: Color = Color8(0xec, 0xf6, 0xff)
const SILVER_GLINT_EDGE: Color = Color8(0x9e, 0xc6, 0xf0)
## 12-11 report (the new set): how many top rows of a wall tile the floor's rim covers when the tile north of it is floor; an ore there is
## drawn without them (ore_top_cut).
const ORE_FLOOR_RIM_PX: int = 3
## Perf [6]: what redraw_wall / redraw_placeable redraw, one step each (_run): a display cell's tile, a wall tile's ore and cracks, a face's
## decor, the corrupted floor of a tile (_update_patch) or, in the new set, of one display cell (_update_patch_cell).
enum Op { CELL, OVERLAYS, FACE, PATCH, PATCH_CELL }

var data: WorldData
var table: CaveTable
var cells_written: int = 0
## Ore overlay and crack sprites by wall tile.
var ores: Dictionary[Vector2i, Sprite2D] = {}
var cracks: Dictionary[Vector2i, Array] = {}
var overlays: Node2D
## The face decor's sprites by face tile.
var faces: Dictionary[Vector2i, Sprite2D] = {}
var face_layer: Node2D
## 2-3: the corrupted floor's sprites by tile (under the overlays). The new set's are by display cell (patch_cells); a corrupted tile's is the
## one of the display cell it is the north-west corner of.
var patches: Dictionary[Vector2i, Sprite2D] = {}
var patch_cells: Dictionary[Vector2i, Sprite2D] = {}
var patch_layer: Node2D
var _chunks: Dictionary[Vector2i, TileMapLayer] = {}
## Playtest dungeon2-11: the silver glints (children of their ore sprites, blinked in _process).
var glints: Array[Sprite2D] = []
## Perf [6]: while a batch is open (begin_batch .. end_batch, GameWorld.apply_edits) the redraw steps are noted, not run: Vector3i(Op, x, y),
## each once, in the order of its last note.
var _batch: bool = false
var _noted: Dictionary[Vector3i, bool] = {}
## Perf [6]: batches run (end_batch), like cells_written a count for tests (test_mining: Main's strikes are batched).
var batches_run: int = 0

static var _tables: Dictionary[String, CaveTable] = {}
static var _ore_textures: Dictionary[String, Texture2D] = {}
static var _crack_textures: Dictionary[String, AtlasTexture] = {}
static var _patch_textures: Dictionary[int, ImageTexture] = {}
static var _fable_patches: Dictionary[int, Texture2D] = {}
static var _glint_spots: Dictionary[String, Vector2i] = {}
static var _glint_texture: ImageTexture
static var _glint_material: CanvasItemMaterial
static var _patch_at: Dictionary[int, Vector2i] = {}


## The cliff tileset of dungeon `map` (the new set: each has its own).
static func tileset_path(map: int) -> String:
	if not ArtStyle.fable:
		return TilesetBuilder.DUNGEON_PATH
	return TilesetBuilder.DUNGEON2_FABLE_PATH if map == Config.MAP_DUNGEON2 else TilesetBuilder.DUNGEON1_FABLE_PATH


## The tiles of dungeon `map`.
static func cave_table(map: int = Config.MAP_DUNGEON) -> CaveTable:
	var path: String = tileset_path(map)
	if not _tables.has(path):
		var ts: TileSet = load(path) as TileSet
		if ts == null:
			push_error("CaveView: cannot load %s" % path)
			return null
		_tables[path] = CaveTable.from_tile_set(ts)
	return _tables[path]


func _init() -> void:
	patch_layer = Node2D.new()
	patch_layer.name = &"Patches"
	add_child(patch_layer)
	face_layer = Node2D.new()
	face_layer.name = &"Faces"
	add_child(face_layer)
	overlays = Node2D.new()
	overlays.name = &"Overlays"
	add_child(overlays)


func setup(p_data: WorldData, p_table: CaveTable = null) -> void:
	data = p_data
	table = p_table if p_table != null else cave_table(data.map_id)
	for n: Node in patch_layer.get_children():
		_free(n as Sprite2D)
	patches.clear()
	patch_cells.clear()
	for layer: TileMapLayer in _chunks.values():
		remove_child(layer)
		layer.queue_free()
	_chunks.clear()
	for c: Vector2i in ores.keys():
		_free(ores[c])
	ores.clear()
	for c: Vector2i in cracks.keys():
		for item: Variant in cracks[c]:
			var sprite: Sprite2D = item
			_free(sprite)
	cracks.clear()
	cells_written = 0
	var r: Rect2i = display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			_draw_cell(Vector2i(dx, dy))
	for c: Vector2i in faces.keys():
		_free(faces[c])
		faces.erase(c)
		faced.emit(c)
	for c: Vector2i in Walls.wall_cells(data):
		_update_overlays(c)
		_update_face(c + Vector2i(0, 1))
	var corruption: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
	if corruption.count(0) != corruption.size():
		for i: int in corruption.size():
			if corruption[i] != 0:
				_update_patch(Vector2i(i % data.size.x, i / data.size.x))


## 2-3: the corrupted floor after the CORRUPTION of tile `c` changed (its neighbours' edges too).
func redraw_patch(c: Vector2i) -> void:
	_update_patch(c)
	if not ArtStyle.fable:
		for d: Vector2i in DungeonGen.STEPS:
			_update_patch(c + d)


## 2-3: the new set's corrupted floor of display cell `d`.
func _update_patch_cell(d: Vector2i) -> void:
	if patch_cells.has(d):
		_free(patch_cells[d])
		patch_cells.erase(d)
		patches.erase(d)
	var tex: Texture2D = fable_patch(data, d)
	if tex == null:
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = "Patch_%d_%d" % [d.x, d.y]
	s.texture = tex
	s.centered = false
	s.position = Vector2(d * Config.TILE) + Vector2(Config.TILE, Config.TILE) / 2.0
	patch_layer.add_child(s)
	patch_cells[d] = s
	if _stained(d):
		patches[d] = s


## 2-3: tile `c` shows corrupted floor (the new set: not under a wall's face).
func _stained(c: Vector2i) -> bool:
	return Purify.is_corrupted(data, c) and not Walls.is_wall(data, c) and not (ArtStyle.fable and Walls.is_face(data, c))


## 2-3: the new set's corrupted floor in display cell `d` of `p_data` (null: none): the overlay tile of its corrupted corners. A wall's or a
## face's corner goes with the floor beside it in the cell, so a patch runs up to the wall, and its quarter is cut out, as are the rows
## of a floor tile its wall's face hangs over (Config.FACE_TOP_PX). Perf [15]: an AtlasTexture of one shared atlas (_build_patch_atlas), so the
## patch sprites batch into a few draw calls instead of one per texture change.
static func fable_patch(p_data: WorldData, d: Vector2i) -> Texture2D:
	var open: int = 0
	var bad: int = 0
	var under: int = 0
	for i: int in 4:
		var c: Vector2i = d + CORNERS[i]
		if not p_data.in_bounds(c) or Walls.is_wall(p_data, c) or Walls.is_face(p_data, c):
			continue
		open |= 1 << i
		if Purify.is_corrupted(p_data, c):
			bad |= 1 << i
		if i >= 2 and Walls.is_face(p_data, c + Vector2i(0, -1)):
			under |= 1 << i
	if bad == 0:
		return null
	if _fable_patches.is_empty():
		_build_patch_atlas()
	return _fable_patches.get(open | bad << 4 | under << 8, null)


## Perf [15]: every picture fable_patch can give (open: any corners; bad: some of them, not none; under: some of the open south ones), cut
## once into one atlas texture, PATCH_ATLAS_COLUMNS a row, each an AtlasTexture of its place (_fable_patches by key).
static func _build_patch_atlas() -> void:
	var keys: PackedInt32Array = []
	for open: int in 16:
		for bad: int in range(1, 16):
			for under: int in [0, 4, 8, 12]:
				if bad & ~open == 0 and under & ~open == 0:
					keys.append(open | bad << 4 | under << 8)
	var n: int = Config.TILE
	var atlas: Image = Image.create_empty(PATCH_ATLAS_COLUMNS * n, ceili(keys.size() / float(PATCH_ATLAS_COLUMNS)) * n, false,
		Image.FORMAT_RGBA8)
	var overlay: Image = LightGen.to_rgba8((load(PATCH_PNG) as Texture2D).get_image())
	for i: int in keys.size():
		var k: int = keys[i]
		atlas.blit_rect(_cut_patch(overlay, k & 15, (k >> 4) & 15, k >> 8), Rect2i(0, 0, n, n),
			Vector2i(i % PATCH_ATLAS_COLUMNS, i / PATCH_ATLAS_COLUMNS) * n)
	var texture: ImageTexture = ImageTexture.create_from_image(atlas)
	for i: int in keys.size():
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = texture
		at.region = Rect2(Vector2(i % PATCH_ATLAS_COLUMNS, i / PATCH_ATLAS_COLUMNS) * n, Vector2(n, n))
		_fable_patches[keys[i]] = at


static func _cut_patch(overlay: Image, open: int, bad: int, under: int) -> Image:
	if _patch_at.is_empty():
		var corners: Dictionary[String, int] = {"lower": 1, "upper": 0}
		for info: TilesetBuilder.WangTileInfo in TilesetBuilder.read_pixellab(PATCH_JSON, corners):
			_patch_at[info.corners[0] | info.corners[1] << 1 | info.corners[2] << 2 | info.corners[3] << 3] = info.rect.position
	var tile: int = bad
	for i: int in 4:
		if open & (1 << i) == 0 and bad & (1 << (i ^ 1) | 1 << (i ^ 2)) != 0:
			tile |= 1 << i
	var half: Vector2i = Vector2i(Config.TILE, Config.TILE) / 2
	var img: Image = overlay.get_region(Rect2i(_patch_at[tile], half * 2))
	for i: int in 4:
		if open & (1 << i) == 0:
			img.fill_rect(Rect2i(CORNERS[i] * half, half), Color.TRANSPARENT)
		elif under & (1 << i) != 0:
			img.fill_rect(Rect2i(CORNERS[i] * half, Vector2i(half.x, Config.FACE_TOP_PX)), Color.TRANSPARENT)
	return img


func _update_patch(c: Vector2i) -> void:
	if ArtStyle.fable:
		for o: Vector2i in CORNERS:
			_update_patch_cell(c - o)
		return
	if patches.has(c):
		_free(patches[c])
		patches.erase(c)
	if not _stained(c):
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = "Patch_%d_%d" % [c.x, c.y]
	s.texture = patch_texture(patch_mask(data, c), int(WangTable.hash01(c.x + 5, c.y + 3) * 4.0) % 4)
	s.centered = false
	s.position = Vector2(c * Config.TILE)
	patch_layer.add_child(s)
	patches[c] = s


## 2-3: which of tile `c`'s neighbours (DungeonGen.STEPS order: east, west, south, north; bit i) are corrupted too.
static func patch_mask(d: WorldData, c: Vector2i) -> int:
	var mask: int = 0
	for i: int in DungeonGen.STEPS.size():
		if Purify.is_corrupted(d, c + DungeonGen.STEPS[i]):
			mask |= 1 << i
	return mask


## 2-3 PLACEHOLDER: a corrupted floor tile's picture (patch_mask `mask`, look `variant` 0..3), over the cave's floor tile: a dark stain with
## blood veins, its border eaten away (a hashed 0..3 px) on the sides that are not corrupted.
static func patch_texture(mask: int, variant: int) -> ImageTexture:
	var key: int = mask * 4 + variant
	if not _patch_textures.has(key):
		var n: int = Config.TILE
		var img: Image = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		for y: int in n:
			for x: int in n:
				var gap: PackedInt32Array = [n - 1 - x, x, n - 1 - y, y]
				var out: bool = false
				for i: int in 4:
					var along: int = y if i < 2 else x
					if mask & (1 << i) == 0 and gap[i] < int(WangTable.hash01(along / 2 + 17 * variant, i * 31 + 7) * 4.0):
						out = true
				if out:
					continue
				var vein: bool = WangTable.hash01(x / 2 + 41 * variant, (x + y) / 3 + 13) < 0.24
				if vein or WangTable.hash01(x + 61 * variant, y + 23) < 0.72:
					img.set_pixel(x, y, PATCH_VEIN if vein else PATCH_DARK)
		_patch_textures[key] = ImageTexture.create_from_image(img)
	return _patch_textures[key]


func display_rect() -> Rect2i:
	return GroundView.display_rect_for(data.size)


## Corner key of display cell d.
func key_at(d: Vector2i) -> int:
	return CaveTable.key_of(Walls.vertex(data, d), Walls.vertex(data, d + Vector2i(1, 0)),
		Walls.vertex(data, d + Vector2i(0, 1)), Walls.vertex(data, d + Vector2i(1, 1)))


## [above NW, above NE, below SW, below SE] of display cell d.
func context_at(d: Vector2i) -> PackedByteArray:
	return PackedByteArray([Walls.vertex(data, d + Vector2i(0, -1)), Walls.vertex(data, d + Vector2i(1, -1)),
		Walls.vertex(data, d + Vector2i(0, 2)), Walls.vertex(data, d + Vector2i(1, 2))])


## Redraws what wall tile `c` changing can touch: the display cells whose corners or context include
## c or the tile below it, and the overlays of c and the tiles above and below it. `same_kind`: only its hits or its ore changed (every
## swing but the last): the overlays and the face under it alone (loop 12-23).
func redraw_wall(c: Vector2i, same_kind: bool = false) -> void:
	if not same_kind:
		edited.emit(c)
	if _batch:
		_note_wall(c, same_kind)
		return
	if same_kind:
		for oy: int in range(-1, 2):
			_update_overlays(c + Vector2i(0, oy))  # all three, in this order: which sprite lies on top stays as a full redraw leaves it
		_update_face(c + Vector2i(0, 1))
		return
	var r: Rect2i = display_rect()
	for dy: int in range(c.y - 2, c.y + 3):
		for dx: int in range(c.x - 1, c.x + 1):
			if r.has_point(Vector2i(dx, dy)):
				_draw_cell(Vector2i(dx, dy))
	for oy: int in range(-1, 2):
		_update_overlays(c + Vector2i(0, oy))
	for oy: int in 2:
		_update_face(c + Vector2i(0, oy))
	if patch_layer.get_child_count() > 0:  # 2-3: a wall on the corrupted floor, its face and the rows below it
		for oy: int in 3:
			_update_patch(c + Vector2i(0, oy))


## A thing put on tile `c` or gone from it (a wall torch falls after its wall, Mining.strike): the faces whose decor looks at it (face_decor).
func redraw_placeable(c: Vector2i) -> void:
	for at: Vector2i in [c + Vector2i(-1, 0), c, c + Vector2i(1, 0), c + Vector2i(0, 1)]:
		if _batch:
			_note(Op.FACE, at)
		else:
			_update_face(at)


## Perf [6] (perf-1211 ranked [6]): one strike's edits (up to nine walls of a miner's 3x3, their ores and torches) redraw overlapping
## windows; between begin_batch and end_batch redraw_wall and redraw_placeable only note their steps, and end_batch runs each step once,
## from the data as the last edit left it. A step reads only the data, so its last run gives what it gives one edit at a time; the steps
## run in the order of their last note, so the sprites are made again in the order the edits one by one leave them (a faced wall's top
## crack reaches into the tile above, over that tile's ore: the same one stays on top).
func begin_batch() -> void:
	_batch = true


func end_batch() -> void:
	if not _batch:
		return  # batch_frame's, ended already
	_batch = false
	batches_run += 1
	var steps: Dictionary[Vector3i, bool] = _noted.duplicate()
	_noted.clear()
	for s: Vector3i in steps:
		_run(s.x, Vector2i(s.y, s.z))


## loop 12-23 (a session's guest, SessionClient.on_edit): the edits of one strike come one message each, all in one network poll: a batch from
## the first one to the end of this frame's processing (the poll comes before it, the drawing after). What reads the view ends it (_flush).
func batch_frame() -> void:
	if not _batch:
		begin_batch()
		end_batch.call_deferred()


func _flush() -> void:
	end_batch()


## redraw_wall's steps, in its order, noted.
func _note_wall(c: Vector2i, same_kind: bool) -> void:
	if same_kind:
		for oy: int in range(-1, 2):
			_note(Op.OVERLAYS, c + Vector2i(0, oy))
		_note(Op.FACE, c + Vector2i(0, 1))
		return
	var r: Rect2i = display_rect()
	for dy: int in range(c.y - 2, c.y + 3):
		for dx: int in range(c.x - 1, c.x + 1):
			if r.has_point(Vector2i(dx, dy)):
				_note(Op.CELL, Vector2i(dx, dy))
	for oy: int in range(-1, 2):
		_note(Op.OVERLAYS, c + Vector2i(0, oy))
	for oy: int in 2:
		_note(Op.FACE, c + Vector2i(0, oy))
	if patch_layer.get_child_count() > 0:
		for oy: int in 3:
			if ArtStyle.fable:
				for o: Vector2i in CORNERS:  # _update_patch's display cells, in its order
					_note(Op.PATCH_CELL, c + Vector2i(0, oy) - o)
			else:
				_note(Op.PATCH, c + Vector2i(0, oy))


func _note(op: Op, at: Vector2i) -> void:
	var key: Vector3i = Vector3i(op, at.x, at.y)
	_noted.erase(key)
	_noted[key] = true


func _run(op: int, at: Vector2i) -> void:
	match op:
		Op.CELL:
			_draw_cell(at)
		Op.OVERLAYS:
			_update_overlays(at)
		Op.FACE:
			_update_face(at)
		Op.PATCH:
			_update_patch(at)
		Op.PATCH_CELL:
			_update_patch_cell(at)


func chunk_layer(chunk: Vector2i) -> TileMapLayer:
	return _chunks.get(chunk, null)


func chunk_count() -> int:
	return _chunks.size()


## Vector3i(source, atlas x, atlas y) drawn at display cell d (source -1 = nothing).
func drawn_at(d: Vector2i) -> Vector3i:
	var layer: TileMapLayer = _chunks.get(GroundView.chunk_of(d), null)
	if layer == null:
		return Vector3i(-1, -1, -1)
	var local: Vector2i = d - GroundView.chunk_of(d) * Config.GROUND_CHUNK
	var atlas: Vector2i = layer.get_cell_atlas_coords(local)
	return Vector3i(layer.get_cell_source_id(local), atlas.x, atlas.y)


func drawn_corners(d: Vector2i) -> PackedByteArray:
	var layer: TileMapLayer = _chunks.get(GroundView.chunk_of(d), null)
	if layer == null:
		return PackedByteArray()
	var td: TileData = layer.get_cell_tile_data(d - GroundView.chunk_of(d) * Config.GROUND_CHUNK)
	if td == null:
		return PackedByteArray()
	return td.get_custom_data(TilesetBuilder.DATA_CORNERS)


## Every display cell against the data: the drawn tile's corners must be the cell's key (keys the set
## lacks are counted as fallbacks), every cell drawn; ore and crack sprites must match the data.
func verify() -> Dictionary[String, int]:
	_flush()
	var result: Dictionary[String, int] = {"cells": 0, "mismatches": 0, "fallbacks": 0, "missing": 0, "overlay_mismatches": 0}
	var r: Rect2i = display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			var d: Vector2i = Vector2i(dx, dy)
			result["cells"] += 1
			var drawn: PackedByteArray = drawn_corners(d)
			if drawn.is_empty():
				result["missing"] += 1
				continue
			var key: int = key_at(d)
			if not table.is_exact(key):
				result["fallbacks"] += 1
			elif CaveTable.key_of(drawn[0], drawn[1], drawn[2], drawn[3]) != key:
				result["mismatches"] += 1
	var bad: int = 0
	var ore_cells: Array[Vector2i] = Walls.ore_cells(data)
	for c: Vector2i in ore_cells:
		var s: Sprite2D = ores.get(c, null)
		if s == null or s.texture != ore_texture(Walls.ore_at(data, c), c) or s.position != Vector2(c * Config.TILE) \
				or s.offset.y != ore_top_cut(data, c):
			bad += 1
	bad += maxi(ores.size() - ore_cells.size(), 0)
	var cracked: int = 0
	for c: Vector2i in Walls.wall_cells(data):
		var stage: int = Walls.crack_stage(Walls.hits_at(data, c), Walls.max_hits(data, c))
		if stage == 0:
			continue
		cracked += 1
		var want: int = 2 if Walls.is_face(data, c + Vector2i(0, 1)) else 1
		var have: Array = cracks.get(c, [])
		if have.size() != want:
			bad += 1
			continue
		var top: Sprite2D = have[0]
		if top.texture != crack_texture(false, stage, data.map_id) or top.position != crack_position(c, false, want == 2) \
				or top.offset.y != crack_top_cut(data, c, want == 2):
			bad += 1
		if want == 2:
			var face: Sprite2D = have[1]
			if face.texture != crack_texture(true, stage, data.map_id) or face.position != crack_position(c, true, true):
				bad += 1
	bad += maxi(cracks.size() - cracked, 0)
	var stained: int = 0  # 2-3: the corrupted floor
	for y: int in data.size.y:
		for x: int in data.size.x:
			var pc: Vector2i = Vector2i(x, y)
			if _stained(pc):
				stained += 1
				if not patches.has(pc):
					bad += 1
				for o: Vector2i in CORNERS:
					if ArtStyle.fable and not patch_cells.has(pc - o):
						bad += 1
	bad += maxi(patches.size() - stained, 0)
	for d: Vector2i in patch_cells:
		if patch_cells[d].texture != fable_patch(data, d):
			bad += 1
	var decorated: int = 0
	for c: Vector2i in Walls.wall_cells(data):
		var under: Vector2i = c + Vector2i(0, 1)
		var pick: int = face_decor(data, under) if ArtStyle.fable else -1
		if pick >= 0:
			decorated += 1
			if not faces.has(under) or faces[under].region_rect != face_region(data, under, pick):
				bad += 1
	bad += maxi(faces.size() - decorated, 0)
	result["overlay_mismatches"] = bad
	return result


## md5 over every drawn display cell and overlay. Equal = same picture.
func view_hash() -> String:
	_flush()
	var cells: PackedInt32Array = PackedInt32Array()
	var r: Rect2i = display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			var t: Vector3i = drawn_at(Vector2i(dx, dy))
			cells.append(t.x)
			cells.append(t.y)
			cells.append(t.z)
	for c: Vector2i in Walls.wall_cells(data):
		cells.append(Walls.ore_at(data, c))
		cells.append(Walls.crack_stage(Walls.hits_at(data, c), Walls.max_hits(data, c)))
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(cells.to_byte_array())
	return ctx.finish().hex_encode()


## Where a crack sprite of wall tile `c` goes (top-left, world px): the face crack from where the face
## starts (FACE_TOP_PX below the tile's centre row); the top crack on the tile, or, on a faced wall,
## just above where its face starts.
static func crack_position(c: Vector2i, face: bool, faced: bool) -> Vector2:
	var face_y: int = c.y * Config.TILE + Config.TILE / 2 + Config.FACE_TOP_PX
	if face:
		return Vector2(c.x * Config.TILE, face_y)
	return Vector2(c.x * Config.TILE, face_y - Config.TILE if faced else c.y * Config.TILE)


## Crack art for a stage (1..3) in dungeon `map` in the current picture set: top (16x16) or face (16x24).
static func crack_texture(face: bool, stage: int, map: int = Config.MAP_DUNGEON) -> AtlasTexture:
	var key: String = "%s%d%s" % ["face" if face else "top", stage, "f%d" % map if ArtStyle.fable else ""]
	if not _crack_textures.has(key):
		var a: AtlasTexture = AtlasTexture.new()
		if ArtStyle.fable:
			a.atlas = FABLE_CRACK_FACES[map] if face else FABLE_CRACK_TOPS[map]
		else:
			a.atlas = CRACK_FACE if face else CRACK_TOP
		var h: int = Config.FACE_HEIGHT_PX if face else Config.TILE
		a.region = Rect2((stage - 1) * Config.TILE, 0, Config.TILE, h)
		_crack_textures[key] = a
	return _crack_textures[key]


## The ore pixels for ore `ore` on tile `c` (one of its variants by a stable tile hash; with the old set's two the same pick as before).
static func ore_texture(ore: int, c: Vector2i) -> Texture2D:
	if not ORE_TILES.has(ore):
		return null
	var files: Array = FABLE_ORES[ore] if ArtStyle.fable else ORE_TILES[ore]
	var path: String = files[mini(floori(WangTable.hash01(c.x, c.y) * files.size()), files.size() - 1)]
	if ArtStyle.fable:
		return load(path) as Texture2D
	var key: String = path + "|%d" % ore
	if not _ore_textures.has(key):
		var img: Image = ore_image(path)
		if ore == Walls.ORE_SILVER:  # 2-3 PLACEHOLDER (the old set)
			for y: int in img.get_height():
				for x: int in img.get_width():
					var p: Color = img.get_pixel(x, y)
					if p.a > 0.0:
						var v: float = minf(p.get_luminance() * SILVER_BLEACH, 1.0)
						img.set_pixel(x, y, Color(v, v, v * 0.96, p.a))
		_ore_textures[key] = ImageTexture.create_from_image(img)
	return _ore_textures[key]


## An ore tile's pixels that differ from the plain wall top (the rest transparent).
static func ore_image(path: String) -> Image:
	var ore: Image = (load(path) as Texture2D).get_image()
	ore.convert(Image.FORMAT_RGBA8)
	var sheet: Image = (load(TilesetBuilder.ART_DIR + TilesetBuilder.DUNGEON_PNG) as Texture2D).get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var out: Image = Image.create_empty(Config.TILE, Config.TILE, false, Image.FORMAT_RGBA8)
	for y: int in Config.TILE:
		for x: int in Config.TILE:
			var p: Color = ore.get_pixel(x, y)
			if p != sheet.get_pixel(PLAIN_TOP_AT.x + x, PLAIN_TOP_AT.y + y):
				out.set_pixel(x, y, p)
	return out


func _layer_for(chunk: Vector2i) -> TileMapLayer:
	var layer: TileMapLayer = _chunks.get(chunk, null)
	if layer != null:
		return layer
	layer = TileMapLayer.new()
	layer.name = "Chunk_%d_%d" % [chunk.x, chunk.y]
	layer.tile_set = table.tile_set
	layer.rendering_quadrant_size = Config.GROUND_QUADRANT
	layer.position = Vector2(chunk * Config.GROUND_CHUNK * Config.TILE) + Vector2(Config.TILE, Config.TILE) / 2.0
	if data.map_id == Config.MAP_DUNGEON2 and not ArtStyle.fable:
		layer.modulate = DUNGEON2_TINT  # 2-3 PLACEHOLDER
	_chunks[chunk] = layer
	add_child(layer)
	move_child(patch_layer, get_child_count() - 1)
	move_child(face_layer, get_child_count() - 1)
	move_child(overlays, get_child_count() - 1)
	return layer


func _draw_cell(d: Vector2i) -> void:
	var c: CaveTable.Candidate = table.pick(key_at(d), context_at(d), d)
	if c == null:
		return
	var chunk: Vector2i = GroundView.chunk_of(d)
	_layer_for(chunk).set_cell(d - chunk * Config.GROUND_CHUNK, c.source, c.coords, 0)
	cells_written += 1


func _update_overlays(c: Vector2i) -> void:
	if ores.has(c):
		_free(ores[c])
		ores.erase(c)
	if cracks.has(c):
		for item: Variant in cracks[c]:
			var sprite: Sprite2D = item
			_free(sprite)
		cracks.erase(c)
	if not data.in_bounds(c) or not Walls.is_natural(data, c):
		return  # M7b: a built piece has no ore and no cracks (the build view draws it)
	var faced: bool = Walls.is_face(data, c + Vector2i(0, 1))
	var ore: int = Walls.ore_at(data, c)
	if ore != Walls.ORE_NONE:
		var s: Sprite2D = _sprite(ore_texture(ore, c), Vector2(c * Config.TILE), "Ore_%d_%d" % [c.x, c.y])
		s.flip_h = ArtStyle.fable and ore_flipped(c)
		var rows: int = Config.TILE / 2 + Config.FACE_TOP_PX if faced else Config.TILE
		var top: int = ore_top_cut(data, c)
		if faced or top > 0:
			s.region_enabled = true
			s.region_rect = Rect2(0, top, Config.TILE, rows - top)
			s.offset.y = top  # every texture row stays where it was (the glint's spot too); only the cut rows are gone
		ores[c] = s
		if ArtStyle.fable and ore == Walls.ORE_SILVER:
			_add_glint(s, c, rows, top)
	var stage: int = Walls.crack_stage(Walls.hits_at(data, c), Walls.max_hits(data, c))
	if stage > 0:
		var list: Array[Sprite2D] = [_sprite(crack_texture(false, stage, data.map_id), crack_position(c, false, faced),
			"CrackTop_%d_%d" % [c.x, c.y])]
		if faced:
			list.append(_sprite(crack_texture(true, stage, data.map_id), crack_position(c, true, true), "CrackFace_%d_%d" % [c.x, c.y]))
		if ArtStyle.fable:
			for cs: Sprite2D in list:
				cs.flip_h = crack_flipped(c)
				cs.offset.x = crack_shift(c)
			var cut: int = crack_top_cut(data, c, faced)
			if cut > 0:  # as the ore: every texture row stays where it was
				list[0].region_enabled = true
				list[0].region_rect = Rect2(0, cut, Config.TILE, Config.TILE - cut)
				list[0].offset.y = cut
		cracks[c] = list


## 12-11 report: the rows cut off the top of the ore on wall tile `c` in the new set: ORE_FLOOR_RIM_PX when the tile north of it is no
## wall (the floor's rim lies over the wall's top rows there, and an ore drawn on it read as lying on the floor), else none.
static func ore_top_cut(p_data: WorldData, c: Vector2i) -> int:
	var north: Vector2i = c + Vector2i(0, -1)
	if not ArtStyle.fable or Walls.vertex(p_data, north) == Walls.V_WALL:
		return 0  # as the tiles are drawn: a built wall is floor to them (loop 12-23), past the map's edge is wall
	return ORE_FLOOR_RIM_PX


## loop 12-23: the rows cut off the top crack of wall tile `c` (`faced`: crack_position), so it does not run over the floor north of a wall one
## tile thick: down to where the ore is cut (ore_top_cut), else none.
static func crack_top_cut(p_data: WorldData, c: Vector2i, faced: bool) -> int:
	var top: int = ore_top_cut(p_data, c)
	return c.y * Config.TILE + top - int(crack_position(c, false, faced).y) if top > 0 else 0


## Quality pass 1211: whether the ore on wall tile `c` is drawn mirrored, in the new set (a view choice: the ore and the mining are as before).
static func ore_flipped(c: Vector2i) -> bool:
	return WangTable.hash01(c.x + 2203, c.y + 4481) < 0.5


## Playtest dungeon1-14: whether the cracks of wall tile `c` are drawn mirrored, and how far sideways (px), in the new set.
static func crack_flipped(c: Vector2i) -> bool:
	return WangTable.hash01(c.x + 1531, c.y + 2713) < 0.5


static func crack_shift(c: Vector2i) -> int:
	return mini(floori(WangTable.hash01(c.x + 3301, c.y + 977) * (2 * CRACK_JITTER_PX + 1)), 2 * CRACK_JITTER_PX) - CRACK_JITTER_PX


## The picture (FACE_DECOR) in the face on tile `c` of the first dungeon, or -1: by tile, with no torch on its wall and not beside the way out
## (its arch is wider than its footprint). What else is beside it does not count: a wall mined there or a lantern put down leaves it as it is.
static func face_decor(p_data: WorldData, c: Vector2i) -> int:
	if p_data.map_id != Config.MAP_DUNGEON or WangTable.hash01(c.x + 4099, c.y + 8209) >= FACE_DECOR_DENSITY or Walls.vertex(p_data, c) != Walls.V_FACE:
		return -1
	if p_data.get_value(WorldData.Layer.PLACEABLE, c) != 0 or p_data.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(0, -1)) != 0:
		return -1
	for side: Vector2i in [c + Vector2i(-1, 0), c + Vector2i(1, 0)]:
		if p_data.in_bounds(side) and p_data.get_value(WorldData.Layer.PLACEABLE, side) == WorldData.PLACEABLE_EXIT:
			return -1
	var k: float = WangTable.hash01(c.x * 5 + 23, c.y * 3 + 41)
	for i: int in FACE_DECOR_WEIGHTS.size():
		k -= FACE_DECOR_WEIGHTS[i]
		if k < 0.0:
			return i
	return 0


## Where FACE_DECOR's picture `pick` for the face on tile `c` is in its sheet: the lower row once the wall is cracked.
static func face_region(p_data: WorldData, c: Vector2i, pick: int) -> Rect2:
	var wall: Vector2i = c + Vector2i(0, -1)
	var cracked: bool = Walls.crack_stage(Walls.hits_at(p_data, wall), Walls.max_hits(p_data, wall)) > 0
	return Rect2(pick * Config.TILE, Config.FACE_HEIGHT_PX if cracked else 0, Config.TILE, Config.FACE_HEIGHT_PX)


func _process(_delta: float) -> void:
	if glints.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	for i: int in range(glints.size() - 1, -1, -1):
		var v: Variant = glints[i]
		if not is_instance_valid(v):
			glints.remove_at(i)  # its wall was mined
			continue
		var g: Sprite2D = v
		var phase: int = g.get_meta(&"phase", 0)
		g.visible = glint_on(now + phase)


## Whether a silver glint is lit at `msec` (its own phase added).
static func glint_on(msec: int) -> bool:
	return posmod(msec, SILVER_GLINT_PERIOD_MS) < SILVER_GLINT_ON_MS


## Where the glint goes in ore picture `tex` showing its top `rows` rows: its brightest opaque pixel (with room for the second pixel).
static func glint_spot(tex: Texture2D, rows: int, top: int = 0) -> Vector2i:
	var key: String = "%s|%d|%d" % [tex.resource_path, rows, top]
	if not _glint_spots.has(key):
		var img: Image = tex.get_image()
		var best: Vector2i = Vector2i(Config.TILE / 2, (top + rows) / 2)
		var lum: float = -1.0
		for y: int in range(top, mini(rows, img.get_height())):
			for x: int in img.get_width() - 1:
				var p: Color = img.get_pixel(x, y)
				if p.a >= 0.5 and p.get_luminance() > lum:
					lum = p.get_luminance()
					best = Vector2i(x, y)
		_glint_spots[key] = best
	return _glint_spots[key]


func _add_glint(ore_sprite: Sprite2D, c: Vector2i, rows: int, top: int = 0) -> void:
	if _glint_texture == null:
		var im: Image = Image.create(2, 1, false, Image.FORMAT_RGBA8)
		im.set_pixel(0, 0, SILVER_GLINT)
		im.set_pixel(1, 0, SILVER_GLINT_EDGE)
		_glint_texture = ImageTexture.create_from_image(im)
		_glint_material = CanvasItemMaterial.new()
		_glint_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var g: Sprite2D = Sprite2D.new()
	g.name = &"Glint"
	g.texture = _glint_texture
	g.centered = false
	g.material = _glint_material
	var spot: Vector2i = glint_spot(ore_sprite.texture, rows, top)
	if ore_sprite.flip_h:  # a child is not mirrored with its parent: put it (and its bright end) on the mirrored spot
		spot.x = Config.TILE - 2 - spot.x
		g.flip_h = true
	g.position = Vector2(spot)
	var phase: int = int(WangTable.hash01(c.x + 811, c.y + 307) * SILVER_GLINT_PERIOD_MS)
	g.set_meta(&"phase", phase)
	g.visible = glint_on(Time.get_ticks_msec() + phase)
	ore_sprite.add_child(g)
	glints.append(g)


func _update_face(c: Vector2i) -> void:
	var had: bool = faces.has(c)
	if had:
		_free(faces[c])
		faces.erase(c)
	var pick: int = face_decor(data, c) if ArtStyle.fable else -1
	if pick < 0:
		if had:
			faced.emit(c)
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = "Face_%d_%d" % [c.x, c.y]
	s.texture = FACE_DECOR
	s.region_enabled = true
	s.region_rect = face_region(data, c, pick)
	s.centered = false
	s.position = crack_position(c + Vector2i(0, -1), true, true)
	face_layer.add_child(s)
	faces[c] = s
	faced.emit(c)


func _sprite(tex: Texture2D, pos: Vector2, node_name: String) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = node_name
	s.texture = tex
	s.centered = false
	s.position = pos
	overlays.add_child(s)
	return s


func _free(s: Sprite2D) -> void:
	if is_instance_valid(s):
		s.get_parent().remove_child(s)
		s.free()
