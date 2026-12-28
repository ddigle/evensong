class_name DeepStairs
extends RefCounted
## The way up out of a wide dungeon (Deep3D): the arch in the rock over the stairs' tiles, the passage in it, its steps, and the panes of the day behind it
## and of the light that falls down over the steps.

## IMPL (the shapes the art was made for), in dots or units.
const ARCH_UP: float = 44.0
const SPRING: float = 36.5  ## the arch begins to bend here
const ROUND: Vector2 = Vector2(32.0, 27.5)
const DEEP: float = 1.2
const STEPS: int = 5
const RISE: float = 6.0
const TREAD: float = 0.375
const FIRST_TREAD: float = 0.7  ## how far before the rock the first step begins
const NARROWER: float = 1.5  ## each step at each end (dots)


static func lay(cut: DeepCut) -> void:
	var s: Rect2i = cut.plan.stairs
	if not s.has_area():
		return
	var x0: float = s.position.x
	var x1: float = s.end.x
	var z: float = s.position.y
	cut.solid.lift = 0.0
	cut.stamp(DeepCut.Facing.SOUTH, z, DeepCut.picture(&"arch", 0), (x0 + x1) / 2.0, ARCH_UP * DeepCut.DOT, DeepCut.DOT, 4, Color.WHITE)
	_passage(cut.solid, x0, x1, z)
	for k: int in STEPS:
		_step(cut.solid, k, x0, x1, z)
	cut.solid.lift = 0.0


static func _passage(bag: DeepBag, x0: float, x1: float, z: float) -> void:
	var mid: float = (x0 + x1) / 2.0
	var line: PackedVector2Array = [Vector2(x0, SPRING * DeepCut.DOT)]
	for i: int in range(1, 9):
		line.append(Vector2(mid - cos(PI * i / 8.0) * ROUND.x * DeepCut.DOT, (SPRING + sin(PI * i / 8.0) * ROUND.y) * DeepCut.DOT))
	line.append(Vector2(x1, 0))
	var from: Vector2 = Vector2(x0, 0)
	var run: float = 0.0
	var dark: Color = Color(0.55, 0.55, 0.55)
	for q: Vector2 in line:
		var n: Vector2 = (q - from).orthogonal()
		n = n if n.dot(Vector2(mid, 0.8) - from) > 0.0 else -n
		var l: float = minf((q - from).length() * 32.0, 40.0)
		var row: float = DeepCut.RAW_ROW + run
		bag.quad(Vector3(from.x, from.y, z), Vector3(q.x, q.y, z), Vector3(q.x, q.y, z - DEEP), Vector3(from.x, from.y, z - DEEP), Vector3(n.x, n.y, 0.35 * n.length()).normalized(),
			DeepCut.uv(100, row), DeepCut.uv(100, row + l), DeepCut.uv(138, row + l), DeepCut.uv(138, row), dark, dark, Color.WHITE, Color.WHITE, false)
		run = fmod(run + l, 50.0)
		from = q


## Light lies on the treads, the risers stay dark; each step is a little narrower than the one before.
static func _step(bag: DeepBag, k: int, x0: float, x1: float, z: float) -> void:
	var r: Rect2 = DeepCut.picture(&"step", k)
	var a: float = x0 + k * NARROWER * DeepCut.DOT
	var b: float = x1 - k * NARROWER * DeepCut.DOT
	var front: float = z + FIRST_TREAD - k * TREAD
	var back: float = front - TREAD if k < STEPS - 1 else z - DEEP + 0.01
	var low: float = k * RISE * DeepCut.DOT
	var top: float = low + RISE * DeepCut.DOT
	var x: float = r.position.x
	var y: float = r.position.y
	var lit: Color = Color(1.12, 1.0, 0.80) * (0.95 + 0.10 * k)
	var dark: Color = Color(0.50, 0.42, 0.40)
	bag.lift = 0.05 + 0.13 * k
	bag.quad(Vector3(a, top, front), Vector3(b, top, front), Vector3(b, top, back), Vector3(a, top, back), Vector3.UP, DeepCut.uv(x, y + 12), DeepCut.uv(x + 64, y + 12),
		DeepCut.uv(x + 64, y), DeepCut.uv(x, y), lit, lit, lit, lit, false)
	bag.lift = 0.0
	bag.quad(Vector3(a, low, front), Vector3(b, low, front), Vector3(b, top, front), Vector3(a, top, front), Vector3.BACK, DeepCut.uv(x, y + 19), DeepCut.uv(x + 64, y + 19),
		DeepCut.uv(x + 64, y + 12), DeepCut.uv(x, y + 12), dark, dark, dark, dark, false)
	for end: int in 2:
		var s: float = a if end == 0 else b
		bag.quad(Vector3(s, low, front), Vector3(s, top, front), Vector3(s, top, back), Vector3(s, low, back), Vector3.LEFT if end == 0 else Vector3.RIGHT, DeepCut.uv(x, y + 19),
			DeepCut.uv(x, y + 12), DeepCut.uv(x + 12, y + 12), DeepCut.uv(x + 12, y + 19), dark, dark, dark, dark, end == 0)


## The day at the passage's end.
static func day(stairs: Rect2i) -> ArrayMesh:
	var a: float = stairs.position.x
	var b: float = stairs.end.x
	var z: float = stairs.position.y - DEEP + 0.02
	return _pane(Vector3(a, 2.1, z), Vector3(b, 2.1, z), Vector3(b, 0.6, z), Vector3(a, 0.6, z))


## The light over the steps.
static func shaft(stairs: Rect2i) -> ArrayMesh:
	var a: float = stairs.position.x
	var b: float = stairs.end.x
	var z: float = stairs.position.y
	return _pane(Vector3(a + 0.12, 1.75, z - 0.9), Vector3(b - 0.12, 1.75, z - 0.9), Vector3(b + 0.5, 0.05, z + 2.4), Vector3(a - 0.5, 0.05, z + 2.4))


static func _pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> ArrayMesh:
	var bag: DeepBag = DeepBag.new()
	bag.pane(a, b, c, d, Color.WHITE, Vector2.ZERO)
	return bag.mesh()
