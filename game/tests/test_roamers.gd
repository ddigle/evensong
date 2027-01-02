extends "res://tests/base_test.gd"
## The second dungeon's roaming pack (Roamers; docs/design/foes.md, 다음 발굴): the rooms it walks between, how it comes, walks, fights and ends, what it leaves alone,
## and how it is heard.

const K := preload("res://tests/test_kinds.gd")

## A wide second dungeon whose pack has two rooms, one of them the tomb's.
const TOMB_WORLD: int = 8

var _nodes: Array[Node] = []
## Who is on the map in the arena of _pack.
var _him: Player = null


func run() -> Array[String]:
	for wide: bool in [false, true]:
		_check_rooms(wide)
		for s: int in [5, 13, 26 if wide else 14]:  # in the last the shortest way between two of its rooms is not all deep
			_check_walk(s, wide)
	_check_ways(14, false)
	_check_ways(26, true)
	check(QuietRooms.roams(4, _set_of(true).sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2).is_empty(), "a dungeon with no two deep rooms joined by deep ground has no pack")
	_check_claims()
	_check_come()
	_check_first_time()
	_check_dens()
	_check_den_told()
	_check_walled()
	_check_shut_in()
	_check_pick()
	_check_shelter()
	_check_fight()
	_check_late()
	_check_drawn_off()
	_check_end()
	_check_howl()
	_check_howl_cut()
	_check_howl_shelter()
	_check_held()
	_check_ambush()
	_check_tomb()
	_check_growl()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


## World `s`'s second dungeon as it is played, the saint asleep in it, the ambushes off (or on).
static func _arena(s: int, wide: bool = false, ambushes: bool = false) -> Arena:
	var d: WorldData = DungeonGen.build(s, _set_of(wide).sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, s)
	WorldRules.setup_arena(a, K.pinned("day"), null, CliOptions.parse(PackedStringArray()))
	if not ambushes:
		a.ambush = null
	a.boss = BossFight.new()
	a.boss.setup_saint(a, s)
	return a


static func _set_of(wide: bool) -> DungeonSet:
	return DungeonSet.WIDE if wide else DungeonSet.OLD


## Steps `a` till its pack is there (at most `most` ticks). Returns the ticks.
static func _till_pack(a: Arena, players: Array[Player], most: int = 60 * 60) -> int:
	for t: int in most:
		if a.roamers.lead != null:
			return t
		a.step(players)
	return most


## A world's first time down: the pack waits for each kind in it to have been fought by itself, and 20 seconds more, or three minutes in all; the elites that come by
## themselves have their turn meanwhile. Left, it is as ever for good.
func _check_first_time() -> void:
	for drives: bool in [false, true]:
		var a: Arena = _arena(5, true)
		var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
		var r: Roamers = a.roamers
		r.always = int(drives)
		r.first = a.data.progress
		for kind: StringName in [HereticSim.HOUND, HereticSim.BLOATED] if drives else [HereticSim.HOUND] as Array[StringName]:
			r.step(a, ps)
			check(r.wait > Roamers.MET_TICKS and not r.claims(a), "%s not fought yet: far from due" % kind)
			var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(r.stops[0].get_center()), kind)
			h.has_target = true
			for t: int in 600:
				r.step(a, ps)
			check(r.wait > Roamers.MET_TICKS, "%s is still at it" % kind)
			a.heretics.clear()
		r.step(a, ps)
		check_eq(r.wait, Roamers.MET_TICKS - 1, "fought, all there are (driven: %s): so long yet" % drives)
		for t: int in Roamers.MET_TICKS - 2:
			r.step(a, ps)
		check(r.lead == null, "not before")
		for t: int in 20 * Roamers.LOOK_TICKS:
			if r.lead == null:
				r.step(a, ps)
		check(r.lead != null and r.drives == drives, "then it comes")
	var b: Arena = _arena(5, true)
	var him: Array[Player] = [_player(b.data, DungeonGen.arrival_point(b.data))]
	b.roamers.first = b.data.progress
	for t: int in Roamers.MOST_TICKS - 30:
		b.roamers.step(b, him)
	check(b.roamers.lead == null and b.roamers.claims(b), "nothing fought: nearly three minutes, and it is soon due (%d)" % b.roamers.wait)
	for t: int in 20 * Roamers.LOOK_TICKS:
		if b.roamers.lead == null:
			b.roamers.step(b, him)
	check(b.roamers.lead != null, "and comes")
	var c: Arena = _arena(5, true)
	c.roamers.first = c.data.progress
	c.roamers.step(c, him)
	c.occupied = true
	c.idle_tick()
	check_eq([c.data.progress.tale(Roamers.KEY), c.roamers.wait], [1, Config.ROAM_FIRST_TICKS], "all gone up: that was the first time")
	c.roamers.step(c, him)
	check_eq(c.roamers.wait, Config.ROAM_FIRST_TICKS - 1, "the next time it waits for nobody")


## The pack of world `s`, on its way (`far` places of it still ahead of the leader; 0: as it came up), and somebody by the stairs.
func _pack(s: int, wide: bool, far: int = 0, ambushes: bool = false) -> Arena:
	var a: Arena = _arena(s, wide, ambushes)
	var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
	_till_pack(a, ps)
	for t: int in 60 * 60:
		if far == 0 or a.roamers.lead.march.size() >= far:
			break
		_alone(a)
		a.step(ps)
	_him = ps[0]
	return a


## How near each other the nearest two of the pack are.
static func _closest(r: Roamers) -> float:
	var pack: Array[HereticSim] = _all(r)
	var out: float = INF
	for i: int in pack.size():
		for j: int in i:
			out = minf(out, pack[i].pos.distance_to(pack[j].pos))
	return out


static func _all(r: Roamers) -> Array[HereticSim]:
	var out: Array[HereticSim] = [r.lead]
	out.append_array(r.others)
	return out


## The pack alone is left in it.
static func _alone(a: Arena) -> void:
	a.heretics.assign(a.heretics.filter(func(h: HereticSim) -> bool: return h == a.roamers.lead or a.roamers.others.has(h)))
	a.spawn_timer = 0


