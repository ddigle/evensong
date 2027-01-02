class_name Cave3D
extends Node3D
## R98 (view only): a dungeon's rock standing in the 3D view. The flat game draws the rock as it looks from the camera's angle: its top on its own
## tile, its face over the tile below. So its solid is known, and that very picture (Flat3D's, with its ore and its cracks) is thrown
## back onto it along the camera's look: a wall tile's top lies RISE px farther south than it is drawn and UP px high, its face stands on the
## lower edge of the face tile, where walking stops. What mining changes in the picture is there at once; only the shape is built again.
## R112: a new map's camera looks from lower down and nothing in it is stretched: the rock is as high as its picture (RISE px), which no longer lies
## where the flat game draws it but keeps each px on its place in the rock, and rock to the south hides the last px of the floor before it.
## Only the sides, which the flat game never shows, have a picture of their own (a piece of the tileset's face).
## R100: what CaveView hangs in the faces. A niche is a hole in the face with a solid in it, the cloth a solid before it. A niche fallen in keeps
## its picture, for the cracks are read on it: its stones stand out of the face, each px of them where the flat game has it.

## How many of a face's drawn px stand (the last ones are its shadow on the floor), and how far below its tile's top they begin.
const FACE_AT: int = Config.TILE / 2 + Config.FACE_TOP_PX
const RISE: float = 2.0 * Config.TILE - FACE_AT
## PROVISIONAL (by eye): the rock that is drawn past the map's edge (px).
const PAST: float = 900.0
## A plain piece of the face in each tileset picture.
const STONE: Dictionary[int, Rect2] = {Config.MAP_DUNGEON: Rect2(40, 3, 24, 23), Config.MAP_DUNGEON2: Rect2(40, 4, 24, 22)}
const STONE_PNG: Dictionary[int, String] = {Config.MAP_DUNGEON: TilesetBuilder.DUNGEON1_DIR + "tiles_dungeon1_f01.png",
	Config.MAP_DUNGEON2: TilesetBuilder.DUNGEON2_DIR + "tiles_dungeon2_f01.png"}

## CaveView.FACE_DECOR's pictures as solids (dungeon.*; the cloth's also when torn) and the holes of the first four, in the picture's px.
const IN_FACE: Array[StringName] = [&"face_niche_skull", &"face_niche_skulls", &"face_niche_empty", &"face_niche_shelves", &"face_cloth"]
const TORN: StringName = &"face_cloth_torn"
const HOLES: Array[Rect2i] = [Rect2i(3, 3, 10, 14), Rect2i(3, 3, 10, 14), Rect2i(3, 3, 10, 14), Rect2i(2, 3, 12, 15)]
## The stones of a niche that fell in: where, how fine, and how far out (ground px) the picture's light and dark lie. PROVISIONAL (by eye).
const FALLEN: Rect2i = Rect2i(2, 2, 12, 18)
const FALLEN_STEP: int = 2
const FALLEN_MIDDLE: float = 0.26
const FALLEN_OUT: float = 9.0

const LOOK_PX: float = 1.0  # clear() looks this often

static var _bulges: Dictionary[int, PackedFloat32Array] = {}  # by picture: FALLEN's grid
## How high the rock is (px).
static var up: float:
	get:
		return RISE / MapCam.now.rise

var data: WorldData
var cave: CaveView
var drawn: ShaderMaterial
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

	## A flat convex piece that looks to `out`, its corners in either order.
	func fan(at: PackedVector3Array, src: PackedVector2Array, out: Vector3) -> void:
		var n: Vector3 = Vector3.ZERO
		for i: int in range(1, at.size() - 1):  # some corners may lie on each other
			n += (at[i + 1] - at[0]).cross(at[i] - at[0])  # clockwise seen from outside
		n = n.normalized()
		var turned: bool = n.dot(out) < 0.0
		for i: int in range(1, at.size() - 1):
			for k: int in ([0, i + 1, i] if turned else [0, i, i + 1]) as Array[int]:
				pos.append(at[k])
				nrm.append(-n if turned else n)
				uv.append(src[k])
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


