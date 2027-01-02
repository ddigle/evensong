extends "res://tests/test_net_combat.gd"
## M12c: the boss, the cracked pillars, the relic and the altar's tier in sessions, in one process: the real SessionHost and SessionClient flows on
## the rig of tests/test_net_combat.gd (the host's messages captured and delivered in order, the clients' packets back). tests/test_net_leader.gd
## runs real sessions.
##   - the wire (protocol v14): the enemy batch's boss block, the six boss events, the world message, the progress block and the boss site in a
##     snapshot: round trips, sizes, every truncation, every field out of range; the generated hashes stay golden, the tier moves the surface's
##   - the host against a malicious client: a non-miner's blow on a pillar (the refused mark on every machine), an altar upgrade without a relic
##     (never seen, seen and gone, a GIVE in a release), far from the bench, at tier 1, naming the other map, a stale recipe index, while down,
##     spam past the request budget: refused with nothing spent
##   - flows: nothing sent while the boss rests; the three telegraphs drawn on every client where and when the host has them (the cleave's
##     wedge, the volley's lines and bolts, the burning circles and their eruption); a pillar broken by the miner, its dust and its debris
##     landing on every machine on the host's tick (12% of the boss's HP, the rubble walkable everywhere); a client's killing blow, one relic for
##     each player on the dungeon, the flag on every machine; a client's altar upgrade: the raised altar's picture, 9 tiles of light and the host's spawn tiles on every
##     machine; late joiners mid-fight (the attack, the bolts, the circles, a falling pillar), after the kill and after the upgrade; traffic
##     during a fight; a version 13 hello is refused
##   - M12c-fix (review): the relics at the kill go to the members on the dungeon at that moment: a member who left in the poll right before a
##     client's killing frame (its Player freed, the host on the surface) is skipped and every one still there gets its relic and its inventory;
##     members who took the stairs either way since the last step count where they are; a death on a tick that is a multiple of 65536 still
##     sends its start (not "lying already")

const MINER: String = "miner"
const PALADIN: String = "paladin"
const ARCHER: String = "archer"
const CLERIC: String = "cleric"
## IMPL (tests): how far a bolt drawn on a client may be from the host's (px: the wire's angle units over a bolt's range), how far its direction
## (radians).
const BOLT_BOUND_PX: float = 0.1
const ANGLE_BOUND: float = 0.001
## IMPL (tests, README "측정" M12c): the most enemy-batch bytes and boss-event bytes a second one client may get while two players fight the boss
## (no heretics: 20 batches of 8 + 17 B, and the events of an attack a second at most, five bolts and three circles included).
const FIGHT_ENEMY_MAX_BPS: float = 520.0
const FIGHT_EVENTS_MAX_BPS: float = 260.0


func run() -> Array[String]:
	_check_boss_codec()
	_check_event_codec()
	_check_world_codec()
	_check_site_snapshot()
	await _check_rest_is_quiet()
	await _check_reset_on_clients()
	await _check_pillar_blows()
	await _check_telegraphs_and_debris()
	await _check_stun_stops_telegraph()
	await _check_upgrade_refusals()
	await _check_upgrade_flow()
	await _check_upgrade2_flow()
	await _check_boss_late_join()
	await _check_comes_to_a_fight()
	await _check_called_boss()  # format-29
	await _check_boss_traffic()
	await _check_v13_refused()
	_check_relic_told()
	_check_relics_at_a_leave()  # M12c-fix
	_check_relics_at_travel()  # M12c-fix
	_check_death_since()  # M12c-fix
	_check_struck_at()
	await _check_hand_foreseen()
	await _check_pillar_foreseen()
	await _check_shrine_foreseen()
	await _check_shrine_grazed()
	return failures


# --- helpers ------------------------------------------------------------------------------------------------------

## A rig with the host's own player (`host_class`) in the dungeon outside the boss's room (its arrival point), the fight's test HP `hp` (0 = its
## scaling).
func _boss_rig(host_class: String, hp: int = 0) -> Rig:
	var r: Rig = _rig(host_class)
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON)
	r.host.boss_fight().test_hp = hp
	return r


## Client `c` (joined on the surface) goes down to the dungeon and stands at `at` there; returns once its map entry came.
func _down(r: Rig, c: Client, at: Vector2) -> void:
	var m: NetMember = hm(r, c)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	m.player.teleport(at)
	for i: int in 6 + r.delay:
		_tick(r)
		if c.s.local.map_id == Config.MAP_DUNGEON and not r.host.streams.has(c.peer):
			break


## The feet in the middle of the room's tile `home` + `off`.
static func room_feet(f: BossFight, off: Vector2i) -> Vector2:
	return Arena.spawn_feet(f.room.home_tile + off)


## The free tile just south of pillar `i` (the margin keeps a ring round it open).
static func below_pillar(f: BossFight, i: int) -> Vector2i:
	return f.pillars[i].tile + Vector2i(0, 1)


## Client `c`'s mirror fight drawn at the host's tick now (t_fresh = it: the rig delivers within the tick).
func _mirror(r: Rig, c: Client) -> BossFight:
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena.boss


## Whether mirror `mf` sleeps in its room as the host's called boss `f` does.
static func _waits(mf: BossFight, f: BossFight) -> bool:
	return mf.sim.state == BossSim.State.SLEEP and mf.sim.pos == f.sim.home and mf.sim.hp == f.sim.hp and mf.sim.hp_max == f.sim.hp_max


## The skill events of name `what` client `c` has counted on its map (NetCombat.skill_events).
static func _words(c: SessionClient, what: String) -> int:
	return c.combat.skill_events.get(what, 0)


## The pillars' picture states of fight `f` ("0123").
static func looks(f: BossFight) -> String:
	return SessionHost._looks(f)


static func craft_frame(map: int, recipe: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(0, Vector2i.ZERO)
	f.op = NetProtocol.Op.CRAFT
	f.map = map
	f.recipe = recipe
	return f


## A relic bench on the host's surface whose footprint starts at `at` (cell edits: every client gets them).
static func put_bench(r: Rig, at: Vector2i) -> void:
	for x: int in Config.RELIC_BENCH_FOOTPRINT.x:
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at + Vector2i(x, 0), WorldData.PLACEABLE_RELIC),
			Config.MAP_SURFACE)


static func host_lines(r: Rig, prefix: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for line: String in r.s.logged:
		if line.begins_with(prefix):
			out.append(line)
	return out


# --- the wire -----------------------------------------------------------------------------------------------------

func _boss_state() -> NetProtocol.BossState:
	var o: NetProtocol.BossState = NetProtocol.BossState.new()
	o.pos = Vector2(812.25, 610.5)
	o.facing = RigData.Dir.WEST
	o.state = BossSim.State.ATTACK
	o.attack = BossSim.Attack.VOLLEY
	o.phase = 2
	o.since = 40000
	o.hp = 1500
	o.hp_max = BossSim.hp_for(3)
	o.flash = 4
	o.stunned = false
	o.slowed = true
	o.taunted = true
	o.poisoned = true
	o.exposed = true
	return o


func _check_boss_codec() -> void:
	check_eq(NetProtocol.BOSS_SIZE, 17, "the boss block: 17 B")
	var e: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
	e.id = 7
	e.pos = Vector2(100.5, 200.25)
	e.hp = 20
	var heretics: Array[NetProtocol.EnemyState] = [e]
	var o: NetProtocol.BossState = _boss_state()
	var bytes: PackedByteArray = NetProtocol.encode_enemies(70001, Config.MAP_DUNGEON, 0, heretics, o)
	check_eq(bytes.size(), NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE + NetProtocol.BOSS_SIZE, "a batch with one heretic and the boss")
	var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
	check(b.ok and b.enemies.size() == 1 and b.enemies[0].same_as(e) and b.boss != null and b.boss.same_as(o), "round trip")
	var plain: PackedByteArray = NetProtocol.encode_enemies(70001, Config.MAP_DUNGEON, 0, heretics)
	var pb: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(plain)
	check(pb.ok and pb.boss == null and plain.size() == NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE, "without it: v13's bytes, no boss")
	for n: int in range(NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE + 1, bytes.size()):
		check(not NetProtocol.decode_enemies(bytes.slice(0, n)).ok, "cut at %d is refused" % n)
	var more: PackedByteArray = bytes.duplicate()
	more.append(0)
	check(not NetProtocol.decode_enemies(more).ok, "a byte more is refused")
	var surface: PackedByteArray = NetProtocol.encode_enemies(9, Config.MAP_SURFACE, 0, heretics, o)
	check(not NetProtocol.decode_enemies(surface).ok, "a boss block on the surface's batch is refused")
	var at: int = NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE
	var bad: Array[Array] = []
	var w: PackedByteArray = bytes.duplicate()
	w[at] = w[at] | 0x80
	bad.append([w, "the flags' reserved bit"])
	w = bytes.duplicate()
	w[at + 1] = w[at + 1] | 0x80
	bad.append([w, "the info's bit 7 (2-4c: the saint's ring) on the leader's map"])
	w = bytes.duplicate()
	w[at] = (w[at] & 0xC7) | (5 << 3)
	bad.append([w, "a state past DEAD"])
	w = bytes.duplicate()
	w[at + 1] = w[at + 1] & 0xFC
	bad.append([w, "ATTACK without its attack"])
	w = bytes.duplicate()
	w[at] = (w[at] & 0xC7) | (BossSim.State.CHASE << 3)
	bad.append([w, "an attack outside ATTACK"])
	w = bytes.duplicate()
	w.encode_u16(at + 12, o.hp_max + 1)
	bad.append([w, "HP above its max"])
	w = bytes.duplicate()
	w.encode_u16(at + 14, BossSim.hp_for(BossSim.num_i("players_cap")) + 1)
	bad.append([w, "a max above the most it wakes with"])
	w = bytes.duplicate()
	w.encode_u16(at + 14, 0)
	w.encode_u16(at + 12, 0)
	bad.append([w, "a max of 0"])
	w = bytes.duplicate()
	w.encode_u16(at + 12, 0)
	bad.append([w, "alive at 0 HP"])
	w = bytes.duplicate()
	w.encode_u8(at + 16, Config.BOSS_FLASH_TICKS + 1)
	bad.append([w, "a flash past its time"])
	w = bytes.duplicate()
	w.encode_float(at + 2, NAN)
	bad.append([w, "a NaN"])
	var chase: NetProtocol.BossState = _boss_state()
	chase.state = BossSim.State.CHASE
	chase.attack = BossSim.Attack.NONE
	chase.since = 0
	w = NetProtocol.encode_enemies(5, Config.MAP_DUNGEON, 0, [] as Array[NetProtocol.EnemyState], chase)
	check(NetProtocol.decode_enemies(w).ok, "a chasing boss with no start (since 0 for an untimed state)")
	w = NetProtocol.encode_enemies(5, Config.MAP_DUNGEON, 0, [] as Array[NetProtocol.EnemyState], chase)
	w.encode_u16(NetProtocol.ENEMY_HEADER + 10, 5)
	bad.append([w, "a start for an untimed state"])
	var dead: NetProtocol.BossState = NetProtocol.BossState.new()
	dead.state = BossSim.State.DEAD
	dead.hp = 0
	dead.hp_max = 1200
	w = NetProtocol.encode_enemies(5, Config.MAP_DUNGEON, 0, [] as Array[NetProtocol.EnemyState], dead)
	check(NetProtocol.decode_enemies(w).ok, "a dead boss")
	var dead_hp: PackedByteArray = w.duplicate()
	dead_hp.encode_u16(NetProtocol.ENEMY_HEADER + 12, 1)
	bad.append([dead_hp, "a dead boss with HP"])
	var dead_mark: PackedByteArray = w.duplicate()
	dead_mark[NetProtocol.ENEMY_HEADER + 1] = NetProtocol.BOSS_MARK_STUNNED
	bad.append([dead_mark, "a dead boss with a mark"])
	for row: Array in bad:
		var bb: PackedByteArray = row[0]
		check(not NetProtocol.decode_enemies(bb).ok, "%s is refused" % str(row[1]))
	# boss_of: a real fight's boss; none while it rests.
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = Arena.new()
	a.setup(d, Config.DEFAULT_SEED)
	a.boss = BossFight.new()
	a.boss.setup(a, Config.DEFAULT_SEED)
	check(NetProtocol.boss_of(a.boss, 10) == null, "asleep: no block")
	var p: Player = Player.new()
	p.setup(d, PALADIN, a.boss.sim.home + Vector2(0, 20))
	var players: Array[Player] = [p]
	a.boss.wake(players)
	var awake: NetProtocol.BossState = NetProtocol.boss_of(a.boss, 10)
	check(awake != null and awake.state == BossSim.State.CHASE and awake.hp == BossSim.hp_for(1) and awake.since == 0, "awake: its block")
	a.boss.begin_attack(BossSim.Attack.CLEAVE, p, players)
	var att: NetProtocol.BossState = NetProtocol.boss_of(a.boss, 900)
	check(att.state == BossSim.State.ATTACK and att.attack == BossSim.Attack.CLEAVE and att.since == 900, "an attack: its start tick")
	a.boss.frozen = true
	a.boss.hit(a.boss.sim.hp_max, p.get_instance_id())
	var dying: NetProtocol.BossState = NetProtocol.boss_of(a.boss, 1000)
	check(dying != null and dying.state == BossSim.State.DEAD and dying.since == 1000 and dying.hp == 0, "dying: its death frames' start")
	a.boss.sim.state_ticks = NetProtocol.boss_death_ticks()
	check(NetProtocol.boss_of(a.boss, 1100) == null, "lying dead: no block")
	p.free()


func _event(kind: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = kind
	e.tick = 123456
	e.pos = Vector2(400.5, 300.75)
	match kind:
		NetProtocol.ShotEvent.Kind.BOSS_ATTACK:
			e.sub = BossSim.Attack.VOLLEY
			e.face = RigData.Dir.NORTH
			e.angle = NetProtocol.wire_angle(NetProtocol.angle_code(-2.0))
			e.base = NetProtocol.wire_angle(NetProtocol.angle_code(1.25))
			e.count = 5
		NetProtocol.ShotEvent.Kind.BOSS_STOP:
			e.pos = Vector2.ZERO
			e.flags = NetProtocol.BOSS_STOP_ATTACK | NetProtocol.BOSS_STOP_FIRE
		NetProtocol.ShotEvent.Kind.BOLT:
			e.id = 77
			e.angle = NetProtocol.wire_angle(NetProtocol.angle_code(3.0))
		NetProtocol.ShotEvent.Kind.BOLT_END:
			e.id = 77
			e.why = 1
		NetProtocol.ShotEvent.Kind.CIRCLE:
			e.id = 78
			e.radius = 18.0
			e.ticks = 60
		NetProtocol.ShotEvent.Kind.PILLAR:
			e.pos = Vector2.ZERO
			e.id = 3
			e.hits = 9
			e.falling = -1
			e.flags = NetProtocol.PILLAR_FALLEN | NetProtocol.PILLAR_LANDED | NetProtocol.PILLAR_BOSS | (2 << NetProtocol.PILLAR_PLAYERS_SHIFT)
	return e


func _check_event_codec() -> void:
	var sizes: Dictionary[int, int] = {NetProtocol.ShotEvent.Kind.BOSS_ATTACK: 18, NetProtocol.ShotEvent.Kind.BOSS_STOP: 6,
		NetProtocol.ShotEvent.Kind.BOLT: 19, NetProtocol.ShotEvent.Kind.BOLT_END: 18, NetProtocol.ShotEvent.Kind.CIRCLE: 19,
		NetProtocol.ShotEvent.Kind.PILLAR: 9}
	var all: Array[NetProtocol.ShotEvent] = []
	for kind: int in sizes:
		var e: NetProtocol.ShotEvent = _event(kind)
		all.append(e)
		var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [e] as Array[NetProtocol.ShotEvent])
		check_eq(bytes.size(), 2 + sizes[kind], "event kind %d: %d B" % [kind, sizes[kind]])
		var s: NetProtocol.ShotEvents = NetProtocol.decode_shots(bytes)
		check(s.ok and s.events.size() == 1 and s.events[0].same_as(e), "event kind %d round trips" % kind)
		for n: int in range(2, bytes.size()):
			check(not NetProtocol.decode_shots(bytes.slice(0, n)).ok, "event kind %d cut at %d is refused" % [kind, n])
	var together: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON, all))
	check(together.ok and together.events.size() == all.size(), "all six in one message")
	check_eq(NetProtocol.angle_code(PI), NetProtocol.angle_code(-PI), "an angle's code wraps round")
	check(absf(NetProtocol.wire_angle(NetProtocol.angle_code(0.7)) - 0.7) < TAU / NetProtocol.ANGLE_UNITS, "within one unit")
	var bad: Array[Array] = []
	var att: NetProtocol.ShotEvent = _event(NetProtocol.ShotEvent.Kind.BOSS_ATTACK)
	var raw: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [att] as Array[NetProtocol.ShotEvent])
	var w: PackedByteArray = raw.duplicate()
	w[2 + 5] = w[2 + 5] & 0xFC
	bad.append([w, "an attack of none"])
	w = raw.duplicate()
	w[2 + 5] = w[2 + 5] & 0x0F
	bad.append([w, "a volley without bolts"])
	w = raw.duplicate()
	w[2 + 5] = (w[2 + 5] & 0xFC) | BossSim.Attack.CLEAVE
	bad.append([w, "a cleave with bolts"])
	w = raw.duplicate()
	w.encode_float(2 + 6, INF)
	bad.append([w, "an attack at infinity"])
	var stop: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [_event(NetProtocol.ShotEvent.Kind.BOSS_STOP)] as Array[NetProtocol.ShotEvent])
	w = stop.duplicate()
	w[2 + 5] = 0
	bad.append([w, "a stop naming nothing"])
	w = stop.duplicate()
	w[2 + 5] = 4
	bad.append([w, "a stop's unknown bit"])
	var end: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [_event(NetProtocol.ShotEvent.Kind.BOLT_END)] as Array[NetProtocol.ShotEvent])
	w = end.duplicate()
	w[2 + 17] = NetProtocol.BOLT_STOPS.size()
	bad.append([w, "a bolt's why past the table"])
	var circ: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [_event(NetProtocol.ShotEvent.Kind.CIRCLE)] as Array[NetProtocol.ShotEvent])
	w = circ.duplicate()
	w[2 + 17] = 0
	bad.append([w, "a circle of radius 0"])
	w = circ.duplicate()
	w[2 + 18] = 0
	bad.append([w, "a circle with no telegraph"])
	var pil: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, [_event(NetProtocol.ShotEvent.Kind.PILLAR)] as Array[NetProtocol.ShotEvent])
	w = pil.duplicate()
	w[2 + 1] = NetProtocol.PILLARS_MAX
	bad.append([w, "a pillar past the most a site names"])
	w = pil.duplicate()
	w[2 + 6] = BossFight.Pillar.hits_per_state() * 3 + 1
	bad.append([w, "hits past the broken state's"])
	w = pil.duplicate()
	w[2 + 6] = 5
	bad.append([w, "rubble that is not broken"])
	w = pil.duplicate()
	w[2 + 8] = 0
	w[2 + 7] = roundi(Config.BOSS_PILLARS["telegraph_ticks"]) + 1
	bad.append([w, "dust past the telegraph"])
	w = pil.duplicate()
	w[2 + 8] = 0
	w[2 + 6] = 4
	w[2 + 7] = 10
	bad.append([w, "dust on a pillar not broken"])
	w = pil.duplicate()
	w[2 + 8] = NetProtocol.PILLAR_BOSS
	w[2 + 6] = 2
	bad.append([w, "the debris's boss bit without a landing"])
	w = pil.duplicate()
	w[2 + 8] = NetProtocol.PILLAR_LANDED
	bad.append([w, "a landing that left no rubble"])
	for row: Array in bad:
		var bb: PackedByteArray = row[0]
		check(not NetProtocol.decode_shots(bb).ok, "%s is refused" % str(row[1]))
	check_eq(NetProtocol.SHOT_STOPS.find("pillar"), 6, "a shot stopped by a pillar has its own why")
	check_eq(NetProtocol.SHOT_STOPS.find("boss"), 7, "and one stopped by the boss")


