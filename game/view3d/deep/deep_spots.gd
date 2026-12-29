class_name DeepSpots
extends RefCounted
## What there is to see on the floor of the second wide dungeon's rooms (DeepWork), by rule from how it was made: heaps that fell from the vault, roots that
## creep over sick ground, and in some a wide place where the paving is gone to the bare earth. The first two lie near the walls and off the ways, so that
## the middle stays free to fight in, and all of it so low that people walk over it. No figure laid in other stones: whatever it showed and wherever it lay,
## people took it for a thing to step on.

enum What {FALL, ROOTS, WORN}

## PROVISIONAL (by eye, and people who did not know the pictures were asked): so many heaps and roots in a room, so far apart (tiles), so near a wall and no
## nearer; what of a way (DeepWays) counts as one.
const MOST: int = 3
const APART: float = 5.0
const FROM_WALL: Vector2i = Vector2i(1, 3)
const WAY: float = 0.15
const REACH: Vector2 = Vector2(1.0, 1.5)
const SPREAD: float = 1.9  ## how far the earth of one goes: so many times its reach
## Of the wide bare places: so many of the rooms have one, so far from its walls (of its size), so wide (tiles); a second, smaller one that runs into it, so
## far from the first (tiles).
const SHARE: float = 0.6
const INSIDE: Vector2 = Vector2(0.28, 0.72)
const WIDE: Vector2 = Vector2(1.25, 1.8)
const BESIDE: float = 2.4
const LESS: Vector2 = Vector2(0.8, 1.2)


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
	if not plan.second:
		return
	_plan = plan
	_ways = ways
	for i: int in plan.rooms.size():
		if i != plan.boss_room and i != plan.shrine_room:
			if DeepPlan.hash01(plan.rooms[i].position.x + 61, plan.rooms[i].position.y + 17) < SHARE:
				_wear(plan.rooms[i])
			_room(plan.rooms[i])
	_plan = null  # it holds these: neither would ever go
	_ways = null


func _wear(r: Rect2i) -> void:
	var at: Vector2 = Vector2(r.position) + Vector2(r.size) * Vector2(_by(r, 41, INSIDE), _by(r, 43, INSIDE))
	all.append(Spot.new(What.WORN, at, _by(r, 47, WIDE)))
	all.append(Spot.new(What.WORN, at + Vector2.from_angle(_by(r, 53, Vector2(0.0, TAU))) * BESIDE, _by(r, 59, LESS)))


## Between the two, by room `r` and `n`.
static func _by(r: Rect2i, n: int, two: Vector2) -> float:
	return lerpf(two.x, two.y, DeepPlan.hash01(r.position.x + n, r.position.y + 13))


## Corners and sick ground first.
func _room(r: Rect2i) -> void:
	var here: Array[Vector2i] = []
	var worth: Dictionary[Vector2i, float] = {}
	for y: int in range(r.position.y + 1, r.end.y - 1):
		for x: int in range(r.position.x + 1, r.end.x - 1):
			var c: Vector2i = Vector2i(x, y)
			var off: Vector2i = Vector2i(mini(x - r.position.x, r.end.x - 1 - x), mini(y - r.position.y, r.end.y - 1 - y))
			if mini(off.x, off.y) < FROM_WALL.x or mini(off.x, off.y) > FROM_WALL.y or not _free(c) or _plan.made_sick(x, y) and wall_of(_plan, c) == Vector2i.ZERO:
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


## The way from tile `c` to the wall roots come out of there (DeepRoots.creep): the nearest as the dungeon was made, but never one to the south, whose face
## nobody sees. ZERO: none is near.
static func wall_of(plan: DeepPlan, c: Vector2i) -> Vector2i:
	for far: int in range(1, FROM_WALL.y + 2):
		for to: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
			if not plan.made(c.x + to.x * far, c.y + to.y * far):
				return to * far
	return Vector2i.ZERO


## Those whose bare earth may reach tile (x, y).
func bare_about(x: int, y: int) -> Array[Spot]:
	var out: Array[Spot] = []
	for s: Spot in all:
		if s.what != What.ROOTS and s.at.distance_to(Vector2(x + 0.5, y + 0.5)) < s.reach * SPREAD + 1.0:
			out.append(s)
	return out


## How much of the floor at `p` is under them: 1 in the middle of one, 0 at its edge and past it.
static func under(p: Vector2, spots: Array[Spot]) -> float:
	var most: float = 0.0
	for s: Spot in spots:
		most = maxf(most, 1.0 - p.distance_to(s.at) / (s.reach * SPREAD))
	return most
