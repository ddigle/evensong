class_name LastEvening
extends RefCounted
## The evening after the last raise (docs/design/life-third.md 4, ○): the altar at the highest tier its world has (WorldProgress.top_of), the village stops
## work at dusk and comes to it: it dances (Feast) and hangs the pot (EveningPot), whatever that day's chance and favours say. It is the same day's dusk, the
## next one's for a raise after it, and the first clear evening from there on.
##
## One number among the villagers' favours says it (WorldProgress.tales by KEY, as Belfry's; the file keeps names it does not know). In a session each machine
## has it from the raise it saw: nothing is sent, and who joins later sees no pot that evening.

const KEY: StringName = &"last_evening"
## The number is a byte in the file: the first day it may be, modulo this, and one more.
const ROUND: int = 250
## No longer looked for than this many days on.
const FAR: int = 60

static var _asked: Vector2i = Vector2i(-1, -1)
static var _was: int = -1


## The altar of `data` was raised to its last tier at the clock's `ticks`. Where nobody lives (Village.grows) nobody comes.
static func begin(data: WorldData, ticks: int) -> void:
	var p: WorldProgress = WorldProgress.of(data)
	if p != null and Village.grows(Village.kind_of(data)):
		p.tales[KEY] = (p.day + (1 if ticks >= Feast.TOLD_AT else 0)) % ROUND + 1


## Which day's evening it is (-1: none, or gone by).
static func day(data: WorldData) -> int:
	var p: WorldProgress = WorldProgress.of(data)
	if p == null or p.tale(KEY) == 0:
		return -1
	var from: int = p.day + 1 - posmod(p.day + 2 - p.tale(KEY), ROUND)  # the last such day up to tomorrow
	if _asked != Vector2i(data.world_seed, from):
		_asked = Vector2i(data.world_seed, from)
		_was = -1
		for d: int in range(from, from + FAR):
			if Feast.clear(data.world_seed, d):
				_was = d
				break
	return _was if _was >= p.day else -1


## Whether it is this evening.
static func on(data: WorldData) -> bool:
	var p: WorldProgress = WorldProgress.of(data)
	return p != null and day(data) == p.day


## At a dawn: one that has been is forgotten.
static func forget(data: WorldData) -> void:
	var p: WorldProgress = WorldProgress.of(data)
	if p != null and p.tales.has(KEY) and day(data) < 0:
		p.tales.erase(KEY)
