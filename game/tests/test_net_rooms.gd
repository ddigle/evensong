extends "res://tests/test_net_combat.gd"
## The dungeons' own rooms in a session (docs/design/foes.md), in one process (the rig of tests/test_net_combat.gd), and the words the host has its
## members say (NetProtocol.Note):
##   - a guest on the middle of an ambush room springs it on the host; everyone on that map is told once, nobody elsewhere; the wave is the bigger one
##     of three players and stands on the guest's machine as it is; its end is told; who joins between is not told what was
##   - a word's bytes; one this build does not know is passed over alone; one told everywhere

## What each machine was told: [note, tile, number, map].
var _host_told: Array[Array] = []
var _told: Dictionary[int, Array] = {}


func run() -> Array[String]:
	_check_note()
	await _check_ambush()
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
