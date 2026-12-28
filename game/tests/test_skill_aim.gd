extends "res://tests/base_test.gd"
## docs/design/combat.md "겨누어 보기": off (as it comes) a skill's key goes at the press, not a tick later. On, a skill with a place on the ground waits
## for its key to come up, shows the very place its cast then takes, and is called off by a dash, a window, a fall: then nothing goes.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

var _nodes: Array[Node] = []
var _down: bool = false


func run() -> Array[String]:
	var was: bool = SkillAim.on
	SkillAim.on = false
	_check_off()
	SkillAim.on = true
	_check_hold()
	_check_called_off()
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
		"another map": func(p: Player) -> void: p.setup(p.data, "paladin", p.sim_position),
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
