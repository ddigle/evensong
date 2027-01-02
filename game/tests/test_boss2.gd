extends "res://tests/base_test.gd"
## 2-3, boss 2 the corrupted saint (● gameplay-design §9 R77; every number PROVISIONAL, Config.BOSS2 / BOSS2_ATTACKS): the leader's fight byte for
## byte as before it, the saint's room and pillars from the seed (a dug-into room too), each attack's telegraph, what it hits and misses, + and x
## in turn, beams stopped by a pillar, the pools, their cap and the half damage on every damage path until a pool is cleared or left, phase 2's call
## and its roots' pools, the clean-up (reset, going home, the map emptied, its death: nothing bursts), the relic and its flag, the second
## entrance's spread stopping, the file (formats 1 to 4 read, 5 written; 2-4c: a session's host runs it and writes its live fight), the offline game
## (--boss2) and the pictures' contract (saint_f01).

const B := preload("res://tests/test_boss.gd")
const C := preload("res://tests/test_combat.gd")
const D2 := preload("res://tests/test_dungeon2.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const SpreadTest := preload("res://tests/test_spread.gd")
const NetSavesTest := preload("res://tests/test_net_saves.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")
## The heretic leader's fight of leader_trace() as the build before this piece ran it (recorded on main 6df28cc + r77_world.evw): its wire
## events' bytes, its notes, its random stream and its file section. Recorded again for docs/design/combat.md §5 (the taunt's margin, the class
## threat, the debris without: with those three as they were it is the old one).
## Then ● spine.md 7: +80% HP a player, its HP growing for one who comes while it fights, the seconds in the killed line; was
## df9246fda44ce3d4f383ddb0067f9387 (the same with those three turned back, checked).
## Then a circle under the other of the two in its second half (Config.BOSS_ASIDE); was 54e3bb0caaee08620b3253b8d048632d (the same without it, checked).
## Then ● R124: 1000 HP for 1200, its swing 16 for 22; was b9f85223fb9055499a215e87df17e9d2.
const LEADER_GOLDEN: String = "dfa63ba0b61c3d3f610f3fac6af1ca6e"
## A format 4 world of the build before this piece (seed 7, tier 1, silver mined, tunnels dug into the saint's room, a hurt bloated one).
const FIXTURE_V4: String = "res://tests/fixtures/saves/r77_world.evw"
const SCATTER: int = BossSim.Attack.SCATTER
const CROSS: int = BossSim.Attack.CROSS
const SLAM: int = BossSim.Attack.SLAM

var _nodes: Array[Node] = []
var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_boss2_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	check_eq(leader_trace(), LEADER_GOLDEN, "the leader fight goes as the golden trace has it (new numbers in the rules it runs on are a new trace)")
	_check_tables()
	_check_room()
	_check_scatter()
	_check_scatter_south_wall()
	_check_cross()
	_check_slam()
	_check_way_out()
	_check_stop()
	_check_choice()
	_check_ward()
	_check_cap()
	_check_phase2()
	_check_call_outside()
	_check_clean_up()
	_check_kill()
	_check_spread()
	_check_file()
	_check_session()
	await _check_main()
	await _check_called_back()
	await _check_call_start()
	await _check_kill_saved()
	await _check_old_world()
	_check_view()
	_check_art()
	SaveWorldTest._remove_dir(_dir)
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


# --- helpers ---------------------------------------------------------------------------------------------------------

func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.potions_on = true
	_nodes.append(p)
	return p


## Every empty slot of `inv` takes a full stack: nothing more fits.
func fill(inv: Inventory) -> void:
	inv.add(&"ore_iron", Config.STACK_MATERIAL * inv.size())
	check(inv.free_slots() == 0 and inv.room_for(Config.SAINT_RELIC) == 0, "the bag is full (%d free)" % inv.free_slots())


## A second-dungeon kind of map (open floor) with the saint in test_boss's room.
static func saint_on(pillars: Array[Vector2i] = []) -> Arena:
	var d: WorldData = B.open_dungeon()
	d.map_id = Config.MAP_DUNGEON2
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	a.kinds_on = true
	a.boss = BossFight.new()
	a.boss.setup_saint_with(a, B.test_room(pillars), 1)
	return a


## Attack `a` from the start to `ticks` later, the saint doing nothing else (no new attack: `recover` long).
func attack(a: Arena, what: int, at: Player, party: Array[Player], ticks: int) -> void:
	a.boss.wake(party)
	a.boss.sim.recover = 9999
	a.boss.begin_attack(what, at, party)
	a.boss.sim.recover = 9999
	B.run_world(a, party, ticks)
	a.boss.sim.recover = 9999


static func whole(p: Player) -> void:
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.invuln_ticks = 0
	p.vitals.hurt_ticks = 0


static func lost(p: Player) -> int:
	return Config.PLAYER_HP_MAX - p.vitals.hp


static func pool_at(a: Arena, at: Vector2, saint: bool = true) -> void:
	a.add_pool(at, 22.0, 360, 30, 4, saint)


## A whole logged fight with the leader: a paladin circling it and a miner beside it, a pillar broken, the phase 2 call, a reset, a kill.
## Returns an MD5 of everything it put out.
func leader_trace() -> String:
	var d: WorldData = B.open_dungeon()
	d.progress = WorldProgress.new()
	var pillars: Array[Vector2i] = [Vector2i(17, 12), Vector2i(25, 12)]
	var a: Arena = B.fight_on(d, B.test_room(pillars))
	a.logging = true
	var out: PackedByteArray = PackedByteArray()
	var p: Player = player(d, "paladin", B.near_home(a, Vector2(0, 24)))
	var m: Player = player(d, "miner", B.near_home(a, Vector2(60, 0)))
	var party: Array[Player] = [p, m]
	for t: int in 3600:
		p.sim_position = a.boss.sim.home + Vector2.from_angle(t / 90.0) * (30.0 + 50.0 * absf(sin(t / 200.0)))
		p.vitals.hp = Config.PLAYER_HP_MAX
		m.vitals.hp = Config.PLAYER_HP_MAX
		if t % 30 == 0:
			a.boss.hit(7, p.get_instance_id())
		if t == 900:
			for i: int in 20:
				a.boss.blow(0, m.get_instance_id(), true)
		if t == 1500:
			a.boss.hit(a.boss.sim.hp / 2 + 40, m.get_instance_id())
		if t == 2400:
			a.boss.reset("trace")
		if t == 3300:
			a.boss.hit(100000, p.get_instance_id())
		for e: EditLog.WorldEdit in a.step(party):
			EditLog.apply_to_data(d, e)
		if not a.shot_events.is_empty():
			out.append_array(NetProtocol.encode_shots(d.map_id, a.shot_events))
			a.shot_events.clear()
		if t % 100 == 0:
			out.append_array((a.boss.describe() + str(a.boss.rng.state) + str(a.heretics.size())).to_utf8_buffer())
			out.append_array(WorldSave._boss_bytes(a.boss))
	out.append_array("\n".join(a.boss.take_events()).to_utf8_buffer())
	return WorldSnapshot.md5(out).hex_encode()


# --- the numbers and the room ------------------------------------------------------------------------------------------------

func _check_tables() -> void:
	check(BossSim.Attack.BURN == 3 and SCATTER == 4 and BossSim.Anim.CAST == 5 and BossSim.Anim.SCATTER == 6,
		"the saint's attacks and sheets are appended: the leader's keep their numbers")
	var missing: PackedStringArray = []
	for key: String in Config.BOSS:
		if key != "phase2_bolts" and not Config.BOSS2.has(key):
			missing.append(key)
	check(missing.is_empty(), "BOSS2 has BOSS's keys: %s" % ", ".join(missing))
	var bloated: Dictionary = Config.HERETIC_KINDS[&"bloated"]
	for keys: Array in [["radius_px", "pool_radius_px"], ["pool_ticks", "pool_ticks"], ["pool_interval", "pool_interval"], ["pool_damage", "pool_damage"]]:
		check_eq(BossSim.attack_num(SCATTER, str(keys[0])), float(str(bloated[keys[1]])), "its pools are the bloated one's: %s" % keys[1])
	check(BossSim.hp_for(1) == 1000 and NetProtocol.VERSION == WIRE_VERSION, "the leader's own HP (● R124), the wire's version")


func _check_room() -> void:
	var counts: Dictionary[int, int] = {}
	for i: int in 80:
		var by: DungeonSet = DungeonSet.OLD if i < 20 else DungeonSet.WIDE  # seeds 1..20, and R112's 1..60
		var s: int = i + 1 if i < 20 else i - 19
		var size: Vector2i = by.sizes[Config.MAP_DUNGEON2]
		var r: BossRoom.Layout = BossRoom.for_saint(s, size)
		var d: WorldData = DungeonGen.generate2(s, size)
		counts[r.pillars.size()] = counts.get(r.pillars.size(), 0) + 1
		if r.room != DungeonGen.boss2_room(s, size) or r.pillars.size() < roundi(Config.BOSS_PILLARS["min_count"]) \
				or not Movement.can_stand(d, r.home_feet()) or r.doors.is_empty():
			fail("seed %d: %s" % [s, r.describe()])
	note("the saint's pillars on seeds 1..20 and the wide 1..60: %s" % counts)
	# a room dug into since: the saint and the same pillars
	var old: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(FIXTURE_V4))
	if not check(old.ok(), "the format 4 world reads: %s" % old.error):
		return
	var dug: WorldData = old.maps[Config.MAP_DUNGEON2]
	check(dug.content_hash() != DungeonGen.generate2(old.world_seed).content_hash(), "its second dungeon was dug")
	var a: Arena = Arena.new()
	a.setup(dug, old.world_seed)
	a.boss = BossFight.new()
	a.boss.setup_saint(a, old.world_seed)
	var tiles: Array[Vector2i] = []
	for p: BossFight.Pillar in a.boss.pillars:
		tiles.append(p.tile)
		check(Movement.is_blocked(dug, p.tile), "a pillar stands")
	check(a.boss.sim != null and tiles == BossRoom.for_saint(old.world_seed).pillars, "the saint and its pillars as the seed has them")
	var home: Vector2i = a.boss.room.home_tile
	dug.set_value(WorldData.Layer.PLACEABLE, home, WorldData.PLACEABLE_ANVIL)
	a.boss.setup_saint(a, old.world_seed)
	check(Movement.can_stand(dug, a.boss.sim.home) and a.boss.room.holds(a.boss.sim.home)
		and a.boss.sim.home.distance_to(a.boss.room.home_feet()) < Config.TILE * 2.0, "an anvil on its home tile: it sleeps right beside")


# --- the attacks -------------------------------------------------------------------------------------------------------------

