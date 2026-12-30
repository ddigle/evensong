class_name LostFawn
extends LostHare
## A young deer that comes with the herd (DeerHerd; docs/design/life-days.md, ○), from the third one on, and stays where it is when they go on from their second
## place to graze (or from the third, if he was away then). It looks the way they went. Whom it is stroked by (F) it comes after as the hare does (LostHare),
## and where it knows one of them it runs to them: for the rest of that day none of them takes fright at one who only walks (DeerHerd.trusts). Raised a weapon
## near them, or hit one, they run as ever, and it runs with them.
## A picture only, like the hare: nothing hits it, no foe looks at it. Not brought back it goes after them by itself, and nothing is said of that but to who
## is leading it. Nothing is saved: in a world loaded meanwhile they do not know him, and it is as if he had not brought it. In a session there is none.
## The caller (Main.step_fawn) steps it once a tick while the surface is shown.

## PROVISIONAL (○, by eye), all of these: the first such day (the third herd); how fast it comes after him, runs to them, and keeps up with them (px a second);
## from how near it knows one of them (px: farther than a deer sees him from) and by how long a way at the most; how near it stays by its own (px); how far off
## the nearest of them is when it is told of, and can be led (px).
const FIRST_DAY: int = DeerHerd.FROM_DAY + 2 * DeerHerd.EVERY
const COMES_SPEED: float = 56.0
const HOME_SPEED: float = 100.0
const KNOWS_PX: float = 9.0 * Config.TILE
const KNOWS_WAY_PX: float = 16.0 * Config.TILE
const BY_PX: float = 18.0
const WELL_OFF_PX: float = 13.0 * Config.TILE
## In which part of their day it may stay behind (DeerHerd.leg_at: least, most).
const LEGS: Vector2i = Vector2i(2, DeerHerd.GROUNDS)
## IMPL: how often a way to them is looked for (ticks).
const WAY_TICKS: int = 45

## What there is to say of it (Main.step_fawn).
enum Word { NONE, STAYED, WAITS, HOME, GOES_ON }

## It is with them; he brought it back; it has stayed behind, and they are well off.
var home: bool = false
var brought: bool = false
var alone: bool = false
var _of_day: int = -1
var _of: WorldData
var _over: bool = false
var _leaves: bool = false
var _own: int = 0  # the one of them it stays by (CreatureSim.id)
var _way_wait: int = 0


## A deer's numbers, its own picture.
class Young:
	extends CreatureSim

	func row() -> Dictionary:
		return Config.CREATURES[DeerHerd.KIND]


func _body() -> CreatureSim:
	var c: CreatureSim = Young.new()
	c.kind = CreatureView.FAWN
	c.id = ID + 1
	return c


func _pace() -> float:
	return COMES_SPEED


static func comes_on(day: int) -> bool:
	return day >= FIRST_DAY and DeerHerd.comes_on(day)


## One tick on the surface `data`, its picture under `parent`; `h`: its creatures; `feet`: his (INF: he is down); `foes`: one is after him; `players`: those here.
func step(parent: Node2D, data: WorldData, h: Creatures, feet: Vector2, foes: bool, players: Array[Player]) -> Word:
	if h.deer.day != _of_day or data != _of:
		rest()
		_of_day = h.deer.day
		_of = data
		_over = false
	if _over or not comes_on(_of_day):
		return Word.NONE
	var theirs: Array[CreatureSim] = DeerHerd.members(h)
	if me == null:
		if not theirs.is_empty() and h.deer.at.is_finite():
			_comes_with(parent, data, theirs, h.deer)
		return Word.NONE
	if not _leaves and (theirs.is_empty() or not home and h.deer.ticks >= DeerHerd.UNTIL):
		var led: bool = does != Does.SITS and h.deer.ticks >= DeerHerd.LAST_LEG
		_sets_off(data, h.deer)
		if led:
			return Word.GOES_ON
	_way_wait = maxi(_way_wait - 1, 0)
	_clock += 1
	if home and not brought and h.deer.walks() and h.deer.ticks < DeerHerd.LAST_LEG and DeerHerd.leg_at(h.deer.ticks) >= LEGS.x:
		home = false
		seat = _at
		_trail.clear()
	if _leaves or home:
		_minds = maxi(_minds - 1, 0)
		if _leaves:
			_goes_off(data, feet, players)
		else:
			_goes_along(data, theirs, feet, players)
		return Word.NONE
	if _after_him(data, feet, foes):
		return Word.WAITS
	if not alone and _nearest_of(theirs).pos.distance_to(_at) >= WELL_OFF_PX and h.deer.ticks < DeerHerd.LAST_LEG:
		alone = true
		return Word.STAYED
	if does == Does.SITS:
		if not feet.is_finite() or _at.distance_to(feet) > VillageBeasts.LOOK_PX:
			_facing = RigData.facing_toward(_at, h.deer.at)
	elif does != Does.WAITS and _knows(data, theirs):
		brought = true
		h.deer.trusts = true
		return Word.HOME
	return Word.NONE


