class_name GroundMap
extends RefCounted
## What blocks and how high the ground lies, in the game's village px (16 a cell). The rules are the game's (Movement: a 10x4 px feet box over
## 4 px sub-cells), written again small: this project shares no code with game/.

const FINE: int = 4
const HALF_W: float = 5.0
const FEET_H: float = 4.0
var size: Vector2 = Vector2.ZERO
var a: float = 0.62  # the ground's depth on the game's screen
var _w: int = 0
var _h: int = 0
var _walk: PackedByteArray = PackedByteArray()
var _shot: PackedByteArray = PackedByteArray()
var _hm: PackedFloat32Array = PackedFloat32Array()
var _hm_size: Vector2i = Vector2i.ZERO
var _step: float = 4.0


func _init(sc: Dictionary) -> void:
	size = Vector2(sc["size"][0], sc["size"][1])
	a = sc["A"]
	_w = int(size.x) / FINE
	_h = int(size.y) / FINE
	_walk.resize(_w * _h)
	_shot.resize(_w * _h)
	var fine: Dictionary = sc["fine"]
	for list: String in ["solid", "groups", "water"]:
		for c: Array in sc[list]:
			var mask: int = int(fine.get("%d,%d" % [int(c[0]), int(c[1])], 65535.0))
			put(Vector2i(int(c[0]), int(c[1])), mask, true, list != "water")
	for c: Array in sc["trees"]:
		put(Vector2i(int(c[0]), int(c[1])), 0x0660, true, true)
	for j: int in 3:
		for i: int in 3:
			put(Vector2i(int(sc["altar_cells"][0]) + i, int(sc["altar_cells"][1]) + j), 65535, true, true)
	_hm = FileAccess.get_file_as_bytes("res://data/height.bin").to_float32_array()
	_hm_size = Vector2i(int(sc["hm"][0]), int(sc["hm"][1]))
	_step = sc["step"]


func put(c: Vector2i, mask: int, on: bool, shots: bool = true) -> void:
	for k: int in 16:
		if (mask & (1 << k)) != 0:
			var i: int = (c.y * 4 + k / 4) * _w + c.x * 4 + k % 4
			_walk[i] = 1 if on else 0
			if shots:
				_shot[i] = 1 if on else 0


func can_stand(p: Vector2) -> bool:
	var x0: int = floori((p.x - HALF_W) / FINE)
	var x1: int = ceili((p.x + HALF_W) / FINE) - 1
	var y0: int = floori((p.y - FEET_H) / FINE)
	var y1: int = ceili(p.y / FINE) - 1
	if x0 < 0 or y0 < 0 or x1 >= _w or y1 >= _h:
		return false
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			if _walk[y * _w + x] != 0:
				return false
	return true


func stops(p: Vector2) -> bool:
	var x: int = floori(p.x / FINE)
	var y: int = floori(p.y / FINE)
	return x < 0 or y < 0 or x >= _w or y >= _h or _shot[y * _w + x] != 0


func free_cell(c: Vector2i) -> bool:
	if c.x < 1 or c.y < 1 or c.x >= _w / 4 - 1 or c.y >= _h / 4 - 1:
		return false
	for k: int in 16:
		if _walk[(c.y * 4 + k / 4) * _w + c.x * 4 + k % 4] != 0:
			return false
	return true


## One step; against a slanted wall it goes on along it.
func walk(p: Vector2, dir: Vector2, px: float) -> Vector2:
	if dir == Vector2.ZERO:
		return p
	dir = dir.normalized()
	for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 72.0, -72.0]:
		var q: Vector2 = p + dir.rotated(deg_to_rad(turn)) * px * cos(deg_to_rad(turn))
		if can_stand(q):
			return q
	return p


## Height of the ground (world units) at village px `p`.
func height(p: Vector2) -> float:
	var x: float = clampf(p.x / _step, 0.0, _hm_size.x - 1.001)
	var y: float = clampf(p.y / _step, 0.0, _hm_size.y - 1.001)
	var i: int = int(x)
	var j: int = int(y)
	var o: int = j * _hm_size.x + i
	return lerpf(lerpf(_hm[o], _hm[o + 1], x - i), lerpf(_hm[o + _hm_size.x], _hm[o + _hm_size.x + 1], x - i), y - j) / 16.0


## Village px -> the world, `up` px over the ground (`flat`: over the lowest ground instead).
func world(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x / 16.0, height(p) + up / 16.0, p.y / a / 16.0)


func village(w: Vector3) -> Vector2:
	return Vector2(w.x * 16.0, w.z * a * 16.0)


## Where a ray meets the ground (INF: nowhere near).
func hit(from: Vector3, dir: Vector3) -> Vector2:
	if dir.y >= -0.01:
		return Vector2.INF
	var t: float = (from.y - 3.0) / -dir.y
	var last: float = t
	for k: int in 160:
		var p: Vector3 = from + dir * t
		if p.y <= height(village(p)):
			for m: int in 8:
				var mid: float = (last + t) / 2.0
				p = from + dir * mid
				if p.y <= height(village(p)):
					t = mid
				else:
					last = mid
			return village(from + dir * t)
		last = t
		t += 0.12 / -dir.y
	return Vector2.INF