func _check_scatter() -> void:
	var a: Arena = saint_on()
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(70, 0)))
	var party: Array[Player] = [p]
	var tele: int = BossSim.attack_int(SCATTER, "telegraph")
	attack(a, SCATTER, p, party, tele - 1)
	var f: BossFight = a.boss
	check(f.circles.size() == 3 and f.circles[0].pos == p.sim_position, "three circles, the first under its target")
	for i: int in f.circles.size():
		for j: int in i:
			check(f.circles[i].pos.distance_to(f.circles[j].pos) >= BossSim.attack_num(SCATTER, "gap_px") and f.room.holds(f.circles[i].pos),
				"apart, on its room's floor")
	check(lost(p) == 0 and a.pools.is_empty(), "nothing before it lands")
	check(f.sim.state == BossSim.State.CHASE, "it glides on while they fall")
	var spots: Array[Vector2] = [f.circles[0].pos, f.circles[1].pos, f.circles[2].pos]
	B.run_world(a, party, 1)
	check_eq(lost(p), BossSim.attack_int(SCATTER, "damage"), "landing: its damage")
	check(f.circles.is_empty() and a.pools.size() == 3 and a.saint_pools() == 3, "and a pool under each circle")
	var lie: bool = true
	for i: int in 3:
		lie = lie and a.pools[i].pos == spots[i] and a.pools[i].radius == 22.0 and a.pools[i].damage == 4
	check(lie and a.data.pools.size() == 3, "where they were, as the purification sees them")
	whole(p)
	B.run_world(a, party, BossSim.attack_int(SCATTER, "pool_interval") - 2)  # the landing tick is its first
	check_eq(lost(p), 0, "no pulse in the first interval")
	B.run_world(a, party, 1)
	check_eq(lost(p), 4, "then its pulse on who stands in it")
	p.sim_position = B.near_home(a, Vector2(150, 100))
	B.run_world(a, party, BossSim.attack_int(SCATTER, "pool_ticks"))
	check(a.pools.is_empty(), "the pools end by themselves")
	# out of the circle
	whole(p)
	attack(a, SCATTER, p, party, tele - 1)
	p.sim_position = f.circles[0].pos + Vector2(0, 22.5)
	var clear: bool = f.circles[1].pos.distance_to(p.sim_position) > 22.0 and f.circles[2].pos.distance_to(p.sim_position) > 22.0
	B.run_world(a, party, 1)
	check(lost(p) == 0 or not clear, "a step out of it: nothing")
	# phase 2, two players: five circles, one under each
	var q: Player = player(a.data, "archer", B.near_home(a, Vector2(-70, 20)))
	party.append(q)
	a.clear_saint_pools()
	f.sim.phase = 2
	attack(a, SCATTER, p, party, 1)
	var under: int = 0
	for c: BossFight.Circle in f.circles:
		under += 1 if c.pos == p.sim_position or c.pos == q.sim_position else 0
	check(f.circles.size() == 5 and under == 2, "phase 2: five circles, one under each player")


## Audit 1211 #23, #94: a scatter at a player walked flush against a wall to his south: its first circle, so its pool's middle, lies on the
## wall's tile line. The pool still pulses on him a step north inside it, and a holy burst from the open floor clears it (the saint on it
## whole again).
func _check_scatter_south_wall() -> void:
	var a: Arena = saint_on()
	var f: BossFight = a.boss
	var start: Vector2 = B.near_home(a, Vector2(70, 0))
	var row: int = Aim.cell_of(start).y + 2
	for x: int in range(B.ROOM.position.x, B.ROOM.end.x):
		C.wall(a.data, Vector2i(x, row))
	var p: Player = player(a.data, "paladin", C.walk_south(a.data, start))
	check(p.sim_position.y == row * Config.TILE, "setup: flush on the wall (%s)" % p.sim_position)
	var party: Array[Player] = [p]
	attack(a, SCATTER, p, party, BossSim.attack_int(SCATTER, "telegraph") - 1)
	check(f.circles.size() == 3 and f.circles[0].pos == p.sim_position, "setup: the first circle under him")
	B.run_world(a, party, 1)
	var pool: Arena.Fire = null
	for each: Arena.Fire in a.pools:
		pool = each if each.pos == p.sim_position else pool
	check(pool != null, "setup: its pool on the wall's line")
	if pool == null:
		return
	whole(p)
	p.sim_position += Vector2(0, -11)
	var alone: bool = true
	for each: Arena.Fire in a.pools:
		alone = alone and (each == pool or each.pos.distance_to(p.sim_position) > each.radius)
	B.run_world(a, party, BossSim.attack_int(SCATTER, "pool_interval"))
	check(alone and lost(p) > 0, "a step north inside it: its pulse (lost %d)" % lost(p))
	f.sim.pos = pool.pos + Vector2(0, -6)
	check(f.warded(), "setup: the saint on it is warded")
	check(a.cleanse_pools(pool.pos + Vector2(0, -8), Skills.num_f(Skills.HOLY_BURST, "radius_px")) >= 1 and not a.pools.has(pool) and not f.warded(),
		"a holy burst from the open floor clears it: whole again")


func _check_cross() -> void:
	var pillar: Vector2i = Vector2i(25, 15)
	var a: Arena = saint_on([pillar])
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(-100, 0)))
	var party: Array[Player] = [p]
	var tele: int = BossSim.attack_int(CROSS, "telegraph")
	attack(a, CROSS, p, party, tele - 1)
	check(f.beams.size() == 4 and lost(p) == 0 and not f.beams[0].struck, "four lines, no damage yet")
	var dirs: Array[Vector2] = []
	for m: BossFight.Beam in f.beams:
		dirs.append(m.dir)
	check_eq(dirs, BossFight.CROSS_PLUS, "a + first")
	B.run_world(a, party, 1)
	check_eq(lost(p), BossSim.attack_int(CROSS, "damage"), "the light hits who stands on its line")
	B.run_world(a, party, BossSim.attack_int(CROSS, "show_ticks") - 1)
	check(f.beams.size() == 4 and f.beams[0].struck, "it shows on")
	B.run_world(a, party, 1)
	check(f.beams.is_empty(), "then goes out")
	# off the + : an x is next, then a + again
	for step: Array in [[Vector2(-100, 0), false, "the x misses the + line"], [Vector2(-100, 0), true, "the next + hits it again"],
			[Vector2(70, 70), true, "an x hits its diagonal"], [Vector2(70, 70), false, "and a + misses it"]]:
		var off: Vector2 = step[0]
		var hits: bool = step[1]
		whole(p)
		p.sim_position = f.sim.pos + off
		attack(a, CROSS, p, party, tele)
		check_eq(lost(p) > 0, hits, str(step[2]))
		B.run_world(a, party, 30)
	# its width and its reach (a + each time: the count set)
	for step: Array in [[Vector2(-60, 7.5), true], [Vector2(-60, 9), false], [Vector2(-127, 0), true], [Vector2(-130, 0), false], [Vector2(0, 90), true]]:
		var off: Vector2 = step[0]
		whole(p)
		f.sim.crosses = 0
		p.sim_position = f.sim.pos + off
		attack(a, CROSS, p, party, tele)
		check_eq(lost(p) > 0, step[1], "the + at %s" % off)
		B.run_world(a, party, 30)
	# a standing pillar stops it, a fallen one no more
	f.sim.pos = Vector2(Arena.spawn_feet(pillar - Vector2i(4, 0)))
	var behind: Vector2 = f.sim.pos + Vector2(Config.TILE * 6, 0)
	whole(p)
	f.sim.crosses = 0
	p.sim_position = behind
	attack(a, CROSS, p, party, tele)
	check(lost(p) == 0 and f.beams[0].length < Config.TILE * 4.0 and f.beams[1].length == 128.0, "a beam ends at the pillar (%.1f px)" % f.beams[0].length)
	f.set_pillar_hits(0, 9)
	f.sim.crosses = 0
	B.run_world(a, party, 30)
	attack(a, CROSS, p, party, tele)
	check(lost(p) > 0, "its rubble stops nothing")
	# a stun before the light: no cross
	whole(p)
	B.run_world(a, party, 30)
	f.sim.stun_immune = 0
	attack(a, CROSS, p, party, 10)
	f.stun(60)
	check(f.beams.is_empty() and f.sim.state == BossSim.State.CHASE, "a stun in its telegraph stops it, its lines go")
	f.reset("test")
	check_eq(f.sim.crosses, 0, "a reset starts with a + again")


func _check_slam() -> void:
	var a: Arena = saint_on()
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(0, 47)))
	var out: Player = player(a.data, "archer", B.near_home(a, Vector2(49, 0)))
	var party: Array[Player] = [p, out]
	attack(a, SLAM, p, party, BossSim.attack_int(SLAM, "telegraph") - 1)
	check(lost(p) == 0, "no damage while its circle fills")
	B.run_world(a, party, 1)
	check(lost(p) == BossSim.attack_int(SLAM, "damage") and lost(out) == 0, "then whoever is in it (48 px), not a step outside")
	whole(p)
	p.sim_position = B.near_home(a, Vector2(0, 60))
	B.run_world(a, party, 40)
	check(lost(p) == 0 and a.boss.sim.state == BossSim.State.CHASE, "one blow")


## What who fell to the slam or to a beam is told (NamesKo.DOWN_HOW), and not that a dash through it helps (Player.NO_DASH_HELPS): out of the slam's circle, or between two
## of the beams, a dash is in time in every tick of its warning, in the middle of a swing too; at him it is not, nor along a beam.
func _check_way_out() -> void:
	for row: Array in [[SLAM, Vector2i.RIGHT, false, true], [SLAM, Vector2i.RIGHT, true, true], [SLAM, Vector2i.LEFT, false, false], [CROSS, Vector2i.LEFT, false, false],
			[CROSS, Vector2i.RIGHT, false, false], [CROSS, Vector2i.DOWN, false, true], [CROSS, Vector2i.DOWN, true, true], [CROSS, Vector2i.UP, true, true]] as Array[Array]:
		var what: int = row[0]
		var dir: Vector2i = row[1]
		var swings: bool = row[2]
		var safe: int = 0
		var all: int = BossSim.attack_int(what, "telegraph")
		for at: int in all:
			var a: Arena = saint_on()
			var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(Config.SAINT_STOP_PX, 0)))
			p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
			p.inventory.select(0)
			a.boss.wake([p] as Array[Player])
			a.boss.begin_attack(what, p, [p] as Array[Player])
			for t: int in all + 1:
				p.begin_tick()
				p.tick_controls(dir if t == at else Vector2i.ZERO, a.boss.sim.pos, true, swings and t == maxi(at - 1, 0), false, 1.0 / Config.NET_TICK_RATE, t == at)
				a.step([p] as Array[Player])
			safe += int(lost(p) == 0)
		check(safe == all if row[3] else safe <= Config.DASH_TICKS, "%s, a dash %s%s: unhurt in %d of its %d ticks" % [BossSim.ATTACK_NAMES[what], "out" if dir.x > 0 else "at him" if dir.x < 0 else "aside",
			" in a swing" if swings else "", safe, all])


