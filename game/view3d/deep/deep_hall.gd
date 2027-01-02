class_name DeepHall
extends RefCounted
## The room of the third dungeon's boss in its own look (DeepPlan.third): fires along its walls, for no lamp hangs there, and the pillars one can bring down, which are
## bundles of the black columns its walls are made of. For the eye alone: nothing here is known to the rules. All numbers here: IMPL, the look.

const LOOKS: int = 4  ## whole, cracked twice, and the heap that is left (BossFight.Pillar.look)
const BUNDLE: Array[Vector3] = [Vector3(0.0, 0.0, 2.56), Vector3(0.29, 0.02, 2.06), Vector3(0.14, 0.26, 2.28), Vector3(-0.15, 0.25, 1.86), Vector3(-0.29, -0.02, 2.22),
	Vector3(-0.14, -0.26, 2.44), Vector3(0.16, -0.25, 2.36)]  ## its columns: where (x, z) and how high (units)
const THICK: float = 0.168
## How high the same are once it is cracked through, and when it lies there.
const BROKEN: Array[float] = [2.56, 1.34, 1.72, 1.16, 2.22, 2.44, 2.02]
const HEAP: Array[float] = [0.52, 0.26, 0.16, 0.34, 0.44, 0.30, 0.22]
## Pieces of them on the floor: from where, how long and which way (x, z), how thick.
const FELL: Array[Array] = [[Vector3(0.36, 0.13, 0.34), Vector2(0.52, 0.30), 0.14], [Vector3(-0.38, 0.12, 0.30), Vector2(-0.30, 0.44), 0.13], [Vector3(0.46, 0.13, -0.18), Vector2(0.56, -0.22), 0.13],
	[Vector3(-0.46, 0.12, -0.10), Vector2(-0.50, 0.06), 0.12], [Vector3(0.02, 0.40, 0.14), Vector2(0.36, 0.16), 0.15]]
const FELL_OFF: Array[int] = [0, 0, 2, 5]  ## so many of those by its look
const STUBS: Array[Vector3] = [Vector3(0.50, 0.20, 0.17), Vector3(0.30, 0.50, 0.11), Vector3(-0.38, 0.44, 0.20), Vector3(-0.53, 0.16, 0.09), Vector3(0.50, -0.24, 0.10)]
const STUB_THICK: float = 0.115
const HIDDEN: float = 0.62  ## the light on a side that looks at another column
const CRACK_OUT: float = 0.012
const CRACK_TINT: Color = Color(0.62, 0.60, 0.62)
const FRESH: float = 1.7  ## the light on what broke: no weather was on it, and where it lies no fire of his can (docs/design/foes.md 8), so one must find it
const FRESH_OWN: float = 0.4  ## and so much is its own
## Where the fires stand: so many tiles along a wall from each of its ends, and how far from it (units).
const ALONG: Dictionary[DeepCut.Facing, int] = {DeepCut.Facing.NORTH: 4, DeepCut.Facing.SOUTH: 4, DeepCut.Facing.WEST: 3, DeepCut.Facing.EAST: 3}
const FROM_WALL: float = 0.34
const ITS_MIDDLE: float = 0.27  ## so far south of its own place the fire bowl stands (pieces.bin)
const MOVES: Array[int] = [0, 1, -1, 2, -2, 3]  ## and where else if a way out is there


## The tiles of room `room` with a fire on them, and the wall of it each stands at.
static func fires(plan: DeepPlan, room: Rect2i) -> Dictionary[Vector2i, DeepCut.Facing]:
	var out: Dictionary[Vector2i, DeepCut.Facing] = {}
	for side: DeepCut.Facing in ALONG:
		var across: bool = DeepCut.across(side)
		var long: int = room.size.x if across else room.size.y
		for end: int in 2:
			for move: int in MOVES:
				var k: int = ALONG[side] + move if end == 0 else long - 1 - ALONG[side] - move
				var c: Vector2i = room.position
				match side:
					DeepCut.Facing.NORTH:
						c += Vector2i(k, 0)
					DeepCut.Facing.SOUTH:
						c += Vector2i(k, room.size.y - 1)
					DeepCut.Facing.WEST:
						c += Vector2i(0, k)
					_:
						c += Vector2i(room.size.x - 1, k)
				if _walled(plan, c, side):
					out[c] = side
					break
	return out


