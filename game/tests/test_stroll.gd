extends "res://tests/base_test.gd"
## A walk (Player.wants_stroll): with its key held, or the stick pushed half way, he goes at Config.STROLL_SPEED, no potion makes that quicker and nothing else of him is
## slower; his picture walks; and a torch in hand is thrown by who stands (TorchThrow.wanted).

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")

const TICK: float = 1.0 / 60.0
const HERE: Vector2i = Vector2i(10, 10)


func run() -> Array[String]:
	_check_rule()
	await _check_keys()
	_check_stick()
	_check_torch()
	_check_picture()
	_check_click()
	return failures


func _check_rule() -> void:
	var d: WorldData = C.open_world()
	for way: Vector2i in [Vector2i.RIGHT, Vector2i(1, 1), Vector2i(-1, 1)] as Array[Vector2i]:
		for buff: int in [100, 140] as Array[int]:
			for strolls: bool in [false, true] as Array[bool]:
				var s: PlayerSim = PlayerSim.new()
				s.pos = C.feet(HERE)
				s.vit.buff_pct = buff
				s.vit.buff_ticks = 0 if buff == 100 else 600
				var from: Vector2 = s.pos
				for t: int in 60:
					s.step(d, way, -1, -1, Vector2i.ZERO, TICK, false, false, -1, false, Config.DASH_STAMINA, false, strolls)
				var want: float = Config.STROLL_SPEED if strolls else Config.WALK_SPEED * buff / 100.0
				check_between(s.pos.distance_to(from), want - 0.05, want + 0.05, "%s, %d%%, %s: px a second" % [way, buff, "a walk" if strolls else "a run"])
				check(s.walking, "and he goes")
	var q: PlayerSim = PlayerSim.new()
	q.pos = C.feet(HERE)
	var at: Vector2 = q.pos
	for t: int in Config.DASH_TICKS:
		q.step(d, Vector2i.RIGHT, -1, -1, Vector2i.ZERO, TICK, t == 0, false, -1, false, Config.DASH_STAMINA, false, true)
	check_between(q.pos.x - at.x, 39.9, 40.1, "a dash is as long")


## Shift, as it comes, held or not.
func _check_keys() -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = KEY_SHIFT
	check(InputMap.event_is_action(e, &"walk"), "Shift walks")
	var p: Player = Player.new()
	p.setup(C.open_world(), "paladin", C.feet(HERE))
	p.controls = true
	add_node(p)
	p.set_physics_process(false)
	Input.action_press(&"move_right")
	for held: bool in [false, true, false] as Array[bool]:
		if held:
			Input.action_press(&"walk")
		else:
			Input.action_release(&"walk")
		var from: Vector2 = p.sim_position
		for t: int in 30:
			p._physics_process(TICK)
		var want: float = (Config.STROLL_SPEED if held else Config.WALK_SPEED) / 2.0
		check_between(p.sim_position.distance_to(from), want - 0.05, want + 0.05, "half a second, its key %s" % ("down" if held else "up"))
	Input.action_release(&"move_right")
	await await_frames(1)


func _check_stick() -> void:
	Pad.on = true
	for row: Array in [[0.2, false], [0.34, false], [0.36, true], [0.5, true], [0.69, true], [0.71, false], [1.0, false]] as Array[Array]:
		var far: float = row[0]
		Pad.left = Vector2.from_angle(0.7) * far
		Pad.step(false)
		check_eq(Player.wants_stroll(), row[1], "the stick %.2f of its way" % far)
		check_eq(Pad.move_dir() != Vector2i.ZERO, far >= Pad.STICK_DEAD, "and goes as it did")
	# A thumb moves it from the one place to the other in so many ticks, the smoothest way: on a stick that goes through there he does not walk, and on one that stays there
	# he soon does.
	for row: Array in [[0.0, 1.0, 3], [0.0, 1.0, 8], [-1.0, 1.0, 6], [-1.0, 1.0, 14], [1.0, 0.0, 3], [1.0, 0.0, 8], [0.0, 0.52, 3], [0.0, 0.52, 8], [0.0, 0.52, 20]] as Array[Array]:
		var from: float = row[0]
		var to: float = row[1]
		var ticks: int = row[2]
		var stays: bool = absf(to) > 0.0 and absf(to) < Pad.STROLL_UNDER
		for starts: int in 4:  # where in a tick he begins
			Pad.left = Vector2(from, 0.0)
			for t: int in 3:
				Pad.step(false)
			var wrong: int = 0
			for t: int in ticks + 6:
				var x: float = clampf((t + 1 - starts / 4.0) / ticks, 0.0, 1.0)
				Pad.left = Vector2(lerpf(from, to, x * x * x * (10.0 - 15.0 * x + 6.0 * x * x)), 0.0)
				wrong += int(Pad.move_dir() != Vector2i.ZERO and Player.wants_stroll() != stays)
				Pad.step(false)
			check(wrong <= (2 if stays else 0), "%s, begun %d/4 into a tick: %d ticks at the other pace" % [row, starts, wrong])
	Pad.left = Vector2.ZERO
	Pad.step(false)
	Pad.on = false
	Pad.left = Vector2(0.5, 0.0)
	Pad.step(false)
	check(not Player.wants_stroll(), "a stick nobody plays with")
	Pad.left = Vector2.ZERO
	Pad.step(false)


