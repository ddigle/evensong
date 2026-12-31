extends "res://tests/base_test.gd"
## docs/design/combat.md §3: the choice slot (key 3). It is locked with nothing in it and in a session, one skill goes in by itself, the change
## needs the altar's light and a rested slot; the paladin's judgement and the miner's upheaval land on their tick, meet each foe once, cut off
## what it was about to do and push it. What none of it may move: the wire's enums and lists.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const P := preload("res://tests/test_pillars.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_slot()
	_check_off_the_wire()
	_check_numbers()
	_check_judgement()
	_check_upheaval()
	_check_herd()
	_check_forest()
	_check_vein()
	_check_caps()
	_check_bell()
	_check_window()
	_check_raise()
	await _check_raise_main()
	_check_stars()
	_check_no_mark()
	await _check_no_mark_main()
	_check_window_point()
	_check_rare_at_wall()
	_check_thrown()
	_check_what_is_wall()
	_check_wall_to_the_px()
	_check_bulwark()
	_check_rock_cover()
	_check_line()
	_check_line_by_wall()
	_check_line_by_corner()
	_check_spent_number()
	_check_leader()
	_check_poison_beat()
	_check_panel()
	_check_taken_key()
	_check_rounds()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2, choice: StringName = &"") -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.skills.choice = choice
	_nodes.append(p)
	return p


## Player `p` presses key 3 with the mouse at `mouse` and plays it out with arena `a` for `n` ticks more than its action needs to land.
func cast(p: Player, a: Arena, party: Array[Player], mouse: Vector2, n: int) -> void:
	var land: Callable = func(item: StringName, _anim: int, _cell: Vector2i) -> void:
		if Skills.is_skill(item):
			Skills.land(p, item, a, party)
	p.action_impact.connect(land)
	P.press(p, Skills.Slot.CHOICE, mouse)
	for i: int in Skills.impact_tick(p.skills.choice) + n:
		P.tick(p)
		a.step(party)
	p.action_impact.disconnect(land)


func _check_slot() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var p: Player = player(d, "paladin", C.feet(Vector2i(10, 10)))
	check_eq(Skills.refusal(p, Skills.Slot.CHOICE), Skills.WHY_LOCKED, "nothing in it: locked")
	p.skills.choice = Skills.JUDGEMENT
	check_eq(Skills.refusal(p, Skills.Slot.CHOICE), "", "with a skill in it: open")
	p.skills_clock_external = true
	check_eq(Skills.refusal(p, Skills.Slot.CHOICE), "", "a session's player too")
	p.skills_clock_external = false
	check_eq(Skills.choose_refusal(p, Skills.JUDGEMENT, true), "", "in the light, rested")
	check_eq(Skills.choose_refusal(p, Skills.JUDGEMENT, false), Skills.WHY_NO_LIGHT, "out of the light")
	check_eq(Skills.choose_refusal(p, Skills.UPHEAVAL, true), Skills.WHY_NO_SKILL, "another class's")
	p.skills.start_cooldown(Skills.Slot.CHOICE, 5)
	check_eq(Skills.choose_refusal(p, Skills.JUDGEMENT, true), Skills.WHY_COOLDOWN, "not while the slot cools down")
	for c: String in Config.CHOICE_SKILLS:
		for id: StringName in Skills.choices(c):
			check(Skills.built(id) and Skills.is_skill(id), "%s has its numbers" % id)


## Neither the lists whose order goes over the wire nor the kit know the choice skills. What a session does with them: tests/test_net_choice.gd.
func _check_off_the_wire() -> void:
	for id: StringName in Config.CHOICE_ROWS:
		check(not Skills.ALL.has(id) and not Config.SKILLS.has(id), "%s: not among the wire's skills" % id)
	var st: SkillState = SkillState.new()
	st.start_cooldown(Skills.Slot.CHOICE, 77)
	var sent: NetProtocol.SkillsState = NetProtocol.decode_skills(NetProtocol.encode_skills(1, st, false, true))
	check(sent.ok and sent.state.cooldown(Skills.Slot.CHOICE) == 77, "slot 3's cooldown is sent (v29)")
	var p: Player = player(C.open_world(), "paladin", C.feet(Vector2i(5, 5)), Skills.JUDGEMENT)
	p.skills_clock_external = true
	check_eq(Skills.slot_skill(p, Skills.Slot.CHOICE), Skills.JUDGEMENT, "a player in a session has his there")
	_check_held(p)


## Key 3 in a session (Skills.fill_choice): by how far the class's page is, and what the class chose in that world.
func _check_held(p: Player) -> void:
	var c: Collection = Collection.new()
	var cell: int = Config.CLASSES.find("paladin")
	for row: Array in [[0, 0, 0, &""], [2, 0, 0, &""], [2, 2, 0, &""], [3, 0, 1, Skills.BULWARK], [3, 2, 1, Skills.BULWARK], [4, 1, 1, Skills.BULWARK],
			[5, 0, 2, Skills.BULWARK], [5, 1, 2, Skills.BULWARK], [5, 2, 2, Skills.JUDGEMENT]]:
		var rows: int = row[0]
		var chose: int = row[1]
		c.put_test_page("paladin", rows)
		c.choose(cell, chose)
		Skills.fill_choice(p, c, false)
		check_eq([p.skills.door, p.skills.choice, c.chosen_at(cell)], [row[2], row[3], chose], "%d rows, chose %d: how many open, what key 3 is, the world as it was" % [rows, chose])
	Skills.fill_choice(p, Collection.new(), true)
	check_eq([p.skills.door, p.skills.choice], [-1, Skills.BULWARK], "--test-choice: every one, the first with none chosen")


## The numbers a saved world will hold (0 = none): agreed with the save format, never given to another skill.
func _check_numbers() -> void:
	var numbers: Dictionary[StringName, int] = {&"bulwark": 1, &"judgement": 2, &"spirit_herd": 1, &"star_rain": 2, &"evening_bell": 1,
		&"rose_window": 2, &"upheaval": 1, &"bright_vein": 2, &"moon_caps": 1, &"night_forest": 2}
	for c: String in Config.CHOICE_SKILLS:
		check_eq(Skills.choice_numbered(c, 0), &"", c + ": 0 is none")
		for id: StringName in Skills.choices(c):
			check_eq(Skills.num_i(id, "number"), numbers[id], "%s keeps its number" % id)
			check_eq(Skills.choice_numbered(c, numbers[id]), id, "%s is found by it" % id)


func _check_judgement() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "paladin", C.feet(Vector2i(10, 10)), Skills.JUDGEMENT)
	var ally: Player = player(d, "cleric", C.feet(Vector2i(14, 13)))
	var party: Array[Player] = [p, ally]
	var at: Vector2 = p.sim_position + Vector2(80, 0)
	var near: HereticSim = a.spawn_heretic(at + Vector2(20, 0))
	var far: HereticSim = a.spawn_heretic(at + Vector2(Skills.num_f(Skills.JUDGEMENT, "radius_px") + 6.0, 0))
	for h: HereticSim in [near, far] as Array[HereticSim]:
		h.stun_ticks = 40  # they stand till it lands
		a.add_threat(h, ally.get_instance_id(), 50)
	var was: Vector2 = near.pos
	var delay: int = Skills.num_i(Skills.JUDGEMENT, "delay_ticks")
	cast(p, a, party, at, delay - 2)  # the arena steps once on the tick it is cast
	check(near.hp == near.max_hp(), "nothing before its tick")
	near.stun_ticks = 0
	near.state = HereticSim.State.ATTACK  # about to strike
	near.state_ticks = 0
	a.step(party)
	check_eq(near.max_hp() - near.hp, Skills.class_damage(p, Skills.num_i(Skills.JUDGEMENT, "damage")), "it takes the blow on the tick it lands")
	check(near.state != HereticSim.State.ATTACK and near.stunned(), "its wind-up is cut off")
	check(near.pos.x > was.x + 8.0, "and it is thrown out from the middle (%.0f px)" % (near.pos.x - was.x))
	check(near.taunted() and near.taunt_by == p.get_instance_id(), "it goes for the paladin")
	check(far.hp == far.max_hp() and not far.taunted(), "outside the ring: nothing")
	p.gear_on = true
	p.inventory.add(&"sword_t2", 1)
	var lent: ItemStack = p.inventory.stack_at(Skills.best_slot(p.inventory, "paladin"))
	var whole: int = lent.durability
	p.action_slot = 0
	p.action_target = at + Vector2(0, 400)
	var again: Skills.Landed = Skills.land(p, Skills.JUDGEMENT, a, party)
	check(again.damage == 2 * Skills.num_i(Skills.JUDGEMENT, "damage") and again.wore and lent.durability == whole - Config.GEAR_WEAR_PER_ATTACK,
		"silver in the bag: twice the damage, and it wears")
	a.casts.list.erase(again.cast)
	check(p.skills.cooldown(Skills.Slot.CHOICE) > 20 * 60 and p.skills.resource == 0, "slot 3 cools down, no conviction for it")
	for i: int in Config.CHOICE_SHOW_TICKS + 1:
		a.step(party)
	check(a.casts.list.is_empty(), "the cast is gone after its picture")
	check_eq(a.stats.get("cast_hits", 0), 1, "one blow in all")


