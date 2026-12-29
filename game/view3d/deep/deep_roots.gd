class_name DeepRoots
extends RefCounted
## The roots of the second wide dungeon (DeepThings): bent rods that follow whatever stone lies there. All numbers: IMPL (the shapes the art was made for),
## units.

const BARK: Rect2 = Rect2(0.16992, 0.0021, 0.03125, 0.13417)  ## of things.png
const SIDES: int = 5
const FOOTING: float = DeepThings.FOOTING

var plan: DeepPlan
var lot: DeepLot


func _init(p_plan: DeepPlan, p_lot: DeepLot) -> void:
	plan = p_plan
	lot = p_lot


static func _wild(x: int, y: int, n: int) -> float:
	return DeepPlan.hash01(x * 3 + n * 13, y * 5 + n * 7)


## The height of the ground at a place: the rock's top, the footing or the floor.
func _ground(x: float, z: float) -> float:
	var c: Vector2i = Vector2i(floori(x), floori(z))
	if plan.rock(c.x, c.y):
		var h: Vector2 = plan.high(c.x, c.y)
		return lerpf(h.x, h.y, z - c.y)
	return FOOTING if plan.kind(c.x, c.y) == DeepPlan.Kind.FOOT and z - c.y < DeepWalls.FOOTING else 0.0


## `n` of them, from the rock's top over the edge, down the face and out over the strip; thinner ones leave the first on the way.
func down_the_wall(x: int, y: int, n: int) -> void:
	for i: int in n:
		var thick: float = 0.075 + 0.075 * _wild(x, y, i) if i == 0 else 0.04 + 0.04 * _wild(x, y, i)
		var line: PackedVector3Array = _line_down(x, y, i, thick)
		var short: bool = i > 0 and _wild(x, y, i + 33) < 0.5  # some only hang
		_rod(line.slice(0, line.size() - (4 if plan.high(x, y - 1).y > 1.0 else 3)) if short else line, thick, 0.12 if short else 0.3)
		if i == 0:
			_children(x, y, line, thick)


func _line_down(x: int, y: int, i: int, thick: float) -> PackedVector3Array:
	var px: float = x + 0.2 + 0.6 * _wild(x, y, i + 20)
	var back: float = 0.5 + 0.7 * _wild(x, y, i + 40)
	var aside: float = 0.6 * (_wild(x, y, i + 50) - 0.5)
	var top: float = plan.high(x, y - 1).y
	var out: PackedVector3Array = []
	for j: int in 3:
		var f: float = 1.0 - j / 2.5
		var at: Vector2 = Vector2(clampf(px + aside * f, x + 0.02, x + 0.98), y - back * f)
		out.append(Vector3(at.x, _ground(at.x, at.y) + thick * (-0.6 if j == 0 else 0.35), at.y))
	out.append(Vector3(px, top + thick * 0.1, y + thick * 0.35))
	var down: int = 5 if top > 1.0 else 3
	var sway: float = 0.10 + 0.10 * _wild(x, y, i + 30)
	var beat: float = 2.0 + 4.5 * _wild(x, y, i + 31)
	var turn: float = TAU * _wild(x, y, i + 32)
	for j: int in down:
		var f: float = (j + 1.0) / down
		out.append(Vector3(clampf(px + sway * (sin(f * beat + turn) - sin(turn)), x - 0.05, x + 1.05), lerpf(top, FOOTING + thick * 0.5, f), y + thick * 0.6 + 0.02 + 0.03 * f))
	var foot: float = out[-1].x
	var end: float = clampf(foot + 0.7 * (_wild(x, y, i + 60) - 0.5), x + 0.05, x + 0.95)
	out.append(Vector3(lerpf(foot, end, 0.5), FOOTING + thick * 0.3, y + 0.30))
	out.append(Vector3(end, FOOTING - 0.02, y + 0.52))
	return out


func _children(x: int, y: int, line: PackedVector3Array, thick: float) -> void:
	for q: int in 2:
		if _wild(x, y, q + 75) < 0.4:
			continue
		var a: Vector3 = line[4 + q]
		var way: float = -1.0 if q == 0 else 1.0
		var to: float = clampf(a.x + way * (0.25 + 0.2 * _wild(x, y, q + 70)), x + 0.02, x + 0.98)
		_rod([a, Vector3(lerpf(a.x, to, 0.5), a.y * 0.72, a.z + 0.02), Vector3(to, a.y * 0.38, a.z), Vector3(to + way * 0.03, FOOTING + 0.01, y + 0.16),
			Vector3(to + way * 0.05, FOOTING - 0.02, y + 0.40)], thick * 0.5, 0.3)


