class_name DeepBag
extends RefCounted
## Triangles of a wide dungeon's picture (Deep3D) while they are laid: a mesh when they are all there. On any thread.

const ROUND: int = 10  ## IMPL: see disc()

var at: PackedVector3Array = []
var normal: PackedVector3Array = []
var uv: PackedVector2Array = []
var uv2: PackedVector2Array = []
var tint: PackedColorArray = []
var index: PackedInt32Array = []
## What the next pieces have in UV2: light of their own, and for each corner of a quad how near to the upper edge of a broken face it is (DeepWalls.BRIM; 0: not).
var lift: float = 0.0
var brim: Vector4 = Vector4.ZERO


## Corner after corner; `turned`: seen from the other side.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, ta: Color, tb: Color, tc: Color, td: Color, turned: bool) -> void:
	var k: int = at.size()
	at.append_array([a, b, c, d])
	normal.append_array([n, n, n, n])
	uv.append_array([ua, ub, uc, ud])
	uv2.append_array([Vector2(lift, brim.x), Vector2(lift, brim.y), Vector2(lift, brim.z), Vector2(lift, brim.w)])
	tint.append_array([ta, tb, tc, td])
	if turned:
		index.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	else:
		index.append_array([k, k + 2, k + 1, k, k + 3, k + 2])


## A corner without an index.
func corner(p: Vector3, n: Vector3, u: Vector2, u2: Vector2, t: Color) -> void:
	at.append(p)
	normal.append(n)
	uv.append(u)
	uv2.append(u2)
	tint.append(t)


## Four places, or four times one (what the shader spreads out: a flame, a halo); UV is which corner it is.
func pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: Color, u2: Vector2) -> void:
	corner(a, Vector3.UP, Vector2(0, 0), u2, t)
	corner(b, Vector3.UP, Vector2(1, 0), u2, t)
	corner(c, Vector3.UP, Vector2(1, 1), u2, t)
	corner(a, Vector3.UP, Vector2(0, 0), u2, t)
	corner(c, Vector3.UP, Vector2(1, 1), u2, t)
	corner(d, Vector3.UP, Vector2(0, 1), u2, t)


func dot(p: Vector3, t: Color, u2: Vector2) -> void:
	pane(p, p, p, p, t, u2)


## A round of ROUND wedges about its middle, `p` for all its corners (the shader spreads it out): UV has the whole circle from 0 to 1 in it.
func disc(p: Vector3, t: Color, u2: Vector2) -> void:
	var k: int = at.size()
	corner(p, Vector3.UP, Vector2(0.5, 0.5), u2, t)
	for i: int in ROUND:
		corner(p, Vector3.UP, Vector2(0.5, 0.5) + Vector2.from_angle(TAU * i / ROUND) * 0.5 / cos(PI / ROUND), u2, t)
		index.append_array([k, k + 1 + i, k + 1 + (i + 1) % ROUND])


## A pane that lies on the floor, `half` as wide and as deep to each side.
func flat(p: Vector3, half: Vector2, t: Color, u2: Vector2) -> void:
	pane(p + Vector3(-half.x, 0, -half.y), p + Vector3(half.x, 0, -half.y), p + Vector3(half.x, 0, half.y), p + Vector3(-half.x, 0, half.y), t, u2)


func is_empty() -> bool:
	return at.is_empty()


## The mesh of it, or one more surface of `m`; null: nothing was laid.
func mesh(m: ArrayMesh = null) -> ArrayMesh:
	if at.is_empty():
		return m
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = normal
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = tint
	if not index.is_empty():
		a[Mesh.ARRAY_INDEX] = index
	m = ArrayMesh.new() if m == null else m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
