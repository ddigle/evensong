class_name TitleBack
extends Control
## R107 (화면 갈래): what lies behind the start menu: the oak village at night, a picture of the game itself (art/title/night.webp, taken by
## assets/concept/04-env/title/capture.gd), that drifts a little, with the altar's light breathing and fireflies over it. A picture and not the
## village itself, so that the menu is there at once and asks nothing of a small machine. Drawn at the window's own size, as the game is (View3D).

const PICTURE: Texture2D = preload("res://art/title/night.webp")
## PROVISIONAL (by eye, all of these): how far it drifts (of the view), and in how long.
const DRIFT: Vector2 = Vector2(0.018, 0.010)
const DRIFT_SEC: float = 46.0
## Where the altar's lamps are in the picture (0..1), and their light's reach (of the view's height).
const LAMPS_AT: Vector2 = Vector2(0.757, 0.70)
const LAMPS_REACH: float = 0.62
const FLIES: int = 26
## Behind the panels that fill the middle the picture is darker than behind the first screen.
const QUIET: Color = Color(0.42, 0.40, 0.46)

var _dim: float = 0.0  # 0 the first screen, 1 the others
var _to_dim: float = 0.0
var _time: float = 0.0
var _glow: GradientTexture2D
var _shade: GradientTexture2D
var _was_scale: Window.ContentScaleMode = Window.CONTENT_SCALE_MODE_VIEWPORT


func _init() -> void:
	name = &"TitleBack"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	_glow = _round(Color(1.0, 0.72, 0.36, 0.34), Color(1.0, 0.55, 0.2, 0.0))
	_shade = GradientTexture2D.new()
	_shade.gradient = Gradient.new()
	_shade.gradient.set_color(0, Color(0.02, 0.02, 0.05, 0.72))
	_shade.gradient.set_color(1, Color(0.02, 0.02, 0.05, 0.0))
	_shade.width = 64
	_shade.height = 4


func _enter_tree() -> void:
	_was_scale = get_window().content_scale_mode
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS


func _exit_tree() -> void:
	get_window().content_scale_mode = _was_scale


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Behind the first screen (`first`) or another.
func show_for(first: bool) -> void:
	_to_dim = 0.0 if first else 1.0
	if not is_inside_tree() or _time == 0.0:
		_dim = _to_dim


func _process(delta: float) -> void:
	_time += delta
	_dim = move_toward(_dim, _to_dim, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	var tone: Color = Color.WHITE.lerp(QUIET, _dim)
	var r: Rect2 = picture_rect(size, _time)
	draw_texture_rect(PICTURE, r, false, tone)
	var breath: float = 1.0 + 0.10 * sin(_time * 2.3) + 0.05 * sin(_time * 7.1)
	var reach: Vector2 = Vector2.ONE * size.y * LAMPS_REACH * (1.0 + 0.02 * sin(_time * 5.3))
	draw_texture_rect(_glow, Rect2(r.position + LAMPS_AT * r.size - reach / 2.0, reach), false, Color(tone, breath * (1.0 - 0.5 * _dim)))
	for i: int in FLIES:
		_draw_fly(i, r, tone)
	draw_texture_rect(_shade, Rect2(Vector2.ZERO, Vector2(size.x * 0.52, size.y)), false, Color(1, 1, 1, 1.0 - _dim))


## Where the picture lies in a view of `view` px at second `t`: over all of it, whatever its shape, with room for the drift.
static func picture_rect(view: Vector2, t: float) -> Rect2:
	var of: Vector2 = PICTURE.get_size()
	var whole: Vector2 = of * maxf(view.x / of.x, view.y / of.y)
	whole *= 1.0 + 2.0 * maxf(DRIFT.x, DRIFT.y)
	var turn: float = t * TAU / DRIFT_SEC
	return Rect2((view - whole) / 2.0 + Vector2(sin(turn), sin(turn * 2.0) * 0.5) * DRIFT * view, whole)


func _draw_fly(i: int, r: Rect2, tone: Color) -> void:
	var a: float = WangTable.hash01(i, 11)
	var b: float = WangTable.hash01(i, 23)
	var at: Vector2 = Vector2(a + 0.03 * sin(_time * (0.23 + b * 0.3) + a * 40.0), 0.34 + b * 0.62 + 0.025 * sin(_time * (0.31 + a * 0.3) + b * 40.0))
	var on: float = maxf(0.0, sin(_time * (0.5 + a * 0.6) + b * 30.0))
	var px: Vector2 = Vector2.ONE * (0.75 + 0.5 * b)
	draw_rect(Rect2(r.position + at * r.size, px), Color(1.0, 0.86, 0.45, on * 0.9) * Color(tone, 1.0))


static func _round(inner: Color, outer: Color) -> GradientTexture2D:
	var g: GradientTexture2D = GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, inner)
	g.gradient.set_color(1, outer)
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	return g
