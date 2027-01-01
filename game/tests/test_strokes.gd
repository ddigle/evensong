extends "res://tests/base_test.gd"
## docs/design/combat.md "공격 동작의 차례" (Strokes, Config.WEAPON_STROKES): a blade's plain blows are seen in turn, on his own screen and on a friend's, and strike
## as they always did. What a figure shows of it: a sheet with such a movement, and one without.

const C := preload("res://tests/test_combat.gd")
const T := preload("res://tests/test_tall.gd")
const EAST: Vector2 = Vector2(80, 0)


func run() -> Array[String]:
	_check_turns()
	_check_broken()
	_check_casts()
	_check_crop()
	_check_friend()
	_check_figure()
	return failures


func _man(class_id: String, item: StringName) -> Player:
	var p: Player = Player.new()
	p.setup(C.open_world(), class_id, Vector2(240, 160))
	p.skills_on = true
	add_node(p)
	p.inventory.clear()
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.select(0)
	p.skills.resource = 100
	return p


## He holds the attack (`slot`: presses that skill) for `ticks`: what each action he began was seen as, and no click is left over when `ticks` ends a good while before the swing does.
func _sees(p: Player, ticks: int, slot: int = -1) -> Array[StringName]:
	var out: Array[StringName] = []
	var was: int = 1000
	for t: int in ticks:
		p.tick_controls(Vector2i.ZERO, p.sim_position + EAST, true, slot < 0, false, Config.NET_TICK, false, false, false, slot if t == 0 else -1)
		var tick: int = p.action_tick if p.action_anim >= 0 else 1000
		if tick < was:
			out.append(p.character.stroke)
		elif tick < 1000:
			check_eq(p.character.stroke, out[-1], "the same from its first tick to its last (%d)" % tick)
		was = tick
	return out


func _rest(p: Player) -> void:
	while p.action_anim >= 0:
		p.tick_controls(Vector2i.ZERO, p.sim_position + EAST, true, false, false, Config.NET_TICK, false, false, false, -1)


func _check_turns() -> void:
	check_eq(Config.WEAPON_STROKES, {&"sword": [&"cut", &"side", &"thrust"], &"sickle": [&"side", &"cut"]} as Dictionary[StringName, Array], "the user's (2027-01-01)")
	for row: Array in [["paladin", &"sword", 48], ["paladin", &"sword_t2", 48], ["herbalist", &"sickle", 36], ["archer", &"bow", 48], ["miner", &"pickaxe", 36], ["cleric", &"holy_light", 36]]:
		var class_id: String = row[0]
		var item: StringName = row[1]
		var each: int = row[2]
		var p: Player = _man(class_id, item)
		var all: Array = Config.WEAPON_STROKES.get(Gear.base(item), [&""])
		check(ThirdHit.does(item) and Strokes.ROUND % 3 == 0 and Strokes.ROUND % all.size() == 0, "%s: its turns and the three begin anew together" % item)
		var seen: Array[StringName] = _sees(p, each * 7)
		check_eq(seen.size(), 7, "%s: as fast as ever" % item)
		for i: int in seen.size():
			check_eq(seen[i], all[i % all.size()], "%s, blow %d in the air" % [item, i + 1])


func _check_broken() -> void:
	var p: Player = _man("paladin", &"sword")
	check_eq(_sees(p, 48 + 5), [&"cut", &"side"] as Array[StringName], "setup: the second is begun")
	p.take_hit(1)
	p.vitals.hurt_ticks = 0
	_rest(p)
	check_eq(_sees(p, 30), [&"side"] as Array[StringName], "struck before it landed, it is still the next")
	_rest(p)
	check_eq(_sees(p, 1, Skills.Slot.WEAPON), [&""] as Array[StringName], "a skill is none of them")
	check_eq(p.action_skill, Skills.CRUSHING_BLOW, "setup: it was that")
	_rest(p)
	check_eq(_sees(p, 30), [&"thrust"] as Array[StringName], "and the turn goes on after it")
	_rest(p)
	check_eq(_sees(p, 30), [&"cut"] as Array[StringName], "round to the first")
	_rest(p)
	p.strokes = Strokes.new()
	for row: Array in [[0, &"side"], [1, &"cut"]]:  # a tick in time, a tick late, by his own ticks since the last came down
		_sees(p, 30)
		_rest(p)
		var late: int = row[0]
		for t: int in Config.THIRD_GAP_TICKS - 1 + late - (p.own_clock - p.strokes._landed_at):
			p.tick_controls(Vector2i.ZERO, p.sim_position + EAST, true, false, false, Config.NET_TICK, false, false, false, -1)
		check_eq(_sees(p, 1), [row[1]] as Array[StringName], "begun %d ticks after the last came down" % (Config.THIRD_GAP_TICKS + late))
		p.strokes = Strokes.new()
		_rest(p)
		p.strokes = Strokes.new()
	_sees(p, 30)
	_rest(p)
	p.inventory.slots[1] = ItemStack.new(&"sickle", 1, 0)
	p.inventory.select(1)
	check_eq(_sees(p, 20), [&"side"] as Array[StringName], "another weapon has its own first")
	_rest(p)
	p.inventory.select(0)
	check_eq(_sees(p, 30), [&"cut"] as Array[StringName], "and so has this one after it")


