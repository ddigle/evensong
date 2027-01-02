class_name QuietRooms
extends RefCounted
## The rooms of a dungeon that something of their own happens in (docs/design/foes.md, 발굴): picked from the rooms as generated, by the world's
## seed, after everything else, like the boss's room (BossRoom), so every world has them and nothing is saved. Never the arrival's, the shrine's
## or a boss's, nor one so near the arrival that no heretic spawns there (DungeonSet.spawn_from; but _near_chapel), nor one the boss sees into from its place
## (_boss_sees: whoever fought in there had woken it too). Those deep enough for an elite first (● R70:
## elites deep in; DungeonSet.elite_from), then dead ends (rooms without which every other room is still reached), then those far from the boss.

## How many ambush rooms a dungeon has (the third: at most).
const AMBUSHES: Dictionary[int, int] = {Config.MAP_DUNGEON: 1, Config.MAP_DUNGEON2: 2, Config.MAP_DUNGEON3: 2}
## PROVISIONAL (not in docs): the buried room is no farther than this (tiles) from ground people walk on, and at least so far from the boss's room.
const BURIED_NEAR: int = 4
## PROVISIONAL (○ 총괄): how far from the arrival (steps) the chapel is at the least where it is nearer than foes come up (_near_chapel): over 200 px as the
## crow flies, farther than one sees the prayer begin from (Config.CHAPEL_SEEN_PX).
const CHAPEL_NEAR: int = 18
## PROVISIONAL (○ docs/design/foes.md 8): in the third dungeon a room fewer tiles than this from the boss's, through the rock too, is none of them, if there is another: those who
## come there are slow, and who went out to meet them stood in his door (8 of 180 fights, a bot's).
const THIRD_OFF_BOSS: int = 12

class Picks:
	extends RefCounted
	## The floor of the room the first dungeon's altar stands in, for those who keep it alone (ShrineWatch).
	var altar: Rect2i = Rect2i()
	var ambushes: Array[Rect2i] = []
	## Where each of those is sprung: its middle, or the nearest place with no lava on it or beside it (the third dungeon's).
	var middles: Array[Vector2i] = []
	## The first dungeon's room farthest from its boss (no area: none).
	var chapel: Rect2i = Rect2i()
	## The side of it the way from the arrival comes in by.
	var door: Vector2i = Vector2i(0, 1)
	## The second dungeon's rooms a tomb may lie in (Tomb), the best first.
	var tombs: Array[Rect2i] = []
	## The second dungeon's rooms a roaming pack walks between (Roamers).
	var roams: Array[Rect2i] = []
	## The second dungeon's rooms the ambushes left, for the quiet thing of the day (DayFind); the tomb is in one of them, so there are two at the least.
	var finds: Array[DayFind.Nook] = []
	## The places for the elite of the day (DayMark), the roomiest first, and the arrival's tile.
	var marks: Array[Vector2i] = []
	var arrival: Vector2i = Vector2i.ZERO
	## The first dungeon's buried room (BuriedRoom), the ore in the rock round it, and all the rock near it as generated.
	var buried: Rect2i = Rect2i()
	var buried_ore: Vector2i = Vector2i.ZERO
	var buried_near: Array[Vector2i] = []

static var _known: Dictionary[Vector4i, Picks] = {}


## The floors of dungeon `map`'s ambush rooms (`size`: DungeonGen.build's).
static func ambushes(world_seed: int, size: Vector2i, map: int) -> Array[Rect2i]:
	return of(world_seed, size, map).ambushes.duplicate()


## Where each of them is sprung.
static func middles(world_seed: int, size: Vector2i, map: int) -> Array[Vector2i]:
	return of(world_seed, size, map).middles.duplicate()


## The floor of dungeon `map`'s chapel (Chapel).
static func chapel(world_seed: int, size: Vector2i, map: int) -> Rect2i:
	return of(world_seed, size, map).chapel


## The floor of the room dungeon `map`'s altar stands in.
static func altar(world_seed: int, size: Vector2i, map: int) -> Rect2i:
	return of(world_seed, size, map).altar


static func chapel_door(world_seed: int, size: Vector2i, map: int) -> Vector2i:
	return of(world_seed, size, map).door


## The floors of dungeon `map`'s rooms that may hold the tomb, the best first (more than one: players may have built in the first).
static func tombs(world_seed: int, size: Vector2i, map: int) -> Array[Rect2i]:
	return of(world_seed, size, map).tombs.duplicate()


## The rooms of dungeon `map` a roaming pack walks between (Roamers).
static func roams(world_seed: int, size: Vector2i, map: int) -> Array[Rect2i]:
	return of(world_seed, size, map).roams.duplicate()


## The tiles of dungeon `map` the elite of the day may stand on (DayMark), and the arrival's.
static func marks(world_seed: int, size: Vector2i, map: int) -> Array[Vector2i]:
	return of(world_seed, size, map).marks.duplicate()


static func arrival(world_seed: int, size: Vector2i, map: int) -> Vector2i:
	return of(world_seed, size, map).arrival