## Whether the wall of `side` goes on past floor `c` to both sides, and no lamp hangs on it.
static func _walled(plan: DeepPlan, c: Vector2i, side: DeepCut.Facing) -> bool:
	if plan.rock(c.x, c.y):
		return false
	var along: Vector2i = DeepCut.along(side)
	for k: int in [-1, 0, 1] as Array[int]:
		var w: Vector2i = c + DeepShape.STEPS[side] + along * k
		if not plan.rock(w.x, w.y) or plan.first_lamps.has(w):
			return false
	return true


## Where the fire on tile (x, y) stands.
static func at(c: Vector2i, side: DeepCut.Facing) -> Vector3:
	var out: Vector3 = DeepCut.OUT[side]
	return Vector3(c.x + 0.5, 0.0, c.y + 0.5 - ITS_MIDDLE) + Vector3(out.x, 0.0, out.z) * (0.5 - FROM_WALL)


## A pillar in look `look`: its stone (surface 0, pillar()'s material) and its cracks (1).
static func pillar(look: int) -> Array[DeepBag]:
	var stone: DeepBag = DeepBag.new()
	var cracks: DeepBag = DeepBag.new()
	for k: int in BUNDLE.size():
		var high: float = BUNDLE[k].z if look < 2 else BROKEN[k] if look == 2 else HEAP[k]
		_column(stone, Vector3(BUNDLE[k].x, 0.0, BUNDLE[k].y), Vector3(0.0, high, 0.0), THICK, k, FRESH if look == 3 else 1.0)
		if look < 3:
			_crack(cracks, BUNDLE[k], high, look)
	for k: int in STUBS.size():
		_column(stone, Vector3(STUBS[k].x, 0.0, STUBS[k].y), Vector3(0.0, STUBS[k].z, 0.0), STUB_THICK, k + 7)
	for k: int in FELL_OFF[look]:
		var from: Vector3 = FELL[k][0]
		var way: Vector2 = FELL[k][1]
		var thick: float = FELL[k][2]
		_column(stone, from, Vector3(way.x, -0.02, way.y), thick, k + 12, FRESH)
	return [stone, cracks]


## A six-sided column from `foot` on, `long` from there. Its sides have the picture of a wall's column number `k` (raw3.png), the end its top's.
static func _column(bag: DeepBag, foot: Vector3, long: Vector3, thick: float, k: int, light: float = 1.0) -> void:
	var up: Vector3 = long.normalized()
	var u: Vector3 = Vector3.RIGHT if absf(up.y) > 0.5 else up.cross(Vector3.UP).normalized()
	var v: Vector3 = u.cross(up)
	var tile: int = (k * 5 + 1) % DeepThird.MEETS.size()
	var wide: float = DeepThird.MEETS[tile]
	var x0: float = tile * DeepMason.TILE + wide * DeepThird.FRONT_WIDE.x
	var x1: float = tile * DeepMason.TILE + wide * (1.0 - DeepThird.FRONT_WIDE.y)
	var tone: float = (0.86 + 0.28 * DeepPlan.hash01(k, 77)) * light
	var far: float = long.length()
	var edge: PackedVector3Array = []
	for i: int in 7:
		edge.append(foot + (u * cos(i * PI / 3.0) + v * sin(i * PI / 3.0)) * thick)
	bag.lift = FRESH_OWN if light > 1.0 else 0.0
	bag.brim = -Vector4.ONE  # rock.gdshader: the upper half of that picture, by UV
	for i: int in 6:
		var n: Vector3 = (u * cos((i + 0.5) * PI / 3.0) + v * sin((i + 0.5) * PI / 3.0)).normalized()
		var t: Color = Color(Color.WHITE * tone * (HIDDEN if absf(up.y) > 0.5 and _shut_in(foot, n, thick) else 1.0), 1.0)
		var steps: PackedFloat32Array = [0.0, minf(0.9, far), far]
		for s: int in 2:
			if steps[s + 1] - steps[s] < 0.01:
				continue
			var a: Vector3 = edge[i] + up * steps[s + 1]
			var b: Vector3 = edge[i + 1] + up * steps[s + 1]
			var c: Vector3 = edge[i + 1] + up * steps[s]
			var d: Vector3 = edge[i] + up * steps[s]
			var top: float = DeepCut.RAW_ROW + DeepThird.FOOT - steps[s + 1] / DeepCut.DOT
			var low: float = DeepCut.RAW_ROW + DeepThird.FOOT - steps[s] / DeepCut.DOT
			bag.quad(a, b, c, d, n, DeepCut.uv(x0, top), DeepCut.uv(x1, top), DeepCut.uv(x1, low), DeepCut.uv(x0, low), _dim(t, a), _dim(t, b), _dim(t, c), _dim(t, d), (b - a).cross(c - a).dot(n) < 0.0)
	bag.brim = Vector4.ZERO
	var cap: Vector2 = DeepThird.CAPS.position + Vector2(k % DeepThird.CAP_LOOKS * 22.0, 0.0)
	for end: int in 1 if absf(up.y) > 0.5 else 2:
		var n: Vector3 = up if end == 0 else -up
		var p: PackedVector3Array = []
		var q: PackedVector2Array = []
		for i: int in 6:
			p.append(edge[i] + up * far * (1 - end))
			q.append(DeepCut.uv(cap.x + (0.5 + 0.5 * cos(i * PI / 3.0)) * DeepThird.CAPS.size.x, cap.y + (0.5 + 0.5 * sin(i * PI / 3.0)) * DeepThird.CAPS.size.y))
		var t: Color = Color(Color.WHITE * tone, 1.0)
		var turned: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) < 0.0
		bag.quad(p[0], p[1], p[2], p[3], n, q[0], q[1], q[2], q[3], t, t, t, t, turned)
		bag.quad(p[0], p[3], p[4], p[5], n, q[0], q[3], q[4], q[5], t, t, t, t, turned)
	bag.lift = 0.0


