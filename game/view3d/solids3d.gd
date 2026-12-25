class_name Solids3D
extends Node3D
## R96 (view only): the solid models as meshes. It mirrors SolidStage's list (the houses, trees, the altar and its fires: whatever is `make`d or
## `dress`ed there), so a plot going up, a tree coming down or the altar carried off show here by themselves. The meshes are baked by
## assets/concept/04-env/oak-village/src/mesh3d.py under the names SolidArt has (solids.*, R106: near.*), and by hd2d-dungeon/src/bake.py (dungeon.*: the
## bodies Cards3D gives a dungeon's pillars, shrine and way out; what Relics3D and Cave3D put on its floor and in its walls) and hd2d-props/src/bake.py (props.*: the bodies of what is placed or found).

const DIR: String = "res://art/hd2d/"
## Lying on the water or over it: they keep to height 0, not to the ground under them.
const AFLOAT: Array[StringName] = [&"jetty", &"boat"]
## No shadow of their own: small, or flames.
const SHADELESS: Array[StringName] = [&"flame", &"cat", &"hen_a", &"hen_b", &"hen_c", &"hen_d"]
const SAIL_SPEED: float = 0.5
## The way the mill's sails face (degrees; layout.HOUSES["mill"]).
const SAILS_TURN: float = 12.0

static var _meshes: Dictionary[String, ArrayMesh] = {}  # by file and key
static var _info: Dictionary[String, Dictionary] = {}  # by file
static var _bin: Dictionary[String, PackedByteArray] = {}
static var _mat: Dictionary[String, ShaderMaterial] = {}

var ground: Ground3D
var stage: SolidStage
var shown: Dictionary[SolidStage.Seen, MeshInstance3D] = {}
## Where what hangs on a solid is in 3D, by its node (SolidStage.Seen.hung): fires, sails, lamps, smoke.
var lifts: Dictionary[Node2D, Vector3] = {}
var _rev: int = -1
var _turn: int = 0
var _list: Array[SolidStage.Seen] = []
var _sprites: Dictionary[int, bool] = {}
var _spinning: Array[MeshInstance3D] = []
var _fires: Array[MeshInstance3D] = []


static func info(file: String = "solids") -> Dictionary:
	if not _info.has(file):
		var j: JSON = load(DIR + file + ".json") as JSON
		_info[file] = j.data
		_bin[file] = FileAccess.get_file_as_bytes(DIR + file + ".bin").decompress(Village.num(_info[file]["bytes"]), FileAccess.COMPRESSION_GZIP)
	return _info[file]


static func material(file: String = "solids") -> ShaderMaterial:
	if not _mat.has(file):
		_mat[file] = ShaderMaterial.new()
		_mat[file].shader = load("res://view3d/solid.gdshader") as Shader
		_mat[file].set_shader_parameter(&"atlas", load(DIR + file + ".png") as Texture2D)
	return _mat[file]


## The mesh of solid `key` (null: it has none; the tower is part of the chapel's).
static func mesh(key: StringName, file: String = "solids") -> ArrayMesh:
	if file == "solids" and key.begins_with(SolidArt.NEAR):
		file = "near"
	var id: String = file + "/" + key
	if not _meshes.has(id):
		var all: Dictionary = info(file)["meshes"]
		var e: Dictionary = all.get(String(key), {})
		_meshes[id] = _read(e, file) if not e.is_empty() else null
	return _meshes[id]


static func _read(e: Dictionary, file: String) -> ArrayMesh:
	var bin: PackedByteArray = _bin[file]
	var at: int = Village.num(e["at"])
	var n: int = Village.num(e["verts"])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = bin.slice(at, at + n * 12).to_vector3_array()
	at += n * 12
	arr[Mesh.ARRAY_NORMAL] = bin.slice(at, at + n * 12).to_vector3_array()
	at += n * 12
	arr[Mesh.ARRAY_TEX_UV] = bin.slice(at, at + n * 8).to_vector2_array()
	at += n * 8
	arr[Mesh.ARRAY_TEX_UV2] = bin.slice(at, at + n * 8).to_vector2_array()
	at += n * 8
	var col: PackedColorArray = PackedColorArray()
	for v: float in bin.slice(at, at + n * 4).to_float32_array():
		col.append(Color(v, v, v))
	at += n * 4
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = bin.slice(at, at + Village.num(e["tris"]) * 12).to_int32_array()
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material(file))
	return m


