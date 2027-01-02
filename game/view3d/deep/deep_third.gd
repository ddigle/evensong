class_name DeepThird
extends RefCounted
## What only the third dungeon's own look has (DeepPlan.third): a cave of black basalt. Its walls stand in six-sided columns, two a tile, where the other two have
## hewn stones; stubs of them step along their foot; its ore grows in red crystals; and over its lava there is light and sparks (the lava itself: DeepGround,
## ground.gdshader). All numbers here: IMPL, the look the art was made for.

## Dots from a tile's left edge to where its two columns meet, by where it lies along the picture of the upright faces (raw3.png: whoever draws that draws by these).
const MEETS: PackedInt32Array = [20, 14, 16, 16, 16, 18, 15, 17, 17, 13, 12, 12, 20, 16, 16, 13, 14, 17, 14, 12, 17, 19, 12, 15]
const FOOT: float = 92.0  ## the row there that stands on the floor
const TURNS: float = 88.0  ## so many dots up a wall that picture, which is no higher, turns and goes down again
## In the picture of the stones (stones3.png): the columns' tops, and the ore as it grows out of a face and as it stands on the rock.
const CAPS: Rect2 = Rect2(400, 1232, 20, 20)
const CAP_LOOKS: int = 6
const CRYSTALS: int = 8
const IN_FACE: Rect2 = Rect2(120, 1264, 28, 28)
const STANDING: Rect2 = Rect2(120, 1232, 28, 30)
const APART: float = 30.0
const METAL_LIGHT: float = 0.22  ## of copper and iron: by red lava alone iron was pink, as the third ore
## Copper and iron lie so together in it: the small ones of DeepCut.LUMPS, and where a few of them and a few of any lie (units).
const LUMPS: PackedInt32Array = [2, 4, 6, 7]
const LUMPS_AT: Array[Vector2] = [Vector2(-0.26, 0.20), Vector2(0.30, -0.24), Vector2(0.24, 0.16), Vector2(-0.20, -0.16), Vector2(0.10, -0.12), Vector2(-0.02, 0.06)]
const OWN_LIGHT: float = 0.30  ## of the ore
const CRACK_LIGHT: float = 0.25  ## of their broken edges: on stone this dark one saw nothing of a wall being mined
const CRACK_PAST: float = 0.07  ## and they lie before the crystals
const GLINT: Color = Color("#ffb0b8")
const LITTER: Color = Color(0.55, 0.57, 0.62)  ## the small stones on the floor
const STUB: Color = Color("#454852")
const EMBERS: Array[Color] = [Color(1.0, 0.42, 0.10), Color(1.0, 0.66, 0.24)]
const LAMP: Color = Color("#ff4a12")
const LAMP_REACH: float = 3.4  ## past its shore
const LAMP_FORCE: float = 1.15
const LAMP_UP: float = 0.7
const FRONT_WIDE: Vector2 = Vector2(0.28, 0.30)  ## of a column's width: what its left side and its right side take
const STANDS_OUT: float = 0.32
const FRONT: float = 0.2  ## so far (units) before the wall's own plane the widest column's front stands (DeepCut.before)
const SIDES: Array[float] = [0.55, 0.42]  ## how dark a column's sides are over the rock behind it
const BACK: float = 0.75
const STEP_DARK: float = 0.8
const CORNER: float = 0.75  ## of a wall's height: what stands in front of its end and is lower throws no dark on it
const STEPS_FROM: float = 0.15  ## units: where the rock steps down by more to other rock, columns stand there too
const STEEP_FROM: float = 0.2  ## units a tile: where its top falls by more, it breaks into the heads of columns (heads)
const FAR_FROM: float = 3.0  ## tiles from a floor: nearer than that every top does. With large even stones on it, as on the floor, it looked like one could walk up there
## Their lattice: four to a tile, by their middles; a head is so wide and so deep (half, units). Their heights go by steps of so many dots, several to a step,
## give or take a few; the slope itself lies so far under them, in the dark.
const HEADS: Array[Vector2] = [Vector2(0.25, 0.125), Vector2(0.25, 0.625), Vector2(0.75, 0.375), Vector2(0.75, 0.875)]
const HEAD_TOP: Rect2 = Rect2(400, 1262, 22, 16)  ## in the stones' picture
const HEAD_LIGHT: Vector2 = Vector2(0.45, 1.2)  ## of one on the floor's level, and of one so high (units) as a wall is: how high they stand was not to be told
const HEAD_HIGH: float = 1.9
const HEAD_SIDES: Array[float] = [0.62, 0.42]
const HEAD: Vector2 = Vector2(1.0 / 3.0, 0.25)
const HEAD_STEP: float = 8.0
const HEAD_UP: float = 5.0
const SUNK: float = 0.3
const SUNK_DARK: float = 0.06
const STEP_LIGHT: float = 0.15  ## of its own a step of the rock down to other rock has, as the tops have: it was a black hole between them


