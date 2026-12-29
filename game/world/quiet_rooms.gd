class_name QuietRooms
extends RefCounted
## The rooms of a dungeon that something of their own happens in (docs/design/foes.md, 발굴): picked from the rooms as generated, by the world's
## seed, after everything else, like the boss's room (BossRoom), so every world has them and nothing is saved. Never the arrival's, the shrine's
## or a boss's, nor one so near the arrival that no heretic spawns there (DungeonSet.spawn_from), nor one the boss sees into from its place
## (_boss_sees: whoever fought in there had woken it too). Those deep enough for an elite first (● R70:
## elites deep in; DungeonSet.elite_from), then dead ends (rooms without which every other room is still reached), then those far from the boss.

## How many ambush rooms a dungeon has.
const AMBUSHES: Dictionary[int, int] = {Config.MAP_DUNGEON: 1, Config.MAP_DUNGEON2: 2}

class Picks:
	extends RefCounted
	var ambushes: Array[Rect2i] = []
	## The first dungeon's room farthest from its boss (no area: none).
	var chapel: Rect2i = Rect2i()
	## The side of it the way from the arrival comes in by.
	var door: Vector2i = Vector2i(0, 1)
	## The second dungeon's rooms a tomb may lie in (Tomb), the best first.
	var tombs: Array[Rect2i] = []
	## The first dungeon's places for the elite of the day (DayMark), the roomiest first, and the arrival's tile.
	var marks: Array[Vector2i] = []
	var arrival: Vector2i = Vector2i.ZERO

static var _known: Dictionary[Vector4i, Picks] = {}


## The floors of dungeon `map`'s ambush rooms (`size`: DungeonGen.build's).
static func ambushes(world_seed: int, size: Vector2i, map: int) -> Array[Rect2i]:
	return _of(world_seed, size, map).ambushes.duplicate()


## The floor of dungeon `map`'s chapel (Chapel).
static func chapel(world_seed: int, size: Vector2i, map: int) -> Rect2i:
	return _of(world_seed, size, map).chapel


static func chapel_door(world_seed: int, size: Vector2i, map: int) -> Vector2i:
	return _of(world_seed, size, map).door


## The floors of dungeon `map`'s rooms that may hold the tomb, the best first (more than one: players may have built in the first).
static func tombs(world_seed: int, size: Vector2i, map: int) -> Array[Rect2i]:
	return _of(world_seed, size, map).tombs.duplicate()


## The tiles of dungeon `map` the elite of the day may stand on (DayMark), and the arrival's.
static func marks(world_seed: int, size: Vector2i, map: int) -> Array[Vector2i]:
	return _of(world_seed, size, map).marks.duplicate()


static func arrival(world_seed: int, size: Vector2i, map: int) -> Vector2i:
	return _of(world_seed, size, map).arrival


static func _of(world_seed: int, size: Vector2i, map: int) -> Picks:
	var key: Vector4i = Vector4i(world_seed, size.x, size.y, map)
	if not _known.has(key):
		if _known.keys().any(func(k: Vector4i) -> bool: return k.x != world_seed):
			_known.clear()  # one world at a time
		_known[key] = _pick(world_seed, size, map)
	return _known[key]


static func _pick(world_seed: int, size: Vector2i, map: int) -> Picks:
	var built: Array = DungeonGen.build(world_seed, size, map)
	var data: WorldData = built[0]
	var gen: DungeonGen.Layout = built[1]
	var boss: Rect2i = gen.rooms[gen.boss_room] if gen.boss_room >= 0 else BossRoom.choose(data, gen, world_seed).room
	var from_boss: Dictionary[Vector2i, int] = _reached(data, BossRoom.walk_of(boss).get_center(), Rect2i())
	var start: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(data))
	var by: DungeonSet = DungeonSet.of(size)
	var from_arrival: Dictionary[Vector2i, int] = Arena.arrival_distances(data)
	var rows: Array[Array] = []  # [not deep, not a dead end, the seed's order or minus the way from the boss, index]
	var far: int = -1  # kept for the chapel (발굴 4): the deepest kind, farthest from the boss
	var far_deep: bool = false
	for i: int in gen.rooms.size():
		var deep: int = BossRoom.room_distance(gen.rooms[i], from_arrival)
		if i == gen.arrival_room or i == gen.shrine_room or gen.rooms[i] == boss or deep < by.spawn_from or _boss_sees_into(data, map, boss, gen.rooms[i]):
			continue
		var way: int = BossRoom.room_distance(gen.rooms[i], from_boss)
		var is_deep: bool = deep >= by.elite_from
		if far < 0 or (is_deep and not far_deep) or (is_deep == far_deep and way > BossRoom.room_distance(gen.rooms[far], from_boss)):
			far = i
			far_deep = is_deep
		var dead_end: bool = _is_dead_end(data, gen, i, start)
		rows.append([0 if is_deep else 1, 0 if dead_end else 1, posmod(hash([world_seed, map, i]), 1000) if dead_end else -way, i])
	rows.sort()
	var out: Picks = Picks.new()
	if map == Config.MAP_DUNGEON and rows.size() > 1:
		rows = rows.filter(func(row: Array) -> bool: return row[3] != far)
		out.chapel = BossRoom.walk_of(gen.rooms[far])
		out.door = _door(out.chapel, from_arrival)
	var most: int = AMBUSHES.get(map, 0)
	for row: Array in rows.slice(0, most):
		var at: int = row[3]
		out.ambushes.append(BossRoom.walk_of(gen.rooms[at]))
	if map == Config.MAP_DUNGEON2:
		out.tombs = _tombs(gen, rows.slice(most))
	if map == Config.MAP_DUNGEON:
		out.marks = _marks(data, map, boss, out, from_arrival, by.elite_from)
	out.arrival = start
	return out


