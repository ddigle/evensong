extends "res://tests/base_test.gd"
## R89 (docs/loop.md B): the controller (core/pad.gd), its events put in as the engine would (Input.parse_input_event), into the real main.tscn
## and the start menu's panels. What is checked: the walk's 8 ways and the prayer's 4, the aim, one action per press of a button and of a
## trigger (which sends an event per move), no pause menu on B, an open window (the frame's steps, clicks, closing; nothing of it reaches the
## world, nor the button that closed it), the settings (picked, swapped, kept in settings.cfg, the keys as before), the words.

const PM := preload("res://tests/test_prayer_main.gd")
const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const TICK: float = 1.0 / 60.0
const A: int = JOY_BUTTON_A
const B: int = JOY_BUTTON_B
const X: int = JOY_BUTTON_X


## Hears every action event the pad makes.
class Ear:
	extends Node
	var heard: Array[String] = []

	func _input(event: InputEvent) -> void:
		var e: InputEventAction = event as InputEventAction
		if e != null:
			heard.append("%s%s" % ["+" if e.pressed else "-", e.action])


func run() -> Array[String]:
	_check_rules()
	_check_words()
	_check_settings_file()
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		_check_turning()
	MapCam.use(MapCam.OLD)
	Pad.on = false
	await _check_main()
	await _check_call_card()
	await _check_title()
	await _check_settings_panel()
	Pad.on = false  # no node hears the mouse here any more
	Pad.binds = Pad.DEFAULTS.duplicate()
	return failures


static func button(b: int, down: bool) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func tap(b: int) -> void:
	button(b, true)
	button(b, false)