func _check_world_codec() -> void:
	check_eq([NetProtocol.WORLD_SIZE_MIN, NetProtocol.world_size(0, 0), NetProtocol.world_size(2, 3), NetProtocol.WORLD_ROAD_SIZE, NetProtocol.WORLD_PILGRIM_SIZE, NetProtocol.WORLD_LAMPS_SIZE], [34, 34, 41, 2, 2, 2],
		"the world message: 34 B with nothing in its two lists (format-29: the bosses' cells before the tick, the day's after the clock, the road's two bytes, its pilgrim's and the lamps' last), two bytes a lane, one a villager")
	check_eq([NetProtocol.WORLD_TIER_AT, NetProtocol.WORLD_DEFEATED_AT, NetProtocol.WORLD_BOSSES_AT, NetProtocol.WORLD_TICK_AT, NetProtocol.WORLD_CLOCK_AT,
		NetProtocol.WORLD_DAY_AT, NetProtocol.WORLD_DAY_TIER_AT, NetProtocol.WORLD_SERVED_AT, NetProtocol.WORLD_LANES_AT], [0, 1, 2, 11, 15, 19, 23, 24, 26],
		"its cells' places")
	check_eq([NetProtocol.WORLD_BOSS_SIZE, WorldProgress.BOSSES, WorldProgress.BOSS_LEADER, WorldProgress.BOSS_SAINT, WorldProgress.BOSS_THIRD], [3, 3, 0, 1, 2],
		"format-29: three bosses' cells of three bytes, the leader's first")
	var progress: WorldProgress = WorldProgress.new()
	progress.raise_altar()
	progress.defeat_boss()
	var day: DayClock = DayClock.new()
	var bytes: PackedByteArray = NetProtocol.encode_world(progress, 0, day, 0)
	check_eq(bytes.size(), NetProtocol.WORLD_SIZE_MIN, "its size: nothing bought, no favours")
	var w: NetProtocol.WorldState = NetProtocol.decode_world(bytes)
	check(w.ok and w.tier == 1 and w.defeated, "round trip")
	check(not w.third_defeated and w.called == 0 and w.paid == PackedInt32Array([0, 0, 0]), "format-29: no third boss, nobody called, nothing paid")
	check(w.day == 1 and w.day_tier == 0 and w.served == 0 and w.bought.is_empty() and w.tales.is_empty() and w.road == 0,
		"format-29: a new world's day: the first, nobody served, nothing bought, no favours, no road")
	var none: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(null, 0, day, 0))
	check(none.ok and none.tier == 0 and not none.defeated and not none.saint_defeated and not none.third_defeated and none.called == 0
		and none.paid == PackedInt32Array([0, 0, 0]), "nothing yet")
	check(not none.pinned and none.clock == Config.DAY_START_TICKS and none.tick == 0, "2-4a: the first morning")
	check(none.day == 1 and none.day_tier == 0 and none.served == 0 and none.tales.is_empty() and none.road == 0, "format-29: of the first day")
	day.set_ticks(DayClock.cycle() - 1)
	progress.defeat_boss2()
	var full: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(progress, 4000000000, day, 0))
	check(full.ok and full.defeated and full.saint_defeated and full.tick == 4000000000 and full.clock == DayClock.cycle() - 1 and not full.pinned,
		"2-4a: both bosses, the host tick and a running clock")
	day.pin("night")
	var still: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(progress, 7, day, 0))
	check(still.ok and still.pinned and still.clock == day.ticks, "2-4a: a clock that stands still")
	for hour: int in [DayClock.cycle(), DayClock.cycle() | NetProtocol.CLOCK_PINNED]:
		var late: PackedByteArray = bytes.duplicate()
		late.encode_u32(NetProtocol.WORLD_CLOCK_AT, hour)
		check(not NetProtocol.decode_world(late).ok, "2-4a: an hour past the day's end is refused")
	for n: int in bytes.size():
		check(not NetProtocol.decode_world(bytes.slice(0, n)).ok, "cut at %d is refused" % n)
	var more: PackedByteArray = bytes.duplicate()
	more.append(0)
	check(not NetProtocol.decode_world(more).ok, "a byte more is refused")
	var t: PackedByteArray = bytes.duplicate()
	t[NetProtocol.WORLD_TIER_AT] = Config.ALTAR_TIER_MAX + 1
	check(not NetProtocol.decode_world(t).ok, "a tier past the slice's maximum is refused")
	for bit: int in [8, 16, 128, 0xF8]:
		var f2: PackedByteArray = bytes.duplicate()
		f2[NetProtocol.WORLD_DEFEATED_AT] |= bit
		check(not NetProtocol.decode_world(f2).ok, "a defeated bit that is no boss's (%d) is refused" % bit)
	var f3: PackedByteArray = bytes.duplicate()
	f3[NetProtocol.WORLD_DEFEATED_AT] = 4
	var third: NetProtocol.WorldState = NetProtocol.decode_world(f3)
	check(third.ok and third.third_defeated and not third.defeated and not third.saint_defeated, "format-29: bit 2 is the third dungeon's boss")
	# format-29: what the message was before is no world message, each too short for the cells of now (so the size alone says it): until v28
	# 16 B, the collection's six bytes in front; at the branch's commit 4, 10 B; at its commit 7, 20 B (no bosses' cells).
	var commit4: PackedByteArray = PackedByteArray([1, 1, 0, 0, 0, 0, 0x34, 0x12, 0, 0])
	var v28: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0])
	v28.append_array(commit4)
	var commit7: PackedByteArray = PackedByteArray([1, 2, 0x0D, 0x0C, 0x0B, 0x0A, 0x34, 0x12, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	check(not NetProtocol.decode_world(v28).ok and not NetProtocol.decode_world(commit4).ok and not NetProtocol.decode_world(commit7).ok,
		"format-29: v28's 16 B, commit 4's 10 B and commit 7's 20 B are refused")
	# review: the message's bytes, written out by hand (every check above passes with two of its cells swapped in the encoder and the decoder
	# alike): u8 the altar's tier, u8 the bosses defeated (bit 0 the leader, bit 1 the saint, format-29: bit 2 the third), format-29: three
	# bosses' (u8 called back, u16 the classes that paid), u32 the host's tick, u32 the clock (bit 31: it
	# stands still), format-29: u32 the day, u8 the altar's tier at its start, u16 the villagers served on it (bit i = VillagerTalk.IDS[i]),
	# u8 n and n x u16 a lane's money, u8 m and m x u8 a villager's favours, u16 the pilgrim road; little-endian. A commit that moves a cell
	# changes these bytes on purpose.
	var hand: WorldProgress = WorldProgress.new()
	hand.raise_altar()
	hand.defeat_boss2()
	var hour: DayClock = DayClock.new()
	hour.set_ticks(0x1234)
	var saint_only: PackedByteArray = PackedByteArray([1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x0D, 0x0C, 0x0B, 0x0A, 0x34, 0x12, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	check_eq(NetProtocol.encode_world(hand, 0x0A0B0C0D, hour, 0), saint_only,
		"review: tier 1, the saint alone, nobody called, tick 0x0A0B0C0D, clock 0x1234, the first day with nothing of it: these 34 bytes")
	var read: NetProtocol.WorldState = NetProtocol.decode_world(saint_only)
	check(read.ok and read.tier == 1 and read.saint_defeated and not read.defeated and read.tick == 0x0A0B0C0D and read.clock == 0x1234 and not read.pinned,
		"review: and those 34 bytes read as that")
	_check_world_bosses(saint_only)
	# format-29: the day's cells, every one with a value of its own: day 0x01020304, begun at tier 1, the farmer and the smith served (bits 0
	# and 2), the innkeeper's 7 favours and the miller's 255 (the farmer's and the smith's 0 between them), the first road repaid to its place
	# 14 (the cell's 1), the second to the entrance (15), the third to its place 9 (6), the fourth to its place 3 (12): the road's u16 0xC6F1.
	hand.day = 0x01020304
	hand.day_tier = 1
	hand.served = [&"smith", &"farmer"] as Array[StringName]
	hand.tales[&"miller"] = 255
	hand.tales[&"innkeeper"] = 7
	hand.tales[&"baker"] = 9  # nobody the table has: no cell for it
	hand.bought[&"cheese"] = 300  # no lane of the table: not sent
	hand.mark(WorldProgress.MARK_LED | WorldProgress.MARK_LAMPS)  # the host's alone: not sent
	check(hand.set_road_place(0, 14) and hand.set_road_place(1, 0) and hand.set_road_place(2, 9) and hand.set_road_place(3, 3), "setup: all four roads repaid")
	var lived: PackedByteArray = PackedByteArray([1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x0D, 0x0C, 0x0B, 0x0A, 0x34, 0x12, 0, 0, 0x04, 0x03, 0x02, 0x01, 1, 0x05, 0, 0, 4, 0, 7, 0, 255, 0xF1, 0xC6, 0x68, 0x97, 0x21, 0x0C])
	check_eq(NetProtocol.encode_world(hand, 0x0A0B0C0D, hour, 0, 0x9768, 0x0C21), lived, "format-29: a day with every cell its own, its pilgrim set out at 0x9768, two of its six lamps still to be lit: these 38 bytes")
	var was: NetProtocol.WorldState = NetProtocol.decode_world(lived)
	check(was.ok and was.tier == 1 and was.tick == 0x0A0B0C0D and was.clock == 0x1234 and was.day == 0x01020304 and was.day_tier == 1
		and was.served == 0x05 and was.bought.is_empty() and was.tales == PackedByteArray([0, 7, 0, 255]) and was.road == 0xC6F1 and was.set_out == 0x9768 and was.lamps == 0x0C21,
		"format-29: and those 38 bytes read as that (the road %x)" % was.road)
	check_eq([was.tale_at(1), was.tale_at(3), was.tale_at(0), was.tale_at(4), was.tale_at(-1)], [7, 255, 0, 0, 0], "a villager's favours by its place, none past the list")
	hand.tales.erase(&"miller")
	var two: PackedByteArray = NetProtocol.encode_world(hand, 0x0A0B0C0D, hour, 0)
	check_eq(two.slice(NetProtocol.WORLD_LANES_AT), PackedByteArray([0, 2, 0, 7, 0xF1, 0xC6, 0, 0, 0, 0]), "the favours' list ends at the last who has had any (the innkeeper: two)")
	hand.tales[&"miller"] = 255
	hand.bought[&"stone"] = 300
	hand.bought[&"herb"] = 7
	check_eq(NetProtocol.encode_world(hand, 0x0A0B0C0D, hour, 0).slice(NetProtocol.WORLD_LANES_AT, NetProtocol.WORLD_LANES_AT + 8), PackedByteArray([3, 0x2C, 0x01, 0, 0, 7, 0, 4]),
		"the lanes' money in the table's order, up to the last with any (stone 300, mushroom none, herb 7)")
	hand.bought[&"hunt"] = 70000
	var spent: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(hand, 0x0A0B0C0D, hour, 0))
	check(spent.ok and spent.bought == PackedInt32Array([300, 0, 7, 0, 0, 0, WorldProgress.SOLD_MAX]), "and all seven, a number past the cell's at its end (%s)" % [spent.bought])
	for bad_lanes: PackedByteArray in [PackedByteArray([1, 0, 0, 0, 0, 0, 0, 0, 0, 0]), PackedByteArray([8, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0])] as Array[PackedByteArray]:
		var odd: PackedByteArray = lived.slice(0, NetProtocol.WORLD_LANES_AT)
		odd.append_array(bad_lanes)
		check(not NetProtocol.decode_world(odd).ok, "%d lanes, the last with %d: refused" % [bad_lanes[0], bad_lanes[2 * bad_lanes[0] - 1]])
	# A message that names lanes: walked by its counts and taken as its numbers.
	var lanes: PackedByteArray = lived.slice(0, NetProtocol.WORLD_LANES_AT)
	lanes.append_array(PackedByteArray([2, 0x2C, 0x01, 7, 0, 1, 9, 0x1F, 0x2E, 0, 0, 0, 0]))
	var named: NetProtocol.WorldState = NetProtocol.decode_world(lanes)
	check(named.ok and named.bought == PackedInt32Array([300, 7]) and named.tales == PackedByteArray([9]) and named.road == 0x2E1F and named.day == 0x01020304,
		"format-29: two lanes' money (300, 7), one villager's favours, the road's two bytes, its pilgrim's and the lamps' after them")
	check_eq(lanes.size(), NetProtocol.world_size(2, 1), "its size by its counts")
	# The walk: a count past what the message holds, a count short of it, a byte after the road.
	var at_m: int = NetProtocol.WORLD_LANES_AT + 1  # `lived`'s count of villagers (no lanes before it)
	for row: Array in [[NetProtocol.WORLD_LANES_AT, 1, "a lane counted that is not there"], [NetProtocol.WORLD_LANES_AT, 3, "three lanes counted in the villagers' bytes"],
			[NetProtocol.WORLD_LANES_AT, 255, "255 lanes counted"], [at_m, 5, "a villager more counted than is there"], [at_m, 3, "a villager fewer counted than is there"],
			[at_m, 0, "no villager counted before four bytes"], [at_m, 255, "255 villagers counted"],
			[at_m, 6, "two villagers more counted: the road's bytes taken for theirs"], [at_m, 2, "two villagers fewer counted"]]:
		var cell: int = row[0]
		var count: int = row[1]
		var bad: PackedByteArray = lived.duplicate()
		bad[cell] = count
		check(not NetProtocol.decode_world(bad).ok, "format-29: %s is refused" % str(row[2]))
	for n: int in lived.size():
		check(not NetProtocol.decode_world(lived.slice(0, n)).ok, "format-29: the day's message cut at %d is refused" % n)
	for n: int in lanes.size():
		check(not NetProtocol.decode_world(lanes.slice(0, n)).ok, "format-29: the lanes' message cut at %d is refused" % n)
	var long: PackedByteArray = lived.duplicate()
	long.append(0)
	var long_lanes: PackedByteArray = lanes.duplicate()
	long_lanes.append(0)
	check(not NetProtocol.decode_world(long).ok and not NetProtocol.decode_world(long_lanes).ok, "format-29: a byte after the end is refused")
	# A byte short at its end: refused (and no value of the road's refuses: all 65536 name places).
	check(not NetProtocol.decode_world(lived.slice(0, lived.size() - 1)).ok and not NetProtocol.decode_world(saint_only.slice(0, saint_only.size() - 1)).ok,
		"format-29: a message with one byte of its lamps' is refused")
	for cell: int in [0, 0x00F0, 0x0F00, 0xF000, 0xFFFF]:
		var any: PackedByteArray = lived.duplicate()
		any.encode_u16(any.size() - NetProtocol.WORLD_TAIL_SIZE, cell)
		var any_read: NetProtocol.WorldState = NetProtocol.decode_world(any)
		check(any_read.ok and any_read.road == cell, "the road %x is taken as it is" % cell)
		any.encode_u16(any.size() - NetProtocol.WORLD_LAMPS_SIZE - NetProtocol.WORLD_PILGRIM_SIZE, cell)
		check(NetProtocol.decode_world(any).set_out == cell, "and the tick the pilgrim set out at (%d), a day's or none" % cell)
		any.encode_u16(any.size() - NetProtocol.WORLD_LAMPS_SIZE, cell)
		any_read = NetProtocol.decode_world(any)
		check(any_read.ok and any_read.lamps == cell & 0x3FFF and any_read.hare == (cell & 0x4000 != 0) and any_read.help == (cell & 0x8000 != 0),
			"and the lamps', with the hare's bit and the villagers' above them (%x)" % cell)
	# Its values: a day that is none, a day's tier past the altar's, a villager the table has not (a served bit, a favour), a list ending in 0.
	for d: int in [0, NetProtocol.WORLD_DAY_MAX + 1, 0xFFFFFFFF]:
		var no_day: PackedByteArray = lived.duplicate()
		no_day.encode_u32(NetProtocol.WORLD_DAY_AT, d)
		check(not NetProtocol.decode_world(no_day).ok, "format-29: day %d is refused" % d)
	var last_day: PackedByteArray = lived.duplicate()
	last_day.encode_u32(NetProtocol.WORLD_DAY_AT, NetProtocol.WORLD_DAY_MAX)
	check(NetProtocol.decode_world(last_day).ok and NetProtocol.decode_world(last_day).day == 0x7FFFFFFF, "the last day is one")
	var high: PackedByteArray = lived.duplicate()
	high[NetProtocol.WORLD_DAY_TIER_AT] = Config.ALTAR_TIER_MAX + 1
	check(not NetProtocol.decode_world(high).ok, "format-29: a day begun at a tier past the altar's most is refused")
	high[NetProtocol.WORLD_DAY_TIER_AT] = Config.ALTAR_TIER_MAX
	check(NetProtocol.decode_world(high).ok, "(at its most it is taken)")
	for bit: int in [VillagerTalk.IDS.size(), 15]:
		var fifth: PackedByteArray = lived.duplicate()
		fifth.encode_u16(NetProtocol.WORLD_SERVED_AT, 0x05 | (1 << bit))
		check(not NetProtocol.decode_world(fifth).ok, "format-29: served bit %d, no villager's, is refused" % bit)
	var every: PackedByteArray = lived.duplicate()
	every.encode_u16(NetProtocol.WORLD_SERVED_AT, (1 << VillagerTalk.IDS.size()) - 1)
	check(NetProtocol.decode_world(every).ok, "(all four served is taken)")
	var five: PackedByteArray = lived.slice(0, at_m)
	five.append_array(PackedByteArray([5, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0]))
	check(five.size() == NetProtocol.world_size(0, 5) and not NetProtocol.decode_world(five).ok, "format-29: a fifth villager's favours are refused: that place is the bell tower's, and 1 no number of its")
	for n: int in [16, 31, 69, 80, 15, 81, 255]:
		five[five.size() - 1 - NetProtocol.WORLD_TAIL_SIZE] = n
		var told: NetProtocol.WorldState = NetProtocol.decode_world(five)
		check(told.ok == (n >= 16 and n <= 80) and (not told.ok or told.tale_at(4) == n), "the bell tower at %d" % n)
	var six: PackedByteArray = lived.slice(0, at_m)
	six.append_array(PackedByteArray([6, 1, 1, 1, 1, 16, 1, 0, 0, 0, 0, 0, 0]))
	check(six.size() == NetProtocol.world_size(0, 6) and not NetProtocol.decode_world(six).ok, "a sixth's are refused")
	var built: WorldProgress = WorldProgress.new()
	built.tales[Belfry.KEY] = 2 * Belfry.SIXTEEN + 6
	check_eq(NetProtocol.tale_list(built), PackedByteArray([0, 0, 0, 0, 38]), "nobody served yet: it keeps its place")
	var ends_0: PackedByteArray = lived.slice(0, at_m)
	ends_0.append_array(PackedByteArray([2, 3, 0, 0, 0, 0, 0, 0, 0]))
	check(ends_0.size() == NetProtocol.world_size(0, 2) and not NetProtocol.decode_world(ends_0).ok, "format-29: a favours' list ending in 0 is refused")
	ends_0[ends_0.size() - 1 - NetProtocol.WORLD_TAIL_SIZE] = 1
	check(NetProtocol.decode_world(ends_0).ok, "(ending in 1 it is taken)")
	# What a message says of the villagers goes by VillagerTalk.IDS' order (tests/test_villagers.gd pins the names in it).
	for i: int in VillagerTalk.IDS.size():
		var one: WorldProgress = WorldProgress.new()
		one.serve(VillagerTalk.IDS[i])
		var said: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(one, 0, hour, 0))
		var want: PackedByteArray = PackedByteArray()
		want.resize(i + 1)
		want[i] = 1
		check(said.ok and said.served == 1 << i and said.tales == want, "villager %d (%s): bit %d, the list's byte %d" % [i, VillagerTalk.IDS[i], i, i])
	hand.defeat_boss()
	hour.pin("night")
	check(hour.ticks > 0xFF and hour.ticks < 0x10000, "the night's first tick fills two bytes (%d)" % hour.ticks)
	check_eq(NetProtocol.encode_world(hand, 7, hour, 0).slice(0, NetProtocol.WORLD_DAY_AT),
		PackedByteArray([1, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, hour.ticks & 0xFF, hour.ticks >> 8, 0, 0x80]),
		"review: both bosses, tick 7, a clock standing still at the night's start: its top bit set")


## format-29: the bosses' cells of the world message, each with a value of its own, written out by hand: the third boss killed too, the saint
## and the third called back, the leader's call paid by the paladin and the miner (Config.CLASSES' bits 0 and 3), the saint's by every class
## of now, the third's by the cleric. `plain`: a message with nothing in them, to break.
func _check_world_bosses(plain: PackedByteArray) -> void:
	check_eq(Config.CLASSES.size(), 5, "five classes: a paying class past bit 4 is none (a new class: this test's bits move on purpose)")
	check_eq(WorldProgress.class_bits(), 0x1F, "their bits")
	check_eq([WorldProgress.boss_on(Config.MAP_SURFACE), WorldProgress.boss_on(Config.MAP_DUNGEON), WorldProgress.boss_on(Config.MAP_DUNGEON2), WorldProgress.boss_on(Config.MAP_DUNGEON3)],
		[-1, WorldProgress.BOSS_LEADER, WorldProgress.BOSS_SAINT, WorldProgress.BOSS_THIRD], "whose boss a map's is")
	check_eq(BossSim.WHO.map(func(who: StringName) -> int: return WorldProgress.boss_on(BossSim.map_of(who))), range(WorldProgress.BOSSES), "each by its number")
	var p: WorldProgress = WorldProgress.new()
	p.boss3_defeated = true
	var rev: int = p.revision
	check(p.set_paid(WorldProgress.BOSS_LEADER, 0x09) and p.set_paid(WorldProgress.BOSS_SAINT, 0x1F) and p.set_paid(WorldProgress.BOSS_THIRD, 0x04)
		and p.revision == rev + 3, "setup: every call paid, each a change the clients are told")
	check(not p.set_paid(WorldProgress.BOSS_LEADER, 0x09) and not p.set_paid(3, 1) and not p.set_paid(-1, 1) and not p.set_paid(WorldProgress.BOSS_LEADER, 0x20)
		and p.revision == rev + 3 and p.paid == PackedInt32Array([0x09, 0x1F, 0x04]), "as it was, no such boss, a bit that is no class's: nothing changes")
	check_eq([p.paid_by(0), p.paid_by(1), p.paid_by(2), p.paid_by(3), p.paid_by(-1)], [0x09, 0x1F, 0x04, 0, 0], "who paid for whose call")
	var hour: DayClock = DayClock.new()
	hour.set_ticks(0x1234)
	var hand: PackedByteArray = PackedByteArray([0, 4, 0, 0x09, 0, 1, 0x1F, 0, 1, 0x04, 0, 0x0D, 0x0C, 0x0B, 0x0A, 0x34, 0x12, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	check_eq(NetProtocol.encode_world(p, 0x0A0B0C0D, hour, 0x06), hand, "format-29: the bosses' cells, every one its own: these 34 bytes")
	var w: NetProtocol.WorldState = NetProtocol.decode_world(hand)
	check(w.ok and w.third_defeated and not w.defeated and not w.saint_defeated and w.called == 0x06 and w.paid == PackedInt32Array([0x09, 0x1F, 0x04])
		and w.tick == 0x0A0B0C0D and w.clock == 0x1234, "and those bytes read as that")
	check_eq([w.called_at(0), w.called_at(1), w.called_at(2), w.called_at(3), w.called_at(-1)], [false, true, true, false, false], "who lies called back")
	for i: int in WorldProgress.BOSSES:
		var at: int = NetProtocol.WORLD_BOSSES_AT + i * NetProtocol.WORLD_BOSS_SIZE
		var one: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(null, 0, hour, 1 << i))
		check(one.ok and one.called == 1 << i and one.paid == PackedInt32Array([0, 0, 0]), "boss %d called alone: its bit" % i)
		for call: int in [2, 4, 7, 8, 9, 0x80, 255]:
			var bad: PackedByteArray = plain.duplicate()
			bad[at] = call
			var read: NetProtocol.WorldState = NetProtocol.decode_world(bad)
			check_eq(read.ok, call < 8, "boss %d's first byte %d: its call and where its relic is; a bit more is refused" % [i, call])
			if read.ok:
				check_eq([read.called, WorldProgress.relic_at(read.relics, WorldProgress.RELICS[i]), WorldProgress.relic_at(read.relics, WorldProgress.RELICS[(i + 1) % WorldProgress.BOSSES])],
					[(call & 1) << i, call >> 1, 0], "boss %d's %d read as that, and nothing of the other's" % [i, call])
				check_eq(NetProtocol.encode_world(null, 0, hour, read.called, 0, 0, read.relics)[at], call, "and written as that")
		for bit: int in [Config.CLASSES.size(), 8, 15]:
			var nobody: PackedByteArray = plain.duplicate()
			nobody.encode_u16(at + 1, 1 << bit)
			check(not NetProtocol.decode_world(nobody).ok, "format-29: boss %d's call paid by class %d, which is none, is refused" % [i, bit])
		var all: PackedByteArray = plain.duplicate()
		all[at] = 1
		all.encode_u16(at + 1, WorldProgress.class_bits())
		var got: NetProtocol.WorldState = NetProtocol.decode_world(all)
		check(got.ok and got.called == 1 << i and got.paid[i] == 0x1F, "(boss %d called and paid by all five is taken)" % i)
	check_eq(NetProtocol.encode_world(p, 0, hour, 0xF8).slice(NetProtocol.WORLD_BOSSES_AT, NetProtocol.WORLD_TICK_AT),
		PackedByteArray([0, 0x09, 0, 0, 0x1F, 0, 0, 0x04, 0]), "a called bit past the third boss has no cell")


func _check_site_snapshot() -> void:
	# The dungeon with the host's fight: its site comes with it, the content hash stays the generated one's.
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var bare: PackedByteArray = WorldSnapshot.raw_bytes(d)
	check_eq(bare.slice(bare.size() - 2), PackedByteArray([0, 0]), "a generated dungeon: no progress, no site (a 0 each)")
	var a: Arena = Arena.new()
	a.setup(d, Config.DEFAULT_SEED)
	a.boss = BossFight.new()
	a.boss.setup(a, Config.DEFAULT_SEED)
	d.progress = WorldProgress.new()
	a.boss.set_pillar_hits(0, 5)
	a.boss.set_pillar_hits(1, BossFight.Pillar.hits_per_state() * 3)
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(d)
	var n: int = a.boss.pillars.size()
	check_eq(raw.size(), bare.size() + WorldSnapshot.PROGRESS_BYTES + WorldSnapshot.SITE_BYTES + WorldSnapshot.SITE_PILLAR_BYTES * n,
		"the progress (2 B) and the site (11 B + 6 B a pillar) after their flags")
	check_eq(d.content_hash(), DungeonGen.GOLDEN_HASH, "the dungeon's hash stays golden with the fight, its pillars and the progress on it")
	var back: WorldData = WorldSnapshot.decode_raw(raw)
	check(back != null and back.boss_site != null and back.boss_site.describe() == a.boss.site().describe(), "the site comes across (%s)" % (
		back.boss_site.describe() if back != null and back.boss_site != null else "none"))
	check(back != null and back.progress != null and back.progress.altar_tier == 0 and not back.progress.boss_defeated, "the progress too")
	check(back != null and back.content_hash() == d.content_hash() and back.blockers.is_empty(), "the same hash; no blocker until a mirror")
	var arena2: Arena = Arena.mirror(back)
	var mirror: BossFight = BossFight.mirror(arena2, back.boss_site, false)
	check(looks(mirror) == looks(a.boss) and back.blockers.size() == d.blockers.size(), "a mirror: the same looks (%s) and blockers" % looks(mirror))
	# The surface: the tier in its hash once above 0 only.
	var s: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	s.progress = WorldProgress.new()
	check_eq(s.content_hash(), SurfaceGen.GOLDEN_HASH, "the surface at tier 0 hashes golden")
	s.progress.raise_altar()
	var raised: String = s.content_hash()
	check(raised != SurfaceGen.GOLDEN_HASH, "tier 1 moves the surface's hash")
	var sb: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(s))
	check(sb != null and sb.progress.altar_tier == 1 and sb.content_hash() == raised and sb.boss_site == null, "and comes across")
	d.progress.altar_tier = 1
	check_eq(d.content_hash(), DungeonGen.GOLDEN_HASH, "the dungeon's hash does not carry the tier")
	d.progress.altar_tier = 0
	# Every way it can be wrong.
	var site_at: int = bare.size() - 2 + 1 + WorldSnapshot.PROGRESS_BYTES  # bare ends with the progress and site flags
	check_eq(raw[site_at], 1, "the site's flag")
	var bad: Array[Array] = []
	var w: PackedByteArray = raw.duplicate()
	w[site_at] = 2
	bad.append([w, "a site flag of 2"])
	w = raw.duplicate()
	w[site_at - 1 - WorldSnapshot.PROGRESS_BYTES] = 2
	bad.append([w, "a progress flag of 2"])
	w = raw.duplicate()
	w[site_at - 2] = Config.ALTAR_TIER_MAX + 1
	bad.append([w, "a tier past the maximum"])
	w = raw.duplicate()
	w[site_at - 1] = 2
	bad.append([w, "a defeated flag of 2"])
	w = raw.duplicate()
	w.encode_u16(site_at + 1, d.size.x - 2)
	bad.append([w, "a room off the map"])
	w = raw.duplicate()
	w.encode_u8(site_at + 6, 1)
	bad.append([w, "a room with no walkable row"])
	w = raw.duplicate()
	w.encode_u16(site_at + 8, a.boss.room.room.position.y)
	bad.append([w, "the home on the face row"])
	var p0: int = site_at + 1 + WorldSnapshot.SITE_BYTES
	w = raw.duplicate()
	w.encode_u16(p0, a.boss.room.room.end.x)
	bad.append([w, "a pillar off the room"])
	w = raw.duplicate()
	w.encode_u16(p0, a.boss.room.home_tile.x)
	w.encode_u16(p0 + 2, a.boss.room.home_tile.y)
	bad.append([w, "a pillar on the home"])
	w = raw.duplicate()
	w.encode_u16(p0 + WorldSnapshot.SITE_PILLAR_BYTES, a.boss.pillars[0].tile.x)
	w.encode_u16(p0 + WorldSnapshot.SITE_PILLAR_BYTES + 2, a.boss.pillars[0].tile.y)
	bad.append([w, "a pillar twice"])
	w = raw.duplicate()
	w.encode_u8(p0 + 4, BossFight.Pillar.hits_per_state() * 3 + 1)
	bad.append([w, "hits past the broken state's"])
	w = raw.duplicate()
	w.encode_u8(p0 + 5, 1)
	bad.append([w, "rubble of a pillar with 5 hits"])
	w = raw.duplicate()
	w.encode_u8(p0 + 5, 2)
	bad.append([w, "a rubble flag of 2"])
	w = raw.duplicate()
	w.encode_u8(site_at + 11, NetProtocol.PILLARS_MAX + 1)
	bad.append([w, "more pillars than a site may name"])
	w = raw.duplicate()
	w.append(0)
	bad.append([w, "a byte after it"])
	bad.append([raw.slice(0, raw.size() - 1), "a byte short"])
	bad.append([raw.slice(0, site_at), "the site's flag cut off"])
	for row: Array in bad:
		var bb: PackedByteArray = row[0]
		check(WorldSnapshot.decode_raw(bb) == null, "%s is refused" % str(row[1]))
	var on_surface: PackedByteArray = WorldSnapshot.raw_bytes(s).slice(0, -1)
	on_surface.append_array(WorldSnapshot.site_bytes(a.boss.site()))
	check(WorldSnapshot.decode_raw(on_surface) == null, "a boss site on the surface's snapshot is refused")


# --- flows -----------------------------------------------------------------------------------------------------------

## A resting boss sends nothing: two players standing in the dungeon outside its room, 300 ticks: no enemy byte; the client draws it asleep
## at home from the snapshot's site, its pillars whole and blocking where the host's do.
func _check_rest_is_quiet() -> void:
	var r: Rig = _boss_rig(MINER)
	var f: BossFight = r.host.boss_fight()
	var c: Client = _join(r, 101, PALADIN)
	_down(r, c, r.dungeon.arrival_point())
	check_eq(c.s.local.map_id, Config.MAP_DUNGEON, "rest: the client is down")
	_tick(r, 30)
	var before: int = c.batches.size()
	var bytes0: int = r.bytes_by_kind.get("enemies", 0) + r.bytes_by_kind.get("enemy_key", 0) + r.bytes_by_kind.get("shots", 0)
	_tick(r, 300)
	var bytes1: int = r.bytes_by_kind.get("enemies", 0) + r.bytes_by_kind.get("enemy_key", 0) + r.bytes_by_kind.get("shots", 0)
	check(c.batches.size() == before and bytes1 == bytes0, "rest: 300 ticks of a sleeping boss, nothing sent (%d B)" % (bytes1 - bytes0))
	var nb: NetBoss = c.s.client.combat.boss
	check(nb != null and c.s.client.combat.arena.boss != null, "rest: the client has the mirror fight")
	var mf: BossFight = _mirror(r, c)
	check(mf.sim.state == BossSim.State.SLEEP and mf.sim.pos == f.sim.home and mf.room.room == f.room.room, "rest: asleep at home in the room")
	check(looks(mf) == "0".repeat(f.pillars.size()) and c.dungeon.data.blockers == r.dungeon.data.blockers,
		"rest: the pillars whole, blocking as the host's (%s)" % looks(mf))
	# In its room, past where one wakes it: it sleeps on, on every machine. The host goes up to it: it is up for him who stays where he was too.
	hm(r, c).player.teleport(f.sim.home + Vector2(-f.wakes_within - 8, 0))
	_tick(r, 30)
	check(f.room.holds(hm(r, c).player.sim_position) and f.sim.state == BossSim.State.SLEEP and _mirror(r, c).sim.state == BossSim.State.SLEEP,
		"rest: the client in its room, it sleeps on")
	f.frozen = true
	r.s.local.player.teleport(f.sim.home + Vector2(f.wakes_within - 4, 0))
	_tick(r, 6)
	check(f.sim.awake() and f.sim.woke_with == 2, "rest: the host near it: up, for the two of them")
	check(_mirror(r, c).sim.awake(), "rest: up on the client's machine as well (%s)" % BossSim.STATE_NAMES[_mirror(r, c).sim.state])
	_free_rig(r)


## A fight left alone resets on every machine: the boss woken by the client, a pillar cracked, both players out of its room; after
## Config.BOSS reset_ticks it walks home and resets on the host, and the client draws it asleep at home (no block any more: it rests), the
## pillar whole and blocking again (its restoring event).
func _check_reset_on_clients() -> void:
	var r: Rig = _boss_rig(CLERIC)
	var f: BossFight = r.host.boss_fight()
	f.frozen = true
	var c: Client = _join(r, 101, PALADIN)
	_down(r, c, room_feet(f, Vector2i(-2, 1)))
	_tick(r, 4)
	check(f.sim.awake(), "reset: the client woke it")
	f.set_pillar_hits(0, BossFight.Pillar.hits_per_state() + 1)
	_tick(r, 2)
	check_eq(looks(_mirror(r, c)), looks(f), "reset: the cracked pillar on the client")
	hm(r, c).player.teleport(r.dungeon.arrival_point())
	var t: int = 0
	while f.sim.state != BossSim.State.SLEEP and t < BossSim.num_i("reset_ticks") + 600:
		_tick(r)
		t += 1
	_tick(r, 12)
	check(f.sim.state == BossSim.State.SLEEP and f.pillars[0].hits == 0, "reset: home and reset on the host after %d ticks" % t)
	var mf: BossFight = _mirror(r, c)
	check(mf.sim.state == BossSim.State.SLEEP and mf.sim.pos == f.sim.home and mf.sim.hp == f.sim.hp_max,
		"reset: the client draws it asleep at home, full (%s)" % BossSim.STATE_NAMES[mf.sim.state])
	check(looks(mf) == looks(f) and c.dungeon.data.blockers == r.dungeon.data.blockers, "reset: the pillar whole and blocking again")
	check(NetProtocol.boss_of(f, r.s.tick) == null, "reset: it rests (no block)")
	# A guest on a broken pillar's rubble when it starts over stands beside it, on his own machine too.
	f.set_pillar_hits(0, 99)
	_down(r, c, f.pillars[0].centre() + Vector2(0, 4))
	_tick(r, 12)
	f.reset("test")
	_tick(r, 30)
	var there: Vector2 = hm(r, c).player.sim_position
	check(r.dungeon.data.blockers.has(f.pillars[0].tile) and Movement.can_stand(r.dungeon.data, there), "reset: the guest is out of the pillar on the host (%s)" % there)
	check(c.s.local.player.sim_position.distance_to(there) < 1.0, "and at home (%s)" % c.s.local.player.sim_position)
	_free_rig(r)


## Blows on the pillars from clients: a paladin's sword is refused (no hit, the refused mark drawn on every client at the host's tick), an
## archer's arrow stops at it refused (its stop says why), the miner client's pick lands: the crack state on every machine.
func _check_pillar_blows() -> void:
	var r: Rig = _boss_rig(CLERIC)
	var f: BossFight = r.host.boss_fight()
	f.frozen = true  # it wakes when they come in; it stands (its attacks are the next checks')
	var pal: Client = _join(r, 101, PALADIN)
	var arch: Client = _join(r, 102, ARCHER)
	var mine: Client = _join(r, 103, MINER)
	var i: int = 0
	var below: Vector2i = below_pillar(f, i)
	_down(r, pal, Arena.spawn_feet(below))
	var toward: Vector2i = f.room.home_tile - f.pillars[i].tile  # two tiles from the pillar toward the home (inside the room, nothing between)
	var step: Vector2i = Vector2i(signi(toward.x), 0) if absi(toward.x) >= absi(toward.y) else Vector2i(0, signi(toward.y))
	_down(r, arch, Arena.spawn_feet(f.pillars[i].tile + step * 2))
	_down(r, mine, Arena.spawn_feet(below + Vector2i(1, 0)))
	_tick(r, 4)
	var centre: Vector2 = f.pillars[i].centre()
	pal.action = swing_at(centre)
	_tick(r, Combat.impact_tick(&"sword") + 4)  # while the refused mark still shows
	pal.action = null
	_tick(r, 2)
	check(f.pillars[i].hits == 0 and f.stat("pillar_refused") >= 1, "a client paladin's sword on a pillar: refused on the host (hits %d)" % f.pillars[i].hits)
	check(host_lines(r, "boss pillar %d refused by=paladin: miner only" % i).size() >= 1, "and logged")
	for c: Client in [pal, arch, mine]:
		check(c.s.client.combat.boss.refused_seen >= 1, "peer %d: the refused mark came" % c.peer)
	var tick_refused: int = r.s.tick
	var mf: BossFight = _mirror(r, arch)
	check(mf.pillars[i].refused_ticks > 0 and mf.pillars[i].hits == 0, "the archer draws it refused (%d ticks left)" % mf.pillars[i].refused_ticks)
	check_eq(RequestHint.shut_out(pal.s.local.player, null, _mirror(r, pal), Combat.attack_for(&"sword").reach)[1], "pillar",
		"2-3 text: the paladin's machine tells it whose the pillars are")
	var refused_before: int = f.stat("pillar_refused")
	var feet: Vector2 = hm(r, arch).player.sim_position
	arch.action = swing_at(Vector2(centre.x, feet.y) + (Combat.body_centre(feet) - feet))  # level with its body: the arrow's line crosses the tile
	_tick(r, PlayerSim.action_ticks(RigData.Anim.BOW) + 30)
	arch.action = null
	check(f.stat("pillar_refused") > refused_before and f.pillars[i].hits == 0, "an arrow at it: refused too")
	var stops: Array[int] = []
	for e: NetProtocol.ShotEvent in arch.shot_events:
		if e.kind == NetProtocol.ShotEvent.Kind.END:
			stops.append(e.why)
	check(stops.has(NetProtocol.SHOT_STOPS.find("pillar")), "the arrow's stop says pillar (%s; host %s)" % [str(stops),
		str(r.host.arenas[Config.MAP_DUNGEON].stats)])
	# A pickaxe in the paladin's hands is still no miner's blow (● R11 class-only column: the class, not the tool).
	var pm: NetMember = hm(r, pal)
	pm.player.inventory.add(Mining.PICKAXE, 1)
	pm.inventory_dirty = true
	_tick(r, 3)
	var pick_slot: int = SessionHost.slot_with(pal.s.local.player.inventory, Mining.PICKAXE)
	check(pick_slot >= 0 and pick_slot < Config.HOTBAR_SLOTS, "the paladin client holds a pickaxe in its hotbar (slot %d)" % pick_slot)
	pal.action = _select(pick_slot)
	_tick(r, 2)
	var refused_pick: int = f.stat("pillar_refused")
	pal.action = swing_at(centre)
	_tick(r, PlayerSim.action_ticks(RigData.Anim.PICKAXE) + 2)
	pal.action = null
	_tick(r, 2)
	check(f.pillars[i].hits == 0 and f.stat("pillar_refused") > refused_pick, "a paladin's pickaxe on a pillar: refused (hits %d)" % f.pillars[i].hits)
	# The miner's pick: three blows, the first crack state on every machine.
	for k: int in 3:
		mine.action = swing_at(centre)
		_tick(r, PlayerSim.action_ticks(RigData.Anim.PICKAXE) + 1)
	mine.action = null
	_tick(r, 3)
	check_eq(f.pillars[i].hits, 3, "the miner client's pick: three hits on the host")
	for c2: Client in [pal, arch, mine]:
		check_eq(looks(_mirror(r, c2)), looks(f), "peer %d draws the host's crack states" % c2.peer)
	note("pillar blows: refused at %d, looks %s" % [tick_refused, looks(f)])
	_free_rig(r)


## The three attacks one after the other at three players in the room (the host's miner, two clients): every tick of each telegraph, both
## clients draw the attack the host has (its kind, its age, where the boss stands, its direction, a volley's lines), then the bolts where
## the host's fly and stop, the circles with the host's age and eruption. Then a pillar the miner breaks over the boss: its dust on every
## machine as the host counts it, the debris on the host's tick (12% of the boss's max HP) and the rubble walkable everywhere. Then the
## paladin client's killing blow: one relic for each of the three, the flag on every machine, the fire gone.
func _check_telegraphs_and_debris() -> void:
	var r: Rig = _boss_rig(MINER)
	var f: BossFight = r.host.boss_fight()
	var pal: Client = _join(r, 101, PALADIN)
	var arch: Client = _join(r, 102, ARCHER)
	var clients: Array[Client] = [pal, arch]
	_down(r, pal, r.dungeon.arrival_point())
	_down(r, arch, r.dungeon.arrival_point() + Vector2(16, 0))
	hm(r, pal).player.teleport(room_feet(f, Vector2i(-2, 1)))  # all three come in on one tick
	hm(r, arch).player.teleport(room_feet(f, Vector2i(3, 2)))
	r.s.local.player.teleport(room_feet(f, Vector2i(2, -1)))
	_tick(r, 2)
	check(f.sim.awake() and f.sim.woke_with == 3 and f.sim.hp_max == BossSim.hp_for(3), "it woke for the three (%d HP)" % f.sim.hp_max)
	for kind: int in [BossSim.Attack.CLEAVE, BossSim.Attack.VOLLEY, BossSim.Attack.BURN]:
		f.test_attack = kind
		var t: int = 0
		while not (f.sim.state == BossSim.State.ATTACK and f.sim.attack == kind and f.sim.state_ticks == 0) and t < 400:
			_tick(r)
			t += 1
		var name: String = BossSim.ATTACK_NAMES[kind]
		if not check(t < 400, "%s: it started" % name):
			continue
		var start: int = r.s.tick
		var mismatched: int = 0
		var bolts_checked: int = 0
		var circles_checked: int = 0
		var signs: Vector2i = Vector2i.ZERO  # feet that lie under a sign on the host, and where a client's own word (FirstDodge) says otherwise
		var length: int = BossSim.attack_length(kind) + (BossSim.attack_int(kind, "telegraph") + BossSim.attack_int(kind, "show_ticks") \
			if kind == BossSim.Attack.BURN else 40)
		for k: int in length:
			for c: Client in clients:
				var mf: BossFight = _mirror(r, c)
				var mb: BossSim = mf.sim
				var hb: BossSim = f.sim
				if hb.state == BossSim.State.ATTACK and hb.attack == kind:
					if mb.state != BossSim.State.ATTACK or mb.attack != kind or mb.state_ticks != hb.state_ticks or mb.pos != hb.pos \
							or absf(angle_difference(mb.attack_dir.angle(), hb.attack_dir.angle())) > ANGLE_BOUND or mb.facing != hb.facing:
						mismatched += 1
					if kind == BossSim.Attack.VOLLEY:
						if mb.volley_dirs.size() != hb.volley_dirs.size():
							mismatched += 1
						for j: int in mini(mb.volley_dirs.size(), hb.volley_dirs.size()):
							if absf(angle_difference(mb.volley_dirs[j].angle(), hb.volley_dirs[j].angle())) > ANGLE_BOUND:
								mismatched += 1
				for m: NetMember in [r.s.local, hm(r, pal), hm(r, arch)]:
					var under: bool = FirstDodge.lies_under(f, m.player.sim_position)
					signs += Vector2i(int(under), int(under != FirstDodge.lies_under(mf, m.player.sim_position)))
				if mf.bolts.size() != f.bolts.size():
					mismatched += 1
				else:
					for j2: int in f.bolts.size():
						bolts_checked += 1
						if mf.bolts[j2].pos.distance_to(f.bolts[j2].pos) > BOLT_BOUND_PX \
								or mf.bolts[j2].origin.distance_to(f.bolts[j2].origin) > BOLT_BOUND_PX:  # heard there (SfxEars)
							mismatched += 1
				if mf.circles.size() != f.circles.size():
					mismatched += 1
				else:
					for j3: int in f.circles.size():
						circles_checked += 1
						if mf.circles[j3].age != f.circles[j3].age or mf.circles[j3].erupted != f.circles[j3].erupted \
								or mf.circles[j3].pos != f.circles[j3].pos:
							mismatched += 1
			_tick(r)
		check_eq(mismatched, 0, "%s from tick %d: both clients drew the host's telegraph, bolts and circles every tick (%d bolt and %d circle samples)" % [
			name, start, bolts_checked, circles_checked])
		check(signs.x > 0 and signs.y == 0, "%s: who lies under its sign is the same on a client (%d under, %d otherwise)" % [name, signs.x, signs.y])
		for c3: Client in clients:
			var ticks: Array = c3.s.client.combat.boss.attack_ticks.get(name, [])
			check(ticks.has(start), "peer %d: the %s's start event at the host's tick %d" % [c3.peer, name, start])
		if kind == BossSim.Attack.VOLLEY:
			check(bolts_checked > 0, "volley: bolts flew and were compared")
		if kind == BossSim.Attack.BURN:
			check(circles_checked > 0 and f.stat("eruptions") > 0, "burn: circles waited, erupted and were compared")
	f.test_attack = BossSim.Attack.NONE
	_tick(r, 60)
	# A pillar broken over the boss by the host's miner.
	f.frozen = true
	var i: int = 0
	f.set_pillar_hits(i, BossFight.Pillar.hits_per_state() * 3 - 1)
	var below: Vector2i = below_pillar(f, i)
	r.s.local.player.teleport(Arena.spawn_feet(below))
	pal.action = null
	_tick(r, BossFight.DEBRIS_SHOW_TICKS)  # the last swings' marks gone
	f.sim.pos = f.pillars[i].centre() + Vector2(10, -6)  # under it (the host's numbers: its feet within the fall circle)
	var hp_before: int = f.sim.hp
	r.action = swing_at(f.pillars[i].centre())
	var t2: int = 0
	while f.pillars[i].falling < 0 and t2 < 60:
		_tick(r)
		t2 += 1
	r.action = null
	r.s.local.player.teleport(Arena.spawn_feet(below + Vector2i(0, 3)))
	check(f.pillars[i].falling >= 0, "the miner's swing broke it (%d ticks)" % t2)
	var dust_off: int = 0
	var landed_at: int = -1
	for k2: int in 60:
		_tick(r)
		for c4: Client in clients:
			var mp: BossFight.Pillar = _mirror(r, c4).pillars[i]
			if mp.falling != f.pillars[i].falling or mp.fallen != f.pillars[i].fallen:
				dust_off += 1
		if f.pillars[i].fallen and landed_at < 0:
			landed_at = r.s.tick
	check_eq(dust_off, 0, "its dust counted down on both clients as on the host, tick by tick")
	var want: int = maxi(ceili(f.sim.hp_max * Config.BOSS["debris_damage_pct"] / 100.0), 1)
	check(landed_at > 0 and hp_before - f.sim.hp == want and f.sim.exposed(), "the debris landed at %d: %d of %d HP (12%%), exposed" % [
		landed_at, hp_before - f.sim.hp, f.sim.hp_max])
	for c5: Client in clients:
		var nb: NetBoss = c5.s.client.combat.boss
		check(nb.debris_ticks.has(landed_at) and nb.debris_on_boss >= 1, "peer %d: the debris on the host's tick %d (%s)" % [c5.peer, landed_at,
			str(nb.debris_ticks)])
		check(nb.last != null and nb.last.hp == f.sim.hp and nb.last.exposed, "peer %d: the boss's HP after it, exposed" % c5.peer)
		check(c5.dungeon.data.blockers == r.dungeon.data.blockers and not c5.dungeon.data.blockers.has(f.pillars[i].tile),
			"peer %d: the rubble walkable here as on the host" % c5.peer)
		check_eq(looks(_mirror(r, c5)), looks(f), "peer %d: the pillars' looks" % c5.peer)
	# The paladin client's killing blow.
	var won: Dictionary[int, FightRecord] = {}
	for who: NetSession in [r.s, pal.s, arch.s] as Array[NetSession]:
		who.fight_won.connect(func(rec: FightRecord, of: StringName) -> void:
			check(of == BossSim.LEADER and not won.has(who.get_instance_id()), "the leader's fight, told once")
			won[who.get_instance_id()] = rec)
	f.sim.hp = 20
	var pm: NetMember = hm(r, pal)
	var boss_at: Vector2 = f.sim.pos
	pm.player.teleport(boss_at + Vector2(-16, 0))
	_tick(r, 3)
	var t3: int = 0
	var was: Dictionary[int, int] = {pal.peer: 20, arch.peer: 20}
	var whose: Dictionary[int, PackedInt32Array] = {pal.peer: [], arch.peer: []}
	var look: Callable = func() -> void:  # as each sees him struck
		for c7: Client in [pal, arch] as Array[Client]:
			var nc: NetCombat = c7.s.client.combat
			var id: int = c7.s.local.player.get_instance_id()
			nc.bodies[nc.local_slot] = id  # as every frame does (SessionClient)
			var seen: BossSim = _mirror(r, c7).sim
			if seen.hp < was[c7.peer]:
				whose[c7.peer].append(seen.hurt_how if seen.hurt_by == id else -1)
				was[c7.peer] = seen.hp
	while f.sim.alive() and t3 < 300:
		pal.action = swing_at(f.aim_point())
		_tick(r)
		look.call()
		t3 += 1
	pal.action = null
	for k: int in 12:  # past the drawing buffer
		_tick(r)
		look.call()
	check(whose[pal.peer].size() >= 1 and whose[pal.peer].count(HereticSim.Struck.BY_HAND) == whose[pal.peer].size(), "the paladin's machine knows them for his (%s)" % whose[pal.peer])
	check(whose[arch.peer].size() >= 1 and whose[arch.peer].count(-1) == whose[arch.peer].size(), "the archer's for another's (%s)" % whose[arch.peer])
	check(not f.sim.alive() and host_lines(r, "boss killed by=paladin players=3").size() == 1, "the paladin client's blow killed it (%d ticks)" % t3)
	check_eq(r.s.local.player.inventory.count_of(Config.BOSS_RELIC), 1, "the host's miner has one relic")
	var own: FightRecord = won.get(r.s.get_instance_id())
	check(won.size() == 3 and own == f.record, "each of the three hears of the fight, the host its own record (%d)" % won.size())
	for c6: Client in clients:
		var rec: FightRecord = won.get(c6.s.get_instance_id())
		if rec != null:
			var on_host: PackedInt32Array = f.record.by.get(hm(r, c6).player.get_instance_id(), PackedInt32Array())
			var here: PackedInt32Array = rec.by[c6.s.local.player.get_instance_id()]
			var same: bool = here == on_host or on_host.is_empty() and here.count(0) == here.size()
			check(rec.ticks == f.record.ticks and rec.people == 3 and same,
				"peer %d: his own numbers as the host counted them (%s, %s)" % [c6.peer, here, on_host])
		check_eq(c6.s.local.player.inventory.count_of(Config.BOSS_RELIC), 1, "peer %d: one relic in its inventory" % c6.peer)
		check(c6.s.client.progress.boss_defeated, "peer %d: the world's flag" % c6.peer)
		var mf2: BossFight = _mirror(r, c6)
		check(mf2.sim.state == BossSim.State.DEAD and mf2.bolts.is_empty() and mf2.circles.is_empty(), "peer %d: dead, the fire gone" % c6.peer)
	check_eq(host_lines(r, "relic slot=").size(), 3, "three relic lines on the host")
	_tick(r, NetProtocol.boss_death_ticks() + 10)
	check(NetProtocol.boss_of(f, r.s.tick) == null, "dead and lying: no block any more")
	var mf3: BossFight = _mirror(r, pal)
	check(mf3.sim.state == BossSim.State.DEAD and mf3.sim.frame() == BossSim.FRAME_COUNTS[BossSim.Anim.DEATH] - 1,
		"the paladin draws it lying (frame %d)" % mf3.sim.frame())
	_free_rig(r)


## A stun before the blow cancels the attack on the host (M9b's rule, the boss's too): the client stops drawing its telegraph on the host's tick
## (the stop event), the body's attack it may still hold a buffer behind walks on.
func _check_stun_stops_telegraph() -> void:
	var r: Rig = _boss_rig(CLERIC)
	var f: BossFight = r.host.boss_fight()
	var pal: Client = _join(r, 101, PALADIN)
	_down(r, pal, room_feet(f, Vector2i(-1, 1)))
	_tick(r, 2)
	f.test_attack = BossSim.Attack.CLEAVE
	var t: int = 0
	while not (f.sim.state == BossSim.State.ATTACK and f.sim.state_ticks == 10) and t < 400:
		_tick(r)
		t += 1
	check(t < 400 and _mirror(r, pal).sim.state == BossSim.State.ATTACK, "stun: the client draws the cleave's telegraph")
	f.test_attack = BossSim.Attack.NONE
	f.frozen = true
	check(f.stun(60), "stun: it took on the host")
	_tick(r)
	check(f.sim.state != BossSim.State.ATTACK and f.stat("attacks_stunned") == 1, "stun: the host's attack ended before its blow")
	var drawn: int = 0
	for k: int in BossSim.strike_tick(BossSim.Attack.CLEAVE):
		if _mirror(r, pal).sim.state == BossSim.State.ATTACK:
			drawn += 1
		_tick(r)
	check_eq(drawn, 0, "stun: the client drew no more of its telegraph (the stop event)")
	check_eq(pal.s.client.combat.boss.stops, 1, "stun: one stop event")
	_free_rig(r)


## The altar upgrade against a malicious client (run_frame with the host's own state): never seen a relic, seen and gone, a GIVE in a release,
## far from the bench, naming the dungeon, a stale recipe index, while down, at tier 1, spam past the budget: refused with nothing spent.
func _check_upgrade_refusals() -> void:
	var r: Rig = _rig(CLERIC)
	var data: WorldData = r.surface.data
	var bench: Vector2i = data.altar_rect.position + Vector2i(-1, 6)
	put_bench(r, bench)
	var c: Client = await _join_quiet(r, 101, PALADIN, Arena.spawn_feet(bench + Vector2i(1, 1)))
	var m: NetMember = hm(r, c)
	var up: int = Crafting.index_of(Config.ALTAR_UPGRADE)
	var progress: WorldProgress = r.host.world_progress()
	var why: Callable = func(f: NetProtocol.InputFrame, label: String, reason: String) -> void:
		var before: int = m.refused(reason)
		m.op_budget = NetMember.OP_BUDGET_MAX
		r.host.run_frame(m, f)
		check(m.refused(reason) == before + 1 and progress.altar_tier == 0, "%s: refused (%s), tier 0" % [label, reason])
	why.call(craft_frame(Config.MAP_SURFACE, up), "never seen a relic", Crafting.WHY_LOCKED)
	m.player.inventory.add(Config.BOSS_RELIC, 1)
	m.player.inventory.remove(SessionHost.slot_with(m.player.inventory, Config.BOSS_RELIC), 1)
	why.call(craft_frame(Config.MAP_SURFACE, up), "seen and gone", Crafting.WHY_MISSING)
	r.s.give_allowed = false
	var give: NetProtocol.InputFrame = _op(NetProtocol.Op.GIVE, Config.MAP_SURFACE, Vector2i.ZERO)
	give.item_index = ItemDB.index_of(Config.BOSS_RELIC)
	give.count = 1
	why.call(give, "a client's GIVE of a relic in a release", "give off")
	check_eq(m.player.inventory.count_of(Config.BOSS_RELIC), 0, "no relic came of it")
	r.s.give_allowed = true
	m.player.inventory.add(Config.BOSS_RELIC, 2)
	m.player.teleport(Arena.spawn_feet(bench + Vector2i(1, 8)))
	why.call(craft_frame(Config.MAP_SURFACE, up), "eight tiles from the bench", Crafting.WHY_NO_STATION)
	m.player.teleport(Arena.spawn_feet(bench + Vector2i(1, 1)))
	var wrong: int = m.refused(WorldItems.WHY_WRONG_MAP)
	m.op_budget = 0
	r.host.run_frame(m, craft_frame(Config.MAP_DUNGEON, up))
	check(m.refused(WorldItems.WHY_WRONG_MAP) == wrong + 1 and m.op_budget == 0 and progress.altar_tier == 0,
		"naming the dungeon from the surface: wrong map, no budget spent")
	why.call(craft_frame(Config.MAP_SURFACE, Crafting.recipes().size()), "a stale recipe index", Crafting.WHY_BAD_RECIPE)
	check_eq(m.player.inventory.count_of(Config.BOSS_RELIC), 2, "both relics kept so far")
	m.player.take_hit(Config.PLAYER_HP_MAX)
	why.call(craft_frame(Config.MAP_SURFACE, up), "while down", SessionHost.WHY_DOWN)
	m.player.revive_now()
	m.op_budget = NetMember.OP_BUDGET_MAX
	r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, up))
	check(progress.altar_tier == 1 and m.player.inventory.count_of(Config.BOSS_RELIC) == 1, "at the bench with a relic: tier 1, one relic spent")
	var tier_past: int = m.refused(Crafting.WHY_TIER_PAST)
	var rate: int = m.refused("rate")
	m.op_budget = NetMember.OP_BUDGET_MAX
	for k: int in 20:
		r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, up))
	check(m.refused(Crafting.WHY_TIER_PAST) - tier_past == Config.NET_OP_BURST and m.refused("rate") - rate == 20 - Config.NET_OP_BURST
		and m.player.inventory.count_of(Config.BOSS_RELIC) == 1 and progress.altar_tier == 1,
		"twenty more in one burst: %d refused at tier 1, the rest past the budget, nothing spent" % Config.NET_OP_BURST)
	_free_rig(r)