## Low runners along the foot of a side wall: people walk here.
func along_side(x: int, y: int) -> void:
	for s: int in [-1, 1] as Array[int]:
		if not plan.rock(x + s, y) or _wild(x, y, 7 + s) > 0.4:
			continue
		var wall: float = x + 0.5 + s * 0.5
		var h: Vector2 = plan.high(x + s, y)
		var top: float = minf(h.x, h.y)
		_rod([Vector3(wall + s * 0.25, top - 0.05, y + 0.2), Vector3(wall + s * 0.02, top + 0.03, y + 0.24), Vector3(wall - s * 0.05, top * 0.6, y + 0.32),
			Vector3(wall - s * 0.06, 0.14, y + 0.45), Vector3(wall - s * 0.12, 0.04, y + 0.6), Vector3(wall - s * (0.25 + 0.2 * _wild(x, y, 9)), 0.0, y + 0.88)], 0.075, 0.3)


## Some that come out of the nearest wall and run into the room, each its own way and forked, over the floor of tile (x, y): so low that people walk over them.
## By where the walls were when the dungeon was made; without that wall they are gone.
func creep(s: DeepSpots.Spot, x: int, y: int) -> void:
	var wall: Vector2i = Vector2i.ZERO
	for far: int in range(1, DeepSpots.FROM_WALL.y + 2):
		for to: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:  # nobody sees the face of one to the south
			if wall == Vector2i.ZERO and not plan.made(x + to.x * far, y + to.y * far):
				wall = to * far
	if wall == Vector2i.ZERO or not plan.rock(x + wall.x, y + wall.y):
		return
	var out: Vector2 = -Vector2(wall).normalized()
	var foot: Vector2 = Vector2(x + 0.5, y + 0.5) + Vector2(wall) + out * 0.56
	var n: int = 2 + int(2.99 * _wild(x, y, 200))
	for i: int in n:
		var side: float = i - (n - 1) * 0.5
		_run(foot + out.orthogonal() * (side * 0.5 + 0.3 * (_wild(x, y, i + 210) - 0.5)), out.angle() + side * 0.55 + 0.5 * (_wild(x, y, i + 205) - 0.5),
			s.reach * (1.5 + 1.3 * _wild(x, y, i + 215)), 0.06 + 0.05 * _wild(x, y, i + 220), _wild(x, y, i + 225), 2, true)


## One over the floor from `at` toward angle `way`, `long` units, `forks` times forked; `luck` bends it. `wall`: it comes down the rock first.
func _run(at: Vector2, way: float, long: float, thick: float, luck: float, forks: int, wall: bool) -> void:
	var line: PackedVector3Array = []
	if wall:
		line.append(Vector3(at.x - 0.1 * cos(way), _made_ground(at) + 0.30 + 0.25 * luck, at.y - 0.1 * sin(way)))
	for j: int in 8:
		var f: float = j / 7.0
		line.append(Vector3(at.x, _made_ground(at) + thick * (0.45 if j < 7 else -0.5) + 0.02 * sin(f * 11.0 + luck * 9.0), at.y))
		var turn: float = way + 0.75 * (sin(f * (3.0 + 3.0 * luck) + luck * TAU) - sin(luck * TAU))
		if forks > 0 and j == 5 - forks:
			_run(at, turn + (0.6 + 0.4 * luck) * (1.0 if fposmod(luck * 7.0, 1.0) < 0.5 else -1.0), long * (0.65 - 0.3 * luck), thick * 0.62, fposmod(luck * 5.3 + 0.37, 1.0), forks - 1, false)
		at += Vector2.from_angle(turn) * long / 7.0 * Vector2(1.0, 0.8)
		if not plan.made(floori(at.x), floori(at.y)):
			break
	if line.size() > 3:
		_rod(line, thick, 0.25)


## _ground() of a floor as it was made.
func _made_ground(p: Vector2) -> float:
	return 0.0 if plan.made_open(floori(p.x), floori(p.y)) or p.y - floorf(p.y) >= DeepWalls.FOOTING else FOOTING