## Quality 12-11: walking up to a melee player who stands still it stops inside every melee weapon's reach (the shortest: the pickaxe's and the
## sickle's, with its melee_bonus_px), so his swing lands; the slam still starts within its own trigger (44 px), farther out.
func _check_stop() -> void:
	var shortest: float = INF
	for weapon: StringName in Config.WEAPON_ATTACKS:
		var row: Array = Config.WEAPON_ATTACKS[weapon]
		var kind: int = row[0]
		var reach: float = row[2]
		if kind == Combat.Kind.MELEE:
			shortest = minf(shortest, reach)
	for side: Vector2 in [Vector2(0, 70), Vector2(0, -70), Vector2(70, 0)]:
		var a: Arena = saint_on()
		var p: Player = player(a.data, "herbalist", B.near_home(a, side))
		var party: Array[Player] = [p]
		a.boss.wake(party)
		a.boss.sim.recover = 9999  # it only walks
		B.run_world(a, party, 300)
		var gap: float = a.boss.sim.pos.distance_to(p.sim_position)
		var dir: Vector2 = (a.boss.sim.pos - p.sim_position).normalized()
		var sickle: Array = Config.WEAPON_ATTACKS[&"sickle"]
		var sickle_reach: float = sickle[2]
		var sickle_arc: float = sickle[3]
		if Config.SAINT_STOP_PX > shortest + a.boss.sim.own("melee_bonus_px"):  # held at the old stop until the human decides (config.gd)
			check(not a.boss.sim.walking and gap <= Config.SAINT_STOP_PX and gap > Config.SAINT_STOP_PX - 4.0,
				"from %s it stops at the held stop: %.1f px" % [side, gap])
			continue
		check(not a.boss.sim.walking and gap <= shortest + a.boss.sim.own("melee_bonus_px")
			and a.boss.in_arc(p.sim_position, dir, sickle_reach, sickle_arc), "from %s it stops in the sickle's reach: %.1f px" % [side, gap])
		check(gap <= BossSim.attack_num(SLAM, "trigger_px"), "and within its slam's trigger")
	# A ranged class (its class weapon shoots) keeps the old stop, the slam's trigger x 0.75, whatever it holds: the nearer stop only gave it
	# less room from the slam (review of quality 12-11). A melee class holding something else still gets the near stop.
	var old_stop: float = BossSim.attack_num(SLAM, "trigger_px") * 0.75
	for who: Array in [["archer", false], ["cleric", false], ["miner", true], ["paladin", true]]:
		var a: Arena = saint_on()
		var p: Player = player(a.data, str(who[0]), B.near_home(a, Vector2(70, 0)))
		p.inventory.clear()
		p.inventory.add(&"ore_iron", 1)
		p.inventory.select(0)  # no weapon in hand
		var party: Array[Player] = [p]
		a.boss.wake(party)
		a.boss.sim.recover = 9999
		B.run_world(a, party, 300)
		var gap: float = a.boss.sim.pos.distance_to(p.sim_position)
		var want: float = Config.SAINT_STOP_PX if who[1] else old_stop
		check(not a.boss.sim.walking and gap <= want and gap > want - 4.0,
			"a %s (ore in hand): it stops at %.1f px (%.0f)" % [who[0], gap, want])


## Its choice on its own stream: a slam only near, no cross out of its reach, repeatable; a test attack of the other boss is ignored by both.
func _check_choice() -> void:
	var seen: Array[PackedStringArray] = []
	for round: int in 2:
		var a: Arena = saint_on()
		var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(30, 0)))
		var party: Array[Player] = [p]
		a.boss.wake(party)
		var picks: PackedStringArray = []
		for i: int in 90:
			var off: float = [30.0, 100.0, 140.0][i % 3]
			p.sim_position = a.boss.sim.pos + Vector2(off, 0)
			a.boss._start_attack(p, party)
			picks.append("%d:%s" % [i % 3, BossSim.ATTACK_NAMES[a.boss.sim.attack]])
		seen.append(picks)
	check(seen[0] == seen[1], "the same seed picks the same attacks")
	check(seen[0].has("0:slam") and seen[0].has("0:cross") and seen[0].has("0:scatter") and not seen[0].has("1:slam") and seen[0].has("1:cross")
		and not seen[0].has("2:slam") and not seen[0].has("2:cross"), "near: all three, far: no slam, out of its reach: no cross")
	var b: Arena = saint_on()
	var q: Player = player(b.data, "paladin", B.near_home(b, Vector2(30, 0)))
	var ps: Array[Player] = [q]
	b.boss.wake(ps)
	b.boss.test_attack = BossSim.Attack.CLEAVE
	b.boss._start_attack(q, ps)
	check(BossSim.SAINT_ATTACKS.has(b.boss.sim.attack), "a leader's test attack: the saint draws its own")
	var l: Arena = B.fight_on(B.open_dungeon(), B.test_room())
	var lp: Player = player(l.data, "paladin", B.near_home(l, Vector2(30, 0)))
	var lps: Array[Player] = [lp]
	l.boss.wake(lps)
	l.boss.test_attack = SLAM
	l.boss._start_attack(lp, lps)
	check(BossSim.LEADER_ATTACKS.has(l.boss.sim.attack), "a saint's test attack: the leader draws its own")


# --- the pools and the half damage ---------------------------------------------------------------------------------------------

func _check_ward() -> void:
	var a: Arena = saint_on([Vector2i(21, 14)])
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(0, 18)))
	var id: int = p.get_instance_id()
	var party: Array[Player] = [p]
	B.run_world(a, party, 1)
	B.wake_frozen(a, party)
	f.frozen = true
	check(f.hit(21, id) == 21 and not f.warded(), "off a pool: whole")
	pool_at(a, f.sim.pos + Vector2(21, 0), false)
	check(f.warded() and f.hit(21, id) == 11 and f.sim.ward_ticks > 0, "its feet on a pool, anyone's: half")
	check_eq(f.hit(1, id), 1, "at least 1")
	f.sim.exposed_ticks = 100
	check_eq(f.hit(20, id), 15, "exposed on a pool: half of the raised damage")
	f.sim.exposed_ticks = 0
	# every path: a swing, a shot, the cleric's burst, poison
	var hp: int = f.sim.hp
	a.player_attack(p, &"sword", B.aim_at_boss(p, a), party)
	var on: int = hp - f.sim.hp
	a.clear_saint_pools()
	check(a.pools.size() == 1, "the saint's clean-up leaves another's pool")
	a.cleanse_pools(f.sim.pos, 60.0)
	check(not f.warded(), "the cleric's holy burst clears it: whole again")
	hp = f.sim.hp
	a.player_attack(p, &"sword", B.aim_at_boss(p, a), party)
	check(on == ceili((hp - f.sim.hp) / 2.0) and on > 0, "a swing: %d on it, %d off it" % [on, hp - f.sim.hp])
	var archer: Player = player(a.data, "archer", B.near_home(a, Vector2(80, 0)))
	party.append(archer)
	B.run_world(a, party, 1)  # its HP grows for the second player before the blows are counted
	var shots: Array[int] = []
	for warded: bool in [false, true]:
		if warded:
			pool_at(a, f.sim.pos)
		hp = f.sim.hp
		a.player_attack(archer, &"bow", B.aim_at_boss(archer, a), party)
		B.run_world(a, party, 40)
		shots.append(hp - f.sim.hp)
	check(shots[0] > 0 and shots[1] == ceili(shots[0] / 2.0), "an arrow: %s" % str(shots))
	f.poison(6, Config.POISON_INTERVAL_TICKS + 1, id)
	hp = f.sim.hp
	B.run_world(a, party, Config.POISON_INTERVAL_TICKS + 1)
	check_eq(hp - f.sim.hp, 3, "poison too")
	var herb: Player = player(a.data, "herbalist", B.near_home(a, Vector2(-60, 0)))
	a.throw_potion(herb, &"potion_poison", ItemDB.Grade.COMMON, Combat.body_point(f.sim.pos))
	B.run_world(a, party, 40)
	check(f.sim.poison_ticks > Config.POISON_TICKS[ItemDB.Grade.COMMON] and f.sim.poison_ticks <= Config.POISON_BOSS_TICKS[ItemDB.Grade.COMMON],
		"a thrown poison lasts on the saint as on the leader (%d ticks)" % f.sim.poison_ticks)
	f.sim.poison_ticks = 0
	# the paladin's purification, holy water, the pool's own end, walking off it
	var channel: Purify.Result = Purify.channel_done(a.data, Aim.feet_cell(f.sim.pos))
	check(f.warded() and channel.ok() and a.cleanse_pools_on(channel.area) == 1 and f.hit(20, id) == 20, "the paladin's purification: whole")
	pool_at(a, f.sim.pos)
	var inv: Inventory = Inventory.new()
	inv.add(Purify.HOLY_WATER, 1)
	var poured: Purify.Result = Purify.pour(a.data, f.sim.pos + Vector2(0, 16), inv, 0, Aim.feet_cell(f.sim.pos))
	check(poured.ok() and a.cleanse_pools_on(poured.area) == 1 and f.hit(20, id) == 20, "anyone's holy water: whole")
	pool_at(a, f.sim.pos)
	for q: Player in party:
		q.sim_position = B.near_home(a, Vector2(90, 60))
	B.run_world(a, party, 361)
	check(f.sim.awake() and not f.warded() and f.hit(20, id) == 20, "the pool ended: whole")
	pool_at(a, f.sim.pos)
	f.sim.pos += Vector2(23, 0)
	check(f.hit(20, id) == 20 and f.sim.ward_ticks == 0, "drawn off it: whole")
	# but a pillar's debris lands whole (● R79), and its stun and its exposure
	f.sim.pos = f.pillars[0].centre() + Vector2(10, 12)
	pool_at(a, f.sim.pos)
	hp = f.sim.hp
	for i: int in 9:
		f.blow(0, id, true)
	p.sim_position = B.near_home(a, Vector2(90, 60))
	B.run_world(a, party, roundi(Config.BOSS_PILLARS["telegraph_ticks"]) + 1)
	var whole: int = ceili(f.sim.hp_max * f.sim.own("debris_damage_pct") / 100.0)
	check(f.warded() and hp - f.sim.hp == whole and f.sim.ward_ticks == 0 and f.sim.exposed() and f.sim.stunned(),
		"the debris on a pool: whole (%d of %d), stuns and exposes" % [hp - f.sim.hp, whole])
	hp = f.sim.hp
	check(f.hit(20, id) == 15 and hp - f.sim.hp == 15, "the next blow: exposed x 1.5, halved by the pool")
	# the leader has no such rule
	var l: Arena = B.fight_on(B.open_dungeon(), B.test_room())
	pool_at(l, l.boss.sim.pos, false)
	check_eq(l.boss.hit(20, id), 20, "the leader on a pool: whole")


func _check_cap() -> void:
	var a: Arena = saint_on()
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(70, 0)))
	var party: Array[Player] = [p]
	pool_at(a, B.near_home(a, Vector2(-150, 120)), false)
	for i: int in 6:
		pool_at(a, B.near_home(a, Vector2(-160 + 30 * i, -120)))
	attack(a, SCATTER, p, party, BossSim.attack_int(SCATTER, "telegraph"))
	check(a.saint_pools() == 8 and a.pools.size() == 9 and f.stat("pools_capped") == 1, "eight of its pools at most (another's is not counted)")
	p.sim_position = B.near_home(a, Vector2(40, 130))
	whole(p)
	attack(a, SCATTER, p, party, BossSim.attack_int(SCATTER, "telegraph"))
	check_eq([lost(p), a.saint_pools()], [BossSim.attack_int(SCATTER, "damage"), 8], "past it a circle still hits and leaves none")
	# its called bloated ones count, an ordinary one does not
	var h: HereticSim = a.spawn_heretic(B.near_home(a, Vector2(150, -100)), &"bloated")
	f.sim.adds.append(h.id)
	var none: Array[Player] = []
	a._burst_body(h, none)
	check(a.saint_pools() == 8 and a.pools.size() == 9, "nor does a bloated one it called")
	D2.put_pool(a, B.near_home(a, Vector2(150, 100)))
	check(a.saint_pools() == 8 and a.pools.size() == 10, "an ordinary bloated one's pool lies as ever")
	a.clear_saint_pools()
	var h2: HereticSim = a.spawn_heretic(B.near_home(a, Vector2(150, -100)), &"bloated")
	f.sim.adds.append(h2.id)
	a._burst_body(h2, none)
	check_eq(a.saint_pools(), 1, "below it, a called one's pool is the fight's")


# --- phase 2, the clean-up, the kill --------------------------------------------------------------------------------------------

func kinds_of(a: Arena) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for h: HereticSim in a.heretics:
		out[h.kind] = out.get(h.kind, 0) + 1
	return out