func _check_rooms(wide: bool) -> void:
	for s: int in range(1, 13):
		var size: Vector2i = _set_of(wide).sizes[Config.MAP_DUNGEON2]
		var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON2)
		var d: WorldData = built[0]
		var gen: DungeonGen.Layout = built[1]
		var rooms: Array[Rect2i] = QuietRooms.roams(s, size, Config.MAP_DUNGEON2)
		var from: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
		if s == 1 and not wide or s == 4 and wide:
			check(rooms.is_empty(), "seed %d wide %s: one deep room alone is no way" % [s, wide])
			continue
		check(rooms.size() >= 2 and rooms.all(func(r: Rect2i) -> bool: return from[r.get_center()] >= _set_of(wide).elite_from), "seed %d wide %s: at least two rooms, all deep (● R70): %s" % [s, wide, rooms])
		check(not rooms.any(func(r: Rect2i) -> bool: return r.intersects(gen.rooms[gen.boss_room]) or r.intersects(gen.rooms[gen.arrival_room])), "neither the saint's nor the arrival's")
	check(QuietRooms.roams(1, _set_of(wide).sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON).is_empty(), "the first dungeon has none")


## Every way between two of their rooms, and every place in them, is deep in, though a shorter one is not (● R70).
func _check_ways(s: int, wide: bool) -> void:
	var a: Arena = _arena(s, wide)
	var r: Roamers = a.roamers
	var rooms: Array[Rect2i] = r.stops.duplicate()
	var from: Dictionary[Vector2i, int] = Arena.arrival_distances(a.data)
	var deep: int = _set_of(wide).elite_from
	r.lead = a.spawn_heretic(Vector2.ZERO, HereticSim.HOUND, true)
	for one: Rect2i in rooms:
		check(Roamers._apart(a, one, Vector2.INF).all(func(feet: Vector2) -> bool: return from[Aim.feet_cell(feet)] >= deep), "seed %d wide %s: each stands deep in" % [s, wide])
		for other: Rect2i in rooms:
			if one == other:
				continue
			r.stops.assign([one, other])
			r.at = 0
			r.was = -1
			r.legs = 0
			r.lead.pos = Arena.spawn_feet(one.get_center())
			for t: int in 60:
				if r.legs == 0:
					r._walk_on(a)
			check(r.legs == 1 and Array(r._way).all(func(at: Vector2) -> bool: return from[Aim.feet_cell(at)] >= deep), "seed %d wide %s: a way, all of it deep in" % [s, wide])


## It comes far from him and unseen, and goes from room to room, the others at its heels, over deep ground alone (but for a corner cut by a tile) and never into
## the saint's room.
func _check_walk(s: int, wide: bool) -> void:
	var a: Arena = _arena(s, wide)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	var what: String = "seed %d wide %s" % [s, wide]
	if not check(_till_pack(a, ps) < Config.ROAM_FIRST_TICKS + 20 * Roamers.LOOK_TICKS, "%s: a pack comes" % what):
		return
	var r: Roamers = a.roamers
	check(r.lead.elite and r.lead.trick and r.lead.kind == HereticSim.HOUND and r.others.size() == Config.ROAM_PACK, "%s: a leader and %d more" % [what, r.others.size()])
	check(r.others.all(func(h: HereticSim) -> bool: return h.kind == HereticSim.HOUND and not h.elite), "hounds like any")
	check(a.elite_rest == Config.HERETIC_ELITE_REST_TICKS and a.alive_heretics() <= a.cap(), "it takes the elites' turn and the cap's places")
	check(a.deep_cells().has(Aim.feet_cell(r.lead.pos)), "deep in, as every elite")
	for h: HereticSim in a.heretics:
		if h == r.lead or r.others.has(h):
			check(h.pos.distance_to(p.sim_position) >= Config.ROAM_FAR_PX and not Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(h.pos)), "%s: out of his sight" % what)
	var from: Dictionary[Vector2i, int] = Arena.arrival_distances(a.data)
	var been: Dictionary[int, bool] = {}
	var near: int = 9999
	var far: float = 0.0
	var inside: bool = false
	var fast: float = 0.0
	var walked: int = 0
	var on_top: int = 0
	var stood: float = INF
	var left: bool = true
	for t: int in 100 * 60:
		var was: Vector2 = r.lead.pos
		var stop: int = r.at
		_alone(a)
		a.step(ps)
		left = left and (r.at == stop or r.was == stop)
		fast = maxf(fast, r.lead.pos.distance_to(was))
		for h: HereticSim in [r.lead] + r.others:
			near = mini(near, from[Aim.feet_cell(h.pos)])
			inside = inside or a.boss.room.holds(h.pos)
		var close: float = _closest(r)
		if r.lead.walking:
			walked += 1
			on_top += int(close < 1.5 * Config.TILE)
			for h: HereticSim in r.others:
				far = maxf(far, h.pos.distance_to(r.lead.pos))
		elif not ([r.lead] + r.others).any(func(h: HereticSim) -> bool: return h.walking or not h.march.is_empty()):
			stood = minf(stood, close)
		if r.lead.march.is_empty() and r.stops[r.at].has_point(Aim.feet_cell(r.lead.pos)):
			been[r.at] = true
	check(r.legs >= 2 and been.size() >= 2, "%s: it goes from room to room (%d ways, %d rooms)" % [what, r.legs, been.size()])
	check(left, "%s: it knows where it came from" % what)
	check(near >= _set_of(wide).elite_from - 1 and not inside, "%s: never off the deep ground (%d) nor in the saint's room" % [what, near])
	check(far < (3.0 * Config.ROAM_PACK + 4.0) * Config.TILE, "%s: together (%.0f px)" % [what, far])
	check(on_top * 20 <= walked and stood >= Config.ROAM_APART_PX - 2.0, "%s: they look like as many as they are: on top of each other %d of %d ticks of the way, %.0f px apart where they stand" % [what, on_top, walked, stood])
	check(fast * 60.0 <= 80.0 * Config.ROAM_PACE * 1.05, "%s: at a walk (%.0f px/s)" % [what, fast * 60.0])


## No elite comes by itself while the pack is due, or its rest would keep the pack away; one does again when it cannot come.
func _check_claims() -> void:
	var a: Arena = _arena(5)
	var id: int = 0
	var deep: Vector2i = a.deep_cells().keys()[0]
	while not a.roll_elite(id, deep):
		id += 1
	check(a.roamers.claims(a) and not a.take_elite(id, deep) and a.elite_rest == 0, "due: the turn is its own")
	a.roamers.wait = Config.HERETIC_ELITE_REST_TICKS + 1
	check(a.take_elite(id, deep) and a.elite_rest > 0, "long before the next: elites come as ever")
	a.elite_rest = 0
	a.roamers.stops.clear()
	a.roamers.wait = 0
	check(a.take_elite(id, deep), "with nowhere to walk it claims nothing")
	var b: Arena = _arena(5)
	check(b.roamers.stops.size() >= 2, "what became of one arena's rooms is nothing to the next one of that world")
	var none: Array[Player] = [_player(b.data, DungeonGen.arrival_point(b.data))]
	b.heretics.clear()
	for i: int in b.cap():
		b.spawn_heretic(none[0].sim_position + Vector2(0.0, 1000.0), HereticSim.ROOT).home = Vector2.ZERO
	b.roamers.wait = 1
	for t: int in Roamers.TRIES_TICKS + 5:
		b.roamers.step(b, none)
	check(b.roamers.lead == null and not b.roamers.claims(b) and b.take_elite(id, deep), "the cap full it does not come, and gives its turn up for a while")


