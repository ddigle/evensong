class_name Ambush
extends RefCounted
## The ambush rooms of a dungeon (docs/design/foes.md, 발굴 2; QuietRooms; Config.AMBUSH): whoever steps on the middle of one hears steps, and a
## wave comes in by the ways into it, one after the other, in the order of the day (order_on), the last an elite (● R70: only deep in; in a room nearer the arrival an ordinary one with a crystal on it). No door closes (a world saved with it shut would hold
## them). Stepped by its arena (Arena.step) while someone is on the map; of it only the last heretic's crystal and the elites' rest are saved.

class Place:
	extends RefCounted
	var floor: Rect2i
	var middle: Vector2i  ## where it is sprung (QuietRooms.middles)
	var rest: int = 0  ## ticks before it can be sprung again
	var shut: bool = false  ## quiet for who is in it (FirstVisit)

## The ring an ambush won leaves on the middle of its room (Config.AMBUSH_MORE): none, open to whoever steps on it, or stepped on and waiting for the elites to have rested.
## APART is only told: somebody stepped on it while another stood outside the room. (NetProtocol.Note.AMBUSH_MORE tells it: told_of.)
enum Ring { NONE, OPEN, PROMISED, APART }

## The day a world first beat one of each dungeon, as 1 + the day by so many as there are orders: a number by its name among the villagers' favours (WorldProgress.tales, as
## LampHelp's; no villager's name has a colon). Nobody is told of it.
const KEYS: Dictionary[int, StringName] = {Config.MAP_DUNGEON: &"ambush:1", Config.MAP_DUNGEON2: &"ambush:2", Config.MAP_DUNGEON3: &"ambush:3"}

var places: Array[Place] = []
## The wave under way: the kinds still to come (the last one the elite), ticks to the next, where they go and after whom.
var waiting: Array[StringName] = []
var next_in: int = 0
var middle: Vector2i = Vector2i.ZERO
var after: int = 0
## Who of it came; whether its end is still to be told; how often in a row there was no way in for the next.
var came: Array[HereticSim] = []
var on: bool = false
var shut_out: int = 0
## The order it comes in (0: Config.AMBUSH's, i: AMBUSH_OTHERS' i-th), and the one a bot or a test has it come in whatever the day (-1: the day's).
var order: int = 0
var always: int = -1
## The ring, how long it stays open, how many waves were called on it since the room was sprung, and who stands on it since before it was there (by node instance id:
## he has to step off first); whether it was said that somebody is outside.
var ring: int = Ring.NONE
var ring_left: int = 0
var more: int = 0
## The day one was last called on a ring: once a day in a dungeon (Config.AMBUSH_MORE; -1: none yet, or a world that keeps no days). Not saved, like the rooms' rest.
var called_day: int = -1
var _stood: Dictionary[int, bool] = {}
var _said_apart: bool = false
## Times one was sprung, and times one was over: nobody more to come, whoever came fallen (both told: Arena.told).
var sprung: int = 0
var beaten: int = 0


## `middles`: where each is sprung (none: its middle).
func setup(rooms: Array[Rect2i], middles: Array[Vector2i] = []) -> void:
	places.clear()
	for i: int in rooms.size():
		var p: Place = Place.new()
		p.floor = rooms[i]
		p.middle = middles[i] if i < middles.size() else rooms[i].get_center()
		places.append(p)


func under_way() -> bool:
	return not waiting.is_empty()


## Whether it is still fought: more are to come, or one that came is on its way in or after somebody. (`on` lasts till the last of them is dead: one he ran from
## stands in the room for good.)
func fought() -> bool:
	return under_way() or came.any(func(h: HereticSim) -> bool: return h.alive() and (h.has_target or not h.march.is_empty()))


## How many orders the ambushes of `map` come in.
static func orders(map: int) -> int:
	var others: Array = Config.AMBUSH_OTHERS.get(map, [])
	return 1 + others.size()


static func _other(map: int, i: int) -> Dictionary:
	var others: Array = Config.AMBUSH_OTHERS.get(map, [])
	return others[i - 1] if i >= 1 and i <= others.size() else {}


