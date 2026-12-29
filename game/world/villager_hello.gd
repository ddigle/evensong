class_name VillagerHello
extends RefCounted
## A villager is the first to say something, once a day: when this machine's player comes near for the first time that day, one who sees him stops, turns
## to him, gives a little hop and says hello; one with a request nobody has heard yet says there is one (NamesKo.villager_hello, VillagerFolk.hail). Not
## to a player who talked to him already, not two at a time, and none while he fights. This machine's picture only: nothing saved, nothing sent.

## PROVISIONAL (by eye), all of these: from how near (px between the feet); how long the villager stands turned to him; how high and how long the hop is
## (px, ticks); how long after the world came up the first says hello, and the least from one hello to the next (ticks).
const REACH_PX: float = 4.0 * Config.TILE
const TURN_TICKS: int = 110
const HOP_PX: float = 3.0
const HOP_TICKS: int = 16
const FIRST_TICKS: int = 60
const GAP_TICKS: int = 5 * 60

var _wait: int = FIRST_TICKS
## The day each last said hello or was talked to.
var _met: Dictionary[StringName, int] = {}


func met(id: StringName, day: int) -> void:
	_met[id] = day


## Once a tick, after `folk`'s own step: who says hello on day `day` to the player at `feet` (world px; INF: nobody to greet), &"" for nobody.
func step(folk: VillagerFolk, data: WorldData, feet: Vector2, day: int) -> StringName:
	_wait = maxi(_wait - 1, 0)
	if _wait > 0 or not feet.is_finite():
		return &""
	var id: StringName = folk.greeter(data, feet, func(who: StringName) -> bool: return _met.get(who, -1) != day)
	if not id.is_empty():
		_wait = GAP_TICKS
		met(id, day)
	return id


## How high the hop is `age` ticks after the hello began (px).
static func hop(age: int) -> float:
	return HOP_PX * sin(PI * age / HOP_TICKS) if age < HOP_TICKS else 0.0


## Whether nothing that stops a walker lies between `a` and `b` (world px): no hello through a house or a wall.
static func sees(data: WorldData, a: Vector2, b: Vector2) -> bool:
	var grid: PackedByteArray = data.blocked_grid()
	var steps: int = ceili(a.distance_to(b) / (Config.TILE / 4.0))
	for i: int in range(1, steps):
		var c: Vector2i = Aim.feet_cell(a.lerp(b, float(i) / steps))
		if not data.in_bounds(c) or grid[c.y * data.size.x + c.x] != 0:
			return false
	return true
