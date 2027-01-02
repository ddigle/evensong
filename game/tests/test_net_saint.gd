extends "res://tests/test_net_combat.gd"
## 2-4c: the corrupted saint in sessions, in one process (the rig of tests/test_net_combat.gd, like tests/test_net_boss.gd for the leader).
##   - the wire (protocol v20): the boss block and BOSS_ATTACK on both dungeons with the attack as its place in that map's boss's list (the
##     leader's bytes as v19's), the block's warded bit, the cross's count, the scatter's circles, RISE: round trips, sizes, every truncation,
##     every field out of range, each on the map it is refused on; a real saint's block and events through the codec (+ and x in turn,
##     cross_beams as the host's beams, the scatter's circles, the ring; a killing blow it halved shows none)
##   - the saint's site: site_bytes / read_site over SITE_SEEDS seeds and with its home moved off a built piece; in the second dungeon's snapshot
##     for the wire (encode / unpack), never in a world file's bytes; the first dungeon's site in both
##   - the client (a host's saint over a SaintWire to a NetCombat): what a player alone sees and hears of it is what a client sees and hears, tick
##     by tick (the scatter's circles and their pools, the + and x beams measured again while a pillar falls, the slam, the landings, the
##     rising roots, the ring of a halved blow, the sounds, ids that only go up), the call over a lossy link, a wipe and a death that clear it all;
##     on the rig, a joiner arriving in mid-cross draws the host's four beams, one arriving just after a scatter landed its landings' flashes,
##     and a client's prediction stops at a pillar from its first tick;
##     a client in silver armour swings on through the pulses of the saint's pool, cut only by its slams (2-4b's no-flinch test once more);
##     the call and a wipe through the host's own sends (two wake it, its HP theirs; the risings, those it called and its pools on the client;
##     both down: it walks home and resets, and the client has none of it left, its mirror asleep and whole, a broken pillar standing again)

const BossTest := preload("res://tests/test_boss.gd")
const Boss2Test := preload("res://tests/test_boss2.gd")
const EV := NetProtocol.ShotEvent.Kind
const SCATTER: int = BossSim.Attack.SCATTER
const CROSS: int = BossSim.Attack.CROSS
const SLAM: int = BossSim.Attack.SLAM
## IMPL (tests, plan 2-4c §3.5): the second-dungeon seeds whose saint site must round trip (a refused site would fail every entry to map 2).
const SITE_SEEDS: int = 40


func run() -> Array[String]:
	_check_tables()
	_check_block_codec()
	_check_event_codec()
	_check_real_fight()
	_check_sites()
	_check_snapshot()
	_check_same_as_alone()
	_check_call_under_loss()
	_check_joiner_mid_cross()
	_check_joiner_after_landing()
	_check_pillar_from_first_tick()
	_check_no_flinch_in_fight()
	_check_call_and_wipe_on_rig()
	return failures


# --- the wire ------------------------------------------------------------------------------------------------------------

func _check_tables() -> void:
	check_eq(NetProtocol.VERSION, WIRE_VERSION, "the wire's version")
	check(BossSim.who_on(Config.MAP_DUNGEON) == BossSim.LEADER and BossSim.who_on(Config.MAP_DUNGEON2) == BossSim.SAINT
		and BossSim.who_on(Config.MAP_SURFACE).is_empty(), "a boss per dungeon, none on the surface")
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var list: Array[int] = BossSim.attacks_of(BossSim.who_on(map))
		check_eq(list.size(), 3, "map %d: three attacks (2 bits)" % map)
		for i: int in list.size():
			check(NetProtocol.attack_index(map, list[i]) == i + 1 and NetProtocol.attack_at(map, i + 1) == list[i], "map %d: %s is %d" % [
				map, BossSim.ATTACK_NAMES[list[i]], i + 1])
		check(NetProtocol.attack_at(map, 0) == BossSim.Attack.NONE and NetProtocol.attack_index(map, BossSim.Attack.NONE) == 0, "map %d: 0 is none" % map)
	for a: int in BossSim.LEADER_ATTACKS:
		check_eq(NetProtocol.attack_index(Config.MAP_DUNGEON, a), a, "the leader's %s: its v19 number" % BossSim.ATTACK_NAMES[a])
		check_eq(NetProtocol.attack_index(Config.MAP_DUNGEON2, a), 0, "the leader's %s is none on map 2" % BossSim.ATTACK_NAMES[a])
	for a2: int in BossSim.SAINT_ATTACKS:
		check_eq(NetProtocol.attack_index(Config.MAP_DUNGEON, a2), 0, "the saint's %s is none on map 1" % BossSim.ATTACK_NAMES[a2])
	check(NetProtocol.attack_at(Config.MAP_SURFACE, 1) == BossSim.Attack.NONE, "the surface has no attacks")
	check(BossSim.hp_cap_of(BossSim.LEADER) == BossSim.hp_for(BossSim.num_i("players_cap")) and BossSim.hp_cap_of(BossSim.SAINT) > BossSim.hp_cap_of(
		BossSim.LEADER) and BossSim.hp_cap_of(BossSim.SAINT) <= 65535, "each boss's HP bound (%d, %d; u16)" % [BossSim.hp_cap_of(BossSim.LEADER),
		BossSim.hp_cap_of(BossSim.SAINT)])
	var s: BossSim = BossSim.new()
	s.id = BossSim.SAINT
	check(s.own_hp_for(3) == BossSim.hp_of(BossSim.SAINT, 3) and s.own_hp_for(1) == roundi(Config.BOSS2["hp_base"]), "own_hp_for: the saint's table")


func _saint_state(attack: int) -> NetProtocol.BossState:
	var o: NetProtocol.BossState = NetProtocol.BossState.new()
	o.pos = Vector2(530.25, 410.5)
	o.facing = RigData.Dir.EAST
	o.state = BossSim.State.ATTACK if attack != BossSim.Attack.NONE else BossSim.State.CHASE
	o.attack = attack
	o.phase = 2
	o.since = 12345 if attack != BossSim.Attack.NONE else 0
	o.hp = 2000
	o.hp_max = BossSim.hp_cap_of(BossSim.SAINT)
	o.flash = 3
	o.slowed = true
	o.warded = true
	return o


static func _batch(map: int, o: NetProtocol.BossState) -> PackedByteArray:
	return NetProtocol.encode_enemies(80001, map, 0, [] as Array[NetProtocol.EnemyState], o)


func _check_block_codec() -> void:
	var info_at: int = NetProtocol.ENEMY_HEADER + 1
	for i: int in BossSim.SAINT_ATTACKS.size():
		var a: int = BossSim.SAINT_ATTACKS[i]
		var o: NetProtocol.BossState = _saint_state(a)
		var bytes: PackedByteArray = _batch(Config.MAP_DUNGEON2, o)
		check_eq(bytes.size(), NetProtocol.ENEMY_HEADER + NetProtocol.BOSS_SIZE, "%s: the same 17 B block" % BossSim.ATTACK_NAMES[a])
		check_eq(bytes[info_at] & 3, i + 1, "%s: its place in the saint's list on the wire" % BossSim.ATTACK_NAMES[a])
		check((bytes[info_at] & NetProtocol.BOSS_MARK_WARDED) != 0, "%s: the warded bit" % BossSim.ATTACK_NAMES[a])
		var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
		check(b.ok and b.map == Config.MAP_DUNGEON2 and b.boss != null and b.boss.same_as(o) and b.boss.attack == a and b.boss.warded,
			"%s round trips on map 2 (%s)" % [BossSim.ATTACK_NAMES[a], b.boss.describe() if b.boss != null else "none"])
		for n: int in range(NetProtocol.ENEMY_HEADER + 1, bytes.size()):
			check(not NetProtocol.decode_enemies(bytes.slice(0, n)).ok, "%s cut at %d is refused" % [BossSim.ATTACK_NAMES[a], n])
		check(not NetProtocol.decode_enemies(_batch(Config.MAP_DUNGEON, o)).ok, "the saint's %s in the leader's block is refused" % BossSim.ATTACK_NAMES[a])
		check(not NetProtocol.decode_enemies(_batch(Config.MAP_SURFACE, o)).ok, "a boss block on the surface's batch is refused (%s)" % BossSim.ATTACK_NAMES[a])
	var calm: NetProtocol.BossState = _saint_state(BossSim.Attack.NONE)
	calm.warded = false
	var cb: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_batch(Config.MAP_DUNGEON2, calm))
	check(cb.ok and cb.boss.same_as(calm) and not cb.boss.warded and cb.boss.state == BossSim.State.CHASE, "a chasing saint, no ring")
	check(not calm.same_as(_saint_state(BossSim.Attack.NONE)), "the ring alone changes the block (sent while it shows)")
	# The leader's block keeps v19's bytes: the attack's number is its Attack value, bit 7 stays refused there.
	var lead: NetProtocol.BossState = _saint_state(BossSim.Attack.VOLLEY)
	lead.warded = false
	lead.hp_max = BossSim.hp_cap_of(BossSim.LEADER)
	var lb: PackedByteArray = _batch(Config.MAP_DUNGEON, lead)
	check(lb[info_at] == (BossSim.Attack.VOLLEY | NetProtocol.BOSS_MARK_SLOWED) and NetProtocol.decode_enemies(lb).ok, "the leader's volley: v19's info byte")
	check(not NetProtocol.decode_enemies(_batch(Config.MAP_DUNGEON2, lead)).ok, "the leader's volley in the saint's block is refused")
	var bad: Array[Array] = []
	var w: PackedByteArray = lb.duplicate()
	w[info_at] = w[info_at] | NetProtocol.BOSS_MARK_WARDED
	bad.append([w, "the warded bit on the leader's map"])
	var good: PackedByteArray = _batch(Config.MAP_DUNGEON2, _saint_state(CROSS))
	w = good.duplicate()
	w[NetProtocol.ENEMY_HEADER] = w[NetProtocol.ENEMY_HEADER] | 0x80
	bad.append([w, "the flags' reserved bit on map 2"])
	w = good.duplicate()
	w[info_at] = w[info_at] & 0xFC
	bad.append([w, "ATTACK without its attack on map 2"])
	w = good.duplicate()
	w.encode_u16(NetProtocol.ENEMY_HEADER + 14, BossSim.hp_cap_of(BossSim.SAINT) + 1)
	bad.append([w, "a max above the most the saint wakes with"])
	var leader_cap: PackedByteArray = lb.duplicate()
	leader_cap.encode_u16(NetProtocol.ENEMY_HEADER + 14, BossSim.hp_cap_of(BossSim.SAINT))
	bad.append([leader_cap, "the saint's max on the leader's map"])
	var dead: NetProtocol.BossState = NetProtocol.BossState.new()
	dead.state = BossSim.State.DEAD
	dead.hp = 0
	dead.hp_max = BossSim.hp_of(BossSim.SAINT, 4)
	var db: PackedByteArray = _batch(Config.MAP_DUNGEON2, dead)
	check(NetProtocol.decode_enemies(db).ok, "a dead saint")
	w = db.duplicate()
	w[info_at] = NetProtocol.BOSS_MARK_WARDED
	bad.append([w, "a dead saint with the ring"])
	for row: Array in bad:
		var bb: PackedByteArray = row[0]
		check(not NetProtocol.decode_enemies(bb).ok, "%s is refused" % str(row[1]))


