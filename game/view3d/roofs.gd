class_name Roofs
extends RefCounted
## Who stands behind a building of the river village, or behind what else is taller than he, as the camera has it. Where the picture is of whole dots nothing is cut out of the building for him: what it hides of
## him shows through its roof as a dark shape with an edge (Cards3D.through), and so do who is near him and every warning on the ground (the shaders' `past_roof`). The buildings are those of
## town/veil.gdshaderinc, which for the other looks opens a window in them, and are met as they are there (test_town3d holds the two together).

const AT: Array[Vector2] = [Vector2(2.0, -6.7), Vector2(-24.5, 0.0), Vector2(11.5, -2.9), Vector2(15.0, -1.35), Vector2(19.5, -2.9), Vector2(23.0, -2.7), Vector2(-14.5, -11.2),
	Vector2(13.5, -14.0), Vector2(18.5, -14.6), Vector2(-2.0, -12.5)]
const HALF: Array[Vector2] = [Vector2(2.5, 2.0), Vector2(1.93, 1.54), Vector2(1.93, 1.54), Vector2(1.54, 1.93), Vector2(1.93, 1.54), Vector2(1.5, 1.3), Vector2(2.1, 2.1),
	Vector2(1.93, 1.54), Vector2(1.93, 1.54), Vector2(1.1, 0.98)]
## The floor's height and the ridge's.
const HIGH: Array[Vector2] = [Vector2(0.0, 4.9), Vector2(0.0, 3.75), Vector2(0.0, 3.91), Vector2(0.0, 3.99), Vector2(0.0, 3.73), Vector2(0.0, 2.6), Vector2(1.2, 8.4),
	Vector2(1.2, 5.2), Vector2(1.2, 4.96), Vector2(1.2, 6.3)]
## What is no building and hides him as well, for it stands by itself and is taller than he, the camera so low: the gate's two piers, the flowers' arch, the wayside shrine, the notice board,
## the well, the haystack. The foot and the top of each; and from which of the altar's tiers on it is there. (The stalls' cloths give way: veil.gdshaderinc.) Left out is what hides less than
## three quarters of him wherever he stands: lamps, signs, carts.
const POSTS: Array[AABB] = [AABB(Vector3(-1.56, 0.0, 19.48), Vector3(1.56, 2.95, 1.14)), AABB(Vector3(3.0, 0.0, 19.48), Vector3(1.5, 2.95, 1.14)), AABB(Vector3(7.6, 0.0, 13.15), Vector3(2.8, 2.5, 0.5)),
	AABB(Vector3(-12.17, 0.0, 1.53), Vector3(1.16, 1.74, 0.98)), AABB(Vector3(7.51, 0.0, 4.9), Vector3(2.05, 1.79, 0.8)), AABB(Vector3(16.75, 0.0, 6.25), Vector3(1.5, 1.9, 1.28)),
	AABB(Vector3(-21.95, 0.0, -0.28), Vector3(1.93, 1.8, 2.15))]
const POSTS_FROM: Array[int] = [0, 0, 1, 0, 0, 0, 0]
const TOWER: int = 9
const ALL: int = (1 << 10) - 1
## veil.gdshaderinc's GOES: a building that would only lie along the picture's lower edge is gone by then, and nobody is behind it.
const GOES: Vector2 = Vector2(0.3, 0.7)
## How much nearer (units, in depth alone) a warning on the ground is drawn then: more than from anybody's feet to the roof before him (16.6, behind the mill).
const PAST: float = 20.0
## From so much of `behind` on he is taken to be.
const HIDES: float = 0.02


## How far (0 .. 1) one whose feet are at `at` (the village's own units) is behind a building and under its ridge in the picture; `stands`: which
## of them there are, a bit each.
static func behind(at: Vector3, stands: int) -> float:
	var edge: Vector2 = MapCam.now.edge()
	var out: float = 0.0
	for i: int in AT.size():
		if stands & (1 << i) == 0:
			continue
		var it: Vector3 = _covers(at, AT[i], HALF[i], HIGH[i].y)
		if it.x == 0.0:
			continue
		var gone: float = it.x * smoothstep(-0.25, 0.2, -it.y)
		if it.z > 0.0:
			var turn: Vector2 = _turn()
			var way: Vector2 = Vector2(-turn.y, turn.x)
			var to: Vector2 = AT[i] - Vector2(at.x, at.z)
			gone = maxf(gone, smoothstep(-0.35, 0.15, to.dot(way) + HALF[i].dot(way.abs()) - edge.x - edge.y * (lerpf(HIGH[i].x, HIGH[i].y, 0.45) - at.y)))
			if at.y - HIGH[i].x > 0.9:
				gone = maxf(gone, smoothstep(5.0, 6.4, absf(to.dot(turn))))
		out = maxf(out, it.x * smoothstep(0.05, 0.6, it.y) * (1.0 - smoothstep(GOES.x, GOES.y, gone)))
	return out


## The same for what is no building (POSTS), at the altar's tier `tier`; none of these ever gives way.
static func behind_post(at: Vector3, tier: int) -> float:
	var out: float = 0.0
	for i: int in POSTS.size():
		if tier >= POSTS_FROM[i]:
			var half: Vector3 = POSTS[i].size / 2.0
			var middle: Vector3 = POSTS[i].position + half
			var it: Vector3 = _covers(at, Vector2(middle.x, middle.z), Vector2(half.x, half.z), POSTS[i].end.y)
			out = maxf(out, it.x * smoothstep(0.05, 0.6, it.y))
	return out


## What stands round `middle`, half `half` broad and deep and `top` high, from `at` as the camera has it. x: how squarely it is before him (0 .. 1), y: how high what it hides reaches over his
## feet, z: how far before him his way to the camera comes into it.
static func _covers(at: Vector3, middle: Vector2, half: Vector2, top: float) -> Vector3:
	var turn: Vector2 = _turn()
	var way: Vector2 = Vector2(-turn.y, turn.x)
	var to: Vector2 = middle - Vector2(at.x, at.z)
	var rel: Vector2 = Vector2(to.dot(turn), to.dot(way))
	var wide: float = half.dot(turn.abs())
	var q: Vector2 = -(turn * clampf(rel.x, 0.05 - wide, wide - 0.05) + way * rel.y) * way.sign()
	var much: Vector2 = way.abs().max(Vector2(0.0001, 0.0001))
	var comes: Vector2 = (-half - q) / much
	var goes: Vector2 = (half - q) / much
	var enters: float = maxf(comes.x, comes.y)
	if enters < -0.4:
		return Vector3.ZERO
	var steep: float = MapCam.now.back().y / Vector2(MapCam.now.back().x, MapCam.now.back().z).length()
	return Vector3((1.0 - smoothstep(wide - 0.05, wide + 0.6, absf(rel.x))) * smoothstep(-0.35, 0.1, enters), top - at.y - (enters + minf(goes.x, goes.y)) * 0.5 * steep, enters)


static func _turn() -> Vector2:
	return Vector2(cos(MapCam.now.yaw), -sin(MapCam.now.yaw))


## Which of them stand in `data`, but for the tower (Tower3D tells of it): those without a plot do from the beginning.
static func standing(data: WorldData) -> int:
	var l: Village.Layout = Village.layout_of(data)
	var out: int = 0
	for i: int in TOWER:
		var c: Vector2i = Vector2i((AT[i] + l.land.middle + Vector2(0.5, 0.5)).floor())
		if not l.plot_at.has(c) or Village.raised(data, l.plot_at[c].id):
			out |= 1 << i
	return out