## The raised altar's picture (tier 1: layout.json `altars`), as SessionHost.altar_picture names it.
static func raised_picture() -> String:
	return str(Village.layout(Village.Kind.OAK).altars["1"]["base"])


## A client crafts the upgrade at a relic bench through its own input: the host raises the tier and every machine draws the raised altar and the 9-tile
## light from the host's number; the host's numbers (its light rule, its spawn tiles, a field tile in the ring) follow; a second client's relic at
## tier 1 is refused and kept.
func _check_upgrade_flow() -> void:
	var r: Rig = _rig(CLERIC)
	var data: WorldData = r.surface.data
	var bench: Vector2i = data.altar_rect.position + Vector2i(-1, 6)
	put_bench(r, bench)
	var pal: Client = _join(r, 101, PALADIN, Arena.spawn_feet(bench + Vector2i(1, 1)))
	var arch: Client = _join(r, 102, ARCHER, Arena.spawn_feet(bench + Vector2i(3, 1)))
	var clients: Array[Client] = [pal, arch]
	var spawn_before: int = r.host.arenas[Config.MAP_SURFACE].spawn_cells.size()
	for c: Client in clients:
		hm(r, c).player.inventory.add(Config.BOSS_RELIC, 1)
		hm(r, c).inventory_dirty = true
	_tick(r, 4)
	check(Crafting.unlocked(Crafting.recipe(Config.ALTAR_UPGRADE), pal.s.local.player.inventory), "the paladin client sees the recipe unlocked")
	var ring: Vector2 = data.altar_center_px() + Vector2(8.0 * Config.TILE, 0)
	check(not SafeZone.for_world(data).is_in_safe_zone(ring), "8 tiles off: outside the light at tier 0")
	pal.action = NetBot.Action.new()
	pal.action.op = Main.craft_request(Crafting.index_of(Config.ALTAR_UPGRADE))
	_tick(r, 4)
	pal.action = null
	_tick(r, 2)
	var progress: WorldProgress = r.host.world_progress()
	check_eq(progress.altar_tier, 1, "the host raised the tier")
	check(host_lines(r, "altar tier=1 radius_tiles=9 radius_px=144").size() == 1, "logged with the host's numbers (%s)" % str(host_lines(r, "altar")))
	check_eq(hm(r, pal).player.inventory.count_of(Config.BOSS_RELIC), 0, "its relic spent on the host")
	check(r.surface.safe_zone.radius == 144.0 and r.surface.altar.tier == 1 and SessionHost.altar_picture(r.surface) == raised_picture(),
		"the host draws the raised altar and the 9-tile light")
	check(SafeZone.for_world(data).is_in_safe_zone(ring) and Farming.in_light(data, Aim.feet_cell(ring)), "the host's light rule takes the ring")
	var spawn_after: int = r.host.arenas[Config.MAP_SURFACE].spawn_cells.size()
	check(spawn_after <= spawn_before, "the host's spawn tiles worked out again (%d -> %d)" % [spawn_before, spawn_after])
	var host_light: int = r.host._light_width()
	check_eq(host_light, 290, "the host's light texture 290 texels")
	for c2: Client in clients:
		var cs: SessionClient = c2.s.client
		check(cs.progress.altar_tier == 1 and cs.tier_changes == 1, "peer %d: tier 1 from the world message" % c2.peer)
		check(c2.surface.safe_zone.radius == 144.0 and c2.surface.altar.tier == 1 and SessionHost.altar_picture(c2.surface) == raised_picture(),
			"peer %d: the raised altar and the 9-tile light" % c2.peer)
		check_eq(cs._light_width(), host_light, "peer %d: the light's texture = the host's" % c2.peer)
		check_eq(c2.surface.data.content_hash(), data.content_hash(), "peer %d: the surface = the host's (the tier in its hash)" % c2.peer)
		check(SafeZone.for_world(c2.surface.data).is_in_safe_zone(ring), "peer %d: the ring in its light too" % c2.peer)
	check_eq(pal.s.local.player.inventory.count_of(Config.BOSS_RELIC), 0, "the paladin's own inventory: the relic gone")
	for c3: Client in [pal, arch] as Array[Client]:
		check_eq(Crafting.shown_recipes(Crafting.RELIC, c3.s.local.player.inventory, c3.s.client.progress).has(Crafting.recipe(Config.ALTAR_UPGRADE)), c3 == arch,
			"peer %d: no row of it any more, but for who has a relic yet" % c3.peer)
	arch.action = NetBot.Action.new()
	arch.action.op = Main.craft_request(Crafting.index_of(Config.ALTAR_UPGRADE))
	_tick(r, 4)
	arch.action = null
	_tick(r, 2)
	check(hm(r, arch).refused(Crafting.WHY_TIER_PAST) == 1 and arch.s.local.player.inventory.count_of(Config.BOSS_RELIC) == 1
		and progress.altar_tier == 1, "the archer's at tier 1: refused, its relic kept")
	_free_rig(r)