func _attack_event(sub: int, count: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = EV.BOSS_ATTACK
	e.tick = 654321
	e.sub = sub
	e.face = RigData.Dir.SOUTH
	e.pos = Vector2(420.5, 380.25)
	e.angle = NetProtocol.wire_angle(NetProtocol.angle_code(0.5))
	e.count = count
	return e


static func _shots(map: int, e: NetProtocol.ShotEvent) -> PackedByteArray:
	return NetProtocol.encode_shots(map, [e] as Array[NetProtocol.ShotEvent])


## A boss event of kind `kind` (BOSS_STOP, BOLT, BOLT_END, CIRCLE or PILLAR) with every field in range.
static func _boss_event(kind: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = kind
	e.tick = 123456
	e.id = 77
	e.pos = Vector2(400.5, 300.75)
	match kind:
		EV.BOSS_STOP:
			e.pos = Vector2.ZERO
			e.flags = NetProtocol.BOSS_STOP_ATTACK
		EV.BOLT:
			e.angle = NetProtocol.wire_angle(NetProtocol.angle_code(3.0))
		EV.BOLT_END:
			e.why = 1
		EV.CIRCLE:
			e.radius = 18.0
			e.ticks = 54
		EV.PILLAR:
			e.pos = Vector2.ZERO
			e.id = 1
			e.falling = -1
	return e


func _check_event_codec() -> void:
	var map2: int = Config.MAP_DUNGEON2
	var forms: Array[NetProtocol.ShotEvent] = [_attack_event(SCATTER, 0), _attack_event(CROSS, NetProtocol.BOSS_CROSS_PLUS),
		_attack_event(CROSS, NetProtocol.BOSS_CROSS_X), _attack_event(SLAM, 0)]
	for e: NetProtocol.ShotEvent in forms:
		var what: String = "%s/%d" % [BossSim.ATTACK_NAMES[e.sub], e.count]
		var bytes: PackedByteArray = _shots(map2, e)
		check_eq(bytes.size(), 2 + NetProtocol.BOSS_ATTACK_SIZE, "%s: 18 B" % what)
		check_eq(bytes[2 + 5] & 3, BossSim.SAINT_ATTACKS.find(e.sub) + 1, "%s: its place in the saint's list" % what)
		var s: NetProtocol.ShotEvents = NetProtocol.decode_shots(bytes)
		check(s.ok and s.events.size() == 1 and s.events[0].same_as(e), "%s round trips on map 2" % what)
		check(not NetProtocol.decode_shots(_shots(Config.MAP_DUNGEON, e)).ok, "%s on the leader's map is refused" % what)
		check(not NetProtocol.decode_shots(_shots(Config.MAP_SURFACE, e)).ok, "%s on the surface is refused" % what)
	var volley: NetProtocol.ShotEvent = _attack_event(BossSim.Attack.VOLLEY, 5)
	var vb: PackedByteArray = _shots(Config.MAP_DUNGEON, volley)
	check(vb[2 + 5] == (BossSim.Attack.VOLLEY | (RigData.Dir.SOUTH << 2) | (5 << 4)) and NetProtocol.decode_shots(vb).ok, "the leader's volley: v19's byte")
	check(not NetProtocol.decode_shots(_shots(map2, volley)).ok, "the leader's volley on map 2 is refused")
	check(not NetProtocol.decode_shots(_shots(Config.MAP_SURFACE, volley)).ok, "a boss attack on the surface is refused")
	var bad: Array[Array] = []
	for row: Array in [[CROSS, 0, "a cross with no set"], [CROSS, 3, "a cross's set past x"], [SCATTER, 1, "a scatter with a count"],
			[SLAM, 2, "a slam with a count"]]:
		var attack: int = row[0]
		var count: int = row[1]
		var raw: PackedByteArray = _shots(map2, _attack_event(SCATTER, 0))
		raw[2 + 5] = (raw[2 + 5] & 0x0C) | (BossSim.SAINT_ATTACKS.find(attack) + 1) | (count << 4)
		bad.append([raw, row[2]])
	var none: PackedByteArray = _shots(map2, _attack_event(SLAM, 0))
	none[2 + 5] = none[2 + 5] & 0xFC
	bad.append([none, "an attack of none on map 2"])
	# RISE: 13 B, the second dungeon's only.
	var rise: NetProtocol.ShotEvent = NetProtocol.rise_event(777777, Vector2(300.5, 260.75))
	var rb: PackedByteArray = _shots(map2, rise)
	check(rb.size() == 2 + NetProtocol.RISE_SIZE and NetProtocol.RISE_SIZE == 13 and rb[2] == EV.RISE and EV.RISE == 23, "RISE: kind 23, 13 B")
	var rs: NetProtocol.ShotEvents = NetProtocol.decode_shots(rb)
	check(rs.ok and rs.events.size() == 1 and rs.events[0].same_as(rise) and NetProtocol.is_boss_event(EV.RISE)
		and not NetProtocol.is_foe_event(EV.RISE), "RISE round trips on map 2 (a boss event)")
	for n: int in range(2, rb.size()):
		check(not NetProtocol.decode_shots(rb.slice(0, n)).ok, "RISE cut at %d is refused" % n)
	check(not NetProtocol.decode_shots(_shots(Config.MAP_DUNGEON, rise)).ok, "RISE on the leader's map is refused")
	check(not NetProtocol.decode_shots(_shots(Config.MAP_SURFACE, rise)).ok, "RISE on the surface is refused")
	# The fight's other events only on a map whose boss has them: none on the surface, no bolts on map 2 (the saint has no volley).
	for kind: int in [EV.BOSS_STOP, EV.BOLT, EV.BOLT_END, EV.CIRCLE, EV.PILLAR]:
		var be: NetProtocol.ShotEvent = _boss_event(kind)
		var kind_name: String = EV.keys()[kind]
		var bolt: bool = kind == EV.BOLT or kind == EV.BOLT_END
		check(NetProtocol.decode_shots(_shots(Config.MAP_DUNGEON, be)).ok, "%s on the leader's map decodes" % kind_name)
		check(not NetProtocol.decode_shots(_shots(Config.MAP_SURFACE, be)).ok, "%s on the surface is refused" % kind_name)
		check(NetProtocol.decode_shots(_shots(map2, be)).ok != bolt, "%s on map 2 %s" % [kind_name, "is refused" if bolt else "decodes"])
	for v: float in [NAN, INF]:
		var r2: PackedByteArray = rb.duplicate()
		r2.encode_float(2 + 9, v)
		bad.append([r2, "RISE at %s" % str(v)])
	for row2: Array in bad:
		var bb: PackedByteArray = row2[0]
		check(not NetProtocol.decode_shots(bb).ok, "%s is refused" % str(row2[1]))
	var unknown: PackedByteArray = rb.duplicate()
	unknown[2] = EV.size()
	check(not NetProtocol.decode_shots(unknown).ok, "an unknown kind (%d) is refused" % EV.size())
	# Every form of the saint's fight in one message.
	var circle: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	circle.kind = EV.CIRCLE
	circle.id = 90
	circle.tick = 654321
	circle.pos = Vector2(410.0, 390.0)
	circle.radius = BossSim.attack_num(SCATTER, "radius_px")
	circle.ticks = BossSim.attack_int(SCATTER, "telegraph")
	var all: Array[NetProtocol.ShotEvent] = forms.duplicate()
	all.append(circle)
	all.append(rise)
	var together: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(map2, all))
	var same: bool = together.ok and together.events.size() == all.size()
	for i: int in all.size():
		same = same and together.events[i].same_as(all[i])
	check(same, "the four attacks, a scatter circle and a rise in one message")


# --- a real saint ---------------------------------------------------------------------------------------------------------

func _check_real_fight() -> void:
	var a: Arena = Boss2Test.saint_on([Vector2i(21, 14)])
	var f: BossFight = a.boss
	var map2: int = Config.MAP_DUNGEON2
	var p: Player = Player.new()
	p.setup(a.data, "paladin", BossTest.near_home(a, Vector2(0, 30)))
	var q: Player = Player.new()
	q.setup(a.data, "archer", BossTest.near_home(a, Vector2(60, 40)))
	var party: Array[Player] = [p, q]
	check(NetProtocol.boss_of(f, 10) == null, "asleep: no block")
	f.wake(party)
	var awake: NetProtocol.BossState = NetProtocol.boss_of(f, 10)
	var ab: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_batch(map2, awake))
	check(ab.ok and ab.boss.same_as(awake) and awake.hp_max == f.sim.own_hp_for(2) and not awake.warded, "awake: its block (%d HP for two)" % awake.hp_max)
	for want: int in [NetProtocol.BOSS_CROSS_PLUS, NetProtocol.BOSS_CROSS_X, NetProtocol.BOSS_CROSS_PLUS]:
		f.begin_attack(CROSS, p, party)
		var e: NetProtocol.ShotEvent = f.attack_event()
		var s: NetProtocol.ShotEvents = NetProtocol.decode_shots(_shots(map2, e))
		check(e.count == want and s.ok and s.events[0].same_as(e) and s.events[0].sub == CROSS, "a cross's start: set %d (+ then x in turn)" % e.count)
		var plus: bool = want == NetProtocol.BOSS_CROSS_PLUS
		var again: Array[BossFight.Beam] = f.cross_beams(f.beams[0].from, plus)
		var match_all: bool = again.size() == f.beams.size()
		for i: int in mini(again.size(), f.beams.size()):
			match_all = match_all and again[i].dir == f.beams[i].dir and is_equal_approx(again[i].length, f.beams[i].length) and again[i].id == 0
		check(match_all, "cross_beams from the event's set: the host's four beams (directions, lengths)")
		var block: NetProtocol.BossState = NetProtocol.boss_of(f, 500)
		var bb: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_batch(map2, block))
		check(bb.ok and bb.boss.attack == CROSS and bb.boss.same_as(block), "its block names the cross")
	f.begin_attack(SCATTER, p, party)
	var es: NetProtocol.ShotEvents = NetProtocol.decode_shots(_shots(map2, f.attack_event()))
	check(es.ok and es.events[0].sub == SCATTER and es.events[0].count == 0, "a scatter's start")
	var circles: Array[NetProtocol.ShotEvent] = []
	for c: BossFight.Circle in f.circles:
		circles.append(BossFight.circle_event(c))
	var cs: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(map2, circles))
	var cs_same: bool = cs.ok and cs.events.size() == circles.size() and circles.size() >= BossSim.attack_int(SCATTER, "circles")
	for i: int in mini(cs.events.size(), circles.size()):
		cs_same = cs_same and cs.events[i].same_as(circles[i]) and cs.events[i].ticks == BossSim.attack_int(SCATTER, "telegraph")
	check(cs_same, "the scatter's %d circles come across (telegraph %d in the u8)" % [circles.size(), BossSim.attack_int(SCATTER, "telegraph")])
	f.begin_attack(SLAM, p, party)
	var sl: NetProtocol.ShotEvents = NetProtocol.decode_shots(_shots(map2, f.attack_event()))
	check(sl.ok and sl.events[0].sub == SLAM and sl.events[0].count == 0, "a slam's start")
	# The ring: a blow halved on a pool shows it; a killing blow halved on one: the dying block has none (a dead boss's marks are refused).
	f.frozen = true
	Boss2Test.pool_at(a, f.sim.pos)
	f.hit(40, p.get_instance_id())
	var ringed: NetProtocol.BossState = NetProtocol.boss_of(f, 600)
	var rb: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_batch(map2, ringed))
	check(f.sim.ward_ticks > 0 and ringed.warded and rb.ok and rb.boss.warded, "a halved blow: the ring in its block")
	f.hit(f.sim.hp * 3, p.get_instance_id())
	var dying: NetProtocol.BossState = NetProtocol.boss_of(f, 700)
	var dyb: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_batch(map2, dying))
	check(not f.sim.alive() and dying != null and not dying.warded and dyb.ok and dyb.boss.state == BossSim.State.DEAD,
		"killed on a pool: its dying block has no ring and decodes")
	p.free()
	q.free()