## `p_drawn`: the floor's material (UV in the flat game's px).
func setup(p_cave: CaveView, p_drawn: ShaderMaterial) -> void:
	cave = p_cave
	data = cave.data
	drawn = p_drawn
	_stone = ShaderMaterial.new()
	_stone.shader = View3D.shader("res://view3d/solid.gdshader")
	var png: Texture2D = load(STONE_PNG[Config.look_of(data.map_id)]) as Texture2D
	_stone_size = png.get_size()
	_stone.set_shader_parameter(&"atlas", png)
	var q: int = Config.GROUND_QUADRANT
	for y: int in ceili(float(data.size.y) / q):
		for x: int in ceili(float(data.size.x) / q):
			_stale[Vector2i(x, y)] = true
	cave.edited.connect(_edited)
	cave.faced.connect(_faced)
	_past()
	follow()


func leave() -> void:
	if is_instance_valid(cave) and cave.edited.is_connected(_edited):
		cave.edited.disconnect(_edited)
		cave.faced.disconnect(_faced)
		for s: Sprite2D in cave.faces.values():
			s.visibility_layer = 1


## It is kept while another map is shown: the flat game's pictures are given back, what is dug meanwhile is heard of.
func rest() -> void:
	if not is_instance_valid(cave):
		return
	for s: Sprite2D in cave.faces.values():
		s.visibility_layer = 1


## Shown again: only what was dug meanwhile is built.
func come() -> void:
	for s: Sprite2D in cave.faces.values():
		s.visibility_layer = _layer_of(s)
	follow()


## The layer of what the flat game hangs in a face: a fallen niche's picture is still seen, all else stands there as a solid.
static func _layer_of(s: Sprite2D) -> int:
	return 1 if int(s.region_rect.position.x) / Config.TILE < HOLES.size() and s.region_rect.position.y > 0.0 else Flat3D.NOWHERE


func _edited(c: Vector2i) -> void:
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var k: Vector2i = BuildView.square_of(c + Vector2i(x, y))
			if _parts.has(k):
				_stale[k] = true


func _faced(c: Vector2i) -> void:
	_stale[BuildView.square_of(c + Vector2i(0, -1))] = true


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
	if not _parts.has(k):
		_parts[k] = MeshInstance3D.new()
		add_child(_parts[k])
	for n: Node in _parts[k].get_children():
		n.free()
	var q: int = Config.GROUND_QUADRANT
	for y: int in range(k.y * q, mini(k.y * q + q, data.size.y)):
		for x: int in range(k.x * q, mini(k.x * q + q, data.size.x)):
			if Walls.is_natural(data, Vector2i(x, y)):
				_rock(Vector2i(x, y), _parts[k])
	var m: ArrayMesh = ArrayMesh.new()
	_a.into(m, drawn)
	_b.into(m, _stone)
	_parts[k].mesh = m


func _rock(c: Vector2i, part: Node3D) -> void:
	var t: float = Config.TILE
	var x0: float = c.x * t
	var x1: float = x0 + t
	var y0: float = c.y * t + RISE
	var y1: float = south_of(data, c)
	_top(x0, y0, x1, y1)
	if faced(data, c):
		_face(c + Vector2i(0, 1), Vector2(x0, y1 - RISE), part)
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


