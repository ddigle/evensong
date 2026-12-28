extends "res://tests/base_test.gd"
## docs/design/combat.md "싸움의 기록": the fight with a leader keeps its time and what each player did in it, from its waking; going home forgets it;
## won, it is told in at most five lines that fit the smallest view, with the time of the last win.

const C := preload("res://tests/test_combat.gd")
const P := preload("res://tests/test_pillars.gd")
const D := FightRecord.Did

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_fight()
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
	var view: Vector2i = Vector2i(480, 270)
	var told: Dictionary[String, bool] = {}
	for class_id: String in ["paladin", "archer", "cleric", "miner", "herbalist"]:
		r.called = false
		check_eq(r.remember(true, class_id), 0, "%s: no time before the first" % class_id)
		for before: int in [0, 60 * 1199] as Array[int]:
			r.called = before > 0  # the longest of the lines
			var lines: PackedStringArray = NamesKo.fight_record(r, true, 7, class_id, before)
			var at: Rect2i = Hud.record_rect(lines, view)
			check(lines.size() == 3 and Rect2i(Vector2i.ZERO, view).encloses(at), "%s: a line of his own, all in the view (%s)" % [class_id, at])
			check(at.end.y < view.y / 2 - Config.BODY_HIT_HEIGHT_PX, "%s: over his head (%d)" % [class_id, at.end.y])
			check(lines[0].contains(NamesKo.span(before)) == (before > 0), "%s: the best time only when there is one" % class_id)
			check(lines[0].begins_with("다시 부른 ") == r.called, "%s: one called back says so" % class_id)
			told[lines[2]] = true
	check_eq(told.size(), 5, "five classes, five lines")
	r.called = false
	r.ticks = 60 * 80
	check_eq(r.remember(true, "miner"), 60 * 754, "the best time till now")
	r.ticks = 60 * 900
	check_eq([r.remember(true, "miner"), r.remember(true, "miner")], [60 * 80, 60 * 80], "a slower win leaves it")
	r.called = true
	r.ticks = 60
	check_eq(r.remember(true, "miner"), 0, "one called back has its own")
	r.called = false
	check_eq(r.remember(true, "miner"), 60 * 80, "and leaves the first's")
	check_eq(r.remember(false, "miner"), 0, "the other leader's is its own")