## 2-3 (● gameplay-design §7 R79): a client raises a tier-1 altar with the saint's relic: the corruption at the new light's edge goes on the host and
## on the client standing on the surface, as edits (flashed there, the ring shown); one in the dungeon gets the tier at once and the clean land
## with the surface when it comes up; a joiner has both. Refused and kept: the saint's relic at tier 0, the altar being carried.
func _check_upgrade2_flow() -> void:
	var r: Rig = _rig(CLERIC)
	var data: WorldData = r.surface.data
	var bench: Vector2i = data.altar_rect.position + Vector2i(-1, 6)
	put_bench(r, bench)
	var mid: Vector2i = Aim.feet_cell(data.altar_center_px())
	var ash: Array[Vector2i] = []
	for x: int in range(10, 18):
		for y: int in range(-6, 7):
			var c0: Vector2i = mid + Vector2i(x, y)
			if data.terrain_at(c0) == Terrain.GRASS and data.can_set_terrain(c0, Terrain.ASH):
				r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c0, 1), Config.MAP_SURFACE)
				r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c0, Terrain.ASH), Config.MAP_SURFACE)
				ash.append(c0)
	var pal: Client = _join(r, 101, PALADIN, Arena.spawn_feet(bench + Vector2i(1, 1)))
	var arch: Client = _join(r, 102, ARCHER, Arena.spawn_feet(bench + Vector2i(3, 1)))
	_down(r, arch, r.dungeon.arrival_point())
	var m: NetMember = hm(r, pal)
	m.player.inventory.add(Config.SAINT_RELIC, 1)
	m.inventory_dirty = true
	_tick(r, 4)
	var up: int = Crafting.index_of(Config.ALTAR_UPGRADE2)
	var progress: WorldProgress = r.host.world_progress()
	m.op_budget = NetMember.OP_BUDGET_MAX
	r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, up))
	check(m.refused(Crafting.WHY_TIER_LOW) == 1 and progress.altar_tier == 0 and m.player.inventory.count_of(Config.SAINT_RELIC) == 1,
		"the saint's relic at tier 0: refused, kept")
	progress.raise_altar()
	r.host._altar_raised(m, Crafting.recipe(Config.ALTAR_UPGRADE), Crafting.Outcome.new())
	_tick(r, 4)
	var was: Rect2i = data.altar_rect
	data.altar_rect = Rect2i()  # as while it is carried
	m.op_budget = NetMember.OP_BUDGET_MAX
	r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, up))
	data.altar_rect = was
	check(m.refused(Crafting.WHY_ALTAR_CARRIED) == 1 and progress.altar_tier == 1 and m.player.inventory.count_of(Config.SAINT_RELIC) == 1,
		"the altar carried: refused, kept")
	var want: Array[Vector2i] = CorruptionSpread.cleanse_cells(data, 2)
	var before: int = Purify.corrupted_count(data)
	var flashes: int = pal.s.client.purify_flashes
	var bad: int = pal.s.bad_messages + arch.s.bad_messages
	check(want.size() > 40 and want.size() < ash.size(), "some of the %d ash tiles in the new light's reach (%d)" % [ash.size(), want.size()])
	var told: Array[Array] = []
	for w: GameWorld in [r.surface, pal.surface]:
		w.altar_raised.connect(func(tier: int, cleansed: int) -> void: told.append([tier, cleansed]))
	pal.s.logged.clear()
	var edits_before: int = r.s.log_for(Config.MAP_SURFACE).size()
	pal.action = NetBot.Action.new()
	pal.action.op = Main.craft_request(up)
	_tick(r, 4)
	pal.action = null
	_tick(r, 4)
	check(progress.altar_tier == 2 and m.player.inventory.count_of(Config.SAINT_RELIC) == 0, "at tier 1: raised, the relic spent")
	check(before - Purify.corrupted_count(data) == want.size() and CorruptionSpread.cleanse_cells(data, 2).is_empty(), "the host's land is clean")
	check(host_lines(r, "cleanse ").size() == 1 and host_lines(r, "altar tier=2 radius_tiles=12 radius_px=192").size() == 1, "logged as one line each")
	check(pal.s.client.progress.altar_tier == 2 and pal.surface.safe_zone.radius == 192.0 and pal.surface.altar.tier == 2, "the client: tier 2, 12 tiles")
	check_eq(pal.surface.data.content_hash(), data.content_hash(), "its surface = the host's")
	var sent: int = r.s.log_for(Config.MAP_SURFACE).size() - edits_before
	var listed: int = 0
	var rest: PackedStringArray = []
	for line: String in pal.s.logged:
		listed += 1 if line.begins_with("edit ") else 0
		if line.begins_with("edits "):
			rest.append(line)
	check(sent > SessionClient.EDIT_LINES_PER_TICK and listed == SessionClient.EDIT_LINES_PER_TICK, "%d edits in a tick: %d with a line each" % [sent, listed])
	check_eq(rest, PackedStringArray(["edits unlisted=%d map=0 index=%d world=%s" % [sent - listed, edits_before + sent - 1, data.content_hash().left(12)]]),
		"the others as one, the client's surface the host's")
	check(pal.s.client.purify_flashes - flashes == want.size() and pal.surface.raise_view != null, "its tiles flashed and the ring ran there")
	check(r.surface.raise_view != null, "and on the host's screen")
	check_eq(told, [[2, want.size()], [2, want.size()]], "both HUDs are told the tier and the tiles cleansed")
	check(arch.s.client.progress.altar_tier == 2 and pal.s.bad_messages + arch.s.bad_messages == bad, "the one below: the tier, no edit it cannot place")
	r.host.move_to_map(hm(r, arch), Config.MAP_SURFACE)
	for i: int in 8 + r.delay:
		_tick(r)
	check_eq(arch.surface.data.content_hash(), data.content_hash(), "up again: the host's clean surface")
	var late: Client = _join(r, 104, MINER)
	check(late.s.client.progress.altar_tier == 2 and late.surface.data.content_hash() == data.content_hash() and late.surface.raise_view == null,
		"a joiner after it: tier 2 and the clean land, no ring")
	# silver at the anvil, whatever the tier: made and worn by a client
	for x2: int in Config.ANVIL_FOOTPRINT.x:
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, bench + Vector2i(1 + x2, 3), WorldData.PLACEABLE_ANVIL), Config.MAP_SURFACE)
	m.player.inventory.add(&"ore_silver", 6)
	m.player.teleport(Arena.spawn_feet(bench + Vector2i(1, 2)))
	for k: int in 6:
		m.op_budget = NetMember.OP_BUDGET_MAX
		r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, Crafting.index_of(&"ingot_silver")))
	m.op_budget = NetMember.OP_BUDGET_MAX
	r.host.run_frame(m, craft_frame(Config.MAP_SURFACE, Crafting.index_of(&"armor_t2")))
	var slot: int = SessionHost.slot_with(m.player.inventory, &"armor_t2")
	check(slot >= 0 and m.player.inventory.count_of(&"ore_silver") == 0, "a client's silver armour at the host's anvil")
	check_eq(Gear.equip(m.player.inventory, slot), "", "worn")
	_tick(r, 4)
	check(pal.s.local.player.inventory.armor != null and pal.s.local.player.inventory.armor.id == &"armor_t2", "its own machine has it on")
	_free_rig(r)


