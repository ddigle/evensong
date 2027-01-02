class_name DeepVeins
extends RefCounted
## Ore in a wide dungeon's rock (Deep3D): the vein in a broken face, the lumps that stand out of it, where it sparkles, and the cracks of a tile that is
## being mined.

const VEINS: Dictionary[int, StringName] = {Walls.ORE_COPPER: &"copper_vein", Walls.ORE_IRON: &"iron_vein", Walls.ORE_SILVER: &"silver_vein",
	Walls.ORE_THIRD: &"silver_vein"}
const VEIN: float = 30.0
const LUMP_OUT: float = 0.07  ## IMPL: how far (units) the lumps, the vein and the cracks lie before the rock
const VEIN_OUT: float = 0.075
const CRACK_OUT: float = 0.105
const SPARKLES: float = 0.28
## IMPL: lumps on the far edge of rock that has a floor to its north alone, and how many tiles of rock before it may hide that edge: then they
## stand where that rock ends for the eye. The nearest such place, if it is lower by no more than this.
const CREST_LUMPS: int = 3
const CREST_BEFORE: int = 4
const CREST_NEAR: float = 0.08
const CREST_TINT: Color = Color(1.5, 1.5, 1.5)  ## the lamps stand behind them
## With the ground turned rock turns its back on who looks along the floor to its west as well, and as the dungeon was made nothing before it hides that edge: there
## the lumps lie in one heap on it, (how far along it, how far in) in tiles. PROVISIONAL (judges): singly, over the top, they were taken for what one may walk over.
const HEAP: Array[Vector2] = [Vector2(0.16, 0.14), Vector2(0.50, 0.10), Vector2(0.84, 0.14), Vector2(0.33, 0.34), Vector2(0.68, 0.34)]
const HEAP_FRONT: int = 3    ## those from here on lie before the others: not all, nor in every heap
const HEAP_BIG: Array[int] = [0, 1, 3, 5]    ## the big ones of DeepCut.LUMPS: one in the middle of each heap
## PROVISIONAL (by eye), in the third dungeon: so much farther in they lie (tiles), past the columns along the edge, and so much over the heads there (units): with the floor to the
## north of it, and to the west, where more heads stand before them.
const HEADS_IN: float = 0.34
const HEADS_UP: Vector2 = Vector2(0.10, 0.42)
const RIM_HIGH: float = 0.25  ## of the stones along a hewn wall's upper edge (DeepMason)
const CRACKS: int = 3  ## three looks of cracks, three stages each
const CRACK_ROWS: int = 60

var cut: DeepCut


func _init(p_cut: DeepCut) -> void:
	cut = p_cut


## In the face of rock (x, y) to `side`, up to `top`.
func in_face(x: int, y: int, side: DeepCut.Facing, plane: float, s0: int, top: float) -> void:
	var ore: int = cut.plan.ore(x, y)
	if cut.plan.third:
		DeepThird.ore_in_face(cut, x, y, side, plane, s0, top)
		return
	var rows: int = maxi(1, floori((top - 0.1) / 0.7))
	for i: int in rows:
		var up: float = 0.55 + i * (top - 0.7) / maxf(1.0, rows - 0.4) if rows > 1 else top * 0.55
		cut.stamp(side, plane, DeepCut.pick(VEINS[ore], x * 5 + i, y + side), s0 + 0.5, up, VEIN_OUT, 1, Color(0.8, 0.8, 0.8))
		for k: int in 2:
			var s: float = s0 + 0.34 + 0.30 * k + 0.1 * DeepPlan.hash01(x + i * 3 + k, y + side)
			var v: float = up + (DeepPlan.hash01(x + k, y * 3 + i) - 0.5) * 0.45
			var r: Rect2 = DeepCut.lump(ore, x * 7 + i + k * 3, y + side * 5)
			if side == DeepCut.Facing.SOUTH:
				cut.stamp(side, plane, r, s, v, LUMP_OUT, 4, Color.WHITE)
			else:
				cut.card(r, Vector3(plane + DeepCut.OUT[side].x * (cut.before() + 0.05), v - r.size.y * DeepCut.DOT * 0.5, s), Color(0.8, 0.8, 0.8))
			if DeepPlan.hash01(x + i, y + k + side) < SPARKLES:
				cut.glints.append([DeepCut.on(side, plane, s, v + 0.05, cut.before() + 0.22), ore, DeepPlan.hash01(x * 11 + i * 3 + k, y + side), DeepPlan.hash01(x * 11 + i * 3 + k + 1, y + side)])


