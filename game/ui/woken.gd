class_name Woken
extends RefCounted
## View only (docs/design/foes.md 2): the foes that have just noticed the player at this machine and are out of his picture: in the turned look (● R130) one in five wakes
## where he does not see it. Each is heard as it does (`woke`, Main), and ShotMarks points to it for a moment if it stays out. All of it is read off what the figures show
## (their state), so a session's guest has it for his own picture as the host has.

## PROVISIONAL (measured: newcomers' ten minutes alone in the turned look): of the foes that wake where nothing of them is seen seven in ten in the first dungeon and six in ten
## in the second are in the picture 0.3 s later. Those that still are not AFTER ticks have a mark (five and twenty in ten minutes, a pack's in one place) till they come in:
## LEAST ticks at least, or it only flashed, and MOST at most.
const AFTER: int = 18
const LEAST: int = 21
const MOST: int = 60
## PROVISIONAL: one that loses him and finds him again has no other mark within so many ticks: he knows of it.
const AGAIN: int = 300
## PROVISIONAL: so many ticks after he comes to a map, or gets up, whoever is awake there was so before (a guest is told of them bit by bit). Later one that is awake as
## it is first seen has only just come, and for him.
const SETTLES: int = 60
## PROVISIONAL (measured, the same plays): one that could strike in fewer ticks than these, both walking up, is not heard as it wakes: its own warning, louder, is next. Seven in
## ten that wake out of the picture in the first dungeon are crossbows, and wind a quarter of a second later; a hound growls after 0.9 s, a bloated one swells after 1.9.
const AHEAD: int = 24
## PROVISIONAL (by eye): how long it comes and goes (ticks).
const COMES: int = 3
const GOES: int = 8


class Notice:
	extends RefCounted
	var calm: bool = true  # as it was last seen
	var since: int = -1  # ticks since it noticed him, -1: not of late, or he has seen it
	var shown: int = -1  # and since its mark is there
	var told: int = AGAIN  # and since the last one
	var rest: int = AGAIN  # ticks it has minded nobody, till now
	var far: float = 0.0  # how far off it was as the mark came (px)
	var ends: int = MOST  # when the mark goes: soon after it is in the picture


## Those that have a mark now, and how much of it shows (by id). Who was nearest as his came is first, and stays it: were they put in order anew as they run, the marks would
## jump from one to another.
var foes: Array[HereticSim] = []
var strength: Dictionary[int, float] = {}
## Who has noticed him this tick, out of his picture, and is heard: of several the nearest, null: nobody. Not one that lost him and has him again within AGAIN, nor one that
## warns of its blow at once.
var woke: HereticSim = null
var _known: Dictionary[int, Notice] = {}
var _on: int = -1
var _ticks: int = 0  # since he is on it


## A tick: `all` on map `map` (one of the game's, -1: nobody is minded), the player's feet `me`, those of the others up there, and whether somebody is out of the
## picture (Callable(HereticSim) -> bool).
func step(all: Array[HereticSim], map: int, me: Vector2, others: Array[Vector2], away: Callable) -> void:
	foes.clear()
	strength.clear()
	woke = null
	if map != _on:
		_known.clear()
		_on = map
		_ticks = 0
	_ticks += 1
	if map < 0:
		return
	var here: Dictionary[int, Notice] = {}
	for h: HereticSim in all:
		var n: Notice = _known.get(h.id, null)
		if n == null:
			n = Notice.new()
			n.calm = _ticks > SETTLES or calm(h)
		here[h.id] = n
		_step(n, h, me, others, away)
		if n.since == 0 and n.rest >= AGAIN and not warns_soon(h, me) and (woke == null or h.pos.distance_squared_to(me) < woke.pos.distance_squared_to(me)):
			woke = h
		n.rest = mini(n.rest + 1, AGAIN) if n.calm else 0
		if n.shown >= 0:
			foes.append(h)
			strength[h.id] = minf(minf((n.shown + 1.0) / COMES, float(n.ends - n.shown) / GOES), 1.0)
	foes.sort_custom(func(a: HereticSim, b: HereticSim) -> bool:
		var by: float = here[a.id].far - here[b.id].far
		return by < 0.0 if by != 0.0 else a.id < b.id)
	_known = here


func _step(n: Notice, h: HereticSim, me: Vector2, others: Array[Vector2], away: Callable) -> void:
	var was: bool = n.calm
	n.calm = calm(h)
	n.told = mini(n.told + 1, AGAIN)
	if n.calm or h.state == HereticSim.State.EDGE:  # there it only waits for him to leave the light
		n.since = -1
		if n.shown < 0 or not h.alive():
			n.shown = -1
			return
	elif was and h.state != HereticSim.State.HURT and n.told >= AGAIN and comes_for(h.pos, me, others):  # one that is struck: whoever did it knows
		n.since = 0
	elif n.since >= 0:
		n.since += 1
	if n.shown >= 0:
		n.shown += 1
		n.told = 0
		if n.since < 0 or not away.call(h):  # it has lost him, or is in: no longer than it must
			n.ends = mini(n.ends, maxi(n.shown + GOES, LEAST))
		if n.shown >= n.ends:
			n.shown = -1
			n.since = -1
	elif n.since >= 0 and not away.call(h):
		n.since = -1
	elif n.since >= AFTER:
		n.shown = 0
		n.far = h.pos.distance_to(me)
		n.told = 0
		n.ends = MOST


## It minds nobody: a dead one, one at its place, on its way there or on its round.
static func calm(h: HereticSim) -> bool:
	return not h.alive() or h.state in [HereticSim.State.IDLE, HereticSim.State.RETURN]


## Whether `h`, after him at `me`, can be where it strikes from within AHEAD ticks (a priest strikes nobody: when it chants hangs on its friends).
static func warns_soon(h: HereticSim, me: Vector2) -> bool:
	return h.kind != HereticSim.PRIEST and h.pos.distance_to(me) - h.first_strike_px() < (h.base_speed() + Config.WALK_SPEED) * AHEAD / Config.NET_TICK_RATE


## Whether one at `at` that wakes does so for him at `me`: the nearest one (whom it is after no guest is told).
static func comes_for(at: Vector2, me: Vector2, others: Array[Vector2]) -> bool:
	return not others.any(func(o: Vector2) -> bool: return o.distance_squared_to(at) < me.distance_squared_to(at))
