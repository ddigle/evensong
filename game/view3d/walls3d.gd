class_name Walls3D
extends Node3D
## R96 (view only): the built walls and doors (BuildView's sheet, its stonework and its rules) standing in the 3D view, a mesh a square of
## Config.GROUND_QUADRANT tiles. The flat game draws a wall's top on its own tile and its face over the tile below, and both tiles block; so
## the wall stands over both, a little in from the north, where nobody sees the gap. In a dungeon the rock below one begins farther south
## (Cave3D): the wall goes on to it.

const HEIGHT: float = 24.0  # px: the face's
const FINE: String = "res://art/fable/stations/build_fine_f01.png"
## PROVISIONAL (by eye): how far in from its tile's north edge a wall begins where no wall goes on (px).
const NORTH: float = 12.0
const CUT: float = 0.13  # px off a tile's picture where a dot is a quarter of a px: crisp() blends half a one
## Where a picture is of whole dots, grass stands at a wall's foot where it grows (walls_fine.py): this far before the stone (px), this high, and where in the sheet.
const BEFORE: float = 0.5
const LEVEL: float = 0.03  # units: ground that rises no more than this under a wall is flat enough for it
const GRASS_HIGH: float = 6.0
const GRASS: int = BuildView.Face.RIGHT_END * BuildView.FABLE_PHASES.x + BuildView.FABLE_PHASES.x
## What is worn bright of a top's edge, and of a face's upper one (px of walls_fine.py's pictures).
const ARRIS: float = 1.25
const LIP: float = 2.0
const STEP: float = 0.01  # units: a lower one between two walls, or under one, is not closed

var builds: BuildView
var ground: Ground3D
var _parts: Dictionary[Vector2i, MeshInstance3D] = {}
var _stale: Dictionary[Vector2i, bool] = {}
var _lawn: Dictionary[Vector2i, bool] = {}  # the tiles before the walls: whether grass grew there when they were made
var _rev: int = -1
var _mat: ShaderMaterial
var _pos: PackedVector3Array
var _nrm: PackedVector3Array
var _uv: PackedVector2Array
var _uv2: PackedVector2Array
var _col: PackedColorArray


func _init() -> void:
	name = &"Walls3D"


func setup(p_builds: BuildView, p_ground: Ground3D) -> void:
	builds = p_builds
	ground = p_ground
	_mat = ShaderMaterial.new()
	_mat.shader = View3D.shader("res://view3d/solid.gdshader")
	_mat.set_shader_parameter(&"reddest", 1.0)  # as Solids3D.GREENS
	Solids3D.wear(_mat, sheet())
	for c: Vector2i in builds.cells:
		_stale[BuildView.square_of(c)] = true
	builds.edited.connect(_edited)


func leave() -> void:
	if is_instance_valid(builds) and builds.edited.is_connected(_edited):
		builds.edited.disconnect(_edited)


func _edited(c: Vector2i) -> void:
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			_stale[BuildView.square_of(c + Vector2i(x, y))] = true


## `revision`: GameWorld's. What grows before a wall is looked at again when the world is another.
func follow(revision: int = -1) -> void:
	if revision != _rev:
		_rev = revision
		for c: Vector2i in _lawn.keys():
			if grows(builds.data, c) != _lawn[c]:
				_lawn.erase(c)
				_edited(c + Vector2i.UP)  # the walls it lies before: two tiles up, or beside it
	for k: Vector2i in _stale:
		_make(k)
	_stale.clear()


func _make(k: Vector2i) -> void:
	_pos.clear()
	_nrm.clear()
	_uv.clear()
	_uv2.clear()
	_col.clear()
	var q: int = Config.GROUND_QUADRANT
	for y: int in range(k.y * q, k.y * q + q):
		for x: int in range(k.x * q, k.x * q + q):
			if Walls.is_built(builds.data, Vector2i(x, y)):
				_wall(Vector2i(x, y))
	if _pos.is_empty():
		if _parts.has(k):
			_parts[k].queue_free()
			_parts.erase(k)
		return
	if not _parts.has(k):
		_parts[k] = MeshInstance3D.new()
		add_child(_parts[k])
	_parts[k].mesh = _done(_mat)