## A due pack waits for the elites' rest to be over; while somebody looks on nothing else takes its places. Whoever sees a place from however far keeps
## it away.
func _check_come() -> void:
	var a: Arena = _arena(5)
	var r: Roamers = a.roamers
	var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
	r.wait = 1
	a.elite_rest = 100
	for t: int in 100:
		r.step(a, ps)
	check(r.lead == null, "the elites' rest is not over: no pack")
	a.elite_rest = 0
	for t: int in 20 * Roamers.LOOK_TICKS:
		r.step(a, ps)
	check(r.lead != null, "it is: a pack")
	var b: Arena = _arena(5)
	var all: Array[Player] = []
	for stop: Rect2i in b.roamers.stops:
		all.append(_player(b.data, Arena.spawn_feet(stop.get_center())))
	b.roamers.wait = 1
	for t: int in Roamers.TRIES_TICKS:
		b.step(all)
	check(b.heretics.is_empty() and b.roamers.lead == null, "somebody in every room: none comes up, and nothing else takes its places (%d)" % b.heretics.size())
	for t: int in 2 * Config.CORRUPTED_SPAWN_INTERVAL_TICKS:
		b.step(all)
	check(not b.heretics.is_empty(), "for so long: then others do")
	var w: Arena = _arena(5, true)
	var far: Array[Vector2] = []
	for c: Vector2i in w.spawn_cells:
		var to: Vector2 = Arena.spawn_feet(c + Vector2i(ceili(Config.ROAM_FAR_PX / Config.TILE) + 1, 0))
		if Combat.line_clear(w.data, Combat.body_point(Arena.spawn_feet(c)), Combat.body_point(to)) and Movement.can_stand(w.data, to) and w.stands_ok(Arena.spawn_feet(c), []):
			far = [Arena.spawn_feet(c), to]
			break
	if check(not far.is_empty(), "a long view"):
		check(not Roamers._unseen(w, far[0], [_player(w.data, far[1])]), "seen from afar: not there")
		check(Roamers._unseen(w, far[0], [_player(w.data, DungeonGen.arrival_point(w.data))]), "far and unseen: there")


## Purifies the floor of `room` but for `keep` corrupted tiles.
static func _purify(d: WorldData, room: Rect2i, keep: int = 0) -> void:
	for c: Vector2i in BuriedRoom.cells(room):
		if Purify.is_corrupted(d, c):
			keep -= 1
			if keep < 0:
				d.set_value(WorldData.Layer.CORRUPTION, c, 0)


## A pack comes up only in a room with ROAM_DEN_TILES corrupted tiles or more; with no such room left none comes, and nothing waits for one.
func _check_dens() -> void:
	for wide: bool in [false, true]:
		var a: Arena = _arena(5, wide)
		var r: Roamers = a.roamers
		var dens: Array[Rect2i] = Roamers.dens(a.data, r.stops)
		if not check(dens.size() >= 2 and Roamers.may_come(a.data), "setup: more than one den (%d of %d rooms)" % [dens.size(), r.stops.size()]):
			return
		var last: Rect2i = dens[0 if wide else 1]  # far from the stairs, where he stands
		for room: Rect2i in r.stops:
			_purify(a.data, room, Config.ROAM_DEN_TILES if room == last else Config.ROAM_DEN_TILES - 1)
		check(range(r.stops.size()).all(func(i: int) -> bool: return r.bears(a, i) == (r.stops[i] == last)) and Roamers.may_come(a.data), "one den left")
		var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
		for n: int in 3:
			r.wait = 1
			a.elite_rest = 0
			a.heretics.clear()
			_till_pack(a, ps, Roamers.TRIES_TICKS)
			if not check(r.lead != null and last.has_point(Aim.feet_cell(r.lead.pos)) and r.den == last, "pack %d comes up in it" % n):
				return
			r.lead.state = HereticSim.State.DEAD
			r.lead.hp = 0
			a.step(ps)
		_purify(a.data, last, Config.ROAM_DEN_TILES - 1)
		var id: int = 0
		var deep: Vector2i = a.deep_cells().keys()[0]
		while not a.roll_elite(id, deep):
			id += 1
		r.wait = 0
		a.elite_rest = 0
		check(not Roamers.may_come(a.data) and not r.claims(a) and a.take_elite(id, deep), "none left: no elite waits for a pack")
		a.elite_rest = 0
		a.heretics.clear()
		r.wait = 1
		var packs: int = r.packs
		check(_till_pack(a, ps, 2 * Roamers.TRIES_TICKS) == 2 * Roamers.TRIES_TICKS and r.packs == packs and a.stat("spawned") > 0, "and no pack comes, only the others")
	var tomb: WorldData = _with_tomb(TOMB_WORLD).data
	var rooms: Array[Rect2i] = QuietRooms.roams(TOMB_WORLD, tomb.size, Config.MAP_DUNGEON2)
	var grave: Rect2i = Tomb.on(tomb)
	if check(grave.has_area() and rooms.any(func(room: Rect2i) -> bool: return room.intersects(grave)), "setup: a room with the tomb in it"):
		check(Roamers.dens(tomb, rooms).all(func(room: Rect2i) -> bool: return not room.intersects(grave)), "the tomb's room is no den")
		for room: Rect2i in Roamers.dens(tomb, rooms):
			_purify(tomb, room)
		check(rooms.any(func(room: Rect2i) -> bool: return Roamers.is_den(tomb, room)) and not Roamers.may_come(tomb), "the others purified: none comes")
	var bare: WorldData = DungeonGen.build(4, _set_of(true).sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	check(not Roamers.may_come(bare), "nor to a world with no rooms for one")


## The leader's fall tells which room its pack came from, as long as that is a den; a den purified is told with how many are left, but not in a game that
## finds it so, nor one that was only walled off.
func _check_den_told() -> void:
	var told: Array = []
	var a: Arena = _pack(5, true, 6)
	a.told.connect(func(note: int, cell: Vector2i, n: int) -> void: told.append([note, cell, n]))
	var r: Roamers = a.roamers
	var ps: Array[Player] = [_him]
	var from: Rect2i = r.den
	while r.stops[r.at] == from or not r.lead.march.is_empty() or from.has_point(Aim.feet_cell(r.lead.pos)):
		_alone(a)
		a.step(ps)
	told.clear()
	r.lead.hp = 0
	r.lead.state = HereticSim.State.DEAD
	a.step(ps)
	check_eq(told, [[NetProtocol.Note.PACK_DEN, from.get_center(), 0]], "the leader dead: the room it came from, not the one it fell in")
	var dens: Array[Rect2i] = Roamers.dens(a.data, r.stops)
	told.clear()
	_wall_in(a.data, dens[0])
	for t: int in 2 * Roamers.LOOK_TICKS:
		_alone_none(a)
		a.step(ps)
	check(told.is_empty(), "walled off it is no quieter than before: nothing said (%s)" % [told])
	for i: int in dens.size():
		told.clear()
		_purify(a.data, dens[i])
		for t: int in 2 * Roamers.LOOK_TICKS:
			_alone_none(a)
			a.step(ps)
		check_eq(told, [[NetProtocol.Note.DEN_QUIET, dens[i].get_center(), dens.size() - 1 - i]], "den %d purified: told once, with how many are left" % i)
	told.clear()
	var later: Arena = Arena.new()
	later.setup(a.data, 5)
	WorldRules.setup_arena(later, K.pinned("day"), null, CliOptions.parse(PackedStringArray()))
	later.told.connect(func(note: int, cell: Vector2i, n: int) -> void: told.append([note, cell, n]))
	for t: int in 2 * Roamers.LOOK_TICKS + 2:
		_alone_none(later)
		later.step(ps)
	check(told.is_empty(), "the world opened again: nothing said (%s)" % [told])
	var b: Arena = _pack(5, false)
	b.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: told.append(note))
	_purify(b.data, b.roamers.den)
	b.roamers.lead.hp = 0
	b.roamers.lead.state = HereticSim.State.DEAD
	b.step([_him] as Array[Player])
	check(b.roamers.lead == null and not told.has(NetProtocol.Note.PACK_DEN), "its den quiet meanwhile: nothing said of it")


