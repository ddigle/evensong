class_name ShotMarks
extends Node2D
## docs/design/foes.md 2 (view only): a heretic out of the picture aims a shot at the local player (a crossbow, a root): an ember at the picture's
## edge on its side, with a point toward it, brighter until the shot leaves. The shot itself then flies into the picture.

## PROVISIONAL (by eye): its colours and size.
const PLATE: Color = Color(0.098, 0.063, 0.059, 0.8)
const COLD: Color = Color8(0x7a, 0x2a, 0x1e)
const HOT: Color = Color8(0xff, 0xa8, 0x3c)
const RADIUS: float = 5.0
## PROVISIONAL: how near the player's feet a shot's line passes to be his to dodge (px: half a body and a step; a friend beside him is farther off),
## and how far past the shot's reach it still warns.
const NEAR_PX: float = 14.0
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
		var mark: Vector2 = mark_at(at, view)
		if mark != Vector2.INF:
			_mark(mark, (at - view / 2.0).normalized(), float(h.state_ticks) / maxi(h.telegraph(), 1))


## Where the ember of a foe at `at` in the picture stands: at the edge on its side (INF: it is seen, no ember).
static func mark_at(at: Vector2, view: Vector2) -> Vector2:
	return Vector2.INF if FriendMarks.seen(at, view) else FriendMarks.edge(at, view).round()


## The heretics of `all` whose shot, aimed now, would come by feet `feet` on `data`: near enough to its line, in its reach, nothing between.
static func aiming_at(all: Array[HereticSim], feet: Vector2, data: WorldData) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	for h: HereticSim in all:
		if _shoots(h) and h.pos.distance_to(feet) <= h.num("bolt_range_px") + REACH_MORE_PX and _dirs(h).any(func(dir: Vector2) -> bool:
				return (feet - h.pos).dot(dir) > 0.0 and absf((feet - h.pos).cross(dir)) <= NEAR_PX) \
				and Combat.line_clear(data, Combat.body_point(h.pos), Combat.body_point(feet)):
			out.append(h)
	return out


## A shot of its attack is still to come: while it aims, and an elite crossbow until its last bolt.
static func _shoots(h: HereticSim) -> bool:
	if h.kind != HereticSim.CROSSBOW and h.kind != HereticSim.ROOT:
		return false
	return h.telegraphing() or (h.alive() and not h.stunned() and h.state == HereticSim.State.ATTACK
		and h.state_ticks < h.telegraph() + (h.blows() - 1) * h.num_i("elite_gap"))


static func _dirs(h: HereticSim) -> Array[Vector2]:
	if h.kind == HereticSim.ROOT:
		return Arena.spit_dirs(h)
	return [h.attack_dir]


func _mark(at: Vector2, way: Vector2, share: float) -> void:
	var glow: Color = COLD.lerp(HOT, clampf(share, 0.0, 1.0))
	var side: Vector2 = way.orthogonal() * 4.0
	var foot: Vector2 = at + way * (RADIUS - 1.0)
	var tip: Vector2 = at + way * (RADIUS + 6.0)
	draw_colored_polygon(PackedVector2Array([tip + way * 1.5, foot + side * 1.4, foot - side * 1.4]), PLATE)
	draw_circle(at, RADIUS + 1.0, PLATE)
	draw_colored_polygon(PackedVector2Array([tip, foot + side, foot - side]), glow)
	draw_circle(at, lerpf(1.5, RADIUS - 1.0, clampf(share, 0.0, 1.0)), glow)
