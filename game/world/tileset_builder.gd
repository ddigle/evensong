class_name TilesetBuilder
extends RefCounted
## Builds the surface TileSet from our PixelLab PNGs and their JSON corner data (res://art/tiles/).
## The result only depends on those inputs, so building twice gives the same .tres
## (tools/build_tileset.gd saves it, tests/test_world.gd compares a fresh build with the file).
##
## Each tile gets custom data:
##   "corners"  PackedByteArray [NW, NE, SW, SE] of Terrain ids (read by WangTable)
##   "name"     String, e.g. "grass_soil/wang_13" or "grass_var/1"
## and TileData.probability = weight among tiles with the same corners (variants).
##
## Parts (each PNG; until perf [1] each was its own source with this id):
##   0       grass<->soil Wang set   tiles_grass-soil_v03.png + tiles_grass-soil_v01.json
##   1       grass<->ash Wang set    tiles_grass-corruption_v05.png + tiles_grass-corruption_v02.json
##           (its all-grass tile is skipped: part 0 already has one, they differ by 2 pixels)
##   10..13  grass variants          tiles_grass_var_1..4_v02.png
##   20..21  soil variants           tiles_soil_var_1..2_v01.png
##   30..32  ash variants            tiles_ash_var_1..3_v02.png
##
## Perf [1] (2026-12-11, one draw call for many tiles): every TileSet here has ONE TileSetAtlasSource (SRC_ATLAS) over one packed PNG
## (packed_path: res://art/tiles/packed/<tileset>.png). A source is one texture, and the canvas batches neighbouring cells only while
## the texture stays the same: with a PNG per variant the ground took about 680 of the surface's about 820 draw calls.
## tools/build_tileset.gd packs the PNGs above (still the ones to edit) with pack_atlas: the parts left to right at the top in
## ascending part id (part_files), each part's tiles at their own coords moved right by its first column (Part.column). Godot keeps a
## source's tile ids sorted by coords (x, then y), so WangTable / CaveTable read each key's candidates in the same order as from the
## old sources (by id, then x, then y): every cell keeps its variant and its pixels. The source keeps the layout as metadata
## (META_PARTS; part_of) for what goes by part: the watered soil (FieldView) and check_render's files. test_world.gd / test_dungeon.gd
## fail when a packed PNG is not a fresh pack of its parts.
## 2-2b (● R67): build_surface(true) makes the same sources with the same terrain ids from the front-village set in
## res://art/fable/ (ArtStyle, FABLE_FILES) and is saved as SURFACE_FABLE_PATH; GroundView loads the one ArtStyle picks.
##
## The dungeon TileSet (M3a, build_dungeon, res://world/tilesets/dungeon.tres) comes from the 04-env
## cliff tileset (corners lower / upper / transition = floor / wall / wall face, world/walls.gd), packed the same way (parts):
##   0       floor<->wall cliff set  tiles_dungeon_v02.png + tiles_dungeon_v01.json (all 25 tiles; some
##           corner keys have two tiles told apart by the corners above / below them: custom data
##           "context" = [above NW, above NE, below SW, below SE], 255 = any, from the JSON pattern_4x4)
##   10      inner variants          tiles_dungeon_v02_var.png (floor x3, wall top x2)
## 2-3 (R75): build_dungeon(true) makes the same from the second dungeon's new-set files (res://art/fable/dungeon2/, the same tiles in the
## same places), saved as DUNGEON2_FABLE_PATH (CaveView.tileset_path). The first dungeon's own new set (res://art/fable/dungeon1/,
## build_cave(DUNGEON1_FABLE_PATH)) has the same 25 + 5 tiles in the same places too, and below them one tile for each of the 15 corner
## keys the old set lacks (mined walls make them), so it draws every key a cave can have (DUNGEON_FILES lists each set's files).

