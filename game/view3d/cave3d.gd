class_name Cave3D
extends Node3D
## R98 (view only): a dungeon's rock standing in the 3D view. The flat game draws the rock as it looks from the camera's angle: its top on its own
## tile, its face over the tile below. So its solid is known, and that very picture (Flat3D's, with its ore, its cracks, its niches) is thrown
## back onto it along the camera's look: a wall tile's top lies RISE px farther south than it is drawn and UP px high, its face stands on the
## lower edge of the face tile, where walking stops. What mining changes in the picture is there at once; only the shape is built again.
## Only the sides, which the flat game never shows, have a picture of their own (a piece of the tileset's face).

const PITCH: float = Cards3D.PITCH
## How many of a face's drawn px stand (the last ones are its shadow on the floor), and how far below its tile's top they begin.
const FACE_AT: int = Config.TILE / 2 + Config.FACE_TOP_PX
const RISE: float = 2.0 * Config.TILE - FACE_AT
## PROVISIONAL (by eye): the rock that is drawn past the map's edge (px).
const PAST: float = 900.0
## A plain piece of the face in each tileset picture.
const STONE: Dictionary[int, Rect2] = {Config.MAP_DUNGEON: Rect2(40, 3, 24, 23), Config.MAP_DUNGEON2: Rect2(40, 4, 24, 22)}
const STONE_PNG: Dictionary[int, String] = {Config.MAP_DUNGEON: TilesetBuilder.DUNGEON1_DIR + "tiles_dungeon1_f01.png",
	Config.MAP_DUNGEON2: TilesetBuilder.DUNGEON2_DIR + "tiles_dungeon2_f01.png"}

static var up: float = RISE / cos(PITCH)  # px

var data: WorldData
var cave: CaveView
var _drawn: Material
var _stone: ShaderMaterial
var _stone_size: Vector2
var _parts: Dictionary[Vector2i, MeshInstance3D] = {}
var _stale: Dictionary[Vector2i, bool] = {}
var _a: Faces = Faces.new()
var _b: Faces = Faces.new()


class Faces:
	var pos: PackedVector3Array
	var nrm: PackedVector3Array
	var uv: PackedVector2Array
	var uv2: PackedVector2Array
	var col: PackedColorArray

	func clear() -> void:
		pos.clear()
		nrm.clear()
		uv.clear()
		uv2.clear()
		col.clear()

	## Corners as seen from outside: top left, top right, bottom right, bottom left.
	func quad(at: PackedVector3Array, n: Vector3, src: PackedVector2Array) -> void:
		for i: int in [0, 1, 2, 0, 2, 3] as Array[int]:
			pos.append(at[i])
			nrm.append(n)
			uv.append(src[i])
			uv2.append(Vector2.ZERO)
			col.append(Color.WHITE)

	func into(m: ArrayMesh, mat: Material) -> void:
		if pos.is_empty():
			return
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, mat)


func _init() -> void:
	name = &"Cave3D"


## `drawn`: the floor's material (UV in the flat game's px).
func setup(p_cave: CaveView, drawn: Material) -> void:
	cave = p_cave
	data = cave.data
	_drawn = drawn
	_stone = ShaderMaterial.new()
	_stone.shader = load("res://view3d/solid.gdshader") as Shader
	var png: Texture2D = load(STONE_PNG[data.map_id]) as Texture2D
	_stone_size = png.get_size()
	_stone.set_shader_parameter(&"atlas", png)
	var q: int = Config.GROUND_QUADRANT
	for y: int in ceili(float(data.size.y) / q):
		for x: int in ceili(float(data.size.x) / q):
			_stale[Vector2i(x, y)] = true
	cave.edited.connect(_edited)
	_past()
	follow()


func leave() -> void:
	if is_instance_valid(cave) and cave.edited.is_connected(_edited):
		cave.edited.disconnect(_edited)


func _edited(c: Vector2i) -> void:
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var k: Vector2i = BuildView.square_of(c + Vector2i(x, y))
			if _parts.has(k):
				_stale[k] = true


func follow() -> void:
	for k: Vector2i in _stale:
		_make(k)
	_stale.clear()


static func rock(d: WorldData, c: Vector2i) -> bool:
	return not d.in_bounds(c) or Walls.is_natural(d, c)


## Whether rock tile `c` shows its face (the tile below is no wall).
static func faced(d: WorldData, c: Vector2i) -> bool:
	return d.in_bounds(c + Vector2i(0, 1)) and rock(d, c) and not Walls.is_wall(d, c + Vector2i(0, 1))


## Where on the ground the piece of rock that is tile `c` ends to the south (world px); it begins at c.y * TILE + RISE.
static func south_of(d: WorldData, c: Vector2i) -> float:
	return (c.y + 2.0) * Config.TILE if faced(d, c) else (c.y + 1.0) * Config.TILE + RISE


static func _at(x: float, y: float, high: float) -> Vector3:
	return Vector3(x, high, y / Ground3D.A) * Ground3D.PX