## Late joiners: one entering the dungeon mid-fight (an attack under way, bolts in the air, circles waiting, a pillar's dust coming down) draws
## them where the host has them; one joining after the kill and the upgrade has the tier and the flag on its welcome and the rubble and the
## lying boss when it goes down.
func _check_boss_late_join() -> void:
	var r: Rig = _boss_rig(MINER)
	var f: BossFight = r.host.boss_fight()
	var pal: Client = _join(r, 101, PALADIN)
	_down(r, pal, room_feet(f, Vector2i(-2, 1)))
	r.s.local.player.teleport(room_feet(f, Vector2i(2, -1)))
	_tick(r, 2)
	f.test_attack = BossSim.Attack.VOLLEY
	var t: int = 0
	while f.bolts.is_empty() and t < 400:
		_tick(r)
		t += 1
	var players: Array[Player] = r.host.players_on(Config.MAP_DUNGEON)
	f.begin_attack(BossSim.Attack.BURN, players[0], players)  # its circles now, the bolts still in the air (the host's to decide)
	f.test_attack = BossSim.Attack.NONE
	f.set_pillar_hits(1, BossFight.Pillar.hits_per_state() * 3 - 1)
	f.blow(1, r.s.local.player.get_instance_id(), true)
	_tick(r)
	check(not f.bolts.is_empty() and not f.circles.is_empty() and f.pillars[1].falling >= 0, "mid-fight: bolts, circles and dust (%d, %d, %d)" % [
		f.bolts.size(), f.circles.size(), f.pillars[1].falling])
	var late: Client = _join(r, 104, ARCHER)
	_down(r, late, room_feet(f, Vector2i(-3, 2)))
	var mf: BossFight = _mirror(r, late)
	var same: bool = mf.bolts.size() == f.bolts.size() and mf.circles.size() == f.circles.size()
	for j: int in mini(mf.bolts.size(), f.bolts.size()):
		same = same and mf.bolts[j].pos.distance_to(f.bolts[j].pos) <= BOLT_BOUND_PX
	for j2: int in mini(mf.circles.size(), f.circles.size()):
		same = same and mf.circles[j2].age == f.circles[j2].age
	check(same, "the late arrival draws the host's bolts (%d) and circles (%d)" % [f.bolts.size(), f.circles.size()])
	check(mf.pillars[1].falling == f.pillars[1].falling and looks(mf) == looks(f), "and the pillar's dust (%d) and looks" % f.pillars[1].falling)
	check(late.s.client.combat.boss.last != null and late.s.client.combat.boss.last.hp == f.sim.hp, "and the boss's body from the keyframe")
	if f.sim.state == BossSim.State.ATTACK:
		check(mf.sim.state == BossSim.State.ATTACK and mf.sim.state_ticks == f.sim.state_ticks, "and the attack under way")
	# Kill it, upgrade, then a joiner after both.
	f.test_attack = BossSim.Attack.NONE
	f.frozen = true
	_tick(r, 60)
	f.hit(f.sim.hp, r.s.local.player.get_instance_id())
	_tick(r, NetProtocol.boss_death_ticks() + 10)
	var relic_holder: NetMember = hm(r, pal)
	check_eq(relic_holder.player.inventory.count_of(Config.BOSS_RELIC), 1, "the paladin got its relic")
	var progress: WorldProgress = r.host.world_progress()
	progress.raise_altar()
	r.host._altar_raised(relic_holder, Crafting.recipe(Config.ALTAR_UPGRADE), Crafting.Outcome.new())
	_tick(r, 3)
	var after: Client = _join(r, 105, CLERIC)
	check(after.s.client.progress.altar_tier == 1 and after.s.client.progress.boss_defeated, "a joiner after both: tier 1 and the flag on its welcome")
	check(after.surface.safe_zone.radius == 144.0 and SessionHost.altar_picture(after.surface) == raised_picture() and after.s.client._light_width() == 290,
		"the raised altar and the 9-tile light from its snapshot")
	check_eq(after.surface.data.content_hash(), r.surface.data.content_hash(), "its surface = the host's")
	_down(r, after, r.dungeon.arrival_point())
	var mf2: BossFight = _mirror(r, after)
	check(mf2.sim.state == BossSim.State.DEAD and looks(mf2) == looks(f) and after.dungeon.data.blockers == r.dungeon.data.blockers,
		"going down: the boss lying dead, the pillars as the host's (%s), blocking as the host's" % looks(mf2))
	check(after.s.client.combat.boss.last == null, "no body sent: it rests")
	_free_rig(r)


