class_name Weather
extends RefCounted
## The surface's weather (12-26, an agent's idea on the person's word to go on inventing content: ○, not ●): rain, fog and wind that come and go.
## Pure, like Villagers: worked out from the world's seed, the day and the hour (DayClock.ticks), so nothing is stored or sent, and every machine
## of a session has the same sky. The rules in it: rain waters the crops (Farm.rain), and at a night's end it brings more mushrooms (WildGrowth). The
## rest is seen (Weather3D, View3D) and heard (SfxScene).
##
## A day and night are SLOTS spells long; each is clear or has one kind in it, which comes up and is gone again before the spell ends, so no
## spell needs to know the one before. The first morning of a world is clear.
##
## The day's number: alone it is the world's (WorldProgress.day). A session has no days of its own (its host's clock runs on, the number is kept)
## and its guests do not hear it: there it is counted from the host's ticks and its hour, which every guest has (session_key).

enum Kind { CLEAR, RAIN, FOG, WIND }
const NAMES: PackedStringArray = ["clear", "rain", "fog", "wind"]
## PROVISIONAL, all of these: spells in a day and night; how likely (of 100) rain, fog and wind are in each, the first being the morning, the last the
## end of the night; how long one lasts of its spell (least, most); how long it takes to come up and to go; how long the ground stays wet.
const SLOTS: int = 4
const CHANCES: Array[Vector3i] = [Vector3i(20, 26, 12), Vector3i(30, 0, 22), Vector3i(26, 6, 22), Vector3i(24, 24, 12)]
const LASTS: Vector2 = Vector2(0.45, 0.7)
const RAMP_TICKS: int = 15 * 60
const DRY_TICKS: int = 45 * 60
## Rain this strong waters the crops.
const WET_AT: float = 0.5
## A session's days begin at this number (session_key): the first one of a session begun as a day began, a new world's.
const SESSION_DAYS: int = 1000000
## An hour told a tick or two apart at a day's edge is still the same day; it is so for the half minute before it too.
const SLACK_TICKS: int = 30 * 60

## How much of each there is (0..1), and how wet the ground is (it dries after the rain).
var rain: float = 0.0
var fog: float = 0.0
var wind: float = 0.0
var damp: float = 0.0


func waters() -> bool:
	return rain >= WET_AT


## The strongest of what there is (Kind).
func kind() -> int:
	if maxf(rain, maxf(fog, wind)) <= 0.0:
		return Kind.CLEAR
	return Kind.RAIN if rain >= fog and rain >= wind else (Kind.FOG if fog >= wind else Kind.WIND)


## The weather of world `world_seed` on day `day`, `ticks` into it.
static func at(world_seed: int, day: int, ticks: int) -> Weather:
	var w: Weather = Weather.new()
	var long: int = DayClock.cycle() / SLOTS
	var slot: int = clampi(ticks / long, 0, SLOTS - 1)
	var what: int = kind_of(world_seed, day, slot)
	if what == Kind.CLEAR:
		return w
	var when: Vector2i = span(world_seed, day, slot)
	var lasts: int = when.y - when.x
	var t: int = ticks - when.x
	var much: float = clampf(minf(t, lasts - t) / float(RAMP_TICKS), 0.0, 1.0)
	match what:
		Kind.RAIN:
			w.rain = much
			w.wind = much * 0.35
			w.damp = much if t < lasts - RAMP_TICKS else clampf(1.0 - (t - (lasts - RAMP_TICKS)) / float(RAMP_TICKS + DRY_TICKS), 0.0, 1.0)
		Kind.FOG:
			w.fog = much
		Kind.WIND:
			w.wind = much
	return w


## From which tick of the day to which what spell `slot` has in it is there.
static func span(world_seed: int, day: int, slot: int) -> Vector2i:
	var long: int = DayClock.cycle() / SLOTS
	var most: int = long - DRY_TICKS
	var lasts: int = mini(int(long * lerpf(LASTS.x, LASTS.y, chance(world_seed, day, slot, "long"))), most)
	var from: int = slot * long + int((most - lasts) * chance(world_seed, day, slot, "from"))
	return Vector2i(from, from + lasts)


## From when to when people keep out of the rain on a day, one after the other: from its first drops till it is all but over.
static func rains(world_seed: int, day: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for slot: int in SLOTS:
		if kind_of(world_seed, day, slot) == Kind.RAIN:
			var when: Vector2i = span(world_seed, day, slot)
			out.append(Vector2i(when.x + RAMP_TICKS / 5, when.y - RAMP_TICKS / 5))
	return out


## What spell `slot` of a day has in it.
static func kind_of(world_seed: int, day: int, slot: int) -> int:
	if slot == 0 and (day <= 1 or day == SESSION_DAYS):
		return Kind.CLEAR
	var c: Vector3i = CHANCES[slot]
	var n: int = int(chance(world_seed, day, slot, "kind") * 100.0)
	if n < c.x:
		return Kind.RAIN
	if n < c.x + c.y:
		return Kind.FOG
	return Kind.WIND if n < c.x + c.y + c.z else Kind.CLEAR


## Full weather of kind `kind` (--weather).
static func of(what: int) -> Weather:
	var w: Weather = Weather.new()
	w.rain = 1.0 if what == Kind.RAIN else 0.0
	w.damp = w.rain
	w.fog = 1.0 if what == Kind.FOG else 0.0
	w.wind = 1.0 if what == Kind.WIND else (0.35 if what == Kind.RAIN else 0.0)
	return w


## The day a session is in at the host's tick `now`, from an hour the host told: its clock stood at `clock` on its tick `tick`. Past the days a
## world counts, and another run of them for another hour the session began at.
static func session_key(clock: int, tick: int, now: int) -> int:
	var cycle: int = DayClock.cycle()
	var began: int = posmod(clock - tick + SLACK_TICKS, cycle) - SLACK_TICKS
	return SESSION_DAYS + roundi(began / float(SLACK_TICKS * 2)) * 10000 + maxi(floori((now + began) / float(cycle)), 0)


## A number 0..1 for thing `what`, number `slot`, of a day: from a text (its md5, as VillagerTalk._mix: the same on every machine and in every build).
static func chance(world_seed: int, day: int, slot: int, what: String) -> float:
	return ("%d %d %d %s" % [world_seed, day, slot, what]).md5_text().left(7).hex_to_int() / float(0xfffffff)


## A picture or a measurement of its own: the sky stays clear unless --weather says otherwise.
static func stands_still(o: CliOptions) -> bool:
	return o != null and (not o.screenshot.is_empty() or not o.bench.is_empty())


## Goes from what it shows towards `to`, `step` at most: a guest that plays on without its host has another day, and with it another sky.
func toward(to: Weather, step: float) -> void:
	rain = move_toward(rain, to.rain, step)
	fog = move_toward(fog, to.fog, step)
	wind = move_toward(wind, to.wind, step)
	damp = move_toward(damp, to.damp, step)


func describe() -> String:
	return "%s rain=%.2f fog=%.2f wind=%.2f damp=%.2f" % [NAMES[kind()], rain, fog, wind, damp]
