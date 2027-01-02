extends "res://tests/test_net_combat.gd"
## The dungeons' own rooms in a session (docs/design/foes.md), in one process (the rig of tests/test_net_combat.gd), and the words the host has its
## members say (NetProtocol.Note):
##   - a guest on the middle of an ambush room springs it on the host; everyone on that map is told once, nobody elsewhere; the wave is the bigger one
##     of three players and stands on the guest's machine as it is; its end is told; who joins between is not told what was
##   - the tomb: a guest's F asks the host, his friends hear who, any second one opens it; its packs are of the players there; won, it is empty and its
##     reward lies on every machine; each in its room hears what he did there since it was opened, and what half a part of it was
##   - the first dungeon's runner: the "!" stands over him on a guest's machine while he runs; how he set out and ended is told to all on the map
##   - who carries the load of the day there: the host has him come, a guest who finds him sees the load and the mark, all on that map are told, nobody
##     elsewhere; the dust as he digs; once a day for all together; killed, his three ores lie on every machine
##   - the first dungeon's chapel: the priest's ring closes and his halo fills on a guest's machine as on the host's, one who comes later sees it as far as
##     it is, and everybody on the map is told as it is seen and as it ends
##   - the fights of the day's vows (DayFights), of the second dungeon's own: to a guest and to the host who are by the pack and in the ambush room they
##     begin, end and count, to one far off they do not
##   - the ring an ambush of the second dungeon leaves (Config.AMBUSH_MORE): a guest on it calls nobody while another stands outside the room, with all in it he does, once the elites have
##     rested; every machine on the map is told each time, and the silver lies on his
##   - the second dungeon's quiet thing of the day (DayFind): the host lays it, a guest lights the lantern, and each machine sees that in its room
##   - a word's bytes; one this build does not know is passed over alone; one told everywhere

## What each machine was told: [note, tile, number, map].
var _host_told: Array[Array] = []
var _told: Dictionary[int, Array] = {}
## A world whose first dungeon has a way for who carries the load (not each has).
const HAULER_SEED: int = 2
## What each heard he did at the tomb (NetSession.tomb_won).
var _did: Dictionary[int, Array] = {}


func run() -> Array[String]:
	_check_note()
	await _check_ambush()
	await _check_day_fights()
	await _check_ring()
	await _check_tomb()
	await _check_runner()
	await _check_hauler()
	await _check_chapel()
	await _check_find()
	return failures


func _listen(c: Client) -> void:
	_told[c.peer] = []
	c.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _told[c.peer].append([note, cell, n, map]))


static func _event(note: int, map: int, cell: Vector2i, n: int = 0) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.NOTE
	e.sub = note
	e.id = map
	e.cell = cell
	e.count = n
	return e


func _check_note() -> void:
	check(NetProtocol.ShotEvent.Kind.NOTE == 28, "a word is event 28")
	var a: NetProtocol.ShotEvent = _event(NetProtocol.Note.AMBUSHED, Config.MAP_DUNGEON, Vector2i(71, 300), 5)
	var b: NetProtocol.ShotEvent = _event(NetProtocol.Note.AMBUSH_BEATEN, Config.MAP_SURFACE, Walls.NO_CELL)
	var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [a, _event(200, Config.MAP_DUNGEON, Vector2i.ZERO), b])
	check_eq(bytes.size(), 2 + 3 * NetProtocol.NOTE_SIZE, "its bytes")
	var s: NetProtocol.ShotEvents = NetProtocol.decode_shots(bytes)
	check(s.ok and s.events.size() == 3 and s.events[0].same_as(a) and s.events[2].same_as(b), "as sent, a word nobody here knows between them")
	var nc: NetCombat = NetCombat.new()
	nc.map = Config.MAP_DUNGEON
	nc.on_shots(s)
	check(nc.told.size() == 2 and nc.told[0].sub == a.sub and nc.told[1].sub == b.sub and nc.told_unknown == 1, "the unknown one alone is passed over")
	check(not NetProtocol.decode_shots(bytes.slice(0, bytes.size() - 1)).ok, "one byte short: refused")
	bytes[4] = 250
	check(not NetProtocol.decode_shots(bytes).ok, "a map that is none: refused")
	for note: int in NetProtocol.Note.values():
		check(NamesKo.TOLD.has(note), "there are words for %d" % note)