## Who comes to a fight that goes on, and who comes back to it, is shown it as it is: till the host's first word there is no boss to watch and nothing is drawn
## (NetCombat.known). He saw it asleep and whole for a frame, and then heard it wake, struck by nobody for all it had lost, and turn.
func _check_comes_to_a_fight() -> void:
	var r: Rig = _boss_rig(MINER)
	r.delay = 3
	var f: BossFight = r.host.boss_fight()
	var c: Client = _join(r, 101, PALADIN)
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	f.frozen = true
	f.wake([r.s.local.player, hm(r, c).player] as Array[Player])
	f.hit(f.sim.hp - BossSim.hp_of(f.id, 1) / 2, r.s.local.player.get_instance_id())
	_tick(r, 60)
	check(f.sim.awake() and f.sim.phase == 2 and f.sim.hp_max > BossSim.hp_of(f.id, 1), "setup: awake, for two, down to half of what it has for one")
	for again: bool in [false, true] as Array[bool]:
		r.host.move_to_map(hm(r, c), Config.MAP_DUNGEON)
		hm(r, c).player.teleport(room_feet(f, Vector2i(-2, 1)))
		sfx.played.clear()
		var first: BossFight = null
		var before: int = 0
		for i: int in 40:
			_tick(r)
			for m: Array in r.down:  # his map comes first, and a frame or two later what goes on there
				var due: int = m[0]
				var kind: String = m[2]
				if kind.begins_with("enem") and i < 12 and due < r.s.tick + r.delay + 3:
					m[0] = due + 3
			c.s.client.clock.known = true
			c.s.client.clock.offset = -float(r.delay)
			c.s.client.draw_others(float(r.s.tick))
			var seen: BossFight = c.s.bots.boss_here() if c.s.local.map_id == Config.MAP_DUNGEON else null
			if first == null and seen != null:
				first = seen
				check(seen.sim.awake() and [seen.sim.hp, seen.sim.hp_max, seen.sim.phase] == [f.sim.hp, f.sim.hp_max, 2], "the first there is to be watched, as the host has it (again: %s): %s %d/%d" % [again,
					BossSim.STATE_NAMES[seen.sim.state], seen.sim.hp, seen.sim.hp_max])
			elif c.s.local.map_id == Config.MAP_DUNGEON:
				before += int(first == null)
		check(first != null and before > 0, "and before it there was none, for %d frames" % before)
		for ev: StringName in [&"boss_wake", &"boss_hit", &"boss_phase"] as Array[StringName]:
			check_eq(sfx.played.get(ev, 0), 0, "nothing heard of what was before he came (again: %s): %s" % [again, ev])
		f.hit(10, r.s.local.player.get_instance_id())
		for i: int in 20:
			_tick(r)
			c.s.client.draw_others(float(r.s.tick))
		check_eq(sfx.played.get(&"boss_hit", 0), 1, "the next blow is heard")
		r.host.move_to_map(hm(r, c), Config.MAP_SURFACE)
		_tick(r, 12)
	_free_rig(r)


## The world message says which boss is called back and who paid for it: a client's mirror fight follows it whichever came first, the mirror or the
## message: the dead boss stands asleep in its room again on every machine (the payments themselves: tests/test_net_call.gd).
func _check_called_boss() -> void:
	var r: Rig = _boss_rig(MINER)
	var f: BossFight = r.host.boss_fight()
	var first: Client = _join(r, 101, PALADIN)
	_down(r, first, r.dungeon.arrival_point())
	f.frozen = true
	_tick(r, 4)
	f.wake(r.host.players_on(Config.MAP_DUNGEON))  # its HP is for the two here from now on
	_tick(r, 2 * r.delay + 4)
	check(f.sim.awake() and f.record != null, "setup: awake a while, called by nobody")
	f.hit(f.sim.hp, r.s.local.player.get_instance_id())
	_tick(r, NetProtocol.boss_death_ticks() + 10)
	var mf: BossFight = _mirror(r, first)
	var c: SessionClient = first.s.client
	if not check(f.defeated() and mf != null and mf.sim.state == BossSim.State.DEAD and not f.called and not mf.called and c.hour != null,
			"setup: killed, drawn dead on the client, nobody called (%s, %s, %s)" % [f.defeated(), mf != null and mf.sim.state == BossSim.State.DEAD, c.hour != null]):
		_free_rig(r)
		return
	check(r.host.called_bits() == 0 and c.hour.called == 0 and c.hour.paid == PackedInt32Array([0, 0, 0]), "and the world message said so")
	_tick(r, 2 * r.delay + 4)
	var msgs: int = c.tally_msgs
	_tick(r, 2 * r.delay + 4)
	check_eq(c.tally_msgs, msgs, "nothing changes: no world message")
	f.call_back()
	check(f.called and f.sim.state == BossSim.State.SLEEP and r.host.called_bits() == 1 << WorldProgress.BOSS_LEADER, "called back in a session: it sleeps in its room")
	_tick(r, 2 * r.delay + 4)
	check(c.tally_msgs == msgs + 1 and c.hour.called == 1 and c.hour.called_at(WorldProgress.BOSS_LEADER) and not c.hour.called_at(WorldProgress.BOSS_SAINT),
		"one world message says so (%d, %d)" % [c.tally_msgs - msgs, c.hour.called])
	check(c.combat.arena.boss == mf and mf.called and _waits(_mirror(r, first), f) and _mirror(r, first).pillars.all(func(p: BossFight.Pillar) -> bool: return p.whole()),
		"the mirror that was there follows: asleep, whole, its pillars standing (%s %d)" % [BossSim.STATE_NAMES[mf.sim.state], mf.sim.hp])
	check(r.host.world_progress().set_paid(WorldProgress.BOSS_LEADER, 0x09), "setup: the call paid for by two classes")
	_tick(r, 2 * r.delay + 4)
	check(c.tally_msgs == msgs + 2 and c.hour.paid == PackedInt32Array([0x09, 0, 0]) and c.progress.paid == PackedInt32Array([0x09, 0, 0])
		and c.progress.heard_calls == 1 and mf.called, "who paid: one message more, kept in the client's progress (%s)" % [c.progress.paid])
	# The message first, the mirror after it: a joiner is told on the surface and then goes down.
	var late: Client = _join(r, 104, ARCHER)
	_tick(r, 2 * r.delay + 4)
	var lc: SessionClient = late.s.client
	if check(lc.hour != null and lc.hour.called == 1 and lc.progress.paid == PackedInt32Array([0x09, 0, 0]), "a joiner is told both with its welcome"):
		check(lc.combat == null or lc.combat.arena.boss == null, "(on the surface it has no mirror fight)")
		_down(r, late, r.dungeon.arrival_point())
		var late_mf: BossFight = _mirror(r, late)
		check(late_mf != null and late_mf.called and _waits(late_mf, f), "going down, its new mirror sleeps in its room")
		# A mirror made anew takes the call from the last message at once: the message that follows a map entry is still on its way then.
		var told: int = lc.tally_msgs
		lc._combat_on(Config.MAP_DUNGEON, late.dungeon)
		var anew: BossFight = lc.combat.arena.boss
		check(anew != null and anew != late_mf and anew.called and lc.tally_msgs == told and _waits(anew, f), "its mirror made anew sleeps there before any message comes")
	# Awake: a vow may be on it now, so each guest there hears what he does in it, he alone; of the first fight, which nobody called, he did not.
	var me: int = first.s.local.player.get_instance_id()
	check_eq([_words(c, "fight"), _words(c, "fight_on"), c.combat.fights_on.size()], [2, 0, 0], "the first: its win alone, a row for each of the two")
	f.wake(r.host.players_on(Config.MAP_DUNGEON))
	_tick(r, 2 * r.delay + 4)
	var heard: FightRecord = c.combat.fight_on(WorldProgress.BOSS_LEADER, me)
	check(heard != null and heard.of(me, FightRecord.Did.BLOWS) == 0 and _words(c, "fight_on") == 1, "awake: told of nothing yet (%s)" % [c.combat.skill_events])
	hm(r, first).player.take_hit(1)
	f.record.add(hm(r, first).player.get_instance_id(), FightRecord.Did.DAMAGE, 5)
	_tick(r, 2 * r.delay + 4)
	heard = c.combat.fight_on(WorldProgress.BOSS_LEADER, me)
	check(heard != null and [heard.of(me, FightRecord.Did.BLOWS), heard.of(me, FightRecord.Did.NEAR), _words(c, "fight_on")] == [1, 0, 2], "a blow taken: told once (%s)" % [c.combat.skill_events])
	f.record.add(hm(r, first).player.get_instance_id(), FightRecord.Did.NEAR)
	_tick(r, 2 * r.delay + 4)
	heard = c.combat.fight_on(WorldProgress.BOSS_LEADER, me)
	check(heard != null and [heard.of(me, FightRecord.Did.BLOWS), heard.of(me, FightRecord.Did.NEAR), _words(c, "fight_on")] == [1, 1, 3], "and one slipped past: told once (%s)" % [c.combat.skill_events])
	f.record.add(hm(r, first).player.get_instance_id(), FightRecord.Did.DAMAGE, 5)
	var others: FightRecord = lc.combat.fight_on(WorldProgress.BOSS_LEADER, late.s.local.player.get_instance_id())
	check(others != null and others.by.size() == 1 and others.of(late.s.local.player.get_instance_id(), FightRecord.Did.BLOWS) == 0 and _words(lc, "fight_on") == 1,
		"the other guest hears of himself only")
	var limit: int = Vow.number(&"stepped_aside", "ticks", PALADIN)
	f.record.ticks = limit - 2
	_tick(r, 2 * r.delay + 20)
	heard = c.combat.fight_on(WorldProgress.BOSS_LEADER, me)
	check(heard != null and heard.ticks == limit + 1 and _words(c, "fight_on") == 4, "the tick after a vow's whole time: told, once (%d of %d, %s)" % [heard.ticks if heard != null else -1, limit, c.combat.skill_events])
	# Killed: dead on both, one who had not a body of the fight too.
	f.hit(f.sim.hp, r.s.local.player.get_instance_id())
	_tick(r, NetProtocol.boss_death_ticks() + 2 * r.delay + 10)
	check(c.hour.called == 0 and c.hour.paid == PackedInt32Array([0, 0, 0]) and c.progress.heard_calls == 0 and not mf.called and _mirror(r, first).sim.state == BossSim.State.DEAD
		and lc.combat != null and not lc.combat.arena.boss.called and _mirror(r, late).sim.state == BossSim.State.DEAD, "killed again: dead on every machine, the payments gone")
	check_eq([_words(c, "fight"), _words(c, "fight_on"), c.combat.fights_on.size()], [2 + 3, 4, 0], "the win, a row for each of the three, ends what was told")
	# The call and its end heard with no body between (every batch of the fight lost), then a body of the first death come late.
	var nb: NetBoss = lc.combat.boss
	nb.on_called(true)
	check(nb.last.state == BossSim.State.SLEEP, "called: asleep")
	nb.on_called(false)
	check(nb.last.state == BossSim.State.DEAD, "called no more: dead")
	nb.on_called(true)
	for since: int in [5, 0]:
		var dying: NetProtocol.BossState = NetProtocol.BossState.new()
		dying.state = BossSim.State.DEAD
		dying.since = since
		dying.hp_max = 100
		nb.on_body(nb.last_tick, dying)
		nb.on_rest(nb.last_tick)
		check(nb.last.state == BossSim.State.SLEEP, "a late body (%d) of the death before the call: asleep all the same" % since)
	nb.on_called(false)
	# What a file whose BOS3 says "killed" gives a host's progress (no map has a third boss yet): the clients are told.
	var hp: WorldProgress = r.host.world_progress()
	hp.boss3_defeated = true
	hp.revision += 1
	_tick(r, 2 * r.delay + 4)
	check(c.tally_msgs == msgs + 4 and c.hour.third_defeated and c.progress.boss3_defeated and lc.progress.boss3_defeated and c.progress.boss_defeated
		and not c.progress.boss2_defeated, "the third boss killed: a message, kept in each client's progress (%s)" % c.progress.describe())
	check_eq(c.bad_tally + lc.bad_tally, 0, "no world message was refused")
	_free_rig(r)