func _done(mat: Material) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _pos
	arr[Mesh.ARRAY_NORMAL] = _nrm
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	arr[Mesh.ARRAY_COLOR] = _col
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


## BuildView's sheet; through a camera of whole dots the same one in dots as small as those (hd2d-dungeon/src/finer.py).
static func sheet() -> Texture2D:
	return load(FINE) as Texture2D if MapCam.now.dotted else BuildView.sheet()


## A wall or a door by itself, from its tile's top-left (Ghost3D).
static func alone(door: bool) -> ArrayMesh:
	var w: Walls3D = Walls3D.new()
	var t: float = Config.TILE
	var a: Vector3 = Vector3(0.0, 0.0, NORTH / Ground3D.A * Ground3D.PX)
	var b: Vector3 = Vector3(t * Ground3D.PX, HEIGHT * Ground3D.PX, 2.0 * t / Ground3D.A * Ground3D.PX)
	var mid: float = t / Ground3D.A * Ground3D.PX
	w._flat(a.x, a.z, b.x, mid, b.y, Rect2(4.0 * t, 0.0, t, t - NORTH))
	w._flat(a.x, mid, b.x, b.z, b.y, Rect2(t, 0.0, t, t))
	var stone: Rect2 = Rect2(0.0, BuildView.FABLE_FACES_Y, t, HEIGHT)
	w._quad(Vector3(a.x, b.y, b.z), b, Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.BACK, Rect2(0.0, BuildView.DOORS_Y, t, HEIGHT) if door else stone, 1.0)
	w._quad(Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), a, Vector3(b.x, a.y, a.z), Vector3.FORWARD, stone, 1.0)
	w._quad(b, Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3.RIGHT, stone, 1.0)
	w._quad(Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), a, Vector3.LEFT, stone, 1.0)
	var m: ArrayMesh = w._done(null)
	w.free()
	return m


## Whether grass stands before a wall on tile `c`. The village's earth paths are grass in the data: weeds there, too.
static func grows(data: WorldData, c: Vector2i) -> bool:
	return data.map_id == Config.MAP_SURFACE and data.in_bounds(c) and data.get_value(WorldData.Layer.FLOOR, c) == Terrain.GRASS and not data.has_floor_piece(c) \
		and not Walls.is_wall(data, c)


static func meets_rock(data: WorldData, c: Vector2i) -> bool:
	return data.map_id != Config.MAP_SURFACE and Cave3D.rock(data, c + Vector2i(0, 1)) and not Deep3D.is_drawn(data)  # whose rock begins where its tile does


## Where wall `c` stands (world px): from its own tile, over the one below if that shows its face.
static func foot_of(data: WorldData, c: Vector2i) -> Rect2:
	return foot(data, c, BuildView.shows_face(data, c))


## The same for one to be built there (Ghost3D).
static func foot_to_be(data: WorldData, c: Vector2i) -> Rect2:
	return foot(data, c, data.in_bounds(c + Vector2i(0, 1)) and not Walls.is_wall(data, c + Vector2i(0, 1)))


static func foot(data: WorldData, c: Vector2i, face: bool) -> Rect2:
	var t: float = Config.TILE
	var from: float = c.y * t + (0.0 if Walls.is_built(data, c + Vector2i(0, -1)) else NORTH)
	var to: float = (c.y + (2 if face else 1)) * t
	if meets_rock(data, c):
		to += Cave3D.RISE
	return Rect2(c.x * t, from, t, to - from)


## Which picture wall `c`'s top takes over the tiles of row `y` (its own, or the one its face hangs over): BuildView.mask_of's sides, but by what
## stands there in 3D, where a wall's top reaches over its face too. No edge is drawn between two tops that meet. `whole`: only beside one that fills
## the row from its north edge on, not one that begins NORTH px in. An open door has no top.
static func top_mask(data: WorldData, c: Vector2i, y: int, whole: bool = false) -> int:
	var m: int = (1 if topped(data, c + Vector2i(0, -1)) else 0) | (4 if topped(data, c + Vector2i(0, 1)) else 0)
	for side: Vector2i in [Vector2i(1, 2), Vector2i(-1, 8)] as Array[Vector2i]:
		var n: Vector2i = Vector2i(c.x + side.x, y)
		var up: Vector2i = n + Vector2i(0, -1)
		var over: bool = topped(data, up) and (BuildView.shows_face(data, up) or meets_rock(data, up))
		if over or topped(data, n) and (y == c.y and not whole or topped(data, up)):
			m |= side.y
	return m