func _check_ambush() -> void:
	_host_told.clear()
	_told.clear()
	var r: Rig = _rig("paladin", true)
	r.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _host_told.append([note, cell, n, map]))
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	check(r.host.arenas[Config.MAP_SURFACE].ambush == null and a.ambush != null and a.ambush.places.size() == QuietRooms.AMBUSHES[Config.MAP_DUNGEON],
		"the host's dungeon has its ambush rooms")
	var guest: Client = _join(r, 401, "archer")
	var up: Client = _join(r, 402, "cleric")
	var mate: Client = _join(r, 403, "miner")
	for c: Client in [guest, up, mate] as Array[Client]:
		_listen(c)
	for m: NetMember in [r.s.local, hm(r, guest), hm(r, mate)] as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
	_tick(r, 8)
	var room: Rect2i = a.ambush.places[0].floor
	r.s.local.player.teleport(DungeonGen.arrival_point(a.data))
	hm(r, mate).player.teleport(DungeonGen.arrival_point(a.data))
	hm(r, guest).player.teleport(Arena.spawn_feet(room.get_center()))
	a.elite_rest = 0
	_tick(r, 4)
	var sprung: Array = [NetProtocol.Note.AMBUSHED, room.get_center(), 0, Config.MAP_DUNGEON]
	check(a.ambush.sprung == 1 and _host_told == [sprung] and _told[401] == [sprung] and _told[403] == [sprung], "sprung by the guest: all three are told once (%s, %s)" % [_host_told, _told])
	check(_told[402].is_empty(), "nobody on the surface is")
	var wave: Array[StringName] = Ambush.wave(Config.MAP_DUNGEON, a.people_pct())
	check(a.people == 3 and wave.size() > Ambush.wave(Config.MAP_DUNGEON, 100).size() and a.ambush.waiting == wave, "the wave is three players' (%s)" % [wave])
	r.host.move_to_map(hm(r, up), Config.MAP_DUNGEON)
	_tick(r, 8)
	hm(r, up).player.teleport(r.s.local.player.sim_position)
	check(_told[402].is_empty(), "nor who comes down later")
	var seen: Dictionary[int, bool] = {}
	var since: Dictionary[int, int] = {}
	for t: int in 60 * 60:
		if a.ambush.beaten > 0:
			break
		for m: NetMember in r.s.members.values() as Array[NetMember]:
			m.player.vitals.hp = Config.PLAYER_HP_MAX
		_tick(r)
		for h: HereticSim in a.ambush.came:
			if h.alive() and t - since.get_or_add(h.id, t) > 30:
				seen[h.id] = guest.s.client.combat.foes.has(h.id) and guest.s.client.combat.foes[h.id].as_kind.kind == h.kind
				a.hit_heretic(h, 9999, hm(r, guest).player.get_instance_id())
	check(seen.size() == wave.size() and seen.values().all(func(ok: bool) -> bool: return ok), "all of it came and stood on the guest's machine (%s)" % [seen])
	_tick(r, 4)
	var beaten: Array = [NetProtocol.Note.AMBUSH_BEATEN, room.get_center(), 0, Config.MAP_DUNGEON]
	check(_host_told == [sprung, beaten] and _told[401] == [sprung, beaten] and _told[402] == [beaten], "its end is told to all there (%s, %s)" % [_host_told, _told])
	# one for everybody, of a map only some are on
	r.host.move_to_map(hm(r, up), Config.MAP_SURFACE)
	_tick(r, 8)
	r.host.tell(NetProtocol.Note.AMBUSHED, Walls.NO_CELL, 7, Config.MAP_DUNGEON, true)
	_tick(r, 4)
	var all: Array = [NetProtocol.Note.AMBUSHED, Walls.NO_CELL, 7, Config.MAP_DUNGEON]
	check(_host_told == [sprung, beaten, all] and _told[401] == [sprung, beaten, all] and _told[402] == [beaten, all], "told everywhere: on every map, once")
	_free_rig(r)