## The order of an ambush of `map` today, in the world of `p` and `world_seed`: Config.AMBUSH's till one there was beaten and on the day it was, then all of them by turns, another each day;
## which way round is the seed's. A number that cannot be one counts as none.
static func order_on(p: WorldProgress, world_seed: int, map: int) -> int:
	var n: int = orders(map)
	var first: int = p.tale(KEYS[map]) if p != null and KEYS.has(map) else 0
	if n < 2 or first < 1 or first > n:
		return 0
	return posmod((p.day + 1 - first) * (1 if posmod(hash([world_seed, map, "ambush"]), 2) == 0 else -1), n)


## One of `map` was beaten: the first time, its world's others take their turns from tomorrow on.
static func learnt(p: WorldProgress, map: int) -> void:
	if p != null and KEYS.has(map) and (p.tale(KEYS[map]) < 1 or p.tale(KEYS[map]) > orders(map)):
		p.tales[KEYS[map]] = 1 + posmod(p.day, orders(map))


## The wave for `people_pct` percent of a lone player's (Arena.people_pct), in order `turn`: the row's kinds over and over, then its elite.
static func wave(map: int, people_pct: int, turn: int = 0) -> Array[StringName]:
	var out: Array[StringName] = []
	var row: Array = _other(map, turn).get("kinds", Config.AMBUSH.get(map, []))
	if row.is_empty():
		return out
	var n: int = row.size() * people_pct / 100
	for i: int in n - 1:
		out.append(row[i % (row.size() - 1)])
	out.append(row[-1])
	return out


func step(a: Arena, players: Array[Player]) -> void:
	for p: Place in places:
		p.rest = maxi(p.rest - 1, 0)
	if under_way():
		next_in -= 1
		if next_in <= 0:
			_send(a, players)
		return
	if on and not came.any(func(h: HereticSim) -> bool: return h.alive()):
		on = false
		came.clear()
		beaten += 1
		if shut_out < Config.AMBUSH_SHUT_OUT:
			learnt(WorldProgress.of(a.data), a.map_id)
		a.told.emit(NetProtocol.Note.AMBUSH_BEATEN, middle, 0)
		if shut_out < Config.AMBUSH_SHUT_OUT:
			_leave_ring(a, players)
	_step_ring(a, players)
	if under_way():
		return
	if a.boss != null and a.boss.sim != null and a.boss.sim.awake():
		return
	for p: Place in places:
		var within: bool = players.any(func(who: Player) -> bool: return p.floor.has_point(Aim.feet_cell(who.sim_position)))
		p.shut = within and (p.shut or a.first_visit != null and a.first_visit.holds(FirstVisit.AMBUSH))
		if p.rest > 0 or p.shut:
			continue
		for who: Player in players:
			if who.vitals.alive() and _on_middle(p.middle, Aim.feet_cell(who.sim_position)):
				_spring(a, players, p, who)
				return


static func _on_middle(at: Vector2i, c: Vector2i) -> bool:
	return BossRoom.cheb(c, at) <= Config.AMBUSH_MIDDLE_TILES


## Only once the wave's last can be an elite (Arena.elite_rest: the income's ceilings) and there is a way in for it.
func _spring(a: Arena, players: Array[Player], p: Place, who: Player) -> void:
	if a.elite_rest > Config.AMBUSH_WARN_TICKS:
		return
	if _ways_in(a, players, p.floor, Aim.feet_cell(who.sim_position), 1).is_empty():
		p.rest = Config.NET_TICK_RATE  # walled in: looked at again in a second
		return
	more = 0
	_begin(a, players, p, who, always if always >= 0 else order_on(WorldProgress.of(a.data), a.data.world_seed, a.map_id))


