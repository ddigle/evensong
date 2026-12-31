class_name ShotMarks
extends Node2D
## docs/design/foes.md 2 (view only): a heretic out of the picture aims a shot at the local player (a crossbow, a root): an ember at the picture's
## edge on its side, with a point toward it, brighter until the shot leaves. The shot itself then flies into the picture.
## And the elites that a talent tells him of (Talents.HIDDEN), out of the picture as well: a star in place of the ember, the nearest STARS of them.
## Who has just noticed him out there (Woken): the ember's point alone, for a moment.

## PROVISIONAL (by eye, on the desktop: the smallest that reads at night and in a cave): its colours and size.
const PLATE: Color = Color(0.098, 0.063, 0.059, 0.9)
const COLD: Color = Color8(0xb8, 0x43, 0x2f)
const HOT: Color = Color8(0xff, 0xa8, 0x3c)
const RIM: Color = Color8(0xf4, 0xb8, 0x86)
const RADIUS: int = 7
const POINT: int = 6
## How high over its feet a foe's chest is (px), and what `picture` is asked for in place of a share of the aiming: an elite's star, the point alone.
const CHEST_PX: float = 18.0
const STAR: float = -1.0
const NOTICED: float = -2.0
## Its picture is drawn once for each of so many ways and steps of the aiming.
const WAYS: int = 32
const STEPS: int = 6
const STARS: int = 3
## How far in from the picture's edges they stand: beside, above (the bars), below (over the line that says why a key was refused).
const FREE_SIDE: float = 16.0
const FREE_TOP: float = 54.0
const FREE_BOTTOM: float = 72.0
## The effects begin so much lower in the turned look, under R's key (SkillRow): the embers stand as far under the first of them as elsewhere.
const FREE_TOP_APART: float = 76.0
const APART: float = RADIUS * 2.0 + 3.0
## The player that near the picture's edge: they stand this far from him instead, and never nearer the edge than EDGE.
const FROM_ME: float = 24.0
const EDGE: float = 14.0
## PROVISIONAL: how near the player's feet a shot's line passes to be his to dodge (px: half a body and a step; a friend beside him is farther off),
## and how far past the shot's reach it still warns.
const NEAR_PX: float = 14.0
const REACH_MORE_PX: float = 16.0

var foes: Array[HereticSim] = []  # Main._note_shots, every tick
var elites: Array[HereticSim] = []  # Main._watch_talents, the nearest first
var woken: Woken = Woken.new()  # Main._note_shots, every tick
## Where world px stand in the picture (View3D.on_screen); not set: no picture, no marks.
var eye: Callable = Callable()
## The local player's feet (world px), and what of the picture the slots cover: who stands behind them is not seen.
var me: Vector2 = Vector2.ZERO
var bar: Rect2 = Rect2()
static var _pictures: Dictionary[int, ImageTexture] = {}


func _init() -> void:
	name = &"ShotMarks"


func _process(_delta: float) -> void:
	var any: bool = eye.is_valid() and not (foes.is_empty() and elites.is_empty() and woken.foes.is_empty())
	if any or visible:
		visible = any
		queue_redraw()


func _draw() -> void:
	if not eye.is_valid():
		return
	var view: Vector2 = get_viewport_rect().size
	var from: Vector2 = eye.call(me)
	var hidden: Array[HereticSim] = told(view)
	var at: PackedVector2Array = []
	for h: HereticSim in hidden:
		at.append(_there(h))
	var marks: PackedVector2Array = marks_at(at, from, view)
	for i: int in marks.size():
		var share: float = float(hidden[i].state_ticks) / maxi(hidden[i].telegraph(), 1) if foes.has(hidden[i]) else STAR
		draw_texture(picture(at[i] - from, share), marks[i] - Vector2.ONE * (RADIUS + POINT + 1))
	var points: Dictionary[HereticSim, Vector2] = points_in(hidden, marks, from, view)
	for h: HereticSim in points:
		draw_texture(picture(_there(h) - from, NOTICED), points[h] - Vector2.ONE * (RADIUS + POINT + 1), Color(1.0, 1.0, 1.0, woken.strength[h.id]))


## Who has a mark in a picture of size `view`: those about to shoot, then the elites that are not at that.
func told(view: Vector2) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	for h: HereticSim in foes:
		if _away(h, view):
			out.append(h)
	var stars: int = 0
	for h: HereticSim in elites:
		if stars < STARS and not foes.has(h) and _away(h, view):
			out.append(h)
			stars += 1
	return out


