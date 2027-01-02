class_name Roamers
extends RefCounted
## The roaming pack of the second dungeon (docs/design/foes.md, 다음 발굴, ○): an elite hound, the leader of a pack, and Config.ROAM_PACK more walk from room to room and
## stand a while in each. Whoever is near hears the leader before he sees it (growls) and can wait, go round or lie in wait. Rooms and ways are deep in
## (● R70: elites) and never the saint's; drawn off that ground, they go back to it. They do not come up in the tomb's room, nor in one the players closed
## off (walls, a shelter), nor in one whose floor was purified (is_den: every room purified, no pack comes any more), and stand where they are while
## another fight goes on (held). They come in place of what would come by itself: they fill the same
## cap and the leader shares the elites' rest. Once it has seen somebody the leader howls: more come from behind him, and all are fierce (_howl). The leader
## dead, the others are hounds like any. Stepped by its arena while someone is on the map; nothing of it is saved.
## Every other day (drives_on; docs/design/foes.md "부푼 자의 무리") the four are bloated ones: the hound drives them before it at their own pace, so close
## that a body's burst reaches the next (Config.BURST_HURTS_FOES), the hounds that come to its howl and itself. All else is as with the hounds.
## The first time anybody of a world is down there (first; docs/design/foes.md "첫 방문", ○) they wait till each kind that walks with them has been fought by
## itself (_waits).

## Once a pack is due, or no way is found, how often it looks again.
const LOOK_TICKS: int = 60
## So long a pack that is due tries to come (each room in its turn, one a look); nothing else comes up meanwhile.
const TRIES_TICKS: int = 20 * 60
## So often in a row (LOOK_TICKS and more apart) there was no way to any of the others: walled in, the pack is one no more, and another may come.
const SHUT_IN: int = 30
## A world's first time down (`first`): over once all have gone up, for good (a number by this name in WorldProgress.tales, as FirstVisit's). PROVISIONAL, both (measured:
## fewer fall on the first life): how long after the last of its kinds was fought the first pack comes, and how long after somebody came down whatever was fought.
const KEY: StringName = &"below2"
const MET_TICKS: int = 20 * 60
const MOST_TICKS: int = 180 * 60

## Which pack comes, for a bot, a test and a picture (-1: the day's, drives_on; 0: the hounds, 1: the bloated ones).
var always: int = -1
## Of this pack, or the last one, the leader drives bloated ones before it (drives_on).
var drives: bool = false
## Given by who runs the world (Main alone, SessionHost); null (a test's or a bot's own arena): nobody waits.
var first: WorldProgress = null
## On that first time: how long somebody has been down, which kinds are after somebody, and which were and are no more.
var _down: int = 0
var _after: Dictionary[StringName, bool] = {}
var _met: Dictionary[StringName, bool] = {}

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
## The room this pack came up in, or the last one did.
var den: Rect2i = Rect2i()
## Packs whose leader fell (one walled in and given up is none).
var beaten: int = 0
var legs: int = 0
var _search: Movement.Search = null
var _next: int = -1
var _shut: Array[int] = []  # stops there was no way to, since the last one there was
var _shut_in: int = 0
## The whole of the last way, who has yet to set out on it (the next first), who did last and how many did.
var _way: PackedVector2Array = []
var _late: Array[HereticSim] = []
var _ahead: HereticSim = null
var _out: int = 0
var _fought: bool = false
## Ticks to the coming of those the leader's howl calls (-1: it has not howled; 0: they have come), and who came.
var _call_in: int = -1
var called: Array[HereticSim] = []
## The dens of the last look (_watch), and ticks to the next one (-1: there was none yet).
var _dens: Array[Rect2i] = []
var _look_in: int = -1


func setup(rooms: Array[Rect2i]) -> void:
	stops = rooms