## All of them, not to be changed.
static func of(world_seed: int, size: Vector2i, map: int) -> Picks:
	var key: Vector4i = Vector4i(world_seed, size.x, size.y, map)
	if not _known.has(key):
		if _known.keys().any(func(k: Vector4i) -> bool: return k.x != world_seed):
			_known.clear()  # one world at a time
		_known[key] = _pick(world_seed, size, map)
	return _known[key]


static func _pick(world_seed: int, size: Vector2i, map: int) -> Picks:
	var built: Array = DungeonGen.as_made(world_seed, size, map)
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
	if gen.shrine_room >= 0:
		out.altar = BossRoom.walk_of(gen.rooms[gen.shrine_room])
	if map == Config.MAP_DUNGEON and rows.size() > 1:
		rows = rows.filter(func(row: Array) -> bool: return row[3] != far)
		out.chapel = BossRoom.walk_of(gen.rooms[far])
		out.door = _door(out.chapel, from_arrival)
	if map == Config.MAP_DUNGEON2:
		out.roams = _joined(gen, rows, from_arrival, by, boss)
	if map == Config.MAP_DUNGEON3:
		var off: Array[Array] = rows.filter(func(row: Array) -> bool: return _off(boss, gen.rooms[row[3]]) >= THIRD_OFF_BOSS)
		rows = rows.slice(0, 1) if off.is_empty() else off
	var most: int = AMBUSHES.get(map, 0)
	if map == Config.MAP_DUNGEON2 and rows.size() > most:
		# A tomb lies deep in: where the ambushes would have every deep room, the last of those is its own.
		var last: int = rows.rfind_custom(func(row: Array) -> bool: return row[0] == 0)
		if last >= 0 and last < most:
			rows.append(rows.pop_at(last))
		most = mini(most, rows.size() - 2)  # and one is left for the day's quiet thing besides
	for row: Array in rows.slice(0, most):
		var at: int = row[3]
		out.ambushes.append(BossRoom.walk_of(gen.rooms[at]))
		out.middles.append(_off_lava(data, out.ambushes[-1]))
	if map == Config.MAP_DUNGEON2:
		out.tombs = _tombs(gen, rows.slice(most))
		for row: Array in rows.slice(most):
			var at: int = row[3]
			out.finds.append(DayFind.nook(data, BossRoom.walk_of(gen.rooms[at])))
	out.arrival = start
	out.marks = _marks(data, map, boss, out, from_arrival, by.elite_from)
	if map == Config.MAP_DUNGEON:
		_bury(data, boss, out, from_arrival, by.spawn_from)
		if not out.chapel.has_area():
			_near_chapel(data, gen, boss, out, from_arrival)
	return out


## How many tiles lie between rooms `a` and `b`, whatever is there.
static func _off(a: Rect2i, b: Rect2i) -> int:
	return maxi(maxi(a.position.x - b.end.x, b.position.x - a.end.x), maxi(maxi(a.position.y - b.end.y, b.position.y - a.end.y), 0))


## The tile of room `r` nearest its middle that has no lava within a tile (its middle, if it is lava wherever one looks).
static func _off_lava(data: WorldData, r: Rect2i) -> Vector2i:
	var best: Vector2i = r.get_center()
	var least: int = 1 << 30
	for i: int in r.get_area():
		var c: Vector2i = r.position + Vector2i(i % r.size.x, i / r.size.x)
		var off: int = (c - r.get_center()).length_squared()
		if off >= least or Movement.is_blocked(data, c) and c != r.get_center():
			continue
		var dry: bool = true
		for k: int in 9:
			dry = dry and not WorldData.is_lava(data.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(k % 3 - 1, k / 3 - 1)))
		if dry:
			best = c
			least = off
	return best


## Where the ambush has the only room there was: the chapel is in one nearer the arrival than foes come up, a dead end if there is one, the farthest in
## of those. They pray there and wake to nobody who keeps off, so nobody is met on the stairs. The lost hare keeps its room: 5 of 300 worlds have no chapel.
static func _near_chapel(data: WorldData, gen: DungeonGen.Layout, boss: Rect2i, out: Picks, from_arrival: Dictionary[Vector2i, int]) -> void:
	var hare: Rect2i = LostHare.room_in(data, gen, boss, out)
	var rows: Array[Array] = []
	for i: int in gen.rooms.size():
		var floor: Rect2i = BossRoom.walk_of(gen.rooms[i])
		var deep: int = BossRoom.room_distance(gen.rooms[i], from_arrival)
		if i != gen.arrival_room and i != gen.shrine_room and gen.rooms[i] != boss and floor != hare and not out.ambushes.has(floor) and deep >= CHAPEL_NEAR \
				and not _boss_sees_into(data, Config.MAP_DUNGEON, boss, gen.rooms[i]):
			rows.append([0 if _is_dead_end(data, gen, i, out.arrival) else 1, -deep, i])
	rows.sort()
	if not rows.is_empty():
		var at: int = rows[0][2]
		out.chapel = BossRoom.walk_of(gen.rooms[at])
		out.door = _door(out.chapel, from_arrival)