## Where the points to those that have noticed him stand: none for one of `hidden`, whose marks are at `marks`, nor beside another mark: one tells of all that way.
func points_in(hidden: Array[HereticSim], marks: PackedVector2Array, from: Vector2, view: Vector2) -> Dictionary[HereticSim, Vector2]:
	var out: Dictionary[HereticSim, Vector2] = {}
	var taken: Array = Array(marks)
	for h: HereticSim in woken.foes:
		var at: Vector2 = marks_at([_there(h)], from, view)[0]
		if not hidden.has(h) and not taken.any(func(t: Vector2) -> bool: return t.distance_to(at) < APART):
			taken.append(at)
			out[h] = at
	return out


## Whether nothing of `h` is in the picture, neither its waist nor its chest: below the picture's edge the feet are out before the head is (Woken). No picture: no.
func out_of_it(h: HereticSim) -> bool:
	if not eye.is_valid() or not is_inside_tree():
		return false
	var view: Vector2 = get_viewport_rect().size
	var chest: Vector2 = eye.call(h.pos, CHEST_PX)
	return _away(h, view) and not seen(chest, view, bar)


func _away(h: HereticSim, view: Vector2) -> bool:
	return not seen(_there(h), view, bar)


func _there(h: HereticSim) -> Vector2:
	return eye.call(h.pos)


## Whether who stands at `at` in the picture is seen: in it, and not behind the slots (`covered`).
static func seen(at: Vector2, view: Vector2, covered: Rect2) -> bool:
	return FriendMarks.seen(at, view) and not covered.has_point(at)


## Where the embers of the foes at `at` in the picture stand: on the way from the player at `from` to each, at the edge of what is kept free for them,
## moved along it until they are APART.
static func marks_at(at: PackedVector2Array, from: Vector2, view: Vector2) -> PackedVector2Array:
	var top: float = FREE_TOP_APART if SkillRow.on() else FREE_TOP
	var free: Rect2 = Rect2(FREE_SIDE, top, view.x - FREE_SIDE * 2.0, view.y - top - FREE_BOTTOM)
	var me_in: Vector2 = from.clamp(Vector2.ONE * EDGE, view - Vector2.ONE * EDGE)
	free = free.merge(Rect2(me_in, Vector2.ZERO).grow(FROM_ME)).intersection(Rect2(Vector2.ZERO, view).grow(-EDGE))
	var along: PackedFloat32Array = []
	for a: Vector2 in at:
		along.append(_along(free, _leaves(free, me_in, a - from)))
	var order: Array = range(at.size())
	order.sort_custom(func(i: int, j: int) -> bool: return along[i] < along[j] if along[i] != along[j] else i < j)
	var round_: float = (free.size.x + free.size.y) * 2.0
	for pass_: int in 12:
		for k: int in order.size():
			var i: int = order[k]
			var j: int = order[(k + 1) % order.size()]
			var gap: float = along[j] - along[i] + (round_ if k == order.size() - 1 else 0.0)
			if i != j and gap < APART:
				along[i] -= (APART - gap) / 2.0
				along[j] += (APART - gap) / 2.0
	var out: PackedVector2Array = []
	for s: float in along:
		out.append(_on(free, fposmod(s, round_)).round())
	return out


## Where the way `way` from `from` in rect `r` leaves it.
static func _leaves(r: Rect2, from: Vector2, way: Vector2) -> Vector2:
	var k: float = INF
	if absf(way.x) > 0.001:
		k = minf(k, ((r.end.x if way.x > 0.0 else r.position.x) - from.x) / way.x)
	if absf(way.y) > 0.001:
		k = minf(k, ((r.end.y if way.y > 0.0 else r.position.y) - from.y) / way.y)
	return from + way * maxf(k, 0.0) if k < INF else Vector2(from.x, r.end.y)


## How far round `r` its edge point `p` lies, from the corner above at the left, by the top; and the point so far round.
static func _along(r: Rect2, p: Vector2) -> float:
	var q: Vector2 = p - r.position
	if q.y <= 0.01:
		return q.x
	if q.x >= r.size.x - 0.01:
		return r.size.x + q.y
	if q.y >= r.size.y - 0.01:
		return r.size.x * 2.0 + r.size.y - q.x
	return (r.size.x + r.size.y) * 2.0 - q.y