func _check_upheaval() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "miner", C.feet(Vector2i(10, 10)), Skills.UPHEAVAL)
	var party: Array[Player] = [p]
	var first: HereticSim = a.spawn_heretic(p.sim_position + Vector2(24, 0))
	var last: HereticSim = a.spawn_heretic(p.sim_position + Vector2(90, 0))
	var root: HereticSim = a.spawn_heretic(p.sim_position + Vector2(56, 0), HereticSim.ROOT)
	var root_at: Vector2 = root.pos
	var root_hp: int = root.hp
	var ends: Array[HereticSim] = []
	for px: float in [-1.0, 1.0] as Array[float]:  # its far end, to the px (off the others' way)
		ends.append(a.spawn_heretic(p.sim_position + Vector2(Skills.num_f(Skills.UPHEAVAL, "reach_px") + Config.CHOICE_PAST_PX + px, 0)))
	for h: HereticSim in [first, last] + ends:
		h.stun_ticks = 60
	var every: int = Skills.num_i(Skills.UPHEAVAL, "step_ticks")
	cast(p, a, party, p.sim_position + Vector2(200, 0), every + 1)
	check(first.hp < first.max_hp() and last.hp == last.max_hp(), "the near one first, the far one not yet")
	check(first.hurt_by == p.get_instance_id() and first.hurt_how == HereticSim.Struck.HAND_SKILL, "and by the pickaxe itself (HereticSim.hurt_how)")
	for i: int in every * 6:
		a.step(party)
	var dmg: int = Skills.class_damage(p, Skills.num_i(Skills.UPHEAVAL, "damage"))
	check(first.max_hp() - first.hp == dmg and last.max_hp() - last.hp == dmg, "each once, though the rocks' circles overlap")
	check_eq(last.hurt_how, HereticSim.Struck.CAST, "the far one by the rocks")
	check(ends[0].max_hp() - ends[0].hp == dmg and ends[1].hp == ends[1].max_hp(), "to its far end and no px past it")
	check(last.pos.x > p.sim_position.x + 98.0, "pushed on along the line")
	check_eq(root_hp - root.hp, mini(root.num_i("dig_damage"), root_hp), "the root is dug out")
	check_eq(root.pos, root_at, "and stays where it grew")
	check_eq(root.stun_ticks, 0, "never thrown against anything")


## The rocks stand two seconds after the last of them: what a foe or a leader shoots breaks on one that has risen, a player's arrow and his feet do not.
func _check_rock_cover() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "miner", C.feet(Vector2i(10, 10)), Skills.UPHEAVAL)
	var ps: Array[Player] = [p]
	p.action_target = p.sim_position + Vector2(96, -2)
	var c: ChoiceCasts.Cast = Skills.land(p, Skills.UPHEAVAL, a, ps).cast
	var body: Vector2 = Combat.body_point(p.sim_position)
	var ahead: Array[Vector2] = []
	for spot: Vector2 in c.spots:
		ahead.append(Combat.body_point(spot))
	while c.done < 2:
		a.casts.step(ps)
	check(a.casts.stops(ahead[1] + Vector2(0, 15), ahead[1] + Vector2(0, 13)) and not a.casts.stops(ahead[-1] + Vector2(0, 15), ahead[-1] + Vector2(0, 13)),
		"only where one has risen")
	while c.done < c.spots.size():
		a.casts.step(ps)
	var hp: int = p.vitals.hp
	check(_flies(a, ps, body + Vector2(150, 0), Vector2.LEFT) == "bulwark" and p.vitals.hp == hp and c.broken[-1].x > ahead[-1].x + 10.0, "from the front: it breaks on the last")
	check_eq(_flies(a, ps, ahead[2] + Vector2(0, -60), Vector2.DOWN), "bulwark", "across them too")
	check_eq(_flies(a, ps, ahead[2], Vector2.UP), "spent", "one let go among them flies out")
	check_eq(_flies(a, ps, body + Vector2(-90, 0), Vector2.RIGHT), "player", "nothing stands behind him")
	var walker: Player = player(d, "archer", c.spots[0] - Vector2(20, 0), &"")
	for i: int in 120:
		walker.tick_controls(Vector2i(1, 0), walker.sim_position + Vector2(40, 0), true, false, false, 1.0 / 60.0, false, false, false, -1)
	check(walker.sim_position.x > c.spots[-1].x + c.radius, "who walks goes through (%s)" % walker.sim_position)
	var foe: HereticSim = a.spawn_heretic(c.spots[-1] + Vector2(24, 0))
	foe.stun_ticks = 400
	a._let_go(p, Combat.Kind.ARROW, &"wood_bow", Combat.aim_code(Vector2.RIGHT), 3, 240.0, 60, 0)
	for i: int in 40:
		a.step(ps)
	check_eq(foe.max_hp() - foe.hp, 3, "a player's arrow flies through them")
	a.heretics.clear()
	check_eq(c.cover, 2 * 60, "two seconds")
	check(NamesKo.skill_does(Skills.UPHEAVAL).contains(NamesKo.span(c.cover) + " 막습니다"), "and the card says so: %s" % NamesKo.skill_does(Skills.UPHEAVAL))
	while c.age < c.lands_at(c.spots.size() - 1) + c.cover - 1 and a.casts.list.has(c):
		a.casts.step(ps)
	var step_: Array[Vector2] = [ahead[2] + Vector2(0, 15), ahead[2] + Vector2(0, 13)]
	check(c.cover_left() == 1 and a.casts.stops(step_[0], step_[1]), "to the last tick of two seconds")
	a.casts.step(ps)
	check(a.casts.list.has(c) and not a.casts.stops(step_[0], step_[1]), "then no more, while they sink")
	for i: int in Config.CHOICE_SINK_TICKS:
		a.casts.step(ps)
	check(a.casts.list.is_empty(), "and are gone")
	var other: Player = player(d, "paladin", C.feet(Vector2i(10, 14)), Skills.JUDGEMENT)
	other.action_target = other.sim_position + Vector2(48, 0)
	var sword: ChoiceCasts.Cast = Skills.land(other, Skills.JUDGEMENT, a, [other] as Array[Player]).cast
	var under: Vector2 = Combat.body_point(sword.spots[0])
	check(sword.done == 0 and not a.casts.stops(under + Vector2(0, sword.radius + 1.0), under), "nor does another skill's place stop anything")
	var room: WorldData = P.open_dungeon()
	var b: Arena = P.fight_on(room, P.test_room([P.SPOT] as Array[Vector2i]))
	var m: Player = player(room, "miner", Arena.spawn_feet(P.SPOT + Vector2i(-3, 4)), Skills.UPHEAVAL)
	m.action_target = m.sim_position + Vector2(40, -2)
	var rocks: ChoiceCasts.Cast = Skills.land(m, Skills.UPHEAVAL, b, [m] as Array[Player]).cast
	while rocks.done < 2:
		b.casts.step()
	var fire: BossFight.Bolt = _bolt(b, Combat.body_point(rocks.spots[0]) + Vector2(0, 30), Vector2.UP)
	for i: int in 20:
		if not fire.done:
			b.boss._step_bolt(fire, [] as Array[Player])
	check_eq(fire.stopped_by, "bulwark", "a leader's fire too")


## How a foe's bolt from `at` along `way` ends (35 ticks of it).
func _flies(a: Arena, ps: Array[Player], at: Vector2, way: Vector2) -> String:
	ps[0].vitals.invuln_ticks = 0
	var b: BossFight.Bolt = _bolt(a, at, way)
	b.left = 35
	while not b.done:
		a._step_bolt(b, ps)
	a.bolts.erase(b)
	return b.stopped_by


## The line stops at a wall, flush with it, and gives a point even with the back to one.
func _check_line() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	C.wall(d, Vector2i(14, 10))
	C.wall(d, Vector2i(14, 9))
	var from: Vector2 = C.feet(Vector2i(10, 10))
	var line: PackedVector2Array = ChoiceCasts.line(d, from, Vector2.RIGHT, 96.0, 16.0)
	check(not line.is_empty() and line[-1].x < 14 * 16 and line[-1].x > 14 * 16 - 6, "it ends at the wall (%s)" % line)
	check_eq(ChoiceCasts.line(d, from, Vector2.LEFT, 96.0, 16.0).size(), 6, "open ground: one a tile")
	check_eq(ChoiceCasts.line(d, Vector2(14 * 16 - 1, from.y), Vector2.RIGHT, 96.0, 16.0).size(), 1, "right at a wall: one")


## Close to a wall on any side of him a line reaches who stands there with him: none of its points lies in the wall.
func _check_line_by_wall() -> void:
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN] as Array[Vector2]:
		var d: WorldData = C.open_world(Vector2i(30, 30))
		var side: Vector2i = Vector2i(dir.orthogonal())
		for i: int in range(-3, 4):
			C.wall(d, Vector2i(15, 15) + Vector2i(dir) * 3 + side * i)
		var at: Vector2 = C.feet(Vector2i(15, 15))
		while Movement.can_stand(d, at + dir):
			at += dir
		for gap: int in 9:
			var feet: Vector2 = at - dir * gap
			for id: StringName in [Skills.UPHEAVAL, Skills.SPIRIT_HERD] as Array[StringName]:
				var a: Arena = K.kind_arena(d)
				var p: Player = player(d, "miner" if id == Skills.UPHEAVAL else "archer", feet, id)
				var foes: Array[HereticSim] = []
				for i: int in [-1, 1] as Array[int]:
					foes.append(a.spawn_heretic(feet + Vector2(side) * 5.0 * i))
				p.action_target = feet + dir * 80.0
				a.casts.begin(id, p, 5)
				for i: int in 90:
					a.casts.step()
				check(foes.all(func(h: HereticSim) -> bool: return h.hp < h.max_hp()), "%s, a wall %s at %d px: both" % [id, dir, gap])
			for turn: int in range(-8, 9):
				for spot: Vector2 in ChoiceCasts.line(d, feet, dir.rotated(turn * PI / 18.0), 96.0, 16.0):
					check(Combat.ground_clear(d, spot, spot), "from %s, %s turned by %d0 degrees: %s in the wall" % [feet, dir, turn, spot])


