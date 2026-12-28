class_name Ambush
extends RefCounted
## The ambush rooms of a dungeon (docs/design/foes.md, 발굴 2; QuietRooms; Config.AMBUSH): whoever steps on the middle of one hears steps behind,
## and a wave comes in from the way they came, one after the other, the last an
## elite (● R70: only deep in; in a room nearer the arrival an ordinary one with a crystal on it). No door closes (a world saved with it shut would hold
## them). Stepped by its arena (Arena.step) while someone is on the map; nothing of it is saved.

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
## Who of it came and is still to fall; empty once all have (or once the map's last player left).
var came: Array[HereticSim] = []
## Times one was sprung, and times all of one fell (Main says both).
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
	if not came.is_empty() and not came.any(func(h: HereticSim) -> bool: return h.alive()):
		came.clear()
		beaten += 1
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
	if _ways_in(a, players, p.floor, Aim.feet_cell(who.sim_position)).is_empty():
		p.rest = Config.NET_TICK_RATE  # walled in: looked at again in a second
		return
	waiting = kinds
	next_in = Config.AMBUSH_WARN_TICKS
	middle = Aim.feet_cell(who.sim_position)
	after = who.get_instance_id()
	p.rest = Config.AMBUSH_REST_TICKS
	sprung += 1
	a.count("ambushes")


## The next of the wave; with no way in now (the players went out to meet it) it waits a gap more.
func _send(a: Arena, players: Array[Player]) -> void:
	next_in = Config.AMBUSH_GAP_TICKS
	var room: Rect2i = _room()
	var ways: Array[Vector2i] = _ways_in(a, players, room, middle)
	if ways.is_empty():
		return
	var kind: StringName = waiting.pop_front()
	var last: bool = waiting.is_empty()
	var at: Vector2 = Arena.spawn_feet(ways[posmod(hash([a.next_id, 7]), mini(ways.size(), Config.AMBUSH_ABREAST))])
	var deep: bool = a.deep_cells().has(room.get_center())
	var h: HereticSim = a.spawn_heretic(at, kind, last and deep)
	h.bearer = last and not deep
	h.march = Movement.way_to(a.data, at, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == middle, Config.AMBUSH_WAY_TILES)
	h.home = Arena.spawn_feet(middle)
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


## The tiles outside `room` one of the wave may come from, the nearest to it first: on the ways out of it as they are now (what is built or shut
## in the way stops it), some steps off, where a heretic may spawn (Arena.spawn_ok), never in the boss's room.
static func _ways_in(a: Arena, players: Array[Player], room: Rect2i, from: Vector2i) -> Array[Vector2i]:
	var off: Dictionary[Vector2i, int] = {from: 0}  # steps since the room was left
	var queue: Array[Vector2i] = [from]
	var out: Array[Vector2i] = []
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		if off[c] >= Config.AMBUSH_FROM_TILES[0] and (a.boss == null or not a.boss.room.holds(Arena.spawn_feet(c))) and a.spawn_ok(Arena.spawn_feet(c), players):
			out.append(c)
		if off[c] >= Config.AMBUSH_FROM_TILES[1]:
			continue
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not off.has(n) and a.data.in_bounds(n) and not Movement.is_blocked(a.data, n):
				off[n] = 0 if room.has_point(n) else off[c] + 1
				queue.append(n)
	return out


## The map's last player left: who had not come yet does not, and nobody hears the end of it.
func emptied() -> void:
	waiting.clear()
	came.clear()