## The vein that comes up from a face on to the top. Rock whose only floor lies to its north turns its top away from the camera: there the lumps stand on the
## edge one sees, or nobody would know of the ore.
func on_top(x: int, y: int, tall: Vector4) -> void:
	var plan: DeepPlan = cut.plan
	if plan.rock(x - 1, y) and plan.rock(x + 1, y) and plan.rock(x, y - 1) and plan.rock(x, y + 1):
		return
	var ore: int = plan.ore(x, y)
	var r: Rect2 = DeepCut.pick(VEINS[ore], x + 3, y)
	var heads: bool = plan.third and DeepThird.broken(cut, x, y, tall)
	var p: PackedVector3Array = []
	for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)] as Array[Vector2i]:
		p.append(Vector3(x + q.x, cut.shape.top(tall, x, y, q.x * DeepShape.NET, q.y * DeepShape.NET).y + 0.05, y + q.y))
	var a: Vector2 = r.position
	var c: Color = Color(0.75, 0.75, 0.75)
	if heads:
		DeepThird.lay_on_heads(cut, x, y, tall, Rect2(a, Vector2(VEIN, VEIN)), c)
	else:
		cut.cards.quad(p[0], p[1], p[2], p[3], Vector3.UP, DeepCut.uv(a.x, a.y), DeepCut.uv(a.x + VEIN, a.y), DeepCut.uv(a.x + VEIN, a.y + VEIN), DeepCut.uv(a.x, a.y + VEIN), c, c, c, c, true)
	if plan.turned and turns_its_back(plan, x, y):
		_heap(x, y, ore, tall, heads)
		return
	if on_crest(plan, x, y):
		_on_crest(x, y, ore)
		return
	if ore == Walls.ORE_THIRD and plan.third:
		DeepThird.ore_on_top(cut, x, y, tall)
		return
	for k: int in 2:
		var i: int = 1 + int(DeepPlan.hash01(x + 5, y + 3) * 2) + k
		var j: int = 2 + int(DeepPlan.hash01(x + k, y + 9) * 2)
		var at: Vector3 = cut.shape.top(tall, x, y, i, j)
		if heads:
			at.y = DeepThird.up_at(cut, x, y, tall, Vector2(at.x - x, at.z - y))
		cut.card(DeepCut.lump(ore, x + k, y * 3 + k), at + Vector3((DeepPlan.hash01(x, y + k) - 0.5) * 0.2, -0.06, 0), Color.WHITE)


## No floor before it shows one of its faces: to the north or the west of it alone.
static func turns_its_back(plan: DeepPlan, x: int, y: int) -> bool:
	return plan.rock(x, y) and plan.rock(x, y + 1) and plan.rock(x + 1, y) and not (plan.rock(x - 1, y) and plan.rock(x, y - 1))


func _heap(x: int, y: int, ore: int, tall: Vector4, heads: bool) -> void:
	var west: bool = cut.plan.rock(x, y - 1)
	if cut.plan.third:
		cut.cards.brim = Vector4.ONE * (DeepThird.OWN_LIGHT if ore == Walls.ORE_THIRD else DeepThird.METAL_LIGHT)
	for k: int in HEAP.size():
		var chance: float = DeepPlan.hash01(x * 5 + k, y * 3 + 1)
		if k >= HEAP_FRONT and chance < 0.35:
			continue
		var by: Vector2 = HEAP[k] + Vector2(DeepPlan.hash01(x * 3 + k, y) - 0.5, DeepPlan.hash01(x, y * 3 + k) - 0.5) * Vector2(0.16, 0.10)
		if west:
			by = Vector2(by.y, by.x)
		var which: int = HEAP_BIG[int(chance * HEAP_BIG.size())] if k == 1 else int(chance * DeepCut.LUMPS.size())
		var r: Rect2 = DeepCut.LUMPS[which]
		r.position.x += (mini(ore, Walls.ORE_SILVER) - Walls.ORE_COPPER) * DeepCut.LUMPS_APART
		if heads:
			by += Vector2(HEADS_IN, 0.0) if west else Vector2(0.0, HEADS_IN)
		var at: Vector3 = _laid(x, y, tall, by)
		if heads:
			at.y = maxf(at.y, DeepThird.up_at(cut, x, y, tall, by)) + (HEADS_UP.y if west else HEADS_UP.x)
		at.y -= 0.03
		cut.facing(r, at, CREST_TINT)
		if k == 1 or DeepPlan.hash01(x + k, y + k) < SPARKLES:
			cut.glints.append([at + Vector3(0.1, 0.24, 0.1), ore, DeepPlan.hash01(x * 11 + k, y), DeepPlan.hash01(x * 11 + k + 1, y)])
	cut.cards.brim = Vector4.ZERO