static func _on(r: Rect2, s: float) -> Vector2:
	if s <= r.size.x:
		return r.position + Vector2(s, 0.0)
	if s <= r.size.x + r.size.y:
		return r.position + Vector2(r.size.x, s - r.size.x)
	if s <= r.size.x * 2.0 + r.size.y:
		return r.position + Vector2(r.size.x * 2.0 + r.size.y - s, r.size.y)
	return r.position + Vector2(0.0, (r.size.x + r.size.y) * 2.0 - s)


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
	return Arena.spit_dirs(h) if h.kind == HereticSim.ROOT else Arena.shot_dirs(h)  # a named elite's fan too


## The ember pointing `way`, `share` of the aiming over: whole px, a dark edge round it, a bright rim, and a heart that grows. STAR, NOTICED: another.
static func picture(way: Vector2, share: float) -> ImageTexture:
	var turn: int = posmod(roundi(way.angle() / TAU * WAYS), WAYS)
	var step: int = clampi(int(share * STEPS), 0, STEPS - 1) if share >= 0.0 else STEPS if share == STAR else STEPS + 1
	var key: int = turn * (STEPS + 2) + step
	if not _pictures.has(key):
		var way_: Vector2 = Vector2.RIGHT.rotated(TAU * turn / WAYS)
		var image: Image = _pointer(way_) if share == NOTICED else _drawn(way_, float(step) / (STEPS - 1) if step < STEPS else STAR)
		_pictures[key] = ImageTexture.create_from_image(image)
	return _pictures[key]


static func _drawn(way: Vector2, share: float) -> Image:
	var c: int = RADIUS + POINT + 1
	var img: Image = Image.create_empty(c * 2 + 1, c * 2 + 1, false, Image.FORMAT_RGBA8)
	var glow: Color = COLD.lerp(HOT, share) if share >= 0.0 else DustView.MARK
	for y: int in range(-c, c + 1):
		for x: int in range(-c, c + 1):
			var p: Vector2 = Vector2(x, y)
			var tone: Color = Color.TRANSPARENT
			if _in_shape(p, way):
				var r: float = p.length()
				if r > RADIUS + 0.4:
					tone = glow
				elif r > RADIUS - 0.7:
					tone = RIM if share >= 0.0 else glow.darkened(0.3)
				elif share < 0.0:
					tone = DustView.STAR_LIGHT if absi(x) + absi(y) <= 1 else glow if absi(x) * absi(y) <= 1 and absi(x) + absi(y) <= 4 else PLATE
				else:
					tone = glow if r <= lerpf(2.4, RADIUS - 1.6, share) else PLATE
			elif [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].any(func(d: Vector2) -> bool: return _in_shape(p + d, way)):
				tone = PLATE
			img.set_pixel(x + c, y + c, tone)
	return img


static func _in_shape(p: Vector2, way: Vector2) -> bool:
	var t: float = p.dot(way)
	return p.length() <= RADIUS + 0.4 or t >= 4.0 and t <= RADIUS + POINT and absf(p.cross(way)) <= (RADIUS + POINT - t) * 0.6 + 0.3


## The point alone, where the ember's is, notched behind: it lights up as the ember comes to it.
static func _pointer(way: Vector2) -> Image:
	var c: int = RADIUS + POINT + 1
	var img: Image = Image.create_empty(c * 2 + 1, c * 2 + 1, false, Image.FORMAT_RGBA8)
	for y: int in range(-c, c + 1):
		for x: int in range(-c, c + 1):
			var p: Vector2 = Vector2(x, y)
			var tone: Color = Color.TRANSPARENT
			if _in_point(p, way):
				tone = COLD.lerp(HOT, 0.35)
			elif [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].any(func(d: Vector2) -> bool: return _in_point(p + d, way)):
				tone = PLATE
			img.set_pixel(x + c, y + c, tone)
	return img


static func _in_point(p: Vector2, way: Vector2) -> bool:
	var t: float = p.dot(way)
	var off: float = absf(p.cross(way))
	return t <= RADIUS + POINT and off <= (RADIUS + POINT - t) * 0.6 + 0.3 and t >= RADIUS - 3.0 + maxf(3.0 - off, 0.0)