## Traffic while two players fight the boss for 10 s (its own attacks, the client's sword): what one client gets per second, against the
## README's bound; and a boss lying dead sends nothing.
## Where the relic the altar still wants is, on a map a guest is not on: the host says so, as it changes, and to who comes late.
func _check_relic_told() -> void:
	for id: StringName in Config.ALTAR_UPGRADE_FROM:
		var r_id: StringName = Crafting.recipe(id).inputs[0].item
		check_eq(WorldProgress.RELIC_FROM[WorldProgress.RELICS.find(r_id)], Config.ALTAR_UPGRADE_FROM[id], "%s raises from the tier of its upgrade" % r_id)
	var r: Rig = _boss_rig(MINER)
	var below: Client = _join(r, 101, PALADIN)
	_down(r, below, r.dungeon.arrival_point())
	var up: Client = _join(r, 102, ARCHER)
	var wait: int = SessionHost.RELICS_LOOK_TICKS + 2 * r.delay + 4
	_tick(r, wait)
	var msgs: int = below.s.client.tally_msgs
	check_eq([below.s.relic_at(Config.BOSS_RELIC), r.s.relic_at(Config.BOSS_RELIC)], [0, 0], "nowhere yet")
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[3] = ItemStack.new(Config.BOSS_RELIC, 1, ItemDB.Grade.NONE)
	r.surface.data.chests[Vector2i(3, 3)] = chest
	_tick(r, wait)
	check_eq([below.s.relic_at(Config.BOSS_RELIC), up.s.relic_at(Config.BOSS_RELIC), r.s.relic_at(Config.BOSS_RELIC), below.s.relic_at(Config.SAINT_RELIC)],
		[WorldProgress.RELIC_STORED, WorldProgress.RELIC_STORED, WorldProgress.RELIC_STORED, 0], "in a chest up there: all three know, below too")
	check_eq(below.s.client.tally_msgs, msgs + 1, "by one world message")
	chest.slots[3] = null
	var d: WorldData = r.dungeon.data
	var lying: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), Config.BOSS_RELIC, 1, 0, Vector2i(r.dungeon.arrival_point()))
	d.drops[lying.id] = lying
	_tick(r, wait)
	check_eq([up.s.relic_at(Config.BOSS_RELIC), below.s.relic_at(Config.BOSS_RELIC)], [WorldProgress.RELIC_LIES, WorldProgress.RELIC_LIES], "on the ground below: who is up there knows")
	var late: Client = _join(r, 104, "cleric")
	_tick(r, 2 * r.delay + 4)
	check_eq(late.s.relic_at(Config.BOSS_RELIC), WorldProgress.RELIC_LIES, "and who comes late")
	r.host.world_progress().raise_altar()
	_tick(r, wait)
	check_eq([up.s.relic_at(Config.BOSS_RELIC), r.s.relic_at(Config.BOSS_RELIC)], [0, 0], "the altar raised: a spare one is nobody's errand")
	_free_rig(r)


func _check_boss_traffic() -> void:
	var r: Rig = _boss_rig(MINER)
	var f: BossFight = r.host.boss_fight()
	var pal: Client = _join(r, 101, PALADIN)
	_down(r, pal, room_feet(f, Vector2i(-1, 1)))
	r.s.local.player.teleport(room_feet(f, Vector2i(2, 1)))
	_tick(r, 2)
	r.bytes_by_kind.clear()
	var ticks: int = 600
	for k: int in ticks:
		if k % 90 == 0:
			hm(r, pal).player.vitals.hp = Config.PLAYER_HP_MAX  # keep it up (the test's, not the fight's)
			r.s.local.player.vitals.hp = Config.PLAYER_HP_MAX
		pal.action = swing_at(f.aim_point())
		_tick(r)
	pal.action = null
	var sec: float = ticks * Config.NET_TICK
	var enemy_bps: float = (r.bytes_by_kind.get("enemies", 0) + r.bytes_by_kind.get("enemy_key", 0)) / sec / 2.0
	var shots_bps: float = r.bytes_by_kind.get("shots", 0) / sec / 2.0
	note("boss fight traffic, one client: enemies %.0f B/s, events %.0f B/s (attacks %d, bolts %d, circles %d over %.0f s)" % [enemy_bps,
		shots_bps, f.stat("attacks"), f.stat("bolts"), f.stat("eruptions"), sec])
	check(enemy_bps > 0.0 and enemy_bps <= FIGHT_ENEMY_MAX_BPS, "the boss's batches within %.0f B/s (%.0f)" % [FIGHT_ENEMY_MAX_BPS, enemy_bps])
	check(shots_bps <= FIGHT_EVENTS_MAX_BPS, "its events within %.0f B/s (%.0f)" % [FIGHT_EVENTS_MAX_BPS, shots_bps])
	f.frozen = true
	f.hit(f.sim.hp, hm(r, pal).player.get_instance_id())
	_tick(r, NetProtocol.boss_death_ticks() + 40)
	r.bytes_by_kind.clear()
	_tick(r, 300)
	check_eq(r.bytes_by_kind.get("enemies", 0) + r.bytes_by_kind.get("enemy_key", 0) + r.bytes_by_kind.get("shots", 0), 0,
		"a boss lying dead with two standing players: nothing sent in 300 ticks")
	_free_rig(r)


## A version 13 hello is refused (and a 15). M13b: v15 is this build's: 13, 14 and 16 are refused. 2-2c: v16 is: 14, 15 and 17 are. R79: v17 is: 15, 16 and 18 are.
## 2-4a: the two before this build's (WIRE_VERSION) and the next.
func _check_v13_refused() -> void:
	var r: Rig = _rig(CLERIC)
	for v: int in [WIRE_VERSION - 2, WIRE_VERSION - 1, WIRE_VERSION + 1]:
		var peer: int = 160 + v
		r.host.on_hello(peer, NetProtocol.encode_hello(NetProtocol.class_index(PALADIN), v))
		var msgs: Array[Array] = r.s.take_for(peer)
		var why: String = ""
		if msgs.size() == 1:
			var payload: PackedByteArray = msgs[0][2]
			why = NetProtocol.decode_refusal(payload)
		check(msgs.size() == 1 and str(msgs[0][1]) == "refused" and why == "version" and member_of_peer(r, peer) == null,
			"a version %d hello: refused (%s), no member" % [v, why])
	_free_rig(r)


# --- M12c-fix: the relics at a leave or a map change in the kill's tick ---------------------------------------------------------------

## The member's relics (slot order): [slot, map, count].
static func relics_by_slot(r: Rig) -> Array:
	var out: Array = []
	for slot: int in r.s.slots():
		out.append([slot, r.s.members[slot].map_id, r.s.members[slot].player.inventory.count_of(Config.BOSS_RELIC)])
	return out


## Whether `pl`'s action lands on the next frame it runs.
static func impact_next(pl: Player) -> bool:
	return pl.action_anim >= 0 and pl.action_tick + 1 == Player.impact_tick_of(pl.action_item, pl.action_anim)


## The review's probe P1b: the host (a cleric) on the surface; an archer (slot 1) and a paladin (slot 2) in the room. The archer leaves in the
## poll right before the tick the paladin's swing lands (SessionHost.tick runs the members' frames before the arenas' step, and the leaver's
## Player was freed in on_peer_disconnected): the paladin still gets its relic, on the host and in its own inventory.
func _check_relics_at_a_leave() -> void:
	var r: Rig = _rig(CLERIC)
	var f: BossFight = r.host.boss_fight()
	f.frozen = true
	var arch: Client = _join(r, 101, ARCHER)
	var pal: Client = _join(r, 102, PALADIN)
	_down(r, arch, room_feet(f, Vector2i(-2, 1)))
	_down(r, pal, room_feet(f, Vector2i(2, 1)))
	_tick(r, 3)
	var pm: NetMember = hm(r, pal)
	pm.player.teleport(f.sim.pos + Vector2(-16, 0))
	_tick(r, 3)
	check(f.sim.awake(), "leave: awake")
	f.sim.hp = 1
	pal.action = swing_at(f.aim_point())
	var t: int = 0
	while t < 60 and not impact_next(pm.player):
		_tick(r)
		t += 1
	check(f.sim.alive() and impact_next(pm.player), "leave: one tick before the paladin's blow (%d ticks)" % t)
	var told: Array[int] = [0, 0]
	r.s.fight_won.connect(func(_rec: FightRecord, _who: StringName) -> void: told[0] += 1)
	pal.s.fight_won.connect(func(_rec: FightRecord, _who: StringName) -> void: told[1] += 1)
	arch.ticking = false
	r.host.on_peer_disconnected(arch.peer)
	_tick(r, 1)
	pal.action = null
	_tick(r, 8)
	check(not f.sim.alive() and r.host.world_progress().boss_defeated, "leave: the paladin's frame killed it, the flag set")
	check_eq(told, [0, 1] as Array[int], "leave: the host, on the surface, hears nothing of a fight he was not in; the paladin does")
	check(Crafting.shown_recipes(Crafting.RELIC, Inventory.new(), r.host.world_progress()).any(func(x: Crafting.Recipe) -> bool: return x.call == Config.CALL_LEADER),
		"leave: the row to call it back")
	var rel: Array = relics_by_slot(r)
	var wrong: int = 0
	for row: Array in rel:
		var on_dungeon: bool = row[1] == Config.MAP_DUNGEON
		var n: int = row[2]
		if n != (1 if on_dungeon else 0):
			wrong += 1
	check_eq(wrong, 0, "leave: one relic for every member still on the dungeon, none on the surface (%s)" % str(rel))
	check_eq(f.stat("relics"), 1, "leave: one relic given (the leaver skipped)")
	check_eq(pal.s.local.player.inventory.count_of(Config.BOSS_RELIC), 1, "leave: the paladin's own inventory has it")
	check_eq(host_lines(r, "relic slot=").size(), 1, "leave: one relic line")
	_free_rig(r)


## The review's probe P2: between the last step and the host's killing blow, the archer (slot 1) goes up the stairs and a cleric (slot 3) comes
## down: the relics follow who is on the dungeon at the kill.
func _check_relics_at_travel() -> void:
	var r: Rig = _boss_rig(PALADIN)
	var f: BossFight = r.host.boss_fight()
	f.frozen = true
	var arch: Client = _join(r, 101, ARCHER)
	var miner: Client = _join(r, 102, MINER)
	var cleric: Client = _join(r, 103, CLERIC)
	_down(r, arch, room_feet(f, Vector2i(-2, 1)))
	_down(r, miner, room_feet(f, Vector2i(2, 1)))
	r.s.local.player.teleport(room_feet(f, Vector2i(0, 2)))
	_tick(r, 3)
	check(f.sim.awake(), "travel: awake")
	f.sim.hp = 5
	hm(r, miner).player.take_hit(Config.PLAYER_HP_MAX * 2)
	_tick(r, 3)
	check(hm(r, miner).player.vitals.life == Vitals.Life.DOWN, "travel: the miner lies there")
	var told: Array[int] = [0, 0]
	miner.s.fight_won.connect(func(_rec: FightRecord, _who: StringName) -> void: told[0] += 1)
	arch.s.fight_won.connect(func(_rec: FightRecord, _who: StringName) -> void: told[1] += 1)
	r.host.move_to_map(hm(r, arch), Config.MAP_SURFACE)
	r.host.move_to_map(hm(r, cleric), Config.MAP_DUNGEON)
	f.hit(50, r.s.local.player.get_instance_id())
	_tick(r, 8)
	var rel: Array = relics_by_slot(r)
	var wrong: int = 0
	for row: Array in rel:
		var on_dungeon: bool = row[1] == Config.MAP_DUNGEON
		var n: int = row[2]
		if n != (1 if on_dungeon else 0):
			wrong += 1
	check_eq(wrong, 0, "travel: the relics follow who was on the dungeon at the kill (%s)" % str(rel))
	check(host_lines(r, "boss killed by=paladin players=3").size() == 1, "travel: the kill counted the three on the dungeon then")
	check_eq(cleric.s.local.player.inventory.count_of(Config.BOSS_RELIC), 1, "travel: the cleric who came down has it in its inventory")
	check_eq(arch.s.local.player.inventory.count_of(Config.BOSS_RELIC), 0, "travel: the archer who went up has none")
	check_eq(told, [1, 0] as Array[int], "travel: one who lies there at the kill hears of the fight, one who went up does not")
	_free_rig(r)


## The boss block's start tick is 0 when untimed: a death on a tick that is a multiple of 65536 is sent one tick earlier, never as 0.
func _check_death_since() -> void:
	var d: WorldData = WorldData.new(Vector2i(48, 36))
	d.map_id = Config.MAP_DUNGEON
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var room: BossRoom.Layout = BossRoom.Layout.new()
	room.room = Rect2i(8, 6, 26, 20)
	room.walk = BossRoom.walk_of(room.room)
	room.home_tile = room.walk.position + room.walk.size / 2
	a.boss = BossFight.new()
	a.boss.setup_with(a, room, 1)
	a.boss.sim.state = BossSim.State.DEAD
	a.boss.sim.hp = 0
	a.boss.sim.state_ticks = 4
	var o: NetProtocol.BossState = NetProtocol.boss_of(a.boss, 65536 + 4)
	check(o != null and o.since == 0xFFFF, "since: a death that started on tick 65536 goes as 65535, not 0 (%d)" % (o.since if o != null else -1))
	var o2: NetProtocol.BossState = NetProtocol.boss_of(a.boss, 70000)
	check(o2 != null and o2.since == (70000 - 4) & 0xFFFF, "since: any other start as it is")


