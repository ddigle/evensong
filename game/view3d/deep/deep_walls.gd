class_name DeepWalls
extends RefCounted
## The rock of a wide dungeon tile by tile (Deep3D): its top, its broken sides, the dark along its foot and the stones that fell there. Hewn walls are
## DeepMason's, ore is DeepVeins'.

## IMPL (the shapes the art was made for): the picture of the tops goes round every so many tiles, a broken face is 96 dots high, and so high (units) and
## deep is the footing (DeepFloor) the dark lies on.
const ROUND: int = 24
const FACE_ROWS: float = 96.0
const RAW_STEP: float = 0.3125
const BRIM: float = 0.5  ## PROVISIONAL (by eye): so far (units) down from its upper edge a broken face shows stone and no wide joint (rock.gdshader)
const DARK_ON_FOOTING: float = 0.186
const FOOTING: float = 0.62
## The turned camera, over rock so many units high, does not see so many tiles of the floor beyond, straight away from its side (the slope of its look, along
## the diagonal); and PROVISIONAL (by eye) so far past that goes the dark there.
const BEYOND_HID: float = 1.225
const BEYOND: float = 0.5
## The arch over the stairs: the wall behind it begins over it (dots).
const ARCH_ROWS: float = 70.0

var cut: DeepCut
var plan: DeepPlan
var shape: DeepShape
var mason: DeepMason
var veins: DeepVeins


func _init(p_cut: DeepCut) -> void:
	cut = p_cut
	plan = cut.plan
	shape = cut.shape
	mason = DeepMason.new(cut)
	veins = DeepVeins.new(cut)


func tile(x: int, y: int) -> void:
	if plan.rock(x, y):
		_rock(x, y)
	else:
		_fallen(x, y)


func _rock(x: int, y: int) -> void:
	var tall: Vector4 = shape.tops(x, y)
	_top(x, y, tall)
	cut.solid.lift = 0.02
	if not plan.inside(x, y):
		return
	for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST, DeepCut.Facing.NORTH, DeepCut.Facing.WEST] as Array[DeepCut.Facing]:
		_side(x, y, side, tall)
	if plan.ore(x, y) > 0:
		veins.on_top(x, y, tall)


func _top(x: int, y: int, tall: Vector4) -> void:
	var out: bool = not plan.inside(x, y)
	var n: int = 1 if out else DeepShape.NET
	var q: int = DeepShape.NET / n
	var far: Vector4 = Vector4(shape.far(x, y), shape.far(x + 1, y), shape.far(x, y + 1), shape.far(x + 1, y + 1))
	var from: Vector2 = Vector2(posmod(x, ROUND), posmod(y, ROUND)) * 32.0
	var tint: Color = Color(0.62, 0.6, 0.62) if plan.kind(x, y) == DeepPlan.Kind.BED else Color.WHITE
	var at: PackedVector3Array = []
	var lit: PackedColorArray = []
	for j: int in n + 1:
		for i: int in n + 1:
			var fr: float = lerpf(lerpf(far.x, far.y, i / float(n)), lerpf(far.z, far.w, i / float(n)), j / float(n))
			at.append(Vector3(x + i, tall[j * 2 + i], y + j) if out else shape.top(tall, x, y, i * q, j * q))
			lit.append(tint * (1.0 - 0.10 * clampf(fr, 0.0, 4.0)) * (1.0 if out else shape.hue(x, y, i * q, j * q)) * (1.35 if fr < 0.01 else 1.0))
	if plan.third and not out and DeepThird.broken(cut, x, y, tall):
		cut.solid.lift = 0.115 - 0.013 * clampf((far.x + far.y + far.z + far.w) * 0.25, 0.0, 4.0)
		DeepThird.heads(cut, x, y, tall, lit)
		for k: int in at.size():  # what is left of the slope closes the rock under them
			at[k].y -= DeepThird.SUNK
			lit[k] = Color(lit[k] * DeepThird.SUNK_DARK, 1.0)
	var up: Vector3 = Vector3(tall.x + tall.z - tall.y - tall.w, 2.0, tall.x + tall.y - tall.z - tall.w).normalized()  # the slope's own way, for the light
	cut.solid.lift = 0.115 - 0.013 * clampf((far.x + far.y + far.z + far.w) * 0.25, 0.0, 4.0)
	var w: float = 32.0 / n
	for j: int in n:
		for i: int in n:
			var a: int = j * (n + 1) + i
			var d: int = a + n + 1
			var hx: float = (at[a + 1].y + at[d + 1].y - at[a].y - at[d].y) * 2.0
			var hz: float = (at[d + 1].y + at[d].y - at[a].y - at[a + 1].y) * 2.0
			if maxf(absf(hx), absf(hz)) > 1.0 and not out:
				_steep(Vector2(x, y), from, at, lit, PackedInt32Array([a, a + 1, d + 1, d]), hx, hz)
				continue
			var v0: float = maxf(from.y + j * w, 0.5)  # half a dot inside, or the next picture shines through at each round
			var v1: float = minf(from.y + (j + 1) * w, DeepCut.RAW_ROW - 0.5)
			var u0: float = from.x + i * w
			cut.solid.quad(at[a], at[a + 1], at[d + 1], at[d], up, DeepCut.uv(u0, v0), DeepCut.uv(u0 + w, v0), DeepCut.uv(u0 + w, v1), DeepCut.uv(u0, v1),
				lit[a], lit[a + 1], lit[d + 1], lit[d], true)