func _make(k: Vector2i) -> void:
	_a.clear()
	_b.clear()
	var q: int = Config.GROUND_QUADRANT
	for y: int in range(k.y * q, mini(k.y * q + q, data.size.y)):
		for x: int in range(k.x * q, mini(k.x * q + q, data.size.x)):
			if Walls.is_natural(data, Vector2i(x, y)):
				_rock(Vector2i(x, y))
	if not _parts.has(k):
		_parts[k] = MeshInstance3D.new()
		add_child(_parts[k])
	var m: ArrayMesh = ArrayMesh.new()
	_a.into(m, _drawn)
	_b.into(m, _stone)
	_parts[k].mesh = m


func _rock(c: Vector2i) -> void:
	var t: float = Config.TILE
	var x0: float = c.x * t
	var x1: float = x0 + t
	var y0: float = c.y * t + RISE
	var y1: float = south_of(data, c)
	_top(x0, y0, x1, y1)
	if faced(data, c):
		_a.quad([_at(x0, y1, up), _at(x1, y1, up), _at(x1, y1, 0.0), _at(x0, y1, 0.0)], Vector3.BACK,
			[Vector2(x0, y1 - RISE), Vector2(x1, y1 - RISE), Vector2(x1, y1), Vector2(x0, y1)])
	elif Walls.is_built(data, c + Vector2i(0, 1)):  # a built wall, not as high, stands before it
		_side([_at(x0, y1, up), _at(x1, y1, up), _at(x1, y1, 0.0), _at(x0, y1, 0.0)], Vector3.BACK, 1.0)
	if not rock(data, c + Vector2i(0, -1)):  # its back: nobody sees it, but it keeps the light from coming through
		_side([_at(x1, y0, up), _at(x0, y0, up), _at(x0, y0, 0.0), _at(x1, y0, 0.0)], Vector3.FORWARD, 1.0)
	for east: bool in [false, true]:
		var n: Vector2i = c + Vector2i(1 if east else -1, 0)
		var from: float = south_of(data, n) if rock(data, n) else y0
		if from >= y1:
			continue
		var x: float = x1 if east else x0
		var one: float = y1 if east else from
		var two: float = from if east else y1
		_side([_at(x, one, up), _at(x, two, up), _at(x, two, 0.0), _at(x, one, 0.0)], Vector3.RIGHT if east else Vector3.LEFT, (y1 - from) / t)


func _top(x0: float, y0: float, x1: float, y1: float) -> void:
	_a.quad([_at(x0, y0, up), _at(x1, y0, up), _at(x1, y1, up), _at(x0, y1, up)], Vector3.UP,
		[Vector2(x0, y0 - RISE), Vector2(x1, y0 - RISE), Vector2(x1, y1 - RISE), Vector2(x0, y1 - RISE)])


func _side(at: PackedVector3Array, n: Vector3, share: float) -> void:
	var size: Vector2 = _stone_size
	var r: Rect2 = STONE[data.map_id].grow(-0.02)
	var w: float = r.size.x * minf(share, 1.0)
	_b.quad(at, n, [r.position / size, (r.position + Vector2(w, 0)) / size, (r.position + Vector2(w, r.size.y)) / size,
		(r.position + Vector2(0, r.size.y)) / size])


## The rock past the map's edges: only its top.
func _past() -> void:
	_a.clear()
	var s: Vector2 = Vector2(data.size * Config.TILE)
	_top(-PAST, -PAST, s.x + PAST, RISE)
	_top(-PAST, s.y + RISE, s.x + PAST, s.y + PAST)
	_top(-PAST, RISE, 0.0, s.y + RISE)
	_top(s.x, RISE, s.x + PAST, s.y + RISE)
	var m: ArrayMesh = ArrayMesh.new()
	_a.into(m, _drawn)
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## Whether rock stands over ground px `g`.
func solid(g: Vector2) -> bool:
	var c: Vector2i = Vector2i(floori(g.x / Config.TILE), floori((g.y - RISE) / Config.TILE))
	return rock(data, c) and g.y < south_of(data, c)


## Where in the 3D view the flat game's px `p` lies: on a face, on a top, on the floor; the normal there.
func surface(p: Vector2) -> Array[Vector3]:
	var x: int = floori(p.x / Config.TILE)
	var b: int = floori((p.y - FACE_AT) / Config.TILE)
	for y: int in [b, b - 1]:
		var base: float = (y + 2.0) * Config.TILE
		if faced(data, Vector2i(x, y)) and p.y >= base - RISE and p.y < base:
			return [_at(p.x, base, (base - p.y) / cos(PITCH)), Vector3.BACK]
	if rock(data, Vector2i(x, floori(p.y / Config.TILE))):
		return [_at(p.x, p.y + RISE, up), Vector3.UP]
	return [_at(p.x, p.y, 0.0), Vector3.UP]


## The flat game's px a look at the 3D view meets (INF: none): what the flat game draws there, so that aiming at a wall means what it always did.
func hit(from: Vector3, dir: Vector3) -> Vector2:
	if dir.y >= -0.01:
		return Vector2.INF
	var high: float = up * Ground3D.PX
	var p: Vector3 = from + dir * ((from.y - high) / -dir.y)
	var step: Vector3 = dir * (0.05 / -dir.y)
	while p.y > 0.0:
		var g: Vector2 = Ground3D.px_of(p)
		if solid(g):
			return Vector2(g.x, g.y - p.y / Ground3D.PX * cos(PITCH))
		p += step
	return Ground3D.px_of(p - step * (p.y / step.y))
