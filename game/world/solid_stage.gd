class_name SolidStage
extends CanvasGroup
## R93: what of the solid models (SolidArt) goes by the camera, one per map: which side each shows, and where what hangs on it lies (the mill's
## sails, a chimney's smoke, a lamp's light, an altar's flames). Runs after the camera (PlayerCamera's process_priority is 1), only on a frame its
## whole px changed, only for what is near the screen, and not at all while the map is hidden.
##
## Itself it is the layer of their shadows: the children are drawn opaque and the group once over them, so two shadows never darken twice.
## GameWorld puts it over the ground and what lies on it, under everything that stands.

## How far outside the screen a foot can be while something of its solid shows (px: the oak, 183 px tall and 204 wide). PROVISIONAL (measured on the art).
const REACH_X: float = 130.0
const REACH_UP: float = 60.0
const REACH_DOWN: float = 200.0
const GROUP_SHADER: String = """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 shade;

void fragment() {
	COLOR = vec4(shade.rgb, shade.a * step(0.5, textureLod(screen_texture, SCREEN_UV, 0.0).a) * COLOR.a);
}
"""


## One thing that turns with the camera. `spec` null: only a point that things hang on.
class Seen:
	var spec: SolidArt.Spec
	var sprite: Sprite2D
	var foot: Vector2 = Vector2.ZERO
	var view: Vector2i = Vector2i(-1, -1)
	## (K, B) as drawn now: the view's own, so what hangs on it sits on the picture.
	var lean: Vector2 = Vector2(0.0, SolidArt.B_MID)
	var phase: int = 0
	var phase_at: float = 0.0
	var hung: Array[Hung] = []
	## Called each time `lean` changed (nobody: an invalid one).
	var turned: Callable = Callable()

	## `node` keeps to the point `at` (x, y on the ground from the foot, z up; px). A Sprite2D and a chimney's smoke stand at (x, y) by their own
	## position already (their place in the y-sort): they are drawn `rest` px off it (a sprite: its offset) and moved by the height alone.
	func hang(node: Node2D, at: Vector3, rest: Vector2 = Vector2.ZERO) -> void:
		var h: Hung = Hung.new()
		h.node = node
		h.at = at
		h.rest = (node as Sprite2D).offset if node is Sprite2D else rest
		hung.append(h)
		_place(h)

	func _place(h: Hung) -> void:
		var up: Vector2 = Vector2(lean.x * h.at.z, -lean.y * h.at.z).round()
		if h.node is Sprite2D:
			(h.node as Sprite2D).offset = h.rest + up
		elif h.node is VillageSmoke:
			(h.node as VillageSmoke).lift = h.rest + up
		else:
			h.node.position = foot + Vector2(h.at.x, h.at.y) + up

	func turn(off: Vector2) -> void:
		if spec == null:
			lean = SolidArt.lean_at(off)
		else:
			var v: Vector2i = SolidArt.view_of(spec, off)
			if v == view:
				return
			view = v
			lean = spec.lean_of(v)
			if sprite != null:
				sprite.frame = SolidArt.frame_of(spec, v, phase)
		for h: Hung in hung:
			_place(h)
		if turned.is_valid():
			turned.call()


class Hung:
	var node: Node2D
	var at: Vector3
	var rest: Vector2


## The camera's middle that was last looked from (whole px; INF: never).
var center: Vector2 = Vector2.INF
## The canvas's darkness (CanvasModulate) that the shining pixels are drawn against; null: none.
var darkness: CanvasModulate
var _seen: Array[Seen] = []
## R96: goes up whenever something came or went (view3d/solids3d.gd follows the list).
var revision: int = 0
var _near_lively: Array[Seen] = []  # with phases, near the screen
## Test only: how often things were turned.
var looks: int = 0


func _init() -> void:
	name = &"Solids"
	process_priority = 2
	light_mask = 0  # a canvas item takes 15 lights and this one covers the map; near black, it would show none
	fit_margin = 0.0
	clear_margin = 0.0
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = GROUP_SHADER
	m.set_shader_parameter(&"shade", Color(SolidArt.SHADOW, SolidArt.SHADOW_ALPHA))
	material = m


## A sprite of solid `key` with its foot on world px `foot`, `sort` px later in the y-sort, turned by this stage once added. The caller puts it into
## the tree; `parent_at`: where its parent lies.
func make(key: StringName, foot: Vector2, sort: float = 0.0, parent_at: Vector2 = Vector2.ZERO) -> Seen:
	return dress(Sprite2D.new(), key, foot, sort, parent_at)


