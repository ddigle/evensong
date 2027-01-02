class_name PadHands
extends RefCounted
## A soak's bot with a controller in its hands (tools/soak.gd --soak-pad): what NetBot.step wants done becomes sticks and buttons of a joypad,
## as events, and nothing else reaches the game: whatever a player cannot do with the controller alone, this one cannot either.

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
const CROSS: Array[JoyButton] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const SKILLS: Array[JoyButton] = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]
## A window's place not reached in this many steps is given up (counted in `lost`).
const STEPS_MAX: int = 60

var main: Main
## Buttons still to press, one every other tick: a JoyButton, or [what, number, shift] = a window's place to go to and click ("row", "entry", "slot",
## "chest", "armor", "hotbar").
var todo: Array = []
var taps: int = 0
var lost: Dictionary[String, int] = {}
var _held: Dictionary[int, bool] = {}
var _steps: int = 0
var _axes: Dictionary[int, float] = {}


func _init(p_main: Main) -> void:
	main = p_main


## Whether the hands are busy: the bot waits.
func busy() -> bool:
	return not todo.is_empty() or _held.size() > (1 if _held.has(JOY_BUTTON_A) else 0)


## One tick of what is still to do.
func step() -> void:
	var let_go: bool = false
	for b: int in _held.keys():
		_button(b, false)
		let_go = true
	if let_go or todo.is_empty():
		return
	if todo[0] is Array:
		var want: Array = todo[0]
		var next: int = _toward(str(want[0]), int(str(want[1])))
		_steps += 1
		if next == -2 or _steps > STEPS_MAX:
			lost[want[0]] = lost.get(want[0], 0) + 1
			print("EVENSONG_SOAK pad cannot reach %s %s after %d steps: bag=%s crafting=%s rows=%d shop=%s chest=%s at=%s" % [want[0], want[1], _steps,
				main.hud.open, main.crafting_open(), main.hud.crafting.recipes.size(), main.shop_open(), main.chest_open(), main.hud.pad_at])
		elif next >= 0:
			_press(next)
			return
		elif want[0] != "hotbar":
			var shift: bool = want[2]
			_press(JOY_BUTTON_X if shift else JOY_BUTTON_A)
		_steps = 0
		todo.pop_front()
		return
	var b: int = todo.pop_front()
	_press(b)


## The button that brings the frame nearer to place `n` of `what`: -1 it is there, -2 there is no way.
func _toward(what: String, n: int) -> int:
	var hud: Hud = main.hud
	if what == "hotbar":
		if hud.open or main.crafting_open() or main.shop_open() or main.chest_open():
			return JOY_BUTTON_B  # the bag left open
		var at: int = main.player.inventory.selected
		if at == n:
			return -1
		var size: int = main.player.inventory.hotbar_size
		return JOY_BUTTON_DPAD_RIGHT if posmod(n - at, size) <= size / 2 else JOY_BUTTON_DPAD_LEFT
	if not (hud.open or main.crafting_open() or main.shop_open() or main.chest_open()) or hud.pad_at == Hud.NOWHERE:
		return -2
	if _is(what, n, hud.pad_at):
		return -1
	if what == "row" and hud.crafting.row_at(hud.pad_at) >= 0:
		return JOY_BUTTON_DPAD_DOWN if n > hud.crafting.selected else JOY_BUTTON_DPAD_UP
	# The shortest way over the window's places, by the steps the cross takes.
	var all: Array[Rect2i] = hud.pad_targets()
	var from: Rect2i = Rect2i()
	for r: Rect2i in all:
		if Rect2(r).has_point(hud.pad_at):
			from = r
	if not from.has_area():
		return -2
	var first: Dictionary[Rect2i, int] = {from: -1}
	var queue: Array[Rect2i] = [from]
	while not queue.is_empty():
		var r: Rect2i = queue.pop_front()
		var there: Vector2 = Rect2(r).get_center()
		if r != from and (_is(what, n, there) or what == "row" and hud.crafting.row_at(there) >= 0):
			return first[r]
		for d: int in 4:
			var to: Rect2i = Hud.nearest(all, r, DIRS[d])
			if to.has_area() and not first.has(to):
				first[to] = CROSS[d] if r == from else first[r]
				queue.append(to)
	return -2