static func topped(data: WorldData, c: Vector2i) -> bool:
	return Walls.is_built(data, c) and not Walls.is_open_door(data, c)


## How high the lowest (x) and the highest (y) ground under foot `r` lies (units): on a bank a wall goes down to the one and its top is counted from
## the other, so that no corner hangs in the air and the ground hides none of its face.
static func stands(ground: Ground3D, r: Rect2) -> Vector2:
	var out: Vector2 = Vector2(INF, -INF)
	for y: int in 3:
		for x: int in 3:
			var h: float = ground.bed(r.position + r.size * Vector2(x, y) / 2.0)
			out = Vector2(minf(out.x, h), maxf(out.y, h))
	return out


## How high the top of wall `c` lies (units).
static func top_of(data: WorldData, ground: Ground3D, c: Vector2i) -> float:
	return stands(ground, foot_of(data, c)).y + HEIGHT * Ground3D.PX


func _wall(c: Vector2i) -> void:
	var d: WorldData = builds.data
	var r: Rect2 = foot_of(d, c)
	var open: bool = Walls.is_open_door(d, c)
	var face: bool = BuildView.shows_face(d, c)
	var on: Vector2 = stands(ground, r)
	var floor_at: float = on.y
	var a: Vector3 = Vector3(r.position.x * Ground3D.PX, floor_at, r.position.y / Ground3D.A * Ground3D.PX)
	var b: Vector3 = Vector3(r.end.x * Ground3D.PX, floor_at + HEIGHT * Ground3D.PX, r.end.y / Ground3D.A * Ground3D.PX)
	var stone: Rect2 = Rect2((posmod(c.x, BuildView.FABLE_PHASES.x) + BuildView.Face.MIDDLE * BuildView.FABLE_PHASES.x) * Config.TILE,
		BuildView.FABLE_FACES_Y, Config.TILE, HEIGHT)
	if on.y - on.x > STEP and not open:  # stone from there down to the lowest ground
		var deep: Rect2 = Rect2(stone.position, Vector2(Config.TILE, minf((on.y - on.x) / Ground3D.PX, HEIGHT)))
		var p: Array[Vector3] = [Vector3(a.x, on.y, b.z), Vector3(b.x, on.y, b.z), Vector3(b.x, on.y, a.z), Vector3(a.x, on.y, a.z)]
		var n: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
		var down: Vector3 = Vector3(0.0, on.x - on.y, 0.0)
		for i: int in 4:
			if MapCam.now.dotted:
				deep.position.y = stone.position.y + LIP  # the lip is the top's alone
				deep.size.y = minf(deep.size.y, HEIGHT - LIP)
				if i % 2 == 1:
					_side(i == 1, p[i].x, r, Vector2(on.x, on.y), deep.position.y, deep.size.y)
					continue
			_quad(p[i], p[(i + 1) % 4], p[(i + 1) % 4] + down, p[i] + down, n[i], deep, 1.0)
	if open:  # nothing over the opening (the flat game's picture of it is a sill), only the leaf at its side
		if face:
			_face(c, Vector3(a.x, on.x, a.z), b)
		return
	# the top, a tile's picture for each 16 px: over the face too, the stonework runs on
	var top: Rect2i = BuildView.fable_top_rect(d, c)
	var m: int = top_mask(d, c, c.y)
	var split: float = minf(r.end.y, (c.y + 1) * Config.TILE)
	var z: float = split / Ground3D.A * Ground3D.PX
	var from: float = r.position.y
	var first: int = top_mask(d, c, c.y, true)
	if m & 1 and first != m:  # its neighbour begins farther south than it does: an edge down to there
		from += NORTH
		_flat(a.x, a.z, b.x, from / Ground3D.A * Ground3D.PX, b.y, Rect2(first * Config.TILE, top.position.y, Config.TILE, NORTH))
	var z0: float = from / Ground3D.A * Ground3D.PX
	var src_y: float = top.position.y + from - r.position.y
	var on_it: int = m
	if MapCam.now.dotted and from > c.y * Config.TILE and m & 1 == 0:  # begins NORTH in: the edge of its picture, and then the stones that lie there
		_flat(a.x, z0, b.x, (from + ARRIS) / Ground3D.A * Ground3D.PX, b.y, Rect2((m | 4 if face or meets_rock(d, c) else m) * Config.TILE, src_y, Config.TILE, ARRIS))
		from += ARRIS
		z0 = from / Ground3D.A * Ground3D.PX
		src_y = top.position.y + from - c.y * Config.TILE
		on_it = m | 1
	if face or meets_rock(d, c):
		_flat(a.x, z0, b.x, z, b.y, Rect2((on_it | 4) * Config.TILE, src_y, Config.TILE, split - from))
		var on_y: float = BuildView.phase_of(c + Vector2i.DOWN, BuildView.FABLE_PHASES) * Config.TILE if MapCam.now.dotted else float(top.position.y)  # or its own again
		_flat(a.x, z, b.x, b.z, b.y, Rect2(((top_mask(d, c, c.y + 1) & ~4) | 1) * Config.TILE, on_y, Config.TILE, Config.TILE))
	else:
		_flat(a.x, z0, b.x, b.z, b.y, Rect2(on_it * Config.TILE, src_y, Config.TILE, r.end.y - from))
	if face:
		_face(c, a, b)
		if MapCam.now.dotted and not Walls.is_door(d, c) and on.y - on.x <= LEVEL:
			_grass(c + Vector2i(0, 2), c.x, Vector3(a.x, a.y, b.z + BEFORE * Ground3D.PX), Vector3(b.x, a.y, b.z + BEFORE * Ground3D.PX), 0.0, Config.TILE)
	elif Walls.is_open_door(d, c + Vector2i(0, 1)):  # seen through the opening
		_quad(Vector3(a.x, b.y, b.z), b, Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.BACK, stone, 1.0)
	if m & 1 == 0:
		_quad(Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3.FORWARD, stone, 1.0)
	else:
		_over(c + Vector2i.UP, Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3.FORWARD, stone)
	if not face and topped(d, c + Vector2i.DOWN):
		_over(c + Vector2i.DOWN, Vector3(a.x, b.y, b.z), b, Vector3.BACK, stone)
	for east: bool in [false, true]:
		var n: Vector2i = c + Vector2i(1 if east else -1, 0)
		var x: float = b.x if east else a.x
		if Walls.is_built(d, n) and not Walls.is_open_door(d, n) and foot_of(d, n).encloses(Rect2(foot_of(d, n).position.x, r.position.y, r.size.x, r.size.y)):
			_over(n, Vector3(x, b.y, b.z if east else a.z), Vector3(x, b.y, a.z if east else b.z), Vector3.RIGHT if east else Vector3.LEFT, stone)
			continue
		if MapCam.now.dotted:
			_side(east, x, r, Vector2(a.y, b.y), BuildView.FABLE_FACES_Y, HEIGHT)
			if east and on.y - on.x <= LEVEL:
				_side_grass(c.x + 1, x + BEFORE * Ground3D.PX, r, a.y)
			continue
		var near: Vector3 = Vector3(x, 0, b.z)
		var far: Vector3 = Vector3(x, 0, a.z)
		var one: Vector3 = near if east else far
		var two: Vector3 = far if east else near
		var hi: Vector3 = Vector3(0, b.y, 0)
		var lo: Vector3 = Vector3(0, a.y, 0)
		_quad(one + hi, two + hi, two + lo, one + lo, Vector3.RIGHT if east else Vector3.LEFT, stone, 1.0)


