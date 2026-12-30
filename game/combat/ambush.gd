class_name Ambush
extends RefCounted
## The ambush rooms of a dungeon (docs/design/foes.md, 발굴 2; QuietRooms; Config.AMBUSH): whoever steps on the middle of one hears steps, and a
## wave comes in by the ways into it, one after the other, the last an elite (● R70: only deep in; in a room nearer the arrival an ordinary one with a crystal on it). No door closes (a world saved with it shut would hold
## them). Stepped by its arena (Arena.step) while someone is on the map; of it only the last heretic's crystal and the elites' rest are saved.

class Place:
	extends RefCounted
	var floor: Rect2i
	var rest: int = 0  ## ticks before it can be sprung again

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
## Times one was sprung, and times one was over: nobody more to come, whoever came fallen (both told: Arena.told).
var sprung: int = 0
var beaten: int = 0


func setup(rooms: Array[Rect2i]) -> void:
	places.clear()
	for r: Rect2i in rooms:
		var p: Place = Place.new()
		p.floor = r
		places.append(p)


func under_way() -> bool:
	return not waiting.is_empty()


## Whether it is still fought: more are to come, or one that came is on its way in or after somebody. (`on` lasts till the last of them is dead: one he ran from
## stands in the room for good.)
func fought() -> bool:
	return under_way() or came.any(func(h: HereticSim) -> bool: return h.alive() and (h.has_target or not h.march.is_empty()))


## The wave for `people_pct` percent of a lone player's (Arena.people_pct): the row's kinds over and over, then its elite.
static func wave(map: int, people_pct: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var row: Array = Config.AMBUSH.get(map, [])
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
		a.told.emit(NetProtocol.Note.AMBUSH_BEATEN, middle, 0)
	if a.boss != null and a.boss.sim != null and a.boss.sim.awake():
		return
	for p: Place in places:
		if p.rest > 0:
			continue
		for who: Player in players:
			if who.vitals.alive() and _on_middle(p.floor, Aim.feet_cell(who.sim_position)):
				_spring(a, players, p, who)
				return


static func _on_middle(r: Rect2i, c: Vector2i) -> bool:
	return BossRoom.cheb(c, r.get_center()) <= Config.AMBUSH_MIDDLE_TILES


## Only once the wave's last can be an elite (Arena.elite_rest: the income's ceilings) and there is a way in for it.
func _spring(a: Arena, players: Array[Player], p: Place, who: Player) -> void:
	var kinds: Array[StringName] = wave(a.map_id, a.people_pct())
	if a.elite_rest > Config.AMBUSH_WARN_TICKS:
		return
	if _ways_in(a, players, p.floor, Aim.feet_cell(who.sim_position), 1).is_empty():
		p.rest = Config.NET_TICK_RATE  # walled in: looked at again in a second
		return
	waiting = kinds
	next_in = Config.AMBUSH_WARN_TICKS
	middle = Aim.feet_cell(who.sim_position)
	after = who.get_instance_id()
	p.rest = Config.AMBUSH_REST_TICKS
	came.clear()
	on = true
	shut_out = 0
	sprung += 1
	a.count("ambushes")
	a.told.emit(NetProtocol.Note.AMBUSHED, middle, 0)


## The next of the wave; with no way in now (the players went out to meet it, or shut a door) it waits a gap more. The AMBUSH_SHUT_OUT-th time
## in a row the rest give up: who kept them out has won, but without the last one's reward.
func _send(a: Arena, players: Array[Player]) -> void:
	var together: int = Config.AMBUSH_TOGETHER.get(a.map_id, 1)
	next_in = Config.AMBUSH_GAPS.get(a.map_id, Config.AMBUSH_GAP_TICKS)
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
			kind = HereticSim.HOUND
		else:
			at = Arena.spawn_feet(ground)
	var deep: bool = a.deep_cells().has(room.get_center())
	var h: HereticSim = a.spawn_heretic(at, kind, last and deep)
	h.bearer = last and not deep
	h.fierce = Config.AMBUSH_TOGETHER.has(a.map_id)
	h.crowd = h.fierce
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