## Lava on (x, y): its sparks, and its light over the middle of the pool.
static func over_lava(lot: DeepLot, plan: DeepPlan, x: int, y: int) -> void:
	var c: Vector2i = Vector2i(x, y)
	if not plan.lava.has(c):
		return
	if plan.pools.has(c):
		lot.lamps.append(DeepLamps.Lamp.new(Vector3(x + 0.5, LAMP_UP, y + 0.5), LAMP, LAMP_REACH + plan.pools[c], LAMP_FORCE))
	for i: int in 3:
		lot.mote(Vector3(x + DeepPlan.hash01(x + i, y + 70), 0.0, y + DeepPlan.hash01(x + i, y + 71)), EMBERS[int(DeepPlan.hash01(x + i, y + 73) * EMBERS.size())], DeepPlan.hash01(x + i * 7, y + 72))


## The face of rock (x, y) to `side` in standing columns, each as high as it likes (as DeepMason.wall, and with its hands); to the north only their heads: nobody
## sees the wall under them. They stand on `feet` (how high at the wall's two ends): the floor, or other rock.
static func columns(m: DeepMason, x: int, y: int, side: DeepCut.Facing, plane: float, s0: int, feet: Vector2) -> void:
	m._stand_at(x, y, side, plane)
	var l: Vector2 = m.cut.edge(x, y, side)
	var seen: bool = side != DeepCut.Facing.NORTH
	var away: bool = not seen or side == DeepCut.Facing.WEST  # from over the rock one looks at the back of their heads: the lower ones, or they are a row of posts
	var step: bool = m.plan.rock(x + DeepShape.STEPS[side].x, y + DeepShape.STEPS[side].y)
	if seen and not step:
		m._behind(l, s0, feet.x)
	var at: int = posmod(s0 + int(plane) * 5 + side * 11, MEETS.size())
	var way: Vector3 = m._way()
	var out: Vector3 = DeepCut.OUT[side]
	for k: int in 2:
		var a: int = 0 if k == 0 else MEETS[at]
		var b: int = MEETS[at] if k == 0 else DeepMason.TILE
		var w: int = b - a
		var more: int = int(DeepPlan.hash01(s0 * 2 + k, int(plane) * 4 + side + 40) * 13.0) - 1  # dots over the rock behind it
		if away or step:
			more /= 3
		var high: float = (roundf(lerpf(l.x, l.y, (a + b) / 2.0 / DeepMason.TILE) / DeepCut.DOT) + more) * DeepCut.DOT
		var low: float = minf(lerpf(feet.x, feet.y, a / float(DeepMason.TILE)), lerpf(feet.x, feet.y, b / float(DeepMason.TILE))) - (0.1 if step else 0.0)
		if high < low + 0.15:
			continue
		var tint: Color = Color.WHITE * (0.84 + 0.30 * DeepPlan.hash01(s0 * 2 + k, int(plane) + 77))
		var front: float = w * STANDS_OUT * DeepCut.DOT
		var p: PackedInt32Array = [a, a + roundi(w * FRONT_WIDE.x), b - roundi(w * FRONT_WIDE.y), b]
		var o: PackedFloat32Array = [0.0, front, front, 0.0]
		var looks: PackedVector3Array = [out * 0.62 - way * 0.78, out, out * 0.62 + way * 0.78]
		for i: int in 3 if seen else 0:
			_face(m, s0, Vector2i(p[i], p[i + 1]), Vector2(o[i], o[i + 1]), Vector2(low, high), looks[i].normalized(), at, tint)
		m.cut.solid.brim = -Vector4.ONE * 2.0 if step else Vector4.ZERO  # rock.gdshader: among the tops, lit as they are
		_cap(m, s0, p, front, high, tint, away, int(DeepPlan.hash01(s0 * 3 + k, int(plane) + side * 9) * CAP_LOOKS))
		m.cut.solid.brim = Vector4.ZERO