## What each machine makes of a pack and an ambush of the second dungeon as they really come, on the wire: `near` and the host stand by, `far` at the stairs.
func _check_day_fights() -> void:
	rig_dungeon2 = true
	rig_seed = 7  # a world with rooms for a pack
	var r: Rig = _rig("paladin", true)
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	var near: Client = _join(r, 421, "archer")
	var far: Client = _join(r, 422, "cleric")
	var ticks: Array[int] = [0]
	var fights: Array[DayFights] = [DayFights.new(), DayFights.new(), DayFights.new()]
	var sessions: Array[NetSession] = [r.s, near.s, far.s]
	var here: Callable = func(i: int) -> Arena: return a if i == 0 else sessions[i].client.combat.arena
	for i: int in 3:
		sessions[i].told.connect(func(note: int, cell: Vector2i, _n: int, map: int) -> void:
			var its: Arena = here.call(i)
			fights[i].hear(note, cell, map, sessions[i].local.player.sim_position, its, ticks[0]))
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON2)
	_tick(r, 8)
	var on: Callable = func(n: int) -> void:
		for t: int in n:
			for m: NetMember in r.s.members.values() as Array[NetMember]:
				m.player.vitals.hp = Config.PLAYER_HP_MAX
			_tick(r)
			ticks[0] += 1
			for i: int in 3:
				if i > 0:  # as each of his frames does
					sessions[i].client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
				var its: Arena = here.call(i)
				fights[i].look(its, sessions[i].local.player.sim_position, ticks[0])
	var stairs: Vector2 = DungeonGen.arrival_point(a.data)
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		m.player.teleport(stairs)
	check(a.roamers.first != null and a.roamers.first == WorldProgress.of(a.data), "the host gives the pack its world")
	a.roamers.first.tales[Roamers.KEY] = 1  # they have been here before: nothing waits
	a.roamers.wait = 1
	a.elite_rest = 0
	for t: int in 40 * 60:
		if a.roamers.lead != null and a.roamers.lead.walking:
			break
		on.call(1)
	var lead: HereticSim = a.roamers.lead
	if check(lead != null, "setup: a pack comes"):
		on.call(20)
		check(fights.all(func(f: DayFights) -> bool: return f.packs == 0 and f.about and f.heard_at.distance_to(lead.pos) < 2.0 * Config.TILE), "it walks, far from all: heard where it is, and nobody's")
		for m: NetMember in [r.s.local, hm(r, near)] as Array[NetMember]:
			m.player.teleport(lead.pos + Vector2(6, 0))
		on.call(30)
		check_eq(fights.map(func(f: DayFights) -> Array: return [f.packs, f.pack, f.chasing]), [[1, true, true], [1, true, true], [0, false, false]], "it sees them: theirs, and not his who is far off")
		a.hit_heretic(lead, 1, hm(r, near).player.get_instance_id())
		on.call(20)
		check_eq(fights.map(func(f: DayFights) -> Array: return [f.whole, f.fell]), [[false, 0], [false, 0], [false, 0]], "hurt")
		a.hit_heretic(lead, 9999, hm(r, near).player.get_instance_id())
		on.call(30)
		check_eq(fights.map(func(f: DayFights) -> Array: return [f.packs, f.fell, f.pack]), [[1, 1, false], [1, 1, false], [0, 0, false]], "it falls, to those who were by")
	# The next one, on another visit, struck where it stands from out of its sight: it is hurt before it howls.
	a.heretics.clear()
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		m.player.teleport(stairs)
	on.call(30)
	for i: int in 3:
		fights[i] = DayFights.new()
	a.roamers.wait = 1
	a.elite_rest = 0
	for t: int in 40 * 60:
		if a.roamers.lead != null:
			break
		on.call(1)
	lead = a.roamers.lead
	if check(lead != null and not lead.walking, "setup: another pack, standing"):
		var from: Vector2 = Vector2.INF  # where a bow reaches it and it sees nobody
		for y: int in range(-14, 15):
			for x: int in range(-14, 15):
				var c: Vector2i = Aim.feet_cell(lead.pos) + Vector2i(x, y)
				var feet: Vector2 = Arena.spawn_feet(c)
				var off: float = feet.distance_to(lead.pos)
				if from == Vector2.INF and off > 10.0 * Config.TILE and off < 14.0 * Config.TILE and a.data.in_bounds(c) and Movement.can_stand(a.data, feet) \
						and Combat.line_clear(a.data, Combat.body_point(lead.pos), Combat.body_point(feet)):
					from = feet
		check(from != Vector2.INF, "setup: a place to shoot from")
		for m: NetMember in [r.s.local, hm(r, near)] as Array[NetMember]:
			m.player.teleport(from)
		on.call(10)
		check(not lead.walking and not lead.has_target and fights.all(func(f: DayFights) -> bool: return f.packs == 0), "setup: it stands and has seen nobody")
		a.hit_heretic(lead, 1, hm(r, near).player.get_instance_id())
		on.call(60)
		check(a.roamers._call_in >= 0, "it saw who struck it, and howled")
		a.hit_heretic(lead, 9999, hm(r, near).player.get_instance_id())
		on.call(30)
		check_eq(fights.map(func(f: DayFights) -> Array: return [f.packs, f.fell, f.pack]), [[1, 1, false], [1, 1, false], [0, 0, false]], "struck first: theirs all the same")
	a.heretics.clear()
	on.call(30)
	var room: Rect2i = a.ambush.places[0].floor
	for f: DayFights in fights:
		f.find_rooms(a.data, ticks[0])
	check_eq(fights.map(func(f: DayFights) -> int: return f.rooms.size()), [2, 2, 2], "both its rooms may be sprung")
	for m: NetMember in [r.s.local, hm(r, near)] as Array[NetMember]:
		m.player.teleport(Arena.spawn_feet(room.position))
	on.call(20)  # the guest's machine is told where he is now
	hm(r, near).player.teleport(Arena.spawn_feet(room.get_center()))
	a.elite_rest = 0
	on.call(10)
	for f: DayFights in fights:
		f.find_rooms(a.data, ticks[0])
	check_eq(fights.map(func(f: DayFights) -> Array: return [f.sprung, f.on, f.rooms.size()]), [[1, true, 1], [1, true, 1], [0, false, 1]], "sprung: theirs, and that room rests to all three")
	for t: int in 60 * 60:
		if a.ambush.beaten > 0:
			break
		on.call(1)
		for h: HereticSim in a.ambush.came:
			if h.alive():
				a.hit_heretic(h, 9999, hm(r, near).player.get_instance_id())
	on.call(10)
	check_eq(fights.map(func(f: DayFights) -> Array: return [f.beaten, f.on]), [[1, false], [1, false], [0, false]], "won, to those who were by")
	rig_seed = SEED
	_free_rig(r)