# --- the site ---------------------------------------------------------------------------------------------------------------

## The saint of the second dungeon of seed `seed` on its own arena.
static func saint_of(d: WorldData, seed: int) -> BossFight:
	var a: Arena = Arena.new()
	a.setup(d, seed)
	a.boss = BossFight.new()
	a.boss.setup_saint(a, seed)
	return a.boss


func _check_sites() -> void:
	var t0: int = Time.get_ticks_msec()
	var sizes: Dictionary[int, int] = {}
	var wrong: PackedStringArray = []
	for seed: int in range(1, SITE_SEEDS + 1):
		var d: WorldData = DungeonGen.generate2(seed)
		var f: BossFight = saint_of(d, seed)
		var site: BossFight.Site = f.site()
		var bytes: PackedByteArray = WorldSnapshot.site_bytes(site)
		var end: Array[int] = [0]
		var got: BossFight.Site = WorldSnapshot.read_site(bytes, 1, d.size, end)
		sizes[bytes.size()] = sizes.get(bytes.size(), 0) + 1
		if f.sim == null or bytes.size() != 1 + WorldSnapshot.SITE_BYTES + WorldSnapshot.SITE_PILLAR_BYTES * f.pillars.size() or got == null \
				or got.describe() != site.describe() or end[0] != bytes.size() or Arena.spawn_feet(got.home) != f.sim.home:
			wrong.append("%d: %s" % [seed, site.describe()])
	check(wrong.is_empty(), "the saint's site round trips on seeds 1..%d (wrong: %s)" % [SITE_SEEDS, ", ".join(wrong)])
	note("the saint's sites: bytes %s in %d ms" % [str(sizes), Time.get_ticks_msec() - t0])
	# A piece built on its home tile: it sleeps beside it; the site names that tile, and a client's home is the host's.
	var dug: WorldData = DungeonGen.generate2(1)
	var plain: BossFight = saint_of(dug, 1)
	var tile: Vector2i = plain.room.home_tile
	check(plain.site().home == tile, "a free home: the room's home tile")
	dug.set_value(WorldData.Layer.PLACEABLE, tile, WorldData.PLACEABLE_ANVIL)
	var moved: BossFight = saint_of(dug, 1)
	var ms: BossFight.Site = moved.site()
	var end2: Array[int] = [0]
	var back: BossFight.Site = WorldSnapshot.read_site(WorldSnapshot.site_bytes(ms), 1, dug.size, end2)
	check(ms.home != tile and back != null and back.home == ms.home and Arena.spawn_feet(back.home) == moved.sim.home,
		"an anvil on its home tile: the site names the tile it sleeps on (%s, the room's %s)" % [str(ms.home), str(tile)])