## One upright side of a column: from and to along the wall (`p`, dots of its tile), how far out at each, from and to how high.
static func _face(m: DeepMason, s0: int, p: Vector2i, out: Vector2, high: Vector2, normal: Vector3, picture: int, tint: Color) -> void:
	var turn: float = TURNS * DeepCut.DOT
	if high.x < turn - 0.001 and high.y > turn + 0.001:
		_face(m, s0, p, out, Vector2(high.x, turn), normal, picture, tint)
		_face(m, s0, p, out, Vector2(turn, high.y), normal, picture, tint)
		return
	var over: bool = high.x > turn - 0.001
	var s: Vector2 = Vector2(s0, s0) + Vector2(p) * DeepCut.DOT
	var at: PackedVector3Array = [m._on(s.x, high.x, out.x), m._on(s.y, high.x, out.y), m._on(s.y, high.y, out.y), m._on(s.x, high.y, out.x)]
	var t: PackedVector2Array = []
	var c: PackedColorArray = []
	for i: int in 4:
		var left: bool = i == 0 or i == 3
		t.append(DeepCut.uv(picture * DeepMason.TILE + (p.x if left else p.y), DeepCut.RAW_ROW + FOOT - (2.0 * TURNS - at[i].y / DeepCut.DOT if over else at[i].y / DeepCut.DOT)))
		c.append(tint * _dark(m, s.x if left else s.y, at[i].y))
	m.cut.solid.brim = -Vector4.ONE  # rock.gdshader: the upper half of that picture
	m.cut.solid.quad(at[0], at[1], at[2], at[3], normal, t[0], t[1], t[2], t[3], c[0], c[1], c[2], c[3], m._turned)
	m.cut.solid.brim = Vector4.ZERO


## How light a place on the wall is, `s` along it and `up`: darker at its foot and in a corner (DeepMason._dark, but only where what stands in the corner is a wall
## too: beside low rock there was a black column in the light of a torch).
static func _dark(m: DeepMason, s: float, up: float) -> float:
	var f: Vector2i = m._tile + DeepShape.STEPS[m._side]
	if m.plan.rock(f.x, f.y):
		return STEP_DARK
	var k: float = 0.66 + 0.34 * smoothstep(0.0, 0.9, up)
	var way: Vector2i = DeepCut.along(m._side)
	var s0: float = m._tile.x if DeepCut.across(m._side) else m._tile.y
	var own: Vector2 = m.cut.shape.high(m._tile.x, m._tile.y)
	for end: int in 2:
		var n: Vector2i = f + way * (end * 2 - 1)
		if m.plan.rock(n.x, n.y):
			var its: Vector2 = m.cut.shape.high(n.x, n.y)
			if its.x + its.y > (own.x + own.y) * CORNER:
				k *= 0.62 + 0.38 * smoothstep(0.0, 0.75, s0 + 1.0 - s if end == 1 else s - s0)
	return k


