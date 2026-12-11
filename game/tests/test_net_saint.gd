extends "res://tests/test_net_combat.gd"
## 2-4c: the corrupted saint in sessions, in one process (the rig of tests/test_net_combat.gd, like tests/test_net_boss.gd for the leader).
##   - the wire (protocol v20): the boss block and BOSS_ATTACK on both dungeons with the attack as its place in that map's boss's list (the
##     leader's bytes as v19's), the block's warded bit, the cross's count, the scatter's circles, RISE: round trips, sizes, every truncation,
##     every field out of range, each on the map it is refused on; a real saint's block and events through the codec (+ and x in turn,
##     cross_beams as the host's beams, the scatter's circles, the ring; a killing blow it halved shows none)
##   - the saint's site: site_bytes / read_site over SITE_SEEDS seeds and with its home moved off a built piece; in the second dungeon's snapshot
##     for the wire (encode / unpack), never in a world file's bytes; the first dungeon's site in both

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
