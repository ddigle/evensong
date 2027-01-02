class_name Reclaimed
extends RefCounted
## Ground taken back (docs/design/life-days.md, ○): a small heretic shrine that was broken (CorruptionSpread) with no ash left close round it. From the next
## dawn on one of them has herbs or mushrooms, MANY at the most, besides the fields' own (WildGrowth.short). Pure, and read off the map: nothing is stored, and
## a guest's machine knows it as the host's does. Ash that creeps back over it takes it away again till that is cleansed. From ALL_TIER on it comes up on all of them.

const MANY: int = 3
## PROVISIONAL (○ docs/design/life-third.md 2): the altar's tier from which it does so on every one of them each morning.
const ALL_TIER: int = 3
## PROVISIONAL (counted over 120 worlds: 13 tiles, which take three holy waters at the most, and one of the paladin's channels beside a broken shrine): how far
## round it the ash has to go, in steps.
const ROUND: int = 2
## How far from it (tiles) things may come up, where the nearer ones are taken.
const REACH: int = 4
const KINDS: Array[Array] = [WildGrowth.HEART_OF, WildGrowth.RING_OF]
## For a guest (SessionClient.sprung): how many came up on such ground, and by which shrines (AT with the tile's number on the map).
const GREW: StringName = &"reclaimed"
const AT: String = "reclaimed_at_"


## By shrine `c` something came up (into `sprung`), and by which of them it did. Before ALL_TIER the last alone: theirs comes after the fields' own, one of which
## may have come up by another.
static func note_grew(sprung: Dictionary[StringName, int], data: WorldData, c: Vector2i) -> void:
	if WorldProgress.tier_of(data) < ALL_TIER:
		for other: Vector2i in grew_by(sprung, data):
			sprung.erase(StringName(AT + str(other.y * data.size.x + other.x)))
	sprung[StringName(AT + str(c.y * data.size.x + c.x))] = 1


static func grew_by(sprung: Dictionary[StringName, int], data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for kin: StringName in sprung:
		if is_at(kin):
			var i: int = String(kin).trim_prefix(AT).to_int()
			out.append(Vector2i(i % data.size.x, i / data.size.x))
	return out


static func is_at(kin: StringName) -> bool:
	return String(kin).begins_with(AT)


## The tiles whose ash counts for the shrine on tile `c`.
static func round_of(c: Vector2i) -> Array[Vector2i]:
	return _about(c, ROUND).filter(func(t: Vector2i) -> bool: return absi(t.x - c.x) + absi(t.y - c.y) <= ROUND)


static func ash_left(data: WorldData, c: Vector2i) -> int:
	return round_of(c).filter(func(t: Vector2i) -> bool: return Purify.is_corrupted(data, t)).size()


## The nearest broken shrine within `reach` tiles of tile `c` (Walls.NO_CELL: none).
static func broken_by(data: WorldData, c: Vector2i, reach: int = REACH) -> Vector2i:
	var best: Vector2i = Walls.NO_CELL
	for y: int in range(c.y - reach, c.y + reach + 1):  # (looked for each tick: no list of tiles is made)
		for x: int in range(c.x - reach, c.x + reach + 1):
			var t: Vector2i = Vector2i(x, y)
			if data.get_value(WorldData.Layer.PLACEABLE, t) == WorldData.PLACEABLE_ASH_SHRINE_BROKEN \
					and (best == Walls.NO_CELL or (t - c).length_squared() < (best - c).length_squared()):
				best = t
	return best


## The shrines whose ground is taken back.
static func grounds(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: Rect2i in data.footprints(WorldData.PLACEABLE_ASH_SHRINE_BROKEN):
		for i: int in r.get_area():
			var c: Vector2i = r.position + Vector2i(i % r.size.x, i / r.size.x)
			if ash_left(data, c) == 0:
				out.append(c)
	return out


## The herbs and mushrooms that lie by the shrine on tile `c`.
static func lying(data: WorldData, c: Vector2i) -> Array[Vector2i]:
	return _about(c, REACH).filter(func(t: Vector2i) -> bool: return data.in_bounds(t) and is_kind(WorldItems.gatherable_at(data, t)))


static func lying_by(data: WorldData, all: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in all:
		out.append_array(lying(data, c))
	return out


static func is_kind(id: StringName) -> bool:
	return KINDS.any(func(of: Array) -> bool: return of.has(id))


## The ground taken back that tile `c` is on (Walls.NO_CELL: none).
static func ground_of(data: WorldData, c: Vector2i) -> Vector2i:
	var at: Vector2i = broken_by(data, c)
	return at if at != Walls.NO_CELL and ash_left(data, at) == 0 else Walls.NO_CELL


## What comes up on the morning of day `day`: on one ground that has fewer than MANY (from ALL_TIER on, on each of them), herbs or mushrooms till it has as many.
static func grows(data: WorldData, day: int, bodies: Array[Vector2] = []) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area():
		return out
	var left: Array[Vector2i] = grounds(data)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, Config.WILD_SALT, "reclaimed"])
	var of: Array = KINDS[rng.randi_range(0, KINDS.size() - 1)]
	var zone: SafeZone = SafeZone.for_world(data)
	var every: bool = WorldProgress.tier_of(data) >= ALL_TIER
	while (every or out.is_empty()) and not left.is_empty():
		if not out.is_empty():
			of = KINDS[rng.randi_range(0, KINDS.size() - 1)]
		var at: Vector2i = left[rng.randi_range(0, left.size() - 1)]
		left.erase(at)
		var taken: Array[Vector2i] = lying(data, at)
		var open: Array[Vector2i] = _about(at, REACH).filter(func(t: Vector2i) -> bool: return WildGrowth.spot_ok(data, t, Terrain.GRASS, zone, bodies))
		var near: Array[Vector2i] = round_of(at).filter(func(t: Vector2i) -> bool: return open.has(t))
		for turn: int in 3:
			var from: Array[Vector2i] = near if turn == 0 else open.duplicate()
			var apart: int = WildGrowth.APART if turn < 2 else 1  # side by side only where ash lies all about
			while taken.size() < MANY and not from.is_empty():
				var c: Vector2i = from[rng.randi_range(0, from.size() - 1)]
				from.erase(c)
				if not taken.any(func(t: Vector2i) -> bool: return maxi(absi(t.x - c.x), absi(t.y - c.y)) < apart):
					taken.append(c)
					var id: StringName = of[rng.randi_range(0, of.size() - 1)]
					out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, WorldItems.value_of(id)))
	return out


static func _about(c: Vector2i, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			out.append(c + Vector2i(x, y))
	return out
