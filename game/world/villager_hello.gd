class_name VillagerHello
extends RefCounted
## A villager is the first to say something, once a day: when this machine's player comes near for the first time that day, one who sees him (over
## water, not through a house or a wall: Combat.ground_clear) stops, turns to him, gives a little hop and says hello; one with a request nobody has heard
## yet says there is one (NamesKo.villager_hello, VillagerFolk.hail). Not to a player who talked to it already, not two at a time, and none while he
## fights. This machine's picture only: nothing saved, nothing sent.
## So does one whose request he has heard and now brings all of (VillagerTalk.Visit.brings), once a request: before any other's hello, and in place of
## its own that day. Not when he had it all as he heard of it or last talked to it (`knows`): he stands there with it.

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
## The request's day (WorldProgress.day) for which each last had seen what he brings.
var _known: Dictionary[StringName, int] = {}
## What the last one had to say: that he brings what it asked for, no hello.
var brought: bool = false
## Till which tick of a new world's first day he is waited for by the altar (Villagers.welcome): a while from when he first spoke to any of them (their own
## hello does not count: it comes in the first second, to one who still reads or looks at his keys too). Kept here: the people are put up anew each time he
## comes back to the surface.
var waits: int = Config.VILLAGER_WELCOME_LAST


## He spoke to one of them at tick `ticks` of the clock.
func spoken(ticks: int) -> void:
	waits = mini(waits, ticks + Config.VILLAGER_WELCOME_TICKS)


func met(id: StringName, day: int) -> void:
	_met[id] = day


func has_met(id: StringName, day: int) -> bool:
	return _met.get(id, -2) == day


## `id` has something new to say today: it says hello once more.
func forget(id: StringName) -> void:
	_met.erase(id)


## `id` has seen that he has all of what it asked for on `day`.
func knows(id: StringName, day: int) -> void:
	_known[id] = day


func is_known(id: StringName, day: int) -> bool:
	return _known.get(id, -1) == day


## Once a tick, after `folk`'s own step: who says hello on day `day` to the player at `feet` (world px; INF: nobody to greet), &"" for nobody.
## `brings` (who -> bool): he brings what that one asked for and it has not seen it yet; `brought` says whether it was that.
func step(folk: VillagerFolk, data: WorldData, feet: Vector2, day: int, brings: Callable = func(_who: StringName) -> bool: return false) -> StringName:
	_wait = maxi(_wait - 1, 0)
	if _wait > 0 or not feet.is_finite():
		return &""
	var id: StringName = folk.greeter(data, feet, brings)
	brought = not id.is_empty()
	if id.is_empty():
		id = folk.greeter(data, feet, func(who: StringName) -> bool: return not _met.has(who) or _met[who] != day)  # -1 is a day too: the clock stands still
	if not id.is_empty():
		_wait = GAP_TICKS
		met(id, day)
	return id


## How high the hop is `age` ticks after the hello began (px; below 0 it is still to come: VillagerFolk.hop).
static func hop(age: int) -> float:
	return HOP_PX * sin(PI * age / HOP_TICKS) if age >= 0 and age < HOP_TICKS else 0.0