## ● R79: at half HP the attack under way ends as it would, the next one is a scatter of five, and it calls on the tick that lands.
func _check_call() -> void:
	var a: Arena = saint_on()
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(20, 30)))
	p.vitals.hp = 100
	var party: Array[Player] = [p]
	f.test_attack = SLAM  # what it would do next, near its target
	attack(a, CROSS, p, party, 3)
	f.hit(f.sim.hp_max / 2, p.get_instance_id())
	check(f.sim.phase == 2 and f.sim.attack == CROSS and f.call_waits() and a.heretics.is_empty(), "at half HP mid-cross: the cross goes on, nobody yet")
	B.run_world(a, party, BossSim.attack_length(CROSS) - 3)
	check(f.sim.state == BossSim.State.CHASE and a.stat("eruptions") == 0 and f.stat("cross_hits") <= 1, "the cross ended")
	f.sim.recover = 1
	whole(p)
	B.run_world(a, party, 2)
	check(f.sim.attack == SCATTER and f.circles.size() == 5 and not f.call_waits(), "then a scatter of five, whatever else it would pick")
	var lands: int = BossSim.attack_int(SCATTER, "telegraph")
	var at: int = f.circles[0].age
	f.stun(30)  # a stun does not stop what it has thrown
	B.run_world(a, party, lands - at - 1)
	check(a.heretics.is_empty() and a.saint_pools() == 0 and not f.sim.adds_called, "the tick before it lands: nobody")
	B.run_world(a, party, 1)
	var got: Dictionary[StringName, int] = kinds_of(a)
	check_eq([got.get(&"bloated", 0), got.get(&"root", 0), a.saint_pools()], [2, 2, 5], "it lands: five pools, two bloated ones, two roots")
	for h: HereticSim in a.heretics:
		var in_pool: bool = false
		for pool: Arena.Fire in a.pools:
			in_pool = in_pool or pool.pos == h.pos
		check(h.kind != &"root" or in_pool, "a root out of one of its pools")
		check(h.kind != &"root" or h.cooldown >= Config.SAINT_ROOT_RISE_TICKS - 1, "it attacks once it is up (cooldown %d)" % h.cooldown)
	check(not f.call_waits() and f.sim.adds.size() == 4, "once a fight")
	f.sim.recover = 1
	whole(p)
	p.sim_position = f.sim.pos + Vector2(0, 20)
	for i: int in 200:
		if f.sim.state == BossSim.State.ATTACK and f.sim.attack != SCATTER:
			break
		whole(p)
		B.run_world(a, party, 1)
	check_eq(f.sim.attack, SLAM, "the next attack is its own choice again")
	# one that left nothing on the way is made again; a reset and its death end the wait
	for end: String in ["again", "reset", "death", "home"]:
		a = saint_on()
		f = a.boss
		p = player(a.data, "paladin", B.near_home(a, Vector2(90, 60)))
		party = [p]
		f.wake(party)
		f.hit(f.sim.hp_max / 2, p.get_instance_id())
		f.sim.recover = 1
		B.run_world(a, party, 3)
		check(f.circles.size() == 5 and f.circles[0].call, "%s: its scatter is on its way" % end)
		match end:
			"again":
				f.circles.clear()
				check(f.call_waits(), "its circles gone: it waits again")
				f._end_attack()
				f.sim.recover = 1
				whole(p)
				B.run_world(a, party, 2)
				check(f.sim.attack == SCATTER and f.circles.size() == 5 and f.stat("attack_scatter") == 2, "a second scatter")
				whole(p)
				B.run_world(a, party, lands)
				check(f.sim.adds_called and f.sim.adds.size() == 4, "then it calls")
				continue
			"reset":
				f.reset("test")
			"death":
				f.hit(99999)
			"home":
				f._start_return("test")
		p.sim_position = Vector2(40, 40)
		B.run_world(a, [p] as Array[Player], lands + 5)
		check(f.circles.is_empty() and a.heretics.is_empty() and not f.sim.adds_called and a.saint_pools() == 0, "%s: no circle, no pool, nobody called" % end)
		if end == "reset":
			check(f.sim.phase == 1 and not f.call_waits(), "the next fight starts whole")
	# the leader never waits
	var l: Arena = B.fight_on(B.open_dungeon(), B.test_room())
	var lp: Player = player(l.data, "paladin", B.near_home(l, Vector2(20, 30)))
	B.wake_frozen(l, [lp] as Array[Player])
	l.boss.hit(l.boss.sim.hp_max / 2, lp.get_instance_id())
	check(l.boss.sim.phase == 2 and l.boss.sim.adds_called and not l.boss.call_waits(), "the leader calls at once as before")


func _check_phase2() -> void:
	_check_call()
	for pools: int in 4:
		var a: Arena = saint_on()
		var f: BossFight = a.boss
		var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(90, 60)))
		var party: Array[Player] = [p]
		B.wake_frozen(a, party)
		for i: int in pools:
			pool_at(a, B.near_home(a, Vector2(-100 + 40 * i, -60)))
		f.hit(f.sim.hp_max / 2 - 1, p.get_instance_id())
		check(f.sim.phase == 1 and a.heretics.is_empty(), "above half: nobody")
		f.hit(1, p.get_instance_id())
		f._call_corrupted()  # the tick its scatter lands (_check_call), these pools left
		var got: Dictionary[StringName, int] = kinds_of(a)
		check_eq(f.sim.phase, 2, "at half: phase 2")
		check_eq([got.get(&"bloated", 0), got.get(&"root", 0)], [2, mini(pools, 2)], "%d pools: its bloated ones and roots" % pools)
		for h: HereticSim in a.heretics:
			check(f.room.holds(h.pos) and Movement.can_stand(a.data, h.pos) and not h.elite, "where they can stand")
			if h.kind == &"root":
				check(a.pools[0].pos == h.pos or a.pools[1].pos == h.pos, "a root in its own pool")
		f.hit(10, p.get_instance_id())
		f._call_corrupted()
		check_eq(a.heretics.size(), 2 + mini(pools, 2), "once a fight")
		if pools == 2:
			a.clear_saint_pools()
			B.run_world(a, party, 5)
			check_eq(kinds_of(a).get(&"root", 0), 2, "its pool gone, a root stays")
	# two pools on one spot: one root
	var b: Arena = saint_on()
	var q: Player = player(b.data, "paladin", B.near_home(b, Vector2(90, 60)))
	var ps: Array[Player] = [q]
	B.wake_frozen(b, ps)
	pool_at(b, B.near_home(b, Vector2(-60, -60)))
	pool_at(b, B.near_home(b, Vector2(-55, -60)))
	b.boss.hit(b.boss.sim.hp_max / 2, q.get_instance_id())
	b.boss._call_corrupted()
	check_eq(kinds_of(b).get(&"root", 0), 1, "not two roots in one spot")
	# R83 (p2-dungeon2-q3): a pool under someone's feet raises its root beside them, not under them
	var c: Arena = saint_on()
	var foot: Vector2 = B.near_home(c, Vector2(-60, -60))
	var r: Player = player(c.data, "paladin", foot)
	B.wake_frozen(c, [r] as Array[Player])
	pool_at(c, r.sim_position)
	B.run_world(c, [r] as Array[Player], 1)  # the fight knows who is on its map (a game steps it every tick)
	c.boss.hit(c.boss.sim.hp_max / 2, r.get_instance_id())
	c.boss._call_corrupted()
	var roots: int = 0
	for h: HereticSim in c.heretics:
		if h.kind == &"root":
			roots += 1
			check(h.pos.distance_to(r.sim_position) > BossFight.ROOT_FEET_PX and Movement.can_stand(c.data, h.pos) and c.boss.room.holds(h.pos),
				"the root rises beside the feet (%.0f px off)" % h.pos.distance_to(r.sim_position))
	check_eq(roots, 1, "the pool under the feet still gives its root")


## Audit 2: its call lands while it stands out of its room (it followed its target through a doorway): its bloated ones still come, in its room
## where they can stand (around its home when nothing fits around it).
func _check_call_outside() -> void:
	for off: Vector2 in [Vector2(46, 0), Vector2(0, 26)]:
		var a: Arena = saint_on()
		var f: BossFight = a.boss
		var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(90, 60)))
		B.wake_frozen(a, [p] as Array[Player])
		var edge: Vector2 = f.room.floor_px().end
		f.sim.pos = Vector2(edge.x + off.x, f.sim.home.y) if off.x > 0.0 else Vector2(f.sim.home.x, edge.y + off.y)
		check(not f.room.holds(f.sim.pos), "call outside %s: it stands out of its room" % off)
		f.hit(f.sim.hp_max / 2, p.get_instance_id())
		f._call_corrupted()  # the tick its scatter lands (_check_call)
		check_eq(kinds_of(a).get(&"bloated", 0), roundi(Config.BOSS2["phase2_adds"]), "call outside %s: its bloated ones come" % off)
		for h: HereticSim in a.heretics:
			check(f.room.holds(h.pos) and Movement.can_stand(a.data, h.pos), "call outside %s: in its room where they can stand" % off)


## A saint in phase 2 with its pools, circles, a cross, a called bloated one swelling dead, a root's spit in the air, and what is not its own.
func _mess() -> Arena:
	var a: Arena = saint_on()
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(90, 60)))
	var party: Array[Player] = [p]
	B.run_world(a, party, 1)
	f.frozen = true
	for i: int in 3:
		pool_at(a, B.near_home(a, Vector2(-100 + 40 * i, -60)))
	pool_at(a, B.near_home(a, Vector2(-150, 120)), false)
	f.hit(f.sim.hp_max / 2, p.get_instance_id())
	f._call_corrupted()
	var own: HereticSim = a.spawn_heretic(B.near_home(a, Vector2(-160, 100)), &"bloated")
	check(f.sim.adds.size() == 4 and not f.sim.adds.has(own.id), "it called four")
	for h: HereticSim in a.heretics:
		if h.kind == &"bloated" and h != own:
			a.hit_heretic(h, 999, p.get_instance_id())
			check(not h.alive() and h.burst_in > 0, "a called bloated one swells dead")
			break
	for h: HereticSim in a.heretics:
		if h.kind == &"root":
			a.spits.append(a._bolt_of(h, Vector2.RIGHT))
			break
	f.begin_attack(SCATTER, p, party)
	f.begin_attack(CROSS, p, party)
	check(f.circles.size() == 5 and f.beams.size() == 4 and a.spits.size() == 1, "and its ground is full")
	return a


func _cleaned(a: Arena, what: String, others: bool = true) -> void:
	var f: BossFight = a.boss
	check(a.saint_pools() == 0 and f.circles.is_empty() and f.beams.is_empty() and a.spits.is_empty() and f.sim.adds.is_empty(),
		"%s: its pools, circles, beams and spits are gone" % what)
	check(a.heretics.size() == 1 and a.stat("bodies_burst") == 0, "%s: those it called too, none burst (%d left)" % [what, a.heretics.size()])
	check_eq(a.pools.size(), 1 if others else 0, "%s: another's pool" % what)
	var far: Array[Player] = [_nodes[-1] as Player]
	B.run_world(a, far, 40)
	check_eq(a.stat("bodies_burst"), 0, "%s: nothing bursts after" % what)


func _check_clean_up() -> void:
	var a: Arena = _mess()
	a.boss.reset("test")
	_cleaned(a, "a reset")
	a = _mess()
	a.boss._start_return("test")
	check_eq(a.boss.sim.state, BossSim.State.RETURN, "it goes home")
	_cleaned(a, "going home")
	a = _mess()
	a.on_emptied()
	check_eq(a.boss.sim.state, BossSim.State.SLEEP, "the map emptied: asleep")
	check(a.pools.is_empty() and a.boss.circles.is_empty() and a.boss.beams.is_empty() and a.heretics.size() == 1 and a.stat("bodies_burst") == 0,
		"and nothing of the fight is left")
	a = _mess()
	a.boss.hit(99999)
	check(not a.boss.sim.alive(), "killed")
	_cleaned(a, "its death")


