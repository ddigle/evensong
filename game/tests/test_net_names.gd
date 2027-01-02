extends "res://tests/test_net_combat.gd"
## docs/design/gear-late.md "철 무기의 이름" in a session, in one process (the rig of tests/test_net_combat.gd): the words the host sends as it is, and each
## machine judging of its own player by its own picture (FirstDeed.hear, stopped, shrines_on), as Main does. One guest is near as it ends and one on the same
## map is not, and is told all the same: only who is near has done it, the host's own player too, and nobody on another map or come after it. What Main makes of it: tests/test_first_deed.gd.

const HOST: int = 0
const NEAR: int = 1
const FAR: int = 2
const AWAY: int = 3  ## on another map


## A machine: what Main keeps of the names.
class Machine:
	extends RefCounted
	var s: NetSession
	var c: Client = null  ## null: the host's
	var firsts: FirstDeed = FirstDeed.new()
	var heard: Array[int] = []
	var got: Array[StringName] = []


var _all: Array[Machine] = []


func run() -> Array[String]:
	await _check_dungeon()
	await _check_surface()
	return failures


## A guest is listened to from before its welcome on.
func _tick(r: Rig, n: int = 1) -> void:
	for c: Client in r.clients:
		if not _all.any(func(m: Machine) -> bool: return m.c == c):
			_machine(r, c)
	super(r, n)


func _machine(r: Rig, c: Client) -> void:
	var m: Machine = Machine.new()
	m.c = c
	m.s = c.s if c != null else r.s
	m.s.told.connect(func(note: int, cell: Vector2i, _n: int, map: int) -> void:
		m.heard.append(note)
		if m.s.local == null:
			return
		var id: StringName = m.firsts.hear(note, cell, map, m.s.local.player.sim_position, _arena(r, m), r.s.tick)
		if not id.is_empty():
			m.got.append(id))
	m.s.shrine_broken.connect(func(placeable: int, cell: Vector2i) -> void:
		if placeable == WorldData.PLACEABLE_ASH_SHRINE_BROKEN and m.firsts.shrine_fell(cell, m.s.local.player.sim_position, m.s.world.data):
			m.got.append(FirstDeed.SHRINES))
	m.s.fight_won.connect(func(_rec: FightRecord, who: StringName) -> void:
		m.heard.append(WON)
		if who == BossSim.LEADER and FirstDeed.won(m.s.bots.boss_here(), m.s.local.player.sim_position):
			m.got.append(FirstDeed.LEADER))
	_all.append(m)


static func _arena(r: Rig, m: Machine) -> Arena:
	if m.c == null:
		return r.host.arenas.get(m.s.local_map())
	return m.s.client.combat.arena if m.s.client.combat != null and m.s.client.combat.map == m.s.local_map() else null


## `n` ticks, each machine drawing its heretics as far behind the host as it does and looking at them.
func _go(r: Rig, n: int) -> void:
	for i: int in n:
		_tick(r)
		for m: Machine in _all:
			if m.c != null and m.s.client.combat != null:
				m.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
			if m.firsts.stopped(m.s.local.player.sim_position, _arena(r, m), r.s.tick):
				m.got.append(FirstDeed.PROCESSION)


func _forget() -> void:
	for m: Machine in _all:
		m.got.clear()
		m.heard.clear()


func _place(r: Rig, i: int, at: Vector2) -> void:
	var m: NetMember = hm(r, _all[i].c) if _all[i].c != null else r.s.local
	m.player.vitals.hp = Config.PLAYER_HP_MAX
	m.player.teleport(at)


## Who was told `note`, and who of them has done `id`.
func _check_who(note: int, id: StringName, told: Array, did: Array, what: String) -> void:
	for i: int in _all.size():
		check_eq(_all[i].heard.count(note), int(told.has(i)), "%s: machine %d is told or not" % [what, i])
		check_eq(_all[i].got, ([id] if did.has(i) else []) as Array[StringName], "%s: machine %d (heard %s)" % [what, i, _all[i].heard])


func _off(i: int, from: Vector2) -> float:
	return _all[i].s.local.player.sim_position.distance_to(from)


