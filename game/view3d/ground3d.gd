class_name Ground3D
extends RefCounted
## R96 (view only): where a point of the flat game lies in the 3D view, and back. The game's screen is an oblique look at a ground seen from
## asin(0.62) above, so world px (x, y) are the ground's (x, y / A) at 16 px a unit; the old maps' camera looks from that angle and with A = 0.62 a px
## keeps its size. A map may lie deeper than that (MapCam.depth): with A = 1 a tile is as deep as it is wide, and looks lower than wide.
## The start village has real heights (its banks, the pond's bed: Solids3D's bake); they fade out past its edge. The rules know nothing of them.

## The depth of the map that is drawn now (MapCam.use). Where a flat point lies goes by this, here and in the shaders (`ground_depth`). What is to
## look upright, in shape or in its place in the picture, goes by the camera's angle instead (MapCam.now), and what lies within a baked model by
## MapCam.OLD.sine (art/hd2d: they are made for that depth). Without a picture ask MapCam.of.
static var A: float:
	get:
		return MapCam.now.depth
const PX: float = 1.0 / 16.0
## PROVISIONAL (by eye): how far past the village's edge its heights run out (px).
const FADE_PX: float = 128.0

var origin: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2.ZERO
var _hm: PackedFloat32Array = PackedFloat32Array()
var _w: int = 0
var _h: int = 0
var _step: float = 4.0
var top: float = 0.0
## What lies over the water for a while and is walked on (Ice3D), by map tile: how much of it is there (0..1).
var frozen: Dictionary[Vector2i, float] = {}
## The ice's height, how far past its tile it reaches, and over how many px more the way goes down from it to the bank. PROVISIONAL (by eye).
const ICE_TOP: float = -0.09
const ICE_PAST: float = DustView.BANK_PX
const ICE_RAMP: float = 9.0
## The planks over the water that are walked on (the pond's jetty, Solids3D): their boxes in world px, how high they lie, and how far before them the
## way goes up to them.
var decks: Array[Rect2] = []
const DECK_TOP: float = 0.15
const DECK_RAMP: float = 5.0


## The heights of the village whose corner lies on world px `at` (without this call the ground is flat).
func set_heights(hm: PackedFloat32Array, w: int, h: int, step: float, village: Vector2, at: Vector2) -> void:
	_hm = hm
	_w = w
	_h = h
	_step = step
	size = village
	origin = at
	for v: float in hm:
		top = maxf(top, v * PX)


## The ground's heights (px) as a picture for a shader, from `origin` to the other corner of `size`; null: it is flat.
func heights() -> Image:
	return Image.create_from_data(_w, _h, false, Image.FORMAT_RF, _hm.to_byte_array()) if _w > 0 else null


## Height (units) at world px `p`: of the ground, or of the ice or the planks over it.
func height(p: Vector2) -> float:
	for r: Rect2 in decks:
		var off: float = p.distance_to(p.clamp(r.position, r.end))
		if off < DECK_RAMP:
			var low: float = _over_water(p)
			return maxf(low, lerpf(DECK_TOP, low, smoothstep(0.0, DECK_RAMP, off)))
	return _over_water(p)


func _over_water(p: Vector2) -> float:
	var low: float = bed(p)
	if frozen.is_empty() or low >= ICE_TOP:
		return low
	var c: Vector2i = Vector2i((p / Config.TILE).floor())
	var over: float = 0.0
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var there: float = frozen.get(c + Vector2i(x, y), 0.0)
			if there > over:
				var from: Vector2 = Vector2((c + Vector2i(x, y)) * Config.TILE)
				var off: float = p.distance_to(p.clamp(from, from + Vector2(Config.TILE, Config.TILE)))
				over = maxf(over, there * (1.0 - smoothstep(ICE_PAST, ICE_PAST + ICE_RAMP, off)))
	return lerpf(low, ICE_TOP, over)


## Height (units) of the ground itself at world px `p`.
func bed(p: Vector2) -> float:
	if _w == 0:
		return 0.0
	var q: Vector2 = p - origin
	var inside: Vector2 = q.clamp(Vector2.ZERO, size)
	var off: float = q.distance_to(inside)
	if off >= FADE_PX:
		return 0.0
	var x: float = clampf(inside.x / _step, 0.0, _w - 1.001)
	var y: float = clampf(inside.y / _step, 0.0, _h - 1.001)
	var i: int = int(x)
	var j: int = int(y)
	var o: int = j * _w + i
	var v: float = lerpf(lerpf(_hm[o], _hm[o + 1], x - i), lerpf(_hm[o + _w], _hm[o + _w + 1], x - i), y - j) * PX
	return v * (1.0 - smoothstep(0.0, FADE_PX, off)) if off > 0.0 else v