## The east or the west side of a wall on foot `r` at `x`, from `high`.x up to its y (`tall` px of a face's picture from `src_y` on), where the camera sees it as well as the face: each tile of it has a tile's stones,
## which run on from one to the next (one tile's over all of it were twice as broad as those of the face).
func _side(east: bool, x: float, r: Rect2, high: Vector2, src_y: float, tall: float) -> void:
	var t: int = Config.TILE
	for row: int in range(floori(r.position.y / t), ceili(r.end.y / t)):
		var from: float = maxf(r.position.y, row * t)
		var to: float = minf(r.end.y, (row + 1) * t)
		var left: float = to if east else from  # as seen from outside
		var right: float = from if east else to
		var at: int = BuildView.Face.MIDDLE * BuildView.FABLE_PHASES.x + posmod(-row if east else row, BuildView.FABLE_PHASES.x)
		var src: Rect2 = Rect2(at * t + absf(left - (row + (1 if east else 0)) * t), src_y, to - from, tall)
		var k: float = Ground3D.PX / Ground3D.A
		_quad(Vector3(x, high.y, left * k), Vector3(x, high.y, right * k), Vector3(x, high.x, right * k), Vector3(x, high.x, left * k),
			Vector3.RIGHT if east else Vector3.LEFT, src, 1.0)