func _check_snapshot() -> void:
	var d: WorldData = DungeonGen.generate2(1)
	d.progress = WorldProgress.new()
	var file_before: PackedByteArray = WorldSnapshot.raw_bytes(d)
	var f: BossFight = saint_of(d, 1)
	check(d.boss_fight == f and WorldSnapshot.raw_bytes(d) == file_before, "2-4c: the saint sets itself on its map's data like the leader; the file's bytes stay")
	d.boss_fight = f  # what a session host's saint does (2-4c's host step)
	var n: int = f.pillars.size()
	var file: PackedByteArray = WorldSnapshot.raw_bytes(d)
	var wire: PackedByteArray = WorldSnapshot.raw_bytes(d, true)
	check(file == file_before and file[file.size() - 1] == 0, "a world file's bytes: no site, the fight on the map or not")
	check_eq(wire.size(), file.size() + WorldSnapshot.SITE_BYTES + WorldSnapshot.SITE_PILLAR_BYTES * n, "the wire's: the site (11 B + 6 B a pillar)")
	var got: WorldData = WorldSnapshot.decode_raw(wire, true)
	check(got != null and got.boss_site != null and got.boss_site.describe() == f.site().describe() and got.content_hash() == d.content_hash(),
		"the site comes across on the wire (%s)" % (got.boss_site.describe() if got != null and got.boss_site != null else "none"))
	check(WorldSnapshot.decode_raw(wire) == null, "a world file with the saint's site is refused")
	var plain: WorldData = WorldSnapshot.decode_raw(file)
	check(plain != null and plain.boss_site == null and WorldSnapshot.decode_raw(file, true) != null, "the file's bytes read either way, no site")
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(d)
	var joined: WorldData = WorldSnapshot.unpack(packed.bytes, packed.raw_size)
	check(packed.raw_size == wire.size() and joined != null and joined.boss_site != null and joined.boss_site.describe() == f.site().describe()
		and joined.map_id == Config.MAP_DUNGEON2, "encode / unpack: the snapshot a player entering map 2 gets carries it")
	# The first dungeon: the leader's site in a file and on the wire alike (world files unchanged).
	var d1: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a1: Arena = Arena.new()
	a1.setup(d1, Config.DEFAULT_SEED)
	a1.boss = BossFight.new()
	a1.boss.setup(a1, Config.DEFAULT_SEED)
	var f1: PackedByteArray = WorldSnapshot.raw_bytes(d1)
	var g1: WorldData = WorldSnapshot.decode_raw(f1)
	check(f1 == WorldSnapshot.raw_bytes(d1, true) and g1 != null and g1.boss_site != null and WorldSnapshot.decode_raw(f1, true) != null,
		"the leader's site: the same bytes in a file and on the wire")
	# Never on the surface, wire or not.
	var s: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var on_surface: PackedByteArray = WorldSnapshot.raw_bytes(s, true).slice(0, -1)
	on_surface.append_array(WorldSnapshot.site_bytes(f.site()))
	check(WorldSnapshot.decode_raw(on_surface, true) == null and WorldSnapshot.decode_raw(on_surface) == null, "a boss site on the surface is refused")


# --- the saint on a client (2-4c, the client) ---------------------------------------------------------------------------------

const PALADIN: String = "paladin"
const ARCHER: String = "archer"
const CLERIC: String = "cleric"
const MINER: String = "miner"
const TICK: float = 1.0 / 60.0


## A host's saint (its arena logging: every event a client gets) and a client's NetCombat on its map as the second dungeon's snapshot brings it,
## over a link (tests/test_net_kinds.gd's Wire with the boss): a batch with the boss block every tick, the events as they come. What the host's
## view draws, its body and what its view hears are kept by tick, to compare a client drawing behind it.
class SaintWire:
	extends RefCounted
	var host: Arena
	var fight: BossFight
	var nc: NetCombat = NetCombat.new()
	var link: LinkSim
	var players: Array[Player] = []
	var tick: int = 999
	var behind: int = 0
	var ok: bool = false
	## By host tick: its view's warnings, flashes and pools (warnings()), its body [hp, ward_ticks, awake], what its view hears (heard()).
	var drawn: Dictionary[int, PackedStringArray] = {}
	var bodies: Dictionary[int, Array] = {}
	var sounds: Dictionary[int, PackedStringArray] = {}
	var _host_heard: Array[int] = [0]

	## `p_host`: another's fight than the saint's (test_boss3).
	func _init(pillars: Array[Vector2i], lag_ms: int = 0, loss: float = 0.0, p_seed: int = 1, p_host: Arena = null) -> void:
		host = p_host if p_host != null else Boss2Test.saint_on(pillars)
		host.logging = true
		host.now = tick
		fight = host.boss
		link = LinkSim.new(lag_ms, loss, p_seed)
		behind = roundi(lag_ms / 2.0 * Config.NET_TICK_RATE / 1000.0)
		var cd: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(host.data, true), true)
		ok = cd != null and cd.boss_site != null
		if cd != null:
			cd.progress = WorldProgress.new()
			nc.reset(host.map_id, cd)

	func mirror() -> BossFight:
		return nc.arena.boss if nc.arena != null else null

	func fresh() -> float:
		return float(tick - behind)

	## One host tick (its players stand, kept whole), its messages on their way, the due ones taken, the client's picture at its newest time.
	func step() -> void:
		tick += 1
		host.now = tick
		for p: Player in players:
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(), TICK)
		host.step(players)
		var events: Array[NetProtocol.ShotEvent] = host.shot_events.duplicate()
		host.shot_events.clear()
		drawn[tick] = warnings(fight, host)
		bodies[tick] = [fight.sim.hp, fight.sim.ward_ticks, fight.sim.awake()]
		sounds[tick] = heard(fight, _host_heard)
		var now_ms: int = tick * 50 / 3
		var batch: PackedByteArray = NetProtocol.encode_enemies(tick, host.map_id, host.shrine_hp_now(), host.enemy_states(tick),
			NetProtocol.boss_of(fight, tick))
		link.pass_through(func() -> void: nc.on_batch(NetProtocol.decode_enemies(batch), batch, false), now_ms)
		if not events.is_empty():
			var shots: PackedByteArray = NetProtocol.encode_shots(host.map_id, events)
			link.delay(func() -> void: nc.on_shots(NetProtocol.decode_shots(shots)), now_ms)
		link.poll(now_ms)
		nc.sample(fresh(), SessionClient.interp_delay_ticks())

	## Fight `f`'s warnings and what only shows, and arena `a`'s pools, one line each (c circle, b beam, f flash, p pool; a beam's id left out:
	## each side numbers them its own way).
	static func warnings(f: BossFight, a: Arena) -> PackedStringArray:
		var out: PackedStringArray = []
		for c: BossFight.Circle in f.circles:
			out.append("c%d@%s r%.1f a%d/%d e%s p%s" % [c.id, c.pos, c.radius, c.age, c.telegraph, c.erupted, c.pool])
		for m: BossFight.Beam in f.beams:
			if f.id == BossSim.DEMON:  # its go every way, and the wire's angle is of 65536
				out.append("b%.2f,%.2f@%s l%.1f a%d s%s %d/%d" % [snappedf(m.dir.x, 0.01) + 0.0, snappedf(m.dir.y, 0.01) + 0.0, m.from, m.length, m.age, m.struck, m.shown, m.show])
				continue
			out.append("b%s@%s l%.2f a%d s%s %d/%d w%.1f" % [m.dir, m.from, m.length, m.age, m.struck, m.shown, m.show, m.half_width])
		for fl: BossFight.Flash in f.flashes:
			out.append("f%s@%s r%.1f a%d" % [fl.what, fl.pos, fl.radius, fl.age])
		for pool: Arena.Fire in a.pools:
			out.append("p%d@%s r%.1f a%d/%d" % [pool.id, pool.pos, pool.radius, pool.age, pool.ticks])
		for fire: Arena.Fire in a.fires:
			out.append("g%d@%s r%.1f a%d/%d" % [fire.id, fire.pos, fire.radius, fire.age, fire.ticks])
		return out

	## What SaintView.hear plays for fight `f` now, `last[0]` the last id it heard (moved on): the flashes' sounds by kind, the cross's light once.
	static func heard(f: BossFight, last: Array[int]) -> PackedStringArray:
		var out: PackedStringArray = []
		var top: int = last[0]
		for fl: BossFight.Flash in f.flashes:
			if fl.id > last[0]:
				out.append(String(fl.what))
			top = maxi(top, fl.id)
		for m: BossFight.Beam in f.beams:
			if m.struck and m.id > last[0]:
				if m.id == f.beams[0].id:
					out.append("light")
				top = maxi(top, m.id)
		last[0] = top
		return out

	func free_players() -> void:
		for p: Player in players:
			if is_instance_valid(p):
				p.free()
		players.clear()


## What a client run beside a host has differed in so far (_run_same).
class Same:
	extends RefCounted
	var off: int = 0
	var first: String = ""
	var sound_off: int = 0
	var first_sound: String = ""
	var body_off: int = 0
	var first_body: String = ""
	var ids_wrong: int = 0
	var rings: int = 0
	var sounds: Dictionary[String, int] = {}
	var heard: Array[int] = [0]
	var seen: Dictionary[int, bool] = {}
	var top: int = 0

	## The ids client fight `m` shows (flashes and beams) not seen before must go past every one seen before (SaintView's sounds).
	func note_ids(m: BossFight) -> void:
		var fresh: Array[int] = []
		for fl: BossFight.Flash in m.flashes:
			if not seen.has(fl.id):
				fresh.append(fl.id)
		for b: BossFight.Beam in m.beams:
			if not seen.has(b.id):
				fresh.append(b.id)
		fresh.sort()
		for id: int in fresh:
			if id <= top:
				ids_wrong += 1
			top = maxi(top, id)
			seen[id] = true


