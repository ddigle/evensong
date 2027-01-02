class_name StarShower
extends RefCounted
## Once in a world's life the stars fall thick (docs/design/life-first.md 4, ○): on the first clear night from the ninth on five come down one after the other,
## on all sides of the altar and far from each other, each with one crystal, so that whoever watches has to choose which to run for first. That morning the
## farmer says so. The night and the crystals follow from the world's seed, the tiles from that and from how the world is as the first begins to fall
## (`spots`); so nothing is stored, and one who loads the game that night has the tiles worked out anew. Each is a FallingStar, and that night has no
## other. In a session nothing is sent of it but the crystals as they land (SessionHost._step_day): each machine works out the night for itself, a guest on his
## copy of the world. Where that was behind, he sees no beam over a crystal, and it is his all the same for the picking up.

## PROVISIONAL, all of these: the first night it may be, how many fall, when in the night the first lands and how long after it the next (ticks).
const FROM_DAY: int = 9
const MANY: int = 5
const FIRST: int = Config.DAY_TICKS + 50 * 60
const GAP: int = 7 * 60
## Its note stays so long after each (ms): longer than to the next, that it does not go out between two.
const NOTE_MS: int = 8000
## How far apart they lie at the least (tiles); how much nearer the first comes down than the others may (a share of the way out).
const APART: int = 14
const FIRST_FAR: float = 0.3
const TRIES: int = 600
## The sky stays clear so long after the last (ticks): those that lie there are to be seen.
const CLEAR_AFTER: int = 60 * 60
## IMPL: after so many cloudy nights there is none (12 did for 200 seeds).
const NIGHTS: int = 60

## The last answer of night_of and the seed it was for: it is asked every tick.
static var _asked: int = -1
static var _night: int = -1

var day: int = -1
## The night's stars in the order they fall; empty on any other day.
var stars: Array[FallingStar] = []
var _placed: bool = false


## The day of world `world_seed` with that night (-1: none).
static func night_of(world_seed: int) -> int:
	if _asked != world_seed:
		_asked = world_seed
		_night = -1
		for d: int in range(FROM_DAY, FROM_DAY + NIGHTS):
			if _is_clear(world_seed, d):
				_night = d
				break
	return _night


## From dusk on, as the farmer said, till CLEAR_AFTER the last.
static func _is_clear(world_seed: int, night: int) -> bool:
	for t: int in range(Config.DAY_TICKS - Config.DUSK_TICKS, tick_of(MANY - 1) + CLEAR_AFTER, 60):
		var w: Weather = Weather.at(world_seed, night, t)
		if w.rain > 0.0 or w.fog > 0.0:
			return false
	return true


## The day the night's one star (FallingStar) goes by in world `world_seed` on day `today`: none on the night many fall.
static func other_day(world_seed: int, today: int) -> int:
	return -1 if today >= 0 and night_of(world_seed) == today else today


## Whether world `world_seed` has that night on `today` and it is dusk, or later, at `ticks`, and star `n` of it is not seen yet.
static func awaits(world_seed: int, today: int, ticks: int, n: int = 0) -> bool:
	return today >= 0 and ticks >= Config.DAY_TICKS - Config.DUSK_TICKS and ticks <= tick_of(n) - FallingStar.FALL_TICKS and night_of(world_seed) == today


## The tick of the day star `n` lands at.
static func tick_of(n: int) -> int:
	return FIRST + n * GAP


## What star `n` leaves: the first three one of each element.
static func crystal(world_seed: int, n: int) -> StringName:
	var all: Array[StringName] = Element.CRYSTALS
	var by: float = Weather.chance(world_seed, FROM_DAY, 0, "shower_crystal")
	if n < all.size():
		return all[posmod(int(by * all.size()) + n * (1 if int(by * all.size() * 2) % 2 == 0 else -1), all.size())]
	return all[mini(int(Weather.chance(world_seed, FROM_DAY, n, "shower_crystal") * all.size()), all.size() - 1)]


## One tick: day `p_day` (-1: the clock tells none) stands at `ticks`. While the altar is carried no place is looked for, and those that would land are lost.
func follow(data: WorldData, p_day: int, ticks: int) -> void:
	if data == null:
		return
	if p_day != day:
		day = p_day
		stars.clear()
		_placed = false
		if day >= 0 and night_of(data.world_seed) == day:
			for n: int in MANY:
				stars.append(FallingStar.one_of(day, tick_of(n), crystal(data.world_seed, n)))
	if stars.is_empty() or _placed or not stars[0].falls(ticks) and ticks <= stars[0].tick or not data.altar_rect.has_area():
		return
	_placed = true
	var at: Array[Vector2i] = spots(data)
	for n: int in MANY:
		stars[n].place(data, at[n], ticks)


## As FallingStar.forget, for a guest who goes below: up again, he looks for their places on the world as it is by then.
func forget() -> void:
	day = -1
	stars.clear()
	_placed = false


## What lands at `ticks`.
func landing(data: WorldData, ticks: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for s: FallingStar in stars:
		out.append_array(s.landing(data, ticks))
	return out


## The star whose crystal lies on tile `c` (null: none).
func on(data: WorldData, c: Vector2i, ticks: int) -> FallingStar:
	for s: FallingStar in stars:
		if s.lies(data, ticks) == c:
			return s
	return null


## The tiles where what fell lies still.
func left(data: WorldData, ticks: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s: FallingStar in stars:
		var c: Vector2i = s.lies(data, ticks)
		if c.x >= 0:
			out.append(c)
	return out


## Whether all of them are down at `ticks` (false on another day).
func is_over(ticks: int) -> bool:
	return not stars.is_empty() and ticks > stars[-1].tick


## Where they land on `data`, in their order: as FallingStar.spot, each on another side of the altar than the last, two fifths of the way round on, and no two
## near each other. (-1, -1) for one with no place.
static func spots(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.resize(MANY)
	out.fill(Vector2i(-1, -1))
	if not data.altar_rect.has_area():
		return out
	var night: int = night_of(data.world_seed)
	var altar: Vector2i = data.altar_rect.get_center()
	var least: float = SafeZone.for_world(data).radius / Config.TILE + FallingStar.FROM_LIGHT
	var first: float = Weather.chance(data.world_seed, night, 0, "shower_angle") * TAU
	var walk: PackedByteArray = FallingStar.walkable(data, altar + Vector2i(0, data.altar_rect.size.y))
	for n: int in MANY:
		for i: int in TRIES:
			var key: int = n * TRIES + i
			var wide: float = 0.5 + 3.0 * i / TRIES  # where its own side is water or rock, further round
			var a: float = first + TAU * (2.0 * n + (Weather.chance(data.world_seed, night, key, "shower_side") - 0.5) * wide) / MANY
			var far: float = Weather.chance(data.world_seed, night, key, "shower_far") * (minf(FIRST_FAR + 2.0 * i / TRIES, 1.0) if n == 0 else 1.0)
			var c: Vector2i = altar + Vector2i((Vector2.from_angle(a) * lerpf(least, FallingStar.FARTHEST, far)).round())
			if FallingStar.is_open(data, c) and walk[c.y * data.size.x + c.x] == 1 \
					and not out.any(func(o: Vector2i) -> bool: return o.x >= 0 and Vector2(o).distance_to(Vector2(c)) < APART):
				out[n] = c
				break
	return out