func _is(what: String, n: int, at: Vector2) -> bool:
	var hud: Hud = main.hud
	match what:
		"row":
			return main.crafting_open() and hud.crafting.row_at(at) == n
		"entry":
			return main.shop_open() and hud.shop.entry_at(at) == n
		"chest":
			return main.chest_open() and hud.chest.chest_slot_at(at) == n
		"slot":
			return hud.slot_at(at) == n
		"armor":
			return Rect2(Rect2i(Hud.armor_slot_origin(main.player.inventory.hotbar_size, hud.view_size()), Vector2i(Hud.SLOT, Hud.SLOT))).has_point(at)
	return false


## What the bot wants this tick, by hand.
func act(a: NetBot.Action) -> void:
	_stick(JOY_AXIS_LEFT_X, walked(a.dir, main.player.prayer_role == Prayer.Role.PRAYING))
	var aim: Vector2 = Vector2.ZERO
	if a.aiming or a.use_held or a.use_pressed or a.op != null and a.op.op == NetProtocol.Op.PICKUP:
		var armed: bool = Pad._armed(main.player)
		var d: Vector2 = a.mouse - Pad._aim_from(main.player)
		if d.length() < Pad.AIM_ARMED_PX:
			d = a.mouse - main.player.sim_position  # a tile beside him: the way he pushes the stick is from his feet, weapon in hand or not
		var near: float = Pad.AIM_ARMED_PX if armed else Pad.AIM_NEAR_PX
		var slot: int = a.skill_slot if a.skill_slot >= 0 else 0 if a.skill else -1
		aim = pushed(d) * lerpf(Pad.STICK_DEAD + 0.01, 1.0, tilt(d.length(), near, Skills.slot_skill(main.player, slot) if slot >= 0 else &""))
	_stick(JOY_AXIS_RIGHT_X, aim)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if a.use_held or a.use_pressed else 0.0)
	if a.interact != _held.has(JOY_BUTTON_A):
		_button(JOY_BUTTON_A, a.interact)
	if a.dash:
		todo.append(JOY_BUTTON_B)
	if a.skill:
		todo.append(SKILLS[0])
	if a.skill_slot >= 0:
		todo.append(SKILLS[a.skill_slot])
	if a.demolish:
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	else:
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	if a.f_tap or a.op != null and a.op.op == NetProtocol.Op.PICKUP:
		todo.append(JOY_BUTTON_A)
	if a.op != null and a.op.op == NetProtocol.Op.SELECT:
		todo.append(["hotbar", a.op.slot, false])
	if a.tab:
		var open: bool = main.hud.open or main.crafting_open() or main.shop_open() or main.chest_open()
		todo.append(JOY_BUTTON_B if open else JOY_BUTTON_BACK)
	for row: Array in [["row", main.bot_row(a.craft_row, a.craft), false], ["slot", a.store_slot, false], ["chest", a.take_slot, false], ["entry", a.buy_entry, false],
			["slot", a.sell_slot, a.sell_all]]:
		var n: int = row[1]
		if n >= 0:
			todo.append(row)
	if a.unequip:
		todo.append(["armor", 0, false])
	if not todo.is_empty():
		_stick(JOY_AXIS_LEFT_X, Vector2.ZERO)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func _press(b: int) -> void:
	taps += 1
	_button(b, true)


func _button(b: int, down: bool) -> void:
	if down:
		_held[b] = true
	else:
		_held.erase(b)
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## How the left stick is pushed for `dir`, one of the map's eight ways: as his picture lies (the other way round from Player.read_input), but a prayer's
## answer is the arrow itself.
static func walked(dir: Vector2i, answers: bool) -> Vector2:
	return (Vector2(dir) if answers else MapCam.now.in_picture(Vector2(dir))).normalized()


## How far (0..1) it is tilted that points `px` off, from `near` on, for skill `id`: the whole tilt is as far as that goes. Who goes from a whole tilt to a skill of a
## longer reach lets the stick back a little, and where that is Pad.SPRING_FALL or more in SPRING_TICKS the game takes it for a stick let go and keeps the whole tilt:
## an arrow rain on one 104 to 116 px off comes down at its far end.
static func tilt(px: float, near: float, id: StringName) -> float:
	return clampf((px - near) / (Pad.far(id) - near), 0.0, 1.0)


## How a stick is pushed (length 1) that is to point `way` over the ground: the other way round from Pad.aim_point.
static func pushed(way: Vector2) -> Vector2:
	return Ground3D.on_screen(MapCam.now.in_picture(way)).normalized()


func _stick(x: int, v: Vector2) -> void:
	_axis(x, v.x)
	_axis(x + 1, v.y)


func _axis(axis: int, v: float) -> void:
	if _axes.get(axis, 0.0) == v:
		return
	_axes[axis] = v
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()
