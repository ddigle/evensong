class_name Woken
extends RefCounted
## View only (docs/design/foes.md 2): the foes that have just noticed the player at this machine and are out of his picture. Nothing is heard of a foe that wakes, and in
## the turned look (● R130) one in five wakes where he does not see it. ShotMarks points to each for a moment. All of it is read off what the figures show (their state),
## so a session's guest has it for his own picture as the host has.

## PROVISIONAL (measured: thirty newcomers' ten minutes in the first dungeon, in the turned look): of the foes that wake out of the picture seven in ten are in it half a
## second later. Those that still are not AFTER ticks have a mark, about five in ten minutes, till they come in: LEAST ticks at least, or it only flashed, and MOST at most.
const AFTER: int = 18
const LEAST: int = 21
const MOST: int = 60
## PROVISIONAL: one that loses him and finds him again has no other mark within so many ticks: he knows of it.
const AGAIN: int = 300
## PROVISIONAL (by eye): how long it comes and goes (ticks).
const COMES: int = 3
const GOES: int = 8


class Notice:
	extends RefCounted
	var calm: bool = true  # as it was last seen
	var since: int = -1  # ticks since it noticed him, -1: not of late, or he has seen it
	var shown: int = -1  # and since its mark is there
	var told: int = AGAIN  # and since the last one
	var seen: bool = false  # it has been in the picture since the mark came


## Those that have a mark now, and how much of it shows (by id).
var foes: Array[HereticSim] = []
var strength: Dictionary[int, float] = {}
var _known: Dictionary[int, Notice] = {}
var _on: int = -1


## A tick: `all` on map `map` (one of the game's, -1: nobody is minded), the player's feet `me`, those of the others up there, and whether somebody is out of the
## picture (Callable(HereticSim) -> bool).
func step(all: Array[HereticSim], map: int, me: Vector2, others: Array[Vector2], away: Callable) -> void:
	foes.clear()
	strength.clear()
	if map != _on:
		_known.clear()
		_on = map
	if map < 0:
		return
	var here: Dictionary[int, Notice] = {}
	for h: HereticSim in all:
		var n: Notice = _known.get(h.id, null)
		if n == null:  # whoever was there before him, or comes awake, woke for no one he could have seen
			n = Notice.new()
			n.calm = calm(h)
			here[h.id] = n
			continue
		here[h.id] = n
		_step(n, h, me, others, away)
		if n.shown >= 0:
			foes.append(h)
			strength[h.id] = minf(minf((n.shown + 1.0) / COMES, float(MOST - n.shown) / GOES), 1.0)
	_known = here


func _step(n: Notice, h: HereticSim, me: Vector2, others: Array[Vector2], away: Callable) -> void:
	var was: bool = n.calm
	n.calm = calm(h)
	n.told = mini(n.told + 1, AGAIN)
	if n.calm:
		n.since = -1
		n.shown = -1
		return
	if was and h.state != HereticSim.State.HURT and n.told >= AGAIN and comes_for(h.pos, me, others):  # one that is struck: whoever did it knows
		n.since = 0
	elif n.since >= 0:
		n.since += 1
	if n.shown >= 0:
		n.shown += 1
		n.told = 0
		n.seen = n.seen or not away.call(h)
		if n.shown >= MOST or n.seen and n.shown >= LEAST:
			n.shown = -1
			n.since = -1
	elif n.since >= 0 and not away.call(h):
		n.since = -1
	elif n.since >= AFTER:
		n.shown = 0
		n.told = 0
		n.seen = false


## It minds nobody: a dead one, one at its place, on its way there or on its round.
static func calm(h: HereticSim) -> bool:
	return not h.alive() or h.state in [HereticSim.State.IDLE, HereticSim.State.RETURN]


## Whether one at `at` that wakes does so for him at `me`: the nearest one (whom it is after no guest is told).
static func comes_for(at: Vector2, me: Vector2, others: Array[Vector2]) -> bool:
	return not others.any(func(o: Vector2) -> bool: return o.distance_squared_to(at) < me.distance_squared_to(at))