## A column's top, and its two sides where it stands over the rock behind it.
static func _cap(m: DeepMason, s0: int, p: PackedInt32Array, front: float, high: float, tint: Color, away: bool, look: int) -> void:
	var back: float = -front * 2.2
	var from: Vector2 = CAPS.position + Vector2(look * 22.0, 0.0)
	var deep: PackedVector2Array = [Vector2.ZERO, Vector2(front, back), Vector2(front, back), Vector2.ZERO]
	var w: float = float(p[3] - p[0])
	for i: int in 3:
		var s: Vector2 = Vector2(s0 + p[i] * DeepCut.DOT, s0 + p[i + 1] * DeepCut.DOT)
		var q: PackedVector3Array = [m._on(s.x, high, deep[i].x), m._on(s.y, high, deep[i + 1].x), m._on(s.y, high, deep[i + 1].y), m._on(s.x, high, deep[i].y)]
		var u: PackedVector2Array = []
		for j: int in 4:
			var corner: int = i if j == 0 or j == 3 else i + 1
			var o: float = deep[corner].x if j < 2 else deep[corner].y
			u.append(DeepCut.uv(from.x + CAPS.size.x * (p[corner] - p[0]) / w, from.y + CAPS.size.y * (front - o) / (front - back)))
		m.cut.solid.quad(q[0], q[1], q[2], q[3], Vector3.UP, u[0], u[1], u[2], u[3], tint, tint, tint, tint, m._turned)
	var rim: float = 12.0 * DeepCut.DOT
	if away:
		var b: Vector2 = Vector2(s0 + p[1] * DeepCut.DOT, s0 + p[2] * DeepCut.DOT)
		m.cut.solid.quad(m._on(b.x, high - rim, back), m._on(b.y, high - rim, back), m._on(b.y, high, back), m._on(b.x, high, back), -DeepCut.OUT[m._side], DeepCut.uv(from.x + 4, from.y + 18),
			DeepCut.uv(from.x + 16, from.y + 18), DeepCut.uv(from.x + 16, from.y + 6), DeepCut.uv(from.x + 4, from.y + 6), tint * BACK, tint * BACK, tint * BACK, tint * BACK, not m._turned)
	for end: int in 2:
		var s: float = s0 + p[1 + end] * DeepCut.DOT
		var e: float = s0 + p[3 * end] * DeepCut.DOT
		var t: Color = tint * (BACK if away else SIDES[end])
		m.cut.solid.quad(m._on(s, high - rim, back), m._on(e, high - rim, 0.0), m._on(e, high, 0.0), m._on(s, high, back), m._way() * (end * 2 - 1), DeepCut.uv(from.x + 2, from.y + 18),
			DeepCut.uv(from.x + 12, from.y + 18), DeepCut.uv(from.x + 12, from.y + 4), DeepCut.uv(from.x + 2, from.y + 4), t, t, t, t, m._turned == (end == 1))


## `far`: how far its corners lie from a floor (DeepShape.far).
static func breaks(tall: Vector4, far: Vector4) -> bool:
	return minf(minf(far.x, far.y), minf(far.z, far.w)) < FAR_FROM or maxf(maxf(tall.x, tall.y), maxf(tall.z, tall.w)) - minf(minf(tall.x, tall.y), minf(tall.z, tall.w)) > STEEP_FROM


static func broken(cut: DeepCut, x: int, y: int, tall: Vector4) -> bool:
	return breaks(tall, Vector4(cut.shape.far(x, y), cut.shape.far(x + 1, y), cut.shape.far(x, y + 1), cut.shape.far(x + 1, y + 1)))


## How far the heads on rock (x, y) may reach past its tile: nowhere the rock ends or steps.
static func _reach(cut: DeepCut, x: int, y: int) -> Rect2:
	var from: Vector2 = Vector2(-1.0, -1.0)
	var to: Vector2 = Vector2(2.0, 2.0)
	for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST, DeepCut.Facing.NORTH, DeepCut.Facing.WEST] as Array[DeepCut.Facing]:
		var next: Vector2i = Vector2i(x, y) + DeepShape.STEPS[side]
		var gap: Vector2 = (cut.edge(x, y, side) - cut.edge(next.x, next.y, ((side + 2) % 4) as DeepCut.Facing)).abs()
		if cut.plan.rock(next.x, next.y) and maxf(gap.x, gap.y) < STEPS_FROM:
			continue
		match side:
			DeepCut.Facing.SOUTH:
				to.y = 1.0
			DeepCut.Facing.EAST:
				to.x = 1.0
			DeepCut.Facing.NORTH:
				from.y = 0.0
			DeepCut.Facing.WEST:
				from.x = 0.0
	return Rect2(from, to - from)