## On the rock itself: a thick one that breaks out along the rim of sick ground and dives again. Never two in a row, or the rim looks like a ladder.
func over(x: int, y: int) -> void:
	var north: bool = plan.sick(x, y - 1)
	if not north and not plan.sick(x, y + 1) and not plan.sick(x - 1, y) and not plan.sick(x + 1, y) or _wild(x, y, 100) > 0.45 or _wild(x, y - 1, 100) <= 0.45:
		return
	var middle: float = y + (0.35 if north else 0.5)
	var tilt: float = 1.1 * (_wild(x, y, 103) - 0.5)
	var from: float = 0.03 + 0.3 * _wild(x, y, 105)
	var long: float = 0.97 - from - 0.25 * _wild(x, y, 106)
	var line: PackedVector3Array = []
	for j: int in 7:
		var f: float = j / 6.0
		var at: Vector2 = Vector2(x + from + long * f, clampf(middle + tilt * (f - 0.5) + 0.13 * sin(f * (5.0 + 4.0 * _wild(x, y, 107)) + x * 1.7 + y * 2.3), y + 0.03, y + 0.97))
		line.append(Vector3(at.x, _ground(at.x, at.y) + (-0.10 if j == 0 or j == 6 else 0.02 + 0.03 * sin(f * 9.0 + y)), at.y))
	_rod(line, 0.07 + 0.05 * _wild(x, y, 102), 0.6)
	if _wild(x, y, 104) < 0.35:
		lot.put(&"pods2", Vector3(x + 0.5, _ground(x + 0.5, y + 0.62) - 0.04, y + 0.62), false, 0.85)


## A bent round rod along `rough` with every corner cut once, `thick` at its beginning and `thin` times that at its end.
func _rod(rough: PackedVector3Array, thick: float, thin: float) -> void:
	var p: PackedVector3Array = [rough[0]]
	for i: int in range(1, rough.size() - 1):
		p.append(rough[i].lerp(rough[i - 1], 0.27))
		p.append(rough[i].lerp(rough[i + 1], 0.27))
	p.append(rough[-1])
	var run: float = 0.0
	var before: PackedVector3Array = []
	var before_out: PackedVector3Array = []
	for i: int in p.size():
		var way: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var s: Vector3 = way.cross(Vector3(0.3, 0.2, 1.0)).normalized()
		var b: Vector3 = s.cross(way)
		var r: float = thick * lerpf(1.0, thin, float(i) / (p.size() - 1)) * (1.0 + 0.18 * sin(i * 2.3 + p[0].x * 5.0))
		var here: PackedVector3Array = []
		var out: PackedVector3Array = []
		for k: int in SIDES + 1:
			var d: Vector3 = s * cos(TAU * k / SIDES) + b * sin(TAU * k / SIDES)
			out.append(d)
			here.append(p[i] + d * r)
		if i > 0:
			var long: float = p[i].distance_to(p[i - 1]) / 2.0
			_ring(before, before_out, here, out, pingpong(run, 1.0), pingpong(run + long, 1.0))
			run += long
		before = here
		before_out = out


func _ring(a: PackedVector3Array, na: PackedVector3Array, b: PackedVector3Array, nb: PackedVector3Array, v0: float, v1: float) -> void:
	var bag: DeepBag = lot.things
	var tint: Color = Color(0.5, 0.5, 0.5)
	for k: int in SIDES:
		var u0: Vector2 = BARK.position + BARK.size * Vector2(float(k) / SIDES, v0)
		var u1: Vector2 = BARK.position + BARK.size * Vector2(float(k + 1) / SIDES, v0)
		var w1: Vector2 = BARK.position + BARK.size * Vector2(float(k + 1) / SIDES, v1)
		var w0: Vector2 = BARK.position + BARK.size * Vector2(float(k) / SIDES, v1)
		bag.corner(a[k], na[k], u0, Vector2.ZERO, tint)
		bag.corner(a[k + 1], na[k + 1], u1, Vector2.ZERO, tint)
		bag.corner(b[k + 1], nb[k + 1], w1, Vector2.ZERO, tint)
		bag.corner(a[k], na[k], u0, Vector2.ZERO, tint)
		bag.corner(b[k + 1], nb[k + 1], w1, Vector2.ZERO, tint)
		bag.corner(b[k], nb[k], w0, Vector2.ZERO, tint)