## Too steep for a picture laid on from above: across the slope it goes by the ground, up the slope by the height.
func _steep(corner: Vector2, from: Vector2, at: PackedVector3Array, lit: PackedColorArray, k: PackedInt32Array, hx: float, hz: float) -> void:
	var u: PackedVector2Array = []
	for i: int in k:
		var along: float = (at[i].z - corner.y) * 32.0 + from.y if absf(hx) > absf(hz) else (at[i].x - corner.x) * 32.0 + from.x
		u.append(DeepCut.uv(clampf(along, 0.5, DeepCut.RAW_ROW - 0.5), 560.0 + at[i].y * 32.0 * 1.12))
	cut.solid.quad(at[k[0]], at[k[1]], at[k[2]], at[k[3]], Vector3(-hx, 1.0, -hz).normalized(), u[0], u[1], u[2], u[3], lit[k[0]], lit[k[1]], lit[k[2]], lit[k[3]], true)


func _side(x: int, y: int, side: DeepCut.Facing, tall: Vector4) -> void:
	var u: int = x + DeepShape.STEPS[side].x
	var v: int = y + DeepShape.STEPS[side].y
	var plane: float = DeepCut.plane_of(x, y, side)
	var s0: int = x if DeepCut.across(side) else y
	var bed: bool = plan.kind(x, y) == DeepPlan.Kind.BED
	if plan.rock(u, v):
		if plan.inside(u, v):
			_over_the_next(x, y, Vector2i(u, v), side, tall, plane, bed)
		return
	if side == DeepCut.Facing.NORTH:
		_back(plane, s0, minf(tall.x, tall.y))
		if plan.third:
			DeepThird.columns(mason, x, y, side, plane, s0, Vector2.ZERO)
		elif cut.hewn(x, y, side):
			mason.far_edge(x, y, plane)
	elif cut.hewn(x, y, side) or plan.third:
		var low: float = ARCH_ROWS * DeepCut.DOT if side == DeepCut.Facing.SOUTH and cut.over_stairs(x, y) else 0.0
		if plan.third:
			DeepThird.columns(mason, x, y, side, plane, s0, Vector2.ONE * low)
		else:
			mason.wall(x, y, side, plane, s0, low)
	else:
		_broken(x, y, side, tall, plane, s0, bed)
	if side != DeepCut.Facing.NORTH and not cut.hewn(x, y, side):
		if plan.ore(x, y) > 0 and not (plan.turned and side == DeepCut.Facing.WEST):  # nobody sees that face, but what stood out of it over its edge
			veins.in_face(x, y, side, plane, s0, minf(tall.z, tall.w) if side == DeepCut.Facing.SOUTH else minf(tall.y, tall.w) if side == DeepCut.Facing.EAST else minf(tall.x, tall.z))
	if plan.third and plan.turned and side in [DeepCut.Facing.NORTH, DeepCut.Facing.WEST]:
		_dark_beyond(side, plane, s0, minf(tall.x, tall.y if side == DeepCut.Facing.NORTH else tall.z))
	elif side != DeepCut.Facing.NORTH:
		_dark(u, v, side, plane, s0)


