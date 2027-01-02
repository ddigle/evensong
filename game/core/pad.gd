class_name Pad
extends Node
## 게임패드 (R89, docs/loop.md B): a game controller plays the game through the same input actions as the keyboard and the mouse. Input and
## screen only: nothing here is saved with a world, sent to a host or changes a rule.
##
## One node (Main and the start menu add one each) reads the raw controller events first (_input) and turns them into the actions of
## GameSettings.ACTIONS (an InputEventAction per press and release: polled and event code both see it), by `binds` (the settings' own table,
## GameSettings.pad). It takes the raw event away then, or Godot's own ui_* buttons (B = ui_cancel) would open the pause menu on a dash. A
## trigger is a button here: pressed past PRESS, let go under RELEASE.
##
##   the world        left stick = walk (8 ways), right stick = aim (its tilt is how far a thrown or placed skill goes); with the right stick
##                    at rest the aim is the last one, or straight ahead once the player walked on
##   an open window   (the bag, a station, the chest, the shop, the collection) left stick or cross = the next place that takes a click
##                    (Hud.pad_targets, a gold frame), A = click, X = Shift+click, B = close, Y in a crafting window = keep the recipe
##                    on the screen (PIN), in the chest = stow what is alike, LT there = what the frame is on is to stay (MARK), at the merchant's likewise (Y = sell all that was picked up), in the bag
##                    alone = it goes down on the ground (Y = half of it), in a crafting window = the next station within reach;
##                    the player stands still meanwhile, and a button held as the window closes does nothing until it is let go
##   menus of buttons (the start menu, the pause menu, the settings) Godot's own focus: cross or left stick, A, B
##
## `on`: the last input was the controller's: the prompts and cards name its buttons (GameSettings.action_label, words) and the mouse
## pointer hides. A key or a mouse move turns it off.