## Nobody left in it, and nobody comes.
static func _alone_none(a: Arena) -> void:
	a.heretics.clear()
	a.spawn_timer = 0
	a.roamers.wait = 1000


## Built walls all round `floor`. How many.
static func _wall_in(d: WorldData, floor: Rect2i) -> int:
	var n: int = 0
	for c: Vector2i in BuriedRoom.cells(floor.grow(1)):
		if not floor.has_point(c) and not Movement.is_blocked(d, c):
			d.set_value(WorldData.Layer.WALL, c, Walls.KIND_STONE)
			n += 1
	return n


## None comes up in a room the players walled off (the arena's own rule for a spawn), and with no other room the rest come as ever meanwhile.
func _check_walled() -> void:
	for s: int in [2, 5, 13]:
		var where: Rect2i = _pack(s, true).roamers.stops[_pack(s, true).roamers.at]
		var a: Arena = _arena(s, true)
		check(_wall_in(a.data, where) > 0, "its room walled off")
		var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
		_till_pack(a, ps, 2 * Roamers.TRIES_TICKS)
		check(a.roamers.lead == null or not where.has_point(Aim.feet_cell(a.roamers.lead.pos)), "seed %d: not in there" % s)
	var b: Arena = _arena(5)
	for stop: Rect2i in b.roamers.stops:
		_wall_in(b.data, stop)
	var none: Array[Player] = [_player(b.data, DungeonGen.arrival_point(b.data))]
	b.roamers.wait = 1
	for t: int in Roamers.TRIES_TICKS:
		b.step(none)
	check(b.roamers.lead == null and b.stat("spawned") > 0, "every room walled off: no pack, and the others need not wait for it (%d came)" % b.stat("spawned"))


## Walled in after they came they are a pack no more: the leader an elite like any, and the next one comes elsewhere.
func _check_shut_in() -> void:
	var a: Arena = _pack(5, false)
	var r: Roamers = a.roamers
	var ps: Array[Player] = [_him]
	var lead: HereticSim = r.lead
	_wall_in(a.data, r.stops[r.at])
	for t: int in Config.ROAM_STANDS_TICKS + (Roamers.SHUT_IN + 5) * (Roamers.LOOK_TICKS + 40 * r.stops.size()):
		a.spawn_timer = 0
		a.step(ps)
		if r.lead == null:
			break
	check(r.lead == null and lead.alive() and lead.pace == 1.0 and a.heretics.has(lead), "no way out for so long: no pack any more")
	r.wait = 1
	a.elite_rest = 0
	check(_till_pack(a, ps, Roamers.TRIES_TICKS) < Roamers.TRIES_TICKS and r.legs == 0, "and another comes, elsewhere")


## Not back to where they came from while there is another.
func _check_pick() -> void:
	var a: Arena = _arena(2)
	var r: Roamers = a.roamers
	r.stops.assign(r.stops.slice(0, 2) + [Rect2i(1, 1, 3, 3)])
	r.at = 0
	r.was = 1
	for i: int in 20:
		r.legs = i
		check_eq(r._pick(a), 2, "on, not back")
	r._shut.append(2)
	check_eq(r._pick(a), 1, "back, with no way on")
	r._shut.append(1)
	check_eq(r._pick(a), -1, "nowhere")
	check_eq(r._pick(a, true), 0, "but from ground that is not theirs back to where they were")