## The heights of the village of `kind` into `g`, its corner on world px `at`.
static func heights_into(g: Ground3D, at: Vector2, kind: int) -> void:
	var file: String = "near" if kind == Village.Kind.NEAR else "solids"
	var h: Dictionary = info(file)["heights"]
	var from: int = Village.num(h["at"])
	var n: int = Village.num(h["w"]) * Village.num(h["h"])
	var px: Array = h["size"]
	g.set_heights(_bin[file].slice(from, from + n * 4).to_float32_array(), Village.num(h["w"]), Village.num(h["h"]), Village.real(h["step"]), Vector2(Village.real(px[0]), Village.real(px[1])), at)


func setup(p_stage: SolidStage, p_ground: Ground3D) -> void:
	stage = p_stage
	ground = p_ground
	_rev = -1


## Follows the list (at once when it changed) and, a part of it a frame, whether each still shows.
func follow(delta: float) -> void:
	if stage.revision != _rev:
		_rev = stage.revision
		_sync()
	var n: int = mini(_list.size(), 48)
	for k: int in n:
		_turn = (_turn + 1) % _list.size()
		_look(_list[_turn])
	for i: int in range(stage.pushed.size() - 1, -1, -1):
		_look(stage.pushed[i])
		if stage.pushed[i].push == 0.0:
			stage.pushed.remove_at(i)
	for s: MeshInstance3D in _spinning:
		s.rotate(Vector3(-sin(deg_to_rad(SAILS_TURN)), 0.0, cos(deg_to_rad(SAILS_TURN))), delta * SAIL_SPEED)
	var t: float = Time.get_ticks_msec() / 1000.0
	for i: int in _fires.size():
		_fires[i].scale = Vector3(1.0, 1.0 + 0.16 * sin(t * 9.0 + i * 2.3) + 0.08 * sin(t * 23.0 + i), 1.0)


func _sync() -> void:
	var now: Array[SolidStage.Seen] = stage.all()
	var still: Dictionary[SolidStage.Seen, bool] = {}
	lifts.clear()
	for e: SolidStage.Seen in now:
		still[e] = true
		for h: SolidStage.Hung in e.hung:
			if is_instance_valid(h.node):
				lifts[h.node] = ground.at(e.foot, h.at.z) + Vector3(h.at.x, 0.0, h.at.y / Ground3D.A) * Ground3D.PX
	for e: SolidStage.Seen in shown.keys():
		if not still.has(e):
			shown[e].queue_free()
			shown.erase(e)
	_list.clear()
	_sprites.clear()
	_fires.clear()
	_spinning.clear()
	for e: SolidStage.Seen in now:
		if e.spec == null or e.sprite == null or not is_instance_valid(e.sprite):
			continue
		_sprites[e.sprite.get_instance_id()] = true
		var m: ArrayMesh = mesh(e.spec.key)
		if m == null:
			continue
		if not shown.has(e):
			var n: MeshInstance3D = MeshInstance3D.new()
			n.mesh = m
			if SHADELESS.has(e.spec.what):
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif String(e.spec.key).begins_with("altar"):
				n.layers = 2  # its own light throws no shadow of it (View3D's altar lamp)
			add_child(n)
			shown[e] = n
		var at: Vector3 = lifts.get(e.sprite, ground.at(e.foot))
		shown[e].position = at * Vector3(1, 0, 1) if AFLOAT.has(e.spec.what) else at
		shown[e].remove_meta(&"push")
		_list.append(e)
		if e.spec.what == &"flame":
			_fires.append(shown[e])
		elif e.spec.what == &"sails":
			_spinning.append(shown[e])
		_look(e)


func _look(e: SolidStage.Seen) -> void:
	var n: MeshInstance3D = shown.get(e, null)
	if n == null or not is_instance_valid(e.sprite):
		return
	var on: bool = e.sprite.is_visible_in_tree()
	if n.visible != on:
		n.visible = on
	if e.sprite.modulate.a != n.get_meta(&"thin", 1.0):
		n.set_meta(&"thin", e.sprite.modulate.a)
		n.set_instance_shader_parameter(&"thin", e.sprite.modulate.a)
	if e.push != n.get_meta(&"push", 0.0):
		n.position.x += (e.push - n.get_meta(&"push", 0.0)) * Ground3D.PX
		n.set_meta(&"push", e.push)
	var a: float = e.sprite.self_modulate.a
	if a < 1.0 or n.has_meta(&"rising"):
		n.set_instance_shader_parameter(&"risen", a)
		if a < 1.0:
			n.set_meta(&"rising", true)
		else:
			n.remove_meta(&"rising")


## Whether `n` (a child of the entities) is one of the solids, or only holds one.
func draws(n: Node) -> bool:
	for s: Node in [n, n.get_child(0) if n.get_child_count() > 0 else null] as Array[Node]:
		if s is Sprite2D and _sprites.has(s.get_instance_id()):
			return true
	return false