const ART_DIR: String = "res://art/tiles/"
const SURFACE_PATH: String = "res://world/tilesets/surface.tres"
const SURFACE_FABLE_PATH: String = "res://world/tilesets/surface_fable.tres"
const DUNGEON_PATH: String = "res://world/tilesets/dungeon.tres"
const DUNGEON1_FABLE_PATH: String = "res://world/tilesets/dungeon1_fable.tres"
const DUNGEON2_FABLE_PATH: String = "res://world/tilesets/dungeon2_fable.tres"
const DATA_CORNERS: String = "corners"
const DATA_NAME: String = "name"
const DATA_CONTEXT: String = "context"
const DUNGEON_PNG: String = "tiles_dungeon_v02.png"
const DUNGEON_JSON: String = "tiles_dungeon_v01.json"
const DUNGEON_VARIANTS_PNG: String = "tiles_dungeon_v02_var.png"
const DUNGEON1_DIR: String = ArtStyle.DIR + "dungeon1/"
const DUNGEON2_DIR: String = ArtStyle.DIR + "dungeon2/"
const DUNGEON2_PNG: String = "tiles_dungeon2_f01.png"
const DUNGEON2_JSON: String = "tiles_dungeon2_f01.json"
const DUNGEON2_VARIANTS_PNG: String = "tiles_dungeon2_f01_var.png"
## Cliff TileSet -> its files [folder, tiles, their corners and places, inner variants].
const DUNGEON_FILES: Dictionary[String, Array] = {
	DUNGEON_PATH: [ART_DIR, DUNGEON_PNG, DUNGEON_JSON, DUNGEON_VARIANTS_PNG],
	DUNGEON1_FABLE_PATH: [DUNGEON1_DIR, "tiles_dungeon1_f01.png", "tiles_dungeon1_f01.json", "tiles_dungeon1_f01_var.png"],
	DUNGEON2_FABLE_PATH: [DUNGEON2_DIR, DUNGEON2_PNG, DUNGEON2_JSON, DUNGEON2_VARIANTS_PNG],
}
## Corner values of the variant tiles in tiles_dungeon_v02_var.png, left to right.
const DUNGEON_VARIANT_CORNERS: PackedInt32Array = [Walls.V_FLOOR, Walls.V_FLOOR, Walls.V_FLOOR, Walls.V_WALL, Walls.V_WALL]
const PART_DUNGEON: int = 0
const PART_DUNGEON_VARIANTS: int = 10
const CONTEXT_ANY: int = 255
const PIXELLAB_CODES: Dictionary[String, int] = {"lower": 0, "upper": 1, "transition": 2}

const PART_GRASS_SOIL: int = 0
const PART_GRASS_ASH: int = 1
## Polish 3: the weight of each edge variant of a Wang tile (_add_wang_variants; the tile's own is 1.0). PROVISIONAL (by eye: the field's
## straight edge shows its three shapes about as often).
const EDGE_VARIANT_WEIGHT: float = 1.0
const PART_GRASS_VARIANTS: int = 10
const PART_SOIL_VARIANTS: int = 20
const PART_ASH_VARIANTS: int = 30
## Perf [1]: the one source of every TileSet here, its packed PNGs' folder and the layout it keeps (PackedInt32Array of
## [part id, first column, columns] per part).
const SRC_ATLAS: int = 0
## R93: the new set's plain grass, one seamless painting of MACRO_TILES x MACRO_TILES tiles, as a second source made on the first load
## (add_grass_macro: it is no part of the saved TileSet, and no key's candidate). `part_of` calls it PART_GRASS_MACRO.
const SRC_GRASS_MACRO: int = 1
const PART_GRASS_MACRO: int = 40
const MACRO_TILES: int = 32
const MACRO_PATH: String = "res://art/oak_village/grass_macro.png"
const PACKED_DIR: String = "res://art/tiles/packed/"
const META_PARTS: StringName = &"parts"