## The leader howls at somebody in a closed shelter, a tunnel as long as the pack needs to come up at its other end: nobody does. Without its lamp it is none, and
## they do.
func _check_howl_shelter() -> void:
	for lit: bool in [false, true]:
		var a: Arena = _arena(5, true)
		var hut: Rect2i = Rect2i(Vector2i(4, 4), Vector2i(20, 4))
		if a.data.size.x - a.boss.room.home_tile.x > a.boss.room.home_tile.x:  # far from the saint: near his room is no shelter
			hut.position.x = a.data.size.x - 24
		for c: Vector2i in BuriedRoom.cells(hut):
			var side: bool = c.y == hut.position.y or c.y == hut.end.y - 1 or c.x == hut.position.x or c.x == hut.end.x - 1  # under a wall lies its face: 18 tiles to walk
			a.data.set_value(WorldData.Layer.WALL, c, (Walls.KIND_DOOR if c == hut.position + Vector2i(2, 3) else Walls.KIND_STONE) if side else 0)
			a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN if lit and c == hut.position + Vector2i(18, 2) else WorldData.PLACEABLE_NONE)
		var in_it: Vector2i = hut.position + Vector2i(1, 2)
		var p: Player = _player(a.data, Arena.spawn_feet(in_it))
		var r: Roamers = a.roamers
		r.lead = a.spawn_heretic(DungeonGen.arrival_point(a.data), HereticSim.HOUND, true)
		r.lead.target_id = p.get_instance_id()
		r._call_in = 1
		r._howl(a, [p] as Array[Player], r.lead)
		check(Shelter.holds(a.data, in_it) == lit and r._call_in == 0 and r.called.is_empty() == lit, "a shelter %s: %d come" % [Shelter.look(a.data, in_it), r.called.size()])


## Not into a closed shelter: none comes up in it, none goes there.
func _check_shelter() -> void:
	var a: Arena = _arena(5, true)
	var r: Roamers = a.roamers
	for stop: Rect2i in r.stops:
		var hut: Rect2i = Rect2i(stop.get_center() - Vector2i(3, 3), Vector2i(7, 7))
		for c: Vector2i in BuriedRoom.cells(hut):
			var side: bool = not hut.grow(-1).has_point(c)
			a.data.set_value(WorldData.Layer.WALL, c, (Walls.KIND_DOOR if c == stop.get_center() + Vector2i(0, 3) else Walls.KIND_STONE) if side else 0)
		a.data.set_value(WorldData.Layer.PLACEABLE, stop.get_center() + Vector2i(2, -2), WorldData.PLACEABLE_LANTERN)
	var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
	check(r.stops.all(func(stop: Rect2i) -> bool: return Shelter.holds(a.data, stop.get_center())), "a shelter in the middle of every room")
	r.wait = 1
	for t: int in Roamers.TRIES_TICKS:
		r.step(a, ps)
	check(r.lead == null, "nobody comes up in one")
	r.at = 0
	r.lead = a.spawn_heretic(Arena.spawn_feet(r.stops[0].get_center()), HereticSim.HOUND, true)
	for t: int in 20:
		r._walk_on(a)
	check(r.legs == 0 and r._search == null, "nor goes to one")


## Somebody in its way is fought by all three; out of their sight for good they go on their way.
func _check_fight() -> void:
	var a: Arena = _arena(4)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	while r.lead.march.size() < 6:
		_alone(a)
		a.step(ps)
	r.others[1].has_target = true  # struck from afar
	r.others[1].target_id = p.get_instance_id()
	r.others[0].state = HereticSim.State.RETURN
	r.others[0].march.clear()
	r.step(a, ps)
	check(r.others[0].state == HereticSim.State.IDLE and r.others[0].march.size() == 1, "one on its way home from him comes back to the fight")
	check(r.lead.alert_by == p.get_instance_id() and r.lead.alert_ticks > 0, "one of them struck: the others look that way")
	r.others[1].has_target = false
	p.teleport(r.lead.march[5])
	var all: bool = false
	for t: int in 360:
		_alone(a)
		a.step(ps)
		p.vitals.hp = Config.PLAYER_HP_MAX
		all = all or r.lead.has_target and r.others.all(func(h: HereticSim) -> bool: return h.has_target)
	check(all, "all of them are after him")
	p.teleport(DungeonGen.arrival_point(a.data))
	var legs: int = r.legs
	var walked: int = 0
	var on_top: int = 0
	for t: int in 90 * 60:
		_alone(a)
		a.step(ps)
		if r.legs == legs and r.lead.walking and not r.lead.has_target:
			walked += 1
			on_top += int(_closest(r) < 1.5 * Config.TILE)
	check(walked > 60 and on_top * 2 < walked, "one behind the other again (on top of each other %d of %d ticks)" % [on_top, walked])
	check(r.legs > legs and r.lead.state == HereticSim.State.IDLE, "he is gone: they walk on (%d ways)" % (r.legs - legs))
	var far: float = 0.0
	for h: HereticSim in r.others:
		far = maxf(far, h.pos.distance_to(r.lead.pos))
	check(far < (Config.ROAM_APART_TILES * Config.ROAM_PACK + 4.0) * Config.TILE, "together again (%.0f px)" % far)


## Whoever comes upon them as they set out has all of them on him, the one too that has yet to set out and sees nothing from where it stands (world 8).
func _check_late() -> void:
	var a: Arena = _arena(8, true)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	while r.lead.march.size() < 9:
		_alone(a)
		a.step(ps)
	check(r.others.any(func(h: HereticSim) -> bool: return h.march.is_empty()), "one still waits for its turn")
	p.teleport(r.lead.march[8])
	var struck: Dictionary[int, bool] = {}
	var ran: float = 0.0
	for t: int in 480:
		var was: Array = _all(r).map(func(h: HereticSim) -> Vector2: return h.pos)
		_alone(a)
		a.step(ps)
		p.vitals.hp = Config.PLAYER_HP_MAX
		for i: int in was.size():
			var h: HereticSim = _all(r)[i]
			var from: Vector2 = was[i]
			if not h.has_target and not h.march.is_empty():
				ran = maxf(ran, h.pos.distance_to(from) * Config.NET_TICK_RATE)
			if h.state == HereticSim.State.ATTACK:
				struck[h.id] = true
	check_eq(struck.size(), 1 + Config.ROAM_PACK, "all of them strike")
	check(ran > 75.0, "who comes to a fight runs (%.0f px/s)" % ran)