## Darker toward the floor, as a wall's columns are (DeepThird._dark).
static func _dim(t: Color, p: Vector3) -> Color:
	return Color(t * (0.66 + 0.34 * smoothstep(0.0, 0.9, p.y)), 1.0)


static func _shut_in(foot: Vector3, n: Vector3, thick: float) -> bool:
	for b: Vector3 in BUNDLE:
		var to: Vector3 = Vector3(b.x, 0.0, b.y) - Vector3(foot.x, 0.0, foot.z)
		if to.length() > 0.01 and to.length() < thick * 2.6 and to.normalized().dot(n) > 0.75:
			return true
	return false


## The cracks on the outer sides of column `c` (where, and its height before it broke), `high` now: one drawing goes over the whole bundle.
static func _crack(bag: DeepBag, c: Vector3, high: float, look: int) -> void:
	var of: Rect2 = DeepCut.picture(&"crack_face", DeepVeins.CRACKS + look)
	bag.brim = Vector4.ONE * DeepThird.CRACK_LIGHT
	for i: int in 6:
		var turn: float = (i + 0.5) * PI / 3.0
		var n: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		if _shut_in(Vector3(c.x, 0.0, c.y), n, THICK):
			continue
		var a: Vector3 = Vector3(c.x + cos(i * PI / 3.0) * THICK, 0.0, c.y + sin(i * PI / 3.0) * THICK) + n * CRACK_OUT
		var b: Vector3 = Vector3(c.x + cos((i + 1) * PI / 3.0) * THICK, 0.0, c.y + sin((i + 1) * PI / 3.0) * THICK) + n * CRACK_OUT
		var by_x: bool = absf(n.z) > absf(n.x)
		var ua: float = clampf((a.x if by_x else a.z) + 0.5, 0.0, 1.0) * of.size.x
		var ub: float = clampf((b.x if by_x else b.z) + 0.5, 0.0, 1.0) * of.size.x
		var top: float = minf(high, 2.1)
		var low: float = 0.25
		if top < low + 0.1:
			continue
		var va: float = clampf(1.0 - (top - 0.25) / 1.875, 0.0, 1.0) * of.size.y
		var up: Vector3 = Vector3.UP
		var w: Color = CRACK_TINT
		bag.quad(a + up * top, b + up * top, b + up * low, a + up * low, n, DeepCut.uv(of.position.x + ua, of.position.y + va), DeepCut.uv(of.position.x + ub, of.position.y + va),
			DeepCut.uv(of.position.x + ub, of.end.y), DeepCut.uv(of.position.x + ua, of.end.y), w, w, w, w, ((b - a).cross(b - up - a)).dot(n) < 0.0)
	bag.brim = Vector4.ZERO
