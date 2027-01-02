class_name NoonFlock
extends RefCounted
## The sparrows of midday (docs/design/life-first.md, "막히는 곳" 4; from the third day: life-hours.md, ○): from day FROM_DAY on a share of what the morning would bring back to the fields (KEPT) waits
## till midday and comes up then in one place, and a flock comes down on it (Wild3D): something to go and see when the morning's things are done. By count, the
## day's things came within three minutes of the dawn, and the five after them were empty.
## Counted anew at midday (WildGrowth.short): what he picked that morning makes room, there is never more than a new world has, and with no two of a family to
## come up (PAIR) neither herbs nor sparrows are there: a flock on bare grass would be a walk for nothing. The morning looks ahead for that (WildGrowth.edits):
## of a family that would not come it keeps none back. One family is enough: a ring of mushrooms nobody picks leaves the fields too many for days.
## Pure, from the map, the day and the clock: nothing is saved and nothing new sent. The host puts it down edit by edit (`grows`); the flock and its word are each
## machine's own, off the map (`there`).

## PROVISIONAL (○ by the lead; by count on the recorded days: at 4 to 5 minutes the longest empty stretch is shortest): the first such day, the tick of the day,
## until when it is told of and the birds stay (the dusk), and how many of a family wait for it.
const FROM_DAY: int = 3
const AT: int = 270 * 60
const UNTIL: int = Config.DAY_TICKS - Config.DUSK_TICKS
const KEPT: Dictionary[StringName, int] = {&"wild": 2, &"mushroom": 2}
## The fewest of a family that come: by two of it the place is known again (`there`).
const PAIR: int = 2
## PROVISIONAL (by eye): where they stand about its middle, how many middles are tried, and how far from the altar it is (tiles). The two of a family stand as
## no two in a ring of mushrooms do (WildGrowth.RING, RING_HEART).
const PLACE: Dictionary[StringName, Array] = {&"wild": [Vector2i(-1, 0), Vector2i(1, 1)], &"mushroom": [Vector2i(0, -1), Vector2i(0, 1)]}
const TRIES: int = 600
const NEAR: float = 16.0
const FAR: float = 50.0

## The last ones asked for (_middles: every machine looks them over once a second).
static var _tried: Array[Vector2i] = []
static var _tried_for: Array = []


## How many of family `kin` the morning of day `day` leaves for midday.
static func kept(kin: StringName, day: int) -> int:
	return KEPT.get(kin, 0) if day >= FROM_DAY else 0


## Those of `gone` (what the fields lack of family `kin`) one of which may come up at midday, with room for `room` of the family. Empty: fewer than two would.
static func of_family(kin: StringName, gone: Array, room: int) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(gone.filter(func(id: StringName) -> bool: return Config.GATHER_ON_GRASS.has(id)))
	var most: int = KEPT.get(kin, 0)
	if mini(mini(most, out.size()), room) < PAIR:
		out.clear()
	return out


## Whether tick `ticks` of the day is one it is there on.
static func is_time(ticks: int) -> bool:
	return ticks >= AT and ticks < UNTIL


## What comes up on surface `data` as its clock goes from tick `was` to `now` of a day: nothing but at midday. `bodies`: the feet (px) of who is up there: none
## of them sees it come (WildGrowth.spot_ok). `quiet`: the first entrance has herbs of its own, which are none of the fields' (WildGrowth.edits).
static func grows(data: WorldData, was: int, now: int, bodies: Array[Vector2] = [], quiet: bool = false) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if was >= AT or now < AT or data == null or data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area() or data.progress == null \
			or data.progress.day < FROM_DAY:
		return out
	var day: int = data.progress.day
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, Config.WILD_SALT, "noon", "what"])
	var grown: Dictionary[Vector2i, StringName] = {}  # by its place about the middle
	var short: WildGrowth.Short = WildGrowth.short(data, quiet)
	for kin: StringName in KEPT:
		var some: Array[StringName] = of_family(kin, short.missing[kin], short.whole[kin] - short.stands[kin])
		for n: int in mini(KEPT[kin], some.size()):
			var by: Vector2i = PLACE[kin][n]
			grown[by] = some.pop_at(rng.randi_range(0, some.size() - 1))
	if grown.is_empty():
		return out
	var zone: SafeZone = SafeZone.for_world(data)
	for middle: Vector2i in _middles(data, day):
		var off: float = (Vector2(middle) + Vector2(0.5, 0.5)).distance_to(zone.center / Config.TILE)
		if off < NEAR or off > FAR or not grown.keys().all(func(by: Vector2i) -> bool: return WildGrowth.spot_ok(data, middle + by, Terrain.GRASS, zone, bodies)):
			continue
		for by: Vector2i in grown:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, middle + by, WorldItems.value_of(grown[by])))
		return out
	return out


## The tiles where what came up at midday of day `day` still stands (empty: nothing did, or no two of a family are left: it is as good as picked).
static func there(data: WorldData, day: int) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	if data == null or data.map_id != Config.MAP_SURFACE or day < FROM_DAY:
		return none
	for middle: Vector2i in _middles(data, day):
		var cells: Array[Vector2i] = []
		var pair: bool = false
		for kin: StringName in PLACE:
			var before: int = cells.size()
			for by: Vector2i in PLACE[kin]:
				if data.in_bounds(middle + by) and data.get_value(WorldData.Layer.VEGETATION, middle + by) > 0 \
						and WildGrowth.family(WorldItems.gatherable_at(data, middle + by)) == kin:
					cells.append(middle + by)
			pair = pair or cells.size() - before == 2
		if pair:
			return cells
	return none


## The places tried on day `day`, in turn: the same ones whatever has become of the map.
static func _middles(data: WorldData, day: int) -> Array[Vector2i]:
	var which: Array = [data.world_seed, day, data.size]
	if which != _tried_for:
		_tried_for = which
		_tried = []
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash([data.world_seed, day, Config.WILD_SALT, "noon"])
		for i: int in TRIES:
			_tried.append(Vector2i(rng.randi_range(0, data.size.x - 1), rng.randi_range(0, data.size.y - 1)))
	return _tried
