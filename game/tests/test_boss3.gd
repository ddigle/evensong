extends "res://tests/base_test.gd"
## The third dungeon's last boss (BossSim.DEMON, docs/design/foes.md 8; every number PROVISIONAL, Config.BOSS3 / BOSS3_ATTACKS): what each of its three blows hits
## and misses, the fire its embers leave (how long, how many, not in the light, not beside rubble, put out by a holy burst), one horned one and one shadow at half
## its HP, nothing of it left when the fight is over, its relic and its flag, the file, and that a client sees what its host sees.

const B := preload("res://tests/test_boss.gd")
const C := preload("res://tests/test_combat.gd")
const S := preload("res://tests/test_boss2.gd")
const SaintTest := preload("res://tests/test_net_saint.gd")
const ThirdTest := preload("res://tests/test_dungeon3.gd")
const D2 := preload("res://tests/test_dungeon2.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const EMBERS: int = BossSim.Attack.EMBERS
const FAN: int = BossSim.Attack.FAN
const CRUSH: int = BossSim.Attack.CRUSH
const PILLAR: Vector2i = Vector2i(25, 15)

var _nodes: Array[Node] = []
var _kept: Array[Arena] = []
var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_boss3_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_tables()
	_check_room()
	_check_embers()
	_check_fires_kept_off()
	_check_fan()
	_check_crush()
	_check_call()
	_check_over()
	_check_kill()
	_check_file()
	_check_wire()
	_check_seen()
	_check_rock()
	await _check_main()
	SaveWorldTest._remove_dir(_dir)
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


static func demon_on(pillars: Array[Vector2i] = []) -> Arena:
	var d: WorldData = B.open_dungeon()
	d.map_id = Config.MAP_DUNGEON3
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	a.kinds_on = true
	a.boss = BossFight.new()
	a.boss.setup_demon_with(a, B.test_room(pillars), 1)
	return a


func attack(a: Arena, what: int, at: Player, party: Array[Player], ticks: int) -> void:
	a.boss.wake(party)
	a.boss.sim.recover = 9999
	a.boss.begin_attack(what, at, party)
	a.boss.sim.recover = 9999
	B.run_world(a, party, ticks)
	a.boss.sim.recover = 9999


static func whole(p: Player) -> void:
	S.whole(p)


static func lost(p: Player) -> int:
	return S.lost(p)


func _check_tables() -> void:
	check_eq(BossSim.attacks_of(BossSim.DEMON), [EMBERS, FAN, CRUSH] as Array[int], "its three")
	for a: int in BossSim.attacks_of(BossSim.DEMON):
		check(BossSim.attacks_of(BossSim.SAINT).has(BossSim.like(a)) and not BossSim.attacks_of(BossSim.SAINT).has(a), "%s: of the saint's kind, its own" % BossSim.ATTACK_NAMES[a])
		check(NamesKo.FELLED_BY.has(BossSim.ATTACK_NAMES[a]) and NamesKo.item(Config.DEMON_RELIC) != String(Config.DEMON_RELIC), "what it did is told in words")
	for a: int in BossSim.attacks_of(BossSim.SAINT) + BossSim.attacks_of(BossSim.LEADER):
		check_eq(BossSim.like(a), a, "%s is of its own kind" % BossSim.ATTACK_NAMES[a])
	for who: StringName in BossSim.WHO:
		check(BossSim.who_on(BossSim.map_of(who)) == who and BossSim.table_of(who).has("hp_base"), "%s has a map and numbers" % who)
		check(Config.CALL_CRYSTALS.has(WorldProgress.call_of(who)) and WorldProgress.map_of_call(WorldProgress.call_of(who)) == BossSim.map_of(who), "%s has a call" % who)


## In the room the third dungeon keeps for it, by the same rules as the others': the same twice, its pillars apart, nothing of it in the way of who comes in.
func _check_room() -> void:
	for s: int in range(1, 9):
		for size: Vector2i in [DungeonSet.OLD.sizes[Config.MAP_DUNGEON3], DungeonSet.WIDE.sizes[Config.MAP_DUNGEON3]] as Array[Vector2i]:
			var r: BossRoom.Layout = BossRoom.for_demon(s, size)
			check(r.room_index >= 0 and r.pillars.size() > 0 and r.describe() == BossRoom.for_demon(s, size).describe(), "seed %d, %s: a room with pillars, the same twice" % [s, size])
	var d: WorldData = ThirdTest.third(1)
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.boss = BossFight.new()
	a.boss.setup_for(a, Config.MAP_DUNGEON3, 1)
	check(a.boss.id == BossSim.DEMON and a.boss.sim.hp_max == roundi(Config.BOSS3["hp_base"]) and a.boss.sim.state == BossSim.State.SLEEP
		and a.boss.room.describe() == BossRoom.for_demon(1, d.size).describe(), "the third map's boss is it, asleep there")


## Three circles, the first under who it goes for; where they land the floor burns as wide, a pulse every so often, for its time.
func _check_embers() -> void:
	var a: Arena = demon_on()
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(70, 0)))
	var party: Array[Player] = [p]
	attack(a, EMBERS, p, party, BossSim.attack_int(EMBERS, "telegraph") - 1)
	var spots: Array[Vector2] = []
	for c: BossFight.Circle in f.circles:
		spots.append(c.pos)
	check(spots.size() == 3 and spots[0] == p.sim_position and lost(p) == 0 and a.fires.is_empty(), "three circles, the first under him, nothing yet")
	check(f.sim.state == BossSim.State.CHASE, "it walks on while they fall")
	B.run_world(a, party, 1)
	check_eq(lost(p), BossSim.attack_int(EMBERS, "damage"), "landing: its damage")
	check(f.circles.is_empty() and a.boss_fires() == 3 and a.fires.size() == 3 and a.pools.is_empty(), "and fire, no pool, where each was")
	for i: int in mini(a.fires.size(), 3):
		check(a.fires[i].pos == spots[i] and a.fires[i].radius == BossSim.attack_num(EMBERS, "radius_px"), "as wide as its circle")
	check(not f.warded(), "nothing wards it")
	whole(p)
	B.run_world(a, party, BossSim.attack_int(EMBERS, "fire_interval") - 2)
	check_eq(lost(p), 0, "no pulse in the first interval")
	B.run_world(a, party, 2)
	check_eq(lost(p), BossSim.attack_int(EMBERS, "fire_damage"), "then its pulse")
	p.sim_position = B.near_home(a, Vector2(-100, 60))
	B.run_world(a, party, BossSim.attack_int(EMBERS, "fire_ticks") - BossSim.attack_int(EMBERS, "fire_interval") - 2)
	check_eq(a.boss_fires(), 3, "they burn till their time is over")
	B.run_world(a, party, 2)
	check_eq(a.boss_fires(), 0, "and no longer")
	f.sim.phase = 2
	attack(a, EMBERS, p, party, 1)
	check_eq(f.circles.size(), 5, "from half its HP on, five")


