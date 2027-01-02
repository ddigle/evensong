extends "res://tests/test_net_combat.gd"
## In a session, in one process (the rig of tests/test_net_combat.gd): who puts out the lamps of the pilgrims' road (Snuffer) is called at the host's dusk, a guest
## sees his ring and halo as the host does, and the lamp dark on every machine; and the days on which heretics are in the second dungeon (MixedDay) are the
## same days, of the same kind, for all.

const LAMPS: int = 4


func run() -> Array[String]:
	_check_wire()
	await _check_snuffer()
	await _check_mixed()
	return failures


## An elite of any kind may be told of so; nobody else who is no priest.
func _check_wire() -> void:
	for row: Array in [[HereticSim.CROSSBOW, true, true], [HereticSim.KNIFE, true, true], [HereticSim.KNIFE, false, false], [HereticSim.PRIEST, false, true]]:
		var h: HereticSim = HereticSim.new()
		var kind: StringName = row[0]
		var elite: bool = row[1]
		var fits: bool = row[2]
		h.make(kind, elite)
		h.prayer = 90
		var e: NetProtocol.EnemyState = NetProtocol.enemy_of(h, 500)
		check(e.praying and e.prays_since == 410 and e.fits(Config.MAP_SURFACE) == fits, "%s, elite %s: %s" % [kind, elite, fits])


