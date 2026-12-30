class_name LooseRoof
extends RefCounted
## Where the first dungeon's roof is loose (docs/design/foes.md "금 간 천장"; Config.ROOF_*): bends and crossings of its ways, by the world's seed, so every world
## has them and nothing is saved. Not in a room something else happens in, nor before the leader's eyes, nor so near the arrival that no heretic spawns there.

static var _known: Dictionary[Vector3i, Array] = {}


## Their tiles in the first dungeon of `size`, those with the most floor round them first (none: `size` is no first dungeon's).
static func sites(world_seed: int, size: Vector2i) -> Array[Vector2i]:
	var key: Vector3i = Vector3i(world_seed, size.x, size.y)
	if not _known.has(key):
		_known.clear()  # one world at a time
		_known[key] = _sites(world_seed, size)
	var out: Array[Vector2i] = []
	out.assign(_known[key])
	return out


static func middle(site: Vector2i) -> Vector2:
	return (Vector2(site) + Vector2(0.5, 0.5)) * Config.TILE


## Whether the floor there is as it was: nothing built or grown on it.
static func bare(d: WorldData, site: Vector2i) -> bool:
	return d.in_bounds(site) and not Walls.is_wall(d, site) and not Walls.is_face(d, site) and d.get_value(WorldData.Layer.PLACEABLE, site) == 0


static func _sites(world_seed: int, size: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var by: DungeonSet = DungeonSet.of(size)
	if by.sizes[Config.MAP_DUNGEON] != size:
		return out
	var built: Array = DungeonGen.as_made(world_seed, size, Config.MAP_DUNGEON)
	var data: WorldData = built[0]
	var gen: DungeonGen.Layout = built[1]
	var boss: Rect2i = BossRoom.choose(data, gen, world_seed).room
	var picks: QuietRooms.Picks = QuietRooms.of(world_seed, size, Config.MAP_DUNGEON)
	var shut: Array[Rect2i] = [boss, picks.chapel, LostHare.room(world_seed, size), BossRoom.walk_of(gen.rooms[gen.arrival_room]), BossRoom.walk_of(gen.rooms[gen.shrine_room])]
	shut.append_array(picks.ambushes)
	var from_arrival: Dictionary[Vector2i, int] = Arena.arrival_distances(data)
	var rows: Array[Array] = []  # [minus the floor round it, how far in, tile]
	for c: Vector2i in from_arrival:
		if from_arrival[c] < by.spawn_from or shut.any(func(r: Rect2i) -> bool: return r.has_area() and r.grow(Config.ROOF_OFF_ROOMS).has_point(c)) \
				or not bare(data, c) or QuietRooms._boss_sees(data, Config.MAP_DUNGEON, boss, c):
			continue
		var ground: int = 0
		for y: int in range(-2, 3):
			for x: int in range(-2, 3):
				ground += int(from_arrival.has(c + Vector2i(x, y)))
		if ground >= Config.ROOF_FLOOR_LEAST:
			rows.append([-ground, from_arrival[c], c])
	rows.sort()
	for row: Array in rows:
		var c: Vector2i = row[2]
		if out.size() == Config.ROOF_PLACES:
			break
		if out.all(func(o: Vector2i) -> bool: return _apart(o, c) >= Config.ROOF_APART) \
				and picks.marks.all(func(o: Vector2i) -> bool: return _apart(o, c) >= Config.ROOF_OFF_MARKS):
			out.append(c)
	return out


static func _apart(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