## No fire past BOSS3 fires_max, none in the light, none within keeps_px of rubble; what burns beside rubble as it lands goes out; a holy burst puts them out.
func _check_fires_kept_off() -> void:
	var a: Arena = demon_on([PILLAR])
	var f: BossFight = a.boss
	var p: Player = player(a.data, "cleric", B.near_home(a, Vector2(-90, 0)))
	var party: Array[Player] = [p]
	var most: int = roundi(Config.BOSS3["fires_max"])
	for i: int in 4:
		attack(a, EMBERS, p, party, BossSim.attack_int(EMBERS, "telegraph"))
		whole(p)
	check(f.stat("fires_capped") > 0 and a.boss_fires() == most, "no more than %d burn (%d)" % [most, a.boss_fires()])
	check(a.douse_fires(p.sim_position, 40.0, p.get_instance_id()) > 0 and a.boss_fires() < most, "a holy burst puts them out")
	var on: Vector2i = Vector2i(a.fires[0].pos / Config.TILE)
	var burn: int = a.boss_fires()
	check(a.douse_on([on] as Array[Vector2i], p.get_instance_id()) > 0 and a.boss_fires() < burn, "ice dust too")
	a.clear_boss_fires()
	check(a.fires.is_empty() and a.data.fires.is_empty(), "all of them out")
	# beside the pillar while it stands, a fire; then its rubble comes down
	var keeps: float = Config.BOSS3["keeps_px"]
	var foot: Vector2 = f.pillars[0].centre()
	var far: Vector2 = foot + Vector2(-keeps - 24.0, 0.0)
	check(a.lay_boss_fire(foot + Vector2(-keeps + 8.0, 0.0), 22.0, 4, 480, 30) and a.lay_boss_fire(far, 22.0, 4, 480, 30), "two burn")
	p.sim_position = B.near_home(a, Vector2(-100, 60))
	while not f.pillars[0].fallen and f.pillars[0].hits < 99:
		f.blow(0, p.get_instance_id(), true)
		B.run_world(a, party, Config.BOSS_PILLARS["telegraph_ticks"] as int if f.pillars[0].falling >= 0 else 1)
	check(a.data.fires == [Vector3(far.x, far.y, 22.0)], "the map knows of that one (%s)" % [a.data.fires])
	check(f.pillars[0].fallen and a.boss_fires() == 1 and a.fires[0].pos == far and f.stat("fires_smothered") == 1, "the rubble puts out the near one alone")
	p.sim_position = foot + Vector2(-30, 0)
	var fires: int = f.stat("fires")
	attack(a, EMBERS, p, party, BossSim.attack_int(EMBERS, "telegraph"))
	check(f.stat("fires_kept_off") > 0 and a.fires.all(func(fire: Arena.Fire) -> bool: return fire.pos.distance_to(foot) > keeps), "and none catches beside it (%d of %d)" % [
		f.stat("fires_kept_off"), f.stat("fires") - fires + f.stat("fires_kept_off")])
	a.clear_boss_fires()
	a.safe = SafeZone.new(p.sim_position, 60.0)
	check(not a.lay_boss_fire(p.sim_position, 22.0, 4, 480, 30) and a.fires.is_empty(), "nor in the light")


