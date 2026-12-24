class_name Figure
extends Node3D
## A pixel figure standing in the 3D world: one upright card (stretched so that its px look square from the camera's pitch), and the same card
## again as the flat shape that shows through what hides it.

const TICK: float = 1.0 / 60.0
static var sprite_shader: Shader = preload("res://shaders/sprite.gdshader")
static var behind_shader: Shader = preload("res://shaders/behind.gdshader")
static var _mats: Dictionary[String, Array] = {}
static var pitch: float = 0.6687
static var yaw: float = 0.0
static var see_behind: bool = true
static var all: Array[Figure] = []

var map: GroundMap
var kind: String = ""
var at: Vector2 = Vector2.ZERO  # feet, village px
var facing: int = 0  # 0 south 1 east 2 north 3 west
var anim: String = "idle"
var clock: float = 0.0
var once: bool = false
var flash: float = 0.0
var tone: Color = Color(0.98, 0.86, 0.62, 0.5)
var _cell: int = 32
var _card: MeshInstance3D
var _ghost: MeshInstance3D
## anim -> [cell px, first column, frames, seconds a frame]
const SHEETS: Dictionary[String, Array] = {"walk": [32, 0, 6, 0.1], "idle": [32, 0, 4, 0.22], "sword": [64, 1, 8, 0.042], "bow": [64, 1, 8, 0.05],
	"hurt": [32, 0, 6, 0.05], "death": [32, 0, 7, 0.09]}


func _init(m: GroundMap, k: String, p: Vector2) -> void:
	map = m
	kind = k
	at = p
	_card = _quad()
	_ghost = _quad()
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.append(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		all.erase(self)


func _quad() -> MeshInstance3D:
	var q: MeshInstance3D = MeshInstance3D.new()
	q.mesh = _unit()
	add_child(q)
	return q


static var _unit_mesh: ArrayMesh
## A card 1 x 1 with its foot at the middle of its lower edge.
static func _unit() -> ArrayMesh:
	if _unit_mesh == null:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0)])
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_unit_mesh = ArrayMesh.new()
		_unit_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _unit_mesh


static func _materials(file: String, t: Color) -> Array:
	var key: String = file + str(t)
	if not _mats.has(key):
		var tex: Texture2D = load("res://art/actors/%s.png" % file)
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sprite_shader
		m.set_shader_parameter(&"sheet", tex)
		var b: ShaderMaterial = ShaderMaterial.new()
		b.shader = behind_shader
		b.set_shader_parameter(&"sheet", tex)
		b.set_shader_parameter(&"tone", t)
		b.render_priority = 5
		_mats[key] = [m, b]
	return _mats[key]


func play(a: String, one_shot: bool = false) -> void:
	if anim == a and not one_shot:
		return
	anim = a
	once = one_shot
	clock = 0.0


func busy() -> bool:
	return once and clock < SHEETS[anim][2] * SHEETS[anim][3]


func face(d: Vector2) -> void:
	if d != Vector2.ZERO:
		facing = (1 if d.x > 0.0 else 3) if absf(d.x) >= absf(d.y) * 0.95 else (0 if d.y > 0.0 else 2)


func step(delta: float) -> void:
	clock += delta
	flash = maxf(flash - delta * 6.0, 0.0)
	var s: Array = SHEETS[anim]
	var n: int = int(clock / float(s[3]))
	n = mini(n, int(s[2]) - 1) if once else n % int(s[2])
	var file: String = kind + "_" + anim
	_cell = s[0]
	var mats: Array = _materials(file, tone)
	_card.material_override = mats[0]
	_ghost.material_override = mats[1]
	var row: int = 1 if facing == 3 else facing
	var rect: Vector4 = Vector4((int(s[1]) + n) * _cell, row * _cell, _cell, _cell)
	for q: MeshInstance3D in [_card, _ghost]:
		q.set_instance_shader_parameter(&"cell", rect)
	_card.set_instance_shader_parameter(&"flash", flash)
	_ghost.visible = see_behind
	position = map.world(at)
	rotation.y = yaw
	var up: float = 1.0 / cos(pitch)
	var foot: float = 1.0 if _cell == 32 else 16.0  # px under the feet row in the cell
	var size: Vector3 = Vector3(_cell / 16.0 * (-1.0 if facing == 3 else 1.0), _cell / 16.0 * up, 1.0)
	_card.scale = size
	_card.position = Vector3(0, -foot / 16.0 * up, 0)
	_ghost.scale = size
	_ghost.position = _card.position
