extends "res://tests/base_test.gd"
## docs/design/combat.md "싸움의 기록": the fight with a leader keeps its time and what each player did in it, from its waking; going home forgets it;
## won, it is told in three lines that fit the smallest view, with the best time of that class till then.

const C := preload("res://tests/test_combat.gd")
const P := preload("res://tests/test_pillars.gd")
const D := FightRecord.Did

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_fight()
	_check_deeds()
	_check_overkill()
	_check_elsewhere()
	_check_back_again()
	_check_guest()
	_check_forgotten()
	_check_lines()
	for n: Node in _nodes:
		n.free()
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	_nodes.append(p)
	return p


func _check_fight() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var f: BossFight = a.boss
	var miner: Player = _player(d, "miner", f.sim.pos + Vector2(-60, 0))
	var cleric: Player = _player(d, "cleric", f.sim.pos + Vector2(-70, 10))
	var party: Array[Player] = [miner, cleric]
	var m: int = miner.get_instance_id()
	var c: int = cleric.get_instance_id()
	check(f.record == null, "asleep: no record")
	miner.take_hit(5)  # before the fight: not in its record
	f.wake(party)
	f.frozen = true
	a.step(party)
	f.hit(30, m)
	f.hit(12, c)
	f.poison(4, Config.POISON_INTERVAL_TICKS + 1, c)
	for i: int in Config.POISON_INTERVAL_TICKS + 1:
		a.step(party)
	check(f.record.ticks == Config.POISON_INTERVAL_TICKS + 2, "its time in ticks (%d)" % f.record.ticks)
	check_eq(f.record.of(m, D.DAMAGE), 30, "the miner's damage is the miner's")
	check_eq([f.record.of(c, D.DAMAGE), f.record.of(c, D.POISON), f.record.of(c, D.HITS)], [16, 4, 2], "the poison is in the thrower's damage and told apart")
	check_eq([f.record.given(m), f.record.given(c)], [30, 16], "and given once")
	check(f.stun(30, m) and not f.stun(30, m), "one stun, one resisted")
	check_eq(f.record.of(m, D.STUNS), 1, "only the one that took")
	a.heal_threat(c, miner, 7, party)
	check_eq(f.record.of(c, D.HEALED), 7, "what was healed")
	for i: int in BossFight.Pillar.hits_per_state() * 3:
		f.pillars[0].refused_ticks = 0
		f.blow(0, m, BossFight.miner_blow(miner, &""))
	check_eq(f.record.of(m, D.PILLARS), 1, "a pillar brought down")
	miner.vitals.invuln_ticks = 0
	miner.vitals.hurt_ticks = 0
	var hp: int = miner.vitals.hp
	miner.skills.ward_pct = 50
	miner.skills.ward_ticks = 60
	miner.take_hit(20)
	check(miner.vitals.hp < hp, "setup: a blow landed")
	f.hit(f.sim.hp, m)
	check(not f.sim.alive() and f.record != null, "won: the record stays")
	check_eq([f.record.of(m, D.BLOWS), f.record.of(c, D.BLOWS)], [1, 0], "blows taken since it woke")
	check_eq(f.record.of(m, D.WARDED), 20 - (hp - miner.vitals.hp), "what the ward kept")
	var time: int = f.record.ticks
	for i: int in 30:
		a.step(party)
	check_eq(f.record.ticks, time, "the time stands still after its fall")


## What is counted where it happens, each by the way the game takes: a blow dashed through, one in the moment after a hit, a skill's stun, pools cleansed.
func _check_deeds() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var f: BossFight = a.boss
	var pal: Player = _player(d, "paladin", f.sim.pos + Vector2(-20, 0))
	var id: int = pal.get_instance_id()
	f.wake([pal] as Array[Player])
	f.frozen = true
	a.step([pal] as Array[Player])
	pal.vitals.dash_ticks = 5
	check(not f._hurt_player(pal, 9, "slam"), "setup: it passes through the dash")
	pal.vitals.dash_ticks = 0
	pal.vitals.invuln_ticks = 9
	check(not f._hurt_player(pal, 9, "slam"), "setup: nor does the next one hurt, just after a hit")
	pal.vitals.invuln_ticks = 0
	check(f._hurt_player(pal, 9, "slam") and pal.vitals.alive(), "setup: the third does")
	var foes: int = a.melee_skill(pal, Combat.aim_code(f.sim.pos - pal.sim_position), 3, 60.0, 180.0, 60, 0, 0, Arena.BurstKind.CRUSH, [] as Array[EditLog.WorldEdit])
	check_eq(foes, 1, "setup: the skill meets the leader alone")
	for i: int in 2:
		var pool: Arena.Fire = Arena.Fire.new()
		pool.pos = pal.sim_position + Vector2(8 * i, 0)
		pool.radius = 10.0
		a.pools.append(pool)
	check_eq(a.cleanse_pools(pal.sim_position, 20.0, id), 2, "setup: two pools gone")
	f.hit(f.sim.hp, id)
	check_eq([f.record.of(id, D.NEAR), f.record.of(id, D.BLOWS), f.record.of(id, D.STUNS), f.record.of(id, D.POOLS)], [1, 1, 1, 2],
		"one dashed through, one that landed, one stun of the skill's, two pools")


