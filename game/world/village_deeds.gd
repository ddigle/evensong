class_name VillageDeeds
extends RefCounted
## What the players did that the village's people can see (docs/design/life.md "발굴", ○): VillagerTalk.Visit lets them speak of it
## (NamesKo.VILLAGER_NOTICES). Read from the surface as it stands, so nothing is stored or sent. An instance is somebody's eyes (look): it reads the map
## anew only when something on it changed.

## A captured creature that lives in the light (by its kind); a stretch of the pilgrims' road lit; a closed, lit room outside the light; a ring of mushrooms
## that stands in the grass; ripe plots nobody picked.
const ROAD: StringName = &"road"
const SHELTER: StringName = &"shelter"
const RING: StringName = &"ring"
const RIPE: StringName = &"ripe"
## PROVISIONAL: from so many plots on it is worth a word.
const RIPE_PLOTS: int = 3
## What comes again and again is news each time; anything else once.
const AGAIN: Array[StringName] = [RING, RIPE]
## PROVISIONAL: how far from the altar's light somebody would come by a room (tiles), and at how many doors at the most, the nearest first (each costs
## about half a millisecond).
const NEAR_TILES: int = 40
const DOORS: int = 12

var _key: Array = []
var _saw: Array[StringName] = []
var _shelter_key: Array = []
var _shelter: bool = false


## `seen`, kept till the map, the altar, what is lit or the collection changes.
func look(data: WorldData, alone: bool) -> Array[StringName]:
	if data == null:
		return []
	var rooms: Array = [data.get_instance_id(), hash(data.layers[WorldData.Layer.WALL]), hash(data.layers[WorldData.Layer.PLACEABLE]), data.altar_rect,
		WorldProgress.radius_px(data)]
	var key: Array = rooms + [hash(data.layers[WorldData.Layer.VEGETATION]), data.collection.bits() if data.collection != null else 0, alone]
	if key != _key:
		if rooms != _shelter_key:
			_shelter_key = rooms
			_shelter = has_shelter(data)
		_key = key
		_saw = _all(data, alone, _shelter)
	return _saw.duplicate()


## All that is to be seen on `data`; nothing while the altar is carried (no light, no creature in it). `alone`: played alone (the pilgrim comes only then).
static func seen(data: WorldData, alone: bool) -> Array[StringName]:
	return _all(data, alone, has_shelter(data)) if data != null else [] as Array[StringName]


static func _all(data: WorldData, alone: bool, shelter: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area():
		return out
	out.append_array(VillageBeasts.living(data.collection))
	if alone and has_road(data):
		out.append(ROAD)
	if shelter:
		out.append(SHELTER)
	if has_ring(data):
		out.append(RING)
	if ripe(data) >= RIPE_PLOTS:
		out.append(RIPE)
	return out


static func has_road(data: WorldData) -> bool:
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(data)
	return not PilgrimRoad.lit(all, 0).is_empty() or not PilgrimRoad.lit(all, 1).is_empty()


## Whether a Shelter stands outside the altar's light and not far from it: looked for by the shut doors (a shelter has one; there are fewer of them than
## of lamps).
static func has_shelter(data: WorldData) -> bool:
	if not data.altar_rect.has_area():
		return false
	var zone: SafeZone = SafeZone.for_world(data)
	var far: float = zone.radius + NEAR_TILES * Config.TILE
	var grid: PackedByteArray = data.layers[WorldData.Layer.WALL]
	var doors: Array[Vector2i] = []
	for hits: int in Walls.HITS_MAX + 1:
		var door: int = Walls.pack(Walls.KIND_DOOR, hits)
		var i: int = grid.find(door)
		while i >= 0:
			var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
			i = grid.find(door, i + 1)
			if Villagers.feet(c).distance_to(zone.center) <= far and DungeonGen.STEPS.any(func(d: Vector2i) -> bool: return not zone.is_in_safe_zone(Villagers.feet(c + d))):
				doors.append(c)
	doors.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Villagers.feet(a).distance_squared_to(zone.center) < Villagers.feet(b).distance_squared_to(zone.center))
	for c: Vector2i in doors.slice(0, DOORS):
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
