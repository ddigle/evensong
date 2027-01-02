class_name DeepShape
extends RefCounted
## The shape of a wide dungeon's rock (Deep3D): how high each tile of it stands, and how every point of a net of quarter tiles over its tops is moved
## from there, so that broken rock is lumpy and hewn stone is straight. Whoever asks gets the same place for a point, so no two pieces part.

## IMPL (the shapes the art was made for): so many tiles of rock are drawn past the map, and so many dots the relief is wide and deep.
const PAST: int = 15
const RELIEF: int = 96
const NET: int = 4  ## points of the net to a tile
const OPEN_AT: float = 2.6  ## from so many tiles from a floor on the rock swells
const STEPS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]

enum Lies {IN_ROCK, AT_RAW, AT_HEWN, IN_BED}  ## a point of the net: rock all round, a broken edge, a hewn one, bedrock

var plan: DeepPlan
var _w: int  # points of the net across
var _relief: PackedFloat32Array
var _far: PackedByteArray  # for each corner of a tile: steps to the nearest floor (5: that many or more)
var _high: PackedVector2Array  # by tile, PAST + 1 beyond the map: its north and its south edge
var _up: PackedFloat32Array  # how far each point of the net swells (one more each way)
var _way: PackedVector3Array  # how far each point of the net is moved
var _hue: PackedFloat32Array  # and the light painted there


## `relief`: a picture of the lumps, RELIEF dots each way, half is level.
func _init(p_plan: DeepPlan, relief: Image) -> void:
	plan = p_plan
	for y: int in RELIEF:
		for x: int in RELIEF:
			_relief.append((relief.get_pixel(x, y).r - 0.5) * 2.0)
	_w = plan.size.x * NET + 1
	_far.resize((plan.size.x + 1) * (plan.size.y + 1))
	_high.resize((plan.size.x + 2 * PAST + 2) * (plan.size.y + 2 * PAST + 2))
	_way.resize(_w * (plan.size.y * NET + 1))
	_hue.resize(_way.size())
	_up.resize((_w + 1) * (plan.size.y * NET + 2))


## All of it, `rows` of tiles at a time may be asked for (DeepWork shares the work out): first measure(), then swell() for every row, then lay().
func rows() -> Vector2i:
	return Vector2i(-PAST - 1, plan.size.y + PAST + 1)


## How far each corner of a tile lies from the floors.
func measure(area: Rect2i = Rect2i(Vector2i.ZERO, plan.size + Vector2i.ONE)) -> void:
	area = area.intersection(Rect2i(Vector2i.ZERO, plan.size + Vector2i.ONE))
	var w: int = plan.size.x + 1
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var open: bool = false
			for o: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO] as Array[Vector2i]:
				open = open or not plan.rock(x + o.x, y + o.y)
			_far[y * w + x] = 0 if open else 5
	for step: int in range(1, 5):
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				if _far[y * w + x] <= step:
					continue
				for s: Vector2i in STEPS:
					var u: int = x + s.x
					var v: int = y + s.y
					if u >= 0 and v >= 0 and u < w and v <= plan.size.y and _far[v * w + u] == step - 1:
						_far[y * w + x] = step
						break


## How far (steps, 5 at most) corner (x, y) lies from a floor.
func far(x: int, y: int) -> float:
	return 5.0 if x < 0 or y < 0 or x > plan.size.x or y > plan.size.y else float(_far[y * (plan.size.x + 1) + x])


## How far the tops of the tiles in `area` swell, lumps and all: before lay() for them.
func swell(area: Rect2i) -> void:
	area = area.intersection(Rect2i(Vector2i.ZERO, plan.size + Vector2i.ONE))
	for v: int in range(area.position.y, area.end.y):
		for u: int in range(area.position.x, area.end.x):
			var f: Vector4 = Vector4(far(u, v), far(u + 1, v), far(u, v + 1), far(u + 1, v + 1))
			var level: bool = maxf(maxf(f.x, f.y), maxf(f.z, f.w)) <= OPEN_AT
			for j: int in NET if v < plan.size.y else 2:  # one point past the last tile, for the light
				for i: int in NET if u < plan.size.x else 2:
					var x: int = u * NET + i
					var z: int = v * NET + j
					var deep: float = 0.0 if level else lerpf(lerpf(f.x, f.y, i / float(NET)), lerpf(f.z, f.w, i / float(NET)), j / float(NET))
					_up[z * (_w + 1) + x] = _lump(x, z) * 0.17 + (_hill(x, z, deep) if deep > OPEN_AT else 0.0)


## Heights and moves of the tiles in `area`, from the plan as it is now. `net`: not the heights alone.
func lay(area: Rect2i, net: bool = true) -> void:
	area = area.intersection(Rect2i(-Vector2i.ONE * (PAST + 1), plan.size + Vector2i.ONE * (2 * PAST + 2)))
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			_high[(y + PAST + 1) * (plan.size.x + 2 * PAST + 2) + x + PAST + 1] = plan.high(x, y)
	if not net:
		return
	var m: Rect2i = area.intersection(Rect2i(Vector2i.ZERO, plan.size))
	for v: int in range(m.position.y, m.end.y):
		for u: int in range(m.position.x, m.end.x):
			var inner: Lies = lies(u * NET + 1, v * NET + 1)
			for j: int in NET:
				for i: int in NET:
					_move(u * NET + i, v * NET + j, inner if i > 0 and j > 0 else lies(u * NET + i, v * NET + j))
	if m.end.x == plan.size.x:
		for z: int in range(m.position.y * NET, m.end.y * NET):
			_move(_w - 1, z, lies(_w - 1, z))
	if m.end.y == plan.size.y:
		for x: int in range(m.position.x * NET, m.end.x * NET + 1):
			_move(x, plan.size.y * NET, lies(x, plan.size.y * NET))