## [code, label]: the buttons a player may pick, "b:<JoyButton>" or a trigger "t:<JoyAxis>". Xbox names (PROVISIONAL: text only, no new art;
## a PlayStation or Switch pad sends the same codes by place).
const BUTTONS: Array[Array] = [
	["b:0", "A"], ["b:1", "B"], ["b:2", "X"], ["b:3", "Y"], ["b:9", "LB"], ["b:10", "RB"], ["t:4", "LT"], ["t:5", "RT"],
	["b:7", "L3"], ["b:8", "R3"], ["b:4", "View"], ["b:11", "십자위"], ["b:12", "십자밑"], ["b:13", "십자왼"], ["b:14", "십자오"],
]
## The walk's label.
const STICK: String = "스틱"
const STICK_HALF: String = "스틱 반"
## Start, like Esc: the pause menu (never picked).
const START: String = "b:6"
## PROVISIONAL (R89): in the crafting panel, keeps the framed recipe on the screen (Hud.pin_row); the way of WORDS' A and X: a window's own button.
const PIN: String = "b:3"
## PROVISIONAL (not in the docs): in the chest, what the frame is on is to stay in the bag when PIN stows, or no longer (Main.chest_stay): the button
## that is the right click in the world (demolish), as the mouse's right click does it. In the bag alone it puts what the frame is on down (Main.drop_slot):
## with the cross's lower button given to the drink key (● R124, ○) that has no button in the world, nor one to pick (FIXED).
const MARK: String = "t:4"
## PROVISIONAL (not in the docs): the first layout. Moving and aiming are the sticks'.
const DEFAULTS: Dictionary[StringName, String] = {
	&"use_item": "t:5", &"demolish": "t:4", &"interact": "b:0", &"dash": "b:1", &"skill_1": "b:2", &"skill_2": "b:3", &"skill_3": "b:9",
	&"skill_signature": "b:10", &"toggle_inventory": "b:4", &"craft_hand": "b:8", &"collection": "b:7", &"hotbar_prev": "b:13",
	&"hotbar_next": "b:14", &"hotbar_swap": "b:11", &"drink_heal": "b:12",
}
## The actions whose button is a window's own, not to be picked: the bag's.
const FIXED: Dictionary[StringName, String] = {&"drop": MARK}
const FIXED_IN: String = "가방: "
## PROVISIONAL: a stick counts past this share of its way; a trigger is pressed past PRESS and let go under RELEASE.
const STICK_DEAD: float = 0.35
const PRESS: float = 0.5
const RELEASE: float = 0.3
## PROVISIONAL: the left stick under this share of its way walks, and from there on it runs (Player.wants_stroll).
const STROLL_UNDER: float = 0.7
## PROVISIONAL (by sums, a thumb that moves it in 2 to 14 ticks): but only once it moves by no more than this share of its way a tick. Pushed out to the rim, turned round or let
## go it goes through there, and for 1 to 3 ticks he walked.
const STROLL_RESTS: float = 0.1
## PROVISIONAL: how far (world px) a full tilt of the right stick aims (a thrown bottle flies Config.THROW_RANGE_PX), and the least (the stick
## at rest aims this far straight ahead).
const AIM_FAR_PX: float = 112.0
const AIM_NEAR_PX: float = 32.0
## PROVISIONAL: past this share of that way a torch in hand is thrown where it points, and under it put down beside him (TorchThrow.wanted).
const OUT_TILT: float = 0.5
## PROVISIONAL: the least with a weapon in hand. It counts from 14 px over the feet (_aim_from), so a skill placed up there still takes in one
## close by; with a potion or a snare in hand that would be his own figure.
const AIM_ARMED_PX: float = 20.0
## "엄지를 떼고 누르는 스킬" (docs/design/combat.md): the thumb that aims is the one that presses X and Y. For so many ticks after the right stick was let go
## a skill, and nothing else, still goes where it pointed, though he walks. PROVISIONAL: half a second.
const KEPT_TICKS: int = 30
## PROVISIONAL: a stick let go springs back within so many ticks, and how little it leans the while is no aim: what it leant before is. While it is still out
## that is a fall of SPRING_FALL of its way; and a hand that holds it still trembles by SPRING_SLACK.
const SPRING_TICKS: int = 5
const SPRING_FALL: float = 0.2
const SPRING_SLACK: float = 0.05
## PROVISIONAL: a mouse moved this far (screen px, one event) takes over from the controller. Its own trembling does not.
const MOUSE_PX: float = 3.0
## IMPL: the most texts `words` keeps.
const SAID_MAX: int = 400
## PROVISIONAL: in a window, a held direction goes on after REPEAT_FIRST_MS, then every REPEAT_MS.
const REPEAT_FIRST_MS: int = 350
const REPEAT_MS: int = 110

## The last input came from a controller.
static var on: bool = false
## The controller of the last event, its sticks as they stand.
static var device: int = 0
static var left: Vector2 = Vector2.ZERO
static var right: Vector2 = Vector2.ZERO
## How far the left one was out a tick ago, and whether he walked (strolls).
static var _was_out: float = 0.0
static var _strolled: bool = false
## The sticks as last heard, also while the keyboard is in hand (an event tells of one axis alone).
var _heard: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
## action -> code (GameSettings.apply; the defaults without a settings file).
static var binds: Dictionary[StringName, String] = DEFAULTS.duplicate()
## The aim's offset from the player's feet with the stick out, kept until he walks (ZERO = straight ahead).
static var _aim: Vector2 = Vector2.ZERO  # the way (length 1), zero = straight ahead
static var _tilt: float = 0.0  # 0..1, from the least distance to AIM_FAR_PX
static var _turned: bool = false  # `right` has a new value that _aim has not (_take_aim)
static var _tick: int = 0  # his ticks (step)
static var _leans: PackedVector2Array = []  # how the stick stood in the last SPRING_TICKS, the newest last; none once it is let go
static var _leant_at: PackedInt32Array = []
static var _kept: Vector2 = Vector2.ZERO  # the way it had when it was let go, for _kept_left ticks more
static var _kept_left: int = 0
## A window takes the controller now (every frame, _process), or a button pressed while it did is still down.
static var _held_back: bool = false
var _was_menu: bool = false