func _check_ring() -> void:
	_host_told.clear()
	_told.clear()
	rig_dungeon2 = true
	var r: Rig = _rig("paladin", true)
	var more: int = NetProtocol.Note.AMBUSH_MORE
	r.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _host_told.append([note, cell, n, map]))
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	var guest: Client = _join(r, 431, "archer")
	var late: Client = _join(r, 432, "cleric")
	for c: Client in [guest, late] as Array[Client]:
		_listen(c)
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON2)
	_tick(r, 8)
	var room: Rect2i = a.ambush.places[0].floor
	var middle: Vector2 = Arena.spawn_feet(room.get_center())
	var aside: Vector2 = middle + Vector2(3 * Config.TILE, 0)
	r.s.local.player.teleport(aside)
	hm(r, late).player.teleport(DungeonGen.arrival_point(a.data))
	hm(r, guest).player.teleport(middle)
	a.elite_rest = 0
	var on: Callable = func(n: int) -> void:
		for t: int in n:
			for m: NetMember in r.s.members.values() as Array[NetMember]:
				m.player.vitals.hp = Config.PLAYER_HP_MAX
			a.spawn_timer = 0
			_tick(r)
	var beat: Callable = func(times: int) -> void:
		for t: int in 60 * 60:
			if a.ambush.beaten >= times:
				break
			on.call(1)
			for h: HereticSim in a.ambush.came:
				if h.alive():
					a.hit_heretic(h, 9999, hm(r, guest).player.get_instance_id())
		on.call(4)
	# What each was told of the ring since the last look: three times the same.
	var heard: Callable = func() -> Array:
		var out: Array = []
		for of: Array in [_host_told, _told[431], _told[432]]:
			out.append(of.filter(func(w: Array) -> bool: return w[0] == more and w[1] == room.get_center() and w[3] == Config.MAP_DUNGEON2).map(func(w: Array) -> int: return w[2]))
			of.clear()
		return out
	var three: Callable = func(words: Array) -> Array: return [words, words, words]
	beat.call(1)
	check_eq(heard.call(), three.call([Ambush.told_of(Ambush.Ring.OPEN, 0)]), "won: each is told of the ring")
	hm(r, guest).player.teleport(aside)
	on.call(4)
	hm(r, guest).player.teleport(middle)
	on.call(20)
	check(a.ambush.ring == Ambush.Ring.OPEN, "the third is still at the stairs: nobody comes")
	check_eq(heard.call(), three.call([Ambush.told_of(Ambush.Ring.APART, 0)]), "each is told why, once")
	a.elite_rest = Config.AMBUSH_WARN_TICKS + 60
	hm(r, late).player.teleport(aside)
	on.call(20)
	check(a.ambush.ring == Ambush.Ring.PROMISED and not a.ambush.under_way(), "all in the room: promised while the elites rest")
	check_eq(heard.call(), three.call([Ambush.told_of(Ambush.Ring.PROMISED, 0)]), "each is told that it waits")
	on.call(60)
	check(a.ambush.sprung == 2 and a.ambush.more == 1, "then it comes")
	check_eq(heard.call(), three.call([Ambush.told_of(Ambush.Ring.NONE, 1)]), "and the ring is gone everywhere")
	beat.call(2)
	check_eq(heard.call(), three.call([Ambush.told_of(Ambush.Ring.OPEN, 1)]), "won again: a ring once more")
	for c: Client in [guest, late] as Array[Client]:
		var there: Array = c.dungeon2.data.drops.values().filter(func(d: WorldData.Drop) -> bool:
			return d.item == &"ore_silver" and Ambush._on_middle(room.get_center(), Vector2i((Vector2(d.pos) / Config.TILE).floor())))
		check(there.size() >= 1, "%s: the silver lies on the ring (%d)" % [c.s.local_class(), there.size()])
	_free_rig(r)


## Guest `c` presses F on tile `cell` (NetSession.queue_op, as Main._press_tomb does), and the host has run it.
func _press(r: Rig, c: Client, cell: Vector2i) -> void:
	c.action = NetBot.Action.new()
	c.action.mouse = Vector2(cell * Config.TILE) + Vector2(Config.TILE, Config.TILE) / 2.0
	c.action.aiming = true
	c.action.op = Main.request(NetProtocol.Op.PICKUP)
	_tick(r)
	c.action = null
	_tick(r, 4)