func _check_snuffer() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin", true)
	Village.new_kind = Village.Kind.NONE
	await await_frames(1)
	var d: WorldData = r.surface.data
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	for i: int in LAMPS:
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, PilgrimRoad.wanted(PilgrimRoad.posts(d))[0]), WorldData.PLACEABLE_LANTERN), Config.MAP_SURFACE, true)
	var guest: Client = _join(r, 441, "archer")
	var day: int = 1
	while not Snuffer.comes(d.world_seed, day):
		day += 1
	for on: int in [day + 2, day]:
		r.host.world_progress().day = on
		r.host.day.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
		r.host._step_day()
		check_eq([r.host.day.phase(), a.snuffer._day], [DayClock.Phase.DUSK, day if on == day else 0], "day %d: at the host's dusk" % on)
	r.host.day.set_ticks(Config.DAY_TICKS + 10)
	a.snuffer._dark = Snuffer.COMES_AFTER_TICKS - 120
	a.elite_rest = 0
	var s: Snuffer = a.snuffer
	for i: int in 40 * 60:
		_quiet_tick(r, a, 1)
		if s.stood >= 200:
			break
	if not check(s.him != null and s.stood >= 200, "setup: he stands by a lamp"):
		_free_rig(r)
		return
	var lamp: Vector2i = s.lamps[0]
	_quiet_tick(r, a, 8)
	_same(r, guest, a, "by the lamp")
	a.hit_heretic(s.him, 1)
	_quiet_tick(r, a, 12)
	var there: Arena = _mirror(r, guest)
	check(s.stood == 0 and HereticKindsView.at_prayer(there) == null and there.snuffer.ring_px() == 0.0 and there.snuffer.him == null, "a blow: no ring on the guest's machine either")
	check(there.heretics.filter(func(h: HereticSim) -> bool: return Snuffer.is_he(there, h)).map(func(h: HereticSim) -> int: return h.id) == [s.him.id], "but his name")
	for i: int in 60 * 60:
		_quiet_tick(r, a, 1)
		if d.get_value(WorldData.Layer.PLACEABLE, lamp) == WorldData.PLACEABLE_LANTERN_OUT:
			break
	_quiet_tick(r, a, 12)
	check(d.get_value(WorldData.Layer.PLACEABLE, lamp) == WorldData.PLACEABLE_LANTERN_OUT and guest.surface.data.content_hash() == d.content_hash(), "the lamp is dark on both")
	check(PilgrimRoad.posts(guest.surface.data).any(func(p: PilgrimRoad.Post) -> bool: return p.out == lamp), "and the guest's own machine knows of it")
	var m: NetMember = hm(r, guest)
	var his: Array[Vector2i] = [lamp]
	his.append_array(s.lamps)
	_until(r, a, func() -> bool: return s.lamps[0] == his[2] and s.stood >= 60)
	_guest_lights(r, m, lamp)
	_quiet_tick(r, a, 8)
	check(d.get_value(WorldData.Layer.PLACEABLE, lamp) == WorldData.PLACEABLE_LANTERN and guest.surface.data.content_hash() == d.content_hash(), "the guest's F lights it, on both")
	check(s.lamps == ([his[2], lamp, his[3]] as Array[Vector2i]) and s.him.devout and s.him.startled == 0, "far from him: he comes back to it after the one he is at (%s)" % [s.lamps])
	m.player.teleport(d.altar_center_px())
	_until(r, a, func() -> bool: return d.get_value(WorldData.Layer.PLACEABLE, lamp) == WorldData.PLACEABLE_LANTERN_OUT)
	_quiet_tick(r, a, 12)
	check(guest.surface.data.get_value(WorldData.Layer.PLACEABLE, lamp) == WorldData.PLACEABLE_LANTERN_OUT and guest.surface.data.content_hash() == d.content_hash(), "nobody there: dark once more, on both")
	_guest_lights(r, m, lamp)
	_quiet_tick(r, a, 8)
	there = _mirror(r, guest)
	check(not s.him.devout and s.him.alert_by == m.player.get_instance_id() and there.heretics.any(func(h: HereticSim) -> bool: return h.id == s.him.id and h.taunted()),
		"lit again near him: he turns on the guest, whose machine has the mark over him")
	check(not s.lamps.has(lamp), "but put out twice it calls him no more")
	m.player.teleport(d.altar_center_px())
	_until(r, a, func() -> bool: return s.him.devout and s.him.startled == 0)
	_guest_lights(r, m, his[2])
	_quiet_tick(r, a, 8)
	check(s.lamps.has(his[2]), "another one calls him")
	var him: HereticSim = s.him
	var below: Client = _join(r, 443, "cleric")
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON)  # he sees no lamp from there
	var heard: Array[Array] = [[], [], []]
	var by: Array[int] = []
	var who: Array[NetSession] = [r.s, guest.s, below.s]
	for i: int in who.size():
		who[i].told.connect(func(note: int, cell: Vector2i, n: int, _map: int) -> void:
			if note == NetProtocol.Note.LAMPS_NIGHT:
				by.append(cell.x)
				heard[i].append(n))
	_quiet_tick(r, a, Main.ROAD_LOOK_TICKS + 8)
	var end: int = LampNight.End.RELIT if PilgrimRoad.relit(d).is_empty() else LampNight.End.DARK
	r.host.day.set_ticks(DayClock.cycle() - 2)
	_quiet_tick(r, a, 12)
	check_eq(heard, [[end], [end], [end]] as Array[Array], "all three are told once how the night ended, who was below too")
	check(r.host.day.phase() == DayClock.Phase.DAY and s.him == null and s.lamps.is_empty() and not him.devout and him.prayer == 0 and him.startled == 0,
		"the day breaks on his way: he is done, and the lamps the dawn lights call nobody")
	check_eq(by, [0, 0, 0] as Array[int], "nobody was by as he fell: he did not")
	_quiet_tick(r, a, 30 * 60)
	check(his.all(func(c: Vector2i) -> bool: return d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_LANTERN) and guest.surface.data.content_hash() == d.content_hash(), "all four burn by day, on both")
	# another night he falls, and the guest is by: that is told with it
	him.pos = m.player.sim_position
	him.state = HereticSim.State.DEAD
	check(_far(r, him.pos), "setup: the host is far off")
	r.host.lamp_night.look(him, 1)
	r.host.day.set_ticks(Config.DAY_TICKS + 60)
	_quiet_tick(r, a, Main.ROAD_LOOK_TICKS + 4)
	by.clear()
	r.host.day.set_ticks(DayClock.cycle() - 2)
	_quiet_tick(r, a, 12)
	check_eq([by, heard[0].back()], [[1 << m.slot, 1 << m.slot, 1 << m.slot] as Array[int], LampNight.End.FELLED], "every machine hears who was by")
	_free_rig(r)


