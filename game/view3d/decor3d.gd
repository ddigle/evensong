class_name Decor3D
extends Node3D
## R99 (view only): the meadow's small flowers, ferns and grass (DecorView) as upright cards in the wind, one MultiMesh a square of the map (a
## small one: the Mobile renderer gives a mesh the light of eight lamps at most). Fallen leaves stay in the floor's picture. In the flat game's
## canvas what stands here is not drawn (Flat3D.NOWHERE).

const SWAY: float = 0.07
const CELL: int = 16
## Lies on the ground (DecorView.PATHS): leaves.
const LIES: Array[int] = [11]

var view: DecorView
var ground: Ground3D
var _rev: int = 0
var _all: Dictionary[Vector2i, MultiMeshInstance3D] = {}  # by square
static var _kinds: Dictionary[Texture2D, int] = {}
static var _mat: ShaderMaterial


func _init() -> void:
	name = &"Decor3D"


func setup(p_view: DecorView, p_ground: Ground3D, cards: Cards3D) -> void:
	view = p_view
	ground = p_ground
	if _mat != null:
		return
	var all: Array[Texture2D] = DecorView.textures()
	var sheet: Image = Image.create_empty(all.size() * CELL, CELL, false, Image.FORMAT_RGBA8)
	for i: int in all.size():
		var one: Image = LightGen.to_rgba8(all[i].get_image())
		sheet.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(i * CELL, 0))
		if not LIES.has(i):
			_kinds[all[i]] = i
	_mat = cards.material(ImageTexture.create_from_image(sheet), SWAY)
	_mat.set_shader_parameter(&"many", true)


func leave() -> void:
	if is_instance_valid(view):
		for s: Sprite2D in view.sprites.values():
			s.visibility_layer = 1


func follow() -> void:
	if view.revision == _rev:
		return
	for k: Vector2i in view.changed:
		if view.changed[k] > _rev:
			_show(k)
	_rev = view.revision


## Square `k` as it is now.
func _show(k: Vector2i) -> void:
	var at: Array[Transform3D] = []
	var cells: PackedColorArray = []
	for y: int in range(k.y * DecorView.SQUARE, (k.y + 1) * DecorView.SQUARE):
		for x: int in range(k.x * DecorView.SQUARE, (k.x + 1) * DecorView.SQUARE):
			var s: Sprite2D = view.sprites.get(Vector2i(x, y), null)
			if s == null:
				continue
			var stands: bool = _kinds.has(s.texture)
			s.visibility_layer = Flat3D.NOWHERE if stands else 1
			if stands and not Walls.is_built(view.data, Vector2i(x, y - 1)):  # under a wall's face (Walls3D.foot_of) nothing shows
				var size: Vector2 = s.texture.get_size()
				at.append(Transform3D(Basis.from_scale(Vector3(size.x, size.y / cos(Cards3D.PITCH), CELL) * Ground3D.PX),
					ground.at(s.position + size * Vector2(0.5, 1.0))))
				cells.append(Color(_kinds[s.texture] * CELL, 0.0, size.x, size.y))
	if not _all.has(k):
		var made: MultiMeshInstance3D = MultiMeshInstance3D.new()
		made.multimesh = MultiMesh.new()
		made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		made.multimesh.use_custom_data = true
		made.multimesh.mesh = Cards3D.unit()
		made.material_override = _mat
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(made)
		_all[k] = made
	var mm: MultiMesh = _all[k].multimesh
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, cells[i])
