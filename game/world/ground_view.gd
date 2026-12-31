class_name GroundView
extends Node2D
## Draws the floor terrain of a WorldData with the dual grid, split into chunk TileMapLayers.
##
## Display cell (dx, dy) covers world pixels [dx*16+8, dx*16+24) x [dy*16+8, dy*16+24): it is
## shifted by half a tile so its four corners are the vertices (= world cell centres) (dx, dy),
## (dx+1, dy), (dx, dy+1), (dx+1, dy+1). A W x H world has (W+1) x (H+1) display cells, -1..W-1
## and -1..H-1.
##
## Chunk (cx, cy) is one TileMapLayer holding display cells [cx*C, cx*C+C) x [cy*C, cy*C+C)
## (C = Config.GROUND_CHUNK) in local coordinates 0..C-1, positioned at (cx*C*16+8, cy*C*16+8).
## A TileMapLayer's cost per edit grows with its size, so many small layers keep edits cheap
## (spike RESULTS §3). set_terrain() redraws only the 4 display cells around the vertex.

## Counters for tests and benchmarks.
var cells_written: int = 0
var last_redrawn: Array[Vector2i] = []

var data: WorldData
var table: WangTable
var _chunks: Dictionary[Vector2i, TileMapLayer] = {}

## R93: a display cell with grass at every corner; drawn from one big painting that does not repeat for 32 tiles
## (TilesetBuilder.add_grass_macro).
static var GRASS_KEY: int = Terrain.key_of_corners(PackedByteArray([Terrain.GRASS, Terrain.GRASS, Terrain.GRASS, Terrain.GRASS]))
static var ASH_KEY: int = Terrain.key_of_corners(PackedByteArray([Terrain.ASH, Terrain.ASH, Terrain.ASH, Terrain.ASH]))

static var _surface_table: WangTable

## wild_edge.gdshader's, while it draws the corrupted land's edge (run_wild); null: every tile as it is.
var wild: ShaderMaterial
var _land: PackedByteArray = []  # its `land`: two a tile
var _land_is: ImageTexture
var _land_due: bool = false
const FIELD: int = 128  # between the meadow's 0 and the corrupted land's 255


## Loads the committed surface TileSet once and builds its lookup table.
static func surface_table() -> WangTable:
	if _surface_table == null:
		var ts: TileSet = load(TilesetBuilder.SURFACE_FABLE_PATH) as TileSet
		if ts == null:
			push_error("GroundView: cannot load %s" % TilesetBuilder.SURFACE_FABLE_PATH)
			return null
		_surface_table = WangTable.from_tile_set(ts)
		TilesetBuilder.add_grass_macro(ts)  # after the table: never one of its candidates
		TilesetBuilder.add_ash_macro(ts)
	return _surface_table


static func chunk_of(d: Vector2i) -> Vector2i:
	return Vector2i(floori(float(d.x) / Config.GROUND_CHUNK), floori(float(d.y) / Config.GROUND_CHUNK))


## Display cells of a W x H world: Rect2i(-1, -1, W + 1, H + 1).
static func display_rect_for(world_size: Vector2i) -> Rect2i:
	return Rect2i(Vector2i(-1, -1), world_size + Vector2i.ONE)


## World pixel position of the centre of display cell d.
static func display_center_px(d: Vector2i) -> Vector2:
	return Vector2(d * Config.TILE) + Vector2(Config.TILE, Config.TILE)


## Replaces what is drawn with `p_data` (all chunks are rebuilt).
func setup(p_data: WorldData, p_table: WangTable = null) -> void:
	data = p_data
	table = p_table if p_table != null else surface_table()
	for layer: TileMapLayer in _chunks.values():
		remove_child(layer)
		layer.queue_free()
	_chunks.clear()
	cells_written = 0
	last_redrawn.clear()
	var on: bool = wild != null
	run_wild(false)
	var r: Rect2i = display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			_draw_cell(Vector2i(dx, dy))
	run_wild(on)


## View only: whether the edge between the meadow and the corrupted land is a line that wanders over the tiles, and not each tile's own.
func run_wild(on: bool) -> void:
	if on == (wild != null) or data == null or not table.tile_set.has_source(TilesetBuilder.SRC_GRASS_MACRO) or not table.tile_set.has_source(TilesetBuilder.SRC_ASH_MACRO):
		return
	wild = null
	if on:
		_land.clear()
		_land.resize(data.size.x * data.size.y * 2)
		for y: int in data.size.y:
			for x: int in data.size.x:
				_tell(Vector2i(x, y))
		_land_is = ImageTexture.create_from_image(_land_now())
		wild = ShaderMaterial.new()
		wild.shader = load("res://world/wild_edge.gdshader") as Shader
		wild.set_shader_parameter(&"land", _land_is)
		wild.set_shader_parameter(&"meadow", load(TilesetBuilder.MACRO_PATH) as Texture2D)
		wild.set_shader_parameter(&"ash", load(TilesetBuilder.ASH_MACRO_PATH) as Texture2D)
	for layer: TileMapLayer in _chunks.values():
		layer.material = wild


## Writes tile `v` into `land`: what it is, and to those round it that there may be an edge.
func _tell(v: Vector2i) -> void:
	var is_now: int = data.terrain_at(v)
	_land[(v.y * data.size.x + v.x) * 2] = 0 if is_now == Terrain.GRASS else 255 if is_now == Terrain.ASH else FIELD
	if is_now == Terrain.GRASS:
		return
	for y: int in range(maxi(v.y - 1, 0), mini(v.y + 2, data.size.y)):
		for x: int in range(maxi(v.x - 1, 0), mini(v.x + 2, data.size.x)):
			_land[(y * data.size.x + x) * 2 + 1] = 255