const GRASS_SOIL_PNG: String = "tiles_grass-soil_v03.png"
const GRASS_SOIL_JSON: String = "tiles_grass-soil_v01.json"
const GRASS_ASH_PNG: String = "tiles_grass-corruption_v05.png"
const GRASS_ASH_JSON: String = "tiles_grass-corruption_v02.json"
const GRASS_VARIANTS: PackedStringArray = [
	"tiles_grass_var_1_v02.png", "tiles_grass_var_2_v02.png", "tiles_grass_var_3_v02.png",
	"tiles_grass_var_4_v02.png",
]
const SOIL_VARIANTS: PackedStringArray = ["tiles_soil_var_1_v01.png", "tiles_soil_var_2_v01.png"]
const ASH_VARIANTS: PackedStringArray = [
	"tiles_ash_var_1_v02.png", "tiles_ash_var_2_v02.png", "tiles_ash_var_3_v02.png",
]
## 2-2b: the surface's files per picture set (folder, Wang sets, variants).
const OLD_FILES: Dictionary = {
	"dir": ART_DIR, "soil_png": GRASS_SOIL_PNG, "soil_json": GRASS_SOIL_JSON, "ash_png": GRASS_ASH_PNG,
	"ash_json": GRASS_ASH_JSON, "grass": GRASS_VARIANTS, "soil": SOIL_VARIANTS, "ash": ASH_VARIANTS,
}
const FABLE_GRASS: PackedStringArray = ["tiles_grass_var_1_f01.png", "tiles_grass_var_2_f01.png", "tiles_grass_var_3_f01.png",
	"tiles_grass_var_4_f01.png"]
const FABLE_SOIL: PackedStringArray = ["tiles_soil_var_1_f01.png", "tiles_soil_var_2_f01.png"]
const FABLE_ASH: PackedStringArray = ["tiles_ash_var_1_f01.png", "tiles_ash_var_2_f01.png", "tiles_ash_var_3_f01.png"]
const FABLE_FILES: Dictionary = {
	"dir": ArtStyle.DIR, "soil_png": "tiles_grass-soil_f01.png", "soil_json": "tiles_grass-soil_f01.json",
	"ash_png": "tiles_grass-ash_f01.png", "ash_json": "tiles_grass-ash_f01.json",
	"grass": FABLE_GRASS, "soil": FABLE_SOIL, "ash": FABLE_ASH,
}
const CORNER_NAMES: PackedStringArray = ["NW", "NE", "SW", "SE"]


## Perf [1]: one PNG of a packed atlas: its part id, file, first column in the atlas and size in tiles.
class Part:
	extends RefCounted
	var id: int = 0
	var file: String = ""
	var column: int = 0
	var size: Vector2i = Vector2i.ZERO


## One tile of a PixelLab Wang set.
class WangTileInfo:
	extends RefCounted
	var name: String = ""
	var corners: PackedByteArray = PackedByteArray()
	var rect: Rect2i = Rect2i()
	## M3a: the pattern's outer corners [above NW, above NE, below SW, below SE] (CONTEXT_ANY = any),
	## mapped like the corners.
	var context: PackedByteArray = PackedByteArray()


