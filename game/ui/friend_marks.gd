class_name FriendMarks
extends Node2D
## R107 (화면 갈래, view only): a friend who lies down on this map has a small lamp that goes out, with a point toward them: out of sight at the picture's
## edge on their side, in sight over them, over all that is drawn there (with five players' skills about, in three pictures of ten nobody was seen to lie
## there: beside the boss, the bar covered). Its rim runs down with the time they have left and it beats faster near the end.
## One on their feet out of sight has a small point there, of their bar's colour, that beats as the bar does when they are low: which way the others are.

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
## PROVISIONAL (by eye): how long and how broad the point of one on their feet is, and how near to another mark it is left out (a crowd that way needs one).
const POINT: Vector2 = Vector2(6.0, 8.0)
const APART: float = 14.0
const LAST_SHARE: float = 0.3  # of the time left: it beats twice as fast

var friends: Array[Player] = []  # on the local player's map (Main._note_friends_down, every tick): who lies there
var standing: Array[Player] = []  # and who does not
## Where world px stand in the picture (View3D.on_screen); not set: no picture, no marks.
var eye: Callable = Callable()
var hung: Callable = Callable()  # and what hangs over somebody there (View3D.hung)
var _time: float = 0.0


func _init() -> void:
	name = &"FriendMarks"


func _process(delta: float) -> void:
	_time += delta
	var any: bool = eye.is_valid() and not (friends.is_empty() and standing.is_empty())
	if any or visible:
		visible = any
		queue_redraw()


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	var points: Dictionary[Player, Vector2] = points_in(view)
	for p: Player in points:
		var beat: int = CombatView.friend_beat(p.vitals.hp, Time.get_ticks_msec())
		point(self, points[p], (points[p] - view / 2.0).normalized(), HpBar.ALLY[0].lerp(CombatView.friend_low, float(beat) / CombatView.FRIEND_BEATS))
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


## Where in a picture of size `view` the points of those on their feet stand: who is low first, then who is nearer; none where another mark is.
func points_in(view: Vector2) -> Dictionary[Player, Vector2]:
	var away: Dictionary[Player, Vector2] = {}
	for p: Player in standing:
		if is_instance_valid(p):
			var at: Vector2 = eye.call(p.position)
			if not seen(at, view):
				away[p] = at
	var order: Array[Player] = away.keys()
	order.sort_custom(func(a: Player, b: Player) -> bool:
		var low: bool = a.vitals.hp <= LowHp.AT
		return low if low != (b.vitals.hp <= LowHp.AT) else away[a].distance_squared_to(view / 2.0) < away[b].distance_squared_to(view / 2.0))
	var taken: PackedVector2Array = PackedVector2Array()
	for p: Player in friends:
		if is_instance_valid(p):
			var at: Vector2 = eye.call(p.position)
			if not seen(at, view):
				taken.append(edge(at, view))
	var out: Dictionary[Player, Vector2] = {}
	for p: Player in order:
		var on: Vector2 = edge(away[p], view).round()
		if not Array(taken).any(func(t: Vector2) -> bool: return t.distance_to(on) < APART):
			taken.append(on)
			out[p] = on
	return out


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


## The point drawn on `on`, `tone`, so much of it (`share`: ShotMarks has it too, for a foe that has noticed him).
static func point(on: CanvasItem, at: Vector2, way: Vector2, tone: Color, share: float = 1.0) -> void:
	var side: Vector2 = way.orthogonal() * POINT.y / 2.0
	var back: Vector2 = at - way * POINT.x / 2.0
	var tip: Vector2 = at + way * POINT.x / 2.0
	var notch: Vector2 = back + way * POINT.x * 0.3
	on.draw_colored_polygon(PackedVector2Array([tip + way * 2.0, back + side * 1.4 - way, back - side * 1.4 - way]), Color(PLATE, PLATE.a * share))
	on.draw_colored_polygon(PackedVector2Array([tip, back + side, notch]), Color(tone, tone.a * share))
	on.draw_colored_polygon(PackedVector2Array([tip, notch, back - side]), Color(tone, tone.a * share))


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
