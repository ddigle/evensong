class_name WildGrowth
extends RefCounted
## The wild herbs, mushrooms and stones come back (docs/design/life.md "채집과 농사"): each morning a share of what lies on the surface at a world's
## start (Config.GATHER_ON_GRASS, GATHER_ON_ASH) grows again where something was taken, never more than there was at first, so nobody who comes late
## finds the fields bare and nobody gets rich on them. After a night that ended in rain the mushrooms come twice as thick.
## A morning of fog may bring a ring of mushrooms besides (`ring`), and one left whole till the next morning herbs in its middle (`kept`).
## After an afternoon or a night of wind a sprout stands on a plot somebody tilled and left bare (`sown`).
## Pure: from the map as it is and the day, so nothing is stored; the host's to call (Morning.break_on), its edits go the way every edit goes.
## Nothing grows in the altar's light or by the village, under a tree, on or before what was built, or where somebody would see it appear (`bodies`);
## and nothing at all on a morning the altar is carried: it would come up on the altar's own place, and nobody could set it down there again.
## A share of the herbs and mushrooms waits for midday from the fifth day on (NoonFlock).

## PROVISIONAL (by count): how many tiles are tried for each thing, and how far two that grow on one morning keep apart at the least (tiles).
const TRIES: int = 60
const APART: int = 2
## PROVISIONAL, these three (by eye and by count): the ring's tiles about its middle, how many middles are tried for it (all its tiles must be free, and those of its middle), and what grows in it (one kind a ring).
const RING: Array[Vector2i] = [Vector2i(3, 0), Vector2i(2, 2), Vector2i(0, 3), Vector2i(-2, 2), Vector2i(-3, 0), Vector2i(-2, -2), Vector2i(0, -3),
	Vector2i(2, -2)]
const RING_TRIES: int = 400
const NO_RING: Vector2i = Vector2i(-1, -1)
const RING_OF: Array[StringName] = [&"mushroom_a", &"mushroom_b", &"mushroom_c", &"mushroom_d"]
## PROVISIONAL (by eye): the tiles in a ring where herbs come up, and what (one kind a ring).
const RING_HEART: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]
const HEART_OF: Array[StringName] = [&"wild_healing", &"wild_buff", &"wild_poison"]

## Round the first dungeon's entrance, from the morning after its heretic shrine broke on (docs/design/life-first.md 3, ○): so many healing herbs, and within
## how many tiles of it they are looked for, the nearest first (PROVISIONAL; by count: with nine days of ash round it left as it is there are 16 free tiles).
const ENTRANCE_HERBS: int = 3
const ENTRANCE_REACH: Array[int] = [4, 6, 8]

## The crops the wind carries: those anybody may plant (the poison herb is the herbalist's, ● R37). How far a sprout keeps from who stands there (tiles).
const SOWN_OF: Array[int] = [Farming.KIND_HEALING, Farming.KIND_BUFF]
const SOWN_AWAY: float = 2.0
const SPROUT_STAGE: int = 1