## A line past the corner of a wall loses none of its open ground: a point he does not see for the half px it was rounded by stays where it is.
func _check_line_by_corner() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	C.wall(d, Vector2i(20, 20))
	C.wall(d, Vector2i(21, 20))
	for id: StringName in [Skills.UPHEAVAL, Skills.SPIRIT_HERD] as Array[StringName]:
		var a: Arena = K.kind_arena(d)
		var p: Player = player(d, "miner" if id == Skills.UPHEAVAL else "archer", Vector2(319, 302), id)
		var past: HereticSim = a.spawn_heretic(Vector2(319, 402))
		p.action_target = Vector2(321, 406)
		var c: ChoiceCasts.Cast = a.casts.begin(id, p, 5)
		for i: int in 90:
			a.casts.step()
		check(past.hp < past.max_hp(), "%s past a corner: who stands on open ground by it is hit (%s)" % [id, c.spots])
	# drawn back a px at a time, and never behind him
	var w: WorldData = C.open_world(Vector2i(40, 40))
	for y: int in range(10, 40):
		C.wall(w, Vector2i(20, y))
	var toward: PackedVector2Array = ChoiceCasts.line(w, Vector2(290, 300), Vector2.RIGHT.rotated(0.05), 96.0, 16.0)
	check_eq(toward[-1].x, 319.0, "the last px before the wall (%s)" % toward)
	var along: PackedVector2Array = ChoiceCasts.line(w, Vector2(319.6, 200), Vector2.DOWN, 96.0, 16.0)
	check(Array(along).all(func(s: Vector2) -> bool: return s == Vector2(320, 200)), "all of it rounded into the wall: at his feet (%s)" % along)


## Stars that find nobody take their number all the same: who comes after them is who came when they were numbered first.
func _check_spent_number() -> void:
	var a: Arena = K.kind_arena(C.open_world())
	var p: Player = player(a.data, "archer", C.feet(Vector2i(10, 10)), Skills.STAR_RAIN)
	var was: int = a.next_id
	check(a.casts.begin(Skills.STAR_RAIN, p, 1) == null and a.casts.list.is_empty(), "nobody marked: no cast")
	check_eq(a.next_id, was + 1, "its number is gone")


## A leader takes each cast once, is neither pushed nor stunned, looks to the paladin; a pillar takes one blow of the miner's rocks.
func _check_leader() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var m: Player = player(d, "miner", Arena.spawn_feet(P.SPOT + Vector2i(-3, 0)), Skills.UPHEAVAL)
	var pal: Player = player(d, "paladin", a.boss.sim.pos + Vector2(-80, 0), Skills.JUDGEMENT)
	var party: Array[Player] = [m, pal]
	a.boss.wake(party)
	a.boss.frozen = true
	var herb: Player = player(d, "herbalist", a.boss.sim.pos + Vector2(-60, 40), Skills.NIGHT_FOREST)
	cast(herb, a, party, a.boss.sim.pos, Skills.num_i(Skills.NIGHT_FOREST, "delay_ticks") + 2)
	# cast() goes on for two ticks after the blow's own
	check(a.boss.sim.slow_pct == 35 and absi(a.boss.sim.slow_ticks - 120) <= 3,
		"the forest slows a leader by his own rule (%d%% for %d ticks)" % [a.boss.sim.slow_pct, a.boss.sim.slow_ticks])
	herb.skills.cooldowns.fill(0)
	herb.skills.choice = Skills.MOON_CAPS
	cast(herb, a, party, a.boss.sim.pos, Skills.num_i(Skills.MOON_CAPS, "delay_ticks") + 2)
	check(a.boss.sim.poison_ticks > Skills.num_i(Skills.MOON_CAPS, "poison_ticks"), "a leader is poisoned for longer (%d)" % a.boss.sim.poison_ticks)
	cast(m, a, party, a.boss.pillars[0].centre(), 40)
	check_eq(a.boss.pillars[0].hits, 1, "one blow on the pillar")
	var hp: int = a.boss.sim.hp
	var at: Vector2 = a.boss.sim.pos
	cast(pal, a, party, at, Skills.num_i(Skills.JUDGEMENT, "delay_ticks") + 2)
	check(a.boss.sim.hp < hp and a.boss.sim.taunt_by == pal.get_instance_id(), "the sword hits the leader and turns it")
	check(a.boss.sim.pos == at and a.boss.sim.stun_ticks == 0 and a.boss.sim.stun_immune == 0, "it stands, and the crushing blow's stun is still to be had")
	var arch: Player = player(d, "archer", at + Vector2(-90, 0), Skills.STAR_RAIN)
	a.boss.hit(1, arch.get_instance_id())
	hp = a.boss.sim.hp
	var star: Skills.Landed = Skills.land(arch, Skills.STAR_RAIN, a, party)
	check(star.cast != null and star.cast.marks.size() == 1, "a leader he hit has his star")
	for i: int in Skills.num_i(Skills.STAR_RAIN, "delay_ticks") + 1:
		a.casts.step(party)
	check_eq(hp - a.boss.sim.hp, star.damage, "and it falls on him")
	var wall: Player = player(d, "paladin", at + Vector2(-90, 0), Skills.BULWARK)
	Skills.land(wall, Skills.BULWARK, a, [wall] as Array[Player])
	var fire: BossFight.Bolt = _bolt(a, Combat.body_point(wall.sim_position) + Vector2(80, 0), Vector2.LEFT)
	a.bolts.clear()
	a.boss.bolts = [fire] as Array[BossFight.Bolt]
	for i: int in 40:
		a.boss._step_bolts([wall] as Array[Player])
	check_eq(fire.stopped_by, "bulwark", "a leader's fire breaks on the bulwark")
	a.boss.bolts.clear()
	for row: Array in [["paladin", Skills.BULWARK, 1], ["cleric", Skills.EVENING_BELL, 3], ["cleric", Skills.ROSE_WINDOW, 1], ["miner", Skills.BRIGHT_VEIN, 1]]:
		var class_id: String = row[0]
		var id: StringName = row[1]
		var blows: int = row[2]
		var who: Player = player(d, class_id, at + Vector2(-30, 0), id)
		who.action_target = at
		who.skills.resource = 0
		hp = a.boss.sim.hp
		a.casts.clear()
		var cast_now: Skills.Landed = Skills.land(who, id, a, party)
		for i: int in cast_now.cast.lands_at(blows - 1) + 2:
			a.casts.step(party)
		check_eq(hp - a.boss.sim.hp, blows * cast_now.damage, "%s: %d on a leader" % [id, blows])
		check(a.boss.sim.stun_ticks == 0 and a.boss.sim.stun_immune == 0 and a.boss.sim.pos == at, "%s: he does not falter" % id)
		check(CastScenes.met_at(cast_now.cast, a).has(at), "%s: what is drawn round those it met is drawn round him" % id)
		check_eq(who.skills.resource, Skills.num_i(id, "endurance"), "%s: and what he gives" % id)


## The moon caps' card says how often the poison bites, to the tenth of a second (names_ko rounds other times up).
func _check_poison_beat() -> void:
	var beat: String = "%.1f초마다" % (float(Config.POISON_INTERVAL_TICKS) / Config.NET_TICK_RATE)
	check(NamesKo.skill_does(Skills.MOON_CAPS).contains(beat), "the caps' card: %s" % NamesKo.skill_does(Skills.MOON_CAPS))


## A key the panel took (Player.take_presses) does nothing and is not refused aloud; one it did not take is.
func _check_taken_key() -> void:
	var p: Player = player(C.open_world(), "paladin", C.feet(Vector2i(5, 5)), Skills.JUDGEMENT)
	var said: Array[String] = []
	p.skill_refused.connect(func(_slot: int, _id: StringName, why: String) -> void: said.append(why))
	p.ui_locked = true
	p.take_presses()
	P.press(p, Skills.Slot.CHOICE, p.sim_position + Vector2(40, 0))
	check(said.is_empty(), "key 3 on the panel: no refusal (%s)" % [said])
	P.press(p, Skills.Slot.CHOICE, p.sim_position + Vector2(40, 0))
	check_eq(said, [Skills.WHY_PANEL] as Array[String], "a key no window took: refused as before")


## The flag, the panel under the collection's and over the skill row, what key 3 and the words of a skill are.
func _check_panel() -> void:
	var on: CliOptions = CliOptions.parse(PackedStringArray(["--test-choice=dark"]))
	check(on.errors.is_empty() and on.test_choice and on.test_choice_dark, "--test-choice=dark")
	check(not CliOptions.parse(PackedStringArray(["--test-choice=light"])).errors.is_empty(), "and nothing else after it")
	var view: Vector2i = Vector2i(480, 270)
	var r: Rect2i = ChoicePanel.rect_for(view)
	check(not r.intersects(CollectionPanel.panel_rect_for(view)) and r.end.y < Hud.skill_bar_rect(Config.HOTBAR_SLOTS, view).position.y,
		"the panel lies between the collection's and the skill row (%s)" % r)
	check(not NamesKo.choice_head().contains("{") and r.position.y + ChoicePanel.PAD - 1 + UiText.LINE <= ChoicePanel.row_rect(0, view).position.y + 1
		and UiText.width(NamesKo.choice_head()) + 2 * ChoicePanel.PAD <= r.size.x, "over the rows what they are: %s" % NamesKo.choice_head())
	for id: String in Config.CLASSES:
		check_eq(Skills.choices(id).size(), ChoicePanel.ROWS, "%s: one of two" % id)
	var p: Player = player(C.open_world(), "paladin", C.feet(Vector2i(5, 5)), Skills.JUDGEMENT)
	var panel: ChoicePanel = ChoicePanel.new()
	_nodes.append(panel)
	panel.open_for(p)
	panel.ids = [Skills.JUDGEMENT, &""] as Array[StringName]
	check_eq(panel.next(), Skills.JUDGEMENT, "one skill: key 3 changes nothing")
	panel.ids = [Skills.JUDGEMENT, Skills.UPHEAVAL] as Array[StringName]
	check_eq(panel.next(), Skills.UPHEAVAL, "two: the other")
	check_eq([panel.says(0), panel.says(1)], ["3 키에 있음", NamesKo.CHOICE_ROW_OPEN], "each says how it stands")
	panel.in_light = func() -> bool: return true
	check_eq([panel.says(0), panel.says(1)], ["3 키에 있음", "3 키 눌러 바꾸기"], "in the altar's light the other says with what")
	Pad.on = true
	check_eq(panel.says(1), NamesKo.CHOICE_ROW_NOW_PAD, "with the controller in hand: with A, for LB turns the hotbar in a window")
	Pad.on = false
	panel.in_light = Callable()
	for id: StringName in Config.CHOICE_ROWS:
		for says: String in [NamesKo.CHOICE_ROW_OPEN, NamesKo.CHOICE_ROW_NOW.format({"three": "3"}), NamesKo.CHOICE_ROW_NOW_PAD, NamesKo.CHOICE_ROW_WAITS.format({"n": 5}), panel.says(0)]:
			check(22 + UiText.width(NamesKo.skill(id)) + 8 + UiText.width(says) + 4 <= ChoicePanel.row_rect(0, view).size.x, "%s: '%s' has room behind its name" % [id, says])
		var c: InfoCard.Content = InfoCard.of_choice(id, p)
		check(c.picture != null and NamesKo.CHOICE_SKILLS.has(id) and not str(c.blocks).contains("{"), "%s: a name, a picture, every number" % id)
		check(str(c.blocks).contains("피해 %d" % Skills.num_i(id, "damage")), "%s: its damage is told" % id)
		var tall: int = InfoCard.height_of(c, InfoCard.rows_of(c).size()) + UiText.LINE
		check(tall <= InfoCard.BESIDE_MAX_H, "%s: with a refusal's line its card is %d px" % [id, tall])
	check_eq(InfoCard.of_skill("paladin", Skills.Slot.CHOICE, null, p).title, "심판의 검", "slot 3's card is the skill's")