## Wherever they lost him they go back to ground of their own: from the stairs, and out of the saint's room, before their first way and later; and one alone
## that he drew off finds back to the others, round every corner.
func _check_drawn_off() -> void:
	for early: bool in [true, false]:
		for saint: bool in [false, true]:
			var a: Arena = _pack(6, false, 0 if early else 9)  # its only way from the stairs leads through the saint's room
			var r: Roamers = a.roamers
			var from: Dictionary[Vector2i, int] = Arena.arrival_distances(a.data)
			var there: Vector2 = Arena.spawn_feet(a.boss.room.home_tile) + Vector2(0.0, 40.0) if saint else DungeonGen.arrival_point(a.data)
			_him.vitals.life = Vitals.Life.DEAD
			for h: HereticSim in _all(r):
				h.pos = there
				h.home = there
				h.march.clear()
			r._fought = true
			for t: int in 60 * 60:
				_alone(a)
				a.step([_him] as Array[Player])
			var what: String = "%s, %s" % ["before their first way" if early else "on their way", "the saint's room" if saint else "the stairs"]
			check(r.lead != null and _all(r).all(func(h: HereticSim) -> bool: return from[Aim.feet_cell(h.pos)] >= _set_of(false).elite_from and not a.boss.room.holds(h.pos)) and r.legs >= 2, "%s: back where they belong (%d ways)" % [what, r.legs])
	var c: Arena = _pack(3, false)  # two rooms
	var two: Roamers = c.roamers
	_wall_in(c.data, two.stops[1 - two.at])
	_him.vitals.life = Vitals.Life.DEAD
	for h: HereticSim in _all(two):
		h.pos = DungeonGen.arrival_point(c.data)
		h.home = h.pos
	for t: int in 40 * 60:
		_alone(c)
		c.step([_him] as Array[Player])
	check(two.lead != null and _all(two).all(func(h: HereticSim) -> bool: return two.stops[two.at].has_point(Aim.feet_cell(h.pos))) and two.legs == 1, "the other room walled off: back to the one they were in (%d ways)" % two.legs)
	var b: Arena = _pack(5, false, 12)
	var q: Roamers = b.roamers
	var lost: HereticSim = q.others[1]
	_him.vitals.life = Vitals.Life.DEAD
	lost.pos = DungeonGen.arrival_point(b.data)
	lost.home = lost.pos
	q._fought = true
	var legs: int = q.legs
	while q.legs == legs and q.stands > 0:
		_alone(b)
		b.step([_him] as Array[Player])
		if q._late.is_empty() and _all(q).all(func(h: HereticSim) -> bool: return h.march.is_empty()):
			break
	check(q.legs == legs and q.stops[q.at].has_point(Aim.feet_cell(lost.pos)), "one that he drew off to the stairs comes after them into their room")


## The leader dead, the others are hounds like any and stay; the next pack comes when its rest is over.
func _check_end() -> void:
	var a: Arena = _arena(4)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	while r.lead.march.size() < 6:
		_alone(a)
		a.step(ps)
	var left: Array[HereticSim] = r.others.duplicate()
	r.others[0].hp = 0
	r.others[0].state = HereticSim.State.DEAD
	_alone(a)
	a.step(ps)
	check(r.lead != null and r.others.size() == Config.ROAM_PACK - 1, "one of the others dead: they go on")
	r.lead.hp = 0
	r.lead.state = HereticSim.State.DEAD
	a.step(ps)
	check(r.lead == null and r.others.is_empty() and r.wait == Config.ROAM_REST_TICKS, "the leader dead: the pack is over")
	check(left[1].alive() and left[1].pace == 1.0 and left[1].march.is_empty() and left[1].home == left[1].pos, "who is left stays where he is, as quick as any")
	a.heretics.clear()
	r.wait = 2
	a.elite_rest = 0
	check(_till_pack(a, ps) <= 20 * Roamers.LOOK_TICKS and r.packs == 2, "the next one")


## A pack that has just seen him (the first of `ps`; the rest stand by the stairs): nothing else on the map, all that was said since in `told`.
func _seen(people: int, ps: Array[Player], told: Array) -> Arena:
	var a: Arena = _pack(5, true, 9)
	ps.append(_him)
	for i: int in people - 1:
		ps.append(_player(a.data, DungeonGen.arrival_point(a.data)))
	a.told.connect(func(note: int, cell: Vector2i, _n: int) -> void: told.append([note, cell]))
	_him.teleport(a.roamers.lead.march[4])
	for t: int in 240:
		_alone(a)
		a.step(ps)
		if _all(a.roamers).any(func(h: HereticSim) -> bool: return h.has_target):
			break
	return a


## Once it has seen somebody the leader howls: said with its tile, and the pack is fierce at once; a second later ROAM_CALLED hounds more, by the number of players,
## come up where he does not see them, two tiles apart, and after him. Once in a pack's life. With the leader dead nobody is fierce any more.
func _check_howl() -> void:
	for people: int in [1, 3]:
		var told: Array = []
		var ps: Array[Player] = []
		var a: Arena = _seen(people, ps, told)
		var r: Roamers = a.roamers
		var said: Array = told.filter(func(row: Array) -> bool: return row[0] == NetProtocol.Note.PACK_HOWLS)
		if not check(said.size() <= 1 and _all(r).any(func(h: HereticSim) -> bool: return h.has_target), "setup: seen"):
			return
		_him.vitals.hp = Config.PLAYER_HP_MAX
		_alone(a)
		a.step(ps)
		said = told.filter(func(row: Array) -> bool: return row[0] == NetProtocol.Note.PACK_HOWLS)
		var where: Vector2i = said[0][1] if not said.is_empty() else Walls.NO_CELL
		check(said.size() == 1 and BossRoom.cheb(where, Aim.feet_cell(r.lead.pos)) <= 1, "%d there: it howls, and where is said (%s)" % [people, said])
		check(_all(r).all(func(h: HereticSim) -> bool: return h.fierce and h.crowd) and r.lead.cooldown_ticks() < r.lead.num_i("cooldown"), "all of them fierce: sooner at it again")
		var waited: int = 0
		while r.called.is_empty() and waited < 300:
			_him.vitals.hp = Config.PLAYER_HP_MAX
			a.spawn_timer = 0
			a.step(ps)
			waited += 1
		check(absi(waited - Config.ROAM_CALL_TICKS) <= 2, "they come a second later (%d ticks)" % waited)
		check_eq(r.called.size(), Config.ROAM_CALLED * a.people_pct() / 100, "%d there: so many" % people)
		var ways: Array[Vector2i] = Ambush._ways_in(a, ps, Rect2i(Aim.feet_cell(_him.sim_position), Vector2i.ONE), Aim.feet_cell(_him.sim_position), Config.AMBUSH_SIDES)
		var off: float = 0.0
		for c: Vector2i in ways:
			off += Arena.spawn_feet(c).distance_to(r.lead.pos) / ways.size()
		var theirs: float = 0.0
		for h: HereticSim in r.called:
			theirs += h.pos.distance_to(r.lead.pos) / r.called.size()
		check(theirs > off + 8.0, "from the ways farthest from the pack (%.0f px off it, all ways %.0f)" % [theirs, off])
		check(r.called.all(func(h: HereticSim) -> bool: return h.astray or h.march.size() > 1 or h.has_target), "by the ways there are, not straight at the walls")
		for h: HereticSim in r.called:
			check(h.alert_by == _him.get_instance_id() and h.alert_ticks > 0, "they know whom")
			check(h.kind == HereticSim.HOUND and not h.elite and not h.bearer and h.fierce and h.crowd, "hounds like any, but fierce")
			check(h.pos.distance_to(_him.sim_position) >= Config.HERETIC_SPAWN_MIN_PLAYER_PX - 8.0
				and not Combat.line_clear(a.data, Combat.body_point(_him.sim_position), Combat.body_point(h.pos)), "out of his sight")
			check(r.called.all(func(o: HereticSim) -> bool: return o == h or o.pos.distance_to(h.pos) >= 1.5 * Config.TILE), "not on top of each other")
		var came: Array[HereticSim] = r.called.duplicate()
		var after: Dictionary[int, bool] = {}
		for t: int in 10 * 60:
			_him.vitals.hp = Config.PLAYER_HP_MAX
			a.spawn_timer = 0
			a.step(ps)
			for h: HereticSim in came:
				if h.has_target:
					after[h.id] = true
		check(after.size() == came.size(), "all of them find him (%d of %d)" % [after.size(), came.size()])
		check(r.called == came and told.filter(func(row: Array) -> bool: return row[0] == NetProtocol.Note.PACK_HOWLS).size() == 1, "and no more for as long as the pack lives")
		r.lead.hp = 0
		r.lead.state = HereticSim.State.DEAD
		a.step(ps)
		check(r.lead == null and r.called.is_empty() and came.all(func(h: HereticSim) -> bool: return h.alive() and not h.fierce and h.crowd), "the leader dead: they stay, no fiercer than any, and still take turns")
		check_eq(r._call_in, -1, "the next pack's leader howls again")