## Reads a PixelLab create_topdown_tileset JSON (tileset_data.tiles[].corners / bounding_box).
## terrain_map maps PixelLab terrain names ("lower", "upper") to Terrain ids.
## Returns an empty array (and logs an error) if the file is not what we expect.
static func read_pixellab(json_path: String, terrain_map: Dictionary[String, int]) -> Array[WangTileInfo]:
	var out: Array[WangTileInfo] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not (parsed is Dictionary):
		push_error("TilesetBuilder: cannot parse %s" % json_path)
		return out
	var data: Dictionary = parsed
	var tileset_data: Dictionary = data.get("tileset_data", {})
	var tiles: Array = tileset_data.get("tiles", [])
	for raw: Variant in tiles:
		if not (raw is Dictionary):
			push_error("TilesetBuilder: %s has a tile that is not an object" % json_path)
			return []
		var tile: Dictionary = raw
		var corners_in: Dictionary = tile.get("corners", {})
		var info: WangTileInfo = WangTileInfo.new()
		info.name = str(tile.get("name", ""))
		for corner_name: String in CORNER_NAMES:
			var terrain_name: String = str(corners_in.get(corner_name, ""))
			if not terrain_map.has(terrain_name):
				push_error("TilesetBuilder: %s tile %s has unknown terrain '%s'" % [json_path, info.name, terrain_name])
				return []
			info.corners.append(terrain_map[terrain_name])
		var pattern: Dictionary = tile.get("pattern_4x4", {})
		var row0: Array = pattern.get("row_0", [])
		var row3: Array = pattern.get("row_3", [])
		# PixelLab pattern codes: lower 0, upper 1, transition 2, wildcard 255 (tiles_dungeon_v01.json).
		var by_code: Dictionary[int, int] = {}
		for code_name: String in PIXELLAB_CODES:
			if terrain_map.has(code_name):
				by_code[PIXELLAB_CODES[code_name]] = terrain_map[code_name]
		var outer: Array = [row0[1] if row0.size() > 2 else CONTEXT_ANY, row0[2] if row0.size() > 2 else CONTEXT_ANY,
			row3[1] if row3.size() > 2 else CONTEXT_ANY, row3[2] if row3.size() > 2 else CONTEXT_ANY]
		for raw_code: Variant in outer:
			var code: int = _int_of(raw_code)
			info.context.append(by_code[code] if by_code.has(code) else CONTEXT_ANY)
		var bb: Dictionary = tile.get("bounding_box", {})
		info.rect = Rect2i(_int_of(bb.get("x", -1)), _int_of(bb.get("y", -1)), _int_of(bb.get("width", 0)),
			_int_of(bb.get("height", 0)))
		if info.rect.size != Vector2i(Config.TILE, Config.TILE) or info.rect.position.x % Config.TILE != 0 \
				or info.rect.position.y % Config.TILE != 0:
			push_error("TilesetBuilder: %s tile %s has bounding box %s" % [json_path, info.name, info.rect])
			return []
		out.append(info)
	return out


## The surface TileSet's path for a picture set (2-2b).
static func surface_path(fable: bool) -> String:
	return SURFACE_FABLE_PATH if fable else SURFACE_PATH


## Polish 3: `edge_variants` false leaves out the Wang sets' edge variants (_add_wang_variants; the tests compare the two builds).
static func build_surface(fable: bool = false, edge_variants: bool = true) -> TileSet:
	var f: Dictionary = FABLE_FILES if fable else OLD_FILES
	var dir: String = f["dir"]
	var soil_json: String = f["soil_json"]
	var ash_json: String = f["ash_json"]
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(Config.TILE, Config.TILE)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, DATA_CORNERS)
	ts.set_custom_data_layer_type(0, TYPE_PACKED_BYTE_ARRAY)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(1, DATA_NAME)
	ts.set_custom_data_layer_type(1, TYPE_STRING)
	var source: TileSetAtlasSource = _packed_source(ts, surface_path(fable), "packed_ground")
	if source == null:
		return null

	var soil_map: Dictionary[String, int] = {"lower": Terrain.SOIL, "upper": Terrain.GRASS}
	var ash_map: Dictionary[String, int] = {"lower": Terrain.ASH, "upper": Terrain.GRASS}
	var used_keys: Dictionary[int, bool] = {}
	var ok: bool = _add_wang_tiles(source, _column_of(source, PART_GRASS_SOIL), "grass_soil", soil_json, soil_map, used_keys, dir)
	ok = ok and _add_wang_tiles(source, _column_of(source, PART_GRASS_ASH), "grass_ash", ash_json, ash_map, used_keys, dir)
	if edge_variants:
		ok = ok and _add_wang_variants(source, _column_of(source, PART_GRASS_SOIL), "grass_soil", dir + soil_json, soil_map,
			dir + str(f["soil_png"]))
		ok = ok and _add_wang_variants(source, _column_of(source, PART_GRASS_ASH), "grass_ash", dir + ash_json, ash_map,
			dir + str(f["ash_png"]))
	var groups: Array[Array] = [[PART_GRASS_VARIANTS, "grass", Terrain.GRASS], [PART_SOIL_VARIANTS, "soil", Terrain.SOIL],
		[PART_ASH_VARIANTS, "ash", Terrain.ASH]]
	for g: Array in groups:
		var first: int = g[0]
		var key: String = g[1]
		var terrain: int = g[2]
		var files: PackedStringArray = f[key]
		for i: int in files.size():
			var at: Vector2i = Vector2i(_column_of(source, first + i), 0)
			ok = ok and at.x >= 0 and _add_variant_tile(source, at, "%s_var/%d" % [key, i + 1], terrain)
	return ts if ok else null


