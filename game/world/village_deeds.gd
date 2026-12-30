class_name VillageDeeds
extends RefCounted
## What the players did that the village's people can see (docs/design/life.md "발굴", ○): VillagerTalk.Visit lets them speak of it
## (NamesKo.VILLAGER_NOTICES). Read from the surface as it stands, so nothing is stored or sent. An instance is somebody's eyes: `look` tells
## what they saw and costs next to nothing; the rooms are gone round beforehand, a door a tick (mind, step), when something on the map changed.

## A captured creature that lives in the light (by its kind); a stretch of the pilgrims' road lit; a closed, lit room outside the light; a ring of mushrooms
## that stands in the grass; ripe plots nobody picked.
const ROAD: StringName = &"road"
const SHELTER: StringName = &"shelter"
const RING: StringName = &"ring"
const RIPE: StringName = &"ripe"
## The hare (LostHare): it lives in the village, or it ran down into the first dungeon and nobody brought it back yet.
const HARE: StringName = LostHare.KEY
const HARE_GONE: StringName = &"hare_gone"
## PROVISIONAL: from so many plots on it is worth a word.
const RIPE_PLOTS: int = 3
## What comes again and again is news each time; anything else once.
const AGAIN: Array[StringName] = [RING, RIPE]
## PROVISIONAL: how far from the altar's light somebody would come by a room (tiles).
const NEAR_TILES: int = 40

var _key: Array = []
var _saw: Array[StringName] = []
## The map the rooms were looked at on (_rooms_key), the doors still to be tried, and whether a shelter was found.
var _rooms: Array = []
var _doors: Array[Vector2i] = []
var _shelter: bool = false


## `seen` but for a shelter not looked for yet on the map as it is (knows).
func look(data: WorldData) -> Array[StringName]:
	if data == null:
		return []
	var known: bool = knows(data)
	var key: Array = _rooms_key(data) + [hash(data.layers[WorldData.Layer.VEGETATION]), data.collection.bits() if data.collection != null else 0, known and _shelter,
		_hare(data)]
	if key != _key:
		_key = key
		_saw = _all(data, known and _shelter)
	return _saw.duplicate()


## Whether every door of `data` as it is was tried that is to be.
func knows(data: WorldData) -> bool:
	return _doors.is_empty() and _rooms == _rooms_key(data)


## Asked now and then: a map that changed has its doors tried anew, by the ticks to come (step).
func mind(data: WorldData) -> void:
	var rooms: Array = _rooms_key(data)
	if rooms != _rooms:
		_rooms = rooms
		_doors = doors_near(data)
		_shelter = false


## Once a tick: tries one door (about half a millisecond). On a map that changed since `mind` it begins anew: what a door led to for a moment is no answer.
func step(data: WorldData) -> void:
	if _doors.is_empty():
		return
	if _rooms != _rooms_key(data):
		mind(data)
		if _doors.is_empty():
			return
	var c: Vector2i = _doors.pop_front()
	if opens_shelter(data, c):
		_shelter = true
		_doors.clear()


static func _rooms_key(data: WorldData) -> Array:
	return [data.get_instance_id(), hash(data.layers[WorldData.Layer.WALL]), hash(data.layers[WorldData.Layer.PLACEABLE]), data.altar_rect, WorldProgress.radius_px(data)]


## All that is to be seen on `data`; nothing while the altar is carried (no light, no creature in it).
static func seen(data: WorldData) -> Array[StringName]:
	return _all(data, has_shelter(data)) if data != null else [] as Array[StringName]


static func _all(data: WorldData, shelter: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if data.map_id != Config.MAP_SURFACE or not data.altar_rect.has_area():
		return out
	out.append_array(VillageBeasts.living(data.collection))
	if not _hare(data).is_empty():
		out.append(_hare(data))
	if has_road(data):
		out.append(ROAD)
	if shelter:
		out.append(SHELTER)
	if has_ring(data):
		out.append(RING)
	if ripe(data) >= RIPE_PLOTS:
		out.append(RIPE)
	return out


static func _hare(data: WorldData) -> StringName:
	if LostHare.lives(data.progress):
		return HARE
	return HARE_GONE if data.progress != null and data.progress.day >= LostHare.FROM_DAY else &""


static func has_road(data: WorldData) -> bool:
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(data)
	return not PilgrimRoad.lit(all, 0).is_empty() or not PilgrimRoad.lit(all, 1).is_empty()


## Whether a Shelter stands outside the altar's light and not far from it: looked for by the shut doors (a shelter has one; there are fewer of them than
## of lamps).
static func has_shelter(data: WorldData) -> bool:
	return doors_near(data).any(func(c: Vector2i) -> bool: return opens_shelter(data, c))


## The shut doors with a side outside the altar's light and within NEAR_TILES of it, the nearest first.
static func doors_near(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not data.altar_rect.has_area():
		return out
	var zone: SafeZone = SafeZone.for_world(data)
	var grid: PackedByteArray = data.layers[WorldData.Layer.WALL]
	for hits: int in Walls.HITS_MAX + 1:
		var door: int = Walls.pack(Walls.KIND_DOOR, hits)
		var i: int = grid.find(door)
		while i >= 0:
			var off: float = Villagers.feet(Vector2i(i % data.size.x, i / data.size.x)).distance_to(zone.center)
			if off > zone.radius - Config.TILE and off <= zone.radius + NEAR_TILES * Config.TILE:
				out.append(Vector2i(i % data.size.x, i / data.size.x))
			i = grid.find(door, i + 1)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Villagers.feet(a).distance_squared_to(zone.center) < Villagers.feet(b).distance_squared_to(zone.center))
	return out


## Whether the shut door on `c` leads into a Shelter outside the light.
static func opens_shelter(data: WorldData, c: Vector2i) -> bool:
	var zone: SafeZone = SafeZone.for_world(data)
	return DungeonGen.STEPS.any(func(d: Vector2i) -> bool: return not zone.is_in_safe_zone(Villagers.feet(c + d)) and Shelter.holds(data, c + d))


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