## It is there with them.
func _comes_with(parent: Node2D, data: WorldData, theirs: Array[CreatureSim], deer: DeerHerd) -> void:
	_begins(parent, data)
	home = true
	_at = deer.at
	var own: CreatureSim = _nearest_of(theirs)
	_own = own.id
	_at = own.pos
	seat = _at


## Whether it sees one of `theirs` near enough, with a way there: it runs to them then.
func _knows(data: WorldData, theirs: Array[CreatureSim]) -> bool:
	var own: CreatureSim = _nearest_of(theirs)
	if own == null or _way_wait > 0 or own.pos.distance_to(_at) > KNOWS_PX:
		return false
	_way_wait = WAY_TICKS
	var way: PackedVector2Array = _way(data, Aim.feet_cell(_at), Aim.feet_cell(own.pos))
	if way.is_empty() or way.size() * Config.TILE > KNOWS_WAY_PX:
		return false
	home = true
	does = Does.SITS
	_own = own.id
	_trail = way
	_fast = true
	return true


func _nearest_of(theirs: Array[CreatureSim]) -> CreatureSim:
	var best: CreatureSim = null
	for c: CreatureSim in theirs:
		if best == null or c.pos.distance_squared_to(_at) < best.pos.distance_squared_to(_at):
			best = c
	return best


## One tick by its own, the way that one goes; with another of `theirs` once that one is dead.
func _goes_along(data: WorldData, theirs: Array[CreatureSim], feet: Vector2, players: Array[Player]) -> void:
	var own: CreatureSim = null
	for c: CreatureSim in theirs:
		if c.id == _own:
			own = c
	if own == null:
		own = _nearest_of(theirs)
		_own = own.id
	var far: float = _at.distance_to(own.pos)
	if far > LOST_PX and not DeerHerd._seen(_at, players, data) and not DeerHerd._seen(own.pos, players, data):
		_at = own.pos
		_trail.clear()
	if _trail.is_empty():
		_trail = [_at]
	if not _keep_to(data, own.pos):
		if _way_wait == 0:
			_way_wait = WAY_TICKS
			var way: PackedVector2Array = _way(data, Aim.feet_cell(_at), Aim.feet_cell(own.pos))
			_trail = way if not way.is_empty() else PackedVector2Array([_at])
	var runs: bool = own.state == CreatureSim.State.FLEE
	_fast = far > BY_PX and (runs or _fast or far > 3.0 * Config.TILE)
	var goes: bool = far > BY_PX and (runs or _minds == 0)
	if goes:
		_go(HOME_SPEED if _fast else DeerHerd.CATCH_UP)
	elif feet.is_finite() and _at.distance_to(feet) <= VillageBeasts.LOOK_PX:
		_facing = RigData.facing_toward(_at, feet)
	_show(true, goes, feet)


## With them it has no name over it: he stands in the midst of them then.
func _show(there: bool, goes: bool, feet: Vector2) -> void:
	super(there, goes, Vector2.INF if home else feet)


## They are gone, or go: after them, the way they leave by.
func _sets_off(data: WorldData, deer: DeerHerd) -> void:
	_leaves = true
	home = false
	does = Does.SITS
	_trail.clear()
	var out: Vector2 = deer.leaves_by()
	if out.is_finite():
		_trail = _way(data, Aim.feet_cell(_at), Aim.feet_cell(out))
	_fast = true


func _goes_off(data: WorldData, feet: Vector2, players: Array[Player]) -> void:
	if not DeerHerd._seen(_at, players, data):
		rest()
		_over = true
		return
	var goes: bool = not _trail.is_empty()
	if goes:
		_go(HOME_SPEED)
	_show(true, goes, feet)


## He strokes it.
func stroke(_day: int) -> void:
	_minds = MINDS_TICKS
	if alone and not home and not _leaves and does in [Does.SITS, Does.WAITS]:
		does = Does.COMES
		_trail = [_at]


func rest() -> void:
	super()
	home = false
	brought = false
	alone = false
	_leaves = false
	_own = 0
	_way_wait = 0