## The node that says what is open (Main; null in the start menu, whose windows are all Godot's).
var main: Main = null
var _down: Dictionary[String, bool] = {}
## Codes pressed while a window was open: they do nothing in the world until let go.
var _hushed: Dictionary[String, bool] = {}
## Actions this node holds down.
var _pressed: Dictionary[StringName, bool] = {}
var _step_dir: Vector2i = Vector2i.ZERO
var _step_at: int = 0
var _was_window: bool = false
var _was_on: bool = false
## The left stick was held as a window opened (he walked up to it): no step in it until the stick is let go.
var _stick_from_before: bool = false


func _init(p_main: Main = null) -> void:
	main = p_main
	name = &"Pad"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_connection)
	# Godot 4.7 gives ui_accept and ui_cancel no controller button.
	for row: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var action: StringName = row[0]
		var e: InputEventJoypadButton = InputEventJoypadButton.new()
		e.button_index = row[1]
		e.device = -1
		if not InputMap.action_has_event(action, e):
			InputMap.action_add_event(action, e)
	_show_pointer()  # from the start menu into a game with the controller in hand


func _exit_tree() -> void:
	_let_go()
	_held_back = false
	left = Vector2.ZERO
	right = Vector2.ZERO
	_aim = Vector2.ZERO
	_turned = false
	_drop_leans()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# What is let go in another window is never heard here (project.godot: an unfocused game hears no controller).
		_let_go()
		_heard = [Vector2.ZERO, Vector2.ZERO]
		left = Vector2.ZERO
		right = Vector2.ZERO
		_drop_leans()


func _on_connection(id: int, connected: bool) -> void:
	if id == device and not connected:
		_let_go()
		_heard = [Vector2.ZERO, Vector2.ZERO]
		_use(false)


# --- what the game asks ------------------------------------------------------------------------------------

## The walk the left stick asks for, 8 ways (ZERO: at rest, or a window has the controller). `four`: the larger way alone (a prayer's answer
## is one of four, and two keys at once are a wrong one).
static func move_dir(four: bool = false) -> Vector2i:
	if _held_back or not on:
		return Vector2i.ZERO
	return dir4(left) if four else dir8(left)


static func strolls() -> bool:
	var out: float = left.length()
	return on and not _held_back and out >= STICK_DEAD and out < STROLL_UNDER and (_strolled or absf(out - _was_out) <= STROLL_RESTS)


## A stick as one of 8 directions (ZERO within STICK_DEAD).
static func dir8(v: Vector2) -> Vector2i:
	if v.length() < STICK_DEAD:
		return Vector2i.ZERO
	return Aim.SECTOR_OFFSETS[Aim.sector(v)]


## The aim from the right stick, when it is asked for: a stick's two axes come as two events, and one let go from a diagonal was for the moment
## between them pushed straight up or down, which stayed as the aim.
static func _take_aim() -> void:
	var out: bool = right.length() >= STICK_DEAD
	if _turned and out:
		if not _leans.is_empty() and _leant_at[-1] == _tick:
			_leans[-1] = right
		else:
			_leans.append(right)
			_leant_at.append(_tick)
	_turned = false
	while _leans.size() > 1 and _leant_at[1] <= _tick - SPRING_TICKS:
		_leans.remove_at(0)
		_leant_at.remove_at(0)
	if _leans.is_empty():
		return
	var meant: Vector2 = _meant(out)
	_tilt = clampf((meant.length() - STICK_DEAD) / (1.0 - STICK_DEAD), 0.0, 1.0)
	if out:
		_aim = meant.normalized()
		_kept_left = 0
		return
	_kept = meant.normalized()
	_kept_left = KEPT_TICKS
	if _aim != Vector2.ZERO:
		_aim = _kept
	_leans.clear()
	_leant_at.clear()


## How the stick stands as he means it: as it stands, or if it springs back how it did before.
static func _meant(out: bool) -> Vector2:
	var last: Vector2 = _leans[-1]
	var most: float = 0.0
	for v: Vector2 in _leans:
		most = maxf(most, v.length())
	if out and most - last.length() < SPRING_FALL:
		return last
	for i: int in range(_leans.size() - 1, -1, -1):
		if _leans[i].length() >= most - SPRING_SLACK:
			return last if out and absf(_leans[i].angle_to(last)) > PI / 6.0 else _leans[i]  # he turns it round
	return last