func step(a: Arena, players: Array[Player]) -> void:
	_watch(a)
	if lead == null:
		_waits(a)
		_come(a, players)
		return
	if not lead.alive() or not a.heretics.has(lead):
		beaten += int(not lead.alive())
		if not lead.alive() and is_den(a.data, den):
			a.told.emit(NetProtocol.Note.PACK_DEN, den.get_center(), 0)
		_over()
		return
	others = others.filter(func(h: HereticSim) -> bool: return h.alive())
	var pack: Array[HereticSim] = [lead]
	pack.append_array(others)
	var prey: HereticSim = null
	for h: HereticSim in pack:
		h.pace = Config.ROAM_DRIVE_SPEED / h.num("speed") if drives else Config.ROAM_PACE
		if h.has_target:
			prey = h
	if prey != null:
		_search = null
		stands = Config.ROAM_STANDS_TICKS
		_fought = true
		_howl(a, players, prey)
		for h: HereticSim in pack:
			h.pace = 1.0
			if not h.has_target:  # one struck from afar: the others look that way too, and who sees nothing from there comes to it
				h.alert_by = prey.target_id
				h.alert_ticks = maxi(h.alert_ticks, LOOK_TICKS)
				if h.march.is_empty() and (h.state == HereticSim.State.IDLE or h.state == HereticSim.State.RETURN):
					h.state = HereticSim.State.IDLE
					h.march.append(prey.pos)
					h.astray = true
		return
	if held(a, players):
		if pack.any(func(h: HereticSim) -> bool: return not h.march.is_empty()):
			_line_up(a)
		return
	if _fought:  # they lost him somewhere, close together: one behind the other again
		_line_up(a)
	_fought = false
	_follow(a)
	if not _late.is_empty() or pack.any(func(h: HereticSim) -> bool: return not h.march.is_empty()):
		return
	stands = maxi(stands - 1, 0)
	if stands == 0:
		_walk_on(a)


## Somebody seen, the leader howls, once in a pack's life: Config.ROAM_CALL_TICKS later ROAM_CALLED more (as many more as there are more players: Arena.people_pct)
## come up out of sight on the ways to him, those farthest from the pack first, and it and all of them are fierce until it is dead. They are none of the pack: they
## stay as hounds of where they came up. No way there, or he is in a closed shelter: nobody comes.
func _howl(a: Arena, players: Array[Player], prey: HereticSim) -> void:
	if _call_in == 0:
		return
	if _call_in < 0:
		_call_in = Config.ROAM_CALL_TICKS
		for h: HereticSim in [lead] + others:
			h.fierce = true
			h.crowd = true
		a.told.emit(NetProtocol.Note.PACK_HOWLS, Aim.feet_cell(lead.pos), 0)
		return
	if _call_in > 1:
		_call_in -= 1
		return
	var who: Player = null
	for p: Player in players:
		if p.get_instance_id() == prey.target_id:
			who = p
	if who == null:
		return  # a tick later, whoever they are after then
	_call_in = 0
	var here: Vector2i = Aim.feet_cell(who.sim_position)
	var ways: Array[Vector2i] = Ambush._ways_in(a, players, Rect2i(here, Vector2i.ONE), here, Config.AMBUSH_SIDES) if not a.lamps_hold(who.sim_position) else ([] as Array[Vector2i])
	var from: Vector2i = Aim.feet_cell(lead.pos)
	ways.sort_custom(func(m: Vector2i, n: Vector2i) -> bool:
		var off: int = m.distance_squared_to(from) - n.distance_squared_to(from)
		return off > 0 or off == 0 and m < n)
	var places: Array[Vector2i] = []
	for c: Vector2i in ways:
		if places.size() < Config.ROAM_CALLED * a.people_pct() / 100 and places.all(func(o: Vector2i) -> bool: return BossRoom.cheb(o, c) >= 2):
			places.append(c)
	for c: Vector2i in places:
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND)
		h.alert_by = prey.target_id
		h.alert_ticks = Config.HERETIC_ALERT_TICKS
		h.march = PackedVector2Array([WayMap.middle_of(here)])  # by a map they share (Arena._way_back): a way for each would hold the game up
		h.astray = true
		h.fierce = true
		h.crowd = true
		called.append(h)
	a.count("roamers_called", places.size())


## The world's first pack on its first time down comes MET_TICKS after hounds, and bloated ones on their day, have been fought by themselves, or MOST_TICKS after
## the arrival. Till then it is not due, and the elites that come by themselves have their turn (claims).
func _waits(a: Arena) -> void:
	if first == null or packs > 0 or first.tale(KEY) != 0 or _down > MOST_TICKS:
		return
	_down += 1
	var now: Dictionary[StringName, bool] = {}
	for h: HereticSim in a.heretics:
		if h.alive() and h.has_target:
			now[h.kind] = true
	for k: StringName in _after:
		if not now.has(k):
			_met[k] = true
	_after = now
	var due: int = MOST_TICKS - _down
	if _met.has(HereticSim.HOUND) and (_met.has(HereticSim.BLOATED) or not _drives_next(a)):
		_down = MOST_TICKS + 1
		due = mini(due, MET_TICKS)
	wait = maxi(due, 1) if _down > MOST_TICKS else maxi(wait, due)


## Whether the next pack's leader drives bloated ones.
func _drives_next(a: Arena) -> bool:
	return always == 1 if always >= 0 else a.mixed_on and drives_on(a.data.world_seed, WorldProgress.of(a.data))