## The dungeon TileSet (M3a): the cliff set with corner and context data, and the inner variants. `second`: the second dungeon's new set.
static func build_dungeon(second: bool = false) -> TileSet:
	return build_cave(DUNGEON2_FABLE_PATH if second else DUNGEON_PATH)


## The cliff TileSet saved as `path` (a key of DUNGEON_FILES).
static func build_cave(path: String) -> TileSet:
	var files: PackedStringArray = PackedStringArray(DUNGEON_FILES[path])
	var dir: String = files[0]
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(Config.TILE, Config.TILE)
	for layer: Array in [[DATA_CORNERS, TYPE_PACKED_BYTE_ARRAY], [DATA_NAME, TYPE_STRING], [DATA_CONTEXT, TYPE_PACKED_BYTE_ARRAY]]:
		var layer_name: String = layer[0]
		var layer_type: int = layer[1]
		ts.add_custom_data_layer()
		ts.set_custom_data_layer_name(ts.get_custom_data_layers_count() - 1, layer_name)
		ts.set_custom_data_layer_type(ts.get_custom_data_layers_count() - 1, layer_type)
	var cliff_map: Dictionary[String, int] = {"lower": Walls.V_FLOOR, "upper": Walls.V_WALL, "transition": Walls.V_FACE}
	var tiles: Array[WangTileInfo] = read_pixellab(dir + files[2], cliff_map)
	var source: TileSetAtlasSource = _packed_source(ts, path, "packed_cave")
	if source == null or tiles.is_empty():
		return null
	var cliff: Vector2i = Vector2i(_column_of(source, PART_DUNGEON), 0)
	for info: WangTileInfo in tiles:
		var coords: Vector2i = cliff + info.rect.position / Config.TILE
		source.create_tile(coords)
		var td: TileData = source.get_tile_data(coords, 0)
		td.set_custom_data(DATA_CORNERS, info.corners)
		td.set_custom_data(DATA_NAME, "dungeon/%s" % info.name)
		td.set_custom_data(DATA_CONTEXT, info.context)
	var first: int = _column_of(source, PART_DUNGEON_VARIANTS)
	for i: int in DUNGEON_VARIANT_CORNERS.size():
		var coords: Vector2i = Vector2i(first + i, 0)
		var v: int = DUNGEON_VARIANT_CORNERS[i]
		source.create_tile(coords)
		var td: TileData = source.get_tile_data(coords, 0)
		td.set_custom_data(DATA_CORNERS, PackedByteArray([v, v, v, v]))
		td.set_custom_data(DATA_NAME, "dungeon_var/%d" % (i + 1))
		td.set_custom_data(DATA_CONTEXT, PackedByteArray([CONTEXT_ANY, CONTEXT_ANY, CONTEXT_ANY, CONTEXT_ANY]))
		td.probability = Config.VARIANT_WEIGHT
	return ts