static func axis(a: int, v: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = a as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func stick(right: bool, v: Vector2) -> void:
	axis(JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, v.x)
	axis(JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, v.y)


## Key `k` pressed and let go.
static func key_tap(k: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
	Input.flush_buffered_events()


## A hand on the mouse: the controller is put down.
static func mouse() -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.relative = Vector2(9, 0)
	e.screen_relative = Vector2(9, 0)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _check_rules() -> void:
	check_eq(Pad.dir8(Vector2(0.2, 0.1)), Vector2i.ZERO, "a stick at rest")
	for s: int in 8:
		var v: Vector2 = Vector2.from_angle(s * PI / 4.0 + 0.3) * 0.8
		check_eq(Pad.dir8(v), Aim.SECTOR_OFFSETS[s], "8 ways: %s" % Aim.SECTOR_NAMES[s])
	check_eq(Pad.dir4(Vector2(0.6, 0.5)), Vector2i(1, 0), "4 ways: the larger one alone")
	check_eq(Pad.dir4(Vector2(-0.3, -0.7)), Vector2i(0, -1), "4 ways: up")
	# Every action has a button of its own, all of them names a player may pick; the walk has none.
	var seen: Dictionary[String, StringName] = {}
	for row: Array in GameSettings.ACTIONS:
		var action: StringName = row[0]
		var walk: bool = String(action).begins_with("move_") or action == &"walk"
		check_eq(Pad.DEFAULTS.has(action), not walk and not Pad.FIXED.has(action), "%s: %s" % [action, "the stick" if walk else "a button"])
		if walk or Pad.FIXED.has(action):
			continue
		var code: String = Pad.DEFAULTS[action]
		check(not seen.has(code) and Pad.known(code) == code and code != Pad.START, "%s: %s is its own (%s)" % [action, code, seen.get(code, &"")])
		seen[code] = action
	check_eq(Pad.known("b:99") + Pad.known("rubbish") + Pad.known("t:0"), "", "a settings file edited by hand: no such button")
	# The window's steps: a grid with a wider row over it.
	var grid: Array[Rect2i] = [Rect2i(0, 0, 40, 18), Rect2i(44, 0, 40, 18)]
	for y: int in 2:
		for x: int in 4:
			grid.append(Rect2i(x * 21, 30 + y * 21, 18, 18))
	check_eq(Hud.nearest(grid, grid[2], Vector2i(0, -1)), grid[0], "up from the first slot: the entry over it")
	check_eq(Hud.nearest(grid, grid[5], Vector2i(0, -1)), grid[1], "up from the last: the other")
	check_eq(Hud.nearest(grid, grid[2], Vector2i(1, 0)), grid[3], "right: the next slot")
	check_eq(Hud.nearest(grid, grid[2], Vector2i(0, 1)), grid[6], "down: the one under it")
	check_eq(Hud.nearest(grid, grid[2], Vector2i(-1, 0)), Rect2i(), "left at the edge: stays")


## Every text that names the mouse or the keyboard reads without them once the controller is in hand, and still fits where it is one line.
func _check_words() -> void:
	var texts: Array[String] = []
	var consts: Dictionary = (load("res://ui/names_ko.gd") as Script).get_script_constant_map()
	for key: Variant in consts:
		_strings(consts[key], texts)
	Pad.on = true
	Pad._said.clear()
	var left: PackedStringArray = []
	var n: int = 0
	for t: String in texts:
		var said: String = Pad.words(t.format(NamesKo.facts()))
		n += 1 if said != t.format(NamesKo.facts()) else 0
		for word: String in ["클릭", "마우스", "가리킨", "Enter", "Shift", " 키를", " 키로"]:
			if said.contains(word) and left.size() < 8:
				left.append(said)
	check(n > 15 and left.is_empty(), "with the controller in hand no text names the mouse or a key (%d changed): %s" % [n, "\n".join(left)])
	check_eq(GameSettings.action_label(&"interact"), "A", "the prompts name its buttons")
	check_eq(NamesKo.prayer_answer(), "스틱으로 답하세요", "the prayer's answer is the stick's")
	check(Pad.words(NamesKo.NEXT_PLACE_BENCH).contains("땅에 RT로"), "the bench goes down ON the ground: %s" % Pad.words(NamesKo.NEXT_PLACE_BENCH))
	for line: String in [NamesKo.NEXT_PLACE_BENCH, NamesKo.NEXT_PLACE.format({"what": "성물 제작대를"})]:
		check(UiText.width(line) <= 240, "%s: %d px" % [Pad.words(line), UiText.width(line)])
	Pad.on = false
	check_eq(Pad.words(NamesKo.NEXT_PLACE_BENCH), NamesKo.NEXT_PLACE_BENCH, "the mouse in hand: as it was")
	check_eq(GameSettings.action_label(&"interact"), "F", "and the keys")


static func _strings(v: Variant, out: Array[String]) -> void:
	if v is String:
		out.append(v)
	elif v is Dictionary:
		var d: Dictionary = v
		for k: Variant in d:
			_strings(d[k], out)
	elif v is Array:
		var a: Array = v
		for e: Variant in a:
			_strings(e, out)
	elif v is PackedStringArray:
		var p: PackedStringArray = v
		for e: String in p:
			out.append(e)


## The settings file and what GameSettings keeps beside it: a later run with the same process id would read them.
static func _forget(path: String) -> void:
	for end: String in ["", ".bak", ".broken", ".tmp"]:
		DirAccess.remove_absolute(path + end)


func _check_settings_file() -> void:
	var path: String = ProjectSettings.globalize_path("user://test_pad_%d.cfg" % OS.get_process_id())
	_forget(path)
	var s: GameSettings = GameSettings.load_from(path)
	check_eq(s.bind_pad(&"dash", "b:0"), &"interact", "dash on A: the two swap")
	check_eq(s.pad_binds()[&"interact"], "b:1", "interact took B")
	s.save()
	var back: GameSettings = GameSettings.load_from(path)
	check_eq(back.pad_binds(), s.pad_binds(), "read back")
	check(back.keys.is_empty(), "the keys are the project's still")
	back.bind_pad(&"dash", "b:1")
	check(back.pad.is_empty(), "swapped back: nothing to keep")
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("pad", "dash", "b:0")
	cfg.set_value("pad", "interact", "b:0")
	cfg.set_value("pad", "use_item", "nonsense")
	cfg.set_value("pad", "move_up", "b:3")
	cfg.save(path)
	var binds: Dictionary[StringName, String] = GameSettings.load_from(path).pad_binds()
	var seen: Dictionary[String, bool] = {}
	for action: StringName in binds:
		seen[binds[action]] = true
	check(seen.size() == binds.size() and not binds.has(&"move_up") and binds[&"use_item"] == "t:5", "a file edited by hand: one button, one action")
	_forget(path)


## "왼쪽 스틱으로 돌아서기": the button held and the left stick alone, pushed another way in the middle of a blow, in a dash or on the walk.
func _check_turning() -> void:
	var said: String = "turned" if MapCam.now.turns != 0 else "old"
	for item: StringName in [&"sword", &"bow"] as Array[StringName]:
		for tick: int in [1, 20, 46]:
			var p: Player = _fighter(item)
			_hold(p, Vector2.ZERO)
			var first: Vector2 = Combat.aim_vector(p.action_aim)
			check(p.action_anim >= 0 and first.dot(Vector2(p.looks())) > 0.0, "%s, %s: at rest he strikes ahead" % [said, item])
			var push: Vector2 = -MapCam.now.in_picture(first).normalized()
			while p.action_tick < tick:
				_hold(p, Vector2.ZERO)
			_hold(p, push)
			check(Combat.aim_vector(p.action_aim).dot(first) > 0.99, "%s, %s: the blow begun goes on its way" % [said, item])
			var was: int = p.action_tick
			while p.action_anim >= 0 and p.action_tick >= was:
				was = p.action_tick
				_hold(p, push)
			for i: int in 3:
				if p.action_anim < 0:
					_hold(p, push)
			check(p.action_anim >= 0 and Combat.aim_vector(p.action_aim).dot(first) < -0.9, "%s, %s: pushed back at tick %d, the next goes back" % [said, item, tick])
			_away(p)
	var d: Player = _fighter(&"sword")
	Pad.left = Vector2.LEFT
	d.begin_tick()
	d.tick_controls(Player.read_input(), Pad.aim_point(d), Pad.aiming(), true, true, TICK, true)
	check(d.vitals.dashing(), "%s: the dash" % said)
	for i: int in 30:
		if d.action_anim < 0:
			_hold(d, Vector2.LEFT)
	check(d.action_anim >= 0 and MapCam.now.in_picture(Combat.aim_vector(d.action_aim)).x < -0.9, "%s: out of a dash to the left he strikes left" % said)
	_away(d)
	var r: Player = _fighter(&"sword")
	Pad.right = Vector2.RIGHT
	Pad._turned = true
	Pad.aim_point(r)
	Pad.right = Vector2.ZERO
	var aimed: Vector2 = Pad.aim_point(r) - r.sim_position
	Pad.left = Vector2.LEFT
	check_eq(Pad.aim_point(r) - r.sim_position, aimed, "%s: who aimed with the right stick keeps that aim" % said)
	_away(r)


func _fighter(item: StringName) -> Player:
	Pad.on = true  # no main here whose Pad would hear the events
	Pad._aim = Vector2.ZERO
	Pad.left = Vector2.ZERO
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(Vector2i(40, 30)), "paladin" if item == &"sword" else "archer", C.feet(Vector2i(20, 15)))
	add_node(p)
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.selected = 0
	var a: Arena = K.kind_arena(p.data)
	for x: int in [-40, 0]:  # all round him, and round where a dash to the left ends: a held blow waits for somebody to meet
		for way: Vector2i in Aim.SECTOR_OFFSETS:
			a.spawn_heretic(p.sim_position + MapCam.now.on_map(Vector2(x, 0)) + Vector2(way).normalized() * 18.0, &"knife")
	p.arena_provider = func() -> Arena: return a
	return p


## A tick of his with the use button held and the left stick at `push`.
func _hold(p: Player, push: Vector2) -> void:
	Pad.left = push
	p.begin_tick()
	p.tick_controls(Player.read_input(), Pad.aim_point(p), Pad.aiming(), false, true, TICK)


func _away(p: Player) -> void:
	Pad.left = Vector2.ZERO
	Pad._aim = Vector2.ZERO
	p.get_parent().remove_child(p)
	p.free()


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	# The settings walked through below are read and written: not the person's own.
	var kept: String = ProjectSettings.globalize_path("user://test_pad_%d_main" % OS.get_process_id())
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village", "--save-dir=" + kept]))
	add_node(main)
	await await_frames(2)
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	var ear: Ear = add_node(Ear.new()) as Ear
	mouse()
	check(not Pad.on and Player.read_input() == Vector2i.ZERO, "at first: the keyboard")
	# The walk and the aim.
	axis(JOY_AXIS_LEFT_X, 0.1)
	check(not Pad.on, "a trembling stick leaves the mouse in hand")
	stick(false, Vector2(0.7, 0.7))
	check(Pad.on and Player.read_input() == Vector2i(1, 1), "the left stick walks, 8 ways (%s)" % Player.read_input())
	check_eq(Player.read_input(true), Vector2i(1, 0) if Pad.left.x > Pad.left.y else Vector2i(0, 1), "a prayer's answer: one way")
	stick(false, Vector2.ZERO)
	check_eq(Player.read_input(), Vector2i.ZERO, "let go: he stands")
	p.inventory.select(5)
	p.facing = RigData.Dir.EAST
	check(not p.mouse_aiming(), "the right stick at rest: no aim held")
	check_eq(Aim.target_cell(p.sim_position, Aim.sector(p.mouse_world() - p.sim_position)), Aim.feet_cell(p.sim_position) + Vector2i(1, 0),
		"and the tile ahead is the target")
	stick(true, Vector2(0.0, -1.0))
	check(p.mouse_aiming(), "the right stick aims")
	check_eq(p.mouse_world() - p.sim_position, Vector2(0, -Pad.AIM_FAR_PX), "a full tilt: as far as it goes")
	stick(true, Vector2.ZERO)
	check_eq((p.mouse_world() - p.sim_position).normalized(), Vector2(0, -1), "let go: the aim stays")
	for way3: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)] as Array[Vector2]:
		stick(true, way3.normalized())
		p.mouse_world()
		stick(true, Vector2.ZERO)  # its two axes come back one after the other
		check((p.mouse_world() - p.sim_position).normalized().distance_to(way3.normalized()) < 0.01, "let go of a diagonal: it stays (%s)" % way3)
	# At rest with a potion in hand: whoever stands beside him is nearer than he is himself (the heal's pick), each way.
	Pad._aim = Vector2.ZERO
	for dir: int in [RigData.Dir.EAST, RigData.Dir.WEST, RigData.Dir.NORTH, RigData.Dir.SOUTH]:
		p.facing = dir
		var friend: Vector2 = Combat.body_centre(p.sim_position + Vector2(PlayerSim.facing_vector(dir)) * 22.0)  # as Skills.cursor_distance measures
		check(p.mouse_world().distance_to(friend) < Skills.cursor_distance(p, p.mouse_world()), "at rest a potion goes to the one beside him (%d)" % dir)
	# The snare takes the creature the stick points at, however far it is pushed (its point lies past the reach at a full tilt).
	var herd: Creatures = main.arenas[Config.MAP_SURFACE].herd
	var fox: CreatureSim = herd.spawn(&"lamp_fox", p.sim_position)
	for way2: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, -1)] as Array[Vector2]:
		for px: float in [20.0, 38.0]:
			fox.pos = p.sim_position + way2.normalized() * px
			for tilt: float in [0.5, 1.0]:
				stick(true, way2.normalized() * tilt)
				check_eq(Capture.target_along(herd, p.sim_position, p.mouse_world()), fox, "the snare: %s, %d px off, tilt %.1f" % [way2, px, tilt])
	herd.list.erase(fox)
	stick(true, Vector2.ZERO)
	# A skill held back (SkillAim): its button keeps it, the right stick moves its place, and it goes there when the button comes up.
	SkillAim.on = true
	p.local_input = true
	p.skills.choice = Skills.JUDGEMENT
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	for i: int in 6:
		await tree.physics_frame
	check(p.aim.skill(p) == Skills.JUDGEMENT and not Skills.busy(p), "held: aimed, nothing cast")
	stick(true, Vector2(0.5, 0.0))
	await tree.physics_frame
	var place: Vector2 = Skills.point_for(p, Skills.JUDGEMENT, p.skill_mouse(Skills.Slot.CHOICE, p.mouse_world()))
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	for i: int in 3:
		await tree.physics_frame
	check(Skills.busy(p) and p.action_target == place and place.x > p.sim_position.x, "let go: cast where the stick had it (%s, %s)" % [p.action_target, place])
	while p.action_anim >= 0:
		await tree.physics_frame
	# The thumb off the stick while he walks the other way, for the button: there it still goes, and as far (test_pad_thumb).
	SkillAim.on = false
	p.skills.cooldowns.fill(0)
	stick(true, Vector2.RIGHT)
	for i: int in 8:
		await tree.physics_frame
	stick(false, Vector2.LEFT)
	stick(true, Vector2(0.5, 0.0))
	await tree.physics_frame
	stick(true, Vector2.ZERO)
	for i: int in 8:
		await tree.physics_frame
	check(p.walking and Pad._aim == Vector2.ZERO and p.mouse_world().x < p.sim_position.x, "the stick let go: his blows go the way he walks")
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	for i: int in 2:
		await tree.physics_frame
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	stick(false, Vector2.ZERO)
	check(Skills.busy(p) and p.action_target.distance_to(Skills.reach_point(p.data, p.sim_position, p.sim_position + Vector2(96, 0), 96.0)) < 4.0,
		"a skill where the stick was, as far as the ground lets it (%s from %s)" % [p.action_target, p.sim_position])
	while p.action_anim >= 0:
		await tree.physics_frame
	SkillAim.on = true
	# The keys: each its own slot; a dash with one down, and what is held shows one light at its place.
	p.skills.cooldowns.fill(0)
	p.skills.resource = Skills.signature_cost("paladin")
	for key: Array in [[&"skill_3", Skills.Slot.CHOICE], [&"skill_signature", Skills.Slot.SIGNATURE]]:
		var name_: StringName = key[0]
		Input.action_press(name_)
		for i: int in 3:
			await tree.physics_frame
		check_eq([p.aim.slot, Skills.busy(p)], [key[1], false], "%s down: its slot is held" % name_)
		p.vitals.stamina = Config.DASH_STAMINA
		p.vitals.dash_cooldown = 0
		Input.action_press(&"dash")
		await tree.physics_frame
		await tree.physics_frame
		Input.action_release(&"dash")
		check(p.aim.slot < 0 and p.vitals.dashing(), "%s: a dash calls it off" % name_)
		Input.action_release(name_)
		for i: int in Config.DASH_TICKS + Config.INPUT_BUFFER_TICKS:
			await tree.physics_frame
			check(p.action_anim < 0, "%s: and nothing goes when it comes up" % name_)
	SkillAim.on = false
	p.local_input = false
	p.skills.choice = &""
	p.skills.start_cooldown(Skills.Slot.CHOICE, 0)
	p.inventory.select(Config.START_WEAPON_SLOT)
	Main.give_start_weapon(p, true)
	# Playing's most common press: weapon in hand, the right stick at rest or barely out. The blow and the tile he works on are both the stick's way.
	Pad._aim = Vector2.ZERO
	for way: Array in [[RigData.Dir.EAST, Vector2i(1, 0)], [RigData.Dir.WEST, Vector2i(-1, 0)], [RigData.Dir.NORTH, Vector2i(0, -1)], [RigData.Dir.SOUTH, Vector2i(0, 1)]]:
		p.facing = way[0]
		var ahead: Vector2i = way[1]
		p.make_frame(Vector2i.ZERO, p.mouse_world(), false, false, false)
		check_eq(p.aim_cell, Aim.feet_cell(p.sim_position) + ahead, "armed, at rest: the tile ahead (%s)" % ahead)
		# A skill placed on the point (the smallest circle: the cleric's burst, 24 px) takes in whoever stands beside him that way.
		for off: float in [16.0, 22.0]:
			check(p.mouse_world().distance_to(p.sim_position + Vector2(ahead) * off) <= 24.0, "and one %d px off is in a placed skill's circle (%s)" % [off, ahead])
	for i: int in 8:
		var to: Vector2i = Aim.SECTOR_OFFSETS[i]
		stick(true, Vector2(to).normalized() * (Pad.STICK_DEAD + 0.02))
		p.make_frame(Vector2i.ZERO, p.mouse_world(), true, false, false)
		check_eq(p.aim_cell, Aim.feet_cell(p.sim_position) + to, "armed, barely out: the tile that way (%s)" % to)
		check_eq(Aim.sector(p.mouse_world() - Combat.aim_origin(p.sim_position)), i, "and the blow (%s)" % to)
	stick(true, Vector2(1.0, 0.0))
	check_eq(Combat.aim_code(p.mouse_world() - Combat.aim_origin(p.sim_position)), 0, "with the weapon in hand the blow goes exactly the stick's way")
	# On every map's picture, however deep its ground: the way it is seen to go is the stick's; as far over the ground each way; the tile the stick's.
	var cam: MapCam = MapCam.now
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.CAVE] as Array[MapCam]:
		MapCam.now = look
		var off: float = 0.0
		for i: int in 32:
			var push: Vector2 = Vector2.from_angle(TAU * i / 32.0)
			stick(true, push)
			var over: Vector2 = p.mouse_world() - Combat.aim_origin(p.sim_position)
			off = maxf(off, absf(rad_to_deg(Ground3D.on_screen(over).angle_to(push))))
			check(absf(over.length() - Pad.AIM_FAR_PX) < 0.01, "a full tilt goes as far each way (%d: %s)" % [i, over])
			if i % 4 == 0:
				p.make_frame(Vector2i.ZERO, p.mouse_world(), true, false, false)
				check_eq(p.aim_cell, Aim.feet_cell(p.sim_position) + Aim.SECTOR_OFFSETS[i / 4], "and the tile is the stick's (%d)" % i)
		check(off < 0.1, "tilt %.1f: the blow is seen to go the stick's way (%.2f degrees off)" % [look.tilt, off])
	MapCam.now = cam
	stick(true, Vector2.ZERO)
	# So with another class's weapon (the merchant sells the bow to anybody).
	Pad._aim = Vector2.ZERO
	p.facing = RigData.Dir.EAST
	var other: StringName = &"holy_light" if p.class_id() != "cleric" else &"bow"
	var was: ItemStack = p.inventory.slots[p.inventory.selected]
	p.inventory.slots[p.inventory.selected] = ItemStack.new(other, 1, 0)
	check_eq(Combat.aim_code(p.mouse_world() - Combat.aim_origin(p.sim_position)), 0, "another class's weapon in hand: straight ahead too")
	p.inventory.slots[p.inventory.selected] = was
	# Buttons: one action each, the trigger once however many events it sends, no pause menu on B.
	ear.heard.clear()
	tap(B)
	check_eq(ear.heard, ["+dash", "-dash"] as Array[String], "B: the dash")
	check(not main.pause_menu.is_open(), "and no pause menu (Godot's ui_cancel is B too)")
	ear.heard.clear()
	for v: float in [0.2, 0.6, 0.8, 1.0, 0.4, 0.45, 0.9, 0.1]:
		axis(JOY_AXIS_TRIGGER_LEFT, v)
	check_eq(ear.heard, ["+demolish", "-demolish"] as Array[String], "the left trigger: once a pull")
	check(Input.is_action_pressed(&"use_item") == false, "nothing held")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check(Input.is_action_pressed(&"use_item"), "the right trigger held: the use is held")
	# An open window: the hold ends, the frame stands on the slot in hand, the world hears nothing.
	p.inventory.select(3)
	tap(JOY_BUTTON_BACK)
	await await_frames(2)
	check(main.hud.open and not Input.is_action_pressed(&"use_item"), "View opens the bag; the held trigger lets go of the world")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check_eq(main.hud.slot_at(main.hud.pad_at), p.inventory.selected, "the frame on the slot in hand")
	stick(false, Vector2(1.0, 0.0))
	check_eq(Player.read_input(), Vector2i.ZERO, "the stick walks in the window, not in the world")
	await await_frames(2)
	stick(false, Vector2.ZERO)
	check_eq(main.hud.slot_at(main.hud.pad_at), p.inventory.selected + 1, "one step to the right")
	await await_frames(2)
	ear.heard.clear()
	var target: int = main.hud.slot_at(main.hud.pad_at)
	tap(A)
	check_eq(p.inventory.selected, target, "A clicks it: in hand")
	check(ear.heard.is_empty(), "and the world hears no F")
	button(JOY_BUTTON_DPAD_UP, true)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_UP, false)
	await await_frames(2)
	check_eq(main.hud.slot_at(main.hud.pad_at), p.inventory.hotbar_size + target, "the cross: the bag's row over the hotbar")
	check_eq(main.hud.hovered_slot(), main.hud.slot_at(main.hud.pad_at), "the card tells of it")
	button(B, true)
	await await_frames(2)
	check(not main.hud.open and not main.pause_menu.is_open(), "B closes the bag and no more")
	check(not Input.is_action_pressed(&"dash") and Pad.held_back(), "and does not dash while it is held")
	button(B, false)
	await await_frames(2)
	check(not Pad.held_back() and main.hud.pad_at == Hud.NOWHERE, "let go: the world again")
	# The shop's selling and the crafting list go by the same steps and clicks.
	p.inventory.clear()
	p.inventory.add(&"stone_a", 6)
	# Opened with the stick still held from walking up: the frame stays on the row the panel picked, till the stick is let go and pushed again
	# (one row here: a step down is the hotbar).
	stick(false, Vector2(0, 1))
	await await_frames(2)
	main.toggle_hand()
	var picked: int = main.hud.crafting.selected
	await await_frames(3)
	check(main.crafting_open() and main.hud.crafting.row_at(main.hud.pad_at) == picked, "the stick held from before is no step")
	stick(false, Vector2.ZERO)
	await await_frames(2)
	stick(false, Vector2(0, 1))
	await await_frames(2)
	check(main.hud.crafting.row_at(main.hud.pad_at) != picked, "pushed again it is")
	stick(false, Vector2.ZERO)
	await await_frames(2)
	# Y keeps the framed recipe on the screen and lets it go; not where the player put a window's own button on Y (it closes the panel).
	var kept_one: Crafting.Recipe = main.hud.crafting.selected_recipe()
	check_eq(main.hud.crafting.pin_hint(), "%s: 재료 메모" % Pad.label(Pad.PIN), "the header names Y")
	ear.heard.clear()
	tap(JOY_BUTTON_Y)
	check(main.hud.pinned == kept_one and kept_one != null and ear.heard.is_empty(), "Y: kept, and the world hears no skill")
	check_eq(main.hud.crafting.pin_hint(), "%s: 메모 끄기" % Pad.label(Pad.PIN), "the header: how it goes")
	tap(JOY_BUTTON_Y)
	check(main.hud.pinned == null and main.crafting_open(), "again: kept no more, the panel stays")
	var c_was: String = Pad.binds[&"craft_hand"]
	Pad.binds[&"craft_hand"] = Pad.PIN
	check(main.hud.crafting.pin_hint().is_empty(), "Y opens and closes the hand panel now: the header offers nothing")
	tap(JOY_BUTTON_Y)
	await await_frames(2)
	check(main.hud.pinned == null and not main.crafting_open(), "and it closes it")
	Pad.binds[&"craft_hand"] = c_was
	main.toggle_hand()
	await await_frames(2)
	var l_was: String = Pad.binds[&"collection"]
	Pad.binds[&"collection"] = Pad.PIN
	main.hud.crafting.selected = 0
	check(not main.hud.crafting.pin_hint().is_empty(), "the collection on Y closes no crafting panel: Y keeps there")
	tap(JOY_BUTTON_Y)
	await await_frames(2)
	check(main.hud.pinned != null and main.crafting_open() and not main.collection_open(), "and it does")
	main.hud._pin(null)
	Pad.binds[&"collection"] = l_was
	main.close_crafting()
	# In the chest Y stows what is alike (Main.chest_stow), and the header names it; not where Y closes the chest.
	var by: Rect2i = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i(-1, -2), Config.CHEST_FOOTPRINT)
	main.world.data.put_placeable(by, WorldData.PLACEABLE_CHEST)
	main.world.data.chest_at(by.position).slots[0] = ItemStack.new(&"planks", 1, 0)
	p.inventory.slots[p.inventory.hotbar_size] = ItemStack.new(&"planks", 4, 0)
	main.open_chest(by)
	check(main.chest_open() and main.hud.chest.told() == "%s: 같은 것 넣기" % Pad.label(Pad.PIN), "the chest's header names Y: %s" % main.hud.chest.told())
	tap(JOY_BUTTON_Y)
	check(main.chest_open() and main.world.data.chest_at(by.position).slots[0].count == 5 and p.inventory.count_of(&"planks") == 0, "Y: the planks beside the planks")
	# LT there: what the frame is on is to stay, and Y leaves it.
	p.inventory.slots[p.inventory.hotbar_size] = ItemStack.new(&"planks", 4, 0)
	main.hud.pad_enter()
	main.hud._pad_stand(Hud._target_at(main.hud.pad_targets(), Vector2(Hud.slot_origin(p.inventory.hotbar_size, p.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5)))
	check(main.hud.card_now().says("%s: 가방에 남겨 두기" % Pad.label(Pad.MARK)), "the card names LT")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(main.hud.chest.stays == ([&"planks"] as Array[StringName]), "LT: the planks are to stay: %s" % [main.hud.chest.stays])
	tap(JOY_BUTTON_Y)
	check_eq(p.inventory.count_of(&"planks"), 4, "Y leaves them")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(main.hud.chest.stays.is_empty() and main.chest_open(), "LT again: no longer")
	var bag_was: String = Pad.binds[&"toggle_inventory"]
	Pad.binds[&"toggle_inventory"] = Pad.MARK
	check(not Pad.can_mark() and not main.hud.card_now().says(NamesKo.hint("pad_stay")), "LT opens and closes the bag now: the card offers nothing")
	Pad.binds[&"toggle_inventory"] = Pad.PIN
	check_eq(main.hud.chest.told(), ChestPanel.SHARED, "Y opens and closes the bag now: the header offers nothing")
	p.inventory.slots[p.inventory.hotbar_size] = ItemStack.new(&"planks", 4, 0)
	tap(JOY_BUTTON_Y)
	check(not main.chest_open() and p.inventory.count_of(&"planks") == 4, "and Y closes the chest, putting nothing in")
	Pad.binds[&"toggle_inventory"] = bag_was
	main.close_chest()
	main.world.data.put_placeable(by, WorldData.PLACEABLE_NONE)
	main.world.data.chests.erase(by.position)
	main.toggle_hand()
	await await_frames(2)
	if check(main.crafting_open(), "the hand's recipes open"):
		var rows: int = main.hud.crafting.recipes.size()
		main.hud.crafting.selected = 0
		main.hud.pad_leave()
		await await_frames(2)
		for i: int in rows - 1:
			main.hud.pad_step(Vector2i(0, 1))
		check_eq(main.hud.crafting.selected, rows - 1, "down the whole list (%d rows), scrolled or not" % rows)
		for i: int in rows - 1:
			main.hud.pad_step(Vector2i(0, -1))
		check_eq(main.hud.crafting.selected, 0, "and up again")
		var axe_row: int = -1
		for i: int in rows:
			if main.hud.crafting.recipes[i].output == Forest.AXE:
				axe_row = i
		for i: int in axe_row:
			main.hud.pad_step(Vector2i(0, 1))
		tap(A)
		await await_frames(2)
		check_eq(p.inventory.count_of(Forest.AXE), 1, "A makes the selected one")
		var made: String = NamesKo.hint("craft")
		check(main.hud.card_now().says(made), "the recipe's card says A makes it")
		main.hud.pad_at = Vector2(Hud.slot_origin(p.inventory.size() - 1, p.inventory.hotbar_size, main.hud.view_size())) + Vector2.ONE * 4.0
		main.hud.hover_at(main.hud.pad_at)
		check(main.hud.hovered_slot() == p.inventory.size() - 1 and main.hud.card_now() != null and not main.hud.card_now().says(made),
			"not with the frame on an empty bag slot: A is that slot's there")
		tap(B)
		await await_frames(2)
		check(not main.crafting_open(), "B closes it")
	# The armour slot beside the hotbar, with the bag alone and with the merchant's window open.
	for shopping: bool in [false, true]:
		p.inventory.clear()
		p.inventory.armor = ItemStack.new(&"armor_t1", 1, 0, 100)
		if shopping:
			main.shop_on = true
			p.teleport(Arena.spawn_feet(Merchant.tile_of(main.world.data) + Vector2i(0, 1)))
			main.open_shop(Merchant.tile_of(main.world.data))
		else:
			tap(JOY_BUTTON_BACK)
		await await_frames(2)
		if check(main.hud.open and main.shop_open() == shopping, "the bag is open (the merchant's too: %s)" % shopping):
			main.hud.pad_at = Vector2(Hud.armor_slot_origin(p.inventory.hotbar_size, main.hud.view_size())) + Vector2.ONE * 8.0
			check(p.inventory.armor != null, "worn")
			tap(A)
			check(p.inventory.armor == null and p.inventory.free_slots() == p.inventory.slots.size() - 1, "A takes it off into the bag")
			if not shopping:
				var lies: int = p.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null)
				main.hud.pad_at = Vector2(Hud.slot_origin(lies, p.inventory.hotbar_size, main.hud.view_size())) + Vector2.ONE * 8.0
				tap(JOY_BUTTON_X)
				check(p.inventory.armor != null and p.inventory.stack_at(lies) == null, "X puts it on where it lies")
				check(NamesKo.hint("wear").contains("Shift") and Pad.words(NamesKo.hint("wear")) == "X: 입기", "its words: %s" % Pad.words(NamesKo.hint("wear")))
		tap(B)
		await await_frames(2)
	await _check_sweep_buttons(main)
	# A tap of the cross over within one drawn frame is a step too, and two of them two.
	p.inventory.clear()
	tap(JOY_BUTTON_BACK)
	await await_frames(2)
	var at_first: int = main.hud.slot_at(main.hud.pad_at)
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_DPAD_RIGHT)
	check_eq(main.hud.slot_at(main.hud.pad_at), at_first + 2, "two short taps, two slots")
	# The frame reaches the skill row, whose cards say what the skills do; a press there does nothing.
	var held_before: PackedStringArray = [p.inventory.describe()]
	for i: int in 30:
		if main.hud.skill_slot_at(main.hud.pad_at) == 0:
			break
		tap(JOY_BUTTON_DPAD_RIGHT if main.hud.slot_at(main.hud.pad_at) % p.inventory.hotbar_size < p.inventory.hotbar_size - 1 else JOY_BUTTON_DPAD_DOWN)
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(main.hud.skill_slot_at(main.hud.pad_at) >= 0 and main.hud.card_now() != null, "the frame stands on a skill: its card (%s)" % main.hud.pad_at)
	tap(A)
	check(held_before == PackedStringArray([p.inventory.describe()]) and p.action_anim < 0, "A there: nothing")
	main.hud.pad_at = Vector2(Hud.slot_origin(at_first + 2, p.inventory.hotbar_size, main.hud.view_size())) + Vector2.ONE * 8.0
	# A thumb rolling over: the second pressed before the first is let go. One step each.
	button(JOY_BUTTON_DPAD_RIGHT, true)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_LEFT, true)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_RIGHT, false)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_LEFT, false)
	await await_frames(2)
	check_eq(main.hud.slot_at(main.hud.pad_at), at_first + 2, "right and left, rolled: one each")
	button(JOY_BUTTON_DPAD_LEFT, true)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_UP, true)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_UP, false)
	await await_frames(2)
	button(JOY_BUTTON_DPAD_LEFT, false)
	await await_frames(2)
	check_eq(main.hud.slot_at(main.hud.pad_at) % p.inventory.hotbar_size, at_first + 1, "left, a tap up, left still held: no third step")
	tap(B)
	await await_frames(2)
	# The bag's card tells of the button that puts the stack down (MARK: the cross walks the slots), and it does, any slot of the bag.
	p.inventory.clear()
	p.inventory.add(&"stone_a", 6)
	p.inventory.select(0)
	tap(JOY_BUTTON_BACK)
	await await_frames(2)
	var card: String = str(main.hud.card_now().blocks) if main.hud.card_now() != null else ""
	check(main.hud.slot_at(main.hud.pad_at) == 0 and card.contains("LT: 내려놓기") and not card.contains("십자"), "the bag's card: LT puts it down (%s)" % card)
	p.inventory.slots[9] = ItemStack.new(&"stone_a", 4, 0)
	main.hud.pad_at = Vector2(Hud.slot_origin(9, p.inventory.hotbar_size, main.hud.view_size())) + Vector2(9, 9)
	var lying: int = main.world.data.drops.size()
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await await_frames(2)
	check(p.inventory.stack_at(9) == null and p.inventory.count_of(&"stone_a") == 6 and main.world.data.drops.size() == lying + 1, "LT in the bag: the framed stack goes down, not the one in hand")
	check(main.hud.open and not Input.is_action_pressed(&"demolish"), "the bag stays open, nothing is taken down behind it")
	main.hud.hover_at(main.hud.pad_at)
	# Y: half of it, each time half of what is left.
	p.inventory.slots[9] = ItemStack.new(&"stone_a", 5, 0)
	await await_frames(2)
	check(str(main.hud.card_now().blocks).contains("LT: 내려놓기 · Y: 반"), "its card tells of half (%s)" % [main.hud.card_now().blocks])
	for left: int in [2, 1, 0]:
		tap(JOY_BUTTON_Y)
		await await_frames(2)
		var of: ItemStack = p.inventory.stack_at(9)
		check_eq(of.count if of != null else 0, left, "Y in the bag: %d stay" % left)
		if left == 1:
			check(str(main.hud.card_now().blocks).contains("LT: 내려놓기") and not str(main.hud.card_now().blocks).contains("Y: 반"), "one has no half")
	check(p.inventory.count_of(&"stone_a") == 6 and main.hud.open, "nothing of the one in hand, and the bag stays open")
	p.inventory.slots[9] = ItemStack.new(&"stone_a", 5, 0)
	var bag_on: String = Pad.binds[&"toggle_inventory"]
	Pad.binds[&"toggle_inventory"] = Pad.PIN
	check(not Pad.can_halve() and Pad.can_drop() and not str(main.hud.card_now().blocks).contains(": 반"), "Y opens and closes the bag now: no word of half")
	Pad.binds[&"toggle_inventory"] = bag_on
	for rune: int in 2:  # what is inscribed never goes down: its card offers nothing
		var sword: ItemStack = ItemStack.new(&"sword", 1, 0)
		sword.rune = rune
		p.inventory.slots[9] = sword
		await await_frames(2)
		check_eq(str(main.hud.card_now().blocks).contains("LT: 내려놓기"), rune == 0, "a sword with rune %d" % rune)
	p.inventory.slots[9] = null
	# Down with the bag open: it closes over the prompt, and A held gives up, as that says.
	p.vitals.life = Vitals.Life.DOWN
	p.vitals.life_ticks = 0
	main._check_crafting()
	check(not main.hud.open, "the bag closes: it lay over the prompt")
	button(A, true)
	check(Input.is_action_pressed(&"interact"), "down with the bag open: A is held for the world")
	button(A, false)
	check(not Input.is_action_pressed(&"interact"), "and let go")
	p.vitals.life = Vitals.Life.ALIVE
	tap(B)
	await await_frames(2)
	check(not main.hud.open, "up again: still closed")
	# Start is Esc; the pause menu is Godot's: cross, A, B.
	var shaken: Array[Vector3] = []
	Rumble.hand = func(weak: float, strong: float, sec: float) -> void: shaken.append(Vector3(weak, strong, sec))
	Rumble.still()
	shaken.clear()
	Rumble.feel(Rumble.Motor.TAKEN, 1.0)
	tap(JOY_BUTTON_START)
	await await_frames(2)
	check(main.pause_menu.is_open(), "Start: the pause menu")
	check(shaken.size() == 2 and shaken[0].y == 1.0 and shaken[1] == Vector3.ZERO, "the controller is still at once (%s)" % [shaken])
	var at: Control = main.get_viewport().gui_get_focus_owner()
	check(at != null and at == main.pause_menu._resume, "the first button has the focus")
	tap(JOY_BUTTON_DPAD_DOWN)
	await await_frames(2)
	at = main.get_viewport().gui_get_focus_owner()
	check(at is Button and at != main.pause_menu._resume and main.pause_menu.is_ancestor_of(at), "the cross goes on to the next (%s)" % at)
	for i: int in 6:
		if at is Button and (at as Button).text == "설정":
			break
		tap(JOY_BUTTON_DPAD_DOWN)
		await await_frames(2)
		at = main.get_viewport().gui_get_focus_owner()
	tap(A)
	await await_frames(3)
	check(main.pause_menu._settings.is_visible_in_tree(), "A presses it: the settings")
	at = main.get_viewport().gui_get_focus_owner()
	check(at != null and main.pause_menu._settings.is_ancestor_of(at), "and the focus is in them (%s)" % at)
	await _walk_settings(main.pause_menu._settings)
	tap(B)
	await await_frames(2)
	check(main.pause_menu.is_open() and not main.pause_menu._settings.visible, "B: back to the menu's buttons")
	ear.heard.clear()
	tap(B)
	await await_frames(2)
	check(not main.pause_menu.is_open() and ear.heard.is_empty(), "B: back to the game, with no dash")
	# The way into a session: what a client sends is read from the same walk and aim (SessionBots.keyboard's calls).
	stick(false, Vector2(-1.0, 0.0))
	stick(true, Vector2(0.0, 1.0))
	check(Player.read_input(false) == Vector2i(-1, 0) and p.mouse_aiming() and p.mouse_world().y > p.sim_position.y, "a session's keys: the sticks")
	stick(false, Vector2.ZERO)
	stick(true, Vector2.ZERO)
	# The mouse again.
	button(X, true)
	shaken.clear()
	Rumble.feel(Rumble.Motor.TAKEN, 1.0)
	mouse()
	check(not Pad.on and not Input.is_action_pressed(&"skill_1"), "a hand on the mouse: the controller lets go of everything")
	check(shaken.size() == 2 and shaken[1] == Vector3.ZERO, "and shakes no more (%s)" % [shaken])
	Rumble.hand = Callable()
	button(X, false)
	mouse()
	main.get_parent().remove_child(main)
	main.free()
	_forget(GameSettings.file_for(kept))
	DirAccess.remove_absolute(kept)
	ear.get_parent().remove_child(ear)
	ear.free()


