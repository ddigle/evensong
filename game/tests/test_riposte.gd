extends "res://tests/base_test.gd"
## docs/design/combat.md "맞받아치기": a blow struck with the body that reaches a paladin between the press of the crushing blow and its impact does
## half, does not stop it, and it rests half as long. Nothing else that hurts, no other time, no other class, and not in a session.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const P := preload("res://tests/test_pillars.gd")
const S := preload("res://tests/test_skills_m9b.gd")

const KNIFE: int = Config.HERETIC_DAMAGE

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_window()
	_check_what_counts()
	_check_who()
	_check_pack()
	_check_charges()
	_check_leader()
	_check_down()
	_check_told()
	await _check_game()
	for n: Node in _nodes:
		n.free()
	return failures


func _paladin(d: WorldData, a: Arena, at: Vector2, on: bool = true, class_id: String = "paladin") -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.riposte_on = on
	p.action_impact.connect(func(item: StringName, _anim: int, _cell: Vector2i) -> void:
		if Skills.is_skill(item):
			Skills.land(p, item, a, [p] as Array[Player]))
	S.hold(p, Combat.class_weapon(class_id))
	_nodes.append(p)
	return p


## `p` presses the weapon skill's key and is `n` ticks into it (0: not pressed).
static func _swing(p: Player, n: int) -> void:
	if n > 0:
		S.press(p, Skills.Slot.WEAPON, S.aim_at(p, Vector2.LEFT))
		S.ticks(p, n - 1)


static func _rest(p: Player) -> int:
	return p.skills.cooldown(Skills.Slot.WEAPON)


## A knife that lands on the arena's next step.
static func _about_to_cut(a: Arena, p: Player) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-12, 0))
	h.state = HereticSim.State.ATTACK
	h.state_ticks = Config.HERETIC_TELEGRAPH_TICKS - 1
	h.attack_dir = Vector2.RIGHT
	h.has_target = true
	h.target_id = p.get_instance_id()
	return h


## Every tick from the press to the impact, none before or after.
func _check_window() -> void:
	var impact: int = Skills.impact_tick(Skills.CRUSHING_BLOW)
	var full: int = Skills.cooldown_ticks(Skills.CRUSHING_BLOW)
	check(impact < Config.HERETIC_TELEGRAPH_TICKS / 2, "shorter than half of a knife's warning: pressing as soon as it is seen is too soon (%d)" % impact)
	var met: PackedInt32Array = []
	for n: int in impact + 4:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var p: Player = _paladin(d, a, C.feet(Vector2i(10, 10)))
		_swing(p, n)
		var h: HereticSim = _about_to_cut(a, p)
		a.step([p] as Array[Player])
		var lost: int = Config.PLAYER_HP_MAX - p.vitals.hp
		if p.ripostes == 0:
			check(lost == KNIFE and p.action_anim < 0 and p.vitals.hurt_ticks > 0, "outside it the knife is a knife (tick %d: %d)" % [n, lost])
			continue
		met.append(n)
		check(lost == KNIFE * Config.RIPOSTE_TAKEN_PCT / 100 and p.vitals.hurt_ticks == 0, "half of it, no stagger (tick %d: %d)" % [n, lost])
		check(p.action_skill == Skills.CRUSHING_BLOW and _rest(p) == 0, "the blow goes on")
		for i: int in impact + 1 - n:
			S.tick(p)
		check(h.hp == h.max_hp() - Skills.num_i(Skills.CRUSHING_BLOW, "damage") and h.stunned(), "and lands on who struck")
		check(absi(_rest(p) - full * Config.RIPOSTE_REST_PCT / 100) <= 1, "it rests half as long (%d of %d)" % [_rest(p), full])
		S.ticks(p, full)
		check(_rest(p) == 0 and not p.riposted, "and is over")
		a.heretics.clear()
		_swing(p, impact + 1)
		check(absi(_rest(p) - full) <= 1, "the next one, that met nothing, rests its whole time (%d)" % _rest(p))
	check(met.size() in [impact - 1, impact] and met[0] == 1 and met[-1] == met.size(), "the window is the way to its impact: %s of %d" % [met, impact])