func _check_kill() -> void:
	var a: Arena = saint_on([Vector2i(17, 12), Vector2i(25, 12)])
	var f: BossFight = a.boss
	var party: Array[Player] = [player(a.data, "paladin", B.near_home(a, Vector2(30, 30))), player(a.data, "archer", B.near_home(a, Vector2(-30, 30)))]
	var full: Inventory = party[1].inventory
	fill(full)
	B.run_world(a, party, 1)
	check_eq(f.sim.hp_max, roundi(Config.BOSS2["hp_base"] * 1.8), "two players: more HP")
	f.frozen = true
	f.blow(0, party[0].get_instance_id(), true)
	f.hit(99999, party[0].get_instance_id())
	for e: EditLog.WorldEdit in f.take_edits():
		EditLog.apply_to_data(a.data, e)
	var lying: int = 0
	for drop: int in a.data.drops:
		lying += 1 if a.data.drops[drop].item == Config.SAINT_RELIC else 0
	check_eq(party[0].inventory.count_of(Config.SAINT_RELIC), 1, "one relic for each player on the map")
	check(full.count_of(Config.SAINT_RELIC) == 0 and lying == 1, "no room in the bag: it lies on the ground (%d held, %d lying)" % [
		full.count_of(Config.SAINT_RELIC), lying])
	check(party[0].inventory.count_of(Config.BOSS_RELIC) == 0, "its own, not the leader's")
	check(a.data.progress.boss2_defeated and not a.data.progress.boss_defeated, "its own flag")
	check(Crafting.recipe(Config.ALTAR_UPGRADE2).inputs[0].item == Config.SAINT_RELIC and NamesKo.item(Config.SAINT_RELIC) == "성자의 성유물",
		"the relic has a name and its use (R79: the altar's tier 2, test_altar2.gd)")
	# it stays dead
	f.setup_saint_with(a, B.test_room([Vector2i(17, 12)]), 1)
	check(not f.sim.alive() and f.pillars[0].fallen, "a world where it fell: it lies there")
	var other: Arena = B.fight_on(a.data, B.test_room())
	check(other.boss.sim.alive(), "the leader does not")


func _check_spread() -> void:
	var d: WorldData = D2.surface(5, Village.Kind.FRONT)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = Config.ENTRANCE2_TIER
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(d, DungeonGen.generate(5), 5, d.ash_centres)
	var src: CorruptionSpread.Source = sp.sources[-1]
	SpreadTest.spread_ticks(sp, 10)
	var taken: int = D2.corrupted_by(d, CorruptionSpread.ENTRANCE2_ZONE)
	check(sp.active(src) and taken == 10, "the saint alive: the second entrance spreads")
	d.progress.boss_defeated = true
	check(sp.active(src), "the leader's death does not stop it")
	d.progress.defeat_boss2()
	SpreadTest.spread_ticks(sp, 10)
	check(not sp.active(src) and D2.corrupted_by(d, CorruptionSpread.ENTRANCE2_ZONE) == taken, "the saint dead: it stopped, the land it took stays")
	check(sp.active(sp.sources[0]), "the other sources go on")


# --- the file and the session -----------------------------------------------------------------------------------------------------

func _rig() -> SaveWorldTest.Rig:
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: D2.surface(1), Config.MAP_DUNGEON: DungeonGen.generate(1)}
	var r: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, 1)
	var below: WorldData = DungeonGen.generate2(1)
	below.progress = maps[Config.MAP_SURFACE].progress
	maps[Config.MAP_DUNGEON2] = below
	var a: Arena = Arena.new()
	a.setup(below, 1)
	a.kinds_on = true
	a.boss = BossFight.new()
	a.boss.setup_saint(a, 1)
	r.arenas[Config.MAP_DUNGEON2] = a
	return r


func _reopened(s: WorldSave.Saved) -> BossFight:
	var d: WorldData = s.maps[Config.MAP_DUNGEON2]
	d.progress = s.maps[Config.MAP_SURFACE].progress
	var a: Arena = Arena.new()
	a.setup(d, s.world_seed)
	a.boss = BossFight.new()
	a.boss.setup_saint(a, s.world_seed)
	WorldSave.apply_boss(a.boss, s.boss2)
	_kept.append(a)
	return a.boss


var _kept: Array[Arena] = []


func _check_file() -> void:
	var r: SaveWorldTest.Rig = _rig()
	var f: BossFight = r.arenas[Config.MAP_DUNGEON2].boss
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(f.data)
	check(WorldSnapshot.raw_bytes(DungeonGen.generate2(1)).size() + 2 == raw.size(), "the second dungeon's map bytes hold nothing of the fight (its progress aside)")
	# asleep with a cracked pillar
	for i: int in 4:
		f.blow(1, 0, true)
	f.rng.randi()
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(s.ok() and s.fitted.is_empty() and s.boss2 != null, "format 5 reads: %s" % s.error):
		return
	var back: BossFight = _reopened(s)
	check(back.sim.state == BossSim.State.SLEEP and back.pillars[1].hits == 4 and back.rng.state == f.rng.state and back.next_id == f.next_id,
		"asleep, its pillar's cracks, its stream")
	check(s.boss.hits.size() == r.arenas[Config.MAP_DUNGEON].boss.pillars.size(), "the leader's section beside it")
	# awake with those it called: asleep again, nobody called
	var p: Player = player(f.data, "paladin", f.sim.home + Vector2(0, 20))
	var party: Array[Player] = [p]
	B.run_world(r.arenas[Config.MAP_DUNGEON2], party, 1)
	f.frozen = true
	pool_at(r.arenas[Config.MAP_DUNGEON2], f.sim.pos + Vector2(40, 0))
	f.hit(f.sim.hp_max / 2, p.get_instance_id())
	f._call_corrupted()
	var awake: WorldSave.Saved = WorldSave.read(r.capture())
	check(awake.ok() and f.sim.adds.size() == 3 and awake.arenas[Config.MAP_DUNGEON2].heretics.is_empty() and _reopened(awake).sim.state == BossSim.State.SLEEP,
		"saved mid-fight: asleep, whole, those it called not there: %s" % awake.error)
	# dead with one pillar broken, the rest standing
	for i: int in 9:
		f.blow(0, p.get_instance_id(), true)
	f.hit(99999, p.get_instance_id())
	var dead: WorldSave.Saved = WorldSave.read(r.capture())
	check(dead.ok() and dead.maps[Config.MAP_SURFACE].progress.boss2_defeated and not dead.maps[Config.MAP_SURFACE].progress.boss_defeated,
		"the flag is in the file: %s" % dead.error)
	var lies: BossFight = _reopened(dead)
	var stand: PackedStringArray = []
	for q: BossFight.Pillar in lies.pillars:
		stand.append("%d%s" % [q.hits, "R" if q.fallen else ""])
	check(not lies.sim.alive() and lies.pillars[0].fallen and lies.pillars[1].hits == 4 and not lies.pillars[1].fallen and Movement.is_blocked(lies.data,
		lies.pillars[1].tile) and not Movement.is_blocked(lies.data, lies.pillars[0].tile), "dead, its pillars as the fight left them: %s" % ", ".join(stand))
	# the older formats: the same file without it, and the fixtures
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(r.capture(), order)
	check(order == WorldSave.TAGS, "its section is the last")
	var v4: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(SaveWorldTest.as_old(sections, 4), WorldSave.TAGS_V4, 4))  # format-29: this build's sections in format 4's shape
	check(v4.ok() and v4.boss2 == null and not v4.maps[Config.MAP_SURFACE].progress.boss2_defeated and _reopened(v4).sim.state == BossSim.State.SLEEP,
		"a format 4 file: asleep, not defeated: %s" % v4.error)
	for path: String in [SaveWorldTest.FIXTURE_WORLD, D2.FIXTURE_V3, FIXTURE_V4]:
		var old: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(path))
		check(old.ok() and SaveWorldTest.only_his_goods(old) and old.boss2 == null and not WorldProgress.boss2_dead(old.maps[Config.MAP_SURFACE]),
			"%s reads: %s" % [path.get_file(), old.error])
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([2, 0]), PackedByteArray([0, 1, 5]), PackedByteArray([0, 0, 0])]:
		sections["BOS2"] = bad
		check(not WorldSave.read(SaveWorldTest.rebuild(sections, WorldSave.TAGS)).ok(), "a broken section is refused: %s" % str(bad))


## 2-4c: a session's host runs the saint too (BossFight.setup_for on its second dungeon's arena, which logs for the wire) and writes the saint's
## section from that live fight: byte for byte the file's for a world saved with it asleep and hurt, and with it dead.
func _check_session() -> void:
	var r: SaveWorldTest.Rig = _rig()
	var f: BossFight = r.arenas[Config.MAP_DUNGEON2].boss
	f.rng.randi()
	f.blow(0, 0, true)
	var file: PackedByteArray = r.capture()
	var saved: WorldSave.Saved = WorldSave.read(file)
	if not check(saved.ok(), "the solo world reads: %s" % saved.error):
		return
	var helper: NetSavesTest = NetSavesTest.new()
	helper.tree = tree
	var h: NetCombatTest.Rig = helper._rig_with("paladin", saved, null)
	var bosses: int = 0
	for m: int in h.host.arenas:
		bosses += 1 if h.host.arenas[m].boss != null else 0
	var hosted: BossFight = h.host.boss_fight(Config.MAP_DUNGEON2)
	check(bosses == 2 and not h.host.boss_fight().saint() and hosted != null and hosted.saint() and hosted.arena().logging
		and hosted.data.boss_fight == hosted, "a host runs the leader's fight and the saint's (on its map's data)")
	if hosted != null and hosted.sim != null:
		check(hosted.sim.state == BossSim.State.SLEEP and hosted.pillars[0].hits == 1 and hosted.rng.state == f.rng.state,
			"the hosted saint as the file had it: asleep, its cracked pillar, its stream")
	var out: PackedByteArray = WorldSave.capture(h.host.live_world("rig", saved.ticks))
	check_eq(SaveWorldTest.sections_of(out)["BOS2"], SaveWorldTest.sections_of(file)["BOS2"], "and writes it from its live fight, byte for byte")
	helper._free_rig(h)
	# dead (killed in play, a pillar still cracked): it lies dead on the host and goes back the same
	var p: Player = player(f.data, "paladin", f.sim.home + Vector2(0, 20))
	var party: Array[Player] = [p]
	B.run_world(r.arenas[Config.MAP_DUNGEON2], party, 1)
	f.hit(99999, p.get_instance_id())
	var dead_file: PackedByteArray = r.capture()
	var dead: WorldSave.Saved = WorldSave.read(dead_file)
	if check(dead.ok() and f.defeated() and WorldProgress.boss2_dead(dead.maps[Config.MAP_SURFACE]), "the solo world with the saint dead reads: %s" % dead.error):
		h = helper._rig_with("paladin", dead, null)
		var lies: BossFight = h.host.boss_fight(Config.MAP_DUNGEON2)
		check(lies != null and lies.defeated() and lies.pillars[0].hits == 1 and not lies.pillars[0].fallen, "a host opens it lying dead, its pillars as left")
		var out2: PackedByteArray = WorldSave.capture(h.host.live_world("rig", dead.ticks))
		check_eq(SaveWorldTest.sections_of(out2)["BOS2"], SaveWorldTest.sections_of(dead_file)["BOS2"], "and writes the dead saint back byte for byte")
		helper._free_rig(h)
	# a world from before the saint opened by a host and saved, then alone again: the saint sleeps there, whole, its pillars up
	var old: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(FIXTURE_V4))
	h = helper._rig_with("paladin", old, null)
	var hosted_old: WorldSave.Saved = WorldSave.read(WorldSave.capture(h.host.live_world("rig", old.ticks)))
	helper._free_rig(h)
	if check(hosted_old.ok() and hosted_old.fitted.is_empty() and hosted_old.maps.has(Config.MAP_DUNGEON2) and hosted_old.boss2 != null,
			"a host's file of a world without a saint reads, with the saint it ran: %s" % hosted_old.error):
		var f2: BossFight = _reopened(hosted_old)
		var up: int = 0
		for q: BossFight.Pillar in f2.pillars:
			up += 1 if q.whole() and q.hits == 0 else 0
		check_eq([f2.sim.state, f2.sim.hp, up], [BossSim.State.SLEEP, f2.sim.hp_max, BossRoom.for_saint(old.world_seed).pillars.size()],
			"and gives a sleeping saint, whole, all its pillars standing")
	failures.append_array(helper.failures)
	var a: Arena = Arena.new()
	a.setup(DungeonGen.generate2(1), 1)
	a.logging = true
	var wired: BossFight = BossFight.new()
	wired.setup_saint(a, 1)
	check(wired.sim != null and wired.pillars.size() == BossRoom.for_saint(1).pillars.size() and a.data.blockers.size() == wired.pillars.size()
		and WorldSnapshot.raw_bytes(a.data, true).size() > WorldSnapshot.raw_bytes(a.data).size(),
		"2-4c: an arena that logs for the wire gets the saint, its pillars blocking, its site in the wire's snapshot alone")
	var w: PackedByteArray = WorldSnapshot.raw_bytes(r.maps[Config.MAP_SURFACE])
	r.maps[Config.MAP_SURFACE].progress.boss2_defeated = false
	check(WorldSnapshot.raw_bytes(r.maps[Config.MAP_SURFACE]) == w, "its flag is in no snapshot")