## docs/design/combat.md §3.
const RESTS_SEC: Dictionary[StringName, int] = {&"judgement": 25, &"upheaval": 25, &"spirit_herd": 20, &"night_forest": 25, &"bulwark": 25, &"star_rain": 20,
	&"evening_bell": 25, &"rose_window": 25, &"bright_vein": 25, &"moon_caps": 30}


## Every skill rests its row's time from the moment it is let go, and one that comes down on a circle meets feet a px inside it, not a px outside.
func _check_rounds() -> void:
	for class_id: String in Config.CHOICE_SKILLS:
		for id: StringName in Skills.choices(class_id):
			var d: WorldData = C.open_world(Vector2i(40, 20))
			var a: Arena = K.kind_arena(d)
			var p: Player = player(d, class_id, C.feet(Vector2i(10, 10)), id)
			var ps: Array[Player] = [p]
			var at: Vector2 = p.sim_position + (Vector2(60, 0) if Skills.at_point(id) else Vector2.ZERO)
			var wide: float = Skills.num_f(id, "radius_px")
			var inside: HereticSim = a.spawn_heretic(at + Vector2(0, wide - 1.0))
			var outside: HereticSim = a.spawn_heretic(at + Vector2(0, -wide - 1.0))
			for h: HereticSim in [inside, outside] as Array[HereticSim]:
				h.stun_ticks = 600
				if id == Skills.STAR_RAIN:
					a.casts.note(p.get_instance_id(), h)
			cast(p, a, ps, at, 0)
			check_eq(p.skills.cooldown(Skills.Slot.CHOICE), RESTS_SEC[id] * 60, "%s: slot 3 rests the design's time from the moment it is let go" % id)
			if Skills.num_f(id, "reach_px") > 0.0 or id == Skills.STAR_RAIN:
				continue  # a line, a foe wherever it stands: _check_herd, _check_upheaval, _check_stars
			for i: int in Skills.num_i(id, "delay_ticks") + 2:
				a.step(ps)
			check(a.casts.list[0].met.has(inside.get_instance_id()) and not a.casts.list[0].met.has(outside.get_instance_id()),
				"%s: feet a px inside its circle, not a px outside" % id)


## The archer's herd: everyone within its width out to its reach once, in the order it passes them, each thrown to its own side of the line.
func _check_herd() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "archer", C.feet(Vector2i(10, 10)), Skills.SPIRIT_HERD)
	var ps: Array[Player] = [p]
	var half: float = Skills.num_f(Skills.SPIRIT_HERD, "radius_px")
	var reach: float = Skills.num_f(Skills.SPIRIT_HERD, "reach_px")
	var foes: Array[HereticSim] = []
	for off: Vector2 in [Vector2(30, -12), Vector2(110, 12), Vector2(70, half + 1.0), Vector2(reach + Config.CHOICE_PAST_PX + 1.0, 0),
			Vector2(64, half - 1.0), Vector2(reach + Config.CHOICE_PAST_PX - 1.0, 0)] as Array[Vector2]:
		var h: HereticSim = a.spawn_heretic(p.sim_position + off)
		h.stun_ticks = 200
		foes.append(h)
	var was: Array[Vector2] = [foes[0].pos, foes[1].pos]
	var first: int = -1
	var second: int = -1
	cast(p, a, ps, (p.sim_position + Combat.body_point(p.sim_position)) / 2.0 + Vector2(100, 0), 0)  # level
	for t: int in 60:
		if first < 0 and foes[0].hp < foes[0].max_hp():
			first = t
		if second < 0 and foes[1].hp < foes[1].max_hp():
			second = t
		a.step(ps)
	var dmg: int = Skills.class_damage(p, Skills.num_i(Skills.SPIRIT_HERD, "damage"))
	check_eq(foes.map(func(h: HereticSim) -> int: return h.max_hp() - h.hp), [dmg, dmg, 0, 0, dmg, dmg], "whoever is in its way, to the px beside it and past its end")
	check_eq(p.skills.cooldown(Skills.Slot.CHOICE), Skills.num_i(Skills.SPIRIT_HERD, "cooldown"), "slot 3 rests from the moment it is let go")
	check(first >= 0 and second > first + 10, "the near one before the far one (%d, %d)" % [first, second])
	var near: Vector2 = foes[0].pos - was[0]
	var far: Vector2 = foes[1].pos - was[1]
	check(near.y < -12.0 and far.y > 12.0 and absf(near.x) < 6.0 and absf(far.x) < 6.0, "they part to both sides: %s, %s" % [near, far])


## The herbalist's forest: whoever it met is cut off and walks slowly after it; a leader slower too, by his own shorter rule; an ally not at all.
func _check_forest() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "herbalist", C.feet(Vector2i(10, 10)), Skills.NIGHT_FOREST)
	var ally: Player = player(d, "paladin", p.sim_position + Vector2(84, 0))
	var ps: Array[Player] = [p, ally]
	var at: Vector2 = p.sim_position + Vector2(80, 0)
	var h: HereticSim = a.spawn_heretic(at + Vector2(12, 0))
	var out: HereticSim = a.spawn_heretic(at + Vector2(Skills.num_f(Skills.NIGHT_FOREST, "radius_px") + 1.0, 0))
	var edge: HereticSim = a.spawn_heretic(at - Vector2(Skills.num_f(Skills.NIGHT_FOREST, "radius_px") - 1.0, 0))
	edge.stun_ticks = 200
	h.stun_ticks = 40
	out.stun_ticks = 200
	cast(p, a, ps, at, Skills.num_i(Skills.NIGHT_FOREST, "delay_ticks") - 2)
	check(h.hp == h.max_hp() and not h.slowed(), "nothing while its ring closes")
	check(p.skills.cooldown(Skills.Slot.CHOICE) > Skills.num_i(Skills.NIGHT_FOREST, "cooldown") - 60, "slot 3 cools down")
	h.stun_ticks = 0
	h.state = HereticSim.State.ATTACK
	h.state_ticks = 0
	var free: float = Arena.heretic_speed(h)
	a.step(ps)
	check(h.max_hp() - h.hp == Skills.class_damage(p, Skills.num_i(Skills.NIGHT_FOREST, "damage")) and h.state != HereticSim.State.ATTACK, "then the blow, its wind-up cut off")
	check(h.slowed() and h.slow_pct == 70 and is_equal_approx(Arena.heretic_speed(h), free * 0.3), "and roots on it (%.1f of %.1f px a second)" % [Arena.heretic_speed(h), free])
	check(out.hp == out.max_hp() and not out.slowed() and edge.slowed(), "a px outside the ring: nothing, a px inside: roots")
	check_eq(ally.vitals.hp, Config.PLAYER_HP_MAX, "an ally in it: nothing")
	for i: int in Skills.num_i(Skills.NIGHT_FOREST, "slow_ticks") + 1:
		a.step([] as Array[Player])
	check(not h.slowed(), "the roots let go")


## The miner's vein: around him, everyone once, and each heretic fills his endurance, up to the row's most; a creature does not.
func _check_vein() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	a.herd = Creatures.new()
	a.herd.setup(d, 1)
	var p: Player = player(d, "miner", C.feet(Vector2i(20, 10)), Skills.BRIGHT_VEIN)
	var ps: Array[Player] = [p]
	var foes: Array[HereticSim] = []
	for i: int in 3:
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2.RIGHT.rotated(i * TAU / 3.0) * 40.0)
		h.stun_ticks = 100
		foes.append(h)
	var deer: CreatureSim = a.herd.spawn(&"deer", p.sim_position + Vector2(-30, 0))
	deer.stun_ticks = 100
	var out: HereticSim = a.spawn_heretic(p.sim_position + Vector2(Skills.num_f(Skills.BRIGHT_VEIN, "radius_px") + 20.0, 0))
	out.stun_ticks = 100
	cast(p, a, ps, p.sim_position + Vector2(200, 0), Skills.num_i(Skills.BRIGHT_VEIN, "delay_ticks") + 2)
	var dmg: int = Skills.class_damage(p, Skills.num_i(Skills.BRIGHT_VEIN, "damage"))
	check(foes.all(func(h: HereticSim) -> bool: return h.max_hp() - h.hp == dmg) and out.hp == out.max_hp(), "all three around him, none outside")
	check(deer.hp < deer.hp_max(), "a deer too")
	check_eq(p.skills.resource, 3 * Skills.num_i(Skills.BRIGHT_VEIN, "endurance"), "endurance for the three heretics, not for the deer")
	for i: int in 6:
		a.spawn_heretic(p.sim_position + Vector2(0, 30)).stun_ticks = 100
	p.skills.resource = 0
	p.skills.cooldowns.fill(0)
	cast(p, a, ps, p.sim_position, Skills.num_i(Skills.BRIGHT_VEIN, "delay_ticks") + 2)
	check_eq(p.skills.resource, Skills.num_i(Skills.BRIGHT_VEIN, "endurance_max"), "never more than the most")
	p.skills.resource = 0
	p.skills.cooldowns.fill(0)
	Skills.land(p, Skills.BRIGHT_VEIN, a, ps)
	p.vitals.life = Vitals.Life.DOWN
	for i: int in Skills.num_i(Skills.BRIGHT_VEIN, "delay_ticks") + 2:
		a.casts.step(ps)
	check_eq(p.skills.resource, 0, "none for a miner who is down by then")