## The host's own player taken so far from `at` that he is not by.
func _far(r: Rig, at: Vector2) -> bool:
	r.s.local.player.teleport(at + Vector2(FirstDeed.NEAR_PX + 4 * Config.TILE, 0.0) * (1.0 if at.x < r.s.world.data.size.x * Config.TILE / 2.0 else -1.0))
	return r.s.local.player.sim_position.distance_to(at) > FirstDeed.NEAR_PX


## F at lamp `c` by who stands before it.
func _guest_lights(r: Rig, m: NetMember, c: Vector2i) -> void:
	m.player.teleport(Arena.spawn_feet(c) + Vector2(0, 14))
	m.refill_ops()
	r.host.run_frame(m, _op(NetProtocol.Op.DOOR, Config.MAP_SURFACE, c))


func _until(r: Rig, a: Arena, done: Callable) -> void:
	for i: int in 90 * 60:
		_quiet_tick(r, a, 1)
		if done.call():
			return
	check(false, "setup: a minute and a half went by")


## `n` ticks with nobody else coming up, and nobody hurt.
func _quiet_tick(r: Rig, a: Arena, n: int) -> void:
	for i: int in n:
		a.spawn_timer = 0
		_tick(r)


func _same(r: Rig, guest: Client, a: Arena, when: String) -> void:
	var there: Arena = _mirror(r, guest)
	var him: HereticSim = HereticKindsView.at_prayer(there)
	check(him != null and him.id == a.snuffer.him.id and him.elite and him == there.snuffer.him and absi(there.snuffer.stood - a.snuffer.stood) <= 1
		and absf(HereticKindsView.prayer(there) - HereticKindsView.prayer(a)) < 0.01 and there.procession.priest == null,
		"%s: the ring and the halo on the guest's machine are the host's (%d of %d)" % [when, there.snuffer.stood, a.snuffer.stood])


## Guest `c`'s picture of its map at the host's own tick.
static func _mirror(r: Rig, c: Client) -> Arena:
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena


func _check_mixed() -> void:
	rig_dungeon2 = true
	var r: Rig = _rig("paladin")
	rig_dungeon2 = false
	await await_frames(1)
	var guest: Client = _join(r, 442, "cleric")
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	check(r.dungeon2.data.world_seed == r.surface.data.world_seed and a.data.progress == r.host.world_progress(), "setup: one world")
	var kinds: Dictionary[StringName, bool] = {}
	for day: int in range(1, 16):
		r.host.world_progress().begin_day(day)
		_tick(r, 6)
		var kind: StringName = a.mixed_kind()
		var his: WorldProgress = guest.s.client.progress
		check(his.day == day and MixedDay.kind_on(guest.surface.data.world_seed, his.day) == kind and kind == MixedDay.kind_on(r.surface.data.world_seed, day),
			"day %d: %s for the host and the guest" % [day, kind])
		var pair: StringName = r.host.arenas[Config.MAP_DUNGEON].day_pair()
		check((pair == &"") == (day == 1) and DayPair.on(guest.surface.data.world_seed, his.day) == pair, "day %d: most of those in the first dungeon are %s for both" % [day, pair])
		if kind != &"":
			kinds[kind] = true
	check(kinds.size() == 5 and r.host.arenas[Config.MAP_DUNGEON].mixed_kind() == &"", "every kind once in fifteen days, down there alone")
	r.host.move_to_map(hm(r, guest), Config.MAP_DUNGEON2)
	_tick(r, 8)
	for kind: StringName in kinds:
		var h: HereticSim = a.spawn_heretic(hm(r, guest).player.sim_position + Vector2(40, 0), kind)
		h.stun_ticks = 600
		_tick(r, 8)
		var there: Arena = _mirror(r, guest)
		check(guest.s.client.combat.map == Config.MAP_DUNGEON2 and there.heretics.any(func(o: HereticSim) -> bool: return o.id == h.id and o.kind == kind), "%s among the corrupted: the guest has him too" % kind)
		a.remove_heretics([h.id] as Array[int])
	check_eq(guest.s.bad_messages, 0, "and refused nothing")
	_free_rig(r)