## ● R134: a skill borrows one of them: the sweep goes round him, whichever blow is next; another's screen knows it for a skill and by its action.
func _check_casts() -> void:
	for row: Array in [["herbalist", &"sickle", Skills.SWEEP, &"side"], ["paladin", &"sword", Skills.CRUSHING_BLOW, &""], ["miner", &"pickaxe", Skills.HEAVY_STRIKE, &""]]:
		var class_id: String = row[0]
		var item: StringName = row[1]
		var goes: StringName = row[3]
		var p: Player = _man(class_id, item)
		for blows: int in 2:
			p.skills.cooldowns.fill(0)
			check_eq(_sees(p, 1, Skills.Slot.WEAPON), [goes] as Array[StringName], "%s's skill, %d blows before it" % [class_id, blows])
			check_eq(p.action_skill, row[2], "setup: it was that")
			_rest(p)
			_sees(p, 20)
			_rest(p)
		p.shown_casts = true
		p.action_anim = ItemDB.get_def(item).action
		p.action_tick = 3
		p.action_skill = &""
		p._sync_view()
		check_eq(p.character.stroke, goes, "%s's, as a friend sees it" % class_id)
		p.action_anim = -1


func _check_crop() -> void:
	var p: Player = _man("herbalist", &"sickle")
	check_eq(_sees(p, 36 + 20), [&"side", &"cut"] as Array[StringName], "setup: the next is the first")
	_rest(p)
	var ahead: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i.RIGHT
	p.data.set_value(WorldData.Layer.VEGETATION, ahead, Farming.Field.new(Farming.KIND_HEALING, 1).value())
	check(Farming.is_harvest_swing(p.data, &"sickle", ahead), "setup: a crop before him")
	check_eq(_sees(p, 36 * 2 + 20), [&"side", &"side", &"side"] as Array[StringName], "at a crop always the first")
	_rest(p)
	p.data.set_value(WorldData.Layer.VEGETATION, ahead, 0)
	check_eq(_sees(p, 20), [&"side"] as Array[StringName], "and none of those was one of them")


## Another machine's player: what is in his hand and the tick of what he does is all there is, and some ticks may be missing.
func _check_friend() -> void:
	var p: Player = _man("paladin", &"sword")
	p.held_from_state = true
	p.state_held = &"sword_t1"
	p.show_state(p.sim_position, RigData.Dir.EAST, false)
	var seen: Array[StringName] = []
	for blow: int in 7:
		p.shown_casts = blow == 2
		for t: int in range(blow % 3, 48, 1 + blow % 2):
			p.show_state(p.sim_position, RigData.Dir.EAST, false, false, RigData.Anim.SWORD, t)
		seen.append(p.character.stroke)
	check_eq(seen, [&"cut", &"side", &"", &"thrust", &"cut", &"side", &"thrust"] as Array[StringName], "a friend's, the third a skill")


func _check_figure() -> void:
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	var of: Dictionary = T.said({"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "sword": [6, 0.0, 0.0], "side": [8, 0.0, 0.0]})
	of["anims"]["sword"]["lands"] = 4.0
	of["anims"]["side"]["lands"] = 2.0
	TallSheet._known["paladin"] = TallSheet.made(T.picture(of), of, "test")
	var s: TallSheet = TallSheet._known["paladin"]
	check(s != null and s.moves.has(&"side"), "setup: a sheet with a movement of that name")
	var c: Character = add_node(Character.new()) as Character
	c.class_id = "paladin"
	c.be_tall(true)
	c.tall.set_process(false)
	for row: Array in [[&"cut", &"sword", 4], [&"side", &"side", 2], [&"thrust", &"sword", 4], [&"", &"sword", 4]]:
		c.stroke = row[0]
		var lands: int = row[2]
		for tick: int in [11, 12]:
			c.show_action(RigData.Anim.SWORD, tick / 6, null, tick, 12)
			c.tall.show_now()
			check_eq(c.tall.seen_move(), row[1], "'%s' is seen as its own, or as the cut where the sheet has none" % [row[0]])
			check((c.tall._shown >= lands) == (tick == 12), "and lands in its own picture, on the rules' tick (%d: %d)" % [tick, c.tall._shown])
	c.stroke = &"side"
	c.end_action()
	c.tall.show_now()
	check(c.tall.seen_move() != &"side", "and no longer than it lasts")
	TallSheet._known = known