## The herbalist's moon caps: the bottle's poison without a bottle, on foes only; a priest at his prayer stops.
func _check_caps() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "herbalist", C.feet(Vector2i(10, 10)), Skills.MOON_CAPS)
	p.gear_on = true
	p.inventory.add(&"sickle_t2", 1)
	var ally: Player = player(d, "paladin", p.sim_position + Vector2(84, 0))
	var ps: Array[Player] = [p, ally]
	var at: Vector2 = p.sim_position + Vector2(80, 0)
	var h: HereticSim = a.spawn_heretic(at + Vector2(12, 0))
	var priest: HereticSim = a.spawn_heretic(at + Vector2(-12, 8), HereticSim.PRIEST)
	h.stun_ticks = 100
	priest.stun_ticks = 100
	var whole: int = p.inventory.stack_at(Skills.best_slot(p.inventory, "herbalist")).durability
	cast(p, a, ps, at, Skills.num_i(Skills.MOON_CAPS, "delay_ticks") - 2)
	check(h.poison_ticks == 0, "nothing before they open")
	h.stun_ticks = 0
	priest.stun_ticks = 0
	priest.state = HereticSim.State.ATTACK
	priest.state_ticks = 0
	a.step(ps)
	check_eq([h.poison_damage, h.poison_ticks >= Skills.num_i(Skills.MOON_CAPS, "poison_ticks") - 1], [Skills.num_i(Skills.MOON_CAPS, "damage"), true],
		"the bottle's poison: silver adds nothing to it")
	check(h.hp == h.max_hp() and not h.stunned(), "no blow of its own")
	p.skills.zeal_ticks = 600
	p.skills.zeal_pct = 25
	check(p.skills.zealous() and Skills.land(p, Skills.MOON_CAPS, a, ps).damage == Skills.num_i(Skills.MOON_CAPS, "damage"), "nor does zeal, as to a bottle's")
	check(priest.stunned() and priest.state != HereticSim.State.ATTACK, "the priest's prayer is cut off")
	check(ally.vitals.hp == Config.PLAYER_HP_MAX and ally.vitals.poison_ticks == 0, "an ally in it: nothing")
	check_eq(p.inventory.stack_at(Skills.best_slot(p.inventory, "herbalist")).durability, whole, "and the sickle does not wear")


## The cleric's bell: three tolls a second apart, each on everyone near; the pools in it are gone at the first.
func _check_bell() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "cleric", C.feet(Vector2i(20, 10)), Skills.EVENING_BELL)
	var ps: Array[Player] = [p]
	p.skills.resource = 0
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(40, 0))
	h.stun_ticks = 400
	var was: float = h.pos.x
	var near: Vector2 = p.sim_position + Vector2(-50, 0)
	check(a.add_pool(near, 20.0, 600, 30, 1) and a.add_pool(p.sim_position + Vector2(150, 0), 20.0, 600, 30, 1), "setup: two pools")
	var one: int = Skills.class_damage(p, Skills.num_i(Skills.EVENING_BELL, "damage"))
	var every: int = Skills.num_i(Skills.EVENING_BELL, "step_ticks")
	cast(p, a, ps, p.sim_position, Skills.num_i(Skills.EVENING_BELL, "delay_ticks") + 1)
	check_eq([h.max_hp() - h.hp, a.pools.size()], [one, 1], "the first toll: one blow, and the pool in it is gone, not the far one")
	p.sim_position += Vector2(0, 100)
	for i: int in 2:
		for t: int in every:
			a.step(ps)
		check_eq(h.max_hp() - h.hp, one * (i + 2), "toll %d: again, where it was rung" % (i + 2))
	for t: int in every:
		a.step(ps)
	check_eq(h.max_hp() - h.hp, one * 3, "and no fourth")
	check(h.pos.x - was > 16.0, "pushed at each (%.0f px)" % (h.pos.x - was))
	a._lay_fire(p.sim_position + Vector2(60, 0), 5)
	a._lay_fire(p.sim_position + Vector2(150, 0), 5)
	p.skills.cooldowns.fill(0)
	cast(p, a, ps, p.sim_position, Skills.num_i(Skills.EVENING_BELL, "delay_ticks") + 1)
	check(a.fires.size() == 1 and a.fires[0].pos.x > p.sim_position.x + 100.0, "the fire near it is out, not the far one (%s)" % [a.fires.map(func(f: Arena.Fire) -> Vector2: return f.pos - p.sim_position)])


## The cleric's window: heals who stands in its light for its time without giving faith, then strikes the foes in it.
func _check_window() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "cleric", C.feet(Vector2i(10, 10)), Skills.ROSE_WINDOW)
	var at: Vector2 = p.sim_position + Vector2(90, 0)
	var hurt: Player = player(d, "miner", at + Vector2(0, 10))
	var away: Player = player(d, "archer", at + Vector2(0, Skills.num_f(Skills.ROSE_WINDOW, "radius_px") + 8.0))
	var down: Player = player(d, "herbalist", at)
	var ps: Array[Player] = [p, hurt, away, down]
	for who: Player in [hurt, away] as Array[Player]:
		who.vitals.hp = 40
	down.vitals.life = Vitals.Life.DOWN
	down.vitals.hp = 0
	p.skills.resource = 0
	var h: HereticSim = a.spawn_heretic(at + Vector2(20, 0))
	h.stun_ticks = 400
	var lasts: int = Skills.num_i(Skills.ROSE_WINDOW, "delay_ticks")
	cast(p, a, ps, at, lasts - 2)
	check(h.hp == h.max_hp() and hurt.vitals.hp > 40 and down.vitals.life == Vitals.Life.DOWN, "it heals while it stands, and strikes nobody and gets nobody up yet")
	a.step(ps)
	a.step(ps)
	var pulses: int = lasts / Skills.num_i(Skills.ROSE_WINDOW, "heal_every")
	check_eq([hurt.vitals.hp - 40, away.vitals.hp - 40, p.skills.resource], [pulses * Skills.num_i(Skills.ROSE_WINDOW, "heal_hp"), 0, 0],
		"the one in it, not the one beside it, and no faith for it")
	check(down.vitals.alive() and down.vitals.hp == Config.REVIVE_HP and a.stat("cast_raised") == 1, "as it ends the one that was down in it is up, as from F")
	check(h.max_hp() - h.hp == Skills.class_damage(p, Skills.num_i(Skills.ROSE_WINDOW, "damage")) and h.stunned(), "then the blow")
	var healed: int = hurt.vitals.hp
	for i: int in 60:
		a.step(ps)
	check_eq(hurt.vitals.hp, healed, "and the light is out")


## The archer's stars: one for each foe he hit himself lately, near enough and in sight, and it follows; with none, nothing is spent.
func _check_stars() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "archer", C.feet(Vector2i(20, 10)), Skills.STAR_RAIN)
	var mate: Player = player(d, "miner", p.sim_position)
	var ps: Array[Player] = [p, mate]
	a.herd = Creatures.new()
	a.herd.setup(d, 1, false)
	var none: Skills.Landed = Skills.land(p, Skills.STAR_RAIN, a, ps)
	check(none.why == Skills.WHY_NO_MARK and p.skills.cooldown(Skills.Slot.CHOICE) == 0 and a.casts.list.is_empty(), "nobody hit: nothing spent")
	var most: int = Skills.num_i(Skills.STAR_RAIN, "most")
	var far: float = Skills.num_f(Skills.STAR_RAIN, "range_px")
	var stale: HereticSim = a.spawn_heretic(p.sim_position + Vector2(0, 40))
	stale.stun_ticks = 2000
	a.hit_heretic(stale, 1, p.get_instance_id())
	for i: int in Skills.num_i(Skills.STAR_RAIN, "marks_ticks") + 1:
		a.step([] as Array[Player])
	check_eq(Skills.land(p, Skills.STAR_RAIN, a, ps).why, Skills.WHY_NO_MARK, "nor for one hit too long ago")
	var foes: Array[HereticSim] = []
	for i: int in most + 1:
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(40 + 12 * i, 0))
		h.stun_ticks = 400
		a.hit_heretic(h, 1, p.get_instance_id())
		a.step([] as Array[Player])  # the first is the oldest of them
		foes.append(h)
	var others: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-40, 0))
	others.stun_ticks = 400
	a.hit_heretic(others, 1, mate.get_instance_id())
	var off: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-far - 20.0, 0))
	off.stun_ticks = 400
	a.hit_heretic(off, 1, p.get_instance_id())
	var hp: Array[int] = []
	for h: HereticSim in foes:
		hp.append(h.hp)
	var landed: Skills.Landed = Skills.land(p, Skills.STAR_RAIN, a, ps)
	check(landed.cast != null and landed.cast.marks.size() == most, "six stars at most")
	foes[most].pos += Vector2(0, 50)  # the latest hit, the first star: it runs
	a.step([] as Array[Player])
	check(landed.cast.marks[0] == foes[most].get_instance_id() and landed.cast.spots[0].distance_to(foes[most].pos) < 1.0, "its star goes with it")
	for i: int in landed.cast.lands_at(most):
		a.step([] as Array[Player])
	var dmg: int = Skills.class_damage(p, Skills.num_i(Skills.STAR_RAIN, "damage"))
	var took: Array[int] = []
	for i: int in most + 1:
		took.append(hp[i] - foes[i].hp)
	check_eq(took[0], 0, "the one hit longest ago is left out")
	check(took.slice(1).all(func(n: int) -> bool: return n == dmg), "one star for each of the others, the runner too: %s" % [took])
	var deer: CreatureSim = a.herd.spawn(&"deer", p.sim_position + Vector2(-30, 10))
	deer.hp = 30
	p.skills.cooldowns.fill(0)
	a.hit_creature(deer, 1, p.get_instance_id())
	var second: Skills.Landed = Skills.land(p, Skills.STAR_RAIN, a, ps)
	for i: int in Skills.num_i(Skills.STAR_RAIN, "delay_ticks") + 1:
		a.casts.step(ps)
	check(second.cast.marks.has(deer.get_instance_id()) and deer.hp == 29 - second.damage, "a beast he hit has one too (%d)" % deer.hp)
	check(foes[1].stunned() and deer.stunned(), "a star makes who it hits flinch")
	var behind: HereticSim = a.spawn_heretic(p.sim_position + Vector2(0, -48))
	for x: int in range(-2, 3):
		C.wall(d, Vector2i(20 + x, 8))
	p.skills.cooldowns.fill(0)
	a.casts._hit.clear()  # whom the stars struck he hit himself
	a.hit_heretic(behind, 1, p.get_instance_id())
	check(not a.casts.marked(p) and Skills.land(p, Skills.STAR_RAIN, a, ps).why == Skills.WHY_NO_MARK, "nor for one behind a wall")
	check(stale.hp == stale.max_hp() - 1 and others.hp == others.max_hp() - 1 and off.hp == off.max_hp() - 1,
		"none for one hit too long ago, by another, or too far off")


