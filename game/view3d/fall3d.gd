class_name Fall3D
extends Node
## View only: ends and wakings. A player that wakes at the altar or is helped up stands in a wave of gold. A boss's end: as it falls what it burned with bursts out of it (the leader's fire, the saint's corruption); as it lies, gold comes up
## out of the floor. Told by the fight's own state, so every player of a session sees it, and one who comes later nothing.

const FIRE: Color = Color(1.0, 0.45, 0.14)
const TAINT: Color = Color(0.62, 0.3, 1.0)
## PROVISIONAL (by eye): how far the two waves run (px), how long, and when the second comes (s).
const REACH: float = 78.0
const SEC: float = 0.8
const GOLD_REACH: float = 118.0
const GOLD_SEC: float = 1.6
const GOLD_AFTER: float = 1.1

## The same for a player waking at the altar, and helped up.
const WAKE_REACH: float = 52.0
const HELP_REACH: float = 26.0
const WAKE_SEC: float = 1.1
const LATE_MSEC: int = 1500  # one whose waking was out of sight has none after this

## When each player that is not up was last seen so (ms), by instance id, below 0: dead, not down. Kept over a change of maps: one that dies in a dungeon wakes on the surface.
static var _lain: Dictionary[int, int] = {}

var falls: int = 0  # tests
var wakes: int = 0
var _fight: BossFight
var _rite: Rite3D
var _stood: bool = false


func setup(rite: Rite3D) -> void:
	_rite = rite


## `fight`: the one on this map now (null: none; a session's comes after the map).
func follow(fight: BossFight) -> void:
	if fight != _fight:
		_fight = fight
		_stood = false
	if _fight == null or _fight.sim == null:
		return
	var stands: bool = _fight.sim.alive()
	if _stood and not stands:
		_fall(_fight.sim.pos, TAINT if _fight.saint() else FIRE)
	_stood = stands


## `folk`: the players this machine has, a session's on every map (who dies in a dungeon enters the host's surface alive). Returns whether `me` woke at the altar in this frame.
func watch(folk: Array[Player], me: Player) -> bool:
	var woke: bool = false
	var now: int = Time.get_ticks_msec() + 1
	for p: Player in folk:
		var id: int = p.get_instance_id()
		if not p.vitals.alive():
			_lain[id] = -now if p.vitals.life == Vitals.Life.DEAD else now
		elif _lain.has(id):
			var was: int = _lain[id]
			_lain.erase(id)
			if now - absi(was) < LATE_MSEC and (p == me or p.is_visible_in_tree()):  # not on a map that is not shown
				_wake(p.sim_position, was < 0)
				woke = woke or (was < 0 and p == me)
	return woke


func _wake(at: Vector2, whole: bool) -> void:
	wakes += 1
	var far: float = WAKE_REACH if whole else HELP_REACH
	_rite.wave(at, far, WAKE_SEC, Rite3D.HUE, 5.0 if whole else 2.5)
	_rite.motes(Rect2(at - Vector2(far, far * Ground3D.A) * 0.5, Vector2(far, far * Ground3D.A)), 40 if whole else 16, Rite3D.HUE)


func _fall(at: Vector2, hue: Color) -> void:
	falls += 1
	_rite.wave(at, REACH, SEC, hue, 9.0)
	_rite.motes(Rect2(at - Vector2(30, 20), Vector2(60, 40)), 60, hue)
	var t: Tween = create_tween()
	t.tween_interval(GOLD_AFTER)
	t.tween_callback(func() -> void:
		_rite.wave(at, GOLD_REACH, GOLD_SEC, Rite3D.HUE, 6.0)
		_rite.motes(Rect2(at - Vector2(70, 44), Vector2(140, 88)), 90, Rite3D.HUE))
