class_name Felled
extends RefCounted
## View only, where the picture is of whole dots: the model of a tree as it goes over (Solids3D), made from the one that stands. Turned with the tree its leaves, cards
## that face one way, were drawn out to threads, and on the sides that come into sight then there were none, only the round masses they hang on. So each
## clump keeps the picture it had and only its place goes round (solid.gdshader), more of them hang there, and the trunk is cut where its stump ends.

const STEM: float = -0.5  ## Where its trunk stands, to the back of the tile's front edge (units; window.gdshaderinc's TRUNK).
const LEAVES_FROM: float = 1.7  ## Where its leaves begin (units; the same).
const MASS: float = 0.9  ## A face of less light than this is a mass's, not a bough's (mesh3d.py add_ball's `core`).
const LEANS: float = 1.2  ## A mass's face gets leaves that the camera sees when the tree has gone over to the left or the right by this (radians), and did not before.
const SEEN: float = 0.1  ## How much toward the camera a face looks that is seen.
const APART: float = 0.28  ## PROVISIONAL (by eye): how far from each other (units).
const OUT: float = 0.1  ## and how far off the mass, out and toward the camera.

const LEAF: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT  ## `_leaf`, as the engine keeps it.

static var _made: Dictionary[Mesh, Felled] = {}

var mesh: ArrayMesh
var high: float  ## Where it is cut (units over its foot), and how thick it is there, to either side.
var half: float = 0.0

var _at: PackedVector3Array = []
var _normal: PackedVector3Array = []
var _uv: PackedVector2Array = []
var _uv2: PackedVector2Array = []
var _tone: PackedColorArray = []
var _leaf: PackedFloat32Array = []  # four a corner: from its clump's middle as the camera sees it (right, up, toward it), and 1, or 2 if it comes as the tree leans; else all 0
var _index: PackedInt32Array = []


## That of `tree`, which leaves `stump`.
static func of(tree: Mesh, stump: Mesh) -> Felled:
	if not _made.has(tree):
		_made[tree] = Felled.new()
		_made[tree]._make(tree, stump)
	return _made[tree]


func _make(tree: Mesh, stump: Mesh) -> void:
	high = stump.get_aabb().end.y - 0.02
	var a: Array = tree.surface_get_arrays(0)
	_at = a[Mesh.ARRAY_VERTEX]
	_normal = a[Mesh.ARRAY_NORMAL]
	_uv = a[Mesh.ARRAY_TEX_UV]
	_uv2 = a[Mesh.ARRAY_TEX_UV2]
	_tone = a[Mesh.ARRAY_COLOR]
	_leaf.resize(_at.size() * 4)
	var was: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var back: Vector3 = MapCam.now.back()
	var right: Vector3 = MapCam.now.turned(Vector3.RIGHT)
	var eye: Basis = Basis(right, back.cross(right), back)
	var ahead: Vector3 = Vector3(back.x, 0.0, back.z).normalized()
	var then: PackedVector3Array = [back.rotated(ahead, LEANS), back.rotated(ahead, -LEANS)]  # where the camera is to a tree that lies to either side
	var cards: PackedInt32Array = []
	var bare: PackedInt32Array = []  # the masses' faces that come into sight
	var i: int = 0
	while i < was.size():
		var k: int = was[i]
		if i + 5 < was.size() and was[i + 3] == k and _is_card(k):
			cards.append(k)
			_index.append_array(was.slice(i, i + 6))
			i += 6
			continue
		var low: float = minf(_at[k].y, minf(_at[was[i + 1]].y, _at[was[i + 2]].y))
		if low < high:
			_cut(k, was[i + 1], was[i + 2])
		else:
			_index.append_array(was.slice(i, i + 3))
			var n: Vector3 = (_normal[k] + _normal[was[i + 1]] + _normal[was[i + 2]]).normalized()
			if low > LEAVES_FROM and _tone[k].r < MASS and n.dot(back) < SEEN and maxf(n.dot(then[0]), n.dot(then[1])) > 0.0:
				bare.append_array(was.slice(i, i + 3))
		i += 3
	var more: PackedInt32Array = _hang(cards, bare)
	for k: int in cards:
		_face(k, eye, 1.0)
	for k: int in more:
		_face(k, eye, 2.0)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = _at
	out[Mesh.ARRAY_NORMAL] = _normal
	out[Mesh.ARRAY_TEX_UV] = _uv
	out[Mesh.ARRAY_TEX_UV2] = _uv2
	out[Mesh.ARRAY_COLOR] = _tone
	out[Mesh.ARRAY_CUSTOM0] = _leaf
	out[Mesh.ARRAY_INDEX] = _index
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, LEAF)
	mesh.surface_set_material(0, tree.surface_get_material(0))
	_close(stump)
	mesh.custom_aabb = tree.get_aabb()