static func _drop_leans() -> void:
	_leans.clear()
	_leant_at.clear()
	forget()


## A tick of the player at this machine (Player.make_frame). `waits`: a skill he pressed is not out yet, or its key holds it back (SkillAim): the time he keeps
## its aim stands still.
static func step(waits: bool) -> void:
	_take_aim()
	_strolled = strolls()
	_was_out = left.length()
	if _kept_left > 0 and not waits:
		_kept_left -= 1
	_tick += 1


## He walked on with the stick let go: the aim is ahead again.
static func walks(p: Player) -> void:
	if on and right.length() < STICK_DEAD and p.walking:
		_take_aim()
		_aim = Vector2.ZERO


## What he aimed at before he let go of the stick is over: a dash, a fall, a window.
static func forget() -> void:
	_kept_left = 0


## The way over the map (length 1) that only his skills still go, for what shows it (AimMark3D); zero: none, or all he does goes there.
static func kept_way() -> Vector2:
	_take_aim()
	return MapCam.now.on_map(Ground3D.over_ground(_kept)).normalized() if on and _kept_left > 0 and _aim == Vector2.ZERO else Vector2.ZERO


## The stick's way as it is pushed (zero: straight ahead): `skill`: for a skill, which goes on with the one it had.
static func _pushed(skill: bool) -> Vector2:
	return _kept if skill and _aim == Vector2.ZERO and _kept_left > 0 else _aim


## How far (world px) the whole tilt points for skill `id`: to the end of its own range.
static func far(id: StringName) -> float:
	return Config.THROW_RANGE_PX if id == Skills.POTION_THROW else Skills.num_f(id, "range_px") if not id.is_empty() and Skills.at_point(id) else AIM_FAR_PX


## Where player `p` points with the controller, in world px: from his feet, or with a weapon in hand from where its blow or shot is measured
## (Combat.aim_origin), so it goes exactly the stick's way as the picture shows it. How far is over the ground, as every reach is.
## `skill`: where that skill would go (far, KEPT_TICKS).
static func aim_point(p: Player, skill: StringName = &"") -> Vector2:
	_take_aim()
	var near: float = AIM_ARMED_PX if _armed(p) else AIM_NEAR_PX
	var push: Vector2 = _pushed(not skill.is_empty())
	if push == Vector2.ZERO:
		return _aim_from(p) + way(p) * near
	return _aim_from(p) + MapCam.now.on_map(Ground3D.over_ground(push)).normalized() * lerpf(near, far(skill), _tilt)


## The stick's way on the map (length 1; not how deep the picture shows the ground), or straight ahead: where the left stick is pushed, as his feet would go and
## look, though a blow holds them or the use button held has him look where he points. Who fought with the left stick alone struck on the first blow's way for as
## long as he held the button ("왼쪽 스틱으로 돌아서기").
static func way(p: Player, skill: bool = false) -> Vector2:
	var push: Vector2 = _pushed(skill)
	if push != Vector2.ZERO:
		return MapCam.now.on_map(push)
	var to: Vector2i = MapCam.now.key(move_dir())
	if to != Vector2i.ZERO and MapCam.now.turns == 0:
		to = PlayerSim.facing_vector(Movement.facing_for(to, p.facing))
	return Vector2(to if to != Vector2i.ZERO else p.looks()).normalized()


static func _armed(p: Player) -> bool:
	var held: ItemStack = p.inventory.selected_stack()
	return held != null and Combat.attack_for(held.id) != null  # any class may hold a bow or a sword


static func _aim_from(p: Player) -> Vector2:
	return p.sim_position + hand(p)


## From player `p`'s feet to where the stick's way begins: with a weapon in hand where its shots are seen, else nothing.
static func hand(p: Player) -> Vector2:
	return Combat.aim_origin(p.sim_position) - p.sim_position if _armed(p) else Vector2.ZERO


## The way from player `p` to the point `mouse` his frame aims at, for the tile he works on and the way he looks: from his feet; for the
## controller's own point the stick itself, whose eight ways are the eight tiles as they are the eight walks (over a new map's deep ground a
## stick a little under the diagonal would already be the tile straight down).
static func way_to(p: Player, mouse: Vector2) -> Vector2:
	return way(p) if points(p, mouse) else mouse - p.sim_position