## Whether the leaders drive bloated ones today, in the world of `world_seed` and `p`: which of the days is the seed's.
static func drives_on(world_seed: int, p: WorldProgress) -> bool:
	return p != null and p.day > 0 and posmod(p.day + hash([world_seed, "driven"]), Config.ROAM_DRIVE_EVERY) == 0


## Whether the next elite is to be this pack's leader: none comes by itself just before, or its rest (Arena.elite_rest) would keep the pack away till the
## cap is full (Arena.take_elite).
func claims(a: Arena) -> bool:
	return lead == null and wait <= Config.HERETIC_ELITE_REST_TICKS and range(stops.size()).any(func(i: int) -> bool: return bears(a, i))


## Whether one may come up in stop `i` at all: deep in (● R70: elites), not in the tomb's room (it stands on the middle: Tomb.rect_in), and a den.
func bears(a: Arena, i: int) -> bool:
	return a.deep_cells().has(stops[i].get_center()) and is_den(a.data, stops[i])


## Whether `room` is a den: Config.ROAM_DEN_TILES tiles of its floor are corrupted, or more. Nothing corrupts the second dungeon's floor again
## (CorruptionSpread is the surface's): one purified is none for good.
static func is_den(data: WorldData, room: Rect2i) -> bool:
	var short: int = Config.ROAM_DEN_TILES
	for y: int in range(room.position.y, room.end.y):
		for x: int in range(room.position.x, room.end.x):
			if Purify.is_corrupted(data, Vector2i(x, y)):
				short -= 1
				if short <= 0:
					return true
	return false


## Those of `rooms` a pack may come up in as the ground is now, whatever players built there.
static func dens(data: WorldData, rooms: Array[Rect2i]) -> Array[Rect2i]:
	return rooms.filter(func(r: Rect2i) -> bool: return not Arena.terrain_blocked(data, r.get_center()) and is_den(data, r))


## Whether a pack may still come to second dungeon `data` (DayVow asks; nobody need have been there).
static func may_come(data: WorldData) -> bool:
	var rooms: Array[Rect2i] = QuietRooms.roams(data.world_seed, data.size, data.map_id)
	return Config.ROAM and rooms.size() >= 2 and not dens(data, rooms).is_empty()


## Says which den was purified since the last look, and how many are left. The first look says nothing: what was done in an earlier game is not saved.
func _watch(a: Arena) -> void:
	if _look_in > 0:
		_look_in -= 1
		return
	var now: Array[Rect2i] = dens(a.data, stops)
	for room: Rect2i in _dens:
		if not is_den(a.data, room):
			a.told.emit(NetProtocol.Note.DEN_QUIET, room.get_center(), now.size())
	_dens = now
	_look_in = LOOK_TICKS


## Nobody comes up or walks while another fight goes on: three more at one's back in the middle of it are no choice of his.
static func held(a: Arena, players: Array[Player]) -> bool:
	return a.boss != null and a.boss.fighting() or a.ambush != null and a.ambush.fought() or a.tomb != null and a.tomb.fought(a, players)


## Whether `h` leads a pack on its way with nobody before it: it growls as it goes (SfxEars; a guest's copy knows as much). An elite hound that goes home
## (RETURN) does not: it is no pack's.
static func growls(h: HereticSim) -> bool:
	return h.elite and h.kind == HereticSim.HOUND and h.alive() and h.walking and h.state == HereticSim.State.IDLE


## Whether tile `c` is ground of theirs: deep in, and one something may spawn on (so not in the saint's room).
static func _ground(a: Arena, c: Vector2i) -> bool:
	return a.deep_cells().has(c) and _spawns(a.spawn_cells, c)


## A pack comes up, when one is due, in place of the next spawn: in a stop (bears) far from everybody and out of their sight.
func _come(a: Arena, players: Array[Player]) -> void:
	wait -= 1
	if wait < -TRIES_TICKS:
		wait = Config.ROAM_REST_TICKS  # the elites that come by themselves have their turn meanwhile (claims)
	if wait > 0 or -wait % LOOK_TICKS != 0 or a.elite_rest > 0 or stops.size() < 2 or a.alive_heretics() >= a.cap() or held(a, players):
		return
	var open: Array = range(stops.size()).filter(func(i: int) -> bool: return bears(a, i))
	if open.is_empty():
		return
	at = open[posmod(hash([a.kind_seed, packs, 5]) - wait / LOOK_TICKS, open.size())]  # one a look, each in its turn
	drives = _drives_next(a)
	var places: Array[Vector2] = _apart(a, stops[at], Vector2.INF, _off())
	if places.size() <= Config.ROAM_PACK or not a._leads_away(Aim.feet_cell(places[0]), players, [] as Array[Dictionary]):
		return
	a.spawn_timer = 0  # nothing else takes its places while somebody looks on
	if not places.all(func(feet: Vector2) -> bool: return _unseen(a, feet, players)):
		return
	was = -1
	den = stops[at]
	packs += 1
	for feet: Vector2 in places:
		var h: HereticSim = a.spawn_heretic(feet, HereticSim.BLOATED if drives and lead != null else HereticSim.HOUND, lead == null)
		if lead == null:
			lead = h
			h.trick = a.tricks_on  # the leader of a pack (Config.HERETIC_TRICKS)
		else:
			others.append(h)
	a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	a.spawn_timer = 0
	stands = Config.ROAM_STANDS_TICKS
	a.count("roaming_packs")