## Deep tiles (● R70: elites deep in) outside the boss's room, its sight and the rooms picked above, each at least Config.DAY_MARK_APART_TILES from
## the others, the ones with the most floor round them first: a dungeon seldom has a deep room left over, but always a bend or a crossing.
static func _marks(data: WorldData, map: int, boss: Rect2i, picks: Picks, from_arrival: Dictionary[Vector2i, int], deep: int) -> Array[Vector2i]:
	var shut: Array[Rect2i] = [boss, picks.chapel]
	shut.append_array(picks.ambushes)
	shut.append_array(picks.tombs)
	for nook: DayFind.Nook in picks.finds:
		shut.append(nook.room)  # what lies there is for who comes without a fight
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


## The buried room: rock of BuriedRoom.SIZE without ore, all rock round it too, with ore in that where a wall ends in the open and one walks in through it
## (copper first, which everybody mines), or at least somewhere; clear of the boss's room, near ground people walk on, none of that nearer to the arrival than `from`.
static func _bury(data: WorldData, boss: Rect2i, out: Picks, from_arrival: Dictionary[Vector2i, int], from: int) -> void:
	var rows: Array[Array] = []
	for ore: Vector2i in Walls.ore_cells(data):
		var seen: bool = DungeonGen.STEPS.any(func(d: Vector2i) -> bool: return not Walls.is_wall(data, ore + d))
		for y: int in range(ore.y - BuriedRoom.SIZE.y, ore.y + 2):
			for x: int in range(ore.x - BuriedRoom.SIZE.x, ore.x + 2):
				var at: Rect2i = Rect2i(Vector2i(x, y), BuriedRoom.SIZE)
				if BuriedRoom.touches(at, ore):
					var rank: int = (0 if Walls.ore_at(data, ore) == Walls.ORE_COPPER else 1) if seen and ore.y != y else 2
					rows.append([rank, hash([data.world_seed, x, y]), Vector2i(x, y), ore])
	rows.sort()
	for row: Array in rows:
		var from_tile: Vector2i = row[2]
		var at: Rect2i = Rect2i(from_tile, BuriedRoom.SIZE)
		if not boss.grow(BURIED_NEAR).intersects(at) and _all_rock(data, at) and _steps_beside(at.grow(BURIED_NEAR), from_arrival) >= from:
			out.buried = at
			out.buried_ore = row[3]
			break
	if not out.buried.has_area():
		return
	for c: Vector2i in BuriedRoom.cells(out.buried.grow(1 + BuriedRoom.RINGS_WITHIN)):
		if Walls.kind_at(data, c) == Walls.KIND_ROCK:
			out.buried_near.append(c)


static func _all_rock(data: WorldData, at: Rect2i) -> bool:
	for c: Vector2i in BuriedRoom.cells(at.grow(1)):
		if Walls.kind_at(data, c) != Walls.KIND_ROCK or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE \
				or at.has_point(c) and Walls.ore_at(data, c) != Walls.ORE_NONE:
			return false
	return true


## The fewest steps from the arrival to a tile of `at` (-1: none is reached).
static func _steps_beside(at: Rect2i, from_arrival: Dictionary[Vector2i, int]) -> int:
	var least: int = 1 << 30
	for c: Vector2i in BuriedRoom.cells(at):
		var steps: int = from_arrival.get(c, 1 << 30)
		least = mini(least, steps)
	return least if least < 1 << 30 else -1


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
	var sight: float = BossSim.table_of(BossSim.who_on(map))["sight_px"]
	var feet: Vector2 = Arena.spawn_feet(c)
	return feet.distance_to(home) <= sight and Combat.line_clear(data, Combat.body_point(home), Combat.body_point(feet))


## Of the rooms in `rows` the most that are joined by deep ground (● R70: an elite leads the pack) outside the boss's room: where a roaming pack walks
## (Roamers). None: it has no two such (41 of 800 worlds).
static func _joined(gen: DungeonGen.Layout, rows: Array[Array], from_arrival: Dictionary[Vector2i, int], by: DungeonSet, boss: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var left: Array[Rect2i] = []
	for row: Array in rows:
		var room: int = row[3]
		left.append(BossRoom.walk_of(gen.rooms[room]))
	while not left.is_empty():
		var seen: Dictionary[Vector2i, bool] = {left[0].get_center(): true}
		var queue: Array[Vector2i] = [left[0].get_center()]
		var i: int = 0
		while i < queue.size():
			for step: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = queue[i] + step
				if not seen.has(n) and from_arrival.get(n, -1) >= by.elite_from and not boss.has_point(n):
					seen[n] = true
					queue.append(n)
			i += 1
		var group: Array[Rect2i] = left.filter(func(r: Rect2i) -> bool: return seen.has(r.get_center()))
		left = left.filter(func(r: Rect2i) -> bool: return not group.has(r))
		if group.size() > maxi(out.size(), 1):
			out = group
	return out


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