## Only what is struck with the body: not a shot, a fire, a pool.
func _check_what_counts() -> void:
	for how: Element.Hit in [Element.Hit.BLOW, Element.Hit.SHOT, Element.Hit.NONE] as Array[Element.Hit]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var p: Player = _paladin(d, K.kind_arena(d), C.feet(Vector2i(10, 10)))
		_swing(p, 4)
		p.take_hit(9, true, false, how)
		check_eq([Config.PLAYER_HP_MAX - p.vitals.hp, p.ripostes], [4, 1] if how == Element.Hit.BLOW else [9, 0], "how %d" % how)


## Not without the crushing blow: the basic swing, another class's weapon skill, or where the rule is off.
func _check_who() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	for row: Array in [["paladin", true, true], ["paladin", false, false], ["miner", true, false], ["archer", true, false]]:
		var class_id: String = row[0]
		var on: bool = row[1]
		var p: Player = _paladin(d, a, C.feet(Vector2i(10, 10)), on, class_id)
		_swing(p, 4)
		check(not p.action_skill.is_empty(), "%s: its weapon skill is under way" % class_id)
		p.take_hit(8, true, false, Element.Hit.BLOW)
		check_eq(p.ripostes == 1, row[2], "%s, on: %s" % [class_id, on])
	var basic: Player = _paladin(d, a, C.feet(Vector2i(10, 10)))
	basic.tick_controls(Vector2i.ZERO, S.aim_at(basic, Vector2.LEFT), true, false, true, 1.0 / 60.0, false, false, false, -1)
	check(basic.action_anim >= 0 and basic.action_skill.is_empty() and not basic.takes_on(Element.Hit.BLOW), "a basic swing meets nothing")


## Two knives in one swing: the second finds the moment after any blow, and it counts once.
func _check_pack() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _paladin(d, a, C.feet(Vector2i(10, 10)))
	_swing(p, 3)
	_about_to_cut(a, p)
	_about_to_cut(a, p)
	a.step([p] as Array[Player])
	check(Config.PLAYER_HP_MAX - p.vitals.hp == KNIFE * Config.RIPOSTE_TAKEN_PCT / 100 and p.ripostes == 1, "two at once: one half (%d HP)" % p.vitals.hp)
	p.vitals.invuln_ticks = 0
	p.take_hit(KNIFE, true, false, Element.Hit.BLOW)
	check(Config.PLAYER_HP_MAX - p.vitals.hp == 2 * (KNIFE * Config.RIPOSTE_TAKEN_PCT / 100) and p.ripostes == 1, "one more in the same swing: half as well, told once")


## A hound's leap and a flagellant's run are met too, and end there.
func _check_charges() -> void:
	for kind: StringName in [HereticSim.HOUND, HereticSim.FLAGELLANT] as Array[StringName]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), kind)
		var p: Player = _paladin(d, a, h.pos + Vector2(70, 0))
		var party: Array[Player] = [p]
		for i: int in 300:
			if h.state == HereticSim.State.ATTACK and h.state_ticks >= h.telegraph() - 1:
				break
			a.step(party)
		check(p.vitals.hp == Config.PLAYER_HP_MAX, "%s: about to run" % kind)
		for i: int in 60:
			if h.pos.distance_to(p.sim_position) < 24.0 and p.action_anim < 0 and p.ripostes == 0:
				_swing(p, 1)
			else:
				S.tick(p)
			a.step(party)
			if p.vitals.hp < Config.PLAYER_HP_MAX:
				break
		check(p.ripostes == 1 and Config.PLAYER_HP_MAX - p.vitals.hp == h.num_i("damage") / 2, "%s: met (%d HP lost of %d)" % [kind, Config.PLAYER_HP_MAX - p.vitals.hp, h.num_i("damage")])
		check(h.state != HereticSim.State.ATTACK or h.state_ticks < h.telegraph(), "%s: its run is over" % kind)