## How high head `k` of rock (x, y) stands.
static func head_up(cut: DeepCut, x: int, y: int, k: int, tall: Vector4) -> float:
	var n: Vector2i = Vector2i((HEADS[k] * DeepShape.NET).floor())
	var own: float = DeepPlan.hash01(x * 2 + k, y * 3 + 17)
	return (roundf((cut.shape.top(tall, x, y, n.x, n.y).y + cut.shape.top(tall, x, y, n.x, n.y + 1).y) * 0.5 / DeepCut.DOT / HEAD_STEP + (own - 0.5) * 0.4) * HEAD_STEP + floorf(fposmod(own * 7.0, 1.0) * (HEAD_UP + 1.0)) - 2.0) * DeepCut.DOT


## The same of the one that is under `at` (units from the tile's corner).
static func up_at(cut: DeepCut, x: int, y: int, tall: Vector4, at: Vector2) -> float:
	var it: int = 0
	for k: int in HEADS.size():
		if ((at - HEADS[k]) / HEAD).length() < ((at - HEADS[it]) / HEAD).length():
			it = k
	return head_up(cut, x, y, it, tall)


## A picture that lies on the rock's top, `of` in the atlas, on those heads instead: on the slope they stand on, it was under some and floated over others.
static func lay_on_heads(cut: DeepCut, x: int, y: int, tall: Vector4, of: Rect2, tint: Color) -> void:
	for k: int in HEADS.size():
		var high: float = head_up(cut, x, y, k, tall) + 0.02
		var at: PackedVector3Array = []
		var u: PackedVector2Array = []
		for i: int in 6:
			var p: Vector2 = (HEADS[k] + _corner(i)).clampf(0.0, 1.0)
			at.append(Vector3(x + p.x, high, y + p.y))
			u.append(DeepCut.uv(of.position.x + p.x * of.size.x, of.position.y + p.y * of.size.y))
		cut.cards.quad(at[1], at[2], at[3], at[0], Vector3.UP, u[1], u[2], u[3], u[0], tint, tint, tint, tint, true)
		cut.cards.quad(at[0], at[3], at[4], at[5], Vector3.UP, u[0], u[3], u[4], u[5], tint, tint, tint, tint, true)


static func _corner(i: int) -> Vector2:
	var a: float = PI + i * PI / 3.0
	return Vector2(cos(a), signf(sin(a)) if i % 3 != 0 else 0.0) * HEAD


