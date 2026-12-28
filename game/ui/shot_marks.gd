class_name ShotMarks
extends Node2D
## docs/design/foes.md 2 (view only): a heretic out of the picture aims a shot at the local player (a crossbow, a root): an ember at the picture's
## edge on its side, with a point toward it, brighter until the shot leaves. The shot itself then flies into the picture.

const PLATE: Color = Color(0.098, 0.063, 0.059, 0.8)
const COLD: Color = Color8(0x7a, 0x2a, 0x1e)
const HOT: Color = Color8(0xff, 0xa8, 0x3c)
const RADIUS: float = 5.0
## PROVISIONAL (by eye): how near its line passes to count as aimed at the player (cosine), and how far past the shot's reach it still warns.
const AIM_COS: float = 0.9
const REACH_MORE_PX: float = 16.0

var foes: Array[HereticSim] = []  # Main._note_shots, every tick
## Where world px stand in the picture (View3D.on_screen); not set: no picture, no marks.
var eye: Callable = Callable()


func _init() -> void:
	name = &"ShotMarks"


func _process(_delta: float) -> void:
	var any: bool = eye.is_valid() and not foes.is_empty()
	if any or visible:
		visible = any
		queue_redraw()


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	for h: HereticSim in foes:
		var at: Vector2 = eye.call(h.pos)
		if not FriendMarks.seen(at, view):
			_mark(FriendMarks.edge(at, view).round(), (at - view / 2.0).normalized(), float(h.state_ticks) / maxi(h.telegraph(), 1))


## The heretics of `all` aiming a shot now that would pass by feet `feet`.
static func aiming_at(all: Array[HereticSim], feet: Vector2) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	for h: HereticSim in all:
		if h.kind not in [HereticSim.CROSSBOW, HereticSim.ROOT] or not h.telegraphing():
			continue
		var way: Vector2 = feet - h.pos
		if way.length() <= h.num("bolt_range_px") + REACH_MORE_PX and way.normalized().dot(h.attack_dir) >= AIM_COS:
			out.append(h)
	return out


func _mark(at: Vector2, way: Vector2, share: float) -> void:
	var glow: Color = COLD.lerp(HOT, clampf(share, 0.0, 1.0))
	var side: Vector2 = way.orthogonal() * 4.0
	var foot: Vector2 = at + way * (RADIUS - 1.0)
	var tip: Vector2 = at + way * (RADIUS + 6.0)
	draw_colored_polygon(PackedVector2Array([tip + way * 1.5, foot + side * 1.4, foot - side * 1.4]), PLATE)
	draw_circle(at, RADIUS + 1.0, PLATE)
	draw_colored_polygon(PackedVector2Array([tip, foot + side, foot - side]), glow)
	draw_circle(at, lerpf(1.5, RADIUS - 1.0, clampf(share, 0.0, 1.0)), glow)