## The face on tile `c`, its picture's corner on the flat game's px `at`.
func _face(c: Vector2i, at: Vector2, part: Node3D) -> void:
	var whole: Rect2 = Rect2(0.0, 0.0, Config.TILE, RISE)
	var s: Sprite2D = cave.faces.get(c, null)
	if s == null:
		_piece(at, whole)
		return
	var pick: int = int(s.region_rect.position.x) / Config.TILE
	var fell: bool = s.region_rect.position.y > 0.0
	var niche: bool = pick < HOLES.size()
	s.visibility_layer = _layer_of(s)
	if not niche:
		_piece(at, whole)
	else:
		var hole: Rect2 = Rect2(FALLEN if fell else HOLES[pick])
		_piece(at, Rect2(0.0, 0.0, whole.size.x, hole.position.y))
		_piece(at, Rect2(0.0, hole.end.y, whole.size.x, RISE - hole.end.y))
		_piece(at, Rect2(0.0, hole.position.y, hole.position.x, hole.size.y))
		_piece(at, Rect2(hole.end.x, hole.position.y, whole.size.x - hole.end.x, hole.size.y))
		if fell:
			_stones(at, pick)
			return
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = Solids3D.mesh(TORN if fell else IN_FACE[pick], "dungeon")
	n.set_instance_shader_parameter(&"veils", 0.0)
	n.position = _at(at.x + Config.TILE / 2.0, at.y + RISE, 0.0)
	n.scale = MapCam.now.model()
	part.add_child(n)


## Piece `r` (px from its corner) of the face that is drawn at `at`.
func _piece(at: Vector2, r: Rect2) -> void:
	if not r.has_area():
		return
	var p: PackedVector2Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	_a.quad([_on_face(at, p[0]), _on_face(at, p[1]), _on_face(at, p[2]), _on_face(at, p[3])], Vector3.BACK, [at + p[0], at + p[1], at + p[2], at + p[3]])


## Px `p` of that face in 3D, `out` ground px before it: along the camera's look, so that it is still seen where it is drawn.
static func _on_face(at: Vector2, p: Vector2, out: float = 0.0) -> Vector3:
	return _at(at.x + p.x, at.y + RISE + out, (RISE - p.y + out * MapCam.now.rise / MapCam.now.along) / MapCam.now.rise)


func _stones(at: Vector2, pick: int) -> void:
	var out: PackedFloat32Array = bulges(pick)
	var n: Vector2i = FALLEN.size / FALLEN_STEP
	for y: int in n.y:
		for x: int in n.x:
			var p: Vector2 = Vector2(FALLEN.position + Vector2i(x, y) * FALLEN_STEP)
			var k: int = y * (n.x + 1) + x
			var a: PackedVector2Array = [p, p + Vector2(FALLEN_STEP, 0), p + Vector2(FALLEN_STEP, FALLEN_STEP), p + Vector2(0, FALLEN_STEP)]
			var o: PackedFloat32Array = [out[k], out[k + 1], out[k + n.x + 2], out[k + n.x + 1]]
			for t: Vector3i in [Vector3i(0, 1, 2), Vector3i(0, 2, 3)] as Array[Vector3i]:
				_a.fan([_on_face(at, a[t.x], o[t.x]), _on_face(at, a[t.y], o[t.y]), _on_face(at, a[t.z], o[t.z])],
					[at + a[t.x], at + a[t.y], at + a[t.z]], MapCam.now.turned(Vector3(0.0, sin(MapCam.now.angle), cos(MapCam.now.angle))))  # moved along the camera's look, each still faces it


## How far each corner of FALLEN's grid lies before the face: what is light in the picture is a stone, what is dark the gap between two; its rim is
## in the face.
static func bulges(pick: int) -> PackedFloat32Array:
	if _bulges.has(pick):
		return _bulges[pick]
	var img: Image = LightGen.to_rgba8(CaveView.FACE_DECOR.get_image())
	var n: Vector2i = FALLEN.size / FALLEN_STEP
	var out: PackedFloat32Array = []
	for y: int in n.y + 1:
		for x: int in n.x + 1:
			if x == 0 or y == 0 or x == n.x or y == n.y:
				out.append(0.0)
				continue
			var p: Vector2i = FALLEN.position + Vector2i(x, y) * FALLEN_STEP + Vector2i(pick * Config.TILE, Config.FACE_HEIGHT_PX)
			var light: float = 0.0
			for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)] as Array[Vector2i]:
				light += img.get_pixelv(p + d).get_luminance() / 4.0
			out.append(clampf((light - FALLEN_MIDDLE) * FALLEN_OUT, -1.0, 1.4))
	_bulges[pick] = out
	return out