## Key 3 with nobody for a star: no bow drawn, and the HUD says why. A rare one a snare could take is left alive by both of the archer's.
func _check_no_mark() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	a.herd = Creatures.new()
	a.herd.setup(d, 1, false)
	var p: Player = player(d, "archer", C.feet(Vector2i(10, 10)), Skills.STAR_RAIN)
	p.mark_provider = a.casts.marked.bind(p)
	var hud: Hud = Hud.new()
	_nodes.append(hud)
	hud.bind(p.inventory)
	hud.bind_player(p)
	P.press(p, Skills.Slot.CHOICE, p.sim_position + Vector2(60, 0))
	check(p.action_anim < 0 and hud._skill_text == "먼저 적을 맞히세요" and hud._skill_text_refused, "nobody hit: he does not draw, and is told (%s)" % hud._skill_text)
	for id: StringName in [Skills.STAR_RAIN, Skills.SPIRIT_HERD] as Array[StringName]:
		var rare: CreatureSim = a.herd.spawn(&"lamp_fox", p.sim_position + Vector2(50, 0))
		rare.hp = 5
		check(rare.can_be_taken(), "setup: weak enough for the snare")
		a.casts.note(p.get_instance_id(), rare)
		p.skills.choice = id
		p.skills.cooldowns.fill(0)
		P.press(p, Skills.Slot.CHOICE, rare.pos)
		check(p.action_anim >= 0, "%s: now he draws" % id)
		p.action_target = rare.pos
		var landed: Skills.Landed = Skills.land(p, id, a, [p] as Array[Player])
		for i: int in 60:
			a.casts.step([p] as Array[Player])
		check(landed.cast.met.has(rare.get_instance_id()) and rare.hp == 1, "%s: it is hit and lives (%d)" % [id, rare.hp])
		a.logging = true
		a.hits.clear()
		rare.flash_ticks = 0
		p.action_target = rare.pos
		a.casts.note(p.get_instance_id(), rare)
		landed = Skills.land(p, id, a, [p] as Array[Player])
		for i: int in 60:
			a.casts.step([p] as Array[Player])
		check(landed.cast.met.has(rare.get_instance_id()) and rare.flash_ticks > 0 and a.hits.is_empty(), "%s: once more: it starts, and no blow of nothing is told" % id)
		a.herd.list.clear()
		p.action_anim = -1


## The herd throws a rare one it left alive against a wall: that does not kill it either.
func _check_rare_at_wall() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for x: int in range(8, 20):
		C.wall(d, Vector2i(x, 11))
	var a: Arena = K.kind_arena(d)
	a.herd = Creatures.new()
	a.herd.setup(d, 1, false)
	var p: Player = player(d, "archer", C.feet(Vector2i(10, 10)), Skills.SPIRIT_HERD)
	var rare: CreatureSim = a.herd.spawn(&"lamp_fox", p.sim_position + Vector2(50, 2))
	rare.hp = 5
	p.action_target = p.sim_position + Vector2(80, 0)
	Skills.land(p, Skills.SPIRIT_HERD, a, [p] as Array[Player])
	for i: int in 60:
		a.casts.step([p] as Array[Player])
	check(a.stat("walled") == 1 and rare.alive() and rare.hp == 1, "thrown at the wall, alive (%d, %d)" % [a.stat("walled"), rare.hp])
	a.logging = true
	a.hits.clear()
	a.shove_creature(rare, Vector2.DOWN, 24.0, 10, p.get_instance_id())
	check(a.stat("walled") == 2 and a.hits.is_empty() and rare.hp == 1, "thrown again: nothing left to take, and no blow of nothing told")
	var deer: CreatureSim = a.herd.spawn(&"deer", rare.pos)
	a.shove_creature(deer, Vector2.DOWN, 24.0, 10, p.get_instance_id())
	check_eq(deer.stun_ticks, Config.WALL_HIT_STUN_TICKS, "a beast reels")
	rare.stun_ticks = 0
	a.shove_creature(rare, Vector2.DOWN, 24.0, 10, p.get_instance_id())
	check_eq([rare.hp, rare.stun_ticks], [1, Config.WALL_HIT_STUN_TICKS], "so does the one left alive")
	for hp: int in [40, 3] as Array[int]:
		a.bursts.clear()
		var other: CreatureSim = a.herd.spawn(&"deer", rare.pos)
		other.hp = hp
		a.shove_creature(other, Vector2.DOWN, 24.0, 10, p.get_instance_id())
		var stars: int = a.bursts.filter(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.DAZE).size()
		check_eq([other.alive(), stars], [hp == 40, int(hp == 40)], "a beast of %d HP: stars over one that lives only" % hp)


## The judgement on one that stands against a wall: the wall's own part, the stars over it, and one the wall ends is his and is not drawn to him.
func _check_thrown() -> void:
	for hp: int in [40, 11] as Array[int]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		for y: int in range(7, 14):
			C.wall(d, Vector2i(24, y))
		var a: Arena = K.kind_arena(d)
		a.logging = true
		var p: Player = player(d, "paladin", C.feet(Vector2i(20, 10)), Skills.JUDGEMENT)
		var h: HereticSim = a.spawn_heretic(Vector2(24 * Config.TILE - Config.FEET_HALF_WIDTH, p.sim_position.y))
		h.hp = hp
		p.action_target = h.pos + Vector2(-8, 0)
		var blow: int = Skills.land(p, Skills.JUDGEMENT, a, [p] as Array[Player]).damage
		for i: int in Skills.num_i(Skills.JUDGEMENT, "delay_ticks") + 1:
			a.casts.step([p] as Array[Player])
		var stars: int = a.bursts.filter(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.DAZE and b.pos == h.pos).size()
		check_eq(blow, 10, "setup: the sword's blow")
		if hp == 40:
			check_eq([a.stat("walled"), hp - h.hp, h.stun_ticks, stars, a.stat("taunted")], [1, 14, Config.WALL_HIT_STUN_TICKS, 1, 1], "thrown: %d and the wall's four in a hundred of ten" % blow)
		else:
			check_eq([a.stat("walled"), h.alive(), stars, a.stat("taunted")], [1, false, 0, 0], "the wall ends it: no stars, nobody drawn")
			check(a.hits[-1].killed and a.hits[-1].by_id == p.get_instance_id(), "and it is his")
	check_eq([Arena._wall_blow(6), Arena._wall_blow(12), Arena._wall_blow(4), Arena._wall_blow(1)], [2, 4, 1, 1], "rounded down, never nothing")


## What stops a push is a wall when it stops a shot too: one tile alone caught by a corner of the feet, a wall met aslant, each edge of the map;
## held by nothing for half the way or more is no throw.
func _check_what_is_wall() -> void:
	var half: float = Config.FEET_HALF_WIDTH
	var tall: float = Config.FEET_HEIGHT
	var cell: Rect2 = Rect2(20 * Config.TILE, 10 * Config.TILE, Config.TILE, Config.TILE)
	var from: Array[Array] = []  # feet beside the lone tile, the way it is thrown
	for x: int in range(1, Config.TILE + 2 * roundi(half)):
		from.append([Vector2(cell.position.x - half + x, cell.end.y + tall), Vector2.UP])
		from.append([Vector2(cell.position.x - half + x, cell.position.y), Vector2.DOWN])
	for y: int in range(1, Config.TILE + roundi(tall)):
		from.append([Vector2(cell.position.x - half, cell.position.y + y), Vector2.RIGHT])
		from.append([Vector2(cell.end.x + half, cell.position.y + y), Vector2.LEFT])
	var missed: int = 0
	var d: WorldData = C.open_world(Vector2i(40, 20))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(20, 10), WorldData.PLACEABLE_TREE)
	var a: Arena = K.kind_arena(d)
	for row: Array in from:
		var at: Vector2 = row[0]
		var way: Vector2 = row[1]
		if not Movement.can_stand(d, at) or Movement.can_stand(d, at + way):
			continue
		var before: int = a.stat("walled")
		a.shove(a.spawn_heretic(at), way, 24.0, 10, 0)
		missed += 1 - (a.stat("walled") - before)
	check(missed == 0 and a.stat("walled") > 80, "a lone tile met by any part of the feet (%d missed of %d)" % [missed, a.stat("walled") + missed])
	for y: int in d.size.y:
		C.wall(d, Vector2i(30, y))
	var by_wall: Vector2 = Vector2(30 * Config.TILE - half, 8 * Config.TILE)
	for deg: float in [1.0, 30.0, 80.0, 89.0] as Array[float]:
		var n: int = a.stat("walled")
		a.shove(a.spawn_heretic(by_wall), Vector2.UP.rotated(deg_to_rad(deg)), 24.0, 10, 0)
		check_eq(a.stat("walled") - n, 1, "held where it stands, %d degrees off the wall" % deg)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(10, 10), WorldData.PLACEABLE_VILLAGE_WATER)
	var wet: Vector2 = Vector2(10 * Config.TILE - half, 10 * Config.TILE + 12)
	var dry: int = a.stat("walled")
	a.shove(a.spawn_heretic(wet), Vector2.RIGHT, 24.0, 10, 0)
	check(a.stat("walled") == dry and not Movement.can_stand(d, wet + Vector2.RIGHT), "the stream holds it and is no wall")
	var room: Rect2 = Movement.move_bounds(d)
	for edge: Array in [[Vector2(100, room.position.y + tall), Vector2.UP], [Vector2(100, room.end.y), Vector2.DOWN], [Vector2(half, 100), Vector2.LEFT],
			[Vector2(room.end.x - half, 100), Vector2.RIGHT]]:
		var n: int = a.stat("walled")
		var foot: Vector2 = edge[0]
		var out: Vector2 = edge[1]
		a.shove(a.spawn_heretic(foot), out, 24.0, 10, 0)
		check_eq(a.stat("walled") - n, 1, "the map's edge %s" % edge[1])
	for gap: float in [8.0, 7.0] as Array[float]:
		var n: int = a.stat("walled")
		var h: HereticSim = a.spawn_heretic(by_wall - Vector2(gap, 0))
		a.shove(h, Vector2.RIGHT, 16.0, 10, 0)
		check_eq([a.stat("walled") - n, h.hp < h.max_hp()], [int(gap < 8.0), gap < 8.0], "%d px free of 16" % gap)