func _move(x: int, z: int, where: Lies) -> void:
	var p: Vector3 = Vector3.ZERO
	var hue: float = 1.0
	match where:
		Lies.IN_ROCK:
			var k: int = z * (_w + 1) + x
			p.y = _up[k]
			hue = clampf(1.0 + (_up[k + 1] - p.y) * 1.5 + (_up[k + _w + 1] - p.y) * 1.9, 0.6, 1.3)
		Lies.AT_RAW:
			p = push(x, 0, z) * 0.6 + _back(x, z) * (0.05 + 0.17 * DeepPlan.hash01(x + 5, z + 71)) + Vector3(0, clampf(_lump(x, z) - 0.35, -1.0, 0.2) * 0.14, 0)
		Lies.IN_BED:
			p.y = _lump(x, z) * (0.08 if x > 0 and z > 0 and x < plan.size.x * NET and z < plan.size.y * NET else 0.0)
	_way[z * _w + x] = p
	_hue[z * _w + x] = hue


## How high rock (x, y) is at its north and its south edge.
func high(x: int, y: int) -> Vector2:
	var u: int = x + PAST + 1
	var v: int = y + PAST + 1
	var w: int = plan.size.x + 2 * PAST + 2
	return plan.high(x, y) if u < 0 or v < 0 or u >= w or v >= plan.size.y + 2 * PAST + 2 else _high[v * w + u]


## And at its corners (DeepPlan.tops).
func tops(x: int, y: int) -> Vector4:
	if x < -1 or y < -1 or x > plan.size.x + DeepPlan.MOST or y > plan.size.y + DeepPlan.MOST:  # so far past the edge a floor within it is still felt
		var own: Vector2 = high(x, y)
		return Vector4(own.x, own.x, own.y, own.y)
	return plan.tops(x, y, high)


## What lies round point (x, z) of the net.
func lies(x: int, z: int) -> Lies:
	var x0: int = floori((x - 1) / float(NET))
	var x1: int = floori(x / float(NET))
	var z0: int = floori((z - 1) / float(NET))
	var z1: int = floori(z / float(NET))
	var out: int = Lies.IN_ROCK  # what counts most has the highest number
	var ore: bool = false
	for v: int in range(z0, z1 + 1):
		for u: int in range(x0, x1 + 1):
			if not plan.rock(u, v):
				out = maxi(out, Lies.AT_RAW if plan.dug(u, v) else Lies.AT_HEWN)
			elif plan.ore(u, v) > 0 and (x0 == x1) != (z0 == z1):
				ore = true
			elif out == Lies.IN_ROCK and plan.kind(u, v) == DeepPlan.Kind.BED:
				out = Lies.IN_BED
	return Lies.AT_RAW if out == Lies.AT_HEWN and ore else out as Lies


func _lump(x: int, z: int) -> float:
	return _relief[posmod(z, RELIEF) * RELIEF + posmod(x, RELIEF)]


## Deep in the rock (`deep` steps from a floor) it swells: there it hides nobody.
func _hill(x: int, z: int, deep: float) -> float:
	var a: int = floori(x / 9.0)
	var b: int = floori(z / 9.0)
	var s: float = smoothstep(0.0, 1.0, x / 9.0 - a)
	var t: float = smoothstep(0.0, 1.0, z / 9.0 - b)
	var k: float = lerpf(lerpf(DeepPlan.hash01(a, b + 900), DeepPlan.hash01(a + 1, b + 900), s), lerpf(DeepPlan.hash01(a, b + 901), DeepPlan.hash01(a + 1, b + 901), s), t)
	return clampf((deep - OPEN_AT) / 2.4, 0.0, 1.0) * clampf(k - 0.42, 0.0, 1.0) * 1.05


## The push of a point, `v` of the steps up a face.
static func push(x: int, v: int, z: int) -> Vector3:
	return Vector3(DeepPlan.hash01(x * 3 + v * 7, z * 5 + 11) - 0.5, DeepPlan.hash01(x * 5 + v, z * 3 + 47) - 0.5, DeepPlan.hash01(x + v * 3, z * 7 + 83) - 0.5) * 0.15


## From the floors beside a point into the rock: a broken edge leans back, never out over the way.
func _back(x: int, z: int) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	for o: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO] as Array[Vector2i]:
		if not plan.rock(floori((x * 2 + o.x * 2 + 1) / 8.0), floori((z * 2 + o.y * 2 + 1) / 8.0)):
			out -= Vector3(o.x + 0.5, 0, o.y + 0.5)
	return out.normalized() if out.length() > 0.1 else out


## Point (i, j) of the net on the top of rock (x, y), whose corners are `tall` high (tops).
func top(tall: Vector4, x: int, y: int, i: int, j: int) -> Vector3:
	var a: float = i / float(NET)
	return Vector3(x + a, lerpf(lerpf(tall.x, tall.y, a), lerpf(tall.z, tall.w, a), j / float(NET)), y + j / float(NET)) + _way[(y * NET + j) * _w + x * NET + i]


func hue(x: int, y: int, i: int, j: int) -> float:
	return _hue[(y * NET + j) * _w + x * NET + i]