## The damage told is the HP it lost: what a last blow, or a last bite of poison, had over is not in it. (The bots' boss_damage has it.)
func _check_overkill() -> void:
	for poisoned: bool in [false, true] as Array[bool]:
		var d: WorldData = P.open_dungeon()
		var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
		var f: BossFight = a.boss
		var p: Player = _player(d, "herbalist", f.sim.pos + Vector2(-60, 0))
		var id: int = p.get_instance_id()
		f.wake([p] as Array[Player])
		f.frozen = true
		var all: int = f.sim.hp
		f.hit(all - 3, id)
		if poisoned:
			f.poison(50, Config.POISON_INTERVAL_TICKS + 1, id)
			for i: int in Config.POISON_INTERVAL_TICKS + 1:
				a.step([p] as Array[Player])
		else:
			f.hit(50, id)
		check(not f.sim.alive() and f.stat("boss_damage") == all + 47, "setup: won with 47 over (%s)" % f.stat("boss_damage"))
		check_eq([f.record.of(id, D.DAMAGE), f.record.of(id, D.POISON)], [all, 3 if poisoned else 0], "all it had, and no more (poison: %s)" % poisoned)


## Only what happens on its map is in it: one who went up the stairs meanwhile starts to count again when he is back. And the most who were there at once.
func _check_elsewhere() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var f: BossFight = a.boss
	var pal: Player = _player(d, "paladin", f.sim.pos + Vector2(-60, 0))
	var miner: Player = _player(d, "miner", f.sim.pos + Vector2(-70, 10))
	var id: int = miner.get_instance_id()
	var both: Array[Player] = [pal, miner]
	var rest: Array[Player] = [pal]
	f.wake(both)
	f.frozen = true
	for row: Array in [[true, true], [true, false], [false, true], [false, true], [true, true]]:  # is he there; is he struck after that tick
		a.step(both if row[0] else rest)
		if row[1]:
			miner.vitals = Vitals.new()
			miner.skills.ward_pct = 50
			miner.skills.ward_ticks = 60
			miner.take_hit(20)
	check_eq([miner.blows_taken, miner.ward_saved], [4, 40], "setup: four blows in all, two of them elsewhere")
	a.step([miner] as Array[Player])
	check_eq(f.record.of(id, D.BLOWS), 2, "told while they still fight, a tick later")
	miner.vitals = Vitals.new()
	miner.skills.ward_ticks = 0
	miner.take_hit(20)
	f.players_now = func() -> Array[Player]: return [miner] as Array[Player]
	f.hit(f.sim.hp, pal.get_instance_id())
	check_eq(f.record.of(id, D.BLOWS), 3, "the first, the one since he is back, and the one of the tick it fell in")
	check_eq([f.record.of(id, D.WARDED), f.record.of(pal.get_instance_id(), D.WARDED)], [0, 20], "what the oath kept from him here is the paladin's")
	check_eq(f.record.people, 2, "two at most, though he was alone at its fall")


## A guest who drops out and comes back is another node: he goes on with the numbers of his class. Another class's are its own.
func _check_back_again() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var f: BossFight = a.boss
	var pal: Player = _player(d, "paladin", f.sim.pos + Vector2(-60, 0))
	var gone: Player = Player.new()
	gone.setup(d, "archer", f.sim.pos + Vector2(-70, 0))
	f.wake([pal, gone] as Array[Player])
	f.frozen = true
	a.step([pal, gone] as Array[Player])
	f.hit(40, gone.get_instance_id())
	f.hit(7, pal.get_instance_id())
	gone.take_hit(5)
	a.step([pal, gone] as Array[Player])
	var was: int = gone.get_instance_id()
	gone.free()
	a.step([pal] as Array[Player])
	var back: Player = _player(d, "archer", f.sim.pos + Vector2(-70, 0))
	f.hit(3, back.get_instance_id())
	a.step([pal, back] as Array[Player])
	f.hit(2, back.get_instance_id())
	check_eq([f.record.of(back.get_instance_id(), D.DAMAGE), f.record.of(back.get_instance_id(), D.HITS), f.record.of(back.get_instance_id(), D.BLOWS)], [45, 3, 1],
		"what he did before and since")
	check(not f.record.by.has(was) and f.record.of(pal.get_instance_id(), D.DAMAGE) == 7, "once, and nobody else's")