## Whether `mouse` is the controller's own point for player `p`, not the mouse's: a way, not a tile somebody put the cursor on (Aim.mouse_sector).
static func points(p: Player, mouse: Vector2) -> bool:
	return on and p.test_aim == null and mouse == aim_point(p)


## The camera's lean: the aim while the stick is out (PlayerCamera.lead_of takes it like the mouse's offset from the middle, in the picture).
static func lean() -> Vector2:
	_take_aim()
	return _aim * lerpf(AIM_NEAR_PX, AIM_FAR_PX, _tilt) if aiming() else Vector2.ZERO


static func dir4(v: Vector2) -> Vector2i:
	if v.length() < STICK_DEAD:
		return Vector2i.ZERO
	return Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))


## Whether it is pushed out, and not just leaned (OUT_TILT).
static func pushed_out() -> bool:
	_take_aim()
	return aiming() and _tilt >= OUT_TILT


## Whether the right stick aims now (the player then faces the aim, as with a moving mouse).
static func aiming() -> bool:
	return on and not _held_back and right.length() >= STICK_DEAD


## Whether the world's controls are not the controller's now: a window is open, or a button pressed in one is still down.
static func held_back() -> bool:
	return on and _held_back


## The label of the button of `action` ("" = none: the walk, which is the stick's).
static func label_of(action: StringName) -> String:
	if FIXED.has(action):
		return label(FIXED[action])
	var code: String = binds.get(action, "")
	return label(code)


static func label(code: String) -> String:
	for row: Array in BUTTONS:
		if row[0] == code:
			return row[1]
	return "?" if not code.is_empty() else STICK


## The code of the button or trigger `event` is about ("" = another kind, a button no one may pick).
static func code_of(event: InputEvent) -> String:
	var b: InputEventJoypadButton = event as InputEventJoypadButton
	if b != null:
		return known("b:%d" % b.button_index)
	var m: InputEventJoypadMotion = event as InputEventJoypadMotion
	return known("t:%d" % m.axis) if m != null else ""


## `code` when it is one of BUTTONS or START, else "" (a settings file edited by hand).
static func known(code: String) -> String:
	return code if code == START or BUTTONS.any(func(row: Array) -> bool: return row[0] == code) else ""


# --- the words ---------------------------------------------------------------------------------------------

## The texts that name the mouse or the keyboard, as they read with a controller in hand, tried in this order ({use} = the button of
## use_item, {drop} = drop's; {use_by} "X로", "십자왼으로", {use_it} "X를", "십자왼을"). PROVISIONAL words (NamesKo style).
const WORDS: Array[Array] = [
	["Shift+클릭", "X"], ["클릭 · Space · Enter", "A"], ["클릭 · Enter", "A"], [" · Shift+{drop}: 반", ""],
	["클릭하면 벗습니다", "A로 벗습니다"], ["클릭하면", "{use_it} 누르면"], ["땅을 클릭해", "땅에 {use_by}"], ["클릭해", "{use_by}"], ["클릭으로", "{use_by}"], ["클릭:", "A:"],
	["마우스를 나나 동료에게 대세요", "나나 동료 쪽을 겨누세요"], ["마우스에 가장 가까운", "겨눈 곳에 가장 가까운"],
	["마우스로 가리킨 동료를", "겨눈 쪽의 동료를"], ["가리킨 동료가 없으면", "겨눈 쪽에 동료가 없으면"],
	["마우스 가까운", "겨눈 곳 가까운"], ["마우스 자리", "겨눈 자리"], ["{skill_1} 키를", "{skill_1_it}"], ["{f} 키로", "{f_by}"], ["{f} 키를", "{f_it}"],
]
static var _said: Dictionary[String, String] = {}
## loop 12-24: the same for the keyboard and mouse once use_item left the left button: the texts of its clicks in the world (a panel's clicks
## stay the mouse's). {by}: "J 키로", "우클릭으로".
const USE_WORDS: Array[Array] = [
	["땅을 클릭해", "땅에 {by}"], ["들고 클릭하면", "들고 {by}"], ["클릭해 씁니다", "{by} 씁니다"], ["클릭하면 마셔 독에", "{by} 마시면 독에"], ["클릭으로 쓰는", "{by} 쓰는"],
]
static var _use_by: String = ""
## With the keyboard and mouse: [was, now] for the actions that left their key for a mouse button ("좌클릭 키로" -> "좌클릭으로").
static var _mouse_words: Array[PackedStringArray] = []