## Whether the four corners from `k` are a card of leaves: level across, and as wide above as below.
func _is_card(k: int) -> bool:
	if k + 3 >= _at.size():
		return false
	var wide: Vector3 = _at[k + 1] - _at[k]
	var tall: Vector3 = _at[k + 3] - _at[k]
	return _at[k].y > LEAVES_FROM * 0.5 and absf(wide.y) + absf(wide.z) < 0.001 and absf(tall.x) < 0.001 and tall.z < -0.01 and (_at[k + 2] - _at[k + 3]).distance_to(wide) < 0.001


## Leaves on the faces `bare` (three corners each), by turns as the smaller ones of `cards`: their first corners.
func _hang(cards: PackedInt32Array, bare: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = []
	var there: PackedVector3Array = []
	var mean: float = 0.0
	for k: int in cards:
		mean += (_at[k + 1].x - _at[k].x) / cards.size()
	var small: PackedInt32Array = []
	for k: int in cards:
		if _at[k + 1].x - _at[k].x <= mean:
			small.append(k)
	for i: int in range(0, bare.size() if not small.is_empty() else 0, 3):
		var m: Vector3 = (_at[bare[i]] + _at[bare[i + 1]] + _at[bare[i + 2]]) / 3.0
		var near: bool = false
		for p: Vector3 in there:
			if p.distance_squared_to(m) < APART * APART:
				near = true
				break
		if near:
			continue
		there.append(m)
		var n: Vector3 = (_normal[bare[i]] + _normal[bare[i + 1]] + _normal[bare[i + 2]]).normalized()
		var like: int = small[there.size() * 7 % small.size()]
		var from: Vector3 = (_at[like] + _at[like + 2]) / 2.0
		var k: int = _at.size()
		for c: int in 4:
			_at.append(m + n * OUT + _at[like + c] - from)
			_normal.append(n)
			_uv.append(_uv[like + c])
			_uv2.append(_uv2[like + c])
			_tone.append(_tone[bare[i]])
			_leaf.append_array([0.0, 0.0, 0.0, 0.0])
		_index.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
		out.append(k)
	return out


## The card from corner `k` told from its middle as `eye` sees it.
func _face(k: int, eye: Basis, kind: float) -> void:
	var m: Vector3 = (_at[k] + _at[k + 2]) / 2.0
	for c: int in range(k, k + 4):
		var off: Vector3 = (_at[c] - m) * eye
		_leaf[c * 4] = off.x
		_leaf[c * 4 + 1] = off.y
		_leaf[c * 4 + 2] = off.z
		_leaf[c * 4 + 3] = kind
		_at[c] = m


## What of the triangle `a`, `b`, `c` is higher than the cut.
func _cut(a: int, b: int, c: int) -> void:
	var of: PackedInt32Array = [a, b, c]
	var left: PackedInt32Array = []
	for i: int in 3:
		var p: int = of[i]
		var q: int = of[(i + 1) % 3]
		if _at[p].y >= high:
			left.append(p)
		if (_at[p].y >= high) != (_at[q].y >= high):
			var t: float = (high - _at[p].y) / (_at[q].y - _at[p].y)
			left.append(_at.size())
			_at.append(_at[p].lerp(_at[q], t))
			_normal.append(_normal[p].lerp(_normal[q], t).normalized())
			_uv.append(_uv[p].lerp(_uv[q], t))
			_uv2.append(_uv2[p].lerp(_uv2[q], t))
			_tone.append(_tone[p])
			_leaf.append_array([0.0, 0.0, 0.0, 0.0])
			half = maxf(half, Vector2(_at[-1].x, _at[-1].z - STEM).length())
	for i: int in range(2, left.size()):
		_index.append_array([left[0], left[i - 1], left[i]])


## Its cut end: the wood of `stump`'s, turned down.
func _close(stump: Mesh) -> void:
	var a: Array = stump.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var was: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var top: float = stump.get_aabb().end.y
	var wide: float = 0.0
	for p: Vector3 in at:
		if p.y > top - 0.01:
			wide = maxf(wide, Vector2(p.x, p.z - STEM).length())
	var index: PackedInt32Array = []
	for i: int in range(0, was.size(), 3):
		if normal[was[i]].y > 0.9 and at[was[i]].y > top - 0.01:
			index.append_array([was[i], was[i + 2], was[i + 1]])
	for i: int in at.size():
		at[i] = Vector3(at[i].x * half / wide, high, STEM + (at[i].z - STEM) * half / wide)
		normal[i] = Vector3.DOWN
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = normal
	a[Mesh.ARRAY_INDEX] = index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_material(1, stump.surface_get_material(0))