func _check_tomb() -> void:
	_host_told.clear()
	_told.clear()
	rig_dungeon2 = true
	rig_tomb = true
	var r: Rig = _rig("paladin", true)
	r.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _host_told.append([note, cell, n, map]))
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	if not check(a.tomb != null and r.host.arenas[Config.MAP_DUNGEON].tomb == null, "the host's second dungeon has its tomb"):
		_free_rig(r)
		return
	var one: Client = _join(r, 411, "paladin")
	var two: Client = _join(r, 412, "archer")
	var out: Client = _join(r, 413, "cleric")
	for c: Client in [one, two, out] as Array[Client]:
		_listen(c)
		_did[c.peer] = []
		c.s.tomb_won.connect(func(rec: FightRecord) -> void: _did[c.peer].append(rec))
		c.s.fight_won.connect(func(_rec: FightRecord, _who: StringName) -> void: _did[c.peer].append(null))
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		if m != hm(r, out):
			r.host.move_to_map(m, Config.MAP_DUNGEON2)
	_tick(r, 8)
	var t: Tomb = a.tomb
	var before: Vector2i = Vector2i(t.rect.position.x + 1, t.rect.end.y)
	var cell: Vector2i = before + Vector2i(0, -1)
	hm(r, one).player.teleport(Arena.spawn_feet(before))
	hm(r, two).player.teleport(Arena.spawn_feet(before + Vector2i(1, 0)))
	r.s.local.player.teleport(Arena.spawn_feet(before + Vector2i(-1, 0)))
	_tick(r, 4)
	var slot: int = hm(r, one).slot
	r.host.apply_world_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(a.data.new_drop_id(), &"log", 1, 0, before * Config.TILE + Vector2i(8, 8))), Config.MAP_DUNGEON2)
	_tick(r, 2)
	hm(r, two).player.teleport(Arena.spawn_feet(before + Vector2i(0, 1)))
	r.host._press_tomb(hm(r, two), _op(NetProtocol.Op.PICKUP, Config.MAP_DUNGEON2, cell))
	check(hm(r, two).refused(WorldItems.WHY_REACH) == 1 and _host_told.is_empty(), "out of reach: refused")
	hm(r, two).player.teleport(Arena.spawn_feet(before + Vector2i(1, 0)))
	_tick(r, 2)
	_press(r, one, cell)
	var warned: Array = [NetProtocol.Note.TOMB_WARNED, t.rect.position, slot, Config.MAP_DUNGEON2]
	check(_host_told == [warned] and _told[411] == [warned] and _told[412] == [warned] and Tomb.sealed_at(a.data, cell), "a guest's F: everybody hears who (%s, %s)" % [_host_told, _told])
	check(hm(r, one).player.inventory.count_of(&"log") == 0, "and the log at his feet stays there")
	_tick(r, Tomb.SURE_FROM_TICKS + 2)
	_press(r, two, cell + Vector2i(1, 0))
	var opened: Array = [NetProtocol.Note.TOMB_OPENED, t.rect.position, 0, Config.MAP_DUNGEON2]
	check(_told[411] == [warned, opened] and t.is_open(a) and one.dungeon2.data.get_value(WorldData.Layer.PLACEABLE, t.rect.position) == WorldData.PLACEABLE_TOMB_OPEN,
		"another's opens it, on every machine")
	hm(r, one).player.take_hit(1)
	_tick(r, 4)
	for c: Client in [one, two] as Array[Client]:
		var so_far: FightRecord = c.s.client.combat.fight_on(FightRecord.TOMB, c.s.local.player.get_instance_id())
		check(so_far != null and so_far.of(c.s.local.player.get_instance_id(), FightRecord.Did.BLOWS) == t.record.of(hm(r, c).player.get_instance_id(), FightRecord.Did.BLOWS)
			and t.record.of(hm(r, one).player.get_instance_id(), FightRecord.Did.BLOWS) > 0, "%d: hears while they fight what he took" % c.peer)
	check(out.s.client.combat == null or out.s.client.combat.fights_on.is_empty(), "the one upstairs does not")
	r.host.move_to_map(hm(r, out), Config.MAP_DUNGEON2)
	_tick(r, 8)
	check(not t.has_in(hm(r, out).player) and out.s.client.combat != null and out.s.client.combat.fights_on.is_empty(), "nor does he down there, far from it")
	r.host.move_to_map(hm(r, out), Config.MAP_SURFACE)
	_tick(r, 8)
	var most: int = 0
	var drops: int = a.data.drops.size()
	for i: int in 60 * 60:
		if _host_told.size() > 2:
			break
		for m: NetMember in r.s.members.values() as Array[NetMember]:
			m.player.vitals.hp = Config.PLAYER_HP_MAX
		_tick(r)
		most = maxi(most, t.pack.size())
		if t._rising == 0:
			for h: HereticSim in t.pack + ([t.root] as Array[HereticSim] if t.root != null else [] as Array[HereticSim]):
				if h.alive():
					a.hit_heretic(h, 9999, hm(r, two).player.get_instance_id())
	_tick(r, 4)
	var rec: FightRecord = t.record
	var pid: int = hm(r, two).player.get_instance_id()
	check(_did[411].size() == 1 and _did[412].size() == 1 and _did[413].is_empty(), "those in its room hear once what they did, the one upstairs nothing (%s)" % [_did])
	if _did[411].size() == 1 and _did[412].size() == 1:
		for c: Client in [one, two] as Array[Client]:
			var heard: FightRecord = _did[c.peer][0]
			var own: int = c.s.local.player.get_instance_id()
			var at_host: int = hm(r, c).player.get_instance_id()
			for what: int in FightRecord.DID_COUNT:
				check_eq(heard.of(own, what), rec.of(at_host, what), "%d: %s as the host has it" % [c.peer, FightRecord.Did.keys()[what]])
			check_eq([heard.people, heard.ticks, Vow.missed(&"unburied", heard, own, "miner") == "share"], [3, rec.ticks, c == one], "%d: who gave nothing did not do his part" % c.peer)
		check(rec.given(pid) > 0 and rec.of(pid, FightRecord.PART) == rec.given(pid) / 6, "half a part of three")
	check(one.s.client.combat.fights_on.is_empty() and two.s.client.combat.fights_on.is_empty(), "won: nothing is on")
	check_eq(most, Config.TOMB_PACK * 3, "a pack is three players'")
	var won: Array = [NetProtocol.Note.TOMB_WON, t.rect.position, 0, Config.MAP_DUNGEON2]
	check(_told[411] == [warned, opened, won] and _told[412] == [warned, opened, won] and _host_told == [warned, opened, won], "won: all hear it (%s)" % [_told])
	check(one.dungeon2.data.get_value(WorldData.Layer.PLACEABLE, t.rect.position) == WorldData.PLACEABLE_TOMB_EMPTY
		and a.data.drops.size() >= drops + Config.TOMB_REWARD.size() and one.dungeon2.data.content_hash() == a.data.content_hash(), "empty, its reward on every machine")
	# Crystals bring its root back: his who asks, of the host's bag of him; who has too few changes nothing.
	for id: int in a.data.drops.keys():
		r.host.apply_world_edit(EditLog.WorldEdit.drop_remove(id), Config.MAP_DUNGEON2)
	var bag: Inventory = hm(r, one).player.inventory
	for id: StringName in Element.CRYSTALS:
		bag.add(id, 2)
	hm(r, two).player.inventory.add(&"crystal_ice", 4)
	hm(r, one).inventory_dirty = true
	hm(r, two).inventory_dirty = true
	_tick(r, 4)
	_press(r, two, cell + Vector2i(1, 0))
	check(Tomb.spent_at(a.data, cell) and hm(r, two).player.inventory.count_of(&"crystal_ice") == 4, "four: nothing")
	_press(r, one, cell)
	check(Tomb.sealed_at(a.data, cell) and Tomb.sealed_at(one.dungeon2.data, cell) and Tomb.sealed_at(two.dungeon2.data, cell) and one.dungeon2.data.content_hash() == a.data.content_hash(),
		"six: shut again, on every machine")
	var mine: Inventory = one.s.local.player.inventory
	check_eq([bag.count_of(&"crystal_fire"), bag.count_of(&"crystal_ice"), bag.count_of(&"crystal_earth"), mine.count_of(&"crystal_earth"), mine.count_of(&"crystal_fire")], [0, 0, 1, 1, 0], "five of his, and he sees it")
	check(_host_told == [warned, opened, won] and t.sure == 0 and not t.is_open(a), "nobody is told but by the map, and it waits to be opened")
	check_eq([r.host.world_progress().tale(Tomb.KEY), one.s.client.progress.tale(Tomb.KEY)], [1, 0], "counted once, in the host's world")
	_tick(r, Tomb.SURE_FROM_TICKS + 2)
	_press(r, one, cell)
	_tick(r, Tomb.SURE_FROM_TICKS + 2)
	_press(r, two, cell + Vector2i(1, 0))
	check(t.is_open(a) and _host_told.size() == 5, "warned and opened as before")
	var others: Array = [NetProtocol.Note.TOMB_WARNED, t.rect.position, Tomb.warning(slot, 1), Config.MAP_DUNGEON2]
	check_eq([_host_told[3], _told[411][3], _told[412][3]], [others, others, others], "but who is in it now, on every machine")
	_tick(r, Config.TOMB_RISE_TICKS + 5 * Config.TOMB_STAGGER_TICKS)
	var up: Array = t.pack.map(func(h: HereticSim) -> StringName: return h.kind)
	var seen: Array = _mirror(r, two).heretics.map(func(h: HereticSim) -> StringName: return h.kind)
	check(up.size() >= Config.TOMB_PACK and up.all(func(k: StringName) -> bool: return k == HereticSim.BLOATED) and seen.count(HereticSim.BLOATED) == up.size(), "the bloated come, and a guest sees them (%s, %s)" % [up, seen])
	check(t.record != rec and t.record.given(pid) == 0, "and counted anew")
	_free_rig(r)
	rig_tomb = false
	rig_dungeon2 = false


