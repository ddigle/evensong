class_name FallingStar
extends RefCounted
## A star falls on some clear nights (12-26, an agent's idea on the person's word to go on inventing content: ○, not ●): it goes over whoever looks, comes
## down on the grass far from the altar's light, and leaves crystals of one element there (Element.CRYSTALS), for whoever dares to fetch them by night.
## Pure like Weather, and by its day (Main.sky_day): the night, the hour and the tile follow from the world's seed. Only what it leaves is in the world: a
## loose drop, put there by the host (or the lone player's game) in the tick it lands. What one sees of it is Star3D's.

## PROVISIONAL, all of these: how many nights of 100 have one, when in the night it lands (shares of it), the crystals it leaves (least, most).
const CHANCE: int = 40
const WHEN: Vector2 = Vector2(0.12, 0.5)
const CRYSTALS: Vector2i = Vector2i(2, 3)
## How far from the light's edge and the map's it lands (tiles), and how far from the altar at most.
const FROM_LIGHT: int = 6
const FROM_EDGE: int = 7
const FARTHEST: int = 38
const TRIES: int = 400
## It is seen this long before it lands (ticks).
const FALL_TICKS: int = 200


## The tick of day `day` it lands at (-1: none that night).
static func tick_of(world_seed: int, day: int) -> int:
	if int(Weather.chance(world_seed, day, 0, "star") * 100.0) >= CHANCE:
		return -1
	var t: int = Config.DAY_TICKS + int(Config.NIGHT_TICKS * lerpf(WHEN.x, WHEN.y, Weather.chance(world_seed, day, 1, "star")))
	var w: Weather = Weather.at(world_seed, day, t)
	return t if w.rain <= 0.0 and w.fog <= 0.0 else -1  # nobody sees it through the clouds


## Where it lands: a free tile of grass out in the dark, that one can walk to ((-1, -1): there is none).
static func spot(data: WorldData, day: int) -> Vector2i:
	if not data.altar_rect.has_area():
		return Vector2i(-1, -1)
	var zone: SafeZone = SafeZone.for_world(data)
	var altar: Vector2i = data.altar_rect.get_center()
	var least: float = zone.radius / Config.TILE + FROM_LIGHT
	var walk: Dictionary[Vector2i, bool] = {}
	for i: int in TRIES:
		var a: float = Weather.chance(data.world_seed, day, i, "angle") * TAU
		var far: float = lerpf(least, FARTHEST, Weather.chance(data.world_seed, day, i, "far"))
		var c: Vector2i = altar + Vector2i((Vector2.from_angle(a) * far).round())
		if not Rect2i(Vector2i.ZERO, data.size).grow(-FROM_EDGE).has_point(c) or not DecorView.free_grass(data, c) or Purify.is_corrupted(data, c):
			continue
		if walk.is_empty():
			walk = _walkable(data, altar + Vector2i(0, data.altar_rect.size.y))
		if walk.has(c):
			return c
	return Vector2i(-1, -1)


## What it leaves on its tile, as it lands at tick `ticks` of day `day` (empty: none now, no place, or the map holds all the drops it may).
static func landing(data: WorldData, day: int, ticks: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or day < 0 or ticks < Config.DAY_TICKS or ticks != tick_of(data.world_seed, day) or data.drops.size() >= Config.MAX_DROPS:
		return out
	var c: Vector2i = spot(data, day)
	if c.x < 0:
		return out
	var n: int = CRYSTALS.x + int(Weather.chance(data.world_seed, day, 2, "star") * (CRYSTALS.y - CRYSTALS.x + 0.999))
	out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), crystal(data.world_seed, day), n, ItemDB.Grade.NONE,
		c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))
	return out


static func crystal(world_seed: int, day: int) -> StringName:
	return Element.CRYSTALS[mini(int(Weather.chance(world_seed, day, 3, "star") * Element.CRYSTALS.size()), Element.CRYSTALS.size() - 1)]


## Whether what it left still lies on tile `c`.
static func lies(data: WorldData, c: Vector2i) -> bool:
	for d: WorldData.Drop in data.drops.values():
		if Element.CRYSTALS.has(d.item) and d.cell() == c:
			return true
	return false


## The tiles one can walk to from `start`.
static func _walkable(data: WorldData, start: Vector2i) -> Dictionary[Vector2i, bool]:
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var next: Array[Vector2i] = [start]
	var all: Rect2i = Rect2i(Vector2i.ZERO, data.size)
	var blocked: PackedByteArray = data.blocked_grid()
	while not next.is_empty():
		var c: Vector2i = next.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
			var n: Vector2i = c + step
			if all.has_point(n) and not seen.has(n) and blocked[n.y * data.size.x + n.x] == 0:
				seen[n] = true
				next.append(n)
	return seen