## The wave of order `turn` is on its way to `who` in room `p`.
func _begin(a: Arena, players: Array[Player], p: Place, who: Player, turn: int) -> void:
	_tell_ring(a, p.floor, Ring.NONE)
	order = turn
	if wave(a.map_id, 100, order).front() == HereticSim.ROOT and _root_ground(a, players, p.floor) == Walls.NO_CELL:
		order = 0 if more == 0 else posmod(turn + 1, orders(a.map_id))  # purified: no ground for it to begin on
	waiting = wave(a.map_id, a.people_pct(), order)
	next_in = Config.AMBUSH_WARN_TICKS
	middle = Aim.feet_cell(who.sim_position)
	after = who.get_instance_id()
	p.rest = Config.AMBUSH_REST_TICKS
	came.clear()
	on = true
	shut_out = 0
	sprung += 1
	a.count("ambushes")
	if a.first_visit != null:
		a.first_visit.begun(FirstVisit.AMBUSH)
	a.told.emit(NetProtocol.Note.AMBUSHED, middle, order)


## A wave is beaten: what one called on the ring leaves there, and the ring again, if it may be called once more.
func _leave_ring(a: Arena, players: Array[Player]) -> void:
	var silver: Array = Config.AMBUSH_MORE.get(a.map_id, [])
	var at: Rect2i = _room()
	if more > 0 and more <= silver.size():
		var n: int = silver[more - 1]
		a.drop_on(at.get_center(), &"ore_silver", n)
		a.count("ambush_more_won")
	if more >= silver.size() or more == 0 and called_day >= 0 and called_day == _day(a):
		return
	ring_left = Config.AMBUSH_MORE_TICKS
	_said_apart = false
	_stood.clear()
	for who: Player in players:
		if _on_middle(at.get_center(), Aim.feet_cell(who.sim_position)):
			_stood[who.get_instance_id()] = true
	_tell_ring(a, at, Ring.OPEN)


## The ring goes by itself, or is stepped on. One promised waits for the elites only: with somebody outside by then, or nobody left standing, nothing comes of it.
func _step_ring(a: Arena, players: Array[Player]) -> void:
	if ring == Ring.NONE:
		return
	var at: Rect2i = _room()
	var standing: Array[Player] = players.filter(func(p: Player) -> bool: return p.vitals.alive())
	var together: bool = not standing.is_empty() and standing.all(func(p: Player) -> bool: return at.has_point(Aim.feet_cell(p.sim_position)))
	if ring == Ring.OPEN:
		ring_left -= 1
		var who: Player = null
		for p: Player in standing:
			if not _on_middle(at.get_center(), Aim.feet_cell(p.sim_position)):
				_stood.erase(p.get_instance_id())
			elif not _stood.has(p.get_instance_id()):
				who = p
		if who != null and together:
			_tell_ring(a, at, Ring.PROMISED)
		elif ring_left <= 0:
			_tell_ring(a, at, Ring.NONE)
			return
		elif who != null and not _said_apart:
			_said_apart = true
			a.told.emit(NetProtocol.Note.AMBUSH_MORE, at.get_center(), told_of(Ring.APART, more))
	if ring != Ring.PROMISED or a.elite_rest > Config.AMBUSH_WARN_TICKS:
		return
	var place: Place = null
	for p: Place in places:
		place = p if p.floor == at else place
	if not together or place == null or a.boss != null and a.boss.sim != null and a.boss.sim.awake() \
			or _ways_in(a, players, at, Aim.feet_cell(standing[0].sim_position), 1).is_empty():
		_tell_ring(a, at, Ring.NONE)
		return
	more += 1
	called_day = _day(a)
	a.count("ambush_more")
	_begin(a, players, place, standing[0], posmod(order + 1, orders(a.map_id)))


static func _day(a: Arena) -> int:
	var p: WorldProgress = WorldProgress.of(a.data)
	return p.day if p != null else -1


func _tell_ring(a: Arena, at: Rect2i, now: int) -> void:
	if ring != now:
		ring = now
		a.told.emit(NetProtocol.Note.AMBUSH_MORE, at.get_center(), told_of(now, more))


## The number of NetProtocol.Note.AMBUSH_MORE: the ring, and how many waves were called on it before.
static func told_of(now: int, called: int) -> int:
	return now + Ring.size() * called


static func ring_of(n: int) -> int:
	return posmod(n, Ring.size())


## The silver ore that lies there when the wave it calls is beaten.
static func silver_of(map: int, n: int) -> int:
	var silver: Array = Config.AMBUSH_MORE.get(map, [])
	return silver[mini(n / Ring.size(), silver.size() - 1)] if not silver.is_empty() else 0