## Three beams, the middle one at him, 30 degrees apart; between them nothing, nor past their reach, nor behind it; a standing pillar stops one.
func _check_fan() -> void:
	var a: Arena = demon_on([PILLAR])
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(-100, 0)))
	var party: Array[Player] = [p]
	var tele: int = BossSim.attack_int(FAN, "telegraph")
	var far: float = BossSim.attack_num(FAN, "length_px")
	attack(a, FAN, p, party, tele - 1)
	check(f.beams.size() == 3 and lost(p) == 0 and f.beams.all(func(m: BossFight.Beam) -> bool: return not m.struck), "three lines, no damage yet")
	var at: float = (p.sim_position - f.sim.pos).angle()
	for i: int in mini(f.beams.size(), 3):
		check(absf(angle_difference(f.beams[i].dir.angle(), at + deg_to_rad(30.0 * (i - 1)))) < 0.01, "30 degrees apart, the middle one at him")
	B.run_world(a, party, 1)
	check_eq(lost(p), BossSim.attack_int(FAN, "damage"), "then whoever is on one")
	B.run_world(a, party, BossSim.attack_int(FAN, "show_ticks"))
	check(f.beams.is_empty(), "and it goes out")
	var aim: Player = player(a.data, "archer", B.near_home(a, Vector2(-100, 0)))
	var both: Array[Player] = [aim, p]
	for row: Array in [[-100.0, 0.0, true, "on the middle one"], [-100.0, 30.0, true, "on a side one"], [-100.0, 15.0, false, "between two"],
			[-100.0, 45.0, false, "beside them"], [-far + 4.0, 0.0, true, "at their end"], [-far - 14.0, 0.0, false, "past it"], [60.0, 0.0, false, "behind it"]]:
		var along: float = row[0]
		var turned: float = row[1]
		B.run_world(a, both, 40)
		whole(p)
		whole(aim)
		aim.sim_position = f.sim.pos + Vector2(-100, 0)
		p.sim_position = f.sim.pos + Vector2(along, 0.0).rotated(deg_to_rad(turned))
		attack(a, FAN, aim, both, tele)
		check_eq(lost(p) > 0, row[2], str(row[3]))
	B.run_world(a, both, 40)
	f.sim.pos = Vector2(Arena.spawn_feet(PILLAR - Vector2i(4, 0)))
	whole(p)
	p.sim_position = f.sim.pos + Vector2(Config.TILE * 6, 0)
	aim.sim_position = p.sim_position
	attack(a, FAN, aim, both, tele)
	check(lost(p) == 0 and f.beams[1].length < Config.TILE * 4.0, "behind a standing pillar: nothing")
	B.run_world(a, both, 40)
	f.sim.stun_immune = 0
	attack(a, FAN, aim, both, 10)
	f.stun(60)
	check(f.beams.is_empty() and f.sim.state == BossSim.State.CHASE, "a stun before the blow stops it")


func _check_crush() -> void:
	var a: Arena = demon_on()
	var wide: float = BossSim.attack_num(CRUSH, "radius_px")
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(0, wide - 1.0)))
	var out: Player = player(a.data, "archer", B.near_home(a, Vector2(wide + 1.0, 0)))
	var party: Array[Player] = [p, out]
	attack(a, CRUSH, p, party, BossSim.attack_int(CRUSH, "telegraph") - 1)
	check(lost(p) == 0, "no damage while its circle fills")
	B.run_world(a, party, 1)
	check(lost(p) == BossSim.attack_int(CRUSH, "damage") and lost(out) == 0, "then whoever is in it, not a step outside")
	check(a.fires.is_empty(), "and no fire")
	# R84, as in a pool: the floor he set burning shields nobody from his blow. A bomb's fire does for a moment.
	for demons: bool in [true, false]:
		B.run_world(a, party, 60)
		whole(p)
		attack(a, CRUSH, p, party, BossSim.attack_int(CRUSH, "telegraph") - 2)
		a._lay_fire(p.sim_position, 4, 60, 10.0, 30, demons)
		B.run_world(a, party, 2)
		check_eq(lost(p), 4 + (BossSim.attack_int(CRUSH, "damage") if demons else 0), "in %s fire as it lands" % ("his" if demons else "a bomb's"))
		a.fires.clear()
	check(WayOut._clear(a, p.sim_position) > 0.0, "once it has struck the dash has nothing to leave")
	B.run_world(a, party, 60)
	attack(a, CRUSH, p, party, 10)
	check(WayOut._clear(a, p.sim_position) < 0.0 and WayOut._clear(a, out.sim_position) > 0.0, "a dash knows who stands in it")


## At half its HP one horned one and one shadow come, once.
func _check_call() -> void:
	var a: Arena = demon_on()
	var f: BossFight = a.boss
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(20, 30)))
	var party: Array[Player] = [p]
	f.wake(party)
	f.sim.recover = 9999
	f.hit(f.sim.hp_max / 2 - 1, p.get_instance_id())
	B.run_world(a, party, 2)
	check(f.sim.phase == 1 and a.heretics.is_empty(), "above half: nobody")
	f.hit(2, p.get_instance_id())
	f.sim.recover = 9999
	B.run_world(a, party, 2)
	var got: Dictionary[StringName, int] = {}
	for h: HereticSim in a.heretics:
		got[h.kind] = got.get(h.kind, 0) + 1
	check(f.sim.phase == 2 and got == ({&"horned": 1, &"shadow": 1} as Dictionary[StringName, int]), "at half: one of each (%s)" % got)
	check_eq(f.sim.adds.size(), 2, "its own, gone with it")
	f._start_return("test")
	check(a.heretics.is_empty() and f.sim.adds.is_empty() and f.sim.state == BossSim.State.RETURN, "as soon as it turns for home")
	f.sim.state = BossSim.State.CHASE
	B.run_world(a, party, 300)
	check(a.heretics.is_empty(), "and never again")


## The fight given up: its fires, its circles, its beams and those it called are gone; a flask's fire stays.
func _check_over() -> void:
	for how: String in ["reset", "killed"]:
		var a: Arena = demon_on()
		var f: BossFight = a.boss
		var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(40, 30)))
		var party: Array[Player] = [p]
		attack(a, EMBERS, p, party, BossSim.attack_int(EMBERS, "telegraph"))
		a._lay_fire(B.near_home(a, Vector2(-120, 60)), 5)
		f.hit(f.sim.hp_max / 2 + 1, p.get_instance_id())
		f.sim.recover = 9999
		B.run_world(a, party, 2)
		check(a.boss_fires() == 3 and a.fires.size() == 4 and a.heretics.size() == 2, "%s: fire and its two before" % how)
		f.begin_attack(FAN, p, party)
		if how == "reset":
			f.reset("test")
		else:
			f.hit(99999, p.get_instance_id())
		B.run_world(a, [] as Array[Player], 2)
		check(a.boss_fires() == 0 and a.fires.size() == 1 and f.beams.is_empty() and f.circles.is_empty(), "%s: only the flask's fire burns on" % how)
		check(a.heretics.filter(func(h: HereticSim) -> bool: return h.alive()).is_empty(), "%s: its two are gone" % how)