## The morning of day `day` (the one that begins): what grows. `rained`: the night before it ended in rain (rained_on). `bodies`: the feet (px) of who stands on `data`.
## `quiet`: the entrance has its own herbs (by_entrance), which are none of the fields'. `lamps`: the village's were all lit by hand the evening before
## (LampEvening): twice the herbs and mushrooms.
static func edits(data: WorldData, day: int, rained: bool = false, bodies: Array[Vector2] = [], quiet: bool = false,
		lamps: bool = false) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area():
		return out
	var lacks: Short = short(data, quiet)
	var whole: Dictionary[StringName, int] = lacks.whole
	var missing: Dictionary[StringName, Array] = lacks.missing
	var stands: Dictionary[StringName, int] = lacks.stands
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, Config.WILD_SALT])
	var zone: SafeZone = SafeZone.for_world(data)
	var ash: Array[Vector2i] = []
	var taken: Array[Vector2i] = []
	var kept: Dictionary[StringName, int] = {}  # by family: what waits for midday, and
	var waits: int = 0  # how many of them would come then
	for kin: StringName in missing:
		var many: int = ceili(whole[kin] / float(Config.WILD_DAYS))
		if rained and kin == &"mushroom":
			many *= 2
		var gone: Array = missing[kin]
		if lamps and kin != &"stone":
			var kinds: Array[StringName] = Config.GATHER_ON_GRASS.keys().filter(func(id: StringName) -> bool: return family(id) == kin)
			for n: int in whole[kin] + many - stands.get(kin, 0) - gone.size():  # a morning's share beyond what a new world has: it shows where little was picked
				gone.append(kinds[rng.randi_range(0, kinds.size() - 1)])
			many *= 2
		kept[kin] = NoonFlock.kept(kin, day) if not lamps else 0  # what the lamps promised is there in the morning
		var grown: int = _grow(out, data, rng, gone, many - kept[kin], ash, zone, taken, bodies)
		var on_grass: int = gone.filter(func(id: StringName) -> bool: return Config.GATHER_ON_GRASS.has(id)).size()
		waits += mini(mini(kept[kin], on_grass), maxi(whole[kin] - stands[kin] - grown, 0))
	if waits < NoonFlock.LEAST:  # too few to make a place of: now, then, or who picks one family alone would never see them
		for kin: StringName in missing:
			_grow(out, data, rng, missing[kin], kept[kin], ash, zone, taken, bodies)
	return out


## Puts up to `many` of `gone` (item ids, taken out of it) on their places, into `out`. How many found one.
static func _grow(out: Array[EditLog.WorldEdit], data: WorldData, rng: RandomNumberGenerator, gone: Array, many: int, ash: Array[Vector2i], zone: SafeZone,
		taken: Array[Vector2i], bodies: Array[Vector2]) -> int:
	var grown: int = 0
	for n: int in mini(many, gone.size()):
		var k: int = rng.randi_range(0, gone.size() - 1)
		var id: StringName = gone[k]
		gone.remove_at(k)
		var on_ash: bool = Config.GATHER_ON_ASH.has(id)
		if on_ash and ash.is_empty():
			ash.append_array(_cells_of(data, Terrain.ASH))
		var c: Vector2i = _spot(data, rng, Terrain.ASH if on_ash else Terrain.GRASS, ash, zone, taken, bodies)
		if c.x >= 0:
			grown += 1
			taken.append(c)
			out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, WorldItems.value_of(id)))
	return grown


## How the fields of `data` stand to a new world's, by family.
class Short:
	extends RefCounted
	var whole: Dictionary[StringName, int] = {}  # what a new world has
	var missing: Dictionary[StringName, Array] = {}  # its items short of that, one entry each
	var stands: Dictionary[StringName, int] = {}  # and how many of it there are


## `quiet`: edits.
static func short(data: WorldData, quiet: bool = false) -> Short:
	var out: Short = Short.new()
	var there: PackedInt32Array = []
	there.resize(WorldItems.GATHERABLES.size() + 1)
	for v: int in data.layers[WorldData.Layer.VEGETATION]:
		if v > 0 and v < there.size():
			there[v] += 1
	if quiet:
		there[WorldItems.value_of(HEART_OF[0])] -= mini(entrance_herbs(data).size(), ENTRANCE_HERBS)
	for counts: Dictionary[StringName, int] in [Config.GATHER_ON_GRASS, Config.GATHER_ON_ASH] as Array[Dictionary]:
		for id: StringName in counts:
			var kin: StringName = family(id)
			out.whole[kin] = out.whole.get(kin, 0) + counts[id]
			out.stands[kin] = out.stands.get(kin, 0) + there[WorldItems.value_of(id)]
			if not out.missing.has(kin):
				out.missing[kin] = []
			for n: int in counts[id] - there[WorldItems.value_of(id)]:
				out.missing[kin].append(id)
	return out