## Count `k` of `d` (0 when it has none).
static func _n(d: Dictionary, k: String) -> int:
	var v: int = d.get(k, 0)
	return v


## A paladin and an archer standing by the saint's home (within its slam's trigger: it does not walk off home).
func _wire_party(w: SaintWire) -> Array[Player]:
	var p: Player = Player.new()
	p.setup(w.host.data, PALADIN, BossTest.near_home(w.host, Vector2(0, 28)))
	var q: Player = Player.new()
	q.setup(w.host.data, ARCHER, BossTest.near_home(w.host, Vector2(-24, 16)))
	w.players = [p, q]
	return w.players


## Steps `w` until `done` (at most `most` ticks), comparing its client (no lag) with the host every tick: the warnings, flashes and pools at its
## newest time, the body (HP, the ring) a buffer behind, the sounds, the ids (into `s`).
func _run_same(w: SaintWire, done: Callable, most: int, s: Same) -> void:
	var delay: int = roundi(SessionClient.interp_delay_ticks())
	var t: int = 0
	while t < most and not done.call():
		w.step()
		t += 1
		var m: BossFight = w.mirror()
		var mine: PackedStringArray = SaintWire.warnings(m, w.nc.arena)
		if mine != w.drawn[w.tick]:
			s.off += 1
			if s.first.is_empty():
				s.first = "tick %d: host [%s] client [%s]" % [w.tick, " | ".join(w.drawn[w.tick]), " | ".join(mine)]
		var heard_now: PackedStringArray = SaintWire.heard(m, s.heard)
		if heard_now != w.sounds[w.tick]:
			s.sound_off += 1
			if s.first_sound.is_empty():
				s.first_sound = "tick %d: host %s client %s" % [w.tick, w.sounds[w.tick], heard_now]
		for what: String in heard_now:
			s.sounds[what] = s.sounds.get(what, 0) + 1
		s.note_ids(m)
		var at: int = w.tick - delay
		if w.bodies.has(at) and w.bodies[at][2]:
			if m.sim.hp != w.bodies[at][0] or m.sim.ward_ticks != w.bodies[at][1]:
				s.body_off += 1
				if s.first_body.is_empty():
					s.first_body = "tick %d: host hp %d ring %d, client hp %d ring %d" % [at, w.bodies[at][0], w.bodies[at][1], m.sim.hp,
						m.sim.ward_ticks]
			if w.bodies[at][1] > 0:
				s.rings += 1


## The heretics of `ids` drawn up on arena `a`.
static func _up_of(a: Arena, ids: Array[int]) -> int:
	var n: int = 0
	for h: HereticSim in a.heretics:
		if ids.has(h.id) and h.alive():
			n += 1
	return n


## What a player alone sees and hears of the saint is what a client sees and hears: a + and an x cross (a pillar cutting a beam, broken while the
## beams wait: measured again on both), the slam, a scatter and its pools, the ring of a blow a pool halved, phase 2's call (its scatter, its
## pools, the roots rising, the bloated ones), then a wipe while a cross waits that clears the circles, the beams, the pools and those it called.
func _check_same_as_alone() -> void:
	var w: SaintWire = SaintWire.new([Vector2i(21, 13), Vector2i(24, 19)])
	if not check(w.ok and w.mirror() != null and w.mirror().saint(), "the client's mirror is the saint's (its site from the second dungeon's snapshot)"):
		return
	var f: BossFight = w.fight
	var m: BossFight = w.mirror()
	check(m.sim.hp_max == roundi(Config.BOSS2["hp_base"]) and m.sim.home == f.sim.home and m.pillars.size() == 2,
		"the mirror: asleep at home, the saint's HP, two pillars")
	var party: Array[Player] = _wire_party(w)
	var s: Same = Same.new()
	f.test_attack = CROSS
	var lengths: Array[float] = []
	var crossed: Callable = func() -> bool:
		if lengths.is_empty() and f.sim.state == BossSim.State.ATTACK and f.sim.attack == CROSS and f.sim.state_ticks == 20:
			lengths.append(f.beams[3].length)  # the +'s up beam, cut by the first pillar
			f.set_pillar_hits(0, BossFight.Pillar.hits_per_state() * 3)  # rubble now: the waiting beam goes its whole way from the next tick
		elif lengths.size() == 1 and f.beams.size() == 4 and not f.beams[3].struck:
			lengths.append(f.beams[3].length)
		return f.stat("crosses") >= 2 and f.sim.state != BossSim.State.ATTACK
	_run_same(w, crossed, 600, s)
	check(f.stat("crosses") >= 2 and lengths.size() == 2 and lengths[1] > lengths[0], "two crosses (+, then x); the + up beam %s px, %s px once its pillar fell" % [
		str(lengths[0]) if not lengths.is_empty() else "?", str(lengths[1]) if lengths.size() > 1 else "?"])
	var nb: NetBoss = w.nc.boss
	check(_n(nb.crosses_seen, "plus") >= 1 and _n(nb.crosses_seen, "x") >= 1, "the client heard a + and an x (%s)" % str(nb.crosses_seen))
	f.test_attack = SLAM
	_run_same(w, func() -> bool: return f.stat("slams") >= 1 and f.sim.state != BossSim.State.ATTACK, 400, s)
	f.test_attack = SCATTER
	_run_same(w, func() -> bool: return f.stat("pools") >= 1 and f.circles.is_empty(), 400, s)
	check(f.stat("slams") >= 1 and f.stat("pools") >= 1, "a slam, and a scatter whose circles left %d pools" % f.stat("pools"))
	# The ring: a blow a pool under it halved.
	f.test_attack = BossSim.Attack.NONE
	_run_same(w, func() -> bool: return f.sim.state != BossSim.State.ATTACK, 200, s)
	f.frozen = true
	var lying: Arena.Fire = null
	for pool: Arena.Fire in w.host.pools:
		lying = pool if pool.saint and lying == null else lying
	if not check(lying != null, "a pool of its scatter still lies"):
		w.free_players()
		return
	f.sim.pos = lying.pos  # it stands in a pool its scatter left (a pool laid between ticks would age apart from every pool of play)
	_run_same(w, func() -> bool: return false, roundi(SessionClient.interp_delay_ticks()) + 2, s)
	var hp: int = f.sim.hp
	f.hit(40, party[0].get_instance_id())
	check(f.sim.ward_ticks > 0 and hp - f.sim.hp == 20, "a blow on the pool: halved (%d of 40)" % (hp - f.sim.hp))
	_run_same(w, func() -> bool: return false, 30, s)
	check(s.rings >= Config.SAINT_WARD_SHOW_TICKS - 1, "the client drew the ring tick by tick as the host (%d ticks)" % s.rings)
	check(f.warded() and m.warded(), "its feet on the pool on both (the motes)")
	f.frozen = false
	# Phase 2: its call (the scatter first, the roots out of its pools as they land, the bloated ones).
	f.sim.hp = f.sim.hp_max / 2 + 3
	f.hit(20, party[0].get_instance_id())
	check(f.sim.phase == 2, "phase 2")
	_run_same(w, func() -> bool: return f.sim.adds_called and f.flashes.is_empty(), 600, s)
	check(f.stat("adds_rooted") >= 1 and f.stat("adds") >= 1, "the call: %d roots, %d bloated" % [f.stat("adds_rooted"), f.stat("adds")])
	check_eq(_n(nb.flashes_seen, "rise"), f.stat("adds_rooted"), "the client derived a rising for each root")
	var roots: int = 0
	var on_rise: int = 0
	for h: HereticSim in w.nc.arena.heretics:
		if h.kind == &"root":
			roots += 1
			for r: Array in nb.rises:
				on_rise += 1 if r[1] == h.pos else 0
	check(roots == f.stat("adds_rooted") and on_rise == roots, "each root drawn exactly on its rising's spot (SaintView.below hides it there): %d of %d" % [
		on_rise, roots])
	# A wipe while a cross waits (nobody left in its room): everything of the fight goes on the client too.
	f.test_attack = CROSS
	_run_same(w, func() -> bool: return f.sim.state == BossSim.State.ATTACK and f.sim.attack == CROSS and f.sim.state_ticks == 10, 600, s)
	var adds: Array[int] = f.sim.adds.duplicate()
	var had: String = "%d beams, %d pools, %d of its called up" % [m.beams.size(), w.nc.arena.pools.size(), _up_of(w.nc.arena, adds)]
	check(m.beams.size() == 4 and not w.nc.arena.pools.is_empty() and _up_of(w.nc.arena, adds) > 0, "before the wipe the client has %s" % had)
	for p: Player in party:
		p.teleport(Vector2(3, 3) * Config.TILE)  # out of its room: it does not wake again
	f.reset("wipe")
	_run_same(w, func() -> bool: return false, roundi(SessionClient.interp_delay_ticks()) + 4, s)
	check(m.beams.is_empty() and m.circles.is_empty() and w.nc.arena.pools.is_empty() and _up_of(w.nc.arena, adds) == 0
		and m.sim.state == BossSim.State.SLEEP and m.sim.hp == m.sim.hp_max, "after the wipe no beam, circle, pool or one it called on the client; asleep and whole (had %s)" % had)
	check_eq(s.off, 0, "every tick the client drew the host's circles, beams, flashes and pools (%s)" % (s.first if not s.first.is_empty() else "same"))
	check_eq(s.sound_off, 0, "and heard what the host's view hears (%s; %s)" % [str(s.sounds), s.first_sound if not s.first_sound.is_empty() else "same"])
	check_eq(s.body_off, 0, "its HP and ring a buffer behind as the host's (%s)" % (s.first_body if not s.first_body.is_empty() else "same"))
	check_eq(s.ids_wrong, 0, "every new flash or beam id past the ones before")
	check(_n(s.sounds, "light") >= 2 and _n(s.sounds, "slam") >= 1 and _n(s.sounds, "land") >= 2 and _n(s.sounds, "rise") >= 1,
		"the light, the slam, the landings and the rising were heard (%s)" % str(s.sounds))
	w.free_players()