## In the open settings: a row of the list reached with the cross, A begins to pick (and is not taken as the pick), X is the pick.
func _walk_settings(panel: SettingsPanel) -> void:
	check(panel.pad_list, "its list is the controller's")
	var row: Button = panel._rows[&"dash"]
	for i: int in 40:
		if panel.get_viewport().gui_get_focus_owner() == row:
			break
		tap(JOY_BUTTON_DPAD_DOWN)
		await await_frames(1)
		var here: Control = panel.get_viewport().gui_get_focus_owner()
		if here is Button and row.get_parent().is_ancestor_of(here) and here.global_position.x > row.global_position.x:
			tap(JOY_BUTTON_DPAD_LEFT)  # the list's other column
			await await_frames(1)
	if not check(panel.get_viewport().gui_get_focus_owner() == row, "the cross reaches 대시's button (at %s)" % panel.get_viewport().gui_get_focus_owner()):
		return
	tap(A)
	await await_frames(2)
	check(panel._waiting == &"dash" and row.text == "...", "A: a new button is asked for (%s)" % row.text)
	tap(X)
	await await_frames(2)
	check(panel._waiting.is_empty() and row.text == "X" and panel._rows[&"skill_1"].text == "B", "X is the pick: swapped with the first skill")
	panel._reset_keys()
	check(InputMap.event_is_action(_a_event(), &"ui_accept") and row.text == "B", "기본 키로: A still presses the menus' buttons")


