class_name DeepCut
extends RefCounted
## The knife a wide dungeon's rock is cut with (Deep3D): the bags its pieces go into, where a place on a wall lies in the world, and where a stone's
## picture lies in the atlas. DeepWalls, DeepMason, DeepVeins and DeepStairs lay with it; one for each job of DeepWork.

enum Facing {SOUTH, EAST, NORTH, WEST}  ## as DeepShape.STEPS

const DOT: float = 1.0 / 32.0
const OUT: Array[Vector3] = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
const SIZE: Vector2 = Vector2(768, 1408)
## The tops' picture is the atlas's upper 768 rows, broken rock and bedrock lie across it.
const RAW_ROW: float = 768.0
const BED_ROW: float = 866.0
## IMPL: where each sort of picture lies in the atlas (dots): the first one, and how many there are and how far it is from one to the next.
const FIRST: Dictionary[StringName, Rect2i] = {
	&"half": Rect2i(1, 1009, 48, 10), &"stone": Rect2i(1, 965, 48, 20), &"block": Rect2i(1, 1021, 48, 40), &"rim": Rect2i(1, 1063, 48, 17),
	&"copper_vein": Rect2i(1, 1096, 30, 30), &"iron_vein": Rect2i(129, 1096, 30, 30), &"silver_vein": Rect2i(257, 1096, 30, 30),
	&"crack_face": Rect2i(1, 1146, 32, 60), &"crack_top": Rect2i(307, 1146, 32, 32), &"arch": Rect2i(1, 1208, 112, 88), &"step": Rect2i(115, 1208, 64, 19),
}
const MANY: Dictionary[StringName, Vector2i] = {
	&"half": Vector2i(15, 50), &"stone": Vector2i(30, 50), &"block": Vector2i(15, 50), &"rim": Vector2i(15, 50), &"copper_vein": Vector2i(4, 32),
	&"iron_vein": Vector2i(4, 32), &"silver_vein": Vector2i(4, 32), &"crack_face": Vector2i(9, 34), &"crack_top": Vector2i(9, 34), &"arch": Vector2i(1, 0),
	&"step": Vector2i(5, 66),
}
const BLOCKS_A_ROW: int = 15
## Lumps of ore, the same eight for each (their x from the first one's), and the stones that lie at the foot of a wall.
const LUMPS: Array[Rect2] = [Rect2(1, 1082, 13, 11), Rect2(16, 1082, 11, 12), Rect2(29, 1082, 9, 9), Rect2(40, 1082, 15, 12), Rect2(57, 1082, 8, 7),
	Rect2(67, 1082, 12, 10), Rect2(81, 1082, 10, 8), Rect2(93, 1082, 7, 7)]
const LUMPS_APART: int = 101
const RUBBLE: Array[Rect2] = [Rect2(1, 1128, 30, 14), Rect2(33, 1128, 22, 11), Rect2(57, 1128, 34, 16), Rect2(93, 1128, 16, 9), Rect2(111, 1128, 26, 12),
	Rect2(139, 1128, 12, 7), Rect2(153, 1128, 18, 8), Rect2(173, 1128, 9, 5), Rect2(184, 1128, 11, 5), Rect2(197, 1128, 7, 4), Rect2(206, 1128, 8, 5),
	Rect2(216, 1128, 28, 13), Rect2(246, 1128, 20, 12), Rect2(268, 1128, 14, 10)]

var plan: DeepPlan
var shape: DeepShape
## Stone; pictures with a cut-out shape (ore, rubble, the arch); the dark along the foot of the walls.
var solid: DeepBag = DeepBag.new()
var cards: DeepBag = DeepBag.new()
var dim: DeepBag = DeepBag.new()
## Where ore sparkles: the place, which ore, two numbers for its rhythm.
var glints: Array[Array] = []


func _init(p_plan: DeepPlan, p_shape: DeepShape) -> void:
	plan = p_plan
	shape = p_shape


## Picture `i` of `sort`.
static func picture(sort: StringName, i: int) -> Rect2:
	var r: Rect2 = FIRST[sort]
	return Rect2(r.position + Vector2(i % BLOCKS_A_ROW * MANY[sort].y, i / BLOCKS_A_ROW * (r.size.y + 2.0)), r.size)


## One of `sort`'s pictures, by chance (x, y).
static func pick(sort: StringName, x: int, y: int) -> Rect2:
	return picture(sort, int(DeepPlan.hash01(x, y) * MANY[sort].x))


static func lump(ore: int, x: int, y: int) -> Rect2:
	var r: Rect2 = LUMPS[int(DeepPlan.hash01(x, y) * LUMPS.size())]
	return Rect2(r.position + Vector2((mini(ore, Walls.ORE_SILVER) - Walls.ORE_COPPER) * LUMPS_APART, 0), r.size)


