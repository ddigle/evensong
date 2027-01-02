class_name Feast
extends RefCounted
## Some clear evenings (12-26, an agent's idea on the person's word to go on inventing content: ○, not ●) the oak village's people dance round the altar
## before they go home. Pure, like Weather: from the world's seed and the day, so nothing is stored or sent. No rule hangs on it: it is seen
## (Villagers.plan's `ring`, Feast3D) and heard (SfxScene). Main.step_folk asks whether it is on.
##
## The dance: from their places they go to the ring, evenly spread; then turn after turn, once round and a rest with claps, each the other way than
## the last. A turn with its rest is TURN_TICKS, eight bars of the tune (tools/sfx/feast.py).

## PROVISIONAL, all of these: on how many of 100 evenings (it needs a clear one too); how many people it takes; when the ring forms, when the first turn
## begins; how much longer than on other evenings they stay; the ring (px); how fast they go beside their walk.
const CHANCE: int = 60
const LEAST: int = 3
const FROM: int = Config.DAY_TICKS - 15 * 60
const TURNS_FROM: int = FROM + 5 * 60
const LONGER: int = 2 * 60 * 60
const UNTIL: int = Config.DAY_TICKS + Config.VILLAGER_HOME_TICKS + LONGER
const RADIUS: float = 50.0
const PACE: float = 1.2
const TURN_TICKS: int = 600
const BEAT_TICKS: float = 37.5
const HOP: float = 2.0
## They set out for the altar about now: it is told of (Main).
const TOLD_AT: int = Config.DAY_TICKS - Config.DUSK_TICKS
const CORNERS: int = 48

## The last answer of on() and what it was asked for: it is asked twice a second.
static var _asked: Vector2i = Vector2i(-1, -1)
static var _was: bool = false


static func on(world_seed: int, day: int) -> bool:
	if _asked != Vector2i(world_seed, day):
		_asked = Vector2i(world_seed, day)
		_was = _is_on(world_seed, day)
	return _was


static func _is_on(world_seed: int, day: int) -> bool:
	return int(Weather.chance(world_seed, day, 0, "feast") * 100.0) < CHANCE and clear(world_seed, day)


## Neither rain nor fog from the time they set out till they go home.
static func clear(world_seed: int, day: int) -> bool:
	for t: int in range(TOLD_AT, UNTIL + 1, 600):
		var w: Weather = Weather.at(world_seed, day, t)
		if w.rain > 0.0 or w.fog > 0.0:
			return false
	return true


## The whole turns there are.
static func turns() -> int:
	return (UNTIL - TURNS_FROM - 6 * 60) / TURN_TICKS


## How long a turn's round is, before its rest (ticks).
static func round_ticks() -> int:
	return ceili(TAU * RADIUS / (Config.VILLAGER_SPEED * PACE / Config.NET_TICK_RATE))


## The last one's end.
static func end() -> int:
	return TURNS_FROM + turns() * TURN_TICKS


## How much of it there is at `ticks` (0..1): it comes up with the first turn and goes with the last.
static func much(ticks: int) -> float:
	return clampf(minf(ticks - TURNS_FROM + 60, end() - ticks) / 120.0, 0.0, 1.0)


## Point `angle` of the ring round `middle`.
static func point(middle: Vector2, angle: float) -> Vector2:
	return middle + Vector2.from_angle(angle) * RADIUS


## Where on the ring each of those at `places` goes: evenly spread, in the order they stand in, no farther than need be.
static func spread(places: PackedVector2Array, middle: Vector2) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	out.resize(places.size())
	var sum: Vector2 = Vector2.ZERO
	for p: Vector2 in places:
		sum += (p - middle).normalized()
	var mean: float = sum.angle()
	var order: Array[int] = []
	order.assign(range(places.size()))
	var off: PackedFloat32Array = []
	for p: Vector2 in places:
		off.append(angle_difference(mean, (p - middle).angle()))
	order.sort_custom(func(a: int, b: int) -> bool: return off[a] < off[b])
	for k: int in order.size():
		out[order[k]] = mean + (k - (order.size() - 1) / 2.0) * TAU / order.size()
	return out


## The way along the ring from `from` by `by` (radians, to either side).
static func arc(middle: Vector2, from: float, by: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var n: int = maxi(ceili(absf(by) / TAU * CORNERS), 1)
	for i: int in n + 1:
		out.append(point(middle, from + by * i / n))
	return out


## The map's tiles the ring round the altar of `data` goes over.
static func tiles(data: WorldData) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for p: Vector2 in arc(Vector2(data.altar_rect.get_center()) * Config.TILE + Vector2(Config.TILE, Config.TILE) / 2.0, 0.0, TAU):
		out[Vector2i((p / Config.TILE).floor())] = true
	return out


## Whether nothing was built on the ring round the altar of `data`.
static func has_room(data: WorldData) -> bool:
	var grid: PackedByteArray = data.blocked_grid()
	for c: Vector2i in tiles(data):
		if not data.in_bounds(c) or grid[c.y * data.size.x + c.x] != 0:
			return false
	return true