## R93: gives the surface TileSet `ts` its grass painting (nothing without the file). A display cell lies half a tile off the map's cells, so the picture is
## turned by as much: the px at (x mod 512, y mod 512) of the file lies on world px (x, y), as the village's floor was painted to meet it.
static func add_grass_macro(ts: TileSet) -> void:
	if ts.has_source(SRC_GRASS_MACRO) or not ResourceLoader.exists(MACRO_PATH):
		return
	var from: Image = LightGen.to_rgba8((load(MACRO_PATH) as Texture2D).get_image())
	var side: int = MACRO_TILES * Config.TILE
	var half: int = Config.TILE / 2
	var img: Image = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y: int in 2:
		for x: int in 2:
			var at: Vector2i = Vector2i(x, y) * side - Vector2i(half, half)
			var to: Rect2i = Rect2i(at, Vector2i(side, side)).intersection(Rect2i(0, 0, side, side))
			img.blit_rect(from, Rect2i(to.position - at, to.size), to.position)
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(img)
	source.texture_region_size = Vector2i(Config.TILE, Config.TILE)
	ts.add_source(source, SRC_GRASS_MACRO)
	var corners: PackedByteArray = PackedByteArray([Terrain.GRASS, Terrain.GRASS, Terrain.GRASS, Terrain.GRASS])
	for y: int in MACRO_TILES:
		for x: int in MACRO_TILES:
			source.create_tile(Vector2i(x, y))
			var td: TileData = source.get_tile_data(Vector2i(x, y), 0)
			td.set_custom_data(DATA_CORNERS, corners)
			td.set_custom_data(DATA_NAME, "grass_macro")
	source.set_meta(META_PARTS, PackedInt32Array([PART_GRASS_MACRO, 0, MACRO_TILES]))


## Number of tiles over all atlas sources.
static func count_tiles(ts: TileSet) -> int:
	var n: int = 0
	for i: int in ts.get_source_count():
		var source: TileSetAtlasSource = ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if source != null:
			n += source.get_tiles_count()
	return n


## Perf [1]: the packed PNG of TileSet `path` (res://art/tiles/packed/<its file name>.png).
static func packed_path(path: String) -> String:
	return PACKED_DIR + path.get_file().get_basename() + ".png"


## Perf [1]: the PNGs packed into TileSet `path`'s atlas as [part id, res:// file], in ascending part id (the order the tables read
## the candidates in before: by source id).
static func part_files(path: String) -> Array[Array]:
	var out: Array[Array] = []
	if DUNGEON_FILES.has(path):
		var files: PackedStringArray = PackedStringArray(DUNGEON_FILES[path])
		out.append([PART_DUNGEON, files[0] + files[1]])
		out.append([PART_DUNGEON_VARIANTS, files[0] + files[3]])
		return out
	var f: Dictionary = FABLE_FILES if path == SURFACE_FABLE_PATH else OLD_FILES
	var dir: String = f["dir"]
	out.append([PART_GRASS_SOIL, dir + str(f["soil_png"])])
	out.append([PART_GRASS_ASH, dir + str(f["ash_png"])])
	for g: Array in [[PART_GRASS_VARIANTS, "grass"], [PART_SOIL_VARIANTS, "soil"], [PART_ASH_VARIANTS, "ash"]]:
		var first: int = g[0]
		var files: PackedStringArray = f[g[1]]
		for i: int in files.size():
			out.append([first + i, dir + files[i]])
	return out


## Perf [1]: the parts of TileSet `path`'s atlas, left to right at the top, their sizes read from the PNG files (empty: a file is
## missing or not whole tiles).
static func parts(path: String) -> Array[Part]:
	var out: Array[Part] = []
	var column: int = 0
	for pf: Array in part_files(path):
		var p: Part = Part.new()
		p.id = pf[0]
		p.file = pf[1]
		var img: Image = source_image(p.file)
		if img == null or img.get_width() % Config.TILE != 0 or img.get_height() % Config.TILE != 0:
			push_error("TilesetBuilder: %s is not whole %d px tiles" % [p.file, Config.TILE])
			return []
		p.column = column
		p.size = img.get_size() / Config.TILE
		column += p.size.x
		out.append(p)
	return out