## A leader's swing and the saint's blow on the ground; not her cross, nor what falls.
func _check_leader() -> void:
	for row: Array in [["cleave", true], ["slam", true], ["cross", false], ["bolt", false], ["scatter", false], ["debris", false]]:
		var what: String = row[0]
		var d: WorldData = P.open_dungeon()
		var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
		var p: Player = _paladin(d, a, a.boss.sim.pos + Vector2(-20, 0))
		a.boss.wake([p] as Array[Player])
		a.boss.frozen = true
		a.step([p] as Array[Player])
		_swing(p, 3)
		a.boss._hurt_player(p, 20, what)
		a.boss.record.finish([p] as Array[Player], false)
		check_eq(p.ripostes == 1, row[1], what)
		check_eq(a.boss.record.of(p.get_instance_id(), FightRecord.Did.RIPOSTES), 1 if row[1] else 0, "%s: in the record of the fight" % what)
		check_eq(a.boss.record.of(p.get_instance_id(), FightRecord.Did.NEAR), 0, "%s: which is not slipping past one" % what)


## Half can still be too much.
func _check_down() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var p: Player = _paladin(d, K.kind_arena(d), C.feet(Vector2i(10, 10)))
	p.vitals.hp = 3
	_swing(p, 3)
	p.take_hit(8, true, false, Element.Hit.BLOW)
	check(p.vitals.life == Vitals.Life.DOWN and p.ripostes == 0 and not p.riposted and p.vitals.invuln_ticks == 0, "down is down")
	var q: Player = _paladin(d, K.kind_arena(d), C.feet(Vector2i(10, 10)))
	_swing(q, 3)
	q.take_hit(1, true, false, Element.Hit.BLOW)
	check_eq(Config.PLAYER_HP_MAX - q.vitals.hp, 1, "the least there is stays")


## Heard where it is seen, once a swing.
func _check_told() -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	sfx.clock_ms = 1000
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for seen: bool in [false, true] as Array[bool]:
		var map: Node2D = add_node(Node2D.new()) as Node2D
		map.visible = seen
		var p: Player = Player.new()
		p.setup(d, "paladin", C.feet(Vector2i(10, 10)))
		p.skills_on = true
		p.riposte_on = true
		map.add_child(p)
		S.hold(p, &"sword")
		_swing(p, 3)
		sfx.played.clear()
		p.take_hit(8, true, false, Element.Hit.BLOW)
		check(p.ripostes == 1 and sfx.played.has(&"shield_hit") == seen, "heard only where it is seen (%s)" % seen)


## The game played alone has it and its card tells of it; a session has neither.
func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_riposte"), "--test-no-spawns"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main._physics_process(1.0 / 60.0)
	check(main.player.riposte_on, "played alone: on")
	var card: InfoCard.Content = InfoCard.of_skill("paladin", Skills.Slot.WEAPON, null, main.player)
	check(card.says(NamesKo.RIPOSTE_HOW) and card.says(NamesKo.SKILL_COOLDOWN % "8초" + NamesKo.RIPOSTE_REST % "4초"), "the card tells of it")
	var high: int = InfoCard.height_of(card, InfoCard.rows_of(card).size())
	check(high <= InfoCard.BESIDE_MAX_H, "and fits (%d px of %d)" % [high, InfoCard.BESIDE_MAX_H])
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	main._physics_process(1.0 / 60.0)
	check(not main.player.riposte_on and not InfoCard.of_skill("paladin", Skills.Slot.WEAPON, null, main.player).says(NamesKo.RIPOSTE_HOW), "in a session: neither")
	main.net.client = null
	main.net.role = NetSession.Role.OFFLINE