## `text` as it reads now: WORDS while the controller is in hand, else USE_WORDS when use_item has another key, else itself.
static func words(text: String) -> String:
	if text.is_empty() or not on and _use_by.is_empty() and _mouse_words.is_empty():
		return text
	if not on:
		for row: PackedStringArray in _mouse_words:
			text = text.replace(row[0], row[1])
		if _use_by.is_empty() or not text.contains("클릭") or text.contains(_use_by):
			return text  # its words changed already (UiText.wrap, then each row in draw): "우클릭으로" holds "클릭으로"
		for row: Array in USE_WORDS:
			var was: String = row[0]
			var now: String = row[1]
			text = text.replace(was, now.format({"by": _use_by}))
		return text
	if _said.has(text):
		return _said[text]
	var keys: Dictionary = {"use": label_of(&"use_item"), "f": label_of(&"interact"), "drop": label_of(&"drop"), "skill_1": label_of(&"skill_1")}
	for key: String in ["use", "f", "skill_1"]:
		var button: String = keys[key]
		keys[key + "_by"] = NamesKo.with_key(button)
		keys[key + "_it"] = NamesKo.josa(button, "을", "를")
	var out: String = text
	for row: Array in WORDS:
		var from: String = row[0]
		var to: String = row[1]
		out = out.replace(from.format(keys), to.format(keys))
	if _said.size() > SAID_MAX:
		_said.clear()  # counted lines (돌 1/2 ...) would add up
	_said[text] = out
	return out


# --- the controller ----------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_joy(event)
	elif event is InputEventKey or event is InputEventMouseButton:
		_use(false)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).screen_relative.length() >= MOUSE_PX:
		_use(false)  # a hand on the mouse (hiding the pointer sends a move of nothing)


func _use(value: bool) -> void:
	if on == value:
		return
	on = value
	_said.clear()
	_show_pointer()
	if not on:
		left = Vector2.ZERO
		right = Vector2.ZERO
		_aim = Vector2.ZERO
		_turned = false
		_drop_leans()
		_let_go()
	if main != null and main.hud != null:
		main.hud.relabel()


static func _show_pointer() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE


## New buttons (GameSettings.apply): the texts name them from now on.
## `use`: use_item's key or mouse button (null: the left button); `others`: those of the other actions the texts name.
static func bind(p_binds: Dictionary[StringName, String], use: InputEvent = null, others: Array[InputEvent] = []) -> void:
	binds = p_binds
	_mouse_words.clear()
	for ev: InputEvent in others:
		if ev is InputEventMouseButton:
			var button: String = GameSettings.label(ev)
			_mouse_words.append(PackedStringArray([button + " 키로", NamesKo.with_key(button)]))
			_mouse_words.append(PackedStringArray([button + " 키를", NamesKo.josa(button, "을", "를")]))
	var m: InputEventMouseButton = use as InputEventMouseButton
	if use == null or m != null and m.button_index == MOUSE_BUTTON_LEFT:
		_use_by = ""
	else:
		var name: String = GameSettings.label(use) + ("" if m != null else " 키")
		_use_by = name + ("으로" if name.ends_with("클릭") else "로")
	_said.clear()


func _joy(event: InputEvent) -> void:
	var m: InputEventJoypadMotion = event as InputEventJoypadMotion
	if m != null and m.axis <= JOY_AXIS_RIGHT_Y:
		var which: int = 0 if m.axis <= JOY_AXIS_LEFT_Y else 1
		var stick: Vector2 = _heard[which]
		stick[m.axis % 2] = m.axis_value
		_heard[which] = stick
		if not on and stick.length() < STICK_DEAD:
			return  # a stick at rest trembles: the mouse stays in hand
		device = event.device
		_use(true)
		if which == 0:
			left = stick
		else:
			right = stick
			_turned = true
		if in_world() or window_open():
			get_viewport().set_input_as_handled()
		return
	var code: String = code_of(event)
	if code.is_empty():
		return
	var down: bool = m.axis_value >= (RELEASE if _down.has(code) else PRESS) if m != null else (event as InputEventJoypadButton).pressed
	if down == _down.has(code):
		if in_world() or window_open():
			get_viewport().set_input_as_handled()
		return
	device = event.device
	if down:
		_down[code] = true
		if CROSS.has(code):
			_cross.append(code)
		_use(true)
	else:
		_down.erase(code)
	_button(code, down)