## Perf [1]: TileSet `path`'s packed atlas made from its parts' PNG files (tools/build_tileset.gd saves it as packed_path(path); the
## tests compare the saved one with a fresh pack). Null when a part cannot be read.
static func pack_atlas(path: String) -> Image:
	var list: Array[Part] = parts(path)
	if list.is_empty():
		return null
	var size: Vector2i = Vector2i.ZERO
	for p: Part in list:
		size = Vector2i(maxi(size.x, p.column + p.size.x), maxi(size.y, p.size.y))
	var atlas: Image = Image.create_empty(size.x * Config.TILE, size.y * Config.TILE, false, Image.FORMAT_RGBA8)
	for p: Part in list:
		var img: Image = source_image(p.file)
		atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(p.column * Config.TILE, 0))
	return atlas


## A PNG of the project read from the file itself (not its import, which may be stale), as RGBA8. Null when it cannot be read.
static func source_image(file: String) -> Image:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(file))
	if img == null or img.is_empty():
		push_error("TilesetBuilder: cannot read %s" % file)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


## Perf [1]: Vector3i(part id, x, y in that part's own PNG) of `drawn` = Vector3i(source, atlas x, atlas y) of TileSet `ts`
## (GroundView.drawn_at), or (-1, -1, -1) when nothing is drawn there or the source keeps no layout.
static func part_of(ts: TileSet, drawn: Vector3i) -> Vector3i:
	if drawn.x < 0 or not ts.has_source(drawn.x):
		return Vector3i(-1, -1, -1)
	var source: TileSetAtlasSource = ts.get_source(drawn.x) as TileSetAtlasSource
	if source == null:
		return Vector3i(-1, -1, -1)
	var layout: PackedInt32Array = source.get_meta(META_PARTS, PackedInt32Array())
	for i: int in range(0, layout.size(), 3):
		if drawn.y >= layout[i + 1] and drawn.y < layout[i + 1] + layout[i + 2]:
			return Vector3i(layout[i], drawn.y - layout[i + 1], drawn.z)
	return Vector3i(-1, -1, -1)


## Perf [1]: the one source of TileSet `path` over its packed PNG, with the parts' layout as metadata. Null when the PNG or a part is
## missing, or the PNG's import is older than its parts' layout (run tools/build_tileset.gd, then --import).
static func _packed_source(ts: TileSet, path: String, unique_id: String) -> TileSetAtlasSource:
	var list: Array[Part] = parts(path)
	var texture: Texture2D = _load_texture(packed_path(path).get_file(), PACKED_DIR)
	if list.is_empty() or texture == null:
		return null
	var layout: PackedInt32Array = PackedInt32Array()
	var size: Vector2i = Vector2i.ZERO
	for p: Part in list:
		layout.append_array([p.id, p.column, p.size.x])
		size = Vector2i(maxi(size.x, p.column + p.size.x), maxi(size.y, p.size.y))
	if texture.get_size() != Vector2(size * Config.TILE):
		push_error("TilesetBuilder: %s is %s px, its parts %s (run tools/build_tileset.gd, then --import)" % [
			packed_path(path), texture.get_size(), size * Config.TILE])
		return null
	var source: TileSetAtlasSource = _new_atlas(ts, SRC_ATLAS, texture, unique_id)
	source.set_meta(META_PARTS, layout)
	return source


## The first column of part `id` in a packed source (-1: none).
static func _column_of(source: TileSetAtlasSource, id: int) -> int:
	var layout: PackedInt32Array = source.get_meta(META_PARTS, PackedInt32Array())
	for i: int in range(0, layout.size(), 3):
		if layout[i] == id:
			return layout[i + 1]
	push_error("TilesetBuilder: no part %d" % id)
	return -1


static func _new_atlas(ts: TileSet, source_id: int, texture: Texture2D, unique_id: String) -> TileSetAtlasSource:
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(Config.TILE, Config.TILE)
	source.resource_name = unique_id
	# A fixed sub-resource id keeps the saved .tres identical between builds.
	source.resource_scene_unique_id = unique_id
	ts.add_source(source, source_id)
	return source