## Deep tiles (● R70: elites deep in) outside the boss's room, its sight and the rooms picked above, each at least Config.DAY_MARK_APART_TILES from
## the others, the ones with the most floor round them first: a dungeon seldom has a deep room left over, but always a bend or a crossing.
static func _marks(data: WorldData, map: int, boss: Rect2i, picks: Picks, from_arrival: Dictionary[Vector2i, int], deep: int) -> Array[Vector2i]:
	var shut: Array[Rect2i] = [boss, picks.chapel]
	shut.append_array(picks.ambushes)
	var rows: Array[Array] = []
	for c: Vector2i in from_arrival:
		if from_arrival[c] < deep or shut.any(func(r: Rect2i) -> bool: return r.has_area() and r.grow(1).has_point(c)) \
				or not Arena.terrain_can_stand(data, Arena.spawn_feet(c)):
			continue
		var ground: int = 0
		for y: int in range(-2, 3):
			for x: int in range(-2, 3):
				ground += int(from_arrival.has(c + Vector2i(x, y)))
		rows.append([-ground, c])
	rows.sort()
	var out: Array[Vector2i] = []
	for row: Array in rows:
		var c: Vector2i = row[1]
		if out.size() == Config.DAY_MARK_PLACES:
			break
		if not out.any(func(o: Vector2i) -> bool: return Vector2(o - c).length() < Config.DAY_MARK_APART_TILES) and not _boss_sees(data, map, boss, c):
			out.append(c)
	return out


## Whether the boss of dungeon `map` at its place in room `boss` sees anybody on the floor of `room`.
static func _boss_sees_into(data: WorldData, map: int, boss: Rect2i, room: Rect2i) -> bool:
	var floor: Rect2i = BossRoom.walk_of(room)
	for y: int in range(floor.position.y, floor.end.y):
		for x: int in range(floor.position.x, floor.end.x):
			if not Arena.terrain_blocked(data, Vector2i(x, y)) and _boss_sees(data, map, boss, Vector2i(x, y)):
				return true
	return false


## The same of somebody on tile `c` (BossFight.can_target; the ground as generated, no pillar in the way).
static func _boss_sees(data: WorldData, map: int, boss: Rect2i, c: Vector2i) -> bool:
	var home: Vector2 = Arena.spawn_feet(BossRoom.walk_of(boss).get_center())
	var sight: float = Config.BOSS2["sight_px"] if map == Config.MAP_DUNGEON2 else Config.BOSS["sight_px"]
	var feet: Vector2 = Arena.spawn_feet(c)
	return feet.distance_to(home) <= sight and Combat.line_clear(data, Combat.body_point(home), Combat.body_point(feet))


## Of the rooms the ambushes left (`rows`: _pick's): those deep enough for an elite (● R70), in which one can walk round a tomb first, then dead ends,
## then the largest: it is fought in there.
static func _tombs(gen: DungeonGen.Layout, rows: Array[Array]) -> Array[Rect2i]:
	var by: Array[Array] = []
	for row: Array in rows:
		var at: int = row[3]
		var floor: Rect2i = BossRoom.walk_of(gen.rooms[at])
		if row[0] == 0:
			by.append([0 if floor.size.x >= Config.TOMB_ROOM_MIN.x and floor.size.y >= Config.TOMB_ROOM_MIN.y else 1, row[1], -floor.get_area(), at])
	by.sort()
	var out: Array[Rect2i] = []
	for row: Array in by:
		var at: int = row[3]
		out.append(BossRoom.walk_of(gen.rooms[at]))
	return out


## The side of `floor` with the tile outside it that is nearest by the steps `from_arrival`.
static func _door(floor: Rect2i, from_arrival: Dictionary[Vector2i, int]) -> Vector2i:
	var out: Vector2i = Vector2i(0, 1)
	var least: int = 1 << 30
	for d: Vector2i in DungeonGen.STEPS:
		for y: int in range(floor.position.y, floor.end.y):
			for x: int in range(floor.position.x, floor.end.x):
				var c: Vector2i = Vector2i(x, y) + d
				if not floor.has_point(c) and from_arrival.has(c) and from_arrival[c] < least:
					least = from_arrival[c]
					out = d
	return out


static func _is_dead_end(data: WorldData, gen: DungeonGen.Layout, room: int, start: Vector2i) -> bool:
	var seen: Dictionary[Vector2i, int] = _reached(data, start, gen.rooms[room])
	for i: int in gen.rooms.size():
		if i != room and BossRoom.room_distance(gen.rooms[i], seen) < 0:
			return false
	return true


## Walking steps from `start` on the generated ground, room `shut` walled off.
static func _reached(data: WorldData, start: Vector2i, shut: Rect2i) -> Dictionary[Vector2i, int]:
	var seen: Dictionary[Vector2i, int] = {start: 0}
	var queue: Array[Vector2i] = [start]
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not seen.has(n) and data.in_bounds(n) and not shut.has_point(n) and not Arena.terrain_blocked(data, n):
				seen[n] = seen[c] + 1
				queue.append(n)
	return seen