## The healing herbs that lie round the first dungeon's entrance.
static func entrance_herbs(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var way: Rect2i = SurfaceGen.entrance_rect(data)
	if way.has_area():
		for c: Vector2i in _round(way, 0, ENTRANCE_REACH[-1]):
			if data.in_bounds(c) and WorldItems.gatherable_at(data, c) == HEART_OF[0]:
				out.append(c)
	return out


## Whether `value` put on tile `c` is one of those.
static func is_by_entrance(data: WorldData, c: Vector2i, value: int) -> bool:
	var way: Rect2i = SurfaceGen.entrance_rect(data)
	return value == WorldItems.value_of(HEART_OF[0]) and way.has_area() and way.grow(ENTRANCE_REACH[-1]).has_point(c)


## What grows by the first dungeon's entrance on the morning of day `day`, its heretic shrine broken: healing herbs, up to ENTRANCE_HERBS there, on clean grass.
static func by_entrance(data: WorldData, day: int, bodies: Array[Vector2] = []) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area():
		return out
	var way: Rect2i = SurfaceGen.entrance_rect(data)
	var taken: Array[Vector2i] = entrance_herbs(data)
	if not way.has_area() or taken.size() >= ENTRANCE_HERBS:
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, Config.WILD_SALT, "entrance"])
	var zone: SafeZone = SafeZone.for_world(data)
	var from: int = 0
	for reach: int in ENTRANCE_REACH:
		var near: Array[Vector2i] = _round(way, from, reach).filter(func(c: Vector2i) -> bool: return spot_ok(data, c, Terrain.GRASS, zone, bodies))
		from = reach
		while taken.size() < ENTRANCE_HERBS and not near.is_empty():
			var c: Vector2i = near[rng.randi_range(0, near.size() - 1)]
			near.erase(c)
			if not taken.any(func(t: Vector2i) -> bool: return maxi(absi(t.x - c.x), absi(t.y - c.y)) < APART):
				taken.append(c)
				out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, WorldItems.value_of(HEART_OF[0])))
	return out


## The tiles round `rect` that are farther than `from` tiles from it and no farther than `to`.
static func _round(rect: Rect2i, from: int, to: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var all: Rect2i = rect.grow(to)
	for y: int in range(all.position.y, all.end.y):
		for x: int in range(all.position.x, all.end.x):
			if not rect.grow(from).has_point(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## The ring of mushrooms of a morning in fog (docs/design/life.md "발굴"), somewhere on the grass; after the day's `edits` were put down. None while
## there are more mushrooms than a new world has (rings not picked: a few can stand at once), so they never pile up; none where no place takes it whole.
static func ring(data: WorldData, day: int, bodies: Array[Vector2] = []) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area() \
			or Weather.kind_of(data.world_seed, day, 0) != Weather.Kind.FOG:
		return out
	var room: int = 0
	for counts: Dictionary[StringName, int] in [Config.GATHER_ON_GRASS, Config.GATHER_ON_ASH] as Array[Dictionary]:
		for id: StringName in counts:
			room += counts[id] if family(id) == &"mushroom" else 0
	for v: int in data.layers[WorldData.Layer.VEGETATION]:
		if v > 0 and v <= WorldItems.GATHERABLES.size() and family(WorldItems.gatherable_for(v)) == &"mushroom":
			room -= 1
	if room < 0:
		return out
	var rng: RandomNumberGenerator = _ring_rng(data, day)
	var value: int = _ring_value(rng)
	var zone: SafeZone = SafeZone.for_world(data)
	for i: int in RING_TRIES:
		var middle: Vector2i = _ring_middle(rng, data)
		if (RING + RING_HEART).all(func(off: Vector2i) -> bool: return spot_ok(data, middle + off, Terrain.GRASS, zone, bodies)):
			for off: Vector2i in RING:
				out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, middle + off, value))
			return out
	return out