## Places in the middle of `stop` for the whole pack, `off` px from each other at least: `first` (INF: the nearest to the middle) and what it sees.
static func _apart(a: Arena, stop: Rect2i, first: Vector2, off: float = Config.ROAM_APART_PX) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if first != Vector2.INF:
		out.append(first)
	for r: int in 4:
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = stop.get_center() + Vector2i(x, y)
				var feet: Vector2 = Arena.spawn_feet(c)
				if out.size() > Config.ROAM_PACK or maxi(absi(x), absi(y)) != r or not stop.has_point(c) or not _ground(a, c) or not Movement.can_stand(a.data, feet):
					continue
				if out.all(func(o: Vector2) -> bool: return o.distance_to(feet) >= off) and (out.is_empty() or Combat.ground_clear(a.data, out[0], feet)):
					out.append(feet)
	return out


## How far from each other this pack stands (px).
func _off() -> float:
	return Config.ROAM_DRIVE_APART_PX if drives else Config.ROAM_APART_PX


## Whether tile `c` is of `cells` (Arena.spawn_cells, in order): far enough from the arrival, outside the saint's room.
static func _spawns(cells: Array[Vector2i], c: Vector2i) -> bool:
	var i: int = cells.bsearch(c)
	return i < cells.size() and cells[i] == c


## Whether one may come up at `feet` as far as `players` go: none is near, none sees it.
static func _unseen(a: Arena, feet: Vector2, players: Array[Player]) -> bool:
	return a.stands_ok(feet, players) and not players.any(func(p: Player) -> bool:
		return p.sim_position.distance_to(feet) < Config.ROAM_FAR_PX or Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(feet)))


## The way to the next stop, a part of the search a tick; found, they set out one behind the other. From ground that is not theirs (they lost him by the
## stairs, in the saint's room, up a shallow way) to any stop, any way: in many a world there is none but through the saint's.
func _walk_on(a: Arena) -> void:
	if _search == null:
		var off: bool = not _ground(a, Aim.feet_cell(lead.pos))
		_next = _pick(a, off)
		if _next < 0:
			_shut.clear()
			stands = LOOK_TICKS
			_shut_in += 1
			if _shut_in >= SHUT_IN:
				_over()
			return
		var end: Vector2i = stops[_next].get_center()
		var cells: Array[Vector2i] = a.spawn_cells  # what the search asks holds no arena
		var deep: Dictionary[Vector2i, bool] = a.deep_cells()
		_search = Movement.Search.new(lead.pos, func(feet: Vector2) -> bool: return BossRoom.cheb(Aim.feet_cell(feet), end) <= 2, Config.ROAM_SEEK_TILES,
			func(feet: Vector2) -> bool: return off or deep.has(Aim.feet_cell(feet)) and _spawns(cells, Aim.feet_cell(feet)))
	if not _search.grow(a.data, Config.ROAM_STEP_TILES):
		return
	_way = _search.way
	_search = null
	if _way.is_empty():
		_shut.append(_next)
		return
	_shut.clear()
	_shut_in = 0
	was = at
	at = _next
	legs += 1
	stands = Config.ROAM_STANDS_TICKS
	_line_up(a)


## All of them stand where they are and wait for their turn to set out (_follow): who is farthest on first, so that none has to go past another. With no way
## yet (_walk_on) they just stand. Who drives the others goes last.
func _line_up(a: Arena) -> void:
	_late = others.duplicate()
	_late.append(lead)
	if not _way.is_empty():
		_late.sort_custom(func(m: HereticSim, n: HereticSim) -> bool: return _along(a, m) > _along(a, n))
	if drives:
		_late.erase(lead)
		_late.append(lead)
	_ahead = null
	_out = 0
	for h: HereticSim in _late:
		h.march.clear()
		h.astray = false
		h.home = h.pos
	if _way.is_empty():
		_late.clear()


