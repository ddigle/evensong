class_name Roamers
extends RefCounted
## The roaming pack of the second dungeon (docs/design/foes.md, 다음 발굴, ○): an elite hound, the leader of a pack, and two more walk from room to room and
## stand a while in each. Whoever is near hears the leader before he sees it (growls) and can wait, go round or lie in wait. They never come where nothing
## spawns round the arrival, nor into the saint's room, and do not come up in the tomb's. They come in place of what would come by itself: they fill the same
## cap and the leader shares the elites' rest. The leader dead, the others are hounds like any. Stepped by its arena while someone is on the map; nothing of
## it is saved.

## Once a pack is due, or no way is found, how often it looks again.
const LOOK_TICKS: int = 60
## So long a pack that is due tries to come (each room in its turn, one a look); nothing else comes up meanwhile.
const TRIES_TICKS: int = 20 * 60

## The floors they walk between.
var stops: Array[Rect2i] = []
var lead: HereticSim = null
var others: Array[HereticSim] = []
## Ticks to the next pack, and before this one walks on.
var wait: int = Config.ROAM_FIRST_TICKS
var stands: int = 0
## Where in `stops` they are or go to, and where they were before.
var at: int = -1
var was: int = -1
var packs: int = 0
var legs: int = 0
var _search: Movement.Search = null
var _next: int = -1
var _shut: Array[int] = []  # stops there was no way to, since the last one there was


func setup(rooms: Array[Rect2i]) -> void:
	stops = rooms


func step(a: Arena, players: Array[Player]) -> void:
	if lead == null:
		_come(a, players)
		return
	if not lead.alive() or not a.heretics.has(lead):
		_over()
		return
	others = others.filter(func(h: HereticSim) -> bool: return h.alive())
	var pack: Array[HereticSim] = [lead]
	pack.append_array(others)
	var prey: HereticSim = null
	for h: HereticSim in pack:
		if h.has_target:
			prey = h
		elif h.state == HereticSim.State.CHASE and not h.march.is_empty():
			h.state = HereticSim.State.IDLE  # on its way again
	if prey != null:
		_search = null
		stands = Config.ROAM_STANDS_TICKS
		for h: HereticSim in pack:
			if not h.has_target:  # one struck from afar: the others look that way too
				h.alert_by = prey.target_id
				h.alert_ticks = maxi(h.alert_ticks, LOOK_TICKS)
		return
	if not lead.march.is_empty():
		return
	stands = maxi(stands - 1, 0)
	if stands == 0 and not held(a, players):
		_walk_on(a)


## Whether the next elite is to be this pack's leader: none comes by itself just before, or its rest (Arena.elite_rest) would keep the pack away till the
## cap is full (Arena.take_elite).
func claims(a: Arena) -> bool:
	return lead == null and wait <= Config.HERETIC_ELITE_REST_TICKS and range(stops.size()).any(func(i: int) -> bool: return bears(a, i))


## Whether one may come up in stop `i` at all: deep in (● R70: elites), and not in the tomb's room (it stands on the middle: Tomb.rect_in).
func bears(a: Arena, i: int) -> bool:
	return a.deep_cells().has(stops[i].get_center())


## Nobody sets out while something else goes on.
static func held(a: Arena, players: Array[Player]) -> bool:
	return a.boss != null and a.boss.fighting() or a.ambush != null and a.ambush.under_way() or a.tomb != null and a.tomb.fought(a, players)


## Whether `h` is an elite hound on its way with nobody before it: it growls as it goes (SfxEars; a guest's copy knows as much).
static func growls(h: HereticSim) -> bool:
	return h.elite and h.kind == HereticSim.HOUND and h.alive() and h.walking and (h.state == HereticSim.State.IDLE or h.state == HereticSim.State.RETURN)