## The herbs in the middle of yesterday's ring, if it stood the day and the night. Nothing is stored for it: a ring comes up only on a morning in fog,
## and yesterday's is of the kind and on one of the places `ring` tried then. So an older one still left there has them anew now and then, the day after
## another fog: by count 17 times again on 30 rings nobody ever picked, in 3000 days. Before the day's `edits` are put down. Whoever waits by it sees them come.
static func kept(data: WorldData, day: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or not data.altar_rect.has_area():
		return out
	var rng: RandomNumberGenerator = _ring_rng(data, day - 1)
	var middle: Vector2i = ring_there(data, day - 1, rng)
	if middle == NO_RING:
		return out
	var zone: SafeZone = SafeZone.for_world(data)
	var herb: int = WorldItems.value_of(HEART_OF[rng.randi_range(0, HEART_OF.size() - 1)])
	for off: Vector2i in RING_HEART:
		if spot_ok(data, middle + off, Terrain.GRASS, zone):
			out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, middle + off, herb))
	return out


## The middle of the ring day `day` brought, while it stands whole (NO_RING: none does, or that morning had no fog). `rng`: its numbers from the first.
static func ring_there(data: WorldData, day: int, rng: RandomNumberGenerator = null) -> Vector2i:
	if data == null or data.map_id != Config.MAP_SURFACE or Weather.kind_of(data.world_seed, day, 0) != Weather.Kind.FOG:
		return NO_RING
	if rng == null:
		rng = _ring_rng(data, day)
	var value: int = _ring_value(rng)
	for i: int in RING_TRIES:
		var middle: Vector2i = _ring_middle(rng, data)
		if RING.all(func(off: Vector2i) -> bool: return data.get_value(WorldData.Layer.VEGETATION, middle + off) == value):
			return middle
	return NO_RING


## The sprout the wind sowed (docs/design/life.md "발굴") on the morning of day `day`, if it blew before that (blew_on): one, on a bare plot where a crop would
## live, of a kind that grows on the fields already, else the healing herb. None while a crop just planted or sprung stands dry there; a withered one,
## which nobody can take away, hinders none. So fields nobody looks after fill too, one plot after a wind at the most and no faster than the rain waters what
## stands: a village's ten in some sixty days. The map alone does not tell those from a small field that is looked after.
static func sown(data: WorldData, day: int, bodies: Array[Vector2] = []) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area() or not blew_on(data.world_seed, day - 1):
		return out
	var kinds: Array[int] = []
	for v: int in data.layers[WorldData.Layer.VEGETATION]:
		var f: Farming.Field = Farming.Field.of(v) if v >= Config.FIELD_BASE else null
		if f == null or f.kind == Farming.KIND_NONE:
			continue
		if not f.withered and f.stage <= SPROUT_STAGE and not f.wet:
			return out
		if SOWN_OF.has(f.kind) and not kinds.has(f.kind):
			kinds.append(f.kind)
	kinds.sort()
	var zone: SafeZone = SafeZone.for_world(data)
	var lies: Dictionary[Vector2i, bool] = {}
	for id: int in data.drops:
		lies[data.drops[id].cell()] = true
	var bare: Array[Vector2i] = _cells_of(data, Terrain.SOIL).filter(func(c: Vector2i) -> bool:
		var f: Farming.Field = Farming.field_at(data, c)
		return (data.get_value(WorldData.Layer.VEGETATION, c) == 0 or f != null and f.kind == Farming.KIND_NONE) \
			and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and not Movement.is_blocked(data, c) and not data.has_floor_piece(c) \
			and not lies.has(c) \
			and not bodies.any(func(b: Vector2) -> bool: return ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(b) < SOWN_AWAY * Config.TILE) \
			and Farming.withers_at(data, c, zone).is_empty())
	if bare.is_empty():
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, Config.WILD_SALT, "wind"])
	var at: Vector2i = bare[rng.randi_range(0, bare.size() - 1)]
	var kind: int = kinds[rng.randi_range(0, kinds.size() - 1)] if not kinds.is_empty() else Farming.KIND_HEALING
	var wet: bool = data.get_value(WorldData.Layer.VEGETATION, at) != 0
	out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, at, Farming.Field.new(kind, SPROUT_STAGE, wet).value()))
	return out