# --- the offline game --------------------------------------------------------------------------------------------------------------

func _open(args: Array) -> Main:
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for a: Variant in args:
		all.append(str(a))
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(all)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _check_main() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--boss2", "--test-boss-attack=cross", "--test-boss-hp=900"]))
	check(o.errors.is_empty() and o.boss2 and o.test_boss and o.test_boss_attack == "cross", "the flags: %s" % str(o.errors))
	for bad: String in ["--test-boss-attack=none", "--test-boss-attack=bite", "--boss2=1"]:
		check(not CliOptions.parse(PackedStringArray([bad])).errors.is_empty(), "%s is refused" % bad)
	var main: Main = await _open(["--world=Saint", "--test-no-spawns"])
	main.put_test_boss(o)
	var f: BossFight = main.arenas[Config.MAP_DUNGEON2].boss
	var p: Player = main.player
	check(main.current_map == Config.MAP_DUNGEON2 and not f.room.holds(p.sim_position) and f.sim.state == BossSim.State.SLEEP, "--boss2: beside its room, asleep")
	check(main.world_progress().altar_tier == Config.ENTRANCE2_TIER and p.inventory.armor != null and p.inventory.selected_stack() != null
		and p.inventory.selected_stack().id == &"%s_t1" % Combat.class_weapon(p.class_id()), "tier 1: the altar, the weapon in hand, the armour on")
	check(main.boss_fight() == f and main.arenas[Config.MAP_DUNGEON].boss != f, "the fight of the dungeon he is in")
	main._show_boss_bar()
	check(main.hud.boss_ratio < 0.0, "no bar outside")
	p.teleport(f.sim.home + Vector2(0, 40))
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	main._show_boss_bar()
	check(f.sim.awake() and main.hud.boss_ratio == 1.0 and main.hud.boss_who == BossSim.SAINT and not main.hud.boss_warded, "inside: it wakes, its bar")
	pool_at(main.arenas[Config.MAP_DUNGEON2], f.sim.pos)
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._show_boss_bar()
	check(main.hud.boss_warded, "on a pool the bar is dulled")
	main._show_boss_bar()
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.saint_warded_note(), NamesKo.SAINT_WARDED_HOW]),
		"playtest 12-11: the first time on a pool, what it does and what to do (once)")
	check_eq(Main.boss_state_of(main.arenas[main.current_map].boss), "awake", "the bot's steps read the saint")
	# Audit 2: no workbench on the saint's feet nor on its home (offline Main passes them with the other bodies; it keeps off its map's data).
	f.frozen = true
	var stood: Vector2 = p.sim_position
	var dd: WorldData = main.current_world().data
	var cases: Array = [[f.sim.home + Vector2(0, 40), f.sim.home + Vector2(0, 40), "its feet"], [f.sim.home + Vector2(-64, 0), f.sim.home, "its home"]]
	for cs: Array in cases:
		var stand: Vector2 = cs[0]
		var aim: Vector2 = cs[1]
		f.sim.pos = stand
		var on: Vector2i = Aim.feet_cell(aim)
		p.teleport(Arena.spawn_feet(on + Vector2i(1, 1)))
		var bench: int = B.hold(p, &"workbench")
		main._on_place_requested(bench, on)
		check(bench < p.inventory.hotbar_size and dd.get_value(WorldData.Layer.PLACEABLE, on) == WorldData.PLACEABLE_NONE
			and p.inventory.count_of(&"workbench") == 1, "--boss2: no workbench on %s %s" % [cs[2], on])
	f.sim.pos = f.sim.home
	p.teleport(stood)
	f.frozen = false
	var entrance: CorruptionSpread.Source = main.spread.sources[-1]
	check(main.spread.active(entrance), "the second entrance spreads")
	f.hit(99999, p.get_instance_id())
	main._physics_process(1.0 / 60.0)
	check(p.inventory.count_of(Config.SAINT_RELIC) == 1 and not main.spread.active(entrance), "killed: the relic, the spread stopped")
	main.travel(Config.MAP_SURFACE)
	check(main.boss_fight() == main.arenas[Config.MAP_DUNGEON].boss, "back on the surface: the first dungeon's, as before")
	main.save_now("test")
	_quit(main)
	var again: Main = await _open(["--world=Saint", "--test-no-spawns"])
	check(not again.arenas[Config.MAP_DUNGEON2].boss.sim.alive() and again.world_progress().boss2_defeated and not again.spread.active(again.spread.sources[-1])
		and again.arenas[Config.MAP_DUNGEON].boss.sim.alive(), "opened again: it lies dead, the spread stopped, the leader alive")
	_quit(again)


## docs/design/foes.md 3: a dead boss called back at the relic bench for its money: whole again in its room, the world and the call kept over a
## save, a loss leaves it called, its kill gives the ore and a crystal and no relic, and what its first death stopped stays stopped.
## --altar2=call: by the relic bench, both bosses dead, the money for one.
func _check_call_start() -> void:
	var main: Main = await _open(["--world=CallStart", "--test-no-spawns"])
	main._start_altar2(CliOptions.parse(PackedStringArray(["--altar2=call"])))
	var p: WorldProgress = main.world_progress()
	var rows: Array = Crafting.shown_recipes(&"relic", main.player.inventory, p).filter(func(r: Crafting.Recipe) -> bool: return not r.call.is_empty())
	check(rows.size() == 2 and rows.all(func(r: Crafting.Recipe) -> bool: return p.fight_for(r.call) != null and p.fight_for(r.call).call_refusal().is_empty()),
		"--altar2=call: both can be called back")
	_quit(main)


func _all_stand(f: BossFight) -> bool:
	return f.pillars.size() >= 3 and f.pillars.all(func(p: BossFight.Pillar) -> bool: return p.whole() and f.data.blockers.has(p.tile))


## The state of the boss `id` calls in the world file of _check_called_back (-1: no such file).
func _boss_in_file(id: StringName) -> int:
	var s: WorldSave.Saved = WorldSave.load_from(SaveStore.new(_dir).world_path("Call%s" % id))
	return [s.boss, s.boss2, s.boss3][WorldProgress.boss_of_call(id)].state if s.ok() else -1


## Another fight on the map of `f`, set up as a loaded world's.
func _set_up(f: BossFight, map: int) -> BossFight:
	var a: Arena = Arena.new()
	a.setup(f.data, f.data.world_seed)
	a.boss = BossFight.new()
	a.boss.setup_for(a, map, f.data.world_seed)
	_kept.append(a)
	return a.boss


func _away(inv: Inventory, id: StringName, n: int) -> void:
	for slot: int in inv.size():
		if n > 0 and inv.stack_at(slot) != null and inv.stack_at(slot).id == id:
			n -= inv.remove(slot, n)