static func _load_texture(file: String, dir: String = ART_DIR) -> Texture2D:
	var texture: Texture2D = load(dir + file) as Texture2D
	if texture == null:
		push_error("TilesetBuilder: cannot load %s%s (run --import first)" % [dir, file])
	return texture


## A Wang set's tiles at their places in its PNG, moved right by `column` (its part's first column in the packed atlas).
static func _add_wang_tiles(source: TileSetAtlasSource, column: int, name: String, json: String,
		terrain_map: Dictionary[String, int], used_keys: Dictionary[int, bool], dir: String = ART_DIR) -> bool:
	var tiles: Array[WangTileInfo] = read_pixellab(dir + json, terrain_map)
	if tiles.is_empty() or column < 0:
		return false
	for info: WangTileInfo in tiles:
		var key: int = Terrain.key_of_corners(info.corners)
		if used_keys.has(key):
			continue  # an earlier Wang set already draws these corners (the all-grass tile)
		used_keys[key] = true
		var coords: Vector2i = Vector2i(column, 0) + info.rect.position / Config.TILE
		source.create_tile(coords)
		var td: TileData = source.get_tile_data(coords, 0)
		td.set_custom_data(DATA_CORNERS, info.corners)
		td.set_custom_data(DATA_NAME, "%s/%s" % [name, info.name])
	return true


## Polish 3 (art review 1211 (1)'s rest): a Wang set's PNG taller than its 4x4 tiles holds edge variants under them (fable-surface
## build.py soil_edges: the field soil's straight edges with other teeth, the seams the tile's own): every opaque tile in rows 4.. is
## another candidate of the Wang tile at its column and row % 4 (its corners), named after it with its block, at EDGE_VARIANT_WEIGHT. The
## set's own tiles stay as they were (the tests compare a build without these). A 4-row PNG (the old set, the ash) adds none.
static func _add_wang_variants(source: TileSetAtlasSource, column: int, name: String, json: String,
		terrain_map: Dictionary[String, int], png: String) -> bool:
	var img: Image = source_image(png)
	var tiles: Array[WangTileInfo] = read_pixellab(json, terrain_map)
	if img == null or tiles.is_empty() or column < 0:
		return false
	var t: int = Config.TILE
	var by_cell: Dictionary[Vector2i, WangTileInfo] = {}
	for info: WangTileInfo in tiles:
		by_cell[info.rect.position / t] = info
	for y: int in range(4, img.get_height() / t):
		for x: int in img.get_width() / t:
			if img.get_region(Rect2i(Vector2i(x, y) * t, Vector2i(t, t))).is_invisible():
				continue
			var info2: WangTileInfo = by_cell.get(Vector2i(x, y % 4), null)
			if info2 == null:
				push_error("TilesetBuilder: %s tile %s has no Wang tile above it" % [png, Vector2i(x, y)])
				return false
			var coords: Vector2i = Vector2i(column + x, y)
			source.create_tile(coords)
			var td: TileData = source.get_tile_data(coords, 0)
			td.set_custom_data(DATA_CORNERS, info2.corners)
			td.set_custom_data(DATA_NAME, "%s/%s/edge_%d" % [name, info2.name, y / 4])
			td.probability = EDGE_VARIANT_WEIGHT
	return true


static func _add_variant_tile(source: TileSetAtlasSource, at: Vector2i, name: String, terrain: int) -> bool:
	source.create_tile(at)
	var td: TileData = source.get_tile_data(at, 0)
	td.set_custom_data(DATA_CORNERS, PackedByteArray([terrain, terrain, terrain, terrain]))
	td.set_custom_data(DATA_NAME, name)
	td.probability = Config.VARIANT_WEIGHT
	return true


static func _int_of(value: Variant) -> int:
	if value is int:
		var i: int = value
		return i
	if value is float:
		var f: float = value
		return roundi(f)
	return -1