## The next sets out once the one before it is ROAM_APART_TILES of the way ahead, so that they look like as many as they are; in the room each goes to a place of its own,
## the first to the farthest from where they come in.
func _follow(a: Arena) -> void:
	_late = _late.filter(func(h: HereticSim) -> bool: return h.alive())
	if _late.is_empty():
		return
	var h: HereticSim = _late[0]
	if h.state != HereticSim.State.IDLE or _ahead != null and _ahead.alive() and not _ahead.march.is_empty() and _along(a, _ahead) - _along(a, h) < (Config.ROAM_DRIVE_APART_PX / Config.TILE if drives else float(Config.ROAM_APART_TILES)):
		return
	_late.remove_at(0)
	var places: Array[Vector2] = _apart(a, stops[at], _way[-1], _off())
	var door: int = 0
	while door < _way.size() - 1 and not stops[at].has_point(Aim.feet_cell(_way[door])):
		door += 1
	places.sort_custom(func(m: Vector2, n: Vector2) -> bool: return m.distance_to(_way[door]) > n.distance_to(_way[door]))
	var place: Vector2 = places[mini(_out, places.size() - 1)]
	_ahead = h
	_out += 1
	var k: int = _entry(a, h.pos)
	var turns: int = k
	while turns < _way.size() - 1 and not (stops[at].has_point(Aim.feet_cell(_way[turns])) and Combat.ground_clear(a.data, _way[turns], place) and _deep_line(a, _way[turns], place)):
		turns += 1
	h.march = _way.slice(k, turns + 1)
	h.march.append(place)
	h.astray = h.pos.distance_to(_way[k]) > Config.ROAM_STRAY_PX or not Combat.ground_clear(a.data, h.pos, _way[k])


## Whether the straight line from `m` to `n` is all over deep ground: to its place in the room too it cuts no shallow corner.
static func _deep_line(a: Arena, m: Vector2, n: Vector2) -> bool:
	var steps: int = maxi(ceili(m.distance_to(n) / Config.TILE) * 4, 1)
	for i: int in steps + 1:
		if not a.deep_cells().has(Aim.feet_cell(m.lerp(n, float(i) / steps))):
			return false
	return true


## How far along the way `h` is, in tiles: less than the place of it that it goes to by as far as that is off.
func _along(a: Arena, h: HereticSim) -> float:
	var i: int = _way.find(h.march[0]) if not h.march.is_empty() else -1
	if i < 0 and h.march.size() == 1:
		return _way.size()  # off it, to its own place in the room
	if i < 0:
		i = _entry(a, h.pos)
	return i - _way[i].distance_to(h.pos) / Config.TILE


## Where one at `pos` comes to the way soonest: of its places near and in sight the one that gets it farthest (none: the nearest).
func _entry(a: Arena, pos: Vector2) -> int:
	var near: int = 0
	var best: int = -1
	for i: int in _way.size():
		var off: float = _way[i].distance_to(pos)
		if off < _way[near].distance_to(pos):
			near = i
		if off <= Config.ROAM_STRAY_PX and (best < 0 or i - off / Config.TILE > best - _way[best].distance_to(pos) / Config.TILE) and Combat.ground_clear(a.data, pos, _way[i]):
			best = i
	return best if best >= 0 else near


## One of the other stops, not the one they come from while there is another; `off` their ground the one they were at too.
func _pick(a: Arena, off: bool = false) -> int:
	var open: Array[int] = []
	for i: int in stops.size():
		if (i != at or off) and not _shut.has(i):
			open.append(i)
	if open.size() > 1:
		open.erase(was)
	return open[posmod(hash([a.kind_seed, packs, legs, 6]), open.size())] if not open.is_empty() else -1


## The leader is dead (or gone), or all are walled in: who is left stays as a hound of the place it is at.
func _over() -> void:
	for h: HereticSim in [lead] + others:
		h.march.clear()
		h.astray = false
		h.home = h.pos
		h.pace = 1.0
	for h: HereticSim in [lead] + others + called:
		h.fierce = false
	lead = null
	others.clear()
	called.clear()
	_search = null
	_shut.clear()
	_shut_in = 0
	_way.clear()
	_late.clear()
	_ahead = null
	_fought = false
	_call_in = -1
	wait = Config.ROAM_REST_TICKS


## The map's last player left: they stand where they are.
func emptied() -> void:
	_search = null
	if first != null and first.tale(KEY) == 0:
		first.tales[KEY] = 1
		if packs == 0:
			wait = Config.ROAM_FIRST_TICKS
