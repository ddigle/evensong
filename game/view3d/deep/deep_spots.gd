class_name DeepSpots
extends RefCounted
## What there is to see on the floor of the second wide dungeon's rooms (DeepWork), by rule from how it was made: heaps that fell from the vault, and roots that
## creep over sick ground. Near the walls and off the ways, so that the middle stays free to fight in, and so low that people walk over them.

enum What {FALL, ROOTS}

## PROVISIONAL (by eye, R122): so many in a room, so far apart (tiles), so near a wall and no nearer; what of a way (DeepWays) counts as one.
const MOST: int = 3
const APART: float = 5.0
const FROM_WALL: Vector2i = Vector2i(1, 3)
const WAY: float = 0.15
const REACH: Vector2 = Vector2(1.0, 1.5)
const SPREAD: float = 1.9  ## how far the earth of one goes: so many times its reach


class Spot:
	extends RefCounted
	var what: What
	var at: Vector2
	var reach: float

	func _init(p_what: What, p_at: Vector2, p_reach: float) -> void:
		what = p_what
		at = p_at
		reach = p_reach


var all: Array[Spot] = []
var by_tile: Dictionary[Vector2i, Spot] = {}
var _plan: DeepPlan
var _ways: DeepWays


func _init(plan: DeepPlan, ways: DeepWays) -> void:
	_plan = plan
	_ways = ways
	if not plan.second:
		return
	for i: int in plan.rooms.size():
		if i != plan.boss_room and i != plan.shrine_room:
			_room(plan.rooms[i])


## Corners and sick ground first.
func _room(r: Rect2i) -> void:
	var here: Array[Vector2i] = []
	var worth: Dictionary[Vector2i, float] = {}
	for y: int in range(r.position.y + 1, r.end.y - 1):
		for x: int in range(r.position.x + 1, r.end.x - 1):
			var c: Vector2i = Vector2i(x, y)
			var off: Vector2i = Vector2i(mini(x - r.position.x, r.end.x - 1 - x), mini(y - r.position.y, r.end.y - 1 - y))
			if mini(off.x, off.y) < FROM_WALL.x or mini(off.x, off.y) > FROM_WALL.y or not _free(c):
				continue
			here.append(c)
			worth[c] = DeepPlan.hash01(x + 2203, y + 877) + 0.7 * float(maxi(off.x, off.y) <= FROM_WALL.y + 1) + 0.25 * float(_plan.made_sick(x, y))
	here.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return worth[a] > worth[b])
	var n: int = 0
	for c: Vector2i in here:
		var at: Vector2 = Vector2(c) + Vector2(0.5, 0.5)
		if n >= MOST or all.any(func(s: Spot) -> bool: return s.at.distance_to(at) < APART):
			continue
		n += 1
		var s: Spot = Spot.new(What.ROOTS if _plan.made_sick(c.x, c.y) else What.FALL, at, lerpf(REACH.x, REACH.y, DeepPlan.hash01(c.x + 5, c.y + 1301)))
		all.append(s)
		by_tile[c] = s


## Nothing stands on it or beside it, and it is nobody's way.
func _free(c: Vector2i) -> bool:
	for v: int in range(-1, 2):
		for u: int in range(-1, 2):
			if not _plan.made_open(c.x + u, c.y + v) or _plan.held(c.x + u, c.y + v):
				return false
	return _ways.way[(c.y * DeepWays.PER + 2) * _plan.size.x * DeepWays.PER + c.x * DeepWays.PER + 2] < WAY


## Those heaps whose earth may reach tile (x, y).
func heaps_about(x: int, y: int) -> Array[Spot]:
	return all.filter(func(s: Spot) -> bool: return s.what == What.FALL and s.at.distance_to(Vector2(x + 0.5, y + 0.5)) < s.reach * SPREAD + 1.0)


## How much of the floor at `p` is under them: 1 in the middle of one, 0 at its edge and past it.
static func under(p: Vector2, heaps: Array[Spot]) -> float:
	var most: float = 0.0
	for s: Spot in heaps:
		most = maxf(most, 1.0 - p.distance_to(s.at) / (s.reach * SPREAD))
	return most