static func _a_event() -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_A
	e.pressed = true
	return e


## The card of a boss's call says what A does, but not with the pad on an empty slot of the bag: A is the slot's there (Hud._by_the_pad).
func _check_call_card() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns"]))
	add_node(main)
	await await_frames(2)
	main._start_altar2(CliOptions.parse(PackedStringArray(["--altar2=call"])))
	var inv: Inventory = main.player.inventory
	main.open_crafting(Crafting.station_of_kind_near(main.current_world().data, main.player.sim_position, Crafting.RELIC))
	var panel: CraftingPanel = main.hud.crafting
	panel.selected = panel.recipes.find(Crafting.recipe(Config.CALL_LEADER))
	main.hud.hover_at(Hud.NOWHERE)
	if check(main.crafting_open() and panel.selected >= 0 and main.hud.card_now().says(NamesKo.hint("call")), "setup: the leader can be called, its card says how"):
		main.hud.hover_at(Vector2(Hud.slot_origin(inv.size() - 1, inv.hotbar_size, main.hud.view_size())) + Vector2(8, 8))
		Pad.on = false
		check(inv.stack_at(inv.size() - 1) == null and main.hud.card_now().says(NamesKo.hint("call")), "the mouse on an empty slot: still")
		Pad.on = true
		check(not main.hud.card_now().says(NamesKo.hint("call")), "the pad there: no")
	Pad.on = false
	main.queue_free()
	await await_frames(1)


