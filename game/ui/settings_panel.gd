class_name SettingsPanel
extends PanelContainer
## 2-2 (game-concept §14 "설정(볼륨, 키 바꾸기)"): the settings, opened from the start menu and from the pause menu. Two volume sliders and
## one row per action in GameSettings.ACTIONS: click a row's key, then press a key or a mouse button (Esc keeps the old one, and so does a
## click on another of the panel's buttons, which then does what it says). Every change
## is applied at once and written to the settings file. `closed` when 닫기 (or Esc while no key is being picked).
## R91: 전체 화면 (GameSettings.screen) beside the picture set. 화면 흔들림 (GameSettings.shake) and 패드 진동 (GameSettings.rumble)
## under them, in the same two columns.
## R89: the row over the keys turns the list to the controller's buttons (Pad.BUTTONS), picked the same way (Start or Esc keeps the old one).

signal closed

## Keys a player cannot pick: Esc (the pause menu) and the development keys F3-F9.
const FIXED_KEYS: Array[Key] = [KEY_ESCAPE, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9]
const SIZE: Vector2 = Vector2(300, 236)
## A key's button (its name fits: GameSettings.label).
const KEY_WIDTH: int = 56
## Over the list of keys. "누르고 새로 누르기", dim, was read as a setting that is off, and the button beside it as its value (art.md).
const KEYS: String = "조작 키 (아래 칸을 눌러 바꾸기)"
## What the button says, for each of GameSettings.SHAKES.
const SHAKE_NAMES: Array[String] = ["그대로", "절반", "끔"]
## GameSettings.aim_skills, off and on: as "겨누기 / 끔" nobody could tell what a skill did then (judges: docs/design/art.md).
const AIM_NAMES: Array[String] = ["누르자마자", "겨누다 뗄 때"]

var settings: GameSettings
var _rows: Dictionary[StringName, Button] = {}
var _waiting: StringName = &""
## The list shows (and picks) the controller's buttons.
var pad_list: bool = false
var _list: Button
var _note: Label
var _master: HSlider
var _low: Button
var _screen: Button
var _shake: Button
var _rumble: Button
var _aim: Button
var _sfx: HSlider


func _init(p_settings: GameSettings) -> void:
	settings = p_settings
	theme = MenuTheme.get_theme()
	custom_minimum_size = SIZE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	box.add_child(MenuTheme.label("설정", UiText.GOLD))
	_master = _slider(box, "전체 볼륨", settings.master)
	_master.value_changed.connect(_on_master)
	_sfx = _slider(box, "효과음", settings.sfx)
	_sfx.value_changed.connect(_on_sfx)
	var look: Array[Button] = _pair(box, "화질", &"Low", _toggle_low, "전체 화면", &"Screen", _toggle_screen)
	_low = look[0]
	_screen = look[1]
	var shakes: Array[Button] = _pair(box, "화면 흔들림", &"Shake", _toggle_shake, "패드 진동", &"Rumble", _toggle_rumble)
	_shake = shakes[0]
	_rumble = shakes[1]
	_aim = _switch(box, "스킬이 나가는 때", &"Aim", _toggle_aim, 84)
	_shake.focus_neighbor_bottom = _shake.get_path_to(_aim)  # it stands at the other end of its row
	var list_row: HBoxContainer = HBoxContainer.new()
	box.add_child(list_row)
	var list_label: Label = MenuTheme.label(KEYS)
	list_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_row.add_child(list_label)
	_list = MenuTheme.button("", _toggle_list, 120)
	_list.name = &"List"
	list_row.add_child(_list)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true  # loop 12-24: the arrows never go to a row out of sight
	box.add_child(scroll)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for row: Array in GameSettings.ACTIONS:
		var action: StringName = row[0]
		var l: Label = MenuTheme.label(str(row[1]))
		l.custom_minimum_size = Vector2(70, 0)
		grid.add_child(l)
		var b: Button = MenuTheme.button("", _pick.bind(action), KEY_WIDTH)
		grid.add_child(b)
		_rows[action] = b
	_note = MenuTheme.label("", UiText.DIM)
	box.add_child(_note)
	var buttons: HBoxContainer = HBoxContainer.new()
	box.add_child(buttons)
	buttons.add_child(MenuTheme.button("기본 키로 되돌리기", _reset_keys))
	var close: Button = MenuTheme.button("닫기", _close)
	close.name = &"Close"
	buttons.add_child(close)
	pad_list = Pad.on
	visibility_changed.connect(_on_shown)
	_refresh()


## R89: opened with the controller: its buttons are listed, and the focus is in the panel (nothing else gives it one).
func _on_shown() -> void:
	if is_inside_tree() and is_visible_in_tree() and Pad.on:
		pad_list = true
		_refresh()
		take_focus.call_deferred()  # its controls come into the tree after it


func _toggle_list() -> void:
	_cancel_pick()
	pad_list = not pad_list
	_refresh()