func _check_runner() -> void:
	_host_told.clear()
	_told.clear()
	var r: Rig = _rig("paladin", true)
	r.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _host_told.append([note, cell, n, map]))
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	if not check(a.runner != null and r.host.arenas[Config.MAP_SURFACE].runner == null, "the host's first dungeon has it"):
		_free_rig(r)
		return
	var guest: Client = _join(r, 421, "archer")
	_listen(guest)
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
	_tick(r, 8)
	var at: Vector2 = a.runner.end_of_fight_for_test(a)
	for m: NetMember in r.s.members.values() as Array[NetMember]:
		m.player.teleport(at)
	for i: int in 300:
		if a.runner.him != null:
			break
		for m: NetMember in r.s.members.values() as Array[NetMember]:
			m.player.vitals.hp = Config.PLAYER_HP_MAX
		_tick(r)
	var him: HereticSim = a.runner.him
	if not check(him != null, "the last one sets out"):
		_free_rig(r)
		return
	_tick(r, 20)
	var runs: Array = [NetProtocol.Note.RUNNER_RUNS, a.runner.origin, 0, Config.MAP_DUNGEON]
	check(_host_told == [runs] and _told[421] == [runs], "told where he set out (%s, %s)" % [_host_told, _told])
	var marked: Array[int] = []
	var seen: Dictionary = guest.s.client.combat.marks_seen["taunted"]
	marked.assign(seen.keys())
	check(him.errand and not him.taunted() and marked == [him.id], "the mark over him alone on the guest's machine (%s, he is %d)" % [marked, him.id])
	a.hit_heretic(him, 9999, hm(r, guest).player.get_instance_id())
	check(him.errand and NetProtocol.enemy_of(him, r.s.tick).marks() == 0, "killed after the runner's step: no mark over a dead one (a guest refuses such a batch whole)")
	_tick(r, 8)
	check(_told[421] == [runs, [NetProtocol.Note.RUNNER_CAUGHT, runs[1], 0, Config.MAP_DUNGEON]], "caught: told (%s)" % [_told])
	_free_rig(r)