## The leader dead before that second is over: nobody comes. Nobody to come to (he fell): they wait for the next they see.
func _check_howl_cut() -> void:
	for cut: bool in [true, false]:
		var ps: Array[Player] = []
		var a: Arena = _seen(1, ps, [])
		var r: Roamers = a.roamers
		_him.vitals.hp = Config.PLAYER_HP_MAX
		a.step(ps)
		check(r._call_in > 0 and r.called.is_empty(), "setup: howled")
		var before: int = a.heretics.size()
		if cut:
			r.lead.hp = 0
			r.lead.state = HereticSim.State.DEAD
		else:
			_him.vitals.life = Vitals.Life.DEAD
		for t: int in 3 * Config.ROAM_CALL_TICKS:
			a.spawn_timer = 0
			a.step(ps)
		if not cut:
			r._call_in = 1
			r._howl(a, [] as Array[Player], r.lead)
			check(r._call_in == 1 and r.called.is_empty(), "nobody left on the map: it waits")
		check(a.stat("roamers_called") == 0 and a.heretics.size() <= before, "%s: nobody comes" % ["the leader dead in time" if cut else "he has fallen"])


## Nobody sets out during an ambush, or while the saint is awake; the stay goes on, not the fight.
func _check_held() -> void:
	var a: Arena = _arena(4)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	a.ambush = Ambush.new()
	a.ambush.waiting.append(HereticSim.HOUND)
	for t: int in 2 * Config.ROAM_STANDS_TICKS:
		_alone(a)
		a.roamers.step(a, ps)
	check_eq(a.roamers.legs, 0, "an ambush under way: they stand")
	a.ambush = null
	a.boss.wake(ps)
	for t: int in 2 * Config.ROAM_STANDS_TICKS:
		a.roamers.step(a, ps)
	check_eq(a.roamers.legs, 0, "the saint awake: they stand")
	a.boss = null
	for t: int in Config.ROAM_STANDS_TICKS + 60:
		a.roamers.step(a, ps)
	check_eq(a.roamers.legs, 1, "and then go on")


## Another fight stops them where they are on their way, for as long as it lasts, and nobody comes up meanwhile.
func _check_ambush() -> void:
	var a: Arena = _pack(3, true, 9, true)
	var ps: Array[Player] = [_him]
	var r: Roamers = a.roamers
	a.elite_rest = 0
	_him.teleport(Arena.spawn_feet(a.ambush.places[0].floor.get_center()))
	a.ambush.step(a, ps)
	check(a.ambush.under_way() and not r.lead.march.is_empty(), "an ambush, and they are on their way")
	a.step(ps)
	var at: Array = _all(r).map(func(h: HereticSim) -> Vector2: return h.pos)
	var fought: int = 0
	var moved: int = 0
	for t: int in Config.AMBUSH_WARN_TICKS + 6 * Config.AMBUSH_GAP_TICKS:
		a.spawn_timer = 0
		a.step(ps)
		_him.vitals.hp = Config.PLAYER_HP_MAX
		fought += int(not a.ambush.under_way())
		moved += int(_all(r).map(func(h: HereticSim) -> Vector2: return h.pos) != at)
	check(fought > 60 and moved == 0 and not r._way.is_empty(), "they stand where they are, after the last of the wave has come too (%d ticks), till the fight is over (they moved in %d)" % [fought, moved])
	var other: Roamers = Roamers.new()
	other.setup(r.stops)
	other.wait = 1
	a.roamers = other
	a.elite_rest = 0
	for h: HereticSim in _all(r):
		a.heretics.erase(h)
	a.ambush.came[0].has_target = true
	other.step(a, ps)
	check(a.ambush.fought() and other.wait == 0 and other.lead == null, "nor does a pack come up in the middle of it")
	a.roamers = r
	a.heretics.append_array(_all(r))
	for h: HereticSim in a.ambush.came:
		h.hp = 0
		h.state = HereticSim.State.DEAD
	_him.teleport(DungeonGen.arrival_point(a.data))
	for t: int in 20 * 60:
		_alone(a)
		a.step(ps)
	check(not a.ambush.on and _all(r).all(func(h: HereticSim) -> bool: return r.stops[r.at].has_point(Aim.feet_cell(h.pos)) or h.walking), "the wave beaten: on they go")
	check(not Roamers.held(a, ps), "nothing holds them")
	var one: HereticSim = a.spawn_heretic(Arena.spawn_feet(a.ambush.places[0].floor.get_center()), HereticSim.HOUND)
	a.ambush.came.append(one)
	a.ambush.on = true
	check(not Roamers.held(a, ps), "nor does one of a wave that he ran from, who stands in the room")