func _broken(x: int, y: int, side: DeepCut.Facing, tall: Vector4, plane: float, s0: int, bed: bool) -> void:
	for k: int in DeepShape.NET:
		_raw(side, plane, s0, k, DeepCut.on(side, plane, s0 + k / 4.0, 0.0, 0.0), DeepCut.on(side, plane, s0 + (k + 1) / 4.0, 0.0, 0.0),
			_upper(x, y, side, tall, k), _upper(x, y, side, tall, k + 1), bed, 1.0)


## Rock against rock: only where this one stands higher.
func _over_the_next(x: int, y: int, next: Vector2i, side: DeepCut.Facing, tall: Vector4, plane: float, bed: bool) -> void:
	var back: DeepCut.Facing = ((side + 2) % 4) as DeepCut.Facing
	var mine: Vector2 = cut.edge(x, y, side)
	var its: Vector2 = cut.edge(next.x, next.y, back)
	if mine.x <= its.x + 0.01 and mine.y <= its.y + 0.01:
		return
	var other: Vector4 = shape.tops(next.x, next.y)
	var lift: float = cut.solid.lift
	if plan.third:
		cut.solid.lift = DeepThird.STEP_LIGHT
	for k: int in DeepShape.NET:
		var a0: Vector3 = _upper(x, y, side, tall, k)
		var a1: Vector3 = _upper(x, y, side, tall, k + 1)
		var b0: Vector3 = _upper(next.x, next.y, back, other, k)
		var b1: Vector3 = _upper(next.x, next.y, back, other, k + 1)
		if a0.y > b0.y + 0.01 or a1.y > b1.y + 0.01:
			_raw(side, plane, x if DeepCut.across(side) else y, k, b0, b1, a0, a1, bed, 0.8)
	if plan.third and maxf(mine.x - its.x, mine.y - its.y) > DeepThird.STEPS_FROM:
		DeepThird.columns(mason, x, y, side, plane, x if DeepCut.across(side) else y, its)
	cut.solid.lift = lift


## Never seen: it closes the rock for the lantern's shadow.
func _back(plane: float, s0: int, high: float) -> void:
	var c: Color = Color(0.5, 0.5, 0.5)
	var side: DeepCut.Facing = DeepCut.Facing.NORTH
	cut.solid.quad(DeepCut.on(side, plane, s0, 0.0, 0.0), DeepCut.on(side, plane, s0 + 1, 0.0, 0.0), DeepCut.on(side, plane, s0 + 1, high, 0.0), DeepCut.on(side, plane, s0, high, 0.0),
		DeepCut.OUT[side], DeepCut.uv(0, 860), DeepCut.uv(32, 860), DeepCut.uv(32, 850), DeepCut.uv(0, 850), c, c, c, c, false)


## Point `k` of a face's upper edge.
func _upper(x: int, y: int, side: DeepCut.Facing, tall: Vector4, k: int) -> Vector3:
	match side:
		DeepCut.Facing.SOUTH:
			return shape.top(tall, x, y, k, DeepShape.NET)
		DeepCut.Facing.NORTH:
			return shape.top(tall, x, y, k, 0)
		DeepCut.Facing.EAST:
			return shape.top(tall, x, y, DeepShape.NET, k)
	return shape.top(tall, x, y, 0, k)


## In how many steps the broken rock goes from `low` to `high`: each column by itself. By the higher of a strip's two, the strips to either side of a column broke it at
## other points, and between those the void showed in slits.
static func steps_of(low: Vector3, high: Vector3) -> int:
	return maxi(1, roundi((high.y - low.y) / RAW_STEP))