func _check_dungeon() -> void:
	var r: Rig = _rig("paladin", true)
	await await_frames(1)
	_all.clear()
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	_machine(r, null)
	var near: Client = _join(r, 451, "paladin")
	var far: Client = _join(r, 452, "cleric")
	_join(r, 453, "archer")
	for m: NetMember in [hm(r, near), hm(r, far), r.s.local] as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
	_go(r, 8)
	var door: Vector2 = DungeonGen.arrival_point(a.data)

	# The chapel's prayer broken off, by the host's blow from afar: his is the blow, not the deed.
	var at: Vector2 = a.chapel.gather_for_test(a)
	var priest: HereticSim = a.chapel.priest
	_place(r, NEAR, at)
	_place(r, FAR, door)
	_place(r, HOST, door)
	_go(r, 60)
	_forget()
	check(a.chapel.prayed > 0 and _off(NEAR, priest.pos) < FirstDeed.NEAR_PX and _off(FAR, priest.pos) > FirstDeed.NEAR_PX and _off(HOST, priest.pos) > FirstDeed.NEAR_PX,
		"setup: they are seen to pray, one near, two at the way in")
	a.hit_heretic(priest, 9999, r.s.local.player.get_instance_id())
	_go(r, 12)
	_check_who(NetProtocol.Note.CHAPEL_BROKEN, C, [NEAR, FAR, HOST], [NEAR], "the chapel")

	# The ambush, fought and beaten; then one that found no way in and gave up, which the host's machine alone knows of.
	a.heretics.clear()
	a.elite_rest = 1 << 20
	var room: Vector2i = a.ambush.places[0].floor.get_center()
	for shut: bool in [false, true]:
		_place(r, NEAR, Arena.spawn_feet(room))
		_place(r, FAR, door)
		_place(r, HOST, Arena.spawn_feet(room))
		_go(r, 8)
		_forget()
		check(_off(FAR, WayMap.middle_of(room)) > FirstDeed.NEAR_PX, "setup: the way in is far from it")
		a.ambush.came.clear()
		a.ambush.waiting.clear()
		a.ambush.middle = room
		a.ambush.shut_out = Config.AMBUSH_SHUT_OUT if shut else 0
		a.ambush.on = true
		_go(r, 12)
		_check_who(NetProtocol.Note.AMBUSH_BEATEN, A, [NEAR, FAR, HOST], ([NEAR] if shut else [NEAR, HOST]), "the ambush%s" % (", kept out" if shut else ""))

	# The leader, by the guest's own blow; how far off he fell is told by each guest's shadow of him.
	var f: BossFight = r.host.boss_fight()
	f.frozen = true
	a.heretics.clear()
	_place(r, NEAR, f.sim.pos + Vector2(-16, 0))
	_place(r, HOST, f.sim.pos + Vector2(20, 40))
	_place(r, FAR, door)
	_go(r, 12)
	_forget()
	f.sim.hp = 1
	for t: int in 120:
		if not f.sim.alive():
			break
		near.action = swing_at(f.aim_point())
		_go(r, 1)
	near.action = null
	_go(r, 12)
	check(not f.sim.alive() and _off(FAR, f.sim.pos) > FirstDeed.NEAR_PX, "setup: he fell, far from the way in")
	_check_who(WON, L, [HOST, NEAR, FAR], [HOST, NEAR], "the leader")
	_free_rig(r)


