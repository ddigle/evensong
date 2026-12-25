class_name Lens3D
extends Control
## The miniature look over the 3D picture (lens.gdshader): soft toward the top and the bottom of the screen, a little darker in the corners.
## The blur reads the picture, which has to be copied first, with ever smaller copies of the copy: of a Surface's whole screen 3.5 ms (12-25).
## Its middle is sharp, so only the two soft bands are copied and drawn anew; over the middle lies only the dark of its corners.

## Where the top band ends and the bottom one begins (of the screen's height): where lens.gdshader's k is 0.
const TOP: float = 0.29
const BOTTOM: float = 0.76
## The copies reach this much further than the bands (px), and end on whole texels of their smaller copies.
const SPARE: int = 16
const WHOLE: int = 64

## The bands' material.
var soft: ShaderMaterial
## The copies, the top's and the bottom's.
var copies: Array[BackBufferCopy] = []
## What is drawn over the top band, the bottom one and the middle.
var rects: Array[ColorRect] = []
var _size: Vector2i = Vector2i.ZERO
var _seen: Vector2 = Vector2.ZERO
var _all: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS  # the window may change its size in the pause menu
	soft = _material("res://view3d/lens.gdshader")
	for i: int in 2:
		var c: BackBufferCopy = BackBufferCopy.new()
		c.copy_mode = BackBufferCopy.COPY_MODE_RECT
		copies.append(c)
		add_child(c)  # before what reads it
		_rect(soft)
	_rect(_material("res://view3d/lens_sharp.gdshader"))


static func _material(path: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(path) as Shader
	return m


func _rect(m: ShaderMaterial) -> void:
	var r: ColorRect = ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = m
	add_child(r)
	rects.append(r)


func _ready() -> void:
	_process(0.0)


func _process(_delta: float) -> void:
	var size_now: Vector2i = picture_px(get_viewport())
	var seen: Vector2 = get_viewport().get_visible_rect().size
	if size_now != _size or seen != _seen:
		_size = size_now
		_seen = seen
		_place()


## How large the picture of `v` is drawn (px). Not its texture's get_size(): with the window's stretch that says the scale once too often
## (4.7.2: 1920x1080 for 960x540).
static func picture_px(v: Viewport) -> Vector2i:
	return Vector2i((v.get_visible_rect().size * v.get_stretch_transform().get_scale()).round())


## Copies the whole picture at once, as it was before (bench_parts.gd weighs the two).
func copy_all(on: bool) -> void:
	_all = on
	_place()


func _place() -> void:
	var cut: Array[Rect2i] = bands(_size)
	for i: int in copies.size():
		copies[i].rect = Rect2(cut[i])
		copies[i].copy_mode = BackBufferCopy.COPY_MODE_RECT if not _all else BackBufferCopy.COPY_MODE_VIEWPORT if i == 0 else BackBufferCopy.COPY_MODE_DISABLED
	# on whole units of the HUD, or a line between two of them would be drawn by both or by none
	var ends: Vector2 = Vector2(ceilf(_seen.y * TOP), floorf(_seen.y * BOTTOM))
	var from: PackedFloat32Array = [0.0, ends.y, ends.x]
	var to: PackedFloat32Array = [ends.x, _seen.y, ends.y]
	for i: int in rects.size():
		rects[i].position = Vector2(0.0, from[i])
		rects[i].size = Vector2(_seen.x, to[i] - from[i])


## What is copied of a picture `px` large, in its own pixels: Godot 4.7.2 takes a BackBufferCopy's rect as it is, without the canvas's
## scale (renderer_canvas_render_rd.cpp, copy_back_buffer->rect).
static func bands(px: Vector2i) -> Array[Rect2i]:
	var top: int = mini(ceili((px.y * TOP + SPARE) / WHOLE) * WHOLE, px.y)
	var bottom: int = maxi(floori((px.y * BOTTOM - SPARE) / WHOLE) * WHOLE, 0)
	return [Rect2i(0, 0, px.x, top), Rect2i(0, bottom, px.x, px.y - bottom)]
