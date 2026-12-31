extends "res://tests/base_test.gd"
## The arrow on the string goes with the mouse until it leaves (DrawAim, --test-draw): each way of it, what it is not for, and in a whole game the arrow
## that flies. A game alone has HELD without the flag.

const C := preload("res://tests/test_combat.gd")
const EAST: Vector2 = Vector2(80, 0)


func run() -> Array[String]:
	_check_at()
	_check_follows()
	_check_others()
	_check_flag()
	await _check_game()
	return failures


func _check_at() -> void:
	var d: DrawAim = DrawAim.new()
	d.from = 250
	check_eq(d.at(250, 60, 20), 250, "off, as every player of a session begins: the press")
	d.follow = DrawAim.Follow.NEAR
	for row: Array in [[4, 4], [60, 26], [200, 218], [240, 240]]:
		var mouse: int = row[0]
		check_eq(d.at(250, mouse, 0), row[1], "near: no further than 45 degrees to either side, over the turn too (%d)" % mouse)
	d.follow = DrawAim.Follow.HELD
	check_eq([d.at(250, 60, DrawAim.HELD_TICKS), d.at(250, 60, DrawAim.HELD_TICKS - 1)], [60, 250], "held: not in its last ticks")


func _man(class_id: String, item: StringName, follow: DrawAim.Follow) -> Player:
	var p: Player = Player.new()
	p.setup(C.open_world(), class_id, Vector2(240, 160))
	p.skills_on = true
	add_node(p)
	p.inventory.clear()
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.select(0)
	p.skills.resource = 100
	p.drawing.follow = follow
	return p


## He presses to the east (`slot`: a skill, or -1 for a plain blow), and the mouse is at `to` from the tick `turns` on: the aim when it lands.
func _landing(p: Player, slot: int, to: Vector2, turns: int = 5) -> int:
	var got: Array[int] = []
	var note: Callable = func(_i: StringName, _a: int, _t: Vector2i) -> void: got.append(p.action_aim)
	p.action_impact.connect(note)
	for t: int in 90:
		p.tick_controls(Vector2i.ZERO, p.sim_position + (to if t >= turns else EAST), true, t == 0 and slot < 0, false, Config.NET_TICK, false, false, false, slot if t == 0 else -1)
		if not got.is_empty():
			break
	p.action_impact.disconnect(note)
	return got[0] if not got.is_empty() else -1


func _code(p: Player, to: Vector2) -> int:
	return Combat.aim_code(p.sim_position + to - Combat.aim_origin(p.sim_position))


func _check_follows() -> void:
	const SOUTH: Vector2 = Vector2(0, 80)
	for row: Array in [[DrawAim.Follow.OFF, false], [DrawAim.Follow.ALL, true], [DrawAim.Follow.HELD, true]]:
		var follow: DrawAim.Follow = row[0]
		var p: Player = _man("archer", &"bow", follow)
		var goes: bool = row[1]
		check_eq(_landing(p, -1, SOUTH), _code(p, SOUTH if goes else EAST), "%s: the arrow leaves for where the mouse is" % DrawAim.Follow.find_key(follow))
		check_eq([p.facing, p.shown.sector], [RigData.Dir.SOUTH, Aim.Sector.SOUTH] if goes else [RigData.Dir.EAST, Aim.Sector.EAST], "and he has turned with it")
	var near: Player = _man("archer", &"bow", DrawAim.Follow.NEAR)
	check_eq(_landing(near, -1, SOUTH), _code(near, EAST) + DrawAim.NEAR_CODES, "near: as far as it goes that way")
	var late: int = Player.impact_tick_of(&"bow", RigData.Anim.BOW) - 3
	var all: Player = _man("archer", &"bow", DrawAim.Follow.ALL)
	var held: Player = _man("archer", &"bow", DrawAim.Follow.HELD)
	check_eq([_landing(all, -1, SOUTH, late), _landing(held, -1, SOUTH, late)], [_code(all, SOUTH), _code(held, EAST)], "a mouse that moves just before it leaves")