func _check_hauler() -> void:
	_host_told.clear()
	_told.clear()
	rig_seed = HAULER_SEED
	var r: Rig = _rig("paladin", true)
	rig_seed = SEED
	r.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _host_told.append([note, cell, n, map]))
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	var day: WorldProgress = r.host.world_progress()
	check(Hauler._known.has(Vector3i(a.data.world_seed, a.data.size.x, a.data.size.y)), "his ways are known before anybody comes down")
	var guest: Client = _join(r, 441, "archer")
	var up: Client = _join(r, 442, "cleric")
	_listen(guest)
	_listen(up)
	for m: NetMember in [r.s.local, hm(r, guest)] as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
	_tick(r, 8)
	var h: Hauler = a.hauler
	check(h != null and h.progress == day, "the host gives him its world's day")
	check(a.first_visit.progress == day and a.first_visit.on(), "and it is all of theirs first visit (FirstVisit)")
	var door: Vector2 = DungeonGen.arrival_point(a.data)
	for kills: bool in [false, true]:
		_host_told.clear()
		_told[441].clear()
		var stand: Vector2 = h.stand_for_test(a, day)
		if not check(stand != Vector2.ZERO, "setup: a way in this dungeon"):
			break
		_only_him(a)
		var him: HereticSim = h.him
		_tick(r, 8)
		var sent: NetProtocol.EnemyState = _last_of(guest, him.id)
		check(sent != null and sent.laden and not sent.taunted, "a guest sees his load, and no mark while he waits")
		hm(r, guest).player.teleport(stand.move_toward(him.pos, 2.0 * Config.TILE))
		for i: int in 120:
			if h.does == Hauler.Does.RUNS:
				break
			_only_him(a)
			_tick(r)
		_tick(r, 4)
		var runs: Array = [NetProtocol.Note.HAULER_RUNS, Aim.feet_cell(Arena.spawn_feet(h.way.start)), 0, Config.MAP_DUNGEON]
		check(h.does == Hauler.Does.RUNS and _host_told == [runs] and _told[441] == [runs] and _told[442].is_empty(), "found by the guest: all in the dungeon are told, nobody else (%s, %s)" % [_host_told, _told])
		sent = _last_of(guest, him.id)
		check(sent != null and sent.laden and sent.taunted and sent.walking, "he runs with it, the mark over him")
		var track: NetCombat.FoeTrack = guest.s.client.combat.foes[him.id]
		var now: NetCombat.FoeSnap = track.snaps.back()
		var drawn: HereticSim = NetCombat.sample_foe(track, now.tick, now.tick)
		check(drawn.laden and drawn.taunted(), "and is drawn so")
		hm(r, guest).player.teleport(door)
		var end: Array = []
		if kills:
			a.hit_heretic(him, 9999, hm(r, guest).player.get_instance_id())
			_tick(r, 8)
			end = [NetProtocol.Note.HAULER_CAUGHT, Aim.feet_cell(him.pos), 0, Config.MAP_DUNGEON]
			var lies: int = 0
			for drop: WorldData.Drop in guest.dungeon.data.drops.values():
				lies += drop.count if drop.item == &"ore_iron" and drop.pos.distance_to(him.pos) < 4.0 * Config.TILE else 0
			check_eq(lies, 3, "three ores for all of them, on the guest's machine too")
			sent = _last_of(guest, him.id)
			check(sent != null and sent.state == HereticSim.State.DEAD and not sent.laden, "the guest sees him dead, without it")
		else:
			var dust: int = guest.s.client.combat.bursts_seen.get("ROOT_DUG", 0)
			for i: int in 60 * 60:
				if h.him == null:
					break
				_only_him(a)
				_tick(r)
			_tick(r, 8)
			end = [NetProtocol.Note.HAULER_GONE, h.way.end, 0, Config.MAP_DUNGEON]
			var flew: int = guest.s.client.combat.bursts_seen.get("ROOT_DUG", 0)
			check_eq(flew - dust, ceili(float(Config.HAULER_DIGS_TICKS) / Config.HAULER_DUST_TICKS), "the guest sees the dust fly")
			check(guest.s.client.combat.foes[him.id].gone_at >= 0 if guest.s.client.combat.foes.has(him.id) else true, "and him gone")
		check(_host_told == [runs, end] and _told[441] == [runs, end] and _told[442].is_empty(), "how it ended is told the same (%s, %s)" % [_host_told, _told])
		check(h.him == null and day.marked(WorldProgress.MARK_LADEN), "once a day for all of them")
	_free_rig(r)


## Nobody else on `a`, and nobody comes.
static func _only_him(a: Arena) -> void:
	a.spawn_timer = 1
	a.heretics.assign(a.heretics.filter(func(h: HereticSim) -> bool: return h.laden))


## The last a guest was sent of heretic `id` (null: nothing).
static func _last_of(c: Client, id: int) -> NetProtocol.EnemyState:
	if not c.s.client.combat.foes.has(id):
		return null
	var snap: NetCombat.FoeSnap = c.s.client.combat.foes[id].snaps.back()
	return snap.e


