class_name DeepVeins
extends RefCounted
## Ore in a wide dungeon's rock (Deep3D): the vein in a broken face, the lumps that stand out of it, where it sparkles, and the cracks of a tile that is
## being mined.

const VEINS: Dictionary[int, StringName] = {Walls.ORE_COPPER: &"copper_vein", Walls.ORE_IRON: &"iron_vein", Walls.ORE_SILVER: &"silver_vein"}
const VEIN: float = 30.0
const LUMP_OUT: float = 0.07  ## IMPL: how far (units) the lumps, the vein and the cracks lie before the rock
const VEIN_OUT: float = 0.075
const CRACK_OUT: float = 0.105
const SPARKLES: float = 0.28
const CRACKS: int = 3  ## three looks of cracks, three stages each
const CRACK_ROWS: int = 60

var cut: DeepCut


func _init(p_cut: DeepCut) -> void:
	cut = p_cut


## In the face of rock (x, y) to `side`, up to `top`.
func in_face(x: int, y: int, side: DeepCut.Facing, plane: float, s0: int, top: float) -> void:
	var ore: int = cut.plan.ore(x, y)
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
				cut.card(r, Vector3(plane + DeepCut.OUT[side].x * 0.05, v - r.size.y * DeepCut.DOT * 0.5, s), Color(0.8, 0.8, 0.8))
			if DeepPlan.hash01(x + i, y + k + side) < SPARKLES:
				cut.glints.append([DeepCut.on(side, plane, s, v + 0.05, 0.22), ore, DeepPlan.hash01(x * 11 + i * 3 + k, y + side), DeepPlan.hash01(x * 11 + i * 3 + k + 1, y + side)])


## The vein that comes up from a face on to the top.
func on_top(x: int, y: int, tall: Vector2) -> void:
	var plan: DeepPlan = cut.plan
	if plan.rock(x - 1, y) and plan.rock(x + 1, y) and plan.rock(x, y - 1) and plan.rock(x, y + 1):
		return
	var ore: int = plan.ore(x, y)
	var r: Rect2 = DeepCut.pick(VEINS[ore], x + 3, y)
	var p: PackedVector3Array = []
	for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)] as Array[Vector2i]:
		p.append(Vector3(x + q.x, cut.shape.top(tall, x, y, q.x * DeepShape.NET, q.y * DeepShape.NET).y + 0.05, y + q.y))
	var a: Vector2 = r.position
	var c: Color = Color(0.75, 0.75, 0.75)
	cut.cards.quad(p[0], p[1], p[2], p[3], Vector3.UP, DeepCut.uv(a.x, a.y), DeepCut.uv(a.x + VEIN, a.y), DeepCut.uv(a.x + VEIN, a.y + VEIN), DeepCut.uv(a.x, a.y + VEIN), c, c, c, c, true)
	for k: int in 2:
		var i: int = 1 + int(DeepPlan.hash01(x + 5, y + 3) * 2) + k
		var j: int = 2 + int(DeepPlan.hash01(x + k, y + 9) * 2)
		cut.card(DeepCut.lump(ore, x + k, y * 3 + k), cut.shape.top(tall, x, y, i, j) + Vector3((DeepPlan.hash01(x, y + k) - 0.5) * 0.2, -0.06, 0), Color.WHITE)


## Cracks of `stage` (1 to 3) over rock (x, y).
func crack(x: int, y: int, stage: int) -> void:
	var k: int = int(DeepPlan.hash01(x, y + 5) * CRACKS) * CRACKS + clampi(stage, 1, CRACKS) - 1
	var tall: Vector2 = cut.shape.high(x, y)
	var from: Vector2 = DeepCut.picture(&"crack_top", k).position
	var up: Vector3 = Vector3(0, 0.02, 0)
	var w: Color = Color.WHITE
	for j: int in DeepShape.NET:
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
		cut.stamp(side, DeepCut.plane_of(x, y, side), face, (x if side == DeepCut.Facing.SOUTH else y) + 0.5, maxf(minf(l.x, l.y) * 0.5, rows * DeepCut.DOT * 0.5), CRACK_OUT, 1, w)