## World px -> the 3D view, `up` px over the ground.
func at(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x * PX, height(p) + up * PX, p.y / A * PX)


## How the ground lies at world px `p`, looked at `px` to each side: x and z along it, as long as one unit is.
func lies(p: Vector2, px: float) -> Basis:
	if _w == 0 or not Rect2(origin, size).grow(FADE_PX).has_point(p):
		return Basis.IDENTITY
	var x: Vector3 = (at(p + Vector2(px, 0.0)) - at(p - Vector2(px, 0.0))).normalized()
	var z: Vector3 = (at(p + Vector2(0.0, px)) - at(p - Vector2(0.0, px))).normalized()
	return Basis(x, z.cross(x).normalized(), z)


## at() for what stands there for good: on the ground itself, whatever lies over it now.
func rest(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x * PX, bed(p) + up * PX, p.y / A * PX)


## MapCam.per_px of the map that is drawn now.
static func per_px() -> float:
	return MapCam.now.per_px()


## A way over the ground (world px) as long as the picture shows it.
static func on_screen(way: Vector2) -> Vector2:
	return Vector2(way.x, way.y / per_px())


## Which way (radians) what flies along `way` over the ground is seen to go: how its picture lies.
static func lies_at(way: Vector2) -> float:
	return on_screen(MapCam.now.in_picture(way)).angle()


## The other way: how far over the ground (world px) a way of so many px in the picture goes; up in it is north. Each one's own camera (PlayerCamera),
## never the rules' (Combat.lifted).
static func over_ground(way: Vector2) -> Vector2:
	return way * Vector2(1.0, per_px())


## The world px over which a point of the 3D view lies.
static func px_of(w: Vector3) -> Vector2:
	return Vector2(w.x / PX, w.z * A / PX)


## The world px where a ray meets the ground (INF: it does not).
func hit(from: Vector3, dir: Vector3) -> Vector2:
	if dir.y >= -0.01:
		return Vector2.INF
	var t: float = (from.y - top) / -dir.y
	var last: float = t
	for k: int in 160:
		var p: Vector3 = from + dir * t
		if p.y <= height(px_of(p)) + 0.0001:
			for m: int in 10:
				var mid: float = (last + t) / 2.0
				p = from + dir * mid
				if p.y <= height(px_of(p)) + 0.0001:
					t = mid
				else:
					last = mid
			return px_of(from + dir * t)
		last = t
		t += 0.12 / -dir.y
	return Vector2.INF


## A piece of the floor: squares of `d` px over `r` (world px), without what `hole` covers; UV in world px. Null: `hole` covers all of it.
func floor_mesh(r: Rect2i, d: int, hole: Rect2i) -> ArrayMesh:
	if hole.has_area() and hole.encloses(r):
		return null
	var w: int = r.size.x / d
	var h: int = r.size.y / d
	var pos: PackedVector3Array = PackedVector3Array()
	var nrm: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var row: int = w + 3
	var hs: PackedFloat32Array = PackedFloat32Array()  # one more all round, for the slopes
	for j: int in range(-1, h + 2):
		for i: int in range(-1, w + 2):
			hs.append(bed(Vector2(r.position + Vector2i(i, j) * d)))
	var run: float = 2.0 * d * PX
	for j: int in h + 1:
		for i: int in w + 1:
			var p: Vector2 = Vector2(r.position + Vector2i(i, j) * d)
			var k: int = (j + 1) * row + i + 1
			pos.append(Vector3(p.x * PX, hs[k], p.y / A * PX))
			uv.append(p)
			nrm.append(Vector3(-(hs[k + 1] - hs[k - 1]) / run, 1.0, -(hs[k + row] - hs[k - row]) / (run / A)).normalized())
	for j: int in h:
		for i: int in w:
			if hole.has_area() and hole.encloses(Rect2i(r.position + Vector2i(i, j) * d, Vector2i(d, d))):
				continue
			var o: int = j * (w + 1) + i
			idx.append_array([o, o + 1, o + w + 2, o, o + w + 2, o + w + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
