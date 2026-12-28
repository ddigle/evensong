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
	_check_line()
	_check_leader()
	_check_panel()
	_check_taken_key()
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
	check_eq(Skills.refusal(p, Skills.Slot.CHOICE), Skills.WHY_LOCKED, "a session's player: locked whatever is in it")
	p.skills_clock_external = false
	check_eq(Skills.choose_refusal(p, Skills.JUDGEMENT, true), "", "in the light, rested")
	check_eq(Skills.choose_refusal(p, Skills.JUDGEMENT, false), Skills.WHY_NO_LIGHT, "out of the light")
	check_eq(Skills.choose_refusal(p, Skills.UPHEAVAL, true), Skills.WHY_NO_SKILL, "another class's")
	p.skills.start_cooldown(Skills.Slot.CHOICE, 5)
	check_eq(Skills.choose_refusal(p, Skills.JUDGEMENT, true), Skills.WHY_COOLDOWN, "not while the slot cools down")
	for c: String in Config.CHOICE_SKILLS:
		for id: StringName in Skills.choices(c):
			check(Skills.built(id) and Skills.is_skill(id), "%s has its numbers" % id)


## Neither the lists whose order goes over the wire nor the kit know the choice skills.
func _check_off_the_wire() -> void:
	for id: StringName in Config.CHOICE_ROWS:
		check(not Skills.ALL.has(id) and not Config.SKILLS.has(id), "%s: not among the wire's skills" % id)
	check(not NetProtocol.SKILLS_COOLDOWN_SLOTS.has(Skills.Slot.CHOICE), "slot 3's cooldown is not sent: while so, a session keeps it locked")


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
	for i: int in every * 6:
		a.step(party)
	var dmg: int = Skills.class_damage(p, Skills.num_i(Skills.UPHEAVAL, "damage"))
	check(first.max_hp() - first.hp == dmg and last.max_hp() - last.hp == dmg, "each once, though the rocks' circles overlap")
	check(ends[0].max_hp() - ends[0].hp == dmg and ends[1].hp == ends[1].max_hp(), "to its far end and no px past it")
	check(last.pos.x > p.sim_position.x + 98.0, "pushed on along the line")
	check_eq(root_hp - root.hp, mini(root.num_i("dig_damage"), root_hp), "the root is dug out")
	check_eq(root.pos, root_at, "and stays where it grew")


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
	cast(m, a, party, a.boss.pillars[0].centre(), 40)
	check_eq(a.boss.pillars[0].hits, 1, "one blow on the pillar")
	var hp: int = a.boss.sim.hp
	var at: Vector2 = a.boss.sim.pos
	cast(pal, a, party, at, Skills.num_i(Skills.JUDGEMENT, "delay_ticks") + 2)
	check(a.boss.sim.hp < hp and a.boss.sim.taunt_by == pal.get_instance_id(), "the sword hits the leader and turns it")
	check(a.boss.sim.pos == at and a.boss.sim.stun_immune == 0, "it stands, and the crushing blow's stun is still to be had")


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
	var p: Player = player(C.open_world(), "paladin", C.feet(Vector2i(5, 5)), Skills.JUDGEMENT)
	var panel: ChoicePanel = ChoicePanel.new()
	_nodes.append(panel)
	panel.open_for(p)
	check_eq(panel.next(), Skills.JUDGEMENT, "one skill: key 3 changes nothing")
	panel.ids = [Skills.JUDGEMENT, Skills.UPHEAVAL] as Array[StringName]
	check_eq(panel.next(), Skills.UPHEAVAL, "two: the other")
	for id: StringName in Config.CHOICE_ROWS:
		var c: InfoCard.Content = InfoCard.of_choice(id, p)
		check(c.picture != null and NamesKo.CHOICE_SKILLS.has(id) and not str(c.blocks).contains("{"), "%s: a name, a picture, every number" % id)
		check(str(c.blocks).contains("피해 %d" % Skills.num_i(id, "damage")), "%s: its damage is told" % id)
	check_eq(InfoCard.of_skill("paladin", Skills.Slot.CHOICE, null, p).title, "심판의 검", "slot 3's card is the skill's")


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