static func uv(x: float, y: float) -> Vector2:
	return Vector2(x, y) / SIZE


static func across(side: Facing) -> bool:
	return side == Facing.SOUTH or side == Facing.NORTH


## Along a wall that looks to `side`, in tiles.
static func along(side: Facing) -> Vector2i:
	return Vector2i(1, 0) if across(side) else Vector2i(0, 1)


## Which way the corners of its pieces go round.
static func turned(side: Facing) -> bool:
	return side == Facing.EAST or side == Facing.NORTH


## Where the wall of tile (x, y) that looks to `side` stands.
static func plane_of(x: int, y: int, side: Facing) -> float:
	match side:
		Facing.SOUTH:
			return y + 1.0
		Facing.EAST:
			return x + 1.0
		Facing.NORTH:
			return y
	return x


## The place `s` along the world's axis, `up`, `out` of the wall that stands at `plane`.
static func on(side: Facing, plane: float, s: float, up: float, out: float) -> Vector3:
	match side:
		Facing.SOUTH:
			return Vector3(s, up, plane + out)
		Facing.EAST:
			return Vector3(plane + out, up, s)
		Facing.NORTH:
			return Vector3(s, up, plane - out)
	return Vector3(plane - out, up, s)


## Whether the face of rock (x, y) to `side` is built of hewn stones.
func hewn(x: int, y: int, side: Facing) -> bool:
	if not plan.rock(x, y) or plan.ore(x, y) > 0 or plan.kind(x, y) == DeepPlan.Kind.BED and not over_stairs(x, y):
		return false
	var u: int = x + DeepShape.STEPS[side].x
	var v: int = y + DeepShape.STEPS[side].y
	return not plan.rock(u, v) and not plan.dug(u, v)


## The rock right over the stairs: it carries the arch.
func over_stairs(x: int, y: int) -> bool:
	return plan.stairs.has_area() and y == plan.stairs.position.y - 1 and x >= plan.stairs.position.x and x < plan.stairs.end.x


## How high the upper edge of that face is at its two ends.
func edge(x: int, y: int, side: Facing) -> Vector2:
	var h: Vector2 = shape.high(x, y)
	match side:
		Facing.SOUTH:
			return Vector2(h.y, h.y)
		Facing.NORTH:
			return Vector2(h.x, h.x)
	return h


## How far the walls stand before their own planes.
func before() -> float:
	return DeepThird.FRONT if plan.third else 0.0


## An upright picture that faces who looks with the ground turned, its foot at `p`, as high in the view as it is drawn.
func facing(r: Rect2, p: Vector3, tint: Color) -> void:
	var half: Vector3 = MapCam.MA.turned(Vector3.RIGHT) * r.size.x * 0.5 * DOT
	var up: Vector3 = Vector3.UP * r.size.y * DOT / cos(MapCam.MA.angle)
	cards.quad(p - half, p + half, p + half + up, p - half + up, Vector3.UP, uv(r.position.x, r.end.y), uv(r.end.x, r.end.y), uv(r.end.x, r.position.y), uv(r.position.x, r.position.y),
		tint, tint, tint, tint, false)


## Picture `r` on a wall round (`s`, `up`), on whole dots, `deep` slices of it a dot apart.
func stamp(side: Facing, plane: float, r: Rect2, s: float, up: float, out: float, deep: int, tint: Color) -> void:
	for k: int in deep:
		var a: float = (roundi(s / DOT) - int(r.size.x) / 2) * DOT
		var b: float = a + r.size.x * DOT
		var low: float = (roundi(up / DOT) - int(r.size.y) / 2) * DOT
		var top: float = low + r.size.y * DOT
		var o: float = before() + out + k * DOT
		var t: Color = tint * (1.0 if k == deep - 1 else 0.55)
		cards.quad(on(side, plane, a, low, o), on(side, plane, b, low, o), on(side, plane, b, top, o), on(side, plane, a, top, o), OUT[side],
			uv(r.position.x, r.end.y), uv(r.end.x, r.end.y), uv(r.end.x, r.position.y), uv(r.position.x, r.position.y), t, t, t, t, false)


## An upright picture, its foot at `p`.
func card(r: Rect2, p: Vector3, tint: Color, way: Vector3 = Vector3(0, 0.45, 0.9).normalized()) -> void:
	var a: float = roundi(p.x / DOT - r.size.x / 2.0) * DOT
	var b: float = a + r.size.x * DOT
	var top: float = p.y + r.size.y * DOT
	cards.quad(Vector3(a, p.y, p.z), Vector3(b, p.y, p.z), Vector3(b, top, p.z), Vector3(a, top, p.z), way,
		uv(r.position.x, r.end.y), uv(r.end.x, r.end.y), uv(r.end.x, r.position.y), uv(r.position.x, r.position.y), tint, tint, tint, tint, false)