## The call over a lossy link (100 ms round trip, 5 % lost): every root's rising on the client at the host's places, every flash drawn at the
## host's place and age for that tick whenever its event came, the roots and bloated ones there, its pools; then its death clears it all there.
func _check_call_under_loss() -> void:
	for seed: int in [3, 11]:
		var w: SaintWire = SaintWire.new([Vector2i(21, 13)], 100, 5.0, seed)
		if not check(w.ok, "seed %d: the wire's client has the saint" % seed):
			return
		var f: BossFight = w.fight
		var party: Array[Player] = _wire_party(w)
		w.step()
		f.sim.hp = f.sim.hp_max / 2 + 3
		f.hit(20, party[0].get_instance_id())
		var off: int = 0
		var first: String = ""
		var drawn: Dictionary[String, int] = {}
		var host_rises: Dictionary[Vector2, bool] = {}
		var t: int = 0
		while t < 900 and not (t > 200 and f.sim.adds_called and f.flashes.is_empty()):
			w.step()
			t += 1
			for fl: BossFight.Flash in f.flashes:
				if fl.what == &"rise":
					host_rises[fl.pos] = true
			var at: int = floori(w.fresh())
			for mf: BossFight.Flash in w.mirror().flashes:
				var line: String = "f%s@%s r%.1f a%d" % [mf.what, mf.pos, mf.radius, mf.age]
				drawn[String(mf.what)] = drawn.get(String(mf.what), 0) + 1
				if not w.drawn.has(at) or not w.drawn[at].has(line):
					off += 1
					first = first if not first.is_empty() else "tick %d: %s not in [%s]" % [at, line, " | ".join(w.drawn[at] if w.drawn.has(at) else PackedStringArray())]
		for k: int in w.behind + 12:
			w.step()
		var m: BossFight = w.mirror()
		var nb: NetBoss = w.nc.boss
		check(f.stat("adds_rooted") >= 1 and _n(nb.flashes_seen, "rise") == f.stat("adds_rooted") and host_rises.size() == f.stat("adds_rooted"),
			"seed %d: %d roots rose on the host, the client derived %d" % [seed, f.stat("adds_rooted"), _n(nb.flashes_seen, "rise")])
		var places: bool = nb.rises.size() == host_rises.size()
		for r: Array in nb.rises:
			places = places and host_rises.has(r[1])
		check(places, "seed %d: at the host's places" % seed)
		check_eq(off, 0, "seed %d: every flash the client drew at the host's place and age for that tick (%s; %s)" % [seed, str(drawn),
			first if not first.is_empty() else "same"])
		check(_n(nb.flashes_seen, "land") >= f.stat("pools") and _n(drawn, "land") > 0, "seed %d: every landing (%d pools on the host)" % [seed,
			f.stat("pools")])
		check(w.nc.foe_kinds.has("root") and w.nc.foe_kinds.has("bloated"), "seed %d: the roots and the bloated ones came (%s)" % [seed,
			str(w.nc.foe_kinds.keys())])
		var host_pools: int = 0
		for line2: String in w.drawn[floori(w.fresh())]:
			host_pools += 1 if line2.begins_with("p") else 0
		check(host_pools > 0 and w.nc.arena.pools.size() == host_pools, "seed %d: its pools on the client (%d, the host %d)" % [seed,
			w.nc.arena.pools.size(), host_pools])
		w.host.slots[party[0].get_instance_id()] = 2
		w.nc.local_slot = 2
		f.hit(f.sim.hp * 4, party[0].get_instance_id())
		for k2: int in w.behind + roundi(SessionClient.interp_delay_ticks()) + 40:
			w.step()
		check(not f.sim.alive() and m.sim.state == BossSim.State.DEAD and m.circles.is_empty() and m.beams.is_empty() and w.nc.arena.pools.is_empty()
			and w.nc.arena.heretics.is_empty(), "seed %d: killed: dead on the client, its ground and those it called gone" % seed)
		check(w.nc.won != null and w.nc.won.sub == WorldProgress.BOSS_SAINT and w.nc.won.ticks == f.record.ticks and w.nc.won.row == f.record.by[party[0].get_instance_id()],
			"seed %d: what he did in it, told as the saint's" % seed)
		w.free_players()


# --- the rig ------------------------------------------------------------------------------------------------------------------

## The second dungeon's saint on the host (its room and pillars from the world seed).
static func saint_here(r: Rig) -> BossFight:
	var a: Arena = r.host.arenas.get(Config.MAP_DUNGEON2, null)
	return a.boss if a != null else null


## Client `c` sent down to the second dungeon by the host and put at `at` there; true once its map entry came.
func _down2(r: Rig, c: Client, at: Vector2) -> bool:
	var m: NetMember = hm(r, c)
	r.host.move_to_map(m, Config.MAP_DUNGEON2)
	m.player.teleport(at)
	for i: int in 8 + r.delay:
		_tick(r)
		if c.s.local.map_id == Config.MAP_DUNGEON2 and not r.host.streams.has(c.peer):
			return true
	return c.s.local.map_id == Config.MAP_DUNGEON2


## Client `c`'s mirror fight drawn at the host's tick now (the rig delivers within the tick).
func _mirror2(r: Rig, c: Client) -> BossFight:
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena.boss if c.s.client.combat.arena != null else null


## Fight `f`'s beams, one line each (no ids).
static func beams_text(f: BossFight) -> String:
	if f == null:
		return "none"
	var parts: PackedStringArray = []
	for m: BossFight.Beam in f.beams:
		parts.append("%s@%s l%.2f a%d s%s %d" % [m.dir, m.from, m.length, m.age, m.struck, m.shown])
	return " | ".join(parts)


## A player arriving in mid-cross (a joiner going down while the beams wait) draws the host's four beams, their angles and lengths, from its first
## tick there until their light is out, and the next cross's other set too.
func _check_joiner_mid_cross() -> void:
	rig_dungeon2 = true
	var r: Rig = _rig(PALADIN)
	var f: BossFight = saint_here(r)
	if not check(f != null and f.sim != null and f.saint(), "the host's second dungeon has the saint"):
		_free_rig(r)
		return
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON2)
	r.s.local.player.teleport(Arena.spawn_feet(f.room.home_tile + Vector2i(0, 2)))
	f.test_attack = CROSS
	var t: int = 0
	while not (f.sim.state == BossSim.State.ATTACK and f.sim.attack == CROSS and f.sim.state_ticks == 4) and t < 600:
		_tick(r)
		t += 1
	if not check(t < 600, "the saint woke for the host and began a cross (%d ticks)" % t):
		_free_rig(r)
		return
	var start: int = r.s.tick - 4
	var c: Client = _join(r, 301, ARCHER)
	var down: bool = _down2(r, c, Arena.spawn_feet(f.room.home_tile + Vector2i(-2, 3)))
	check(down and f.sim.state == BossSim.State.ATTACK and f.sim.attack == CROSS and f.sim.state_ticks < BossSim.strike_tick(CROSS),
		"the archer arrived while the beams wait (tick %d of the cross)" % f.sim.state_ticks)
	var off: int = 0
	var compared: int = 0
	var first: String = ""
	var crosses: int = f.stat("crosses")
	t = 0
	while t < 400 and f.stat("crosses") < crosses + 2:
		var host_beams: String = beams_text(f)
		var mine: String = beams_text(_mirror2(r, c))
		compared += f.beams.size()
		if host_beams != mine:
			off += 1
			if first.is_empty():
				first = "tick %d: host [%s] client [%s]" % [r.s.tick, host_beams, mine]
		_tick(r)
		t += 1
	check(compared > 0 and off == 0, "the joiner drew the host's beams every tick (%d beams compared; %s)" % [compared, first if not first.is_empty() else "same"])
	var nb: NetBoss = c.s.client.combat.boss
	check(nb != null and nb.attack_ticks.has("cross") and nb.attack_ticks["cross"].has(start), "its map entry brought the cross under way (started at %d)" % start)
	check(nb != null and _n(nb.crosses_seen, "plus") >= 1 and _n(nb.crosses_seen, "x") >= 1, "a + and an x (%s)" % (str(nb.crosses_seen) if nb != null else "none"))
	_free_rig(r)