func _check_chapel() -> void:
	_host_told.clear()
	_told.clear()
	var r: Rig = _rig("paladin", true)
	r.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _host_told.append([note, cell, n, map]))
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	if not check(a.chapel != null and a.tricks_on and r.host.arenas[Config.MAP_SURFACE].chapel == null, "the host's first dungeon has it, and named elites"):
		_free_rig(r)
		return
	var guest: Client = _join(r, 431, "archer")
	var late: Client = _join(r, 432, "cleric")
	_listen(guest)
	for m: NetMember in [r.s.local, hm(r, guest)] as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
	_tick(r, 8)
	var at: Vector2 = a.chapel.gather_for_test(a)
	var priest: HereticSim = a.chapel.priest
	for m: NetMember in [r.s.local, hm(r, guest)] as Array[NetMember]:
		m.player.teleport(at)
	_tick(r, 60)
	var seen: Array = [NetProtocol.Note.CHAPEL_SEEN, Aim.feet_cell(priest.pos), 0, Config.MAP_DUNGEON]
	check(a.chapel.prayed > 30 and _host_told == [seen] and _told[431] == [seen], "seen: told on both (%s, %s)" % [_host_told, _told])
	var there: Arena = _mirror(r, guest)
	check(there.chapel != null and there.chapel.priest != null and there.chapel.priest.id == priest.id and absi(there.chapel.prayed - a.chapel.prayed) <= 1
		and absf(there.chapel.ring_px() - a.chapel.ring_px()) < 0.2,
		"the ring on the guest's machine is the host's (%d of %d)" % [there.chapel.prayed, a.chapel.prayed])
	check_eq(HereticKindsView.at_prayer(there), there.chapel.priest, "and his is the halo")
	r.host.move_to_map(hm(r, late), Config.MAP_DUNGEON)
	hm(r, late).player.teleport(at)
	_tick(r, 12)
	var theirs: Arena = _mirror(r, late)
	check(theirs.chapel != null and theirs.chapel.priest != null and absi(theirs.chapel.prayed - a.chapel.prayed) <= 2, "one who comes later sees it as far as it is")
	a.chapel.prayed = Config.CHAPEL_PRAYER_TICKS - 1
	_tick(r, 8)
	there = _mirror(r, guest)
	check(priest.alive() and priest.shield > 0 and there.chapel.ring_px() == 0.0, "done: no ring round him who lives")
	var end: Array = _told[431].back()
	check_eq([_told[431].size(), end[0]], [2, NetProtocol.Note.CHAPEL_DONE], "and told (%s)" % [_told])
	a.chapel.prayed = 60
	_told[431].clear()
	a.hit_heretic(priest, 9999, hm(r, guest).player.get_instance_id())
	_tick(r, 8)
	var last: Array = _told[431].back()
	check_eq([_told[431].size(), last[0]], [1, NetProtocol.Note.CHAPEL_BROKEN], "the priest dead: told (%s)" % [_told])
	there = _mirror(r, guest)
	check(there.chapel.ring_px() == 0.0 and HereticKindsView.at_prayer(there) == null, "no ring any more")
	_free_rig(r)


## Guest `c`'s picture of its map at the host's own tick.
static func _mirror(r: Rig, c: Client) -> Arena:
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena


func _check_find() -> void:
	rig_dungeon2 = true
	rig_tomb = true
	var r: Rig = _rig("paladin", true)
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	if not check(a.find != null and r.host.arenas[Config.MAP_DUNGEON].find == null and a.data.progress != null, "the host's second dungeon has it"):
		_free_rig(r)
		return
	for i: int in 9:  # days: a lantern's is among them
		if DayFind.kind_of(a.data.world_seed, a.data.progress.day) == DayFind.Kind.LAMP:
			break
		a.data.progress.day += 1
	var one: Client = _join(r, 451, "paladin")
	a.spawning = true
	a.breath = null
	r.host.move_to_map(hm(r, one), Config.MAP_DUNGEON2)
	var spot: DayFind.Spot = DayFind.of_day(a.data, a.data.progress.day)
	var him: Array[Player] = [hm(r, one).player]
	him[0].teleport(Arena.spawn_feet(spot.cell + Vector2i.DOWN))
	check(a.find._watched(a, him, spot), "setup: he has it in sight")
	_tick(r, Config.NET_TICK_RATE + 8)
	check(a.data.get_value(WorldData.Layer.PLACEABLE, spot.cell) == WorldData.PLACEABLE_NONE, "nothing is laid before his eyes")
	for room: Rect2i in DungeonGen.build(a.data.world_seed, a.data.size, Config.MAP_DUNGEON2)[1].rooms:
		if Movement.can_stand(a.data, Arena.spawn_feet(room.get_center())):
			him[0].teleport(Arena.spawn_feet(room.get_center()))
			if not a.find._watched(a, him, spot):
				break
	_tick(r, Config.NET_TICK_RATE + 8)
	var theirs: WorldData = one.dungeon2.data
	var same: DayFind.Spot = DayFind.of_day(theirs, a.data.progress.day)
	check(same != null and same.cell == spot.cell and same.room == spot.room, "a guest's machine knows which it is")
	check(a.data.get_value(WorldData.Layer.PLACEABLE, spot.cell) == WorldData.PLACEABLE_LANTERN_OUT
		and theirs.get_value(WorldData.Layer.PLACEABLE, spot.cell) == WorldData.PLACEABLE_LANTERN_OUT, "it is laid, on his machine too")
	check(theirs.progress != null and theirs.progress.day == a.data.progress.day, "whose day is the host's")
	var watch: DayFind.Watch = DayFind.Watch.new()
	hm(r, one).player.teleport(Arena.spawn_feet(spot.cell + Vector2i.DOWN))
	_tick(r, 4)
	check(not watch.lit(theirs, theirs.progress, hm(r, one).player.sim_position), "nothing is said yet")
	_press(r, one, spot.cell)
	check(theirs.get_value(WorldData.Layer.PLACEABLE, spot.cell) == WorldData.PLACEABLE_LANTERN and watch.lit(theirs, theirs.progress, hm(r, one).player.sim_position),
		"his F lights it, and his machine tells him")
	_tick(r, Config.NET_TICK_RATE)
	check(a.kept_quiet(Arena.spawn_feet(spot.cell + Vector2i.DOWN)), "no foe comes up in there on the host's")
	_free_rig(r)
