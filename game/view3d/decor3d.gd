class_name Decor3D
extends Node3D
## R99 (view only): the meadow's small flowers, ferns and grass (DecorView) as upright cards in the wind, one MultiMesh a picture and square of the
## map. Fallen leaves stay in the floor's picture. In the flat game's canvas what stands here is not drawn (Flat3D.NOWHERE).

const SIDE: int = 40 * Config.TILE  # of a square, px
const SWAY: float = 0.07
## Lies on the ground (DecorView.PATHS): leaves.
const LIES: Array[int] = [11]

var view: DecorView
var ground: Ground3D
var cards: Cards3D
var _rev: int = -1
var _all: Dictionary[Vector3i, MultiMeshInstance3D] = {}  # by square and picture


func _init() -> void:
	name = &"Decor3D"


func setup(p_view: DecorView, p_ground: Ground3D, p_cards: Cards3D) -> void:
	view = p_view
	ground = p_ground
	cards = p_cards


func leave() -> void:
	if is_instance_valid(view):
		for s: Sprite2D in view.sprites.values():
			s.visibility_layer = 1


func follow() -> void:
	if view.revision == _rev:
		return
	_rev = view.revision
	var kinds: Dictionary[Texture2D, int] = {}
	for i: int in DecorView.textures().size():
		if not LIES.has(i):
			kinds[DecorView.textures()[i]] = i
	var at: Dictionary[Vector3i, PackedVector2Array] = {}
	for s: Sprite2D in view.sprites.values():
		if not kinds.has(s.texture):
			s.visibility_layer = 1
			continue
		s.visibility_layer = Flat3D.NOWHERE
		var foot: Vector2 = s.position + s.texture.get_size() * Vector2(0.5, 1.0)
		var k: Vector3i = Vector3i(floori(foot.x / SIDE), floori(foot.y / SIDE), kinds[s.texture])
		var feet: PackedVector2Array = at.get(k, PackedVector2Array())
		feet.append(foot)
		at[k] = feet
	for k: Vector3i in _all.keys():
		if not at.has(k):
			_all[k].queue_free()
			_all.erase(k)
	for k: Vector3i in at:
		_show(k, at[k])


func _show(k: Vector3i, feet: PackedVector2Array) -> void:
	var tex: Texture2D = DecorView.textures()[k.z]
	if not _all.has(k):
		var made: MultiMeshInstance3D = MultiMeshInstance3D.new()
		made.multimesh = MultiMesh.new()
		made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		made.multimesh.mesh = Cards3D.unit()
		made.material_override = cards.material(tex, SWAY)
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(made)
		made.set_instance_shader_parameter(&"cell", Vector4(0.0, 0.0, tex.get_width(), tex.get_height()))
		_all[k] = made
	var mm: MultiMesh = _all[k].multimesh
	mm.instance_count = feet.size()
	var size: Basis = Basis.from_scale(Vector3(tex.get_width() * Ground3D.PX, tex.get_height() * Ground3D.PX / cos(Cards3D.PITCH), 1.0))
	for i: int in feet.size():
		mm.set_instance_transform(i, Transform3D(size, ground.at(feet[i])))