## Grass at the foot of the east side, which the camera sees too.
func _side_grass(column: int, x: float, r: Rect2, y: float) -> void:
	var t: int = Config.TILE
	for row: int in range(floori(r.position.y / t), ceili(r.end.y / t)):
		var from: float = maxf(r.position.y, row * t)
		var to: float = minf(r.end.y, (row + 1) * t)
		var k: float = Ground3D.PX / Ground3D.A
		_grass(Vector2i(column, row), -row, Vector3(x, y, to * k), Vector3(x, y, from * k), (row + 1) * t - to, to - from)


## Tile `c`'s grass from foot `left` to foot `right`, `wide` px of the `step`th tile's picture from `skip` on; lit as the ground it stands on.
func _grass(c: Vector2i, step: int, left: Vector3, right: Vector3, skip: float, wide: float) -> void:
	_lawn[c] = grows(builds.data, c)
	if not _lawn[c]:
		return
	var up: Vector3 = Vector3(0.0, GRASS_HIGH * Ground3D.PX, 0.0)
	var src: Rect2 = Rect2((GRASS + posmod(step, BuildView.FABLE_PHASES.x)) * Config.TILE + skip, BuildView.FABLE_FACES_Y + HEIGHT - GRASS_HIGH, wide, GRASS_HIGH)
	_quad(left + up, right + up, right, left, Vector3.UP, src, 1.0)


## The side of a wall over its lower neighbour `n`, on a bank: from its top's edge (`left` to `right`, seen from there) down to that one's top.
func _over(n: Vector2i, left: Vector3, right: Vector3, normal: Vector3, stone: Rect2) -> void:
	var low: float = left.y - top_of(builds.data, ground, n)
	if low > STEP:
		var down: Vector3 = Vector3(0.0, -low, 0.0)
		_quad(left, right, right + down, left + down, normal, Rect2(stone.position, Vector2(stone.size.x, minf(low / Ground3D.PX, HEIGHT))), 1.0)


func _face(c: Vector2i, a: Vector3, b: Vector3) -> void:
	_quad(Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.BACK,
		Rect2(BuildView.fable_face_rect(builds.data, c)), 1.0)


func _flat(x0: float, z0: float, x1: float, z1: float, y: float, src: Rect2) -> void:
	if z1 - z0 > 0.001:
		_quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP, src, 1.0)


## Corners as seen from outside: top left, top right, bottom right, bottom left.
func _quad(tl: Vector3, tr: Vector3, br: Vector3, bl: Vector3, n: Vector3, src: Rect2, shade: float) -> void:
	var size: Vector2 = BuildView.sheet().get_size()
	var s: Rect2 = src.grow(-CUT if MapCam.now.dotted else -0.2)  # crisp() blends half a screen px into the next picture on the sheet
	var at: PackedVector3Array = [tl, tr, br, tl, br, bl]
	var uv: PackedVector2Array = [s.position, Vector2(s.end.x, s.position.y), s.end, s.position, s.end, Vector2(s.position.x, s.end.y)]
	for i: int in 6:
		_pos.append(at[i])
		_nrm.append(n)
		_uv.append(uv[i] / size)
		_uv2.append(Vector2.ZERO)
		_col.append(Color(shade, shade, shade))