## Two in a row: what each is, and the button that changes it.
static func _pair(box: VBoxContainer, text: String, id: StringName, does: Callable, text2: String, id2: StringName, does2: Callable) -> Array[Button]:
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var l: Label = MenuTheme.label(text)
	l.custom_minimum_size = Vector2(70, 0)
	row.add_child(l)
	var b: Button = MenuTheme.button("", does, 84)
	b.name = id
	row.add_child(b)
	var l2: Label = MenuTheme.label(text2)
	l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(l2)
	var b2: Button = MenuTheme.button("", does2, 36)
	b2.name = id2
	row.add_child(b2)
	b.focus_neighbor_right = b.get_path_to(b2)  # left alone, left and right went to another row
	b2.focus_neighbor_left = b2.get_path_to(b)
	return [b, b2]


## A row of its own: what it is, and at its end the button that changes it.
static func _switch(box: VBoxContainer, text: String, id: StringName, does: Callable, width: int) -> Button:
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var l: Label = MenuTheme.label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b: Button = MenuTheme.button("", does, width)
	b.name = id
	row.add_child(b)
	return b


func _slider(box: VBoxContainer, text: String, value: int) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var l: Label = MenuTheme.label(text)
	l.custom_minimum_size = Vector2(76, 0)
	row.add_child(l)
	var s: HSlider = HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = value
	s.custom_minimum_size = Vector2(150, 12)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var pct: Label = MenuTheme.label("%d%%" % value, UiText.DIM)
	row.add_child(pct)
	s.value_changed.connect(func(v: float) -> void: pct.text = "%d%%" % int(v))
	return s


## The keyboard and the controller start at its first slider.
func take_focus() -> void:
	if _master.is_inside_tree() and _master.is_visible_in_tree():
		_master.grab_focus()


func _on_master(v: float) -> void:
	settings.master = int(v)
	Sfx.ui(&"note")  # 2-3: heard as loud as it now is
	_changed()


## R101: the 3D picture as it is meant to be, or cheaper (View3D.low), at once.
func _toggle_low() -> void:
	settings.pick_low(not settings.cheap())
	_changed()
	_refresh()


## The camera's shake as it is meant to be, half of it, none, at once.
func _toggle_shake() -> void:
	settings.shake = GameSettings.SHAKES[(GameSettings.SHAKES.find(settings.shake) + 1) % GameSettings.SHAKES.size()]
	_changed()
	_refresh()


## The controller shakes in the hand or never does, at once: turned on it does so, as a slider is heard.
func _toggle_rumble() -> void:
	settings.rumble = not settings.rumble
	_changed()
	Rumble.feel(Rumble.Motor.MINE, Config.SHAKE_OWN_HIT)
	_refresh()


## A skill goes at the press, or is aimed while its key is down (SkillAim), at once.
func _toggle_aim() -> void:
	settings.aim_skills = not settings.aim_skills
	_changed()
	_refresh()


## R91: fills the screen or goes back to the window, at once.
func _toggle_screen() -> void:
	settings.screen = GameSettings.SCREEN_WINDOW if _full() else GameSettings.SCREEN_FULL
	settings.apply_window()
	_changed()
	_refresh()


## What the button says: as the window is (a game started by flags does not follow the pick); headless, with no window, the pick.
func _full() -> bool:
	return settings.screen == GameSettings.SCREEN_FULL if DisplayServer.get_name() == "headless" else GameSettings.is_full()


func _on_sfx(v: float) -> void:
	settings.sfx = int(v)
	Sfx.ui(&"note")
	_changed()


func _refresh() -> void:
	_low.text = "가볍게" if settings.cheap() else "좋게"
	_shake.text = SHAKE_NAMES[GameSettings.SHAKES.find(settings.shake)]
	_rumble.text = "켬" if settings.rumble else "끔"
	_aim.text = AIM_NAMES[int(settings.aim_skills)]
	_screen.text = "켬" if _full() else "끔"
	_list.text = "게임패드" if pad_list else "키보드·마우스"
	var binds: Dictionary[StringName, String] = settings.pad_binds()
	for action: StringName in _rows:
		_rows[action].disabled = pad_list and not binds.has(action)  # the walk is the stick's, a window's button that window's
		if action == _waiting:
			_rows[action].text = "..."
		else:
			var code: String = binds.get(action, "")
			var on_pad: String = Pad.FIXED_IN + Pad.label(Pad.FIXED[action]) if Pad.FIXED.has(action) else Pad.label(code)
			_rows[action].text = on_pad if pad_list else GameSettings.label(settings.event_for(action))


const UNSAVED: String = "설정을 저장하지 못했습니다"


func _changed() -> void:
	var saved: bool = settings.save()  # first: it may have read the file anew
	settings.apply()
	if not saved and not settings.path.is_empty():
		_note.text = UNSAVED
	elif _note.text == UNSAVED:
		_note.text = ""