func _top(x0: float, y0: float, x1: float, y1: float) -> void:
	_a.quad([_at(x0, y0, up), _at(x1, y0, up), _at(x1, y1, up), _at(x0, y1, up)], Vector3.UP,
		[Vector2(x0, y0 - RISE), Vector2(x1, y0 - RISE), Vector2(x1, y1 - RISE), Vector2(x0, y1 - RISE)])


func _side(at: PackedVector3Array, n: Vector3, share: float) -> void:
	var size: Vector2 = _stone_size
	var r: Rect2 = STONE[Config.look_of(data.map_id)].grow(-0.02)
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
	_a.into(m, drawn)
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## Whether rock stands over ground px `g`.
func solid(g: Vector2) -> bool:
	var c: Vector2i = Vector2i(floori(g.x / Config.TILE), floori((g.y - RISE) / Config.TILE))
	return rock(data, c) and g.y < south_of(data, c)


## Whether nothing that throws a shadow in the lamps' light stands between `from` and `to` (view space), the rock and what is built: what is set up there
## hides no lamp in the picture either, or only by a hand's breadth. Only the part of the line that is lower than the rock is looked at.
func clear(from: Vector3, to: Vector3) -> bool:
	var top: float = up * Ground3D.PX
	var low: Vector3 = from if from.y < to.y else to
	var far: Vector3 = to if from.y < to.y else from
	if low.y >= top:
		return true
	var way: Vector3 = (far - low) * (minf((top - low.y) / (far.y - low.y), 1.0) if far.y > low.y else 1.0)
	var g: Vector2 = Ground3D.px_of(low)
	var by: Vector2 = Ground3D.px_of(low + way) - g
	var steps: int = maxi(ceili(by.length() / LOOK_PX), 1)
	by /= steps
	var rise: float = way.y / Ground3D.PX / steps
	var high: float = low.y / Ground3D.PX
	var rock_at: Vector2i = Vector2i.MIN
	var south: float = -INF
	var wall_at: Vector2i = Vector2i.MIN
	var foot: Rect2 = Rect2()
	for i: int in steps:
		g += by
		high += rise
		var x: int = floori(g.x / Config.TILE)
		var c: Vector2i = Vector2i(x, floori((g.y - RISE) / Config.TILE))
		if c != rock_at:  # as solid(), but asked once a tile
			rock_at = c
			south = south_of(data, c) if rock(data, c) else -INF
		if g.y < south:
			return false
		c.y = floori(g.y / Config.TILE)
		if c != wall_at:
			wall_at = c
			var wall: Vector2i = c if Walls3D.topped(data, c) else c + Vector2i.UP  # one stands over the tile below it too
			foot = Walls3D.foot_of(data, wall) if Walls3D.topped(data, wall) else Rect2()
		if high < Walls3D.HEIGHT and foot.has_point(g):
			return false
	return true


## Where in the 3D view the flat game's px `p` lies: on a face, on a top, on the floor; the normal there.
func surface(p: Vector2) -> Array[Vector3]:
	var x: int = floori(p.x / Config.TILE)
	var b: int = floori((p.y - FACE_AT) / Config.TILE)
	for y: int in [b, b - 1]:
		var base: float = (y + 2.0) * Config.TILE
		if faced(data, Vector2i(x, y)) and p.y >= base - RISE and p.y < base:
			return [_at(p.x, base, (base - p.y) / MapCam.now.rise), Vector3.BACK]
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
	var last: Vector2 = Vector2.ZERO
	while p.y > 0.0:
		var g: Vector2 = Ground3D.px_of(p)
		if solid(g):
			if MapCam.now.turns != 0 and last.y < south_of(data, Vector2i(floori(g.x / Config.TILE), floori((g.y - RISE) / Config.TILE))):
				return Vector2(g.x, g.y - RISE)  # on its top, or through a side, which the flat game does not draw: that rock
			return Vector2(g.x, g.y - p.y / Ground3D.PX * MapCam.now.rise)
		last = g
		p += step
	return Ground3D.px_of(p - step * (p.y / step.y))
