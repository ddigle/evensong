class_name Hauler
extends RefCounted
## One heretic a day carries a load through the first dungeon (docs/design/foes.md, 발굴 "달아나는 자", ○; Config.HAULER_*). He fights nobody: whoever he
## sees, he runs from, by the shortest way to a room far down it, and there he digs himself in, load and all: dust flies while he does, then he is gone. Killed
## before that he leaves Config.HAULER_DROPS. Whoever stands before him on that way, or comes near while he digs, has him turn and fight like any knife; so a
## way round, dashes or a shot are what catches him: he runs faster than anybody walks. Caught or gone, he comes again the next day (WorldProgress.MARK_LADEN).
## Main gives him the day (give), in a session its host. No file keeps him: a world opened again has him set out anew that day.

## WAITS: with his load, nobody seen. STARTS: he has seen somebody and looks for the way. RUNS. DIGS: he is there. FIGHTS: held up, or come upon.
enum Does { WAITS, STARTS, RUNS, DIGS, FIGHTS }


## Where he stands of a day and where he runs to.
class Way:
	extends RefCounted
	var start: Vector2i = Vector2i.ZERO
	var end: Vector2i = Vector2i.ZERO
	var room: Rect2i = Rect2i()
	## The steps between, and the tile half way.
	var tiles: int = 0
	var middle: Vector2i = Vector2i.ZERO
	## Whether there is no other way out of the room.
	var dead_end: bool = false

static var _known: Dictionary[Vector3i, Array] = {}

var progress: WorldProgress = null
var him: HereticSim = null
var does: Does = Does.WAITS
var way: Way = null
var _ticks: int = 0
var _search: Movement.Search = null
var _found: PackedVector2Array = []
var _hp: int = 0


## The ways of the first dungeon (`size`: DungeonGen.build's), the best first; one a day in turn (of_day). Each ends as far from the arrival as one gets in
## its room, the heretics' shrine's too, or, where there is none far enough, in the farthest corner of all; and it begins on the way there, out of sight of who comes in. None leads
## through a room something else happens in (QuietRooms) or the leader's, nor ends before his eyes; a world without any other has them through the ambush's room
## (of 300 of the wide dungeons one then has none, of the old ones 72). Dead ends first, the lost hare's room last.
static func ways(world_seed: int, size: Vector2i) -> Array[Way]:
	var key: Vector3i = Vector3i(world_seed, size.x, size.y)
	if not _known.has(key):
		_known.clear()  # one world at a time
		_known[key] = _ways(world_seed, size)
	var out: Array[Way] = []
	out.assign(_known[key])
	return out


static func _ways(world_seed: int, size: Vector2i) -> Array[Way]:
	var out: Array[Way] = []
	if DungeonSet.of(size).sizes[Config.MAP_DUNGEON] != size:
		return out
	var built: Array = DungeonGen.as_made(world_seed, size, Config.MAP_DUNGEON)
	var data: WorldData = built[0]
	var gen: DungeonGen.Layout = built[1]
	var boss: Rect2i = BossRoom.choose(data, gen, world_seed).room
	var picks: QuietRooms.Picks = QuietRooms.of(world_seed, size, Config.MAP_DUNGEON)
	out = _ways_round(data, gen, boss, picks, picks.ambushes)
	return out if not out.is_empty() else _ways_round(data, gen, boss, picks, [])  # past an ambush, which waits for players, rather than never


## The ways that keep out of the leader's room, the chapel and `ambushes`.
static func _ways_round(data: WorldData, gen: DungeonGen.Layout, boss: Rect2i, picks: QuietRooms.Picks, ambushes: Array[Rect2i]) -> Array[Way]:
	var out: Array[Way] = []
	var shut: Array[Rect2i] = [boss, picks.chapel]
	shut.append_array(ambushes)
	shut.assign(shut.filter(func(r: Rect2i) -> bool: return r.has_area()))
	var from: Dictionary[Vector2i, Vector2i] = {picks.arrival: picks.arrival}  # each tile's one before it
	var steps: Dictionary[Vector2i, int] = {picks.arrival: 0}
	var queue: Array[Vector2i] = [picks.arrival]
	var k: int = 0
	while k < queue.size():
		var c: Vector2i = queue[k]
		k += 1
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not steps.has(n) and data.in_bounds(n) and not Arena.terrain_blocked(data, n) and not shut.any(func(r: Rect2i) -> bool: return r.has_point(n)):
				steps[n] = steps[c] + 1
				from[n] = c
				queue.append(n)
	var ends: Dictionary[int, Vector2i] = {}  # by room; -1: of all
	for c: Vector2i in queue:
		var room: int = -1
		for i: int in gen.rooms.size():
			if gen.rooms[i].has_point(c):
				room = i
		if room == gen.arrival_room or steps[c] < Config.HAULER_WAY_LEAST or not Arena.terrain_can_stand(data, Arena.spawn_feet(c)) \
				or QuietRooms._boss_sees(data, Config.MAP_DUNGEON, boss, c):
			continue
		if not ends.has(room) or steps[c] > steps[ends[room]]:
			ends[room] = c
	var hare: Rect2i = LostHare.room(data.world_seed, data.size)
	var rows: Array[Array] = []
	for room: int in ends:
		if room < 0 and ends.size() > 1:
			continue
		var w: Way = Way.new()
		w.end = ends[room]
		w.room = BossRoom.walk_of(gen.rooms[room]) if room >= 0 else Rect2i(w.end, Vector2i.ONE)
		var back: Array[Vector2i] = [w.end]
		for t: int in mini(Config.HAULER_WAY_TILES, steps[w.end]):
			back.append(from[back[-1]])
			if _starts_at(data, back[-1], picks.arrival):
				w.start = back[-1]
				w.tiles = t + 1
		if w.tiles >= Config.HAULER_WAY_LEAST:
			w.middle = back[w.tiles / 2]
			w.dead_end = room >= 0 and QuietRooms._is_dead_end(data, gen, room, picks.arrival)
			rows.append([(0 if w.dead_end else 1) + (2 if w.room == hare else 0), -w.tiles, room, w])
	rows.sort_custom(func(m: Array, n: Array) -> bool: return m.slice(0, 3) < n.slice(0, 3))
	for row: Array in rows.slice(0, Config.HAULER_WAYS):
		out.append(row[3])
	return out