## Whether the world has the controls: a game with a player, no window, no pause menu, no cover over it.
func in_world() -> bool:
	return main != null and main.player != null and is_instance_valid(main.player) and not menu_open() and not window_open()


## The pause menu (and its settings), whose buttons are Godot's.
func menu_open() -> bool:
	return main != null and main.pause_menu != null and main.pause_menu.is_open()


func window_open() -> bool:
	return main != null and main.hud != null and not menu_open() and main.player != null and is_instance_valid(main.player) \
			and (main.hud.open or main.crafting_open() or main.chest_open() or main.shop_open() or main.collection_open())


func _button(code: String, down: bool) -> void:
	if not down:
		_cross.erase(code)
		if CROSS.has(code):
			# The next tap is a step again, however soon; one still held goes on, its next step a while from now (a thumb rolling over).
			_step_dir = CROSS[_cross[-1]] if not _cross.is_empty() else Vector2i.ZERO
			_step_at = Time.get_ticks_msec() + REPEAT_FIRST_MS
		_hushed.erase(code)
		for action: StringName in _pressed.keys():
			if binds.get(action, "") == code or not binds.has(action):
				_send(action, false)
	if main == null or main.player == null or not is_instance_valid(main.player):
		return  # the start menu, a room being joined: Godot's ui_* buttons
	if code == START:
		get_viewport().set_input_as_handled()
		if down:
			_send(&"ui_cancel", true)
			_send(&"ui_cancel", false)
		return
	if menu_open():
		return
	get_viewport().set_input_as_handled()
	if not down:
		return
	if window_open() and main.player.vitals.life == Vitals.Life.DOWN and binds[&"interact"] == code:
		_send(&"interact", true)  # down with the bag open: no slot takes his click, and the prompt says to hold this one
		return
	if window_open():
		_hushed[code] = true
		_window_button(code)
		return
	for action: StringName in binds:
		if binds[action] == code:
			_send(action, true)


## An action pressed or let go as an event of its own: Input's state and every _unhandled_input see it like a key.
func _send(action: StringName, down: bool) -> void:
	if down:
		_pressed[action] = true
	else:
		_pressed.erase(action)
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)


func _let_go() -> void:
	for action: StringName in _pressed.keys():
		_send(action, false)
	_down.clear()
	_cross.clear()
	_hushed.clear()
	Rumble.still()


# --- an open window ----------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	_take_aim()
	var window: bool = on and window_open()
	_held_back = window or not _hushed.is_empty() or (on and menu_open())
	if menu_open() != _was_menu:
		_was_menu = not _was_menu
		if _was_menu:
			Rumble.still()
	if main == null or main.hud == null:
		return
	if window and not _was_window:
		for action: StringName in _pressed.keys():
			_send(action, false)  # a button held as it opened lets go of the world
		_stick_from_before = _was_on  # taken up with the window already open, the first push is a step
	_was_window = window
	_was_on = on
	if not window:
		_step_dir = Vector2i.ZERO
		main.hud.pad_leave()
		if main.player != null and is_instance_valid(main.player):
			walks(main.player)
		return
	main.hud.pad_enter()
	var d: Vector2i = _window_dir()
	var now: int = Time.get_ticks_msec()
	if d == Vector2i.ZERO:
		_step_dir = d
	elif d != _step_dir:
		_step_dir = d
		_step_at = now + REPEAT_FIRST_MS
		main.hud.pad_step(d)
	elif now >= _step_at:
		_step_at = now + REPEAT_MS
		main.hud.pad_step(d)