## A player arriving just after the scatter landed (its pools new, the landings' flashes still showing) draws what the host shows, the flashes
## too, every tick until they are out: the map entry sends each landed circle again while its flash lasts (BossFight.snapshot_events) and the
## client derives the flash from it as from a circle it saw land.
func _check_joiner_after_landing() -> void:
	rig_dungeon2 = true
	var r: Rig = _rig(PALADIN)
	var f: BossFight = saint_here(r)
	if not check(f != null and f.sim != null and f.saint(), "the host's second dungeon has the saint (a joiner after a landing)"):
		_free_rig(r)
		return
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON2)
	r.s.local.player.teleport(Arena.spawn_feet(f.room.home_tile + Vector2i(0, 2)))
	f.test_attack = SCATTER
	var ps: Array[Player] = [r.s.local.player]
	var t: int = 0
	while t < 900 and not (_lands(f) > 0 and f.circles.is_empty()):
		_whole(ps)
		_tick(r)
		t += 1
	if not check(t < 900, "the saint's scatter landed for the host (%d ticks)" % t):
		_free_rig(r)
		return
	var c: Client = _join(r, 305, ARCHER)
	ps.append(hm(r, c).player)
	var down: bool = _down2(r, c, Arena.spawn_feet(f.room.home_tile + Vector2i(-2, 3)))
	var ha: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	check(down and _lands(f) > 0 and f.circles.is_empty(), "the archer arrived after the landing, its flashes still showing (%d)" % _lands(f))
	var off: int = 0
	var lands: int = 0
	var first: String = ""
	for i: int in BossFight.FLASH_TICKS + 12:
		_whole(ps)
		_tick(r)
		var m: BossFight = _mirror2(r, c)
		var host_sees: String = " | ".join(SaintWire.warnings(f, ha))
		var mine: String = " | ".join(SaintWire.warnings(m, c.s.client.combat.arena)) if m != null else "none"
		lands += _lands(f)
		if host_sees != mine:
			off += 1
			if first.is_empty():
				first = "tick %d: host [%s] client [%s]" % [r.s.tick, host_sees, mine]
	check(lands > 0 and off == 0, "the joiner drew the host's landings, pools and all every tick (%d flashes compared; %s)" % [lands,
		first if not first.is_empty() else "same"])
	_free_rig(r)


## The landing flashes fight `f` shows now.
static func _lands(f: BossFight) -> int:
	var n: int = 0
	for fl: BossFight.Flash in f.flashes:
		if fl.what == &"land":
			n += 1
	return n


## A client's prediction stops at the saint's standing pillars from its first tick on the second dungeon (its mirror, made at the map entry from
## the snapshot's site, blocks their tiles): walking at one from the tile below, it never stands where the host's map would not let it.
func _check_pillar_from_first_tick() -> void:
	rig_dungeon2 = true
	var r: Rig = _rig(CLERIC)
	var f: BossFight = saint_here(r)
	if not check(f != null and f.sim != null and not f.pillars.is_empty(), "the saint's room has pillars"):
		_free_rig(r)
		return
	f.frozen = true
	var c: Client = _join(r, 302, MINER)
	var p: BossFight.Pillar = f.pillars[0]
	var walk: NetBot.Action = NetBot.Action.new()
	walk.dir = Vector2i.UP
	c.action = walk
	var m: NetMember = hm(r, c)
	r.host.move_to_map(m, Config.MAP_DUNGEON2)
	m.player.teleport(Arena.spawn_feet(p.tile + Vector2i(0, 1)))
	var first: int = -1
	var blocked: bool = false
	var inside: int = 0
	for i: int in 40 + r.delay:
		_tick(r)
		if c.s.local.map_id != Config.MAP_DUNGEON2:
			continue
		if first < 0:
			first = r.s.tick
			blocked = c.dungeon2.data.blockers.size() >= f.pillars.size()
			for q: BossFight.Pillar in f.pillars:
				blocked = blocked and c.dungeon2.data.blockers.has(q.tile) == q.blocks()
		if not Movement.can_stand(r.dungeon2.data, c.s.local.player.sim_position):
			inside += 1
	c.action = null
	_tick(r, 4)
	check(first > 0 and blocked, "at its first tick there the client's map blocks the pillars' tiles")
	check_eq(inside, 0, "walking at a pillar the client's prediction never stood in it")
	var at: Vector2 = c.s.local.player.sim_position
	check(at == m.player.sim_position and Aim.feet_cell(at) == p.tile + Vector2i(0, 1), "it stands where the host has it, under the pillar (%s, %s)" % [
		str(at), str(m.player.sim_position)])
	_free_rig(r)


## ● gameplay-design §7 R79 in the saint's fight (plan 2-4c §3.3: 2-4b's test once more, with its own pools and its blows between): a client in
## silver armour swinging in one of the saint's pools swings on through every pulse (no prediction code: the HP change is the reconcile's event
## branch), and only the saint's slams stagger it and cut the swing.
func _check_no_flinch_in_fight() -> void:
	rig_dungeon2 = true
	var r: Rig = _rig(CLERIC)
	r.delay = 3
	var f: BossFight = saint_here(r)
	if not check(f != null and f.sim != null, "the host's second dungeon has the saint"):
		_free_rig(r)
		return
	var feet: Vector2 = f.sim.home + Vector2(0, 28)
	var c: Client = _join(r, 303, PALADIN)
	if not check(Movement.can_stand(r.dungeon2.data, feet) and _down2(r, c, feet), "a paladin went down beside the saint"):
		_free_rig(r)
		return
	var m: NetMember = hm(r, c)
	m.player.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
	m.inventory_dirty = true
	f.test_attack = SLAM
	_tick(r, r.delay * 2 + 2)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	if not check(a.add_pool(m.player.sim_position, 22.0, 100000, BossSim.attack_int(SCATTER, "pool_interval"), BossSim.attack_int(SCATTER, "pool_damage"),
			true), "one of the saint's pools under it"):
		_free_rig(r)
		return
	_tick(r, r.delay + 2)
	var attacks: int = m.combat.get("attacks", 0)
	c.action = swing_at(m.player.sim_position + Vector2(24, 0))
	var anims: Array[int] = []
	var ticks: Array[int] = []
	var at: Array[int] = []
	var staggers: Array[int] = []
	var pulses: int = 0
	var was_staggered: bool = m.player.vitals.staggered()
	var hp: int = m.player.vitals.hp
	var t: int = 0
	while t < 600 and (staggers.size() < 2 or pulses < 3):
		_tick(r)
		t += 1
		anims.append(c.s.local.player.action_anim)
		ticks.append(c.s.local.player.action_tick)
		at.append(r.s.tick)
		var now_staggered: bool = m.player.vitals.staggered()
		if now_staggered and not was_staggered:
			staggers.append(r.s.tick)
		elif m.player.vitals.hp < hp:
			pulses += 1
		was_staggered = now_staggered
		hp = m.player.vitals.hp
	c.action = null
	_tick(r, r.delay * 2 + 2)
	var cuts: int = 0
	var stray: Array[int] = []
	for i: int in range(1, anims.size()):
		var was: int = anims[i - 1]
		if was < 0 or anims[i] == was and ticks[i] == ticks[i - 1] + 1 or ticks[i - 1] >= PlayerSim.action_ticks(was) - 1:
			continue
		cuts += 1
		var near: bool = false
		for s: int in staggers:
			near = near or at[i] >= s and at[i] <= s + r.delay * 2 + 4
		if not near:
			stray.append(at[i])
	check(staggers.size() >= 2 and pulses >= 3, "in the saint's pool, its slams staggered it %d times and %d pulses hit it alone" % [staggers.size(),
		pulses])
	check(stray.is_empty(), "silver: the swing was cut only by a slam, never by a pulse (%d cuts; stray at %s, the slams at %s)" % [cuts, str(stray),
		str(staggers)])
	check(cuts >= 1, "the slams do cut it (%d)" % cuts)
	var swung: int = m.combat.get("attacks", 0)
	check(swung - attacks >= 3, "and it swung on on the host (%d swings)" % (swung - attacks))
	_free_rig(r)


## Host-side players `ps` kept whole (the fight's blows land; nobody goes down before the test says so).
static func _whole(ps: Array[Player]) -> void:
	for p: Player in ps:
		if p.vitals.alive():
			p.vitals.hp = Config.PLAYER_HP_MAX