## Whether the wind blew in the afternoon or the night of day `day` of world `world_seed`: its last two spells (about one day in three).
static func blew_on(world_seed: int, day: int) -> bool:
	return range(Weather.SLOTS / 2, Weather.SLOTS).any(func(slot: int) -> bool: return Weather.kind_of(world_seed, day, slot) == Weather.Kind.WIND)


static func _ring_rng(data: WorldData, day: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, Config.WILD_SALT, "ring"])
	return rng


static func _ring_value(rng: RandomNumberGenerator) -> int:
	return WorldItems.value_of(RING_OF[rng.randi_range(0, RING_OF.size() - 1)])


static func _ring_middle(rng: RandomNumberGenerator, data: WorldData) -> Vector2i:
	return Vector2i(rng.randi_range(0, data.size.x - 1), rng.randi_range(0, data.size.y - 1))


## &"wild" (the herbs), &"mushroom" or &"stone".
static func family(id: StringName) -> StringName:
	return StringName(String(id).get_slice("_", 0))


## How many of family `kin` are among `grown`.
static func count_of(grown: Array[EditLog.WorldEdit], kin: StringName) -> int:
	var n: int = 0
	for e: EditLog.WorldEdit in grown:
		if family(WorldItems.gatherable_for(e.value)) == kin:
			n += 1
	return n


## Whether day `day` of world `world_seed` ends in rain: in its last spell, before the next morning (about one morning in four).
static func rained_on(world_seed: int, day: int) -> bool:
	return Weather.kind_of(world_seed, day, Weather.SLOTS - 1) == Weather.Kind.RAIN


static func _spot(data: WorldData, rng: RandomNumberGenerator, terrain: int, ash: Array[Vector2i], zone: SafeZone, taken: Array[Vector2i],
		bodies: Array[Vector2]) -> Vector2i:
	if terrain == Terrain.ASH and ash.is_empty():
		return Vector2i(-1, -1)
	for i: int in TRIES:
		var c: Vector2i = ash[rng.randi_range(0, ash.size() - 1)] if terrain == Terrain.ASH \
			else Vector2i(rng.randi_range(0, data.size.x - 1), rng.randi_range(0, data.size.y - 1))
		if spot_ok(data, c, terrain, zone, bodies) and not taken.any(func(t: Vector2i) -> bool: return maxi(absi(t.x - c.x), absi(t.y - c.y)) < APART):
			return c
	return Vector2i(-1, -1)


## Whether something may grow on tile `c` of ground `terrain`: where a new world has it (SurfaceGen.gatherable_spot_ok), on the map as it was since
## lived in.
static func spot_ok(data: WorldData, c: Vector2i, terrain: int, zone: SafeZone, bodies: Array[Vector2] = []) -> bool:
	if not SurfaceGen.gatherable_spot_ok(data, c, terrain) or Movement.is_blocked(data, c) or data.has_floor_piece(c):
		return false  # blocked: a wall, or the tile its face covers
	var middle: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
	if data.altar_rect.has_area() and middle.distance_to(zone.center) < zone.radius + Config.GATHER_CLEARANCE_TILES * Config.TILE:
		return false
	for b: Vector2 in bodies:
		if middle.distance_to(b) < Config.WILD_AWAY_TILES * Config.TILE:
			return false
	# in front of a trunk or a stump (they grow back) by as much as its crown hides: SurfaceGen.tree_spot_ok seen from below
	for y: int in range(c.y - Config.TREE_CLEAR_BELOW_TILES, c.y + Config.TREE_CLEAR_ABOVE_TILES + 1):
		for x: int in range(c.x - Config.TREE_CLEAR_SIDE_TILES, c.x + Config.TREE_CLEAR_SIDE_TILES + 1):
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) in [WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP]:
				return false
	return data.drops_at(c).is_empty()  # the last: it goes over all the drops


static func _cells_of(data: WorldData, terrain: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var ground: PackedByteArray = data.layers[WorldData.Layer.FLOOR]
	for i: int in ground.size():
		if ground[i] == terrain:
			out.append(Vector2i(i % data.size.x, i / data.size.x))
	return out