## The start menu: the first button has the focus, the cross and A go on, B back.
func _check_title() -> void:
	TitleMenu._booted = true
	var menu: TitleMenu = TitleMenu.new()
	menu.options_override = CliOptions.parse(PackedStringArray(["--title", "--save-dir=" + ProjectSettings.globalize_path("user://test_pad_%d" % OS.get_process_id())]))
	add_node(menu)
	await await_frames(3)
	var first: Control = menu.get_viewport().gui_get_focus_owner()
	check(first is Button and menu.is_ancestor_of(first), "the start menu: a button has the focus (%s)" % first)
	tap(JOY_BUTTON_DPAD_DOWN)
	await await_frames(2)
	check(menu.get_viewport().gui_get_focus_owner() != first, "the cross moves on")
	tap(JOY_BUTTON_DPAD_UP)
	await await_frames(2)
	tap(A)
	await await_frames(3)
	check(menu.screen != TitleMenu.Screen.MAIN, "A: 시작하기")
	tap(B)
	await await_frames(3)
	check(menu.screen == TitleMenu.Screen.MAIN, "B: back")
	# A new character and a new world without a keyboard: a free name is there already.
	menu.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	await await_frames(3)
	check_eq(menu._char_name.text, "캐릭터1", "a name to go on with")
	check(menu.create_character() and menu.picked_character == "캐릭터1", "and it is taken")
	menu.show_screen(TitleMenu.Screen.NEW_WORLD)
	await await_frames(3)
	check_eq(menu._world_name.text, "월드1", "the world's too")
	# Gone from the field and back by the cross: it takes the next key at once.
	tap(JOY_BUTTON_DPAD_DOWN)
	await await_frames(3)
	tap(JOY_BUTTON_DPAD_UP)
	await await_frames(3)
	check(menu.get_viewport().gui_get_focus_owner() == menu._world_name and menu._world_name.is_editing(), "back on the name: it is being written")
	# More saves than the list shows: the cross still reaches every button under it, and the join screen's too.
	var made: PackedStringArray = []
	for i: int in 9:
		for path: String in [menu.store.character_path("p%d" % i), menu.store.world_path("p%d" % i)]:
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			FileAccess.open(path, FileAccess.WRITE).store_string("x")
			made.append(path)
	menu.settings.addresses = PackedStringArray(["10.0.0.1:1", "10.0.0.2:2", "10.0.0.3:3"])
	for s: TitleMenu.Screen in [TitleMenu.Screen.CHARACTERS, TitleMenu.Screen.NEW_CHARACTER, TitleMenu.Screen.WORLDS, TitleMenu.Screen.JOIN] as Array[TitleMenu.Screen]:
		menu.show_screen(s)
		await await_frames(4)
		var missed: PackedStringArray = await _never_reached(menu, s)
		check(missed.is_empty(), "screen %d: the cross reaches all of it (not: %s)" % [s, ", ".join(missed)])
	for path: String in made:
		DirAccess.remove_absolute(path)
	mouse()
	menu.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	await await_frames(3)
	check(menu._char_name.text.is_empty() and menu._char_name.is_editing(), "with the mouse and keyboard: empty, to be typed")
	# The arrows go through the fields though they are written in at once, and one Esc goes back.
	menu.show_screen(TitleMenu.Screen.NEW_WORLD)
	await await_frames(3)
	var walked: PackedStringArray = []
	for key: Key in [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_UP]:
		key_tap(key)
		await await_frames(3)
		var now: Control = menu.get_viewport().gui_get_focus_owner()
		walked.append("seed" if now == menu._world_seed else "name" if now == menu._world_name else now.get_class())
	check_eq(walked, PackedStringArray(["seed", "Button", "seed", "name"]), "down to the buttons and up again")
	key_tap(KEY_ESCAPE)
	await await_frames(3)
	check(menu.screen == TitleMenu.Screen.WORLDS, "one Esc: back")
	menu.get_parent().remove_child(menu)
	menu.free()


