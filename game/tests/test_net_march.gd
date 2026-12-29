extends "res://tests/test_net_combat.gd"
## The heretics' procession in a session (docs/design/foes.md, 발굴 3), in one process (the rig of tests/test_net_combat.gd): called at the host's dusk, never
## in a young world; everyone on every map is told where from, where he prays and what came of it; its torches, the ring and the halo of the priest are
## on a guest's machine as on the host's, a blow setting both back; the land it takes is ash on every machine; what of it a file has.

## What each machine was told: [note, tile, number, map].
var _told: Dictionary[int, Array] = {}


func run() -> Array[String]:
	rig_spread = true
	var r: Rig = _rig("paladin", true)
	rig_spread = false
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	if check(a.procession != null and r.host.arenas[Config.MAP_DUNGEON].procession == null, "the host's surface has it"):
		_check_called(r, a)
		_check_walk(r, a)
		_check_none(r, a)
	_free_rig(r)
	return failures


func _listen(c: Client) -> void:
	_told[c.peer] = []
	c.s.told.connect(func(note: int, cell: Vector2i, n: int, map: int) -> void: _told[c.peer].append([note, cell, n, map]))


## The host's clock over the edge of a dusk of theirs, one of the world's `from`th day at the earliest.
func _dusk(r: Rig, from: int = Config.PROCESSION_FROM_DAY) -> void:
	r.host.world_progress().day = from
	while not Procession.comes(r.surface.data.world_seed, r.host.world_progress().day):
		r.host.world_progress().day += 1
	r.host.day.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
	r.host._step_day()


func _check_called(r: Rig, a: Arena) -> void:
	r.host.world_progress().day = Config.PROCESSION_FROM_DAY - 1
	r.host.day.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
	r.host._step_day()
	check_eq([r.host.day.phase(), a.procession.source], [DayClock.Phase.DUSK, -1], "a young world: none comes")
	_listen(_join(r, 441, "archer"))
	var below: Client = _join(r, 442, "cleric")
	_listen(below)
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON)
	_tick(r, 8)
	_dusk(r)
	_tick(r, 8)
	var from: Vector2 = a.spread.sources[a.procession.source].centre_px() - a.data.altar_center_px()
	var toward: int = Procession.compass(from)
	var comes: Array = [NetProtocol.Note.PROCESSION_COMES, Walls.NO_CELL, toward, Config.MAP_SURFACE]
	check(a.procession.source >= 0 and _told[441] == [comes] and _told[442] == [comes], "called at dusk: told above and below, where from (%s)" % [_told])
	check_eq(NamesKo.told(NetProtocol.Note.PROCESSION_COMES, toward, Config.MAP_SURFACE), NamesKo.PROCESSION_COMES.format({"way": NamesKo.COMPASS[toward]}), "in words")


func _check_walk(r: Rig, a: Arena) -> void:
	var guest: Client = r.clients[0]
	var pr: Procession = a.procession
	_told[441].clear()
	_told[442].clear()
	r.host.day.set_ticks(Config.DAY_TICKS + 10)
	a.elite_rest = 0
	a.heretics.clear()
	pr.march_for_test(a, r.surface.data.world_seed)
	if not check(pr.priest != null, "they are on their way"):
		return
	check(r.host.live_world("rig", 0).procession.priest == pr.priest.id, "a file written now has it")
	var priest: HereticSim = pr.priest
	_tick(r, 8)
	var there: Arena = _mirror(r, guest)
	var torches: Array[int] = []
	for h: HereticSim in there.heretics:
		if h.torch:
			torches.append(h.id)
	var lit: Array[int] = [priest.id]
	for h: HereticSim in pr.guards:
		lit.append(h.id)
	torches.sort()
	lit.sort()
	check_eq(torches, lit, "their torches on the guest's machine")
	for i: int in 60 * 60:
		if priest.praying:
			break
		_tick(r)
	_tick(r, 40)
	var way: int = Procession.compass(pr.place - a.data.altar_center_px())
	var at: Vector2i = Aim.feet_cell(pr.place)
	var prays: Array = [NetProtocol.Note.PROCESSION_PRAYS, at, way, Config.MAP_SURFACE]
	check(_told[441] == [prays] and _told[442] == [prays], "he prays: told above and below, where (%s)" % [_told])
	pr.prayed = 1200
	_tick(r, 8)
	_same(r, guest, a, "half way")
	a.hit_heretic(priest, 1)
	_tick(r, 1)
	check(pr.prayed <= 1209 - Config.PROCESSION_BLOW_TICKS + 1, "setup: a blow sets him back (%d)" % pr.prayed)
	_tick(r, 8)
	_same(r, guest, a, "after a blow")
	pr.prayed = Config.PROCESSION_PRAYER_TICKS - 1
	_tick(r, 8)
	var done: Array = [NetProtocol.Note.PROCESSION_DONE, at, way, Config.MAP_SURFACE]
	check(_told[441] == [prays, done] and _told[442] == [prays, done], "done: told (%s)" % [_told])
	var ash: int = Procession.ash_taken(a.data)
	check(ash > 0 and Procession.ash_taken(guest.surface.data) == ash and guest.surface.data.content_hash() == a.data.content_hash(), "%d tiles of ash on both" % ash)
	there = _mirror(r, guest)
	check(priest.alive() and HereticKindsView.at_prayer(there) == null and there.procession.ring_px() == 0.0, "and no ring any more")
	check(r.host.live_world("rig", 0).procession == null, "nor does a file have any of it")


func _same(r: Rig, guest: Client, a: Arena, when: String) -> void:
	var there: Arena = _mirror(r, guest)
	var him: HereticSim = HereticKindsView.at_prayer(there)
	check(him != null and him.id == a.procession.priest.id and absi(there.procession.prayed - a.procession.prayed) <= 1
		and absf(there.procession.ring_px() - a.procession.ring_px()) < 0.2 and absf(HereticKindsView.prayer(there) - HereticKindsView.prayer(a)) < 0.001,
		"%s: the ring and the halo on the guest's machine are the host's (%d of %d)" % [when, there.procession.prayed, a.procession.prayed])


## Called, and the night goes by with nobody on their way: said at daybreak.
func _check_none(r: Rig, a: Arena) -> void:
	_dusk(r)
	a.elite_rest = 1 << 20  # none sets out
	_tick(r, 8)  # that they come has been told
	r.host.day.set_ticks(DayClock.cycle() - 1)
	_told[442].clear()
	_tick(r, 8)
	var last: Array = _told[442].back() if not _told[442].is_empty() else [-1]
	check_eq([a.procession.source, _told[442].size(), last.slice(0, 2)], [-1, 1, [NetProtocol.Note.PROCESSION_NONE, Walls.NO_CELL]], "at daybreak: they did not come (%s)" % [_told[442]])


## Guest `c`'s picture of its map at the host's own tick.
static func _mirror(r: Rig, c: Client) -> Arena:
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena
