extends "res://tests/base_test.gd"
## docs/design/combat.md "겨누어 보기": off (as it comes) a skill's key goes at the press, not a tick later. On, a skill with a place on the ground waits
## for its key to come up, shows the very place its cast then takes, and is called off by a dash, a window, a fall: then nothing goes. A blow only
## hides it; what would be refused now is not shown.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	var was: bool = SkillAim.on
	SkillAim.on = false
	_check_off()
	SkillAim.on = true
	_check_hold()
	_check_called_off()
	_check_blow()
	_check_dash()
	_check_session()  # before the keys below: a key pressed is "just pressed" for the whole frame
	_check_would_go()
	_check_place()
	SkillAim.on = was
	for n: Node in _nodes:
		n.free()
	return failures


func _player(d: WorldData, class_id: String, choice: StringName = &"") -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, C.feet(Vector2i(10, 10)))
	p.skills_on = true
	p.skills.choice = choice
	_nodes.append(p)
	return p


## A tick with slot `pressed`'s key just pressed (-1: none) and the keys held as `down` says.
func _tick(p: Player, pressed: int, down: bool, dash: bool = false) -> int:
	return p.aim.step(p, pressed, dash, func(_slot: int) -> bool: return down)


func _check_off() -> void:
	check(not GameSettings.new().aim_skills, "a player who picked nothing: at the press")
	var fresh: GDScript = GDScript.new()  # as the game starts, before any settings are read
	fresh.source_code = FileAccess.get_file_as_string("res://actors/skill_aim.gd").replace("class_name SkillAim\n", "")
	check_eq([fresh.reload(), fresh.get(&"on")], [OK, false], "and before the settings are read")
	var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	for slot: int in [Skills.Slot.WEAPON, Skills.Slot.CHOICE, Skills.Slot.SIGNATURE] as Array[int]:
		check_eq(_tick(p, slot, true), slot, "off: slot %d goes in the very tick of its press" % slot)
		check_eq(_tick(p, -1, false), -1, "and once")


func _check_hold() -> void:
	var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	const S: int = Skills.Slot.CHOICE
	check_eq(_tick(p, S, true), -1, "on: held back")
	check_eq(p.aim.skill(p), Skills.JUDGEMENT, "aimed")
	for i: int in 30:
		check_eq(_tick(p, -1, true), -1, "while it is down")
	check_eq([_tick(p, -1, false), _tick(p, -1, false)], [S, -1], "it goes when it comes up, once")
	check_eq(_tick(p, S, false), S, "pressed and let go within a tick: in that tick")
	check(not SkillAim.has_place(Skills.CRUSHING_BLOW), "setup: the blow goes the way he looks")
	check_eq(_tick(p, Skills.Slot.WEAPON, true), Skills.Slot.WEAPON, "a swing has no place to show: at the press")
	p.skills.start_cooldown(S, 100)
	check_eq(_tick(p, S, true), S, "a tired slot: at the press, so that it says why")
	check_eq(p.aim.slot, -1, "nothing aimed")
	p.skills.cooldowns.fill(0)
	p.skills.choice = Skills.STAR_RAIN
	p.mark_provider = func() -> bool: return false
	check(_tick(p, S, true) == S and p.aim.slot == -1, "stars with nobody marked: at the press, so that it says why")
	p.mark_provider = func() -> bool: return true
	check(_tick(p, S, true) == -1 and p.aim.skill(p) == Skills.STAR_RAIN, "with somebody: aimed")
	p.skills.choice = Skills.JUDGEMENT
	p.aim.slot = -1
	_tick(p, S, true)
	check_eq([_tick(p, Skills.Slot.WEAPON, true), _tick(p, -1, false)], [Skills.Slot.WEAPON, -1], "another key calls it off and goes itself")


func _check_called_off() -> void:
	const S: int = Skills.Slot.CHOICE
	var ways: Dictionary[String, Callable] = {
		"a window opens": func(p: Player) -> void: p.ui_locked = true,
		"the window that closed took the presses": func(p: Player) -> void: p.take_presses(),
		"he falls": func(p: Player) -> void: p.vitals.life = Vitals.Life.DOWN,
		"the altar is on his back": func(p: Player) -> void: p.carrying_altar = true,
		"he prays": func(p: Player) -> void: p.prayer_role = Prayer.Role.PRAYING,
		"the window of the game loses the hand": func(p: Player) -> void: p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT),
		"another map": func(p: Player) -> void: p.set_world(C.open_world(), p.sim_position),
		"another character": func(p: Player) -> void: p.setup(p.data, "paladin", p.sim_position),
	}
	for what: String in ways:
		var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
		_tick(p, S, true)
		check_eq(p.aim.slot, S, "setup: aimed")
		ways[what].call(p)
		check_eq([p.aim.skill(p), _tick(p, -1, false)], [&"", -1], "%s: nothing goes when the key comes up" % what)
	var q: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	_tick(q, S, true)
	check_eq([_tick(q, -1, true, true), _tick(q, -1, true), _tick(q, -1, false)], [-1, -1, -1], "a dash: called off, though the key stays down")
	q.ui_locked = true
	check_eq([_tick(q, S, true), q.aim.slot], [S, -1], "pressed under a window: refused as ever, nothing aimed")


## A blow that staggers him hides the place; still held when it is over, it is there again. Let go meanwhile: nothing goes.
func _check_blow() -> void:
	const S: int = Skills.Slot.CHOICE
	for let_go: bool in [false, true]:
		var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
		_tick(p, S, true)
		p.vitals.hurt_ticks = Config.HURT_TICKS
		check_eq([p.aim.skill(p), _tick(p, -1, not let_go)], [&"", -1], "staggered: no place shown, nothing goes")
		p.vitals.hurt_ticks = 0
		check_eq([_tick(p, -1, not let_go), p.aim.skill(p)], [-1, &"" if let_go else Skills.JUDGEMENT], "over: aimed again if it is still held (%s)" % not let_go)
		check_eq(_tick(p, -1, false), -1 if let_go else S, "and it goes when the key comes up then")
	var q: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	q.vitals.hurt_ticks = 5
	check_eq([_tick(q, S, true), q.aim.slot, q.aim.skill(q)], [-1, S, &""], "pressed while staggered: held, shown once he stands")
	check_eq([_tick(q, -1, true, true), q.aim.slot], [-1, S], "a dash pressed while staggered does not start: still held")
	check_eq([_tick(q, S, false), q.aim.slot], [S, -1], "a tap within one tick while staggered: the press goes on, to wait in the buffer")


## Only a dash that starts calls it off: pressed, or waiting in the buffer.
func _check_dash() -> void:
	const S: int = Skills.Slot.CHOICE
	var no: Dictionary[String, Callable] = {
		"no stamina": func(p: Player) -> void: p.vitals.stamina = Config.DASH_STAMINA - 1,
		"it rests": func(p: Player) -> void: p.vitals.dash_cooldown = Config.DASH_COOLDOWN_TICKS,
	}
	for what: String in no:
		var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
		_tick(p, S, true)
		no[what].call(p)
		check_eq([_tick(p, -1, true, true), p.aim.skill(p)], [-1, Skills.JUDGEMENT], "a dash refused (%s): still aimed" % what)
		check_eq(_tick(p, -1, false, true), S, "%s: and let go it goes" % what)
	var q: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	_tick(q, S, true)
	q.vitals.dash_cooldown = 5
	q._buffer_dash = Config.INPUT_BUFFER_TICKS
	check_eq([_tick(q, -1, true), q.aim.slot], [-1, S], "a dash that waits: not yet")
	q.vitals.dash_cooldown = 1
	check_eq([_tick(q, -1, true), q.aim.slot], [-1, -1], "in the tick it starts: called off")
	q.clear_input_buffer()
	for had: int in [-1, Skills.Slot.SIGNATURE] as Array[int]:
		q.aim.slot = had
		check_eq([_tick(q, S, true, true), q.aim.slot], [-1, S], "pressed in the very tick a dash starts: held like any press (before: %d)" % had)


## What is shown would go if it were let go now, but for an action under way; the other slots are held as slot 3 is.
func _check_would_go() -> void:
	const S: int = Skills.Slot.CHOICE
	var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	p.start_action(RigData.Anim.SWORD)
	check(Skills.busy(p), "setup: a swing under way")
	check_eq([_tick(p, S, true), p.aim.skill(p)], [-1, Skills.JUDGEMENT], "pressed in a swing: held and shown")
	p.skills.start_cooldown(S, 100)
	check_eq([p.aim.skill(p), p.aim.slot], [&"", S], "a slot that rests: held, not shown, a swing or none")
	check_eq(_tick(p, -1, false), S, "let go: the press goes on, to be refused aloud")
	check_eq([_tick(p, S, true), p.aim.slot], [S, -1], "pressed so in a swing: at once, as with no swing")
	p.skills.cooldowns.fill(0)
	p.skills_on = false
	check_eq([_tick(p, S, true), p.aim.slot], [S, -1], "no skills in this game: the press goes by")
	p.skills_on = true
	_tick(p, S, true)
	SkillAim.on = false
	check_eq(p.aim.skill(p), &"", "the setting off again: nothing shown")
	SkillAim.on = true
	p.skills.choice = Skills.STAR_RAIN
	p.mark_provider = func() -> bool: return true
	_tick(p, S, true)
	check_eq(p.aim.skill(p), Skills.STAR_RAIN, "stars: aimed")
	p.mark_provider = func() -> bool: return false
	check_eq(p.aim.skill(p), &"", "the last of his marked foes gone: not shown")
	var c: Player = _player(C.open_world(), "cleric")
	Main.give_start_weapon(c, true)
	c.inventory.select(Config.START_WEAPON_SLOT)
	c.skills.resource = Skills.signature_cost("cleric")
	for slot: int in [Skills.Slot.WEAPON, Skills.Slot.SIGNATURE] as Array[int]:
		check_eq([_tick(c, slot, true), _tick(c, -1, true), c.aim.skill(c)], [-1, -1, Skills.kit_skill("cleric", slot)], "the cleric's slot %d: held" % slot)
		check_eq([_tick(c, -1, false), _tick(c, -1, false)], [slot, -1], "and goes once")
	for slot: int in SkillAim.ACTIONS:  # each is held by its own key and no other
		for key: int in SkillAim.ACTIONS:
			Input.action_press(SkillAim.ACTIONS[key])
			c.aim.slot = slot
			check_eq(c.aim.step(c, -1, false, SkillAim.key_down), -1 if key == slot else slot, "slot %d with the key of %d down" % [slot, key])
			Input.action_release(SkillAim.ACTIONS[key])
	check_eq(SkillAim.ACTIONS, {Skills.Slot.WEAPON: &"skill_2", Skills.Slot.CHOICE: &"skill_3", Skills.Slot.SIGNATURE: &"skill_signature"} as Dictionary[int, StringName], "the keys")
	_tick(c, Skills.Slot.SIGNATURE, true)
	c.skills.resource -= 1
	check_eq(c.aim.skill(c), &"", "too little faith: not shown")
	_tick(c, Skills.Slot.WEAPON, true)
	check_eq(c.aim.skill(c), Skills.HOLY_BURST, "setup: aimed")
	c.inventory.select(Config.START_WEAPON_SLOT - 1)
	check_eq(c.aim.skill(c), &"", "another thing in his hand: not shown")


## A session's local action asks the same (SessionBots): held back, and sent when the key comes up.
func _check_session() -> void:
	const S: int = Skills.Slot.CHOICE
	var p: Player = _player(C.open_world(), "paladin", Skills.JUDGEMENT)
	p.controls = true
	p.test_aim = Vector2(40, 0)
	var s: NetSession = NetSession.new()
	_nodes.append(s)
	s.local = NetMember.new()
	s.local.player = p
	p.aim.slot = S
	Input.action_press(&"skill_3")
	check_eq([s.bots.local_action().skill_slot, p.aim.slot], [-1, S], "a session: held")
	Input.action_release(&"skill_3")
	p.aim.slot = Skills.Slot.SIGNATURE
	check_eq([s.bots.local_action().skill_slot >= 0, p.aim.slot], [true, -1], "and sent")
	p.aim.slot = -1


## What is shown is where it goes: the same spots, open ground, by a wall and out of range.
func _check_place() -> void:
	for class_id: String in Config.CHOICE_SKILLS:
		for id: StringName in Skills.choices(class_id):
			for off: Vector2 in [Vector2(60, 0), Vector2(-30, 45), Vector2(400, 90), Vector2(0, 0)] as Array[Vector2]:
				var d: WorldData = C.open_world(Vector2i(40, 20))
				for y: int in 4:
					C.wall(d, Vector2i(14, 8 + y))
				var a: Arena = K.kind_arena(d)
				var p: Player = _player(d, class_id, id)
				var mouse: Vector2 = p.sim_position + off
				if id == Skills.STAR_RAIN:
					a.casts.note(p.get_instance_id(), a.spawn_heretic(p.sim_position + Vector2(-40, 0)))
				p.action_aim = Combat.aim_code(Vector2.RIGHT)
				var shown: ChoiceCasts.Cast = a.casts.plan(id, p, Skills.point_for(p, id, mouse))
				check(a.casts.list.is_empty() and not a.stats.has("casts"), "%s: looking begins nothing" % id)
				var prep: Skills.Prepared = Skills.prepare(p, Skills.Slot.CHOICE, mouse, [p] as Array[Player])
				p.action_target = prep.throw_to
				var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
				check(prep.ok() and c != null and c.spots == shown.spots and c.radius == shown.radius and c.reach == shown.reach and c.marks == shown.marks,
					"%s toward %s: it comes down where it was shown" % [id, off])
				check(SkillAim.has_place(id), "%s has a place" % id)
				if id == Skills.STAR_RAIN:
					check(not a.casts.marked(p) and a.casts.plan(id, p, mouse).marks.is_empty(), "stars: the marks are spent")
	var j: Player = _player(C.open_world(Vector2i(60, 20)), "paladin", Skills.JUDGEMENT)
	var drawn: Vector2 = K.kind_arena(j.data).casts.plan(Skills.JUDGEMENT, j, Skills.point_for(j, Skills.JUDGEMENT, j.sim_position + Vector2(400, 0))).spots[0]
	check(absf(drawn.distance_to(j.sim_position) - Skills.num_f(Skills.JUDGEMENT, "range_px")) < 2.0, "aimed past its range: shown at its range (%s)" % drawn)
	_check_old_skills()


## The keys 2 and R: only these come down on a place, on the point the press would take or round his feet.
func _check_old_skills() -> void:
	var held: Dictionary[StringName, bool] = {}
	for class_id: String in Config.SKILL_KITS:
		for slot: int in [Skills.Slot.WEAPON, Skills.Slot.SIGNATURE] as Array[int]:
			var id: StringName = Skills.kit_skill(class_id, slot)
			if not SkillAim.has_place(id):
				continue
			held[id] = Skills.at_point(id)
			var d: WorldData = C.open_world(Vector2i(40, 20))
			var a: Arena = K.kind_arena(d)
			var p: Player = _player(d, class_id)
			for off: Vector2 in [Vector2(60, 0), Vector2(400, 90)] as Array[Vector2]:
				var mouse: Vector2 = p.sim_position + off
				var c: ChoiceCasts.Cast = a.casts.plan(id, p, Skills.point_for(p, id, mouse))
				var at: Vector2 = Skills.reach_point(d, p.sim_position, mouse, Skills.num_f(id, "range_px"), id != Skills.HEALING_MIST) if held[id] else p.sim_position
				check(c.spots == PackedVector2Array([at]) and c.radius == Skills.num_f(id, "radius_px") and c.dir == Vector2.ZERO, "%s: one circle, where it lands" % id)
	check_eq(held, {Skills.GUARDIAN_OATH: false, Skills.ARROW_RAIN: true, Skills.HOLY_BURST: true, Skills.BLESSING: false, Skills.ROCKFALL: true,
		Skills.HEALING_MIST: true} as Dictionary[StringName, bool], "a swing, an arrow, a heal: at the press")
	# Flat against a wall a line has no ground: it is cast all the same, as before.
	var w: WorldData = C.open_world(Vector2i(40, 20))
	for y: int in 5:
		C.wall(w, Vector2i(11, 8 + y))
	var b: Arena = K.kind_arena(w)
	var m: Player = _player(w, "miner", Skills.UPHEAVAL)
	for x: int in 16:
		if Movement.can_stand(w, m.sim_position + Vector2(1, 0)):
			m.teleport(m.sim_position + Vector2(1, 0))
	m.action_target = m.sim_position + Vector2(50, 0)
	check(b.casts.begin(Skills.UPHEAVAL, m, 1) != null and b.casts.begin(Skills.STAR_RAIN, m, 1) == null, "against a wall: cast; stars with nobody marked: not")