## A guest's mirror of the fight keeps none: the host tells him his (tests/test_net_boss.gd).
func _check_guest() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var p: Player = _player(d, "archer", a.boss.sim.pos + Vector2(-60, 0))
	a.boss.wake([p] as Array[Player])
	var seen: Arena = Arena.new()
	seen.setup(P.open_dungeon(), 1)
	seen.boss = BossFight.mirror(seen, a.boss.site(), false)
	a.boss.hit(30, p.get_instance_id())
	check(a.boss.record != null and seen.boss.record == null, "the host's has one, the guest's none")


func _check_forgotten() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var p: Player = _player(d, "archer", a.boss.sim.pos + Vector2(-60, 0))
	a.boss.wake([p] as Array[Player])
	a.boss.hit(30, p.get_instance_id())
	a.boss.reset("test")
	check(a.boss.record == null, "it went home: nothing kept")
	a.boss.wake([p] as Array[Player])
	check(a.boss.record.ticks == 0 and a.boss.record.of(p.get_instance_id(), D.DAMAGE) == 0, "the next one starts at nothing")


func _check_lines() -> void:
	FightRecord._best.clear()
	var r: FightRecord = FightRecord.new()
	r.ticks = 60 * 754
	for what: D in D.values():
		r.add(7, what, 9999)
	var said: FightRecord = FightRecord.new()
	said.add(7, D.DAMAGE, 3)
	said.add(7, D.DEBRIS, 8)
	said.add(7, D.BLOWS, 5)
	said.add(7, D.NEAR, 7)
	check_eq(NamesKo.fight_record(said, BossSim.LEADER, 7, "miner", 0)[1], "준 피해 11 · 맞은 횟수 5 · 아슬아슬하게 비킴 7", "each number at its word, a pillar's debris in the damage")
	check_eq(Config.RECORD_MS, 12000, "twelve seconds")
	var view: Vector2i = Vector2i(480, 270)
	var told: Dictionary[String, bool] = {}
	for class_id: String in ["paladin", "archer", "cleric", "miner", "herbalist"]:
		r.called = false
		check_eq(r.remember(BossSim.SAINT, class_id), 0, "%s: no time before the first" % class_id)
		for before: int in [0, 60 * 1199] as Array[int]:
			r.called = before > 0  # the longest of the lines
			r.people = Config.MAX_PLAYERS
			var most: Rect2i = Hud.record_rect(NamesKo.fight_record(r, BossSim.SAINT, 7, class_id, before), view)
			check(Rect2i(Vector2i.ZERO, view).encloses(most), "%s: with all nine too (%s)" % [class_id, most])
			r.people = 1
			var lines: PackedStringArray = NamesKo.fight_record(r, BossSim.SAINT, 7, class_id, before)
			var at: Rect2i = Hud.record_rect(lines, view)
			check(lines.size() == 3 and Rect2i(Vector2i.ZERO, view).encloses(at), "%s: a line of his own, all in the view (%s)" % [class_id, at])
			check(at.end.y < view.y / 2 - Config.BODY_HIT_HEIGHT_PX, "%s: over his head (%d)" % [class_id, at.end.y])
			check(lines[0].contains(NamesKo.span(before)) == (before > 0), "%s: the best time only when there is one" % class_id)
			check(lines[0].begins_with("다시 부른 ") == r.called, "%s: one called back says so" % class_id)
			told[lines[2]] = true
	check_eq(told.size(), 5, "five classes, five lines")
	r.called = false
	r.ticks = 60 * 80
	check_eq(r.remember(BossSim.SAINT, "miner"), 60 * 754, "the best time till now")
	r.ticks = 60 * 900
	check_eq([r.remember(BossSim.SAINT, "miner"), r.remember(BossSim.SAINT, "miner")], [60 * 80, 60 * 80], "a slower win leaves it")
	r.called = true
	r.ticks = 60
	check_eq(r.remember(BossSim.SAINT, "miner"), 0, "one called back has its own")
	r.called = false
	check_eq(r.remember(BossSim.SAINT, "miner"), 60 * 80, "and leaves the first's")
	check_eq(r.remember(BossSim.LEADER, "miner"), 0, "the other leader's is its own")
	r.people = 3
	check_eq(r.remember(BossSim.SAINT, "miner"), 0, "so is that of three together")
	check(NamesKo.fight_record(r, BossSim.SAINT, 7, "miner", 0)[0].begins_with("3명이 함께 · "), "which says so")