## At the merchant's Y shows what of all that was picked up goes, and again sells it (Main.shop_sweep); another button between them undoes the first. LT: what
## the frame is on is to stay. Not where Y closes the window.
func _check_sweep_buttons(main: Main) -> void:
	var p: Player = main.player
	p.inventory.clear()
	p.inventory.add(&"log", 6)
	p.inventory.add(&"wild_buff", 2)
	p.teleport(Arena.spawn_feet(Merchant.tile_of(main.world.data) + Vector2i(0, 1)))
	main.open_shop(Merchant.tile_of(main.world.data))
	await await_frames(2)
	var panel: ShopPanel = main.hud.shop
	check_eq(panel.strip_told()[1], "Y: 주운 것 팔기 +16닢", "the strip names Y")
	tap(JOY_BUTTON_Y)
	check(panel.armed != null and p.inventory.count_of(&"log") == 6, "Y shows it, and sells nothing")
	check_eq(panel.strip_told()[1], "한 번 더 Y: 모두 팔기 +16닢", "Y again")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(panel.armed == null, "another button: undone")
	main.hud.pad_enter()
	main.hud._pad_stand(Hud._target_at(main.hud.pad_targets(), Vector2(Hud.slot_origin(1, p.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5)))
	check(main.hud.card_now().says("%s: 가방에 남겨 두기" % Pad.label(Pad.MARK)), "the card names LT")
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(main.hud.chest.stays == ([&"wild_buff"] as Array[StringName]), "LT: the herbs are to stay")
	tap(JOY_BUTTON_Y)
	tap(JOY_BUTTON_Y)
	check_eq([p.inventory.count_of(&"log"), p.inventory.count_of(&"wild_buff"), p.inventory.count_of(ItemDB.MONEY)], [0, 2, 12], "Y twice: the logs are sold")
	main.hud.chest.stays = []
	var bag_was: String = Pad.binds[&"toggle_inventory"]
	Pad.binds[&"toggle_inventory"] = Pad.PIN
	check_eq(panel.strip_told()[1], "", "Y opens and closes the bag now: the strip offers nothing")
	tap(JOY_BUTTON_Y)
	check(not main.shop_open() and p.inventory.count_of(&"wild_buff") == 2, "and Y closes the window, selling nothing")
	Pad.binds[&"toggle_inventory"] = bag_was
	main.close_shop()
	await await_frames(2)



## The buttons of screen `s` that no way of the cross from its first focus leads to.
func _never_reached(menu: TitleMenu, s: TitleMenu.Screen) -> PackedStringArray:
	var seen: Array[Control] = [menu.get_viewport().gui_get_focus_owner()]
	var next: int = 0
	while next < seen.size():
		var from: Control = seen[next]
		next += 1
		for side: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT] as Array[JoyButton]:
			from.grab_focus()
			await await_frames(1)
			tap(side)
			await await_frames(1)
			var to: Control = menu.get_viewport().gui_get_focus_owner()
			if to != null and not seen.has(to):
				seen.append(to)
	var out: PackedStringArray = []
	for n: Node in menu._screens[s].find_children("*", "Button", true, false):
		var b: Button = n as Button
		if b.is_visible_in_tree() and not b.disabled and not seen.has(b):
			out.append(b.text)
	return out