func _pick(action: StringName) -> void:
	_waiting = action
	_note.text = "게임패드의 새 버튼을 누르세요 (Start: 그대로)" if pad_list else ("새 키나 마우스 버튼을 누르세요 (%s: 그대로)" % ("Esc·Start" if Pad.on else "Esc"))
	_refresh()


## The event a key-pick takes from `event` (null: not one: a release, a repeat, mouse motion).
static func picked_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if not k.pressed or k.echo:
			return null
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return e
	if event is InputEventMouseButton:
		var m: InputEventMouseButton = event as InputEventMouseButton
		if not m.pressed:
			return null
		var e2: InputEventMouseButton = InputEventMouseButton.new()
		e2.button_index = m.button_index
		return e2
	return null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _waiting.is_empty():
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()
		return
	if event is InputEventAction and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()  # Start in a running game: Pad has turned it into this
		_cancel_pick()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_take_joy(event)
		return
	if pad_list and event is InputEventKey and (event as InputEventKey).physical_keycode != KEY_ESCAPE:
		return
	var ev: InputEvent = picked_event(event)
	if ev == null:
		return
	if ev is InputEventMouseButton and _on_own_control((event as InputEventMouseButton).position):
		_cancel_pick()  # playtest 12-11 (p2-menus-2): not handled, so that button (닫기, 기본 키로 되돌리기, another key) gets the click
		return
	get_viewport().set_input_as_handled()
	take(ev)


## R89: a controller's event while something is picked: its button is the new one (the list of buttons), Start keeps the old one.
func _take_joy(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	var b: InputEventJoypadButton = event as InputEventJoypadButton
	var m: InputEventJoypadMotion = event as InputEventJoypadMotion
	if (b != null and not b.pressed) or (m != null and m.axis_value < Pad.PRESS):
		return
	var code: String = Pad.code_of(event)
	if code == Pad.START:
		_cancel_pick()
	elif not code.is_empty() and pad_list:
		take_pad(code)


## Gives the action being picked the controller's button `code`. Returns whether there was one to give.
func take_pad(code: String) -> bool:
	var action: StringName = _waiting
	if action.is_empty() or not Pad.DEFAULTS.has(action):
		return false
	_waiting = &""
	var swapped: StringName = settings.bind_pad(action, code)
	_note.text = "" if swapped.is_empty() else NamesKo.josa(_action_name(swapped), "과", "와") + " 바꿨습니다"
	_changed()
	_refresh()
	return true


## Whether `at` (the viewport's coordinates) is on one of this panel's buttons, sliders or scroll bar other than the key button being picked
## (that one and the panel's empty space take a mouse button as the key). A control the list has scrolled out of view is not there.
func _on_own_control(at: Vector2) -> bool:
	var picked: Button = _rows.get(_waiting)
	var all: Array[Control] = []
	_clickable(self, all)
	for c: Control in all:
		if c != picked and c.is_visible_in_tree() and _shows(c, at):
			return true
	return false


static func _clickable(n: Node, out: Array[Control]) -> void:
	for c: Node in n.get_children(true):  # with the scroll container's own scroll bar
		if c is BaseButton or c is Range:
			out.append(c as Control)
		_clickable(c, out)


## Whether `c` and every clipping control above it hold `at`.
static func _shows(c: Control, at: Vector2) -> bool:
	var n: Node = c
	while n is Control:
		var k: Control = n as Control
		if (k == c or k.clip_contents) and not Rect2(Vector2.ZERO, k.size).has_point(k.get_global_transform_with_canvas().affine_inverse() * at):
			return false
		n = n.get_parent()
	return true


## Gives the action being picked `ev` (Esc cancels; a fixed key is refused). Returns whether the binding changed.
func take(ev: InputEvent) -> bool:
	var action: StringName = _waiting
	if action.is_empty():
		return false
	var key: InputEventKey = ev as InputEventKey
	if key != null and key.physical_keycode == KEY_ESCAPE:
		_cancel_pick()
		return false
	if pad_list:
		return false  # the list of the controller's buttons takes no key
	_waiting = &""
	if key != null and FIXED_KEYS.has(key.physical_keycode):
		_note.text = "그 키는 바꿀 수 없습니다"
		_refresh()
		return false
	var swapped: StringName = settings.bind(action, ev)
	_note.text = "" if swapped.is_empty() else NamesKo.josa(_action_name(swapped), "과", "와") + " 바꿨습니다"
	_changed()
	_refresh()
	return true


## No key is picked: the action keeps its key.
func _cancel_pick() -> void:
	_waiting = &""
	_note.text = ""
	_refresh()


static func _action_name(action: StringName) -> String:
	for row: Array in GameSettings.ACTIONS:
		if row[0] == action:
			return str(row[1])
	return String(action)


func _reset_keys() -> void:
	settings.reset_keys()
	_waiting = &""
	_note.text = "기본 키로 돌렸습니다"
	_changed()
	_refresh()


func _close() -> void:
	_waiting = &""
	_note.text = ""
	closed.emit()