func _land_now() -> Image:
	return Image.create_from_data(data.size.x, data.size.y, false, Image.FORMAT_RG8, _land)


## At the end of the frame, once for all that changed in it.
func _send_land() -> void:
	_land_due = false
	if wild != null:
		_land_is.update(_land_now())


func display_rect() -> Rect2i:
	return display_rect_for(data.size)


func chunk_count() -> int:
	return _chunks.size()


func chunk_keys() -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	keys.assign(_chunks.keys())
	keys.sort()
	return keys


func chunk_layer(chunk: Vector2i) -> TileMapLayer:
	return _chunks.get(chunk, null)


## Sets the floor terrain at vertex v and redraws the 4 display cells that have v as a corner.
## Returns the redrawn display cells (empty if the edit was refused or changed nothing).
func set_terrain(v: Vector2i, terrain: int) -> Array[Vector2i]:
	last_redrawn.clear()
	if not data.set_terrain(v, terrain):
		return last_redrawn.duplicate()
	return redraw_vertex(v)


## Redraws the 4 display cells around vertex v (after a direct WorldData change).
func redraw_vertex(v: Vector2i) -> Array[Vector2i]:
	last_redrawn.clear()
	if wild != null and data.in_bounds(v):
		_tell(v)
		if not _land_due:
			_land_due = true
			_send_land.call_deferred()
	var r: Rect2i = display_rect()
	for d: Vector2i in [v + Vector2i(-1, -1), v + Vector2i(0, -1), v + Vector2i(-1, 0), v]:
		if r.has_point(d):
			_draw_cell(d)
			last_redrawn.append(d)
	return last_redrawn.duplicate()


## Source id and atlas coords drawn at display cell d: Vector3i(source, x, y); source -1 = empty.
func drawn_at(d: Vector2i) -> Vector3i:
	var layer: TileMapLayer = _chunks.get(chunk_of(d), null)
	if layer == null:
		return Vector3i(-1, -1, -1)
	var local: Vector2i = d - chunk_of(d) * Config.GROUND_CHUNK
	var atlas: Vector2i = layer.get_cell_atlas_coords(local)
	return Vector3i(layer.get_cell_source_id(local), atlas.x, atlas.y)


## Perf [1]: the PNG (TilesetBuilder part id) and the tile's coords in it drawn at display cell d: Vector3i(part, x, y); part -1 = empty.
func part_at(d: Vector2i) -> Vector3i:
	return TilesetBuilder.part_of(table.tile_set, drawn_at(d))


## Corners [NW, NE, SW, SE] of the tile drawn at display cell d (empty if nothing is drawn).
func drawn_corners(d: Vector2i) -> PackedByteArray:
	var layer: TileMapLayer = _chunks.get(chunk_of(d), null)
	if layer == null:
		return PackedByteArray()
	var td: TileData = layer.get_cell_tile_data(d - chunk_of(d) * Config.GROUND_CHUNK)
	if td == null:
		return PackedByteArray()
	return td.get_custom_data(TilesetBuilder.DATA_CORNERS)


## Checks every display cell against the data: the drawn tile's corners must equal the cell's
## vertices, except where the key has no art (counted as fallbacks).
func verify() -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {"cells": 0, "mismatches": 0, "fallbacks": 0, "missing": 0}
	var r: Rect2i = display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			var d: Vector2i = Vector2i(dx, dy)
			result["cells"] += 1
			var drawn: PackedByteArray = drawn_corners(d)
			if drawn.is_empty():
				result["missing"] += 1
				continue
			var key: int = data.key_at_display(d)
			if not table.entries[key].exact:
				result["fallbacks"] += 1
			elif Terrain.key_of_corners(drawn) != key:
				result["mismatches"] += 1
	return result


## md5 over every drawn display cell (source, atlas). Equal = same picture.
func view_hash() -> String:
	var cells: PackedInt32Array = PackedInt32Array()
	var r: Rect2i = display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			var t: Vector3i = drawn_at(Vector2i(dx, dy))
			cells.append(t.x)
			cells.append(t.y)
			cells.append(t.z)
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(cells.to_byte_array())
	return ctx.finish().hex_encode()


func _layer_for(chunk: Vector2i) -> TileMapLayer:
	var layer: TileMapLayer = _chunks.get(chunk, null)
	if layer != null:
		return layer
	layer = TileMapLayer.new()
	layer.name = "Chunk_%d_%d" % [chunk.x, chunk.y]
	layer.tile_set = table.tile_set
	layer.rendering_quadrant_size = Config.GROUND_QUADRANT
	layer.position = Vector2(chunk * Config.GROUND_CHUNK * Config.TILE) + Vector2(Config.TILE, Config.TILE) / 2.0
	layer.material = wild
	_chunks[chunk] = layer
	add_child(layer)
	return layer


func _draw_cell(d: Vector2i) -> void:
	if not display_rect().has_point(d):
		return
	var key: int = data.key_at_display(d)
	var e: WangTable.KeyEntry = table.entries[key]
	var chunk: Vector2i = chunk_of(d)
	var macro: int = TilesetBuilder.SRC_GRASS_MACRO if key == GRASS_KEY else TilesetBuilder.SRC_ASH_MACRO if key == ASH_KEY else -1
	if macro >= 0 and table.tile_set.has_source(macro):
		var n: int = TilesetBuilder.MACRO_TILES
		_layer_for(chunk).set_cell(d - chunk * Config.GROUND_CHUNK, macro, Vector2i(posmod(d.x, n), posmod(d.y, n)))
	else:
		var i: int = table.pick(key, d)
		_layer_for(chunk).set_cell(d - chunk * Config.GROUND_CHUNK, e.sources[i], e.coords[i], 0)
	cells_written += 1