func _check_settings_panel() -> void:
	var path: String = ProjectSettings.globalize_path("user://test_pad_%d.cfg" % OS.get_process_id())
	_forget(path)
	var s: GameSettings = GameSettings.load_from(path)
	var pad: Pad = add_node(Pad.new()) as Pad
	axis(JOY_AXIS_LEFT_X, 0.9)
	axis(JOY_AXIS_LEFT_X, 0.0)
	var panel: SettingsPanel = add_node(SettingsPanel.new(s)) as SettingsPanel
	await await_frames(2)
	check(panel.pad_list and panel._rows[&"dash"].text == "B" and panel._rows[&"move_up"].disabled, "opened with the controller: its buttons")
	panel._pick(&"dash")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check(panel._rows[&"dash"].text == "RT" and panel._rows[&"use_item"].text == "B", "a trigger picked: swapped with 공격·사용")
	check_eq(Pad.binds[&"dash"], "t:5", "at once")
	panel._pick(&"dash")
	tap(JOY_BUTTON_START)
	check_eq(panel._rows[&"dash"].text, "RT", "Start: as it was")
	# In a running game Pad turns Start into ui_cancel first.
	panel._pick(&"dash")
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	Input.flush_buffered_events()
	check(panel._waiting.is_empty() and panel.is_visible_in_tree(), "there too: as it was, and the settings stay open")
	# The texts follow a new button at once; a key in the middle of a diagonal walk does not lose an axis.
	var line: String = Pad.words("빈 땅을 클릭해 놓기")
	s.bind_pad(&"use_item", "b:9")
	s.apply()
	check(line != Pad.words("빈 땅을 클릭해 놓기") and Pad.words("빈 땅을 클릭해 놓기").contains("LB"), "the new button in the texts")
	s.bind_pad(&"use_item", "b:1")
	s.apply()
	stick(false, Vector2(0.7, 0.7))
	mouse()
	# loop 12-24: with the keyboard and mouse the texts name use_item's own key; a panel's click stays a click.
	var j: InputEventKey = InputEventKey.new()
	j.physical_keycode = KEY_J
	s.bind(&"use_item", j)
	s.apply()
	check_eq(Pad.words("빈 땅을 클릭해 놓기"), "빈 땅에 J 키로 놓기", "use on J: the texts say so")
	check_eq(Pad.words("갑옷을 손에 들고 클릭하면 입습니다."), "갑옷을 손에 들고 J 키로 입습니다.", "the armour's too")
	check_eq(Pad.words("입고 있습니다 · 클릭하면 벗습니다"), "입고 있습니다 · 클릭하면 벗습니다", "a panel's click is the mouse's still")
	for line2: String in [NamesKo.NEXT_PLACE_BENCH, NamesKo.NEXT_PLACE_BENCH_OPEN, NamesKo.NEXT_PLACE, NamesKo.NEXT_PLACE_OPEN]:
		check(Pad.words(line2).contains("J 키로"), "%s names the key" % line2)
	var right_click: InputEventMouseButton = InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	s.bind(&"use_item", right_click)
	s.apply()
	check_eq(Pad.words(Pad.words("클릭으로 쓰는 물건이 아닙니다")), "우클릭으로 쓰는 물건이 아닙니다", "changed once, however often it is read")
	# The others the texts name, on a mouse button: no "키" after it.
	s.bind(&"interact", right_click)
	s.apply()
	var out_of: String = NamesKo.refusal(Skills.WHY_PRAYING)
	check_eq(Pad.words(Pad.words(out_of)), "기도 중입니다 · 우클릭으로 나갑니다", "interact on the right button")
	check_eq(Pad.words(NamesKo.refusal(AltarMove.WHY_HOLD)), "우클릭을 더 길게 누르세요", "held")
	GameSettings.new().apply()
	check_eq(Pad.words("빈 땅을 클릭해 놓기"), "빈 땅을 클릭해 놓기", "back on the left button")
	# The cross's names end in a consonant: "십자왼을", "십자왼으로".
	var cross: GameSettings = GameSettings.new()
	cross.bind_pad(&"use_item", "b:13")
	cross.apply()
	tap(JOY_BUTTON_LEFT_STICK)
	check_eq(Pad.words("갑옷을 손에 들고 클릭하면 입습니다."), "갑옷을 손에 들고 십자왼을 누르면 입습니다.", "use on the cross's left")
	for held_text: String in [NamesKo.refusal(AltarMove.WHY_HOLD), NamesKo.refusal(Prayer.WHY_REVIVE)]:
		check(Pad.words(held_text).contains("A를") and not Pad.words(held_text).contains("키"), "a button is no key: %s" % Pad.words(held_text))
	check_eq(Pad.words("빈 땅을 클릭해 놓기"), "빈 땅에 십자왼으로 놓기", "and by it")
	mouse()
	s.apply()
	axis(JOY_AXIS_LEFT_X, 0.72)
	check_eq(Pad.move_dir(), Vector2i(1, 1), "back on the stick: still diagonal")
	stick(false, Vector2.ZERO)
	check(panel._rows[&"drop"].text == "가방: LT" and panel._rows[&"drop"].disabled and UiText.width(panel._rows[&"drop"].text) <= SettingsPanel.KEY_WIDTH - 6,
		"putting down: the bag's own button, not to be picked (%d px)" % UiText.width(panel._rows[&"drop"].text))
	check_eq(panel._rows[&"drink_heal"].text, "십자밑", "the drink key's")
	panel._toggle_list()
	check(panel._rows[&"dash"].text == "Space" and not panel._rows[&"move_up"].disabled, "the other list: the keys as before")
	check(not panel._list.text.is_empty() and FileAccess.get_file_as_string(path).contains("[pad]"), "kept in the settings file")
	panel._reset_keys()
	check_eq(Pad.binds, Pad.DEFAULTS, "기본 키로: both lists")
	var wide: float = 0.0
	for row: Array in Pad.BUTTONS:
		var name: String = row[1]
		wide = maxf(wide, UiText.width(name))
	check(wide <= SettingsPanel.KEY_WIDTH - 6, "the longest button's name fits its key (%d px)" % wide)
	panel.get_parent().remove_child(panel)
	panel.free()
	pad.get_parent().remove_child(pad)
	pad.free()
	_forget(path)