## Whether he may stand at `c` when somebody has come in at `arrival`, a step or two from it.
static func _starts_at(data: WorldData, c: Vector2i, arrival: Vector2i) -> bool:
	var feet: Vector2 = Arena.spawn_feet(c)
	var door: Vector2 = Arena.spawn_feet(arrival)
	return Arena.terrain_can_stand(data, feet) and not Arena.in_doorway(data, feet) and feet.distance_to(door) >= Config.HERETIC_SPAWN_MIN_PLAYER_PX + 2.0 * Config.TILE \
		and not Combat.line_clear(data, Combat.body_point(door), Combat.body_point(feet))


static func of_day(world_seed: int, size: Vector2i, day: int) -> Way:
	var all: Array[Way] = ways(world_seed, size)
	return all[posmod(day, all.size())] if not all.is_empty() else null


## Whose day it is (null: nobody's, he does not come).
func give(p: WorldProgress) -> void:
	progress = p


func step(a: Arena, players: Array[Player]) -> void:
	if a.first_visit != null and a.first_visit.holds(FirstVisit.HAULER):
		if him != null and does == Does.WAITS and him.alive() and him.hp == _hp and a.first_visit.may_go(a, players, [him] as Array[HereticSim]):
			a.remove_heretics([him.id] as Array[int])  # the day's load is still to come
			him = null
		if him == null:
			return
	if him == null:
		if progress != null and a.spawn_timer % Config.NET_TICK_RATE == 0 and not progress.marked(WorldProgress.MARK_LADEN):
			_come(a, players)
		return
	if not him.alive() or not a.heretics.has(him):
		_over(a, not him.alive())
		return
	_ticks += 1
	match does:
		Does.WAITS:
			if him.hp < _hp or players.any(func(p: Player) -> bool: return _sees(a, p, Config.HAULER_SEES_PX)):
				_begin(a, players)
				a.told.emit(NetProtocol.Note.HAULER_RUNS, Aim.feet_cell(him.pos), 0)
				a.count("haulers")
				if a.first_visit != null:
					a.first_visit.begun(FirstVisit.HAULER)
		Does.STARTS:
			if _search != null and _search.grow(a.data, Config.HAULER_LOOK_STEP):
				_found = _search.way
				_search = null
			if _search == null and _ticks >= Config.HAULER_STARTS_TICKS:
				him.march = _found
				_become(Does.RUNS)
		Does.RUNS:
			if him.taunted() or players.any(_stops_him.bind(a)):
				_turn(a)
			elif him.march.is_empty():
				if him.pos.distance_to(Arena.spawn_feet(way.end)) <= 2.0 * Config.TILE:
					_become(Does.DIGS)
				else:
					_turn(a)  # no way there, or shut in on it
		Does.DIGS:
			if him.taunted() or players.any(func(p: Player) -> bool: return _sees(a, p, Config.HAULER_FOUND_PX)):
				_turn(a)
			elif _ticks >= Config.HAULER_DIGS_TICKS:
				_vanish(a)
			elif _ticks % Config.HAULER_DUST_TICKS == 1:
				a.add_burst(Arena.BurstKind.ROOT_DUG, him.pos, float(Config.TILE))
		Does.FIGHTS:
			if him.has_target:
				_ticks = 0
			elif _ticks >= Config.HAULER_LEFT_TICKS:
				_vanish(a)


func _become(what: Does) -> void:
	does = what
	_ticks = 0