## The top of rock (x, y) as the flat heads of columns that step down with it: a picture laid on a slope was squeezed there.
## `lit`: the light painted on the slope, by the points of its net.
static func heads(cut: DeepCut, x: int, y: int, tall: Vector4, lit: PackedColorArray) -> void:
	var reach: Rect2 = _reach(cut, x, y)
	for k: int in HEADS.size():
		var c: Vector2 = HEADS[k]
		var n: Vector2i = Vector2i((c * DeepShape.NET).floor())
		var own: float = DeepPlan.hash01(x * 2 + k, y * 3 + 17)
		var high: float = head_up(cut, x, y, k, tall)
		var tint: Color = Color(lit[n.y * (DeepShape.NET + 1) + n.x] * lerpf(HEAD_LIGHT.x, HEAD_LIGHT.y, clampf(high / HEAD_HIGH, 0.0, 1.0)), 1.0)
		var cap: Vector2 = HEAD_TOP.position + Vector2(int(DeepPlan.hash01(x * 2 + k, y * 3 + 19) * CAP_LOOKS) * 24.0, 0.0)
		var at: PackedVector3Array = []
		var u: PackedVector2Array = []
		for i: int in 6:
			var p: Vector2 = (c + _corner(i)).clamp(reach.position, reach.end)
			at.append(Vector3(x + p.x, high, y + p.y))
			var b: Vector2 = cap + ((p - c) / HEAD * 0.5 + Vector2(0.5, 0.5)) * HEAD_TOP.size
			u.append(DeepCut.uv(b.x, b.y))
		cut.solid.brim = -Vector4.ONE * 2.0  # rock.gdshader: lit as the tops are
		cut.solid.quad(at[1], at[2], at[3], at[0], Vector3.UP, u[1], u[2], u[3], u[0], tint, tint, tint, tint, true)
		cut.solid.quad(at[0], at[3], at[4], at[5], Vector3.UP, u[0], u[3], u[4], u[5], tint, tint, tint, tint, true)
		cut.solid.brim = -Vector4.ONE
		var down: float = HEAD_STEP * 3.0
		var row: float = DeepCut.RAW_ROW + FOOT - 20.0
		for s: Vector3i in [Vector3i(5, 4, 0), Vector3i(4, 3, 10), Vector3i(0, 5, 20), Vector3i(3, 2, 10)] as Array[Vector3i]:  # to the south, its two sides, and the east's other
			var e: Vector3 = at[s.y] - at[s.x]
			if e.length() < DeepCut.DOT:
				continue
			var side: Color = Color(tint * HEAD_SIDES[int(s.z > 0)], 1.0)
			var left: float = int(own * MEETS.size()) * DeepMason.TILE + s.z
			var under: Vector3 = Vector3(0.0, down * DeepCut.DOT, 0.0)
			cut.solid.quad(at[s.x] - under, at[s.y] - under, at[s.y], at[s.x], Vector3(-e.z, 0.0, e.x).normalized(),
				DeepCut.uv(left, row), DeepCut.uv(left + 10, row), DeepCut.uv(left + 10, row - down), DeepCut.uv(left, row - down), side, side, side, side, false)
		cut.solid.brim = Vector4.ZERO


static func _crystal(of: Rect2, a: int, b: int) -> Rect2:
	return Rect2(of.position + Vector2(int(DeepPlan.hash01(a, b) * CRYSTALS) * APART, 0.0), of.size)


## Ore in the face of rock (x, y) to `side`, up to `top`: lumps that burst out of its cracks a few together, and bare stone between. Strung along a line, as in the
## hewn walls, they were a garland somebody had hung there.
static func ore_in_face(cut: DeepCut, x: int, y: int, side: DeepCut.Facing, plane: float, s0: int, top: float) -> void:
	if cut.plan.turned and side == DeepCut.Facing.WEST:
		return  # one looks at that wall's back: what hung there stood out over low rock, before the feet of whoever was beyond it
	var ore: int = cut.plan.ore(x, y)
	var rows: int = maxi(1, floori((top - 0.1) / 0.95))
	var none: int = int(DeepPlan.hash01(x * 3, y * 7 + side) * rows * 2.0) if rows > 1 else -1  # one in two walls has one the less
	var apart: float = (top - 0.8) / maxf(1.0, rows - 1.0)
	for i: int in rows:
		if i == none:
			continue
		var a: int = x * 7 + i
		var b: int = y * 3 + side * 5
		var at: Vector2 = Vector2(s0 + 0.22 + 0.56 * DeepPlan.hash01(a, b), clampf((0.45 + i * apart if rows > 1 else top * 0.5) + apart * 0.9 * (DeepPlan.hash01(a, b + 1) - 0.5), minf(0.4, top * 0.5), maxf(minf(0.4, top * 0.5), top - 0.35)))
		var way: float = -1.0 if DeepPlan.hash01(a, b + 2) < 0.5 else 1.0
		if ore == Walls.ORE_THIRD:
			cut.cards.brim = Vector4.ONE * OWN_LIGHT
			cut.stamp(side, plane, DeepCut.lump(ore, a + 3, b), at.x + 0.22 * way, at.y - 0.24, 0.06, 3, Color(1.1, 1.1, 1.1))
			if DeepPlan.hash01(a, b + 3) < 0.6:
				cut.stamp(side, plane, _crystal(IN_FACE, a + 1, b), at.x - 0.22 * way, at.y + 0.20, 0.08, 2, Color(1.05, 1.05, 1.05))
			cut.stamp(side, plane, _crystal(IN_FACE, a, b), at.x, at.y, 0.10, 2, Color(1.2, 1.2, 1.2))
			cut.cards.brim = Vector4.ZERO
		else:
			cut.cards.brim = Vector4.ONE * METAL_LIGHT
			for k: int in LUMPS_AT.size():
				if k == int(DeepPlan.hash01(a + 2, b + 5) * 5.0):
					continue  # no two alike
				var r: Rect2 = DeepCut.lump(ore, a * 3 + k, b + 6) if k > 2 else DeepCut.LUMPS[LUMPS[int(DeepPlan.hash01(a + k, b + 7) * LUMPS.size())]]
				r.position.x += (ore - Walls.ORE_COPPER) * DeepCut.LUMPS_APART if k <= 2 else 0
				cut.stamp(side, plane, r, at.x + (LUMPS_AT[k].x + 0.14 * (DeepPlan.hash01(a + k, b + 8) - 0.5)) * way, at.y + LUMPS_AT[k].y + 0.14 * (DeepPlan.hash01(a + k, b + 9) - 0.5), 0.05 + 0.012 * k, 3, Color.WHITE)
			cut.cards.brim = Vector4.ZERO
		if DeepPlan.hash01(a, b + 4) < 0.7:
			cut.glints.append([DeepCut.on(side, plane, at.x, at.y + 0.1, FRONT + 0.24), ore, DeepPlan.hash01(x * 11 + i * 3, y + side), DeepPlan.hash01(x * 11 + i * 3 + 1, y + side)])