## Broken rock between two lower and two upper points, in steps of ten dots, every point pushed a little. Where one column has fewer steps, its last point serves the rest.
func _raw(side: DeepCut.Facing, plane: float, s0: int, k: int, l0: Vector3, l1: Vector3, h0: Vector3, h1: Vector3, bed: bool, shade: float) -> void:
	var row: float = (DeepCut.BED_ROW if bed else DeepCut.RAW_ROW) + FACE_ROWS
	var u: float = posmod((s0 * 4 + k) * 8 + int(DeepPlan.hash01(int(plane) + 9, side * 17) * 95) * 8, int(DeepCut.SIZE.x))
	var na: int = steps_of(l0, h0)
	var nb: int = steps_of(l1, h1)
	var pa: Vector3 = l0
	var pb: Vector3 = l1
	var va: float = l0.y
	var vb: float = l1.y
	for i: int in range(1, maxi(na, nb) + 1):
		var qa: Vector3 = l0.lerp(h0, minf(i / float(na), 1.0))
		var qb: Vector3 = l1.lerp(h1, minf(i / float(nb), 1.0))
		var ta: float = qa.y
		var tb: float = qb.y
		if i < na:
			qa += _bulge(side, s0 * 4 + k, i, plane)
		if i < nb:
			qb += _bulge(side, s0 * 4 + k + 1, i, plane)
		if ta > va + 0.002 or tb > vb + 0.002:
			var out: Vector3 = DeepCut.OUT[side]
			var m: Vector3 = (pb - pa).cross(qa - pa)
			if qa == pa:
				m = (pb - pa).cross(qb - pa)
			m = m.normalized() if m.length() > 0.0001 else out
			if m.dot(out) < 0.0:
				m = -m
			cut.solid.brim = Vector4(_brim(h0.y - va), _brim(h1.y - vb), _brim(h1.y - tb), _brim(h0.y - ta))
			cut.solid.quad(pa, pb, qb, qa, (out + m * 0.45).normalized(), DeepCut.uv(u, row - _fold(va * 32.0)), DeepCut.uv(u + 8, row - _fold(vb * 32.0)),
				DeepCut.uv(u + 8, row - _fold(tb * 32.0)), DeepCut.uv(u, row - _fold(ta * 32.0)), _low(va, shade), _low(vb, shade), _low(tb, shade), _low(ta, shade),
				DeepCut.turned(side))
		pa = qa
		pb = qb
		va = ta
		vb = tb
	cut.solid.brim = Vector4.ZERO


## Darker toward the floor.
static func _low(up: float, shade: float) -> Color:
	return Color.WHITE * (shade * (0.62 + 0.38 * smoothstep(0.0, 0.8, up)))


## 1 at the upper edge of a broken face, 0 from BRIM under it on.
static func _brim(under: float) -> float:
	return clampf(1.0 - under / BRIM, 0.0, 1.0)


## Over the picture's height it comes back down.
static func _fold(rows: float) -> float:
	return FACE_ROWS - absf(FACE_ROWS - rows) if rows > FACE_ROWS else rows


func _bulge(side: DeepCut.Facing, s4: int, i: int, plane: float) -> Vector3:
	if plan.third:
		return Vector3.ZERO  # it breaks into columns
	var x: int = s4 if DeepCut.across(side) else int(plane) * 4
	var z: int = int(plane) * 4 if DeepCut.across(side) else s4
	if shape.lies(x, z) != DeepShape.Lies.AT_RAW and posmod(s4, 4) == 0:
		return Vector3.ZERO  # beside hewn stones it is flush
	return DeepShape.push(x, i, z) * 0.7