func _check_kill() -> void:
	var a: Arena = demon_on([PILLAR])
	var f: BossFight = a.boss
	var party: Array[Player] = [player(a.data, "paladin", B.near_home(a, Vector2(30, 30))), player(a.data, "archer", B.near_home(a, Vector2(-30, 30)))]
	B.run_world(a, party, 1)
	check_eq(f.sim.hp_max, roundi(Config.BOSS3["hp_base"] * 1.8), "two players: more HP")
	f.hit(99999, party[0].get_instance_id())
	for p: Player in party:
		check_eq(Main.relics_in(p.inventory), 1, "which a guest's own file is written for at once")
		check(p.inventory.count_of(Config.DEMON_RELIC) == 1 and p.inventory.count_of(Config.SAINT_RELIC) + p.inventory.count_of(Config.BOSS_RELIC) == 0, "its relic for each, no other")
	var g: WorldProgress = a.data.progress
	check(g.boss3_defeated and not g.boss2_defeated and not g.boss_defeated and f.defeated(), "its own flag")
	f.setup_demon_with(a, B.test_room([PILLAR]), 1)
	check(not f.sim.alive(), "a world where it fell: it lies there")


## The world's file: a fight left off is asleep and whole again, its pillars too; one that is won stays won. Without the third map the section is empty.
func _check_file() -> void:
	var r: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps({Config.MAP_SURFACE: D2.surface(1), Config.MAP_DUNGEON: DungeonGen.generate(1)} as Dictionary[int, WorldData], 1)
	var none: WorldSave.Saved = WorldSave.read(r.capture())
	check(none.ok() and none.boss3 == null, "no third dungeon: nothing of it in the file (%s)" % none.error)
	var below: WorldData = ThirdTest.third(1, DungeonSet.OLD)
	below.progress = r.maps[Config.MAP_SURFACE].progress
	r.maps[Config.MAP_DUNGEON3] = below
	var a: Arena = Arena.new()
	a.setup(below, 1)
	a.kinds_on = true
	a.boss = BossFight.new()
	a.boss.setup_for(a, Config.MAP_DUNGEON3, 1)
	r.arenas[Config.MAP_DUNGEON3] = a
	var f: BossFight = a.boss
	for i: int in 4:
		f.blow(1, 0, true)
	var p: Player = player(below, "paladin", f.sim.home + Vector2(0, 20))
	B.run_world(a, [p] as Array[Player], 1)
	f.frozen = true
	a.lay_boss_fire(f.sim.pos + Vector2(40, 0), 22.0, 4, 480, 30)
	f.hit(f.sim.hp_max / 2, p.get_instance_id())
	var s: WorldSave.Saved = WorldSave.read(r.capture())
	if not check(s.ok() and s.boss3 != null and s.boss2 == null, "its record is in the file, by itself: %s" % s.error):
		return
	var back: BossFight = _reopened(s)
	check_eq([back.sim.state, back.sim.hp, back.pillars[1].hits, back.pillars[1].fallen, back.sim.adds.size()], [BossSim.State.SLEEP, back.sim.hp_max, 0, false, 0],
		"saved in a fight: asleep and whole, its pillars too")
	for i: int in 9:
		f.blow(0, p.get_instance_id(), true)
	f.hit(99999, p.get_instance_id())
	var dead: WorldSave.Saved = WorldSave.read(r.capture())
	if check(dead.ok() and dead.maps[Config.MAP_SURFACE].progress.boss3_defeated and not dead.maps[Config.MAP_SURFACE].progress.boss2_defeated, "won: its flag is in the file"):
		var lies: BossFight = _reopened(dead)
		check(not lies.sim.alive() and lies.pillars[0].fallen and lies.pillars[1].hits == 4, "and it lies there, its pillars as the fight left them")


func _reopened(s: WorldSave.Saved) -> BossFight:
	var d: WorldData = s.maps[Config.MAP_DUNGEON3]
	d.progress = s.maps[Config.MAP_SURFACE].progress
	var a: Arena = Arena.new()
	a.setup(d, s.world_seed)
	a.boss = BossFight.new()
	a.boss.setup_for(a, Config.MAP_DUNGEON3, s.world_seed)
	WorldSave.apply_boss(a.boss, s.boss3)
	_kept.append(a)
	return a.boss