func _shift(down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _check_torch() -> void:
	check(not TorchThrow.wanted(), "no Shift: no throw")
	_shift(true)
	check(TorchThrow.wanted(), "he stands: Shift throws")
	check(not TorchThrow.wanted(Vector2i.LEFT), "he goes: Shift walks, and the click puts it down")
	var was: Array[InputEvent] = InputMap.action_get_events(&"walk")
	InputMap.action_erase_events(&"walk")
	Input.action_release(&"walk")
	check(TorchThrow.wanted(Vector2i.LEFT), "his walk is on another key: Shift throws as he goes")
	for e: InputEvent in was:
		InputMap.action_add_event(&"walk", e)
	_shift(false)


## From a run into a walk and back, and under a potion (TallGait).
func _check_picture() -> void:
	var g: TallGait = TallGait.new()
	for strolls: bool in [false, true, false, true] as Array[bool]:
		for t: int in 40:
			g.went(Vector2((Config.STROLL_SPEED if strolls else Config.WALK_SPEED) * TICK, 0.0), TICK, Vector2.RIGHT)
		check_eq(g.move, TallSheet.WALK if strolls else TallSheet.RUN, "its picture")
	g = TallGait.new()
	for t: int in 40:
		g.went(Vector2(Config.STROLL_SPEED * TICK, 0.0), TICK, Vector2.RIGHT)
	check_eq(g.move, TallSheet.WALK, "and from a stand")
	# Where it is known that he walks, from his first step on and however fast the screen is; where it is not, soon enough.
	for hz: int in [60, 144] as Array[int]:
		for known: bool in [true, false] as Array[bool]:
			for stands: bool in [false, true] as Array[bool]:
				g = TallGait.new()
				var late: int = 0
				for row: Array in [[Config.WALK_SPEED, 1.0, false], [0.0, 0.5 if stands else 0.0, false], [Config.STROLL_SPEED, 1.0, true]] as Array[Array]:
					var pace: float = row[0]
					var sec: float = row[1]
					var walks: bool = row[2]
					g.strolls = known and walks
					for t: int in int(sec * hz):
						g.went(Vector2(pace / hz, 0.0), 1.0 / hz, Vector2.RIGHT)
						late += int(walks and g.move != TallSheet.WALK)
				check(late == 0 if known else late * 1000 / hz <= 210, "%d pictures a second, %s, %s: %d that run" % [hz, "from a stand" if stands else "from a run",
					"known" if known else "by his speed", late])


## A click on the walk waits only for whom he gets to in that time (HeldBlow.click_waits): half as far.
func _check_click() -> void:
	var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
	var p: Player = Player.new()
	p.local_input = false
	p.setup(a.data, "paladin", C.feet(HERE))
	p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
	p.inventory.select(0)
	add_node(p)
	var reach: float = Combat.attack_of(p, &"sword").reach
	var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(reach + 22.0, 0.0), HereticSim.KNIFE)
	for strolls: bool in [false, true] as Array[bool]:
		p.strolls = strolls
		check_eq(p.held_blow.click_waits(a, p, p.inventory.selected_stack(), Combat.aim_code(Vector2.RIGHT), Aim.feet_cell(foe.pos), Vector2i.RIGHT, HeldBlow.CLICK_TICKS), not strolls,
			"one 22 px out of his reach, he %s" % ("walks" if strolls else "runs"))
