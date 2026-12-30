class_name WarnFills
extends Node2D
## View only: what fills the circles on the ground up as their time runs out (BossFightView.FILL), all of one view in one picture under what that view draws
## itself. Where several lie over each other the ground does not go darker than under two, whoever draws them: the leader's and his men's are two views'.

const SHADER: Shader = preload("res://combat/warn_fills.gdshader")
const MOST: int = 32  # the shader's

var _all: PackedVector4Array = []
var _before: int = 0
var _mat: ShaderMaterial = ShaderMaterial.new()
var _box: Rect2 = Rect2()


## Under `ground`'s own drawing (it lies at the world's corner).
static func under(ground: Node2D) -> WarnFills:
	var f: WarnFills = WarnFills.new()
	f.name = &"Fills"
	f.show_behind_parent = true
	f.visible = false
	f._mat.shader = SHADER
	f._mat.set_shader_parameter(&"ink", BossFightView.FILL)
	f.material = f._mat
	ground.add_child(f)
	return f


## `own` are to be drawn, `others` are by somebody else: x, y, how far each is full (px).
func fill(own: Array[Vector3], others: Array[Vector3] = []) -> void:
	visible = not own.is_empty()
	if not visible:
		return
	var box: Rect2 = Rect2(own[0].x, own[0].y, 0.0, 0.0)
	for c: Vector3 in own:
		box = box.merge(Rect2(c.x - c.z, c.y - c.z, c.z * 2.0, c.z * 2.0))
	var all: PackedVector4Array = []
	for c: Vector3 in others:
		if all.size() < MOST and box.grow(c.z).has_point(Vector2(c.x, c.y)):
			all.append(Vector4(c.x, c.y, c.z, 0.0))
	var before: int = all.size()
	for c: Vector3 in own:
		if all.size() < MOST:
			all.append(Vector4(c.x, c.y, c.z, 0.0))
	if all != _all or before != _before:
		_all = all
		_before = before
		_mat.set_shader_parameter(&"others", before)
		_mat.set_shader_parameter(&"count", all.size())
		all = all.duplicate()
		all.resize(MOST)
		_mat.set_shader_parameter(&"circles", all)
	box = Rect2(box.position.floor(), box.size.ceil() + Vector2.ONE)
	if box != _box:
		_box = box
		queue_redraw()


func _draw() -> void:
	draw_rect(_box, Color.WHITE)