## A pack comes up, when one is due, in place of the next spawn: in a stop (bears) far from everybody and out of their sight.
func _come(a: Arena, players: Array[Player]) -> void:
	wait -= 1
	if wait < -TRIES_TICKS:
		wait = Config.ROAM_REST_TICKS  # the elites that come by themselves have their turn meanwhile (claims)
	if wait > 0 or -wait % LOOK_TICKS != 0 or a.elite_rest > 0 or stops.size() < 2 or a.alive_heretics() >= a.cap() or held(a, players):
		return
	a.spawn_timer = 0  # nothing else takes its places meanwhile
	at = posmod(hash([a.kind_seed, packs, 5]) - wait / LOOK_TICKS, stops.size())  # one a look, each in its turn
	if not bears(a, at):
		return
	var places: Array[Vector2i] = _places(a, stops[at], players)
	if places.size() <= Config.ROAM_PACK or a.lamps_hold(Arena.spawn_feet(places[0])):
		return
	was = -1
	packs += 1
	for c: Vector2i in places.slice(0, Config.ROAM_PACK + 1):
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND, lead == null)
		h.pace = Config.ROAM_PACE
		if lead == null:
			lead = h
			h.trick = a.tricks_on  # the leader of a pack (Config.HERETIC_TRICKS)
		else:
			others.append(h)
	a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	a.spawn_timer = 0
	stands = Config.ROAM_STANDS_TICKS
	a.count("roaming_packs")


## Tiles in the middle of `stop` one may come up on, the nearest to it first (none: somebody is near, or sees it).
static func _places(a: Arena, stop: Rect2i, players: Array[Player]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var middle: Vector2i = stop.get_center()
	for r: int in 3:
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = middle + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != r or not stop.has_point(c):
					continue
				var feet: Vector2 = Arena.spawn_feet(c)
				for p: Player in players:
					if p.sim_position.distance_to(feet) < Config.ROAM_FAR_PX or Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(feet)):
						return [] as Array[Vector2i]
				if a.stands_ok(feet, players):
					out.append(c)
	return out


## The way to the next stop, a part of the search a tick; found, they set out one behind the other.
func _walk_on(a: Arena) -> void:
	if _search == null:
		_next = _pick(a)
		if _next < 0:
			_shut.clear()
			stands = LOOK_TICKS
			return
		var end: Vector2i = stops[_next].get_center()
		if a.lamps_hold(Arena.spawn_feet(end)):  # a shelter somebody closed off
			_shut.append(_next)
			return
		var cells: Array[Vector2i] = a.spawn_cells  # what the search asks holds no arena
		_search = Movement.Search.new(lead.pos, func(feet: Vector2) -> bool: return BossRoom.cheb(Aim.feet_cell(feet), end) <= 2, Config.ROAM_SEEK_TILES,
			func(feet: Vector2) -> bool:
				var i: int = cells.bsearch(Aim.feet_cell(feet))
				return i < cells.size() and cells[i] == Aim.feet_cell(feet))
	if not _search.grow(a.data, Config.ROAM_STEP_TILES):
		return
	var way: PackedVector2Array = _search.way
	_search = null
	if way.is_empty():
		_shut.append(_next)
		return
	_shut.clear()
	was = at
	at = _next
	legs += 1
	stands = Config.ROAM_STANDS_TICKS
	lead.march = way
	for i: int in others.size():
		var h: HereticSim = others[i]
		h.march = PackedVector2Array([lead.pos]) if h.pos.distance_to(lead.pos) > Config.TILE else PackedVector2Array()
		h.march.append_array(way.slice(0, maxi(way.size() - i - 1, 1)))  # each a tile short of the one before it
		h.astray = h.pos.distance_to(lead.pos) > Config.ROAM_STRAY_PX or not Combat.ground_clear(a.data, h.pos, lead.pos)


## One of the other stops, not the one they come from while there is another.
func _pick(a: Arena) -> int:
	var open: Array[int] = []
	for i: int in stops.size():
		if i != at and not _shut.has(i):
			open.append(i)
	if open.size() > 1:
		open.erase(was)
	return open[posmod(hash([a.kind_seed, packs, legs, 6]), open.size())] if not open.is_empty() else -1


## The leader is dead (or gone): the others stay as hounds of the place they are at.
func _over() -> void:
	for h: HereticSim in others:
		h.march.clear()
		h.astray = false
		h.home = h.pos
		h.pace = 1.0
	lead = null
	others.clear()
	_search = null
	_shut.clear()
	wait = Config.ROAM_REST_TICKS


## The map's last player left: they stand where they are.
func emptied() -> void:
	_search = null