## What its host sees and hears a client sees and hears: each blow, the fires on the floor, one put out, its half and the end of the fight.
func _check_wire() -> void:
	var w: SaintTest.SaintWire = SaintTest.SaintWire.new([], 0, 0.0, 1, demon_on([Vector2i(21, 13), Vector2i(24, 19)]))
	if not check(w.ok and w.mirror() != null and w.mirror().id == BossSim.DEMON, "the client's is the demon, from the third map's snapshot"):
		return
	var f: BossFight = w.fight
	var m: BossFight = w.mirror()
	check(m.sim.hp_max == roundi(Config.BOSS3["hp_base"]) and m.pillars.size() == 2, "asleep, its HP, its pillars")
	var by: SaintTest = SaintTest.new()
	var party: Array[Player] = by._wire_party(w)
	var s: SaintTest.Same = SaintTest.Same.new()
	f.test_attack = FAN
	by._run_same(w, func() -> bool: return f.stat("fan_done") > 0 or w.tick > 1300, 400, s)
	var most: int = 0
	for what: int in [FAN, EMBERS, CRUSH, EMBERS]:
		f.test_attack = what
		var seen: Array[int] = [0]
		by._run_same(w, func() -> bool:
			seen[0] += int(f.sim.attack == what and f.sim.state_ticks == 1)
			return seen[0] > 1, 900, s)
		most = maxi(most, w.nc.arena.fires.size())
	check(most >= 3, "the client has its fires (%d)" % most)
	while w.host.boss_fires() == 0 and w.tick < 9000:
		by._run_same(w, func() -> bool: return w.host.boss_fires() > 0, 60, s)
	var out: int = w.host.douse_fires(w.host.fires[0].pos, 12.0, party[0].get_instance_id())
	by._run_same(w, func() -> bool: return false, 30, s)
	f.hit(f.sim.hp - f.sim.hp_max / 2, party[0].get_instance_id())
	by._run_same(w, func() -> bool: return f.sim.phase == 2 and f.sim.adds.size() == 2 and w.host.boss_fires() > 0, 900, s)
	by._run_same(w, func() -> bool: return false, 30, s)
	check(out > 0 and f.sim.adds.size() == 2 and w.nc.arena.heretics.size() == 2, "at half its two are at the client's too (%d)" % w.nc.arena.heretics.size())
	f.reset("test")
	by._run_same(w, func() -> bool: return false, 30, s)
	check(w.nc.arena.fires.is_empty() and m.beams.is_empty() and m.circles.is_empty(), "the fight over: nothing of it left there")
	check_eq(s.off, 0, "its circles, beams, flashes and fires each tick: %s" % s.first)
	check_eq(s.sound_off, 0, "its sounds: %s (%s)" % [s.first_sound, s.sounds])
	check_eq(s.body_off, 0, "its HP: %s" % s.first_body)
	check(s.sounds.has("slam") and s.sounds.has("land") and s.sounds.has("light"), "all three heard: %s" % s.sounds)
	w.free_players()


## How it is drawn and heard while it has nothing of its own: in the saint's pictures, redder, its blows marked on the ground.
func _check_seen() -> void:
	var a: Arena = demon_on([PILLAR])
	var host: Node2D = Node2D.new()
	var entities: Node2D = Node2D.new()
	host.add_child(entities)
	add_node(host)
	var v: BossFightView = BossFightView.new()
	host.add_child(v)
	v.setup(a.boss, entities)
	check(v.boss is DemonView and v.boss.who() == BossSim.DEMON and v.boss.tint() != Color.WHITE, "its own view")
	var p: Player = player(a.data, "paladin", B.near_home(a, Vector2(30, 0)))
	for what: int in BossSim.attacks_of(BossSim.DEMON):
		attack(a, what, p, [p] as Array[Player], 0)
		var marked: int = 0
		var most: int = 0
		for t: int in 90:
			B.run_world(a, [p] as Array[Player], 1)
			a.boss.sim.recover = 9999
			v.sync()
			marked += int(a.boss.beams.size() + a.boss.circles.size() > 0 or SaintView.slams(a.boss.sim))
			most = maxi(most, BossFightView.fills(a.boss).size())
			if v.boss.body.texture == null or not Rect2(Vector2.ZERO, v.boss.body.texture.get_size()).encloses(v.boss.body.region_rect):
				fail("%s tick %d: no picture" % [BossSim.ATTACK_NAMES[what], t])
				break
		check(marked >= BossSim.attack_int(what, "telegraph") - 2, "%s: on the ground for its whole warning (%d ticks)" % [BossSim.ATTACK_NAMES[what], marked])
		check_eq(most, {EMBERS: 3, FAN: 0, CRUSH: 1}[what], "%s: so many circles fill up" % BossSim.ATTACK_NAMES[what])
	for what: StringName in DemonView.SOUNDS.values() + [(v.boss as DemonView).beam_sound(), SfxEars.BOSS_WARN[EMBERS], SfxEars.BOSS_WARN[FAN], SfxEars.BOSS_WARN[CRUSH]]:
		check(SfxTable.EVENTS.has(what), "%s is a sound the game has" % what)
	a.boss.hit(99999, p.get_instance_id())
	B.run_world(a, [p] as Array[Player], 60)
	v.sync()
	check(not v.boss.light.visible and (v.boss as DemonView).ember.enabled, "dead: its light is out, an ember glows")
	v.clear()