## Who struck a player, on a client (NetCombat.struck_from): the leader's own blows as they land, from where he began them, as far as they get; a blow cut short, one that
## is over, his fire on the ground: not he.
func _check_struck_at() -> void:
	var net: NetBoss = NetBoss.new(BossFight.new())
	var home: Vector2 = Vector2(300, 200)
	for row: Array in [[BossSim.Attack.CLEAVE, "reach_px"], [BossSim.Attack.SLAM, "radius_px"], [BossSim.Attack.CROSS, "length_px"]]:
		var attack: int = row[0]
		var reach: float = BossSim.attack_num(attack, str(row[1]))
		var t: NetBoss.AttackTrack = NetBoss.AttackTrack.new()
		t.tick = 1000
		t.attack = attack
		t.pos = home
		net.attacks = [t] as Array[NetBoss.AttackTrack]
		var lands: int = 1000 + BossSim.strike_tick(attack)
		var name: String = BossSim.ATTACK_NAMES[attack]
		var near: Vector2 = home + Vector2(reach - 4.0, 0)
		check_eq(net.struck_at(near, lands + 3), [home] as Array[Vector2], "%s: as it lands" % name)
		check_eq(net.struck_how(near, lands + 3), [Element.Hit.SHOT if attack == BossSim.Attack.CROSS else Element.Hit.BLOW] as Array[Element.Hit], "%s: how" % name)
		check_eq(net.struck_at(home + Vector2(reach + 20.0, 0), lands + 3), [] as Array[Vector2], "%s: out of its reach" % name)
		check_eq(net.struck_at(near, lands - 20), [] as Array[Vector2], "%s: not yet" % name)
		check_eq(net.struck_at(near, lands + 40), [] as Array[Vector2], "%s: long over" % name)
		check_eq([net.strikes_soon(near, lands - 20, 6), net.strikes_soon(near, lands - 20, 16), net.strikes_soon(near, lands + 20, 16)], [false, true, false],
			"%s: due before a blow of his is heard of, %d ticks there and back" % [name, 16])
		check(not net.strikes_soon(home + Vector2(reach + 20.0, 0), lands, 6), "%s: not for one out of its reach" % name)
		t.stop = lands - 5
		check(not net.strikes_soon(near, lands, 6), "%s: nor cut short" % name)
		check_eq(net.struck_at(near, lands + 3), [] as Array[Vector2], "%s: cut short" % name)
	for attack: int in [BossSim.Attack.VOLLEY, BossSim.Attack.BURN, BossSim.Attack.SCATTER]:
		net.attacks[0].attack = attack
		net.attacks[0].stop = -1
		check_eq(net.struck_at(home, 1000 + BossSim.strike_tick(attack)), [] as Array[Vector2], "%s: from no side" % BossSim.ATTACK_NAMES[attack])
	net.attacks.clear()
	var c: NetBoss.CircleTrack = NetBoss.CircleTrack.new()
	c.tick = 1000
	c.telegraph = 60
	c.pos = home
	c.radius = 16.0
	net.circles[1] = c
	check_eq([net.strikes_soon(home, 1030.0, 10), net.strikes_soon(home, 1050.0, 10), net.strikes_soon(home + Vector2(40, 0), 1050.0, 10)], [false, true, false], "a circle on the ground: as it is about to come down, in it")


## A guest's pose holds on the tick his blow by hand comes down on the boss as he sees it, however long the way, and longer for a skill; not out of its reach, nor for
## a foe that stands before it.
func _check_hand_foreseen() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	for row: Array in [[0, PALADIN, 24.0, 4, false], [8, PALADIN, 24.0, 4, false], [3, MINER, 22.0, 4, false], [3, PALADIN, 70.0, 0, false], [3, PALADIN, 70.0, 0, true]]:
		var delay: int = row[0]
		var class_id: String = row[1]
		var off: float = row[2]
		var holds: int = row[3]
		var foe: bool = row[4]
		var what: String = "%s, %d ticks away, the boss %.0f px off%s" % [class_id, delay, off, ", a foe between" if foe else ""]
		var r: Rig = _rig(CLERIC)
		r.delay = delay
		await await_frames(1)
		var c: Client = _join(r, 101, class_id)
		var f: BossFight = r.host.arenas[Config.MAP_DUNGEON].boss
		var at: Vector2 = room_feet(f, Vector2i(0, 2))
		_down(r, c, at)
		_tick(r, 12 + 2 * delay)
		var me: Player = c.s.local.player
		var there: Player = hm(r, c).player
		f.wake([there] as Array[Player])
		var h: HereticSim = r.host.arenas[Config.MAP_DUNGEON].spawn_heretic(at + Vector2(22.0, 0)) if foe else null
		var most: int = h.hp if h != null else 0
		var held: Array[Vector2i] = []  # when, by his blow's own; how long
		var landed: int = 0
		var was: bool = false
		for t: int in 160:
			there.vitals.hp = Config.PLAYER_HP_MAX
			f.sim.hp = f.sim.hp_max
			f.sim.stun_ticks = 60
			f.sim.pos = at + Vector2(off, 0)
			if h != null:
				h.stun_ticks = 60
				h.hp = most
				h.pos = at + Vector2(22.0, 0)
			c.action = swing_at(f.sim.pos)
			if t == 100:
				c.action.skill_slot = Skills.Slot.WEAPON
			_tick(r)
			c.s.client.combat.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
			if t < 20 + 2 * delay:
				was = me.pose_held()
				continue
			landed += 1 if me.action_anim >= 0 and me.action_tick == me.landing_tick() else 0
			if me.pose_held() and not was:
				held.append(Vector2i(me.action_tick - me.landing_tick(), me._hold))
			was = me.pose_held()
		check(landed >= 2, "%s: he struck (%d)" % [what, landed])
		if holds == 0:
			check(held.is_empty(), "%s: his pose holds for nobody as it comes down (%s)" % [what, held])
		else:
			check(held.size() == landed and held.all(func(v: Vector2i) -> bool: return v.x == 0), "%s: it holds as each comes down (%s of %d)" % [what, held, landed])
			check(held.any(func(v: Vector2i) -> bool: return v.y <= holds and v.y > holds - 2) and held.any(func(v: Vector2i) -> bool: return v.y > holds), "%s: longer for his skill (%s)" % [what, held])
		_free_rig(r)
	feel.get_parent().remove_child(feel)
	feel.free()


## A guest's arrow that passes close by a small shrine stops there on his own screen too, before the host's word of it is here: never drawn farther on than where the host stops it.
func _check_shrine_grazed() -> void:
	var spreads: bool = rig_spread
	rig_spread = true
	for row: Array in [[3, 14.0, true], [8, 14.0, true], [8, -14.0, true], [8, 27.0, false]]:
		var delay: int = row[0]
		var aside: float = row[1]
		var what: String = "an arrow %.0f px beside a small shrine's middle, %d ticks away" % [aside, delay]
		var r: Rig = _rig(CLERIC)
		r.delay = delay
		await await_frames(1)
		var c: Client = _join(r, 101, "archer")
		var a: Arena = r.host.arenas[Config.MAP_SURFACE]
		var src: CorruptionSpread.Source = a.spread.sources[a.spread.standing_shrines()[0]]
		var mid: Vector2 = src.centre_px()
		for w: WorldData in [a.data, c.s.client.combat.data] as Array[WorldData]:  # bare ground round it
			for i: int in 15 * 15:
				var t: Vector2i = src.rect.position + Vector2i(i % 15 - 7, i / 15 - 7)
				if t != src.rect.position:
					w.set_value(WorldData.Layer.PLACEABLE, t, WorldData.PLACEABLE_NONE)
					w.set_value(WorldData.Layer.WALL, t, 0)
		var feet: Vector2 = mid + Vector2(-72, aside + Config.FEET_HEIGHT / 2.0)
		hm(r, c).player.teleport(feet)
		_tick(r, 20 + 2 * delay)
		var me: Player = c.s.local.player
		var nc: NetCombat = c.s.client.combat
		nc.bodies[c.s.local.slot] = me.get_instance_id()
		var left: int = src.hp
		var farthest: float = -INF
		var stopped: float = INF
		var lost: int = 0
		for t: int in 90:
			a.heretics.clear()
			c.action = swing_at(feet + Vector2(80, 0) + Combat.lifted(Config.SHOT_DRAW_LIFT_PX) - Vector2(0, Config.FEET_HEIGHT / 2.0)) if t < 20 else NetBot.Action.new()
			_tick(r)
			for s: Arena.Shot in a.shots:
				stopped = s.pos.x - mid.x if s.done and s.stopped_by == "shrine" else stopped
			lost = left - src.hp
			nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
			for s: Arena.Shot in nc.arena.shots:
				farthest = maxf(farthest, s.pos.x - mid.x)
		var hits: bool = row[2]
		check_eq(lost > 0, hits, "%s: whether it strikes" % what)
		if hits:
			check_between(farthest, -12.0, 8.0, "%s: how far past it his own screen has it" % what)
		else:
			check(farthest > 40.0, "%s: it flies on (%s)" % [what, farthest])
		_free_rig(r)
	rig_spread = spreads


## A guest at the altar below and at a small shrine above: each blow of his is told as his and how he struck, to the last one, his pose holds as it comes down here, and a
## friend's are not his.
func _check_shrine_foreseen() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var spreads: bool = rig_spread
	rig_spread = true
	for row: Array in [[3, false, PALADIN, true], [8, false, CLERIC, true], [3, true, MINER, true], [8, true, "archer", true], [3, true, PALADIN, false], [3, false, PALADIN, false]]:
		var delay: int = row[0]
		var small: bool = row[1]
		var class_id: String = row[2]
		var own: bool = row[3]
		var what: String = "%s, %s, %d ticks away%s" % ["a small shrine" if small else "the altar", class_id, delay, "" if own else ", a friend's blows"]
		var r: Rig = _rig(CLERIC if class_id != CLERIC else PALADIN)
		r.delay = delay
		await await_frames(1)
		var c: Client = _join(r, 101, class_id)
		var map: int = Config.MAP_SURFACE if small else Config.MAP_DUNGEON
		var a: Arena = r.host.arenas[map]
		if not small:
			a.shrine_hp = 70
			r.host.move_to_map(hm(r, c), map)
		var src: CorruptionSpread.Source = a.spread.sources[a.spread.standing_shrines()[0]] if small else null
		var rect: Rect2i = src.rect if small else a.shrine_rect()
		var mid: Vector2 = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Config.TILE
		var at: Vector2 = Vector2.INF
		var far: int = 0 if class_id in [PALADIN, MINER] else 40
		for way: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]:
			for off: int in range(far + 1, far + 26):
				var feet: Vector2 = mid + way * (Vector2(rect.size) * Config.TILE / 2.0 + Vector2(off, off))
				at = feet if not at.is_finite() and Movement.can_stand(a.data, feet) else at
		hm(r, c).player.teleport(at)
		_tick(r, 20 + 2 * delay)
		var me: Player = c.s.local.player
		var nc: NetCombat = c.s.client.combat
		nc.bodies[c.s.local.slot] = me.get_instance_id()  # as the views have it
		nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
		var seen: Array[int] = []  # how each was struck, by the guest's machine: -1 not his
		var held: Array[int] = []
		var was: bool = false
		var blows: int = 0
		var left: int = src.hp if small else a.shrine_hp
		var drawn: int = left
		for t: int in 330:
			hm(r, c).player.vitals.hp = Config.PLAYER_HP_MAX
			a.heretics.clear()
			c.action = swing_at(mid) if own and t < 290 else NetBot.Action.new()
			if own and t == 60:
				c.action.skill_slot = Skills.Slot.WEAPON
			if not own and t % 40 == 10:
				for e: EditLog.WorldEdit in a.damage_ash_shrine(a.spread.sources.find(src), 12, 12345) if small else a.damage_shrine(12, 12345):
					r.host.apply_world_edit(e, map)
			_tick(r)
			var has: int = src.hp if small else a.shrine_hp
			blows += 1 if has < left else 0
			left = has
			nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
			var mirror: CorruptionSpread.Source = nc.arena.spread.sources[a.spread.sources.find(src)] if small else null
			var now: int = mirror.hp if small else nc.arena.shrine_hp
			if now < drawn:
				var by: int = mirror.struck_by if small else nc.arena.shrine_by
				seen.append((mirror.struck_how if small else nc.arena.shrine_how) if by == me.get_instance_id() else -1)
			drawn = now
			if me.pose_held() and not was:
				held.append(me.action_tick - me.landing_tick())
			was = me.pose_held()
		check(left == 0 and drawn == 0, "%s: it breaks, here too (%d, %d left)" % [what, left, drawn])
		check(blows >= 4 and seen.size() == blows, "%s: each blow seen once (%s of %d)" % [what, seen, blows])
		if own:
			check(not seen.has(-1), "%s: all his (%s)" % [what, seen])
			var by_hand: bool = class_id in [PALADIN, MINER]
			check_eq(seen.has(HereticSim.Struck.HAND_SKILL), by_hand, "%s: the skill's too (%s)" % [what, seen])
			check(held.size() == (blows if by_hand else 0) and held.count(0) == held.size(), "%s: his pose holds as each comes down (%s of %d)" % [what, held, blows])
		else:
			check(held.is_empty() and seen.count(-1) == seen.size(), "%s: none of it his (%s, %s)" % [what, held, seen])
		_free_rig(r)
	rig_spread = spreads
	feel.get_parent().remove_child(feel)
	feel.free()


## A guest miner's blow on a pillar: his pose holds on the tick it comes down, however long the way, and as the host's word of it is seen it is known for his own, and how
## he struck. A friend's, and one that is no miner's, hold nothing and are nobody's.
func _check_pillar_foreseen() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	for row: Array in [[0, MINER, true, false], [3, MINER, true, false], [8, MINER, true, false], [3, PALADIN, false, false], [3, MINER, false, false], [3, MINER, true, true]]:
		var delay: int = row[0]
		var class_id: String = row[1]
		var own: bool = row[2]
		var casts: bool = row[3]  # his third skill alone
		var friends: bool = class_id == MINER and not own
		var what: String = "pillar, %s, %d ticks away%s" % [class_id, delay, ", a friend's blows" if friends else ", his upheaval" if casts else ""]
		var r: Rig = _rig(CLERIC)
		r.delay = delay
		await await_frames(1)
		var c: Client = _join(r, 101, class_id)
		var f: BossFight = r.host.arenas[Config.MAP_DUNGEON].boss
		f.wakes_within = 0.0
		var i: int = 0
		_down(r, c, Arena.spawn_feet(f.pillars[i].tile + Vector2i(0, 1)))
		_tick(r, 12 + 2 * delay)
		var me: Player = c.s.local.player
		c.s.client.combat.bodies[c.s.local.slot] = me.get_instance_id()  # as the views have it
		var seen: Array[int] = []  # how each was struck, by the guest's machine: -1 not his
		var held: Array[Vector2i] = []
		var was: bool = false
		var flashed: int = 0
		for t: int in 220:
			hm(r, c).player.vitals.hp = Config.PLAYER_HP_MAX
			f.sim.stun_ticks = 60
			if casts:
				for p: Player in [hm(r, c).player, me] as Array[Player]:
					p.skills.door = -1
					p.skills.choice = Skills.UPHEAVAL
				c.action = NetBot.Action.new()
				c.action.aiming = true
				c.action.mouse = f.pillars[i].centre()
				if t == 30:
					c.action.skill_slot = Skills.Slot.CHOICE
			elif t < 130 and not friends:
				c.action = swing_at(f.pillars[i].centre())
				if t == 100:
					c.action.skill_slot = Skills.Slot.WEAPON
			else:
				c.action = NetBot.Action.new()
			if friends and t % 40 == 0 and t < 130:
				f.blow(i, 12345, true)
			_tick(r)
			c.s.client.combat.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
			var p: BossFight.Pillar = c.s.client.combat.arena.boss.pillars[i]
			if p.flash_ticks > flashed:
				seen.append(p.struck_how if p.struck_by == me.get_instance_id() else -1)
			flashed = p.flash_ticks
			if me.pose_held() and not was:
				held.append(Vector2i(me.action_tick - me.landing_tick(), me._hold))
			was = me.pose_held()
		check_eq(seen.size(), f.pillars[i].hits, "%s: each blow seen once (%s)" % [what, seen])
		if casts:
			check_eq(seen, [HereticSim.Struck.HAND_SKILL] as Array[int], "%s: his, once" % what)
		elif own:
			check(seen.size() >= 3 and seen.count(HereticSim.Struck.HAND_SKILL) == 1 and seen.count(HereticSim.Struck.BY_HAND) == seen.size() - 1, "%s: all his, one by the skill (%s)" % [what, seen])
			check(held.size() == seen.size() and held.all(func(v: Vector2i) -> bool: return v.x == 0), "%s: his pose holds as each comes down (%s of %d)" % [what, held, seen.size()])
		else:
			check(held.is_empty() and seen.count(-1) == seen.size() and (seen.size() == 4) == friends, "%s: none of it his (%s, %s)" % [what, held, seen])
		_free_rig(r)
	feel.get_parent().remove_child(feel)
	feel.free()