## What is no arrow of his aim stays: a sword's blow, the staff's light, the rain where he pointed. The two skills that shoot go too.
func _check_others() -> void:
	const NORTH: Vector2 = Vector2(0, -80)
	for row: Array in [["paladin", &"sword", -1, false], ["miner", &"pickaxe", -1, false], ["cleric", &"holy_light", -1, false], ["archer", &"bow", Skills.Slot.IDENTITY, true],
			["archer", &"bow", Skills.Slot.WEAPON, true]]:
		var class_id: String = row[0]
		var item: StringName = row[1]
		var slot: int = row[2]
		var p: Player = _man(class_id, item, DrawAim.Follow.ALL)
		var goes: bool = row[3]
		check_eq(_landing(p, slot, NORTH), _code(p, NORTH if goes else EAST), "%s, slot %d" % [class_id, slot])
	var bagless: Player = _man("archer", &"log", DrawAim.Follow.ALL)
	check_eq(_landing(bagless, Skills.Slot.IDENTITY, NORTH), _code(bagless, NORTH), "the piercing arrow with something else in hand")
	var rain: Player = _man("archer", &"bow", DrawAim.Follow.ALL)
	_landing(rain, Skills.Slot.SIGNATURE, NORTH)
	check(rain.action_skill == Skills.ARROW_RAIN and rain.action_target.x > rain.sim_position.x + 60.0, "the rain falls where he pointed (%s)" % rain.action_target)
	var shut: Player = _man("archer", &"bow", DrawAim.Follow.ALL)
	shut.tick_controls(Vector2i.ZERO, shut.sim_position + EAST, true, true, false, Config.NET_TICK)
	shut.ui_locked = true
	check_eq(_landing(shut, -1, NORTH, 0), _code(shut, EAST), "a window opened over it: the mouse is the window's")
	var pad: Player = _man("archer", &"bow", DrawAim.Follow.ALL)
	pad.tick_controls(Vector2i.ZERO, pad.sim_position + EAST, true, true, false, Config.NET_TICK)
	Pad.on = true
	check_eq(_landing(pad, -1, NORTH, 0), _code(pad, EAST), "a stick let go: as it was")
	Pad.on = false


func _check_flag() -> void:
	for word: String in ["off", "all", "near", "held"]:
		var o: CliOptions = CliOptions.parse(PackedStringArray(["--test-draw=" + word]))
		check(o.errors.is_empty() and o.test_draw == DrawAim.WORDS[word], "--test-draw=%s" % word)
	check(not CliOptions.parse(PackedStringArray(["--test-draw"])).errors.is_empty() and CliOptions.parse(PackedStringArray([])).test_draw == -1, "nothing else, and without it nobody said")


func _check_game() -> void:
	for word: String in ["", "off", "all"]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		var flags: PackedStringArray = ["--no-save", "--test-no-spawns", "--test-no-creatures"]
		if not word.is_empty():
			flags.append("--test-draw=" + word)
		main.save_flags = CliOptions.parse(flags)
		add_node(main)
		await await_frames(2)
		var p: Player = main.player
		check_eq(p.drawing.follow, DrawAim.WORDS.get(word, DrawAim.Follow.HELD), "a game with '%s'" % word)
		p.inventory.slots[0] = ItemStack.new(&"bow", 1, 0)
		p.inventory.select(0)
		p.test_aim = EAST
		Input.action_press(&"use_item")
		for t: int in 60:  # till a tick has read the press: some pictures may pass with none between
			await tree.physics_frame
			if p.action_anim >= 0:
				break
		Input.action_release(&"use_item")
		p.test_aim = Vector2(0, -80)
		var way: Vector2 = Vector2.ZERO
		for t: int in 90:
			await tree.physics_frame
			var shots: Array[Arena.Shot] = main.arenas[main.current_map].shots if main.arenas.has(main.current_map) else [] as Array[Arena.Shot]
			if not shots.is_empty():
				way = shots[0].dir
				break
		check(way.dot(Vector2.RIGHT if word == "off" else Vector2.UP) > 0.95, "a game with '%s': the arrow flies %s" % [word, way])
		main.get_parent().remove_child(main)
		main.free()