static func ore_on_top(cut: DeepCut, x: int, y: int, tall: Vector4) -> void:
	var before: bool = false  # a floor beyond it, as one looks: what stands there stands before somebody's feet
	for o: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)] as Array[Vector2i]:
		before = before or not cut.plan.rock(x + o.x, y + o.y)
	cut.cards.brim = Vector4.ONE * OWN_LIGHT
	for k: int in 2:
		cut.card(_crystal(STANDING, x + k * 5, y * 3 + k) if not before and (k == 0 or DeepPlan.hash01(x + 31, y + 7) < 0.35) else DeepCut.lump(Walls.ORE_THIRD, x + 3, y * 5), cut.shape.top(tall, x, y, 1 + k * 2, 1 + int(DeepPlan.hash01(x + k, y + 9) * 3.0)) - Vector3(0.0, 0.08, 0.0), Color(1.2, 1.2, 1.2))
	cut.cards.brim = Vector4.ZERO


## Steps of six-sided stubs along the foot of the walls, where the other dungeons have a footing of worked stones.
static func stubs(f: DeepFloor, x: int, y: int) -> void:
	for k: int in 2:
		var r: float = 0.27 + 0.03 * DeepPlan.hash01(x * 2 + k, y + 3)
		var at: Vector2 = Vector2(x + 0.25 + 0.5 * k, y + 0.16 + 0.16 * DeepPlan.hash01(x * 2 + k, y + 8))
		var up: float = 0.06 + 0.24 * DeepPlan.hash01(x * 2 + k, y + 5)
		var tint: Color = STUB * (0.78 + 0.4 * DeepPlan.hash01(x * 2 + k, y + 7))
		var own: float = DeepPlan.hash01(x * 2 + k, y + 9)
		var p: PackedVector3Array = []
		for i: int in 6:
			var a: float = PI + i * PI / 3.0
			p.append(Vector3(at.x + r * cos(a), up, at.y + r * 0.9 * sin(a)))
		f._four(p[1], p[2], p[3], p[0], Vector3.UP, tint, own)
		f._four(p[0], p[3], p[4], p[5], Vector3.UP, tint, own)
		for s: Vector2i in [Vector2i(5, 4), Vector2i(4, 3), Vector2i(0, 5), Vector2i(3, 2)] as Array[Vector2i]:
			var n: Vector3 = ((p[s.x] + p[s.y]) / 2.0 - Vector3(at.x, up, at.y)).normalized()
			f._four(p[s.x], p[s.y], p[s.y] - Vector3(0, up, 0), p[s.x] - Vector3(0, up, 0), n, tint * (0.80 if n.z > 0.5 else 0.68), own)