## The step it did not take is the push's own, summed px by px: two that were missed by a hair of rounding. A cell a turned house fills in part
## holds only by the part that stands in the way, and what is grown into the ground is not thrown.
func _check_wall_to_the_px() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(20, 10), WorldData.PLACEABLE_TREE)
	var a: Arena = K.kind_arena(d)
	for row: Array in [[Vector2(331.13464, 180.0242), Vector2(0.99996746, -0.008066392)], [Vector2(349.98532, 174.11996), Vector2(-0.9983707, 0.05706038)]]:
		var at: Vector2 = row[0]
		var way: Vector2 = row[1]
		var h: HereticSim = a.spawn_heretic(at)
		var n: int = a.stat("walled")
		a.shove(h, way, 24.0, 10, 0)
		check(a.stat("walled") - n == 1 and not Movement.can_stand(d, h.pos + way), "held by the tree at %s" % h.pos)
	var root: HereticSim = a.spawn_heretic(Vector2(20 * Config.TILE - Config.FEET_HALF_WIDTH, 11 * Config.TILE), HereticSim.ROOT)
	var before: int = a.stat("walled")
	a.shove(root, Vector2.RIGHT, 24.0, 10, 0)
	check(root.rooted() and [a.stat("walled"), root.hp] == [before, root.max_hp()], "a root beside the tree: not thrown")
	# the upper three quarters of a cell filled, and a stream below: feet in the open quarter meet the stream alone, though a few px on they would meet both
	var town: WorldData = C.open_world(Vector2i(40, 20))
	town.set_value(WorldData.Layer.PLACEABLE, Vector2i(20, 10), WorldData.PLACEABLE_VILLAGE)
	town.set_value(WorldData.Layer.PLACEABLE, Vector2i(20, 11), WorldData.PLACEABLE_VILLAGE_WATER)
	town.blocked_grid()
	town.fine = {10 * town.size.x + 20: 0x0fff} as Dictionary[int, int]
	town._blocked[10 * town.size.x + 20] |= WorldData.BLOCK_FINE
	var b: Arena = K.kind_arena(town)
	var x: float = 20 * Config.TILE - Config.FEET_HALF_WIDTH
	for row: Array in [[Vector2(x, 11 * Config.TILE + 2), Vector2.RIGHT, 0], [Vector2(x, 11 * Config.TILE + 2), Vector2(1, -1).normalized(), 0],
			[Vector2(x, 11 * Config.TILE - 9), Vector2.RIGHT, 1]]:
		var foot: Vector2 = row[0]
		var way: Vector2 = row[1]
		var n: int = b.stat("walled")
		check(Movement.can_stand(town, foot) and not Movement.can_stand(town, foot + way), "setup: held (%s)" % foot)
		b.shove(b.spawn_heretic(foot), way, 24.0, 10, 0)
		check_eq(b.stat("walled") - n, row[2], "thrown %s from %s" % [way, foot])


## The same through Main, which knows the arena: refused as the key goes down, and told when the last of them dies while he draws.
func _check_no_mark_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn("archer")
	var p: Player = main.player
	p.local_input = false
	p.skills.choice = Skills.STAR_RAIN
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	a.spawning = false
	var why: Array[String] = []
	p.skill_refused.connect(func(_slot: int, id: StringName, said: String) -> void: why.append("%s %s" % [id, said]))
	var told: String = "%s %s" % [Skills.STAR_RAIN, Skills.WHY_NO_MARK]
	P.press(p, Skills.Slot.CHOICE, p.sim_position + Vector2(60, 0))
	check(p.action_anim < 0 and why == [told], "main: nobody hit, he does not draw: %s" % [why])
	var spot: Vector2 = Vector2.INF
	for way: int in 16:
		var at: Vector2 = p.sim_position + Vector2.from_angle(way * TAU / 16.0) * 40.0
		if spot == Vector2.INF and Movement.can_stand(a.data, at) and Combat.ground_clear(a.data, p.sim_position, at):
			spot = at
	check(spot != Vector2.INF, "setup: open ground by the start")
	var foe: HereticSim = a.spawn_heretic(spot)
	a.casts.note(p.get_instance_id(), foe)
	P.press(p, Skills.Slot.CHOICE, foe.pos)
	check(p.action_anim >= 0 and why.size() == 1, "main: one hit, he draws: %s" % [why])
	a.hit_heretic(foe, 9999)
	main.skill_impact(p, Skills.STAR_RAIN)
	check(why == [told, told] and p.skills.cooldown(Skills.Slot.CHOICE) == 0, "main: it died meanwhile, he is told and it is still ready: %s" % [why])
	# A client that lost its host plays on alone in the host's world (Main._go_offline_combat): key 3 as it was there, by the page of his class or by the
	# host's --test-choice (NetSession.choice_on). (review: the flag is not turned on by hand here: that passed for a game no start makes.)
	var archer: int = Config.CLASSES.find("archer")
	p.skills.choice = Skills.SPIRIT_HERD
	main._fill_choice(p)
	check(not main.choice_on and p.skills.choice == Skills.SPIRIT_HERD, "without --test-choice Main leaves the slot as it is (what a tool put there stays)")
	check(main.world_collection() != null and main.world_collection().choose(archer, 2), "setup: the world's archers chose the star rain")
	p.skills.choice = &""  # SessionClient.on_welcome
	main._fill_choice(p)
	check_eq(p.skills.choice, &"", "nor does it fill an empty slot from the world's cell without the flag (nothing calls it then; asked here all the same)")
	for row: Array in [[false, 0, &"", Skills.WHY_SHUT], [false, 5, Skills.STAR_RAIN, ""], [true, 5, Skills.STAR_RAIN, ""]]:
		var shared: bool = row[0]
		var rows: int = row[1]
		main.net.choice_on = shared
		main.world_collection().put_test_page("archer", rows)
		Skills.fill_choice(p, main.world_collection(), shared)  # SessionClient._fill_choice
		for pair: Array in [[p.died, main._on_died], [p.respawn_due, main._on_respawn_due], [p.hurt, main._on_hurt]]:
			var sig: Signal = pair[0]
			var to: Callable = pair[1]
			sig.disconnect(to.bind(p))  # a client's are not connected; _go_offline_combat connects them
		main._go_offline_combat()
		check_eq([main.choice_on, p.skills.choice, Skills.refusal(p, Skills.Slot.CHOICE), main.world_collection().chosen_at(archer)],
			[shared, row[2], row[3], 2], "the host lost, its --test-choice: %s, his page: %d" % [shared, rows])
		main._look_door()
		check_eq([p.skills.choice, main.world_collection().chosen_at(archer)], [row[2], 2], "and so it stays")