## The direction held in a window, 4 ways: the cross, else the left stick.
func _window_dir() -> Vector2i:
	if not _cross.is_empty():
		return CROSS[_cross[-1]]
	if left.length() < PRESS:
		_stick_from_before = false
	return dir4(left) if left.length() >= PRESS and not _stick_from_before else Vector2i.ZERO


## The cross's buttons held now, the last pressed last.
var _cross: Array[String] = []
## The cross, a step on the press itself: a tap shorter than a drawn frame was over before _process looked.
const CROSS: Dictionary[String, Vector2i] = {"b:11": Vector2i(0, -1), "b:12": Vector2i(0, 1), "b:13": Vector2i(-1, 0), "b:14": Vector2i(1, 0)}


## The actions whose button closes the window it opened.
const OPENS: Array[StringName] = [&"toggle_inventory", &"craft_hand", &"collection"]


static func _opens(code: String) -> bool:
	return OPENS.any(func(action: StringName) -> bool: return binds.get(action, "") == code)


## Whether PIN keeps a recipe in the open crafting panel: not when the player put a button there that closes that panel (the collection's does
## not). (The panel asks for its words.)
static func can_pin() -> bool:
	return binds.get(&"toggle_inventory", "") != PIN and binds.get(&"craft_hand", "") != PIN


## Whether the button of the hand crafting changes the set of gear in the open chest (Main.chest_suit): not one that does another thing there.
static func can_suit() -> bool:
	return not binds.get(&"craft_hand", "") in [PIN, MARK]


## Likewise in the open chest, where it stows (Main.chest_stow).
static func can_stow() -> bool:
	return binds.get(&"toggle_inventory", "") != PIN


## Whether MARK puts down what the frame is on in the bag alone.
static func can_drop() -> bool:
	return not _opens(MARK)


## Whether PIN puts half of that down there.
static func can_halve() -> bool:
	return not _opens(PIN)


## Whether MARK goes on to the next station within reach in the crafting panel (Main.turn_bench).
static func can_turn() -> bool:
	return not _opens(MARK)


## Likewise MARK's.
static func can_mark() -> bool:
	return can_stow() and binds.get(&"toggle_inventory", "") != MARK


func pins() -> bool:
	return main.crafting_open() and can_pin()


func _window_button(code: String) -> void:
	if CROSS.has(code) and not _opens(code):
		_step_dir = CROSS[code]
		_step_at = Time.get_ticks_msec() + REPEAT_FIRST_MS
		main.hud.pad_enter()
		main.hud.pad_step(_step_dir)
		return
	if code == PIN and pins():
		main.hud.pin_row(main.hud.crafting.selected)
		return
	if code == MARK and main.crafting_open() and can_turn():
		main.turn_bench(1)
		return
	if code == PIN and main.chest_open() and can_stow():
		main.chest_stow()
		return
	if code == PIN and main.shop_open() and can_stow():
		main.shop_sweep()
		return
	main.hud.shop.disarm()
	if code == MARK and main.shop_open() and can_mark():
		main.shop_stay(main.hud.shop.inventory_slot_at(main.hud.pad_at))
		return
	if code == MARK and main.chest_open() and can_mark():
		main.chest_stay(main.hud.chest.inventory_slot_at(main.hud.pad_at))
		return
	if code == MARK and can_drop() and main.bag_alone():
		main.drop_slot(main.hud.slot_at(main.hud.pad_at))
		return
	if code == PIN and can_halve() and main.bag_alone():
		main.drop_slot(main.hud.slot_at(main.hud.pad_at), true)
		return
	match code:
		"b:0":
			main.hud.pad_click(false)
		"b:2":
			main.hud.pad_click(true)
		"b:1":
			_send(&"ui_cancel", true)
			_send(&"ui_cancel", false)
		"b:9", "b:10":  # the shoulders turn the hotbar in a window too (what is in hand swaps with a clicked slot)
			var turn: StringName = &"hotbar_prev" if code == "b:9" else &"hotbar_next"
			_send(turn, true)
			_send(turn, false)
		_:
			for action: StringName in OPENS:
				if binds.get(action, "") == code:
					_send(action, true)  # the button that opened it closes it
					_send(action, false)