## Where the deep dungeons' own art is not there, its walls are the second's stone.
func _check_rock() -> void:
	var drawn: CaveView = add_node(CaveView.new()) as CaveView
	drawn.setup(ThirdTest.third(1, DungeonSet.OLD))
	var rock: Cave3D = Cave3D.new()
	rock.setup(drawn, ShaderMaterial.new())
	check(rock._stone_size.x > 0.0 and not rock._parts.is_empty(), "the old rock stands on the third map too (%d)" % rock._parts.size())
	rock.leave()
	rock.free()


func _open(args: Array[String]) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir, "--world=Demon", "--test-no-spawns"] + args))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	return main


## Alone in a world that has it: down to its room, its bar and its name, and its fall, told and kept.
func _check_main() -> void:
	var main: Main = await _open(["--third-dungeon"])
	main.world_progress().altar_tier = Config.ENTRANCE3_TIER
	main.world.altar_tier_changed()
	main.travel(Config.MAP_DUNGEON3)
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--test-boss", "--test-boss-attack=fan"])))
	var f: BossFight = main.boss_fight()
	var p: Player = main.player
	if not check(f != null and f.id == BossSim.DEMON and not f.room.holds(p.sim_position) and f.sim.state == BossSim.State.SLEEP, "--test-boss: by its door, asleep"):
		return
	p.teleport(f.sim.home + Vector2(0, 40))
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	main._show_boss_bar()
	check(f.sim.awake() and main.hud.boss_ratio == 1.0 and main.hud.boss_who == BossSim.DEMON and not main.hud.boss_warded, "inside: it wakes, its bar")
	f.record.ticks = 60
	f.hit(99999, p.get_instance_id())
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	main._log_boss(main.arenas[Config.MAP_DUNGEON3])
	main._show_boss_bar()
	main.hud._text_key()
	check(main.hud._note_texts.has(NamesKo.DEMON_FELL) and main.hud._note_texts.has(NamesKo.RELIC_GOT[Config.DEMON_RELIC]), "its fall and its relic are told (%s)" % ", ".join(main.hud._note_texts))
	check(main.hud.record_now().size() == 3 and main.hud.record_now()[0].begins_with(NamesKo.boss(BossSim.DEMON)), "and the fight (%s)" % main.hud.record_now())
	check(p.inventory.count_of(Config.DEMON_RELIC) == 1 and main.world_progress().boss3_defeated and not main.world_progress().boss2_defeated, "won")
	main.travel(Config.MAP_SURFACE)
	main.save_now("test")
	main.get_parent().remove_child(main)
	main.free()
	var again: Main = await _open([])
	var lies: BossFight = again.arenas[Config.MAP_DUNGEON3].boss if again.arenas.has(Config.MAP_DUNGEON3) else null
	check(again.world_progress().boss3_defeated and (lies == null or not lies.sim.alive()) and again.arenas[Config.MAP_DUNGEON].boss.sim.alive(), "opened again: it lies dead, the leader lives")
	again.travel(Config.MAP_DUNGEON3)
	check(again.boss_fight() != null and again.boss_fight().defeated(), "seen down there too")
	again.get_parent().remove_child(again)
	again.free()