func _check_called_back() -> void:
	for id: StringName in WorldProgress.CALLS:
		var which: int = WorldProgress.boss_of_call(id)
		var map: int = [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3][which]
		var relic: StringName = [Config.BOSS_RELIC, Config.SAINT_RELIC, Config.DEMON_RELIC][which]
		var ore: StringName = Config.BOSS_CALL_REWARD[id][0][0]
		var args: Array = ["--world=Call%s" % id, "--test-no-spawns", "--seed=1"]  # where a pillar stands
		if id == Config.CALL_DEMON:
			args.append("--third-dungeon")
		var main: Main = await _open(args)
		var r: Crafting.Recipe = Crafting.recipe(id)
		var progress: WorldProgress = main.world_progress()
		main.ensure_combat(map)
		var f: BossFight = main.arenas[map].boss
		var inv: Inventory = main.player.inventory
		check(not Crafting.shown_recipes(Crafting.RELIC, inv, progress).has(r) and Crafting.refusal(r, "paladin", inv, progress) == Crafting.WHY_NO_CALL,
			"%s: never killed: no row" % id)
		check_eq(r.inputs[0].count, 40 << which, "%s: its price" % id)
		main._physics_process(1.0 / 60.0)  # the first only looks what there is
		f.wake([main.player] as Array[Player])
		for i: int in f.pillars.size():
			f.set_pillar_hits(i, BossFight.Pillar.hits_per_state() * 3)
		f.sim.hp_max = f.sim.own_hp_for(3)  # as three had woken it
		f.hit(f.sim.hp_max, main.player.get_instance_id())
		check(f.pillars.all(func(p: BossFight.Pillar) -> bool: return p.fallen and not f.data.blockers.has(p.tile)), "its pillars lie broken")
		main._physics_process(1.0 / 60.0)
		check_eq(_boss_in_file(id), WorldSave.BOSS_DEAD, "the kill is in the file the tick after")
		for slot: int in inv.size():
			if inv.stack_at(slot) != null and inv.stack_at(slot).id == relic:
				inv.remove(slot, 9)
		check(f.defeated() and Crafting.shown_recipes(Crafting.RELIC, inv, progress).has(r), "killed: the row shows")
		check(BossFight.pillar_ground(f.data, f.pillars[0].tile) and f.feet() == [f.sim.home], "its places stay free of building")
		check_eq(Crafting.refusal(r, "paladin", inv, progress), Crafting.WHY_MISSING, "no money")
		inv.add(ItemDB.MONEY, r.inputs[0].count)
		var was: int = f.data.get_value(WorldData.Layer.PLACEABLE, f.pillars[0].tile)
		f.data.set_value(WorldData.Layer.PLACEABLE, f.pillars[0].tile, WorldData.PLACEABLE_CHEST)
		check_eq(Crafting.refusal(r, "paladin", inv, progress), Crafting.WHY_ROOM_BUILT, "an old save's chest on a pillar's place")
		f.data.set_value(WorldData.Layer.PLACEABLE, f.pillars[0].tile, was)
		f.sim.slow_next = Vector2i(20, 90)  # one was waiting as it fell
		var resets: int = f.stat("resets")
		check(Crafting.craft(r, "paladin", inv, progress).ok() and inv.count_of(ItemDB.MONEY) == 0, "called: the money is gone")
		check(f.sim.slow_next == Vector2i.ZERO and f.stat("resets") == resets, "nothing slows it, and a call is no reset")
		check(f.sim.state == BossSim.State.SLEEP and f.sim.pos == f.sim.home and f.sim.hp == f.sim.own_hp_for(1) and f.sim.hp_max == f.sim.hp
			and _all_stand(f), "it sleeps at home, whole and one player's, its pillars standing in the way again")
		main._physics_process(1.0 / 60.0)
		check_eq(_boss_in_file(id), WorldSave.BOSS_ASLEEP, "and so is the call")
		inv.add(ItemDB.MONEY, r.inputs[0].count)
		check_eq(Crafting.refusal(r, "paladin", inv, progress), Crafting.WHY_CALL_PAID, "not twice")
		var boss: int = WorldProgress.boss_of_call(id)
		for v: Crafting.Recipe in Crafting.recipes_for(Crafting.RELIC).filter(func(row: Crafting.Recipe) -> bool: return row.call == id and not row.vow.is_empty()):
			check_eq(Crafting.refusal(v, "paladin", inv, progress), Crafting.WHY_CALL_PAID, "nor by the row of a vow (%s)" % v.vow)
			var other: Inventory = Inventory.new()
			other.add(ItemDB.MONEY, r.inputs[0].count)
			var o: Crafting.Outcome = Crafting.craft(v, "archer", other, progress)
			check(o.ok() and not o.first and f.stat("resets") == resets and progress.paid_by(boss) == 1 << Config.CLASSES.find("paladin") | 1 << Config.CLASSES.find("archer"),
				"another class pays for his own by it: it is not called over again")
			progress.set_paid(boss, 1 << Config.CLASSES.find("paladin"))
		f.wake([main.player] as Array[Player])
		f.hit(50, main.player.get_instance_id())
		f.set_pillar_hits(0, BossFight.Pillar.hits_per_state() * 3)
		check(f.called and f.pillars[0].fallen, "a fight as any")
		f.reset("test")
		check(f.called and f.sim.hp == f.sim.hp_max and f.stat("resets") == resets + 1, "lost: it waits, whole")
		main.save_now("test")
		_quit(main)
		main = await _open(args)
		main.ensure_combat(map)
		f = main.arenas[map].boss
		progress = main.world_progress()
		inv = main.player.inventory
		check(f.called and f.sim.state == BossSim.State.SLEEP and WorldProgress.won(main.worlds[Config.MAP_SURFACE].data, BossSim.WHO[which]), "opened again: it still waits")
		check_eq([progress.paid_by(WorldProgress.boss_of_call(id)), Crafting.refusal(r, "paladin", inv, progress)], [1 << Config.CLASSES.find("paladin"), Crafting.WHY_CALL_PAID],
			"and who paid is known")
		# A session's fight on the same file waits there too; what it writes is what it was given.
		var rec: WorldSave.BossRecord = WorldSave.boss_record(f)
		var hosted: BossFight = _set_up(f, map)
		check(hosted.defeated() and hosted.pillars.all(func(p: BossFight.Pillar) -> bool: return p.fallen), "a fight set up anew: dead, its pillars broken")
		WorldSave.apply_boss(hosted, rec)
		check(hosted.called and hosted.sim.state == BossSim.State.SLEEP and _all_stand(hosted), "the file's call: asleep in its room, every pillar standing")
		check(WorldSave._record_bytes(WorldSave.boss_record(hosted)) == WorldSave._record_bytes(rec), "and written as it was")
		f.data.boss_fight = f
		var ore_before: int = inv.count_of(ore)
		var calls: int = progress.calls
		main.travel(map)
		main.player.teleport(f.sim.home + Vector2(0, 40))
		f.sim.state = BossSim.State.DEAD
		f.called = false
		main._physics_process(1.0 / 60.0)
		inv.add(ItemDB.MONEY, r.inputs[0].count)
		check_eq(Crafting.refusal(r, "paladin", inv, progress), Crafting.WHY_ROOM_TAKEN, "not with someone in its room")
		f.call_back()
		main._physics_process(1.0 / 60.0)
		var first: String = "%s/false/%s" % [f.id, main.player.class_id()]
		FightRecord._best = {first: 5}
		main.hud.show_record(PackedStringArray())
		f.wake([main.player] as Array[Player])
		f.record.ticks = 3
		f.hit(f.sim.hp_max, main.player.get_instance_id())
		main._log_boss(main.arenas[map])
		main._show_boss_bar()
		var told: PackedStringArray = main.hud.record_now()
		check(told.size() == 3 and told[0].begins_with("다시 부른 " + NamesKo.boss(f.id)) and not told[0].contains("("), "the called one's fight is told as one: %s" % told)
		check(FightRecord._best[first] == 5 and FightRecord._best.size() == 2, "faster than the first's, whose time stays: %s" % FightRecord._best)
		main.player.teleport(DungeonGen.arrival_point(f.data))
		var crystals: int = 0
		for c: StringName in Element.CRYSTALS:
			crystals += inv.count_of(c)
		check(f.defeated() and not f.called and inv.count_of(ore) == ore_before + 4 and crystals == 1 and inv.count_of(relic) == 0
			and progress.calls == calls + 1, "killed again: 4 ore, a crystal, no relic, the world to save (%d, %d)" % [inv.count_of(ore) - ore_before, crystals])
		check_eq(Crafting.refusal(r, "paladin", inv, progress), "", "and it may be called again")
		# Short of the money, crystals: of the kind he has the most of first. Short of those too, the money is asked for.
		var n: int = Config.CALL_CRYSTALS[id]
		for c: StringName in Element.CRYSTALS:
			_away(inv, c, inv.count_of(c))
		_away(inv, ItemDB.MONEY, inv.count_of(ItemDB.MONEY) - r.inputs[0].count + 1)
		inv.add(&"crystal_earth", n - 1)
		check(Crafting.as_paid(r, inv) == r and Crafting.refusal(r, "paladin", inv, progress) == Crafting.WHY_MISSING and NamesKo.call_cost(r, inv) == "%d닢" % (40 << which), "%s: a coin and a crystal short" % id)
		check(str(InfoCard.of_recipe(r, "paladin", inv, progress).blocks).contains(" %d/%d · 결정 %d/%d" % [(40 << which) - 1, 40 << which, n - 1, n]), "%s: the card says how short of both" % id)
		inv.add(&"crystal_fire", 1)
		check_eq([Crafting.as_paid(r, inv).inputs[0].items()[0], Crafting.as_paid(r, inv).inputs[0].count, NamesKo.call_cost(r, inv)], [&"crystal_earth" if n > 2 else &"crystal_fire", n, "결정 %d개" % n], "%s: %d crystals in its stead" % [id, n])
		inv.add(&"crystal_earth", 2)
		check(Crafting.craft(r, "paladin", inv, progress).ok() and f.called and [inv.count_of(&"crystal_earth"), inv.count_of(&"crystal_fire"), inv.count_of(ItemDB.MONEY)]
			== [1, 1, (40 << which) - 1], "%s: called for them alone" % id)
		f.sim.state = BossSim.State.DEAD
		f.called = false
		progress.set_paid(which, 0)
		f.call_back()
		f.players_now = func() -> Array[Player]: return [] as Array[Player]
		f.pending_edits.clear()
		f.hit(f.sim.hp_max, main.player.get_instance_id())
		check(f.defeated() and f.pending_edits.size() == 2, "nobody on the map as it falls: its reward lies there (%d)" % f.pending_edits.size())
		f.pending_edits.clear()
		f.call_back()
		while f.data.drops.size() < Config.MAX_DROPS:
			EditLog.apply_to_data(f.data, EditLog.WorldEdit.drop_put(WorldData.Drop.new(f.data.new_drop_id(), &"stone_b", 1, ItemDB.normalize_grade(&"stone_b"), Vector2i(8, 8))))
		var displaced: int = f.stat("drops_displaced")
		var plain: Array[int] = []
		for drop: WorldData.Drop in f.data.drops.values():
			if drop.item != Config.BOSS_RELIC and drop.item != Config.SAINT_RELIC \
					and f.data.get_value(WorldData.Layer.PLACEABLE, drop.cell()) not in WorldData.BAGS:  # the pilgrim's load of the day (DayFind) may stand there
				plain.append(drop.id)
		plain.sort()
		f.hit(f.sim.hp_max, main.player.get_instance_id())
		check(f.stat("drops_displaced") == displaced + 2 and f.pending_edits.size() == 4, "a full floor: two go for the reward (%d edits)" % f.pending_edits.size())
		var gone: Array[int] = []
		for e: EditLog.WorldEdit in f.pending_edits:
			if e.kind == EditLog.Kind.DROP_REMOVE:
				gone.append(e.drop_id)
		check(gone == plain.slice(0, 2), "the oldest two that are no relic and in no bag (%s of %s)" % [gone, plain.slice(0, 3)])
		f.pending_edits.clear()
		main.save_now("test")
		_quit(main)
		main = await _open(args)
		check(main.arenas[map].boss.defeated() and not main.arenas[map].boss.called, "opened again: dead")
		_quit(main)


## An arrow kills it while the bag is full: the world written on that tick (Config.SAVE_ON_PROGRESS) has the relic on the ground with the flag
## (the arrows fly after the boss's own step: Arena.step takes its edits again at its end).
func _check_kill_saved() -> void:
	var main: Main = await _open(["--world=Relic", "--class=archer", "--test-no-spawns"])
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--boss2"])))
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var f: BossFight = a.boss
	var p: Player = main.player
	fill(p.inventory)
	p.teleport(f.sim.home + Vector2(0, 40))
	main._physics_process(1.0 / 60.0)
	f.frozen = true
	f.sim.hp = 1
	a.player_attack(p, Combat.class_weapon("archer"), Combat.aim_code(f.sim.pos - p.sim_position))
	for i: int in 30:
		if f.sim.alive():
			main._physics_process(1.0 / 60.0)
	check(not f.sim.alive() and a.shots.is_empty() and p.inventory.count_of(Config.SAINT_RELIC) == 0, "an arrow killed it, the bag full")
	var s: WorldSave.Saved = WorldSave.load_from(SaveStore.new(_dir).world_path("Relic"))
	var lying: int = 0
	if s.ok():
		for drop: int in s.maps[Config.MAP_DUNGEON2].drops:
			lying += 1 if s.maps[Config.MAP_DUNGEON2].drops[drop].item == Config.SAINT_RELIC else 0
	check(s.ok() and s.maps[Config.MAP_SURFACE].progress.boss2_defeated and lying == 1,
		"the file of the kill's tick: the flag and the relic on the ground (%d) %s" % [lying, s.error])
	_quit(main)