## The dark along the foot of a wall, on floor (u, v): on the footing, or on the open floor.
func _dark(u: int, v: int, side: DeepCut.Facing, plane: float, s0: int) -> void:
	var c: Color = Color.WHITE
	if side == DeepCut.Facing.SOUTH:
		cut.dim.quad(Vector3(s0, DARK_ON_FOOTING, plane), Vector3(s0 + 1, DARK_ON_FOOTING, plane), Vector3(s0 + 1, DARK_ON_FOOTING, plane + 0.6),
			Vector3(s0, DARK_ON_FOOTING, plane + 0.6), Vector3.UP, Vector2(0, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 0), c, c, c, c, true)
		return
	var w: float = 0.42 if side == DeepCut.Facing.EAST else -0.42
	var from: float = FOOTING if plan.kind(u, v) == DeepPlan.Kind.FOOT else 0.0
	cut.dim.quad(Vector3(plane, 0.014, s0 + from), Vector3(plane + w, 0.014, s0 + from), Vector3(plane + w, 0.014, s0 + 1), Vector3(plane, 0.014, s0 + 1), Vector3.UP,
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 0), Vector2(0, 0), c, c, c, c, true)


## The same beyond rock one looks over, which hides the floor right behind it: as far again as that. Low rock there went over into the floor, and one could not tell
## where it began.
func _dark_beyond(side: DeepCut.Facing, plane: float, s0: int, high: float) -> void:
	var c: Color = Color.WHITE
	var hid: float = high * BEYOND_HID
	if hid > 1.0 - BEYOND:
		return
	var far: float = plane - hid - BEYOND
	var n: Vector2 = Vector2(-hid / BEYOND, 0.0)  # all dark as far as it is hidden
	var at: PackedVector3Array = [Vector3(s0, 0.014, plane), Vector3(s0 + 1, 0.014, plane), Vector3(s0 + 1, 0.014, far), Vector3(s0, 0.014, far)]
	if side == DeepCut.Facing.WEST:
		at = [Vector3(plane, 0.014, s0), Vector3(plane, 0.014, s0 + 1), Vector3(far, 0.014, s0 + 1), Vector3(far, 0.014, s0)]
	cut.dim.quad(at[0], at[1], at[2], at[3], Vector3.UP, n, n, Vector2(1, 0), Vector2(1, 0), c, c, c, c, true)


## Fallen stones on floor (x, y): on the strip under a face, and grit right at a side wall. Dug floor stays bare: there they would look like something to
## pick up.
func _fallen(x: int, y: int) -> void:
	var s: Rect2i = plan.stairs
	if plan.dug(x, y) or plan.lava.has(Vector2i(x, y)) or s.has_area() and y == s.position.y and x >= s.position.x - 1 and x <= s.end.x:
		return
	if plan.kind(x, y) == DeepPlan.Kind.FOOT:
		var lamp: bool = plan.lamp_over(x, y - 1)
		for k: int in 2:
			if DeepPlan.hash01(x + k * 9, y + 61) > (0.5 if plan.ore(x, y - 1) > 0 else 0.16):
				continue
			var i: int = int(DeepPlan.hash01(x + k, y + 67) * 10) if not lamp else 7 + int(DeepPlan.hash01(x, y) * 4)
			var at: float = x + (0.1 + 0.8 * DeepPlan.hash01(x + k * 3, y + 5))
			if lamp:
				at = x + (0.12 if k == 0 else 0.88)
			cut.card(DeepCut.RUBBLE[i], Vector3(at, 0.16 if not plan.third else 0.02, y + 0.16 + 0.3 * DeepPlan.hash01(x, y + k)), Color(0.86, 0.86, 0.86))
	for side: int in [DeepCut.Facing.EAST, DeepCut.Facing.WEST] as Array[int]:
		if plan.rock(x + DeepShape.STEPS[side].x, y) and DeepPlan.hash01(x + side, y + 91) < 0.35:
			cut.card(DeepCut.RUBBLE[8 + int(DeepPlan.hash01(x + side, y + 3) * 3)],
				Vector3(x + (0.82 if side == DeepCut.Facing.EAST else 0.18), 0.0, y + 0.3 + 0.6 * DeepPlan.hash01(x, y + side)), Color(0.8, 0.8, 0.8))
