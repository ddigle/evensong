class_name DayClock
extends RefCounted
## 2-3 (● gameplay-design §3.1 R70 "지상의 빛 = 낮밤 순환": the surface only, the dungeon as it is; lengths PROVISIONAL Config "2-3"): the
## surface's time of day, in ticks into one day: Config.DAY_TICKS of day (its last DUSK_TICKS the dusk: the light goes from the day's to the
## night's), then Config.NIGHT_TICKS of night (its last DAWN_TICKS the dawn: back to the day's). The gameplay night (Arena: twice the
## heretics, elites) is the whole night part, dawn included. World state: the offline game keeps one (Main.day_clock) and steps it every
## tick of play, the world file keeps it (WorldSave "TIME"; a file from before it opens at Config.DAY_START_TICKS, the morning). 2-4a: a
## session has the host's (SessionHost._step_day, every tick whatever map anyone is on; it goes out in the world message).
##
## What it shows (the view reads it: Lighting.show_daylight): the darkness 0 (day) .. 1 (night); half way through the dusk and the dawn it is
## 0.5, where the colour is the M1 evening exactly (Config.EVENING_COLOR, ALTAR_LIGHT_ENERGY), so a clock pinned at dusk (--time=dusk) looks
## as the game did before.

enum Phase { DAY, DUSK, NIGHT, DAWN }
const PHASE_NAMES: PackedStringArray = ["day", "dusk", "night", "dawn"]

var ticks: int = Config.DAY_START_TICKS
## --time=<phase>: it stands still there (screenshots, tests).
var pinned: bool = false


## Ticks in one day and night.
static func cycle() -> int:
	return Config.DAY_TICKS + Config.NIGHT_TICKS


## One tick of play (none while pinned).
func step() -> void:
	if not pinned:
		ticks = (ticks + 1) % cycle()


func set_ticks(t: int) -> void:
	ticks = posmod(t, cycle())


## The gameplay night (the night part, its dawn too).
func night() -> bool:
	return ticks >= Config.DAY_TICKS


func phase() -> int:
	return phase_at(ticks)


func darkness() -> float:
	return darkness_at(ticks)


## How far the day has gone, or by night the night (0 .. 1).
func gone() -> float:
	return float(ticks) / Config.DAY_TICKS if ticks < Config.DAY_TICKS else float(ticks - Config.DAY_TICKS) / Config.NIGHT_TICKS


static func phase_at(t: int) -> int:
	if t < Config.DAY_TICKS - Config.DUSK_TICKS:
		return Phase.DAY
	if t < Config.DAY_TICKS:
		return Phase.DUSK
	if t < cycle() - Config.DAWN_TICKS:
		return Phase.NIGHT
	return Phase.DAWN


## The darkness `t` ticks into a day: 0 by day, rising through the dusk to 1 at night, falling through the dawn.
static func darkness_at(t: int) -> float:
	match phase_at(t):
		Phase.DUSK:
			return float(t - (Config.DAY_TICKS - Config.DUSK_TICKS)) / maxi(Config.DUSK_TICKS, 1)
		Phase.NIGHT:
			return 1.0
		Phase.DAWN:
			return 1.0 - float(t - (cycle() - Config.DAWN_TICKS)) / maxi(Config.DAWN_TICKS, 1)
	return 0.0


## The tick --time=<name> pins (-1 for another name): the middle of the day, the dusk (darkness 0.5: the M1 evening), the night, the dawn.
static func ticks_for(name: String) -> int:
	match name:
		"day":
			return (Config.DAY_TICKS - Config.DUSK_TICKS) / 2
		"dusk":
			return Config.DAY_TICKS - Config.DUSK_TICKS / 2
		"night":
			return Config.DAY_TICKS + (Config.NIGHT_TICKS - Config.DAWN_TICKS) / 2
		"dawn":
			return cycle() - Config.DAWN_TICKS / 2
	return -1


## Pins it at --time=<name> (ticks_for). Returns whether the name was one.
func pin(name: String) -> bool:
	var t: int = ticks_for(name)
	if t < 0:
		return false
	set_ticks(t)
	pinned = true
	return true


## --time=<phase> pins it there, --time=<ticks> starts it there; a screenshot without --time is pinned at dusk (the M1 evening, as every one
## before the clock), but not one of a world by name: its hour is saved with it. On top of a loaded world's hour.
func take_options(o: CliOptions) -> void:
	if not o.time_pin.is_empty():
		pin(o.time_pin)
	elif o.time_start >= 0:
		set_ticks(o.time_start)
	elif not o.screenshot.is_empty() and o.world_name.is_empty():
		pin("dusk")


## The darkness colour (CanvasModulate) at darkness `d`: the day's (the painted colours), the M1 evening at 0.5, the night's.
static func color_at(d: float) -> Color:
	if d <= 0.0:
		return Config.DAY_COLOR
	if d >= 1.0:
		return Config.NIGHT_COLOR
	if d == 0.5:
		return Config.EVENING_COLOR
	if d < 0.5:
		return Config.DAY_COLOR.lerp(Config.EVENING_COLOR, d * 2.0)
	return Config.EVENING_COLOR.lerp(Config.NIGHT_COLOR, (d - 0.5) * 2.0)


## The altar light's energy at darkness `d` (the same three points).
static func altar_energy_at(d: float) -> float:
	if d <= 0.0:
		return Config.ALTAR_LIGHT_DAY_ENERGY
	if d >= 1.0:
		return Config.ALTAR_LIGHT_NIGHT_ENERGY
	if d == 0.5:
		return Config.ALTAR_LIGHT_ENERGY
	if d < 0.5:
		return lerpf(Config.ALTAR_LIGHT_DAY_ENERGY, Config.ALTAR_LIGHT_ENERGY, d * 2.0)
	return lerpf(Config.ALTAR_LIGHT_ENERGY, Config.ALTAR_LIGHT_NIGHT_ENERGY, (d - 0.5) * 2.0)


## The share of their own energy the torches and lanterns give at darkness `d`: none by day, all from half way through the dusk on.
static func torch_scale_at(d: float) -> float:
	return clampf(d * 2.0, 0.0, 1.0)


func describe() -> String:
	return "%s ticks=%d darkness=%.2f%s" % [PHASE_NAMES[phase()], ticks, darkness(), " pinned" if pinned else ""]