## World `s`'s wide second dungeon with its sealed tomb.
static func _with_tomb(s: int) -> Arena:
	var a: Arena = _arena(s, true)
	var rooms: Array[Rect2i] = QuietRooms.tombs(s, a.data.size, a.map_id)
	var at: Rect2i = Tomb.spot(a.data, rooms, [])
	for e: EditLog.WorldEdit in Tomb.edits(at, WorldData.PLACEABLE_TOMB_SEALED):
		EditLog.apply_to_data(a.data, e)
	a.tomb = Tomb.new()
	a.tomb.setup(at, rooms)
	return a


## With the sealed tomb in one of two rooms it walks there and back round it, but does not come up there; in the only deep one: it does not come, and claims
## nothing.
func _check_tomb() -> void:
	var a: Arena = _with_tomb(TOMB_WORLD)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	var tombs: int = a.roamers.stops.filter(func(r: Rect2i) -> bool: return a.tomb.keeps(a.data, r.get_center())).size()
	_till_pack(a, ps)
	if not check(a.roamers.stops.size() == 2 and tombs == 1 and a.roamers.lead != null and not a.tomb.keeps(a.data, Aim.feet_cell(a.roamers.lead.pos)), "it comes up in the other of the two"):
		return
	var there: bool = false
	for t: int in 60 * 60:
		_alone(a)
		a.step(ps)
		there = there or a.roamers.lead.march.is_empty() and a.tomb.keeps(a.data, Aim.feet_cell(a.roamers.lead.pos))
	check(there and a.roamers.legs >= 2, "and walks there and back (%d ways)" % a.roamers.legs)
	for t: int in 60 * 60:
		if a.roamers.lead.march.size() > 6:
			break
		_alone(a)
		a.step(ps)
	a.data.set_value(WorldData.Layer.PLACEABLE, a.tomb.rect.position, WorldData.PLACEABLE_TOMB_OPEN)
	a.roamers.step(a, ps)
	check(not a.roamers.lead.march.is_empty(), "the tomb open and nobody in its room: they walk on")
	p.teleport(Arena.spawn_feet(a.tomb.floor.position))
	a.roamers.step(a, ps)
	check(a.tomb.fought(a, ps) and _all(a.roamers).all(func(h: HereticSim) -> bool: return h.march.is_empty()), "it is fought: they stand")
	var b: Arena = _with_tomb(4)
	check(not b.roamers.claims(b) and _till_pack(b, [_player(b.data, DungeonGen.arrival_point(b.data))]) == 60 * 60, "the tomb in its only deep room: no pack, and the elites come as ever")


## The leader growls on its way when it is after nobody, and no elite hound going home or any other; a guest's copy has what it takes to know.
func _check_growl() -> void:
	var a: Arena = _arena(5)
	var h: HereticSim = a.spawn_heretic(Vector2(100.0, 100.0), HereticSim.HOUND, true)
	h.walking = true
	for state: int in HereticSim.State.values():
		h.state = state
		check_eq(Roamers.growls(h), state == HereticSim.State.IDLE, "walking, %s" % HereticSim.State.keys()[state])
	h.state = HereticSim.State.IDLE
	var e: NetProtocol.EnemyState = NetProtocol.enemy_of(h, 5)
	check(e.walking and e.elite and e.kind == HereticSim.HOUND and e.state == HereticSim.State.IDLE, "sent as it is")
	h.walking = false
	check(not Roamers.growls(h), "standing: silent")
	var plain: HereticSim = a.spawn_heretic(Vector2(100.0, 100.0), HereticSim.HOUND)
	plain.walking = true
	var knife: HereticSim = a.spawn_heretic(Vector2(100.0, 100.0), HereticSim.KNIFE, true)
	knife.walking = true
	check(not Roamers.growls(plain) and not Roamers.growls(knife), "nor an ordinary hound, nor another elite")


## The solo game: the second dungeon alone has one, and its first growl within hearing is said once.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.worlds[Config.MAP_DUNGEON2].generate(2)  # world 1, as a test's game has it, has no two deep rooms
	main.player.local_input = false
	main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(Config.MAP_DUNGEON2)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	check(a.roamers != null and a.roamers.stops.size() >= 2 and (main.arenas[Config.MAP_SURFACE] as Arena).roamers == null, "the second dungeon has a pack, the surface none (world %d, %s, %d rooms)" % [a.data.world_seed, a.data.size, a.roamers.stops.size()])
	main._mark_the_day()
	check(a.roamers.first != null and a.roamers.first == main.world_progress(), "it knows its world: the first time down is another thing (Roamers.first)")
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(Sfx.REACH_PX / Config.ROAM_CARRY + 16.0, 0.0), HereticSim.HOUND, true)
	h.walking = true
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.PACK_ROAMS), "too far to hear: nothing said")
	h.pos.x -= 32.0
	h.state = HereticSim.State.RETURN
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.PACK_ROAMS), "an elite hound going home is no pack: nothing said")
	h.state = HereticSim.State.IDLE
	main._guide_tick()
	main._guide_tick()
	check_eq(main.hud._note_texts.count(NamesKo.PACK_ROAMS), 1, "within hearing: said")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.PACK_ROAMS), "once")
	main.hud._note_texts.clear()
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	a.told.emit(NetProtocol.Note.PACK_HOWLS, here + Vector2i(ceili(Config.RUNNER_HEARD_PX / Config.TILE) + 1, 0), 0)
	check(not main.hud._note_texts.has(NamesKo.PACK_HOWLS), "a howl far from him: not told")
	a.told.emit(NetProtocol.Note.PACK_HOWLS, here + Vector2i(4, 0), 0)
	check_eq(main.hud._note_texts.count(NamesKo.PACK_HOWLS), 1, "near him: told")
	a.told.emit(NetProtocol.Note.PACK_DEN, here + Vector2i(-30, 0), 0)
	check(main.hud._note_texts.has(NamesKo.PACK_DEN.format({"at": "서쪽 30칸"})), "its den: the way there and how far, from him (%s)" % [main.hud._note_texts])
	check(not main.hud._note_texts.has(NamesKo.PACK_HOWLS), "and it is not said any longer that it howls")
	a.told.emit(NetProtocol.Note.DEN_QUIET, here, 2)
	check(main.hud._note_texts.has(NamesKo.DEN_QUIET.format({"n": 2})), "one purified: how many are left")
	a.told.emit(NetProtocol.Note.DEN_QUIET, here, 0)
	check(main.hud._note_texts.has(NamesKo.DENS_QUIET), "the last one")