## `n` rig ticks with client `c` drawing its picture after each (as a real client does every frame: NetCombat.sample), `ps` kept whole when given.
func _ticks_drawn(r: Rig, c: Client, n: int, ps: Array[Player] = []) -> void:
	for i: int in n:
		_whole(ps)
		_tick(r)
		_mirror2(r, c)


## The saint's call and a wipe through the real host's sends (SessionHost: its batches with the block, its shot events, the map entry; the
## SaintWire cases above take the arena's events straight to a NetCombat). Two on its map wake it (its HP theirs, on the client too); phase 2's
## call brings each rising at the host's place, each one it called by the host's id and kind, and every pool of its scatters. Then both go
## down (a wipe: nobody alive in its room for reset_ticks): it walks home and resets, and the client has no circle, beam, pool or one it
## called left, its mirror asleep and whole, the pillar that lay broken standing again and blocking.
func _check_call_and_wipe_on_rig() -> void:
	rig_dungeon2 = true
	var r: Rig = _rig(PALADIN)
	var f: BossFight = saint_here(r)
	if not check(f != null and f.sim != null and f.saint() and not f.pillars.is_empty(), "the host's second dungeon has the saint"):
		_free_rig(r)
		return
	var c: Client = _join(r, 304, CLERIC)
	var m: NetMember = hm(r, c)
	var ps: Array[Player] = [r.s.local.player, m.player]
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON2)
	r.s.local.player.teleport(Arena.spawn_feet(f.room.home_tile + Vector2i(0, 2)))
	if not check(_down2(r, c, Arena.spawn_feet(f.room.home_tile + Vector2i(-2, 2))), "a cleric went down beside it with the host"):
		_free_rig(r)
		return
	var t: int = 0
	while t < 120 and not f.sim.awake():
		_ticks_drawn(r, c, 1, ps)
		t += 1
	_ticks_drawn(r, c, r.delay * 2 + 4, ps)
	var mirror: BossFight = _mirror2(r, c)
	check(f.sim.awake() and f.sim.woke_with == 2 and f.sim.hp_max == f.sim.own_hp_for(2), "it woke for the two (%d HP)" % f.sim.hp_max)
	check(mirror != null and mirror.saint() and mirror.sim.awake() and mirror.sim.hp_max == f.sim.hp_max, "the client's mirror: the saint, awake, %d HP" % (
		mirror.sim.hp_max if mirror != null else -1))
	# Phase 2: the call.
	f.sim.hp = f.sim.hp_max / 2 + 3
	f.hit(20, r.s.local.player.get_instance_id())
	var host_rises: Dictionary[Vector2, bool] = {}
	var host_pools: Dictionary[Vector2, bool] = {}
	var called: Dictionary[int, String] = {}
	var seen: Dictionary[int, String] = {}
	var client_pools: Dictionary[Vector2, bool] = {}
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	var ca: Arena = c.s.client.combat.arena
	t = 0
	var tail: int = -1
	while t < 900 and tail != 0:
		_ticks_drawn(r, c, 1, ps)
		t += 1
		if tail < 0:
			for fl: BossFight.Flash in f.flashes:
				if fl.what == &"rise":
					host_rises[fl.pos] = true
			for p: Arena.Fire in a.pools:
				host_pools[p.pos] = true
			for h: HereticSim in a.heretics:
				if f.sim.adds.has(h.id):
					called[h.id] = String(h.kind)
			if f.sim.adds_called and f.flashes.is_empty():
				tail = r.delay * 2 + 4  # what the host had until now reaches the client in this many ticks
		else:
			tail -= 1
		for h2: HereticSim in ca.heretics:
			seen[h2.id] = String(h2.kind)
		for p2: Arena.Fire in ca.pools:
			client_pools[p2.pos] = true
	var nb: NetBoss = c.s.client.combat.boss
	check(f.sim.phase == 2 and f.stat("adds_rooted") >= 1 and f.stat("adds") >= 1, "the call on the host: %d roots, %d bloated" % [
		f.stat("adds_rooted"), f.stat("adds")])
	var places: bool = nb != null and nb.rises.size() == host_rises.size() and host_rises.size() == f.stat("adds_rooted")
	if nb != null:
		for rise: Array in nb.rises:
			places = places and host_rises.has(rise[1])
	check(places, "each rising on the client at the host's place (%d)" % host_rises.size())
	var same: int = 0
	for id: int in called:
		same += 1 if seen.get(id, "") == called[id] else 0
	check(not called.is_empty() and same == called.size(), "each one it called on the client, by the host's id and kind (%d of %d: %s)" % [same,
		called.size(), str(called)])
	var pools_in: bool = not host_pools.is_empty()
	for at: Vector2 in host_pools:
		pools_in = pools_in and client_pools.has(at)
	check(pools_in, "every pool of its scatters on the client (%d)" % host_pools.size())
	# A pillar lies broken (the miner's work), then the wipe: both down, nobody alive in its room.
	f.set_pillar_hits(0, BossFight.Pillar.hits_per_state() * 3)
	_ticks_drawn(r, c, r.delay * 2 + 4, ps)
	var tile: Vector2i = f.pillars[0].tile
	check(not c.dungeon2.data.blockers.has(tile) and _mirror2(r, c).pillars[0].fallen, "the broken pillar lies on the client, walkable")
	var adds: Array[int] = f.sim.adds.duplicate()
	t = 0
	while t < 60 and (ps[0].vitals.alive() or ps[1].vitals.alive()):
		for p4: Player in ps:
			if p4.vitals.alive():
				p4.take_hit(Config.PLAYER_HP_MAX * 4)
		_ticks_drawn(r, c, 1)
		t += 1
	check(not ps[0].vitals.alive() and not ps[1].vitals.alive(), "both went down (a wipe)")
	t = 0
	while t < 1500 and f.sim.state != BossSim.State.SLEEP:
		_ticks_drawn(r, c, 1)
		t += 1
	check(f.sim.state == BossSim.State.SLEEP and f.stat("returns") >= 1 and f.stat("resets") >= 1, "it walked home and reset (%d ticks)" % t)
	_ticks_drawn(r, c, r.delay * 2 + roundi(SessionClient.interp_delay_ticks()) + 4)  # its body and those it called are drawn a buffer behind
	mirror = _mirror2(r, c)
	check(mirror != null and mirror.sim.state == BossSim.State.SLEEP and mirror.sim.hp == mirror.sim.hp_max and mirror.circles.is_empty()
		and mirror.beams.is_empty(), "the client's mirror: asleep and whole, no circle or beam (%s, %d/%d)" % [BossSim.STATE_NAMES[mirror.sim.state]
		if mirror != null else "none", mirror.sim.hp if mirror != null else -1, mirror.sim.hp_max if mirror != null else -1])
	check(ca.pools.is_empty() and _up_of(ca, adds) == 0, "no pool or one it called left on the client (%d pools, %d up)" % [ca.pools.size(),
		_up_of(ca, adds)])
	check(mirror != null and mirror.pillars[0].whole() and c.dungeon2.data.blockers.has(tile), "the pillar stands whole again there and blocks")
	# format-29: a call kept on the saint's fight is the world message's second boss's cell (the leader's stays 0), and the client's
	# mirror of the saint takes it.
	var told: int = c.s.client.tally_msgs
	f.call_back()
	check(f.called and r.host.called_bits() == 1 << WorldProgress.BOSS_SAINT, "the saint called: the host's second call bit")
	_ticks_drawn(r, c, r.delay * 2 + 4)
	mirror = _mirror2(r, c)
	var hour: NetProtocol.WorldState = c.s.client.hour
	check(c.s.client.tally_msgs == told + 1 and hour != null and hour.called == 2 and hour.called_at(WorldProgress.BOSS_SAINT)
		and not hour.called_at(WorldProgress.BOSS_LEADER) and mirror != null and mirror.called, "one world message says so, and the saint's mirror is called")
	f.frozen = true
	f.wake(r.host.players_on(Config.MAP_DUNGEON2))
	f.hit(f.sim.hp, c.peer)
	_ticks_drawn(r, c, NetProtocol.boss_death_ticks() + r.delay * 2 + 4)
	check(_mirror2(r, c).sim.state == BossSim.State.DEAD and r.host.called_bits() == 0, "killed: dead on the client too")
	f.call_back()
	_ticks_drawn(r, c, r.delay * 2 + 4)
	mirror = _mirror2(r, c)
	check(mirror.sim.state == BossSim.State.SLEEP and mirror.sim.pos == f.sim.home and mirror.sim.hp == f.sim.hp and mirror.pillars.all(func(p: BossFight.Pillar) -> bool: return p.whole()),
		"called again: the saint sleeps in its room there too, whole (%s, %d of %d)" % [BossSim.STATE_NAMES[mirror.sim.state], mirror.sim.hp, f.sim.hp])
	_free_rig(r)