## The next of the wave; with no way in now (the players went out to meet it, or shut a door) it waits a gap more. The AMBUSH_SHUT_OUT-th time
## in a row the rest give up: who kept them out has won, but without the last one's reward.
func _send(a: Arena, players: Array[Player]) -> void:
	var together: int = _other(a.map_id, order).get("together", Config.AMBUSH_TOGETHER.get(a.map_id, 1))
	next_in = _other(a.map_id, order).get("gap", Config.AMBUSH_GAPS.get(a.map_id, Config.AMBUSH_GAP_TICKS))
	var room: Rect2i = _room()
	var ways: Array[Vector2i] = []
	if together == 1:
		ways = _ways_in(a, players, room, middle, Config.AMBUSH_ABREAST)
		if not ways.is_empty():
			ways = [ways[posmod(hash([a.next_id, 7]), ways.size())]]
	else:
		ways = _sides(a, _ways_in(a, players, room, middle, Config.AMBUSH_SIDES), together)
	if ways.is_empty():
		shut_out += 1
		if shut_out >= Config.AMBUSH_SHUT_OUT:
			waiting.clear()
		return
	shut_out = 0
	for from: Vector2i in ways:
		if not waiting.is_empty():
			_one(a, players, room, from)


## `n` of `ways` for those who come together: the first one of the nearest, each next the farthest from all before it.
static func _sides(a: Arena, ways: Array[Vector2i], n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	while out.size() < n and not ways.is_empty():
		out.append(_far_from(out, ways) if not out.is_empty() else ways[posmod(hash([a.next_id, 7]), mini(ways.size(), Config.AMBUSH_ABREAST))])
	return out


## Of `ways` the one farthest from all of `taken`: those who come together come from every side there is.
static func _far_from(taken: Array[Vector2i], ways: Array[Vector2i]) -> Vector2i:
	var best: Vector2i = ways[0]
	var most: float = -1.0
	for c: Vector2i in ways:
		var off: float = INF
		for t: Vector2i in taken:
			off = minf(off, Vector2(c).distance_to(t))
		if off > most:
			most = off
			best = c
	return best


## Where in the room a root comes up: on corrupted ground that sees its middle, off every player, the farthest from the other roots.
static func _root_ground(a: Arena, players: Array[Player], room: Rect2i) -> Vector2i:
	var offs: Dictionary[Vector2i, float] = {}
	for i: int in room.get_area():
		var c: Vector2i = room.position + Vector2i(i % room.size.x, i / room.size.x)
		var feet: Vector2 = Arena.spawn_feet(c)
		if not Purify.is_corrupted(a.data, c) or not Movement.can_stand(a.data, feet) or a.rooms_hold(feet) \
				or players.any(func(p: Player) -> bool: return p.sim_position.distance_to(feet) < Config.AMBUSH_ROOT_OFF_PX):
			continue
		var off: float = 1000.0
		for h: HereticSim in a.heretics:
			if h.alive() and h.kind == HereticSim.ROOT:
				off = minf(off, h.pos.distance_to(feet))
		if off >= 2.0 * Config.TILE:
			offs[c] = off
	while not offs.is_empty():
		var best: Vector2i = offs.keys()[0]
		for c: Vector2i in offs:
			if offs[c] > offs[best]:
				best = c
		if not a.lamps_hold(Arena.spawn_feet(best)):  # slow: asked of the chosen alone
			return best
		offs.erase(best)
	return Walls.NO_CELL


## The next of the wave comes in at tile `from`.
func _one(a: Arena, players: Array[Player], room: Rect2i, from: Vector2i) -> void:
	var kind: StringName = waiting.pop_front()
	var last: bool = waiting.is_empty()
	var at: Vector2 = Arena.spawn_feet(from)
	if kind == HereticSim.ROOT:
		var ground: Vector2i = _root_ground(a, players, room)
		if ground == Walls.NO_CELL:
			kind = HereticSim.BLOATED if last else HereticSim.HOUND
		else:
			at = Arena.spawn_feet(ground)
	var deep: bool = a.deep_cells().has(_middle_of(room))
	var h: HereticSim = a.spawn_heretic(at, kind, last and deep)
	h.bearer = last and not deep
	h.fierce = Config.AMBUSH_TOGETHER.has(a.map_id)
	h.crowd = h.fierce
	h.untried = last
	if h.rooted():
		h.cooldown = h.cooldown_ticks()
		a.add_burst(Arena.BurstKind.ROOT_DUG, at, float(Config.TILE))
	else:
		var end: Vector2i = _place_of(a, room, came.size())
		if Config.AMBUSH_TOGETHER.has(a.map_id):  # a way for each would hold the game up: they share the map of the ways to the middle, grown over the next ticks (Arena._way_back)
			h.march = PackedVector2Array([WayMap.middle_of(end)])
			h.astray = true
		else:
			h.march = Movement.way_to(a.data, at, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == end, Config.AMBUSH_WAY_TILES)
		h.march_by = middle
		h.post = end
	h.alert_by = after
	h.alert_ticks = Config.HERETIC_ALERT_TICKS
	came.append(h)
	if last:  # the bearer too: its crystal counts against the same ceiling
		a.elite_rest = Config.HERETIC_ELITE_REST_TICKS


func _middle_of(room: Rect2i) -> Vector2i:
	for p: Place in places:
		if p.floor == room:
			return p.middle
	return room.get_center()


func _room() -> Rect2i:
	for p: Place in places:
		if p.floor.has_point(middle):
			return p.floor
	return Rect2i(middle, Vector2i.ONE)


## Where the `n`-th of the wave goes (0: the middle, the others round it, each a tile of its own).
func _place_of(a: Arena, room: Rect2i, n: int) -> Vector2i:
	for r: int in 4:
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = middle + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != r or not room.has_point(c) or Movement.is_blocked(a.data, c):
					continue
				if n == 0:
					return c
				n -= 1
	return middle


## Up to `most` tiles outside `room` one of the wave may come from, the nearest to it first: on the ways out of it as they are now (what is built or
## shut in the way stops it), some steps off, where a heretic may spawn (Arena.spawn_ok), never in the boss's room; out of every player's sight,
## or if there is none such, in it. The tomb's room, where nothing comes up till it is empty (Arena.kept_quiet), is no part of those steps: an ambush room behind
## it is reached through it. Nor out of a closed shelter: none has as many tiles as the room (Config.
## SHELTER_MAX_TILES), and whatever one can walk to from there is no part of one.
static func _ways_in(a: Arena, players: Array[Player], room: Rect2i, from: Vector2i, most: int) -> Array[Vector2i]:
	var open: Array[Vector2i] = []
	var off: Dictionary[Vector2i, int] = {from: 0}  # steps since the room was left
	var queue: Array[Vector2i] = [from]
	var out: Array[Vector2i] = []
	var i: int = 0
	while i < queue.size() and out.size() < most:
		var c: Vector2i = queue[i]
		i += 1
		if off[c] >= Config.AMBUSH_FROM_TILES[0]:
			if _seen(a, players, Arena.spawn_feet(c)):
				open.append(c)
			elif _may_come(a, players, Arena.spawn_feet(c)):
				out.append(c)
		if off[c] >= Config.AMBUSH_FROM_TILES[1]:
			continue
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not off.has(n) and a.data.in_bounds(n) and not Movement.is_blocked(a.data, n):
				off[n] = 0 if room.has_point(n) else off[c] + int(a.tomb == null or not a.tomb.keeps(a.data, n))
				queue.append(n)
	if out.is_empty():
		for c: Vector2i in open:
			if out.size() < most and _may_come(a, players, Arena.spawn_feet(c)):
				out.append(c)
	return out


static func _may_come(a: Arena, players: Array[Player], feet: Vector2) -> bool:
	return (a.boss == null or not a.boss.room.holds(feet)) and a.stands_ok(feet, players) and not a.rooms_hold(feet)


static func _seen(a: Arena, players: Array[Player], feet: Vector2) -> bool:
	return players.any(func(p: Player) -> bool: return Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(feet)))


## The map's last player left: who had not come yet does not, and nobody hears the end of it.
func emptied() -> void:
	waiting.clear()
	came.clear()
	on = false
	ring = Ring.NONE