## Where the top of rock (x, y) has the point that is `by` from its corner, as it is laid: DeepShape moves its net, and draws a broken edge back.
func _laid(x: int, y: int, tall: Vector4, by: Vector2) -> Vector3:
	var q: Vector2 = by * DeepShape.NET
	var n: Vector2i = Vector2i(q.floor()).clampi(0, DeepShape.NET - 1)
	var p: PackedVector3Array = []
	for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]:
		p.append(cut.shape.top(tall, x, y, n.x + o.x, n.y + o.y))
	return p[0].lerp(p[1], q.x - n.x).lerp(p[2].lerp(p[3], q.x - n.x), q.y - n.y)


static func on_crest(plan: DeepPlan, x: int, y: int) -> bool:
	return plan.rock(x, y) and not plan.rock(x, y - 1) and plan.rock(x, y + 1)


func _on_crest(x: int, y: int, ore: int) -> void:
	for k: int in CREST_LUMPS:
		var at: Vector3 = _crest(x, y, k + 1) + Vector3((DeepPlan.hash01(x, y + k) - 0.5) * 0.15, -0.05, 0.0)
		cut.card(DeepCut.lump(ore, x + k * 3, y * 3 + k), at, CREST_TINT, Vector3.UP)
		if k == 1 or DeepPlan.hash01(x + k, y + k) < SPARKLES:
			cut.glints.append([at + Vector3(0.0, 0.18, 0.1), ore, DeepPlan.hash01(x * 11 + k, y), DeepPlan.hash01(x * 11 + k + 1, y)])


## Where the rock south of the floor before rock (x, y) ends for the eye, at point `i` of the net across: the nearest place that nothing before it hides.
func _crest(x: int, y: int, i: int) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	var most: float = -INF
	for v: int in CREST_BEFORE + 1:
		if not cut.plan.rock(x, y + v) or not cut.plan.inside(x, y + v):
			break
		var tall: Vector4 = cut.shape.tops(x, y + v)
		var rim: float = 0.0 if cut.plan.rock(x, y + v + 1) else RIM_HIGH
		for j: int in range(1, DeepShape.NET + 1):
			var at: Vector3 = cut.shape.top(tall, x, y + v, i, j) + Vector3(0.0, rim if j == DeepShape.NET else 0.0, 0.0)
			var seen: float = at.y - (at.z - y) * DeepLand.SLOPE
			if seen > most + CREST_NEAR:
				most = seen
				out = at
	return out


## Cracks of `stage` (1 to 3) over rock (x, y).
func crack(x: int, y: int, stage: int) -> void:
	var k: int = int(DeepPlan.hash01(x, y + 5) * CRACKS) * CRACKS + clampi(stage, 1, CRACKS) - 1
	var tall: Vector4 = cut.shape.tops(x, y)
	var from: Vector2 = DeepCut.picture(&"crack_top", k).position
	var up: Vector3 = Vector3(0, 0.02, 0)
	var w: Color = Color.WHITE
	if cut.plan.third:
		cut.cards.brim = Vector4.ONE * DeepThird.CRACK_LIGHT
	var heads: bool = cut.plan.third and DeepThird.broken(cut, x, y, tall)
	if heads:
		DeepThird.lay_on_heads(cut, x, y, tall, Rect2(from, Vector2(32.0, 32.0)), w)
	for j: int in DeepShape.NET if not heads else 0:
		for i: int in DeepShape.NET:
			var u: Vector2 = from + Vector2(i, j) * 8.0
			cut.cards.quad(cut.shape.top(tall, x, y, i, j) + up, cut.shape.top(tall, x, y, i + 1, j) + up, cut.shape.top(tall, x, y, i + 1, j + 1) + up,
				cut.shape.top(tall, x, y, i, j + 1) + up, Vector3.UP, DeepCut.uv(u.x, u.y), DeepCut.uv(u.x + 8, u.y), DeepCut.uv(u.x + 8, u.y + 8), DeepCut.uv(u.x, u.y + 8), w, w, w, w, true)
	for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST, DeepCut.Facing.WEST] as Array[DeepCut.Facing]:
		if cut.plan.rock(x + DeepShape.STEPS[side].x, y + DeepShape.STEPS[side].y):
			continue
		var l: Vector2 = cut.edge(x, y, side)
		var face: Rect2 = DeepCut.picture(&"crack_face", k)
		var rows: int = mini(CRACK_ROWS, int(minf(l.x, l.y) / DeepCut.DOT))
		face = Rect2(face.position + Vector2(0, (CRACK_ROWS - rows) / 2), Vector2(face.size.x, rows))
		cut.stamp(side, DeepCut.plane_of(x, y, side), face, (x if side == DeepCut.Facing.SOUTH else y) + 0.5, maxf(minf(l.x, l.y) * 0.5, rows * DeepCut.DOT * 0.5), CRACK_OUT + (DeepThird.CRACK_PAST if cut.plan.third else 0.0), 1, w)
	cut.cards.brim = Vector4.ZERO