func _check_surface() -> void:
	rig_spread = true
	var r: Rig = _rig("paladin", true)
	rig_spread = false
	await await_frames(1)
	_all.clear()
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	_machine(r, null)
	_join(r, 461, "archer")
	_join(r, 462, "cleric")
	var below: Client = _join(r, 463, "miner")
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON)
	_go(r, 8)

	# The procession: its end is told of the place he was to pray at. Who waits there while he falls on the way has not done it; nor has anybody if he lives.
	for falls: bool in [true, false]:
		r.host.day.set_ticks(Config.DAY_TICKS + 10)
		a.elite_rest = 0
		a.heretics.clear()
		a.procession.march_for_test(a, r.surface.data.world_seed)
		var priest: HereticSim = a.procession.priest
		if not check(priest != null, "setup: they are on their way"):
			break
		var goal: Vector2 = a.procession.place
		var along: Vector2 = (priest.pos - goal).normalized()
		_place(r, NEAR, priest.pos + along * 8.0 * Config.TILE)
		_place(r, HOST, priest.pos + along * 8.0 * Config.TILE)
		_place(r, FAR, goal - along * 8.0 * Config.TILE)
		_go(r, 12)
		_forget()
		check(_off(NEAR, goal) > FirstDeed.NEAR_PX and _off(NEAR, priest.pos) < FirstDeed.NEAR_PX and _off(HOST, priest.pos) < FirstDeed.NEAR_PX
			and _off(FAR, goal) < FirstDeed.NEAR_PX and _off(FAR, priest.pos) > FirstDeed.NEAR_PX, "setup: two by him, one where he goes (%.0f, %.0f)" % [_off(NEAR, goal), _off(FAR, priest.pos)])
		if falls:
			a.hit_heretic(priest, 9999, r.s.local.player.get_instance_id())
		else:
			for h: HereticSim in a.procession.guards.duplicate() as Array[HereticSim]:
				a.hit_heretic(h, 9999, r.s.local.player.get_instance_id())
			check(a.procession.guards.any(func(h: HereticSim) -> bool: return h.torch and not h.alive() and _off(NEAR, h.pos) < FirstDeed.NEAR_PX), "setup: his guards fall, he does not")
			r.host.day.set_ticks(DayClock.cycle() - 1)
		_go(r, FirstDeed.PRIEST_LATE_TICKS + 20)
		check_eq(priest.alive(), not falls, "setup: he %s" % ("fell" if falls else "lives"))
		_check_who(NetProtocol.Note.PROCESSION_STOPPED, P, [NEAR, FAR, HOST, AWAY], ([NEAR, HOST] if falls else []), "the procession, %s" % ("he fell" if falls else "day came"))

	# The small shrines: with the last one, for who was near any of them (one guest the first, the host the last), not for who was at home all the while nor below.
	a.heretics.clear()
	_place(r, FAR, a.data.altar_center_px())
	_place(r, HOST, a.data.altar_center_px())
	var stand: Array[int] = a.spread.standing_shrines()
	check(stand.size() > 1, "setup: %d stand" % stand.size())
	var at: Array[Vector2i] = []
	for i: int in stand:
		at.append(a.spread.sources[i].rect.position)
	check(at.all(func(c: Vector2i) -> bool: return WayMap.middle_of(c).distance_to(a.data.altar_center_px()) > FirstDeed.NEAR_PX), "setup: none of them by the altar")
	for n: int in stand.size():
		_place(r, NEAR, WayMap.middle_of(at[0]) + Vector2(0, Config.TILE) if n == 0 else a.data.altar_center_px())
		if n == stand.size() - 1:
			_place(r, HOST, WayMap.middle_of(at[n]) + Vector2(0, Config.TILE))
		_go(r, 4)
		_forget()
		for e: EditLog.WorldEdit in a.damage_ash_shrine(stand[n], Config.ASH_SHRINE_HP):
			r.host.apply_world_edit(e, Config.MAP_SURFACE)
		_go(r, 4)
		var last: bool = n == stand.size() - 1
		for i: int in _all.size():
			check_eq(_all[i].got, ([S] if last and i in [NEAR, HOST] else []) as Array[StringName], "shrine %d of %d: machine %d" % [n + 1, stand.size(), i])
	# Who comes up after it, and who comes into such a world, has not.
	_forget()
	r.host.move_to_map(hm(r, below), Config.MAP_SURFACE)
	_go(r, 8)
	_join(r, 464, "archer")
	_go(r, 8)
	check(_all.size() == 5 and FirstDeed.shrines_on(_all[4].s.world.data) == 0 and _all[AWAY].s.local_map() == Config.MAP_SURFACE, "setup: one has come up, one in; no shrine stands")
	for m: Machine in _all:
		check_eq(m.got, [] as Array[StringName], "after the last shrine: nobody else")
	_free_rig(r)


const WON: int = -1  ## heard: a leader's fight won
const A: StringName = FirstDeed.AMBUSH
const L: StringName = FirstDeed.LEADER
const C: StringName = FirstDeed.CHAPEL
const P: StringName = FirstDeed.PROCESSION
const S: StringName = FirstDeed.SHRINES