## The format 4 fixture opened offline: the saint asleep in the room its player had dug into, the rest as saved.
func _check_old_world() -> void:
	SaveWorldTest._write(SaveStore.new(_dir).world_path("Four"), FileAccess.get_file_as_bytes(FIXTURE_V4))
	var main: Main = await _open(["--world=Four", "--test-no-spawns"])
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	check(a.boss.sim != null and a.boss.sim.state == BossSim.State.SLEEP and a.boss.pillars.size() >= 3, "the saint sleeps there, its pillars stand")
	var hurt: int = 0
	for h: HereticSim in a.heretics:
		hurt += 1 if h.kind == &"bloated" and h.hp == 51 else 0
		check(not a.boss.room.holds(h.pos), "nobody spawned in its room")
	check(hurt == 1 and main.world_progress().altar_tier == 1, "the hurt bloated one and the altar's tier as saved")
	main.save_now("test")
	var s: WorldSave.Saved = WorldSave.load_from(SaveStore.new(_dir).world_path("Four"))
	check(s.ok() and s.boss2 != null and s.fitted.is_empty(), "written again as format 5: %s" % s.error)
	_quit(main)


# --- the pictures --------------------------------------------------------------------------------------------------------------------

## The view draws every state of the fight and shows the ward.
func _check_view() -> void:
	var a: Arena = saint_on([Vector2i(17, 12)])
	var host: Node2D = Node2D.new()
	var entities: Node2D = Node2D.new()
	host.add_child(entities)
	add_node(host)
	var v: BossFightView = BossFightView.new()
	host.add_child(v)
	v.setup(a.boss, entities)
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(30, 0)))
	var party: Array[Player] = [p]
	check(v.boss is SaintView, "the saint's own view")
	# the pools' layer comes later (CombatView makes it with the first kinds): the warnings and beams still go over it
	var pools_layer: Node2D = Node2D.new()
	host.add_child(pools_layer)
	host.move_child(pools_layer, entities.get_index())
	v.sync()
	check(v.ground.get_index() > pools_layer.get_index() and v.ground.get_index() < entities.get_index(), "its warnings lie over the pools, under the figures")
	check(v._dust.get_index() < v._fills.get_index() and v._dust.show_behind_parent and v._fills.show_behind_parent,
		"a breaking pillar's dust, over it what fills a circle up, over that the rings")
	for what: int in BossSim.SAINT_ATTACKS:
		attack(a, what, p, party, 0)
		var most: int = 0
		for t: int in 90:
			B.run_world(a, party, 1)
			a.boss.sim.recover = 9999
			v.sync()
			var full: Array[Vector3] = BossFightView.fills(a.boss)
			most = maxi(most, full.size())
			if v._fills.visible == full.is_empty():
				fail("%s tick %d: %d circles fill up, and the picture says otherwise" % [BossSim.ATTACK_NAMES[what], t, full.size()])
				break
			if v.boss.body.texture == null or not Rect2(Vector2.ZERO, v.boss.body.texture.get_size()).encloses(v.boss.body.region_rect):
				fail("%s tick %d: no picture" % [BossSim.ATTACK_NAMES[what], t])
				break
		check(most == 0 if what == BossSim.Attack.CROSS else most == 1 if what == BossSim.Attack.SLAM else most > 1,
			"%s: %d circles fill up" % [BossSim.ATTACK_NAMES[what], most])
	a.boss.sim.pos = a.pools[0].pos
	a.boss.hit(20, p.get_instance_id())
	v.sync()
	var saint: SaintView = v.boss
	check(saint.warded and saint.ward_ticks > 0, "the ward shows on a halved blow")
	a.boss._flash(&"rise", B.near_home(a, Vector2(-40, 0)), 16.0)
	v.sync()
	check_eq(v.rises.size(), 1, "a called root's rising stands among the figures")
	B.run_world(a, party, BossFight.FLASH_TICKS)
	v.sync()
	check(v.rises.is_empty(), "and is gone")
	_check_behind(v, a, p)
	a.boss.hit(99999, p.get_instance_id())
	B.run_world(a, party, 60)
	v.sync()
	check(not saint.warded and not saint.light.visible, "dead: no ward, no light")
	check(saint.ember.enabled, "its fallen halo still glows")
	v.clear()
	# The leader's figure does the same.
	var l: Arena = B.fight_on(B.open_dungeon(), B.test_room())
	var lhost: Node2D = Node2D.new()
	var lentities: Node2D = Node2D.new()
	lhost.add_child(lentities)
	add_node(lhost)
	var lv: BossFightView = BossFightView.new()
	lhost.add_child(lv)
	lv.setup(l.boss, lentities)
	_check_behind(lv, l, player(l.data, "paladin", B.near_home(l, Vector2(60, 0))))
	lv.clear()


## Quality 12-11: a player behind the boss's figure (north of its feet, his middle in its box), this machine's or a friend, sees through it
## (VillageView's fade); in front of it or beside it the figure is whole again.
func _check_behind(v: BossFightView, a: Arena, p: Player) -> void:
	var friend: Player = player(a.data, "miner", a.boss.sim.pos + Vector2(80, 0))
	v.entities.add_child(p)
	v.entities.add_child(friend)
	p.teleport(a.boss.sim.pos + Vector2(60, 0))
	for who: Player in [p, friend]:
		who.teleport(a.boss.sim.pos + Vector2(2, -24.0))
		for t: int in 10:
			v.sync()
		check(is_equal_approx(v.boss.rig.modulate.a, VillageView.BEHIND_ALPHA), "%s behind %s: see-through (%.2f)" % [who.class_id(),
			v.boss.name, v.boss.rig.modulate.a])
		# on the edge of it nothing flickers: what does not begin there goes on there
		var edge: Vector2 = Vector2(a.boss.sim.own("hit_radius_px") + BossFightView.BEHIND_GROW_PX + 2.0, -24.0)
		who.teleport(a.boss.sim.pos + edge)
		v.sync()
		check(is_equal_approx(v.boss.rig.modulate.a, VillageView.BEHIND_ALPHA), "%s two px out: still see-through" % who.class_id())
		who.teleport(a.boss.sim.pos + Vector2(0, 24.0))
		for t: int in 10:
			v.sync()
		check_eq(v.boss.rig.modulate.a, 1.0, "%s in front of it: whole again" % who.class_id())
		who.teleport(a.boss.sim.pos + edge)
		v.sync()
		check_eq(v.boss.rig.modulate.a, 1.0, "%s there from outside: not yet" % who.class_id())
		who.teleport(a.boss.sim.pos + Vector2(40, -10))
		v.sync()
		check_eq(v.boss.rig.modulate.a, 1.0, "%s beside it: whole" % who.class_id())
	v.entities.remove_child(p)
	v.entities.remove_child(friend)


## The art contract: the manifest's seven sheets on 64 x 64 cells in three rows with the figure in its box, the warning poses held until the blow,
## the pillar's four looks, the effects as wide and long as the rules' reach.
func _check_art() -> void:
	var drawn: PackedStringArray = []
	if check(Array(SaintArt.ANIMS).all(func(anim: String) -> bool:
			return ResourceLoader.exists(SaintArt.DIR + HereticArt.text(SaintArt.anim_row(anim), "file"))), "the manifest names its seven sheets and they are there"):
		for anim: String in SaintArt.ANIMS:
			var row: Dictionary = SaintArt.anim_row(anim)
			var columns: int = HereticArt.num(row, "columns")
			var tex: Texture2D = SaintArt.sheet(anim)
			check(tex != null and Vector2i(tex.get_size()) == Vector2i(columns * SaintArt.CELL.x, 3 * SaintArt.CELL.y), "%s: %d columns, three rows of 64" % [anim, columns])
			check(HereticArt.num(row, "frames") >= 1 and HereticArt.num(row, "frames") <= columns, "%s: its frames" % anim)
			if anim in ["scatter", "cross", "slam"]:
				for r: int in 3:
					check(SaintArt.hit_column(row, r) > columns - HereticArt.num(row, "frames") and SaintArt.hit_column(row, r) < columns,
						"%s row %d: a blow column after a wind-up" % [anim, r])
				var s: BossSim = BossSim.new()
				s.id = BossSim.SAINT
				s.state = BossSim.State.ATTACK
				s.attack = BossSim.ATTACK_NAMES.find(anim)
				var blow: int = BossSim.picture_blow_tick(s.attack)
				s.state_ticks = blow - 4
				check_eq(SaintArt.pose(s), [anim, SaintArt.hit_column(row, 0) - 1], "%s: the warning pose is reached and held" % anim)
				s.state_ticks = blow
				check_eq(SaintArt.pose(s), [anim, SaintArt.hit_column(row, 0)], "%s: the blow's column on the blow" % anim)
			if anim in ["walk", "idle"]:
				var img: Image = LightGen.to_rgba8(tex.get_image())
				for c: int in columns * 3:
					var cell: Rect2i = Rect2i(Vector2i(c % columns, c / columns) * SaintArt.CELL, SaintArt.CELL)
					var used: Rect2i = img.get_region(cell).get_used_rect()
					check(used.has_area() and used.size.y <= 45 and used.end.y >= SaintArt.FEET.y - 2 and used.end.y <= SaintArt.FEET.y + 1,
						"%s cell %d: at most 45 px tall, on its feet: %s" % [anim, c, used])
		drawn.append("body")
	for path: String in [SaintArt.PILLAR, SaintArt.PILLAR_GLINT]:
		check(ResourceLoader.exists(path) and Vector2i((load(path) as Texture2D).get_size()) == PillarArt.SIZE * Vector2i(4, 1),
			"%s: four looks of the first pillar's size" % path.get_file())
	# the effects lie on the rules' places and are as wide as what they hurt
	var reach: Dictionary[String, float] = {SaintArt.LAND: BossSim.attack_num(SCATTER, "radius_px"), SaintArt.SLAM: BossSim.attack_num(SLAM, "radius_px")}
	var length: float = BossSim.attack_num(CROSS, "length_px")
	var half: float = BossSim.attack_num(CROSS, "half_width_px")
	for fx: String in SaintArt.FX:
		var tex: Texture2D = SaintArt.strip(fx)
		var cell: Vector2i = SaintArt.fx_cell(fx)
		if not check(tex != null and Vector2i(tex.get_size()) == cell * Vector2i(SaintArt.fx_frames(fx), 1) and SaintArt.fx_frames(fx) > 1,
				"%s: its strip, whole frames of %s" % [fx, cell]):
			continue
		check(Rect2i(Vector2i.ZERO, cell).has_point(SaintArt.fx_anchor(fx)), "%s: its anchor in the frame" % fx)
		var img: Image = LightGen.to_rgba8(tex.get_image())
		if reach.has(fx):
			var widest: int = 0
			for f: int in SaintArt.fx_frames(fx):
				widest = maxi(widest, img.get_region(Rect2i(SaintArt.fx_rect(fx, f))).get_used_rect().size.x)
			check(absf(widest - 2.0 * reach[fx]) <= 6.0, "%s: as wide as it hurts (%d px, radius %d)" % [fx, widest, roundi(reach[fx])])
			check(SaintArt.fx_frame(fx, BossFight.FLASH_TICKS) >= SaintArt.fx_frames(fx), "%s is over before its flash is" % fx)
		elif fx == SaintArt.BEAM or fx == SaintArt.BEAM_DIAG:
			var dir: Vector2 = Vector2.RIGHT if fx == SaintArt.BEAM else Vector2.ONE.normalized()
			var far: float = 0.0
			var off: float = 0.0
			for y: int in cell.y:
				for x: int in cell.x:
					if img.get_pixel(x, y).a8 > 0:
						var v: Vector2 = Vector2(x + 0.5, y + 0.5) - Vector2(SaintArt.fx_anchor(fx))
						far = maxf(far, v.dot(dir))
						off = maxf(off, absf(v.cross(dir)))
			check(absf(far - length) <= 2.0 and absf(off - half) <= 1.5, "%s: the beam's length and width (%.1f, %.1f each side)" % [fx, far, off])
		drawn.append(fx)
	check_eq(drawn.size(), 1 + SaintArt.FX.size(), "every picture was looked at")
