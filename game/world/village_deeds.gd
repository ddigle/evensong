class_name VillageDeeds
extends RefCounted
## What the players did that the village's people can see (docs/design/life.md "발굴", ○): VillagerTalk.Visit lets them speak of it
## (NamesKo.VILLAGER_NOTICES). Read from the surface as it stands, so nothing is stored or sent.

## A captured creature that lives in the light (by its kind); a stretch of the pilgrims' road lit; a closed, lit room outside the light; a ring of mushrooms
## that stands in the grass; ripe plots nobody picked.
const ROAD: StringName = &"road"
const SHELTER: StringName = &"shelter"
const RING: StringName = &"ring"
const RIPE: StringName = &"ripe"
## PROVISIONAL: from so many plots on it is worth a word.
const RIPE_PLOTS: int = 3


## All that is to be seen on `data`. `alone`: played alone (the pilgrim comes only then).
static func seen(data: WorldData, alone: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if data == null or data.map_id != Config.MAP_SURFACE:
		return out
	out.append_array(VillageBeasts.living(data.collection))
	if alone and has_road(data):
		out.append(ROAD)
	if has_shelter(data):
		out.append(SHELTER)
	if has_ring(data):
		out.append(RING)
	if ripe(data) >= RIPE_PLOTS:
		out.append(RIPE)
	return out


static func has_road(data: WorldData) -> bool:
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(data)
	return not PilgrimRoad.lit(all, 0).is_empty() or not PilgrimRoad.lit(all, 1).is_empty()


## Whether a Shelter stands outside the altar's light: looked for by every shut door (a shelter has one; there are fewer of them than of lamps).
static func has_shelter(data: WorldData) -> bool:
	var zone: SafeZone = SafeZone.for_world(data)
	var grid: PackedByteArray = data.layers[WorldData.Layer.WALL]
	for hits: int in Walls.HITS_MAX + 1:
		var door: int = Walls.pack(Walls.KIND_DOOR, hits)
		var i: int = grid.find(door)
		while i >= 0:
			var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
			i = grid.find(door, i + 1)
			for d: Vector2i in DungeonGen.STEPS:
				if not zone.is_in_safe_zone(Villagers.feet(c + d)) and Shelter.holds(data, c + d):
					return true
	return false


## Whether a ring of mushrooms (WildGrowth.ring) stands whole.
static func has_ring(data: WorldData) -> bool:
	var grid: PackedByteArray = data.layers[WorldData.Layer.VEGETATION]
	for id: StringName in WildGrowth.RING_OF:
		var value: int = WorldItems.value_of(id)
		var i: int = grid.find(value)
		while i >= 0:
			var middle: Vector2i = Vector2i(i % data.size.x, i / data.size.x) - WildGrowth.RING[0]
			i = grid.find(value, i + 1)
			if WildGrowth.RING.all(func(off: Vector2i) -> bool: return data.in_bounds(middle + off) and data.get_value(WorldData.Layer.VEGETATION, middle + off) == value):
				return true
	return false


## How many plots are ripe and not withered.
static func ripe(data: WorldData) -> int:
	var n: int = 0
	for kind: int in range(Farming.KIND_NONE + 1, Farming.KIND_COUNT):
		for flags: int in 4:
			n += data.layers[WorldData.Layer.VEGETATION].count(Farming.Field.new(kind, Farming.RIPE_STAGE, flags & 1 != 0, flags & 2 != 0).value())
	return n