## He sets out for his room, round whoever he sees: a way past them is none. One who waits for him out of his sight he does not know of, and runs into.
func _begin(a: Arena, players: Array[Player]) -> void:
	_become(Does.STARTS)
	him.flees = true
	him.pace = Config.HAULER_SPEED / him.num("speed")
	var near: PackedVector2Array = []
	for p: Player in players:
		if _sees(a, p, INF):
			near.append(p.sim_position)
			him.facing = RigData.facing_toward(him.pos, p.sim_position)
	var end: Vector2i = way.end
	var boss: Rect2i = a.boss.room.room if a.boss != null else Rect2i()
	_search = Movement.Search.new(him.pos, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == end, Config.HAULER_LOOK_TILES, func(feet: Vector2) -> bool:
		return not boss.has_point(Aim.feet_cell(feet)) and not Array(near).any(func(at: Vector2) -> bool: return at.distance_to(feet) < Config.HAULER_ROUND_PX))


## Whether `p` stands in his way: near, and before him.
func _stops_him(p: Player, a: Arena) -> bool:
	if not p.vitals.alive() or him.march.is_empty() or p.sim_position.distance_to(him.pos) > Config.HAULER_STOPPED_PX:
		return false
	return (him.march[0] - him.pos).dot(p.sim_position - him.pos) > 0.0 and Combat.line_clear(a.data, Combat.body_point(him.pos), Combat.body_point(p.sim_position))


## He turns and fights where he is.
func _turn(a: Arena) -> void:
	_become(Does.FIGHTS)
	_search = null
	him.flees = false
	him.devout = false
	him.pace = 1.0
	him.march.clear()
	him.home = him.pos
	him.look_now = true
	a.count("haulers_turned")


func _vanish(a: Arena) -> void:
	a.remove_heretics([him.id] as Array[int])
	_over(a, false)


## Whether `p` and he see each other within `far` px.
func _sees(a: Arena, p: Player, far: float) -> bool:
	return p.vitals.alive() and p.sim_position.distance_to(him.pos) <= far and Combat.line_clear(a.data, Combat.body_point(him.pos), Combat.body_point(p.sim_position))


func _over(a: Arena, caught: bool) -> void:
	a.told.emit(NetProtocol.Note.HAULER_CAUGHT if caught else NetProtocol.Note.HAULER_GONE, Aim.feet_cell(him.pos), 0)
	a.count("haulers_caught" if caught else "haulers_gone")
	him = null
	_search = null
	if progress != null:
		progress.mark(WorldProgress.MARK_LADEN)


## He is there, where nobody is near nor sees him; and somebody on the way he will run, or it were only a race.
func _come(a: Arena, players: Array[Player]) -> void:
	way = of_day(a.data.world_seed, a.data.size, progress.day)
	if way == null or not _unseen_place(a, players, way.start):
		return
	_set_down(a)
	var middle: Vector2 = Arena.spawn_feet(way.middle)
	if a.alive_heretics() < a.cap() and _unseen_place(a, players, way.middle) \
			and not a.heretics.any(func(h: HereticSim) -> bool: return h != him and h.alive() and h.pos.distance_to(middle) <= Config.HAULER_WAY_TILES * Config.TILE / 3.0):
		a.spawn_heretic(middle, HereticSim.KNIFE)


## --test-room=hauler: today's stands there, whether he has been there or not; where to stand to have him just farther off than he sees.
func stand_for_test(a: Arena, p: WorldProgress) -> Vector2:
	way = of_day(a.data.world_seed, a.data.size, p.day)
	if way == null:
		return Vector2.ZERO
	progress = p
	p.marks &= ~WorldProgress.MARK_LADEN
	if him == null:
		_set_down(a)
	var at: Vector2 = him.pos
	var best: Vector2 = Vector2.ZERO
	var there: Vector2 = Arena.spawn_feet(way.end)
	for x: int in range(-14, 15):
		for y: int in range(-14, 15):
			var feet: Vector2 = Arena.spawn_feet(Aim.feet_cell(at) + Vector2i(x, y))
			if feet.distance_to(at) > Config.HAULER_SEES_PX + 4.0 and Movement.can_stand(a.data, feet) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(feet)) \
					and (best == Vector2.ZERO or feet.distance_to(at) - feet.distance_to(there) < best.distance_to(at) - best.distance_to(there)):
				best = feet  # near him, and on the side he does not run to
	return best


func _set_down(a: Arena) -> void:
	him = a.spawn_heretic(Arena.spawn_feet(way.start), HereticSim.KNIFE)
	him.laden = true
	him.devout = true  # he minds nobody
	him.called = true  # and runs for no help (Runner)
	_hp = him.hp
	_become(Does.WAITS)


static func _unseen_place(a: Arena, players: Array[Player], c: Vector2i) -> bool:
	return a.stands_ok(Arena.spawn_feet(c), players) and not Ambush._seen(a, players, Arena.spawn_feet(c))


## The map's last player left: whoever ran from him is gone.
func emptied(a: Arena) -> void:
	if him != null and him.alive() and does != Does.WAITS:
		_vanish(a)