## ● R116: whom the window gets up as it ends: of those down in it then, the nearest to its middle; never its caster, who may be down by then.
func _check_raise() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var at: Vector2 = C.feet(Vector2i(16, 10))
	var wide: float = Skills.num_f(Skills.ROSE_WINDOW, "radius_px")
	var all: int = Skills.impact_tick(Skills.ROSE_WINDOW) + Skills.num_i(Skills.ROSE_WINDOW, "delay_ticks")
	for row: Array in [["both in it: the nearer", 12.0, 30.0, 0, "near"], ["he got up by F meanwhile: the other", 12.0, 30.0, -1, "far"], ["he died meanwhile: the other", 12.0, 30.0, all - 20, "far"],
			["on its rim", wide, wide + 40.0, 0, "near"], ["both out of it", wide + 1.0, wide + 9.0, 0, ""], ["the caster falls: her light still does, not for her", 12.0, 30.0, -2, "near"],
			["and with nobody else down, for nobody", 12.0, 30.0, -3, ""]]:
		var said: String = row[0]
		var off_near: float = row[1]
		var off_far: float = row[2]
		var what: int = row[3]
		var who_up: String = row[4]
		var a: Arena = K.kind_arena(d)
		var p: Player = player(d, "cleric", at - Vector2(80, 0), Skills.ROSE_WINDOW)
		var near: Player = player(d, "miner", at + Vector2(off_near, 0))
		var far: Player = player(d, "archer", at - Vector2(0, off_far))
		var ps: Array[Player] = [p, far, near]
		for who: Player in ([] if what == -3 else [near, far]) as Array[Player]:
			who.take_hit(Config.PLAYER_HP_MAX * 2)
		if what > 0:
			near.vitals.life_ticks = Config.DOWN_TICKS - what
		var party: Array[Player] = [p, near, far]
		if what >= 0:
			var aimed: Player = Skills.raise_target(p, party, at)
			check(aimed == (near if who_up == "near" else far if who_up == "far" else null), "%s: the ring says so before the press" % said)
		cast(p, a, ps, at, 60)
		if what > 0:
			near.vitals.life_ticks += Skills.impact_tick(Skills.ROSE_WINDOW) + 60  # cast() moves only the caster
		if what == -1:
			near.revive_now()
		elif what < -1:
			p.teleport(at)
			p.take_hit(Config.PLAYER_HP_MAX * 2)
		var bars: Array[float] = [a.casts.raising(near, ps), a.casts.raising(far, ps), a.casts.raising(p, ps)]
		var full: Array[bool] = [who_up == "near", who_up == "far", false]
		check(range(3).all(func(i: int) -> bool: return absf(bars[i] - (1.0 / 3.0 if full[i] else 0.0)) < 0.02), "%s: his bar fills (%s)" % [said, bars])
		var up_at: int = -1
		for i: int in 180:
			for who: Player in [near, far] as Array[Player]:
				if who.vitals.life != Vitals.Life.ALIVE:
					P.tick(who)
			a.step(ps)
			if up_at < 0 and a.stat("cast_raised") > 0:
				up_at = i
		check_eq([near.vitals.alive(), far.vitals.alive()], [who_up == "near" or what in [-1, -3], who_up == "far" or what == -3], said)
		check(what > -2 or p.vitals.life == Vitals.Life.DOWN, "%s: she lies there" % said)
		check(up_at == (-1 if who_up.is_empty() else 118), "%s: on the tick the light ends (%d)" % [said, up_at])
	# The ring: gold on whom it would get up, grey on the one the mouse is over when the light would not come that far or he has not that long.
	var c: Player = player(d, "cleric", C.feet(Vector2i(6, 10)), Skills.ROSE_WINDOW)
	var friend: Player = player(d, "miner", c.sim_position + Vector2(100, 0))
	var two: Array[Player] = [c, friend]
	var over: Vector2 = friend.sim_position
	check(Skills.raise_target(c, two, over) == null and Skills.raise_target(c, two, over, true) == null, "nobody down: no ring")
	friend.take_hit(Config.PLAYER_HP_MAX * 2)
	check(Skills.raise_target(c, two, over) == friend and Skills.raise_target(c, two, c.sim_position) == null and Skills.raise_target(c, two, c.sim_position, true) == null,
		"down: with the mouse there, not with it elsewhere")
	friend.vitals.life_ticks = Config.DOWN_TICKS - all
	check(Skills.raise_target(c, two, over) == null and Skills.raise_target(c, two, over, true) == friend, "he has not that long: grey")
	friend.vitals.life_ticks -= 1
	check(Skills.raise_target(c, two, over) == friend, "a tick more and he has")
	friend.teleport(c.sim_position + Vector2(Skills.num_f(Skills.ROSE_WINDOW, "range_px") + wide + 4.0, 0))
	check(Skills.raise_target(c, two, friend.sim_position) == null and Skills.raise_target(c, two, friend.sim_position, true) == friend, "too far for it: grey")
	friend.teleport(over)
	for why: String in ["resting", "a window", "the bell", "down"]:
		c.skills.start_cooldown(Skills.Slot.CHOICE, 60 if why == "resting" else 0)
		c.ui_locked = why == "a window"
		c.skills.choice = Skills.EVENING_BELL if why == "the bell" else Skills.ROSE_WINDOW
		if why == "down":
			c.take_hit(Config.PLAYER_HP_MAX * 2)
		check(Skills.raise_target(c, two, over) == null and Skills.raise_target(c, two, over, true) == null, "%s: no ring" % why)


## The same through Main: the words, the ring under him, the bars, and he is up.
func _check_raise_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn("cleric")
	var p: Player = main.player
	p.local_input = false
	p.skills.choice = Skills.ROSE_WINDOW
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	a.spawning = false
	var ally: Player = main.add_ally("paladin", false)
	ally.teleport(p.sim_position + Vector2(48, 0))
	ally.take_hit(Config.PLAYER_HP_MAX * 2)
	main._guide_tick()
	check(main.hud._note_texts.has(NamesKo.friend_down("paladin", true, true)) and NamesKo.friend_down("paladin", true, true).contains(NamesKo.skill(Skills.ROSE_WINDOW)),
		"main: she is told that key 3 reaches him (%s)" % [main.hud._note_texts])
	p.aim_point = ally.sim_position
	main._show_rings()
	check(main.raise_mark.visible and main.raise_mark.target == ally and not main.raise_mark.dim and main.raise_mark.position == ally.position, "main: the gold ring round him")
	check(not main.ally_mark.visible or main.ally_mark.target != ally, "main: the heal's ring is not his")
	ally.vitals.life_ticks = Config.DOWN_TICKS - 60
	main._show_rings()
	check(main.raise_mark.visible and main.raise_mark.dim, "main: a second left: grey")
	ally.vitals.life_ticks = 0
	p.action_target = ally.sim_position
	main.skill_impact(p, Skills.ROSE_WINDOW)
	main._show_rings()
	check(a.casts.list.size() == 1 and not main.raise_mark.visible, "main: it is cast, and rests: no ring")
	for i: int in 90:
		a.step(main.players_on(Config.MAP_SURFACE))
	main.combat_views[Config.MAP_SURFACE].sync(main.players_on(Config.MAP_SURFACE))
	var bar: Node2D = main.combat_views[Config.MAP_SURFACE]._bars.get(ally.get_instance_id(), null)
	var full_by: float = bar.get_meta(&"revive", 0.0) if bar != null else 0.0
	check(absf(full_by - 0.5) < 0.02, "main: his bar is half full")
	p.take_hit(Config.PLAYER_HP_MAX * 2)
	check(not main.nobody_to_raise(ally) and main.nobody_to_raise(p), "main: she falls: he is not given up, she is")
	for i: int in 90:
		a.step(main.players_on(Config.MAP_SURFACE))
	check(ally.vitals.alive() and ally.vitals.hp == Config.REVIVE_HP and not main.nobody_to_raise(p), "main: he is up, and could go to her")
	var says: Array[String] = []
	for light: float in [0.0, 0.4, 0.0]:
		main.hud.raising = light
		says.append(main.hud.down_help())
	check(says[0] == NamesKo.down_line(main.hud.down_alone) and says[1] == NamesKo.DOWN_LIGHT and says[2] == says[0], "the fallen one's screen: to wait for the light while it is over him, not the F that gives up (%s)" % [says])
	p.vitals.revive_ticks = 1
	check_eq(main.hud.down_help(), NamesKo.DOWN_RISING, "and while somebody raises him, that")
	main.free()


## The window's point is where the mouse is, though it is over a leader's figure: it is for whoever stands there.
func _check_window_point() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var p: Player = player(d, "cleric", a.boss.sim.pos + Vector2(-60, 0), Skills.ROSE_WINDOW)
	var mouse: Vector2 = a.boss.sim.pos + Vector2(0, -20)
	check_eq(Skills.prepare(p, Skills.Slot.CHOICE, mouse, [p] as Array[Player]).throw_to, mouse.round(), "behind him, not at his feet")


## The paladin's bulwark: what flies in from outside breaks on it, what is let go inside does not; at its end the foes in it are thrown out.
func _check_bulwark() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "paladin", C.feet(Vector2i(20, 10)), Skills.BULWARK)
	var ps: Array[Player] = [p]
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(24, 0))
	h.stun_ticks = 400
	var at: float = h.pos.x
	var stands: int = Skills.num_i(Skills.BULWARK, "delay_ticks")
	cast(p, a, ps, p.sim_position, 1)
	var hp: int = p.vitals.hp
	var body: Vector2 = Combat.body_point(p.sim_position)
	var outer: BossFight.Bolt = _bolt(a, body + Vector2(-100, 0), Vector2.RIGHT)
	var spit: BossFight.Bolt = _bolt(a, body + Vector2(0, -90), Vector2.DOWN)
	a.bolts.erase(spit)
	a.spits.append(spit)
	for i: int in 60:
		a.step(ps)
	check_eq(a.casts.list[0].broken.size(), 2, "each at its place, for the picture")
	check(outer.stopped_by == "bulwark" and spit.stopped_by == "bulwark" and p.vitals.hp == hp, "a bolt and a spit from outside: broken (%s, %s)" % [outer.stopped_by, spit.stopped_by])
	var inner: BossFight.Bolt = _bolt(a, body + Vector2(-30, 0), Vector2.RIGHT)
	for i: int in 20:
		a.step(ps)
	check(inner.stopped_by == "player" and p.vitals.hp < hp, "one let go inside hits (%s)" % inner.stopped_by)
	check(h.hp == h.max_hp(), "no blow while it stands")
	for i: int in stands - 80:
		a.step(ps)
	check(h.max_hp() - h.hp == Skills.class_damage(p, Skills.num_i(Skills.BULWARK, "damage")) and h.pos.x - at > 16.0, "at its end the foe in it is thrown out (%.0f px)" % (h.pos.x - at))
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.invuln_ticks = 0
	var late: BossFight.Bolt = _bolt(a, body + Vector2(-100, 0), Vector2.RIGHT)
	for i: int in 60:
		a.step(ps)
	check(late.stopped_by == "player", "then it stops nothing (%s)" % late.stopped_by)


func _bolt(a: Arena, at: Vector2, dir: Vector2) -> BossFight.Bolt:
	var b: BossFight.Bolt = BossFight.Bolt.new()
	b.id = 900 + a.bolts.size() + a.spits.size()
	b.pos = at
	b.origin = at
	b.dir = dir
	b.speed = 180.0
	b.left = 200
	b.damage = 5
	a.bolts.append(b)
	return b