## The same with sprite `sp`, which may have shown something else.
func dress(sp: Sprite2D, key: StringName, foot: Vector2, sort: float = 0.0, parent_at: Vector2 = Vector2.ZERO) -> Seen:
	var s: SolidArt.Spec = SolidArt.spec(key)
	sp.frame = 0
	sp.texture = SolidArt.texture(key)
	sp.material = SolidArt.material(key)
	sp.hframes = s.nk
	sp.vframes = s.nb * s.phases
	sp.centered = false
	sp.offset = Vector2(-s.foot) - Vector2(0.0, sort)
	sp.position = foot + Vector2(0.0, sort) - parent_at
	sp.light_mask = Config.LIGHT_LAYER_WORLD
	sp.frame = SolidArt.frame_of(s, Vector2i((s.nk - 1) / 2, (s.nb - 1) / 2))
	var e: Seen = Seen.new()
	e.spec = s
	e.sprite = sp
	e.foot = foot
	if s.phases > 1:
		e.phase_at = WangTable.hash01(int(foot.x), int(foot.y)) * s.phases
	add(e)
	return e


## A point on the ground that lights or smoke hang on (no picture).
func make_point(foot: Vector2) -> Seen:
	var e: Seen = Seen.new()
	e.foot = foot
	add(e)
	return e


func add(e: Seen) -> void:
	revision += 1
	_seen.append(e)
	if center != Vector2.INF:
		e.turn(e.foot - center)
		if e.spec != null and e.spec.phases > 1 and _near(e.foot, get_viewport_rect().size if is_inside_tree() else Vector2.ZERO):
			_near_lively.append(e)


## Everything that turns here (not to be changed).
func all() -> Array[Seen]:
	return _seen


func drop(e: Seen) -> void:
	revision += 1
	_seen.erase(e)
	_near_lively.erase(e)


## The shadow of solid `key` standing on `foot` (null: it throws none); the caller frees or hides it with the solid.
func shadow(key: StringName, foot: Vector2) -> Sprite2D:
	var tex: Texture2D = SolidArt.shadow_texture(key)
	if tex == null:
		return null
	var s: Sprite2D = Sprite2D.new()
	s.name = "Shadow"
	s.texture = tex
	s.material = SolidArt.shadow_material()
	s.centered = false
	s.offset = Vector2(-SolidArt.spec(key).shadow_foot)
	s.position = foot
	s.light_mask = 0
	add_child(s)
	return s


func _notification(what: int) -> void:
	# READY too: the engine turns _process on just before it, and a hidden dungeon's darkness then ruled the surface's shining pixels
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY:
		set_process(is_visible_in_tree())


func _process(_delta: float) -> void:
	SolidArt.set_dark(darkness.color if darkness != null and darkness.visible else Color.WHITE)
	look_from(_camera_middle())
	step(Time.get_ticks_msec())


## The middle of what the screen shows (world px), without the camera's shake.
func _camera_middle() -> Vector2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return get_viewport().get_canvas_transform().affine_inverse() * (get_viewport_rect().size / 2.0)
	var pc: PlayerCamera = cam as PlayerCamera
	return cam.global_position - (pc.shake if pc != null else Vector2.ZERO)


## Turns what is near the screen for a camera whose middle is `at`.
func look_from(at: Vector2) -> void:
	at = at.round()
	if at == center:
		return
	center = at
	looks += 1
	var view: Vector2 = get_viewport_rect().size
	_near_lively.clear()
	for e: Seen in _seen:
		if _near(e.foot, view):
			e.turn(e.foot - at)
			if e.spec != null and e.spec.phases > 1:
				_near_lively.append(e)


func _near(foot: Vector2, view: Vector2) -> bool:
	return absf(foot.x - center.x) <= view.x / 2.0 + REACH_X and foot.y >= center.y - view.y / 2.0 - REACH_UP \
		and foot.y <= center.y + view.y / 2.0 + REACH_DOWN


## The phases (washing, hens, the boat, sails, flames) as they stand `ms` milliseconds in.
func step(ms: int) -> void:
	for e: Seen in _near_lively:
		var p: int = int(ms * e.spec.fps / 1000.0 + e.phase_at) % e.spec.phases
		if p != e.phase:
			e.phase = p
			if e.view.x >= 0:
				e.sprite.frame = SolidArt.frame_of(e.spec, e.view, p)
