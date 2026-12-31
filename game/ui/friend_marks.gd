class_name FriendMarks
extends Node2D
## R107 (화면 갈래, view only): a friend who lies down on this map has a small lamp that goes out, with a point toward them: out of sight at the picture's
## edge on their side, in sight over them, over all that is drawn there (with five players' skills about, in three pictures of ten nobody was seen to lie
## there: beside the boss, the bar covered). Its rim runs down with the time they have left and it beats faster near the end.

const LAMP: PackedStringArray = [
	"...o...",
	"..oh...",
	"..ohho.",
	".ohwho.",
	".ohwwo.",
	".oowoo.",
	"..ooo..",
]
const COLOURS: Dictionary[String, Color] = {"o": Color8(0xbf, 0x5e, 0x3d), "h": Color8(0xf6, 0xbd, 0x13), "w": Color8(0xf9, 0xed, 0xd5)}
const PLATE: Color = Color(0.098, 0.063, 0.059, 0.86)
const RADIUS: float = 8.5
## PROVISIONAL (by eye): how far in from the picture's edges it stays, clear of the bars, the hotbar and the prompt over it, and how near the edge a friend is still seen.
const INSET: Vector2 = Vector2(16.0, 54.0)
const SEEN_INSET: float = 6.0
const TIP: float = RADIUS + 6.5  # as far as its point goes
## PROVISIONAL (by eye): how far its point stays over the bar of a friend in sight (CombatView.DOWN_BAR_Y), or over their name while that shows (HeadName).
const GAP: float = 2.0
const BEAT_SEC: float = 1.1
const LAST_SHARE: float = 0.3  # of the time left: it beats twice as fast

var friends: Array[Player] = []  # on the local player's map (Main._note_friends_down, every tick)
## Where world px stand in the picture (View3D.on_screen); not set: no picture, no marks.
var eye: Callable = Callable()
var hung: Callable = Callable()  # and what hangs over somebody there (View3D.hung)
var _time: float = 0.0


func _init() -> void:
	name = &"FriendMarks"


func _process(delta: float) -> void:
	_time += delta
	var any: bool = eye.is_valid() and not friends.is_empty()
	if any or visible:
		visible = any
		queue_redraw()


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	for p: Player in friends:
		if not is_instance_valid(p):
			continue
		var at: Vector2 = eye.call(p.position)
		var left: float = clampf(1.0 - float(p.vitals.life_ticks) / Config.DOWN_TICKS, 0.0, 1.0)
		if seen(at, view):
			var on: Vector2 = over(top_of(p), view)
			_mark(on, on.direction_to(at), left)
		else:
			_mark(edge(at, view).round(), (at - view / 2.0).normalized(), left)


static func seen(at: Vector2, view: Vector2) -> bool:
	return Rect2(Vector2.ZERO, view).grow(-SEEN_INSET).has_point(at)


## Where what is over `p`, a friend in sight, ends: their name while it shows, else their bar.
func top_of(p: Player) -> Vector2:
	if p.head_name != null and p.head_name.visible:
		return hung.call(p.position, Cards3D.head(), p.head_name.top())
	return hung.call(p.position, float(-CombatView.DOWN_BAR_Y), 1.0 - CombatView.DOWN_BAR_Y)


## Where the mark of a friend in sight hangs over what ends at `top`; whole in the picture.
static func over(top: Vector2, view: Vector2) -> Vector2:
	var in_it: float = RADIUS + 1.0
	return (top - Vector2(0.0, TIP + GAP)).round().clamp(Vector2.ONE * in_it, view - Vector2.ONE * in_it)


## Where the line from the picture's middle to `at` leaves the part of it that is kept free for a mark.
static func edge(at: Vector2, view: Vector2) -> Vector2:
	var way: Vector2 = at - view / 2.0
	var half: Vector2 = view / 2.0 - INSET
	var k: float = minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
	return view / 2.0 + way * minf(k, 1.0)


func _mark(at: Vector2, way: Vector2, left: float) -> void:
	var beat: float = 0.5 + 0.5 * sin(_time * TAU / BEAT_SEC * (2.0 if left < LAST_SHARE else 1.0))
	var tip: Vector2 = at + way * (TIP - 1.5)
	var side: Vector2 = way.orthogonal() * 4.0
	var foot: Vector2 = at + way * (RADIUS - 1.0)
	draw_colored_polygon(PackedVector2Array([tip + way * 1.5, foot + side * 1.4, foot - side * 1.4]), PLATE)
	draw_colored_polygon(PackedVector2Array([tip, foot + side, foot - side]), HpBar.BLEED[1].lerp(HpBar.GOLD[0], beat))
	draw_circle(at, RADIUS, PLATE)
	draw_arc(at, RADIUS - 1.0, 0.0, TAU, 24, HpBar.LOST, 1.5)
	draw_arc(at, RADIUS - 1.0, -PI / 2.0, -PI / 2.0 + TAU * left, 24, HpBar.BLEED[0].lerp(HpBar.GOLD[0], beat), 1.5)
	for y: int in LAMP.size():
		for x: int in LAMP[y].length():
			if COLOURS.has(LAMP[y][x]):
				var c: Color = COLOURS[LAMP[y][x]]
				draw_rect(Rect2(at + Vector2(x - 3, y - 3), Vector2.ONE), Color(c, lerpf(0.55, 1.0, beat)))
