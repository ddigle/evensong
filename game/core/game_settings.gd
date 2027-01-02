class_name GameSettings
extends RefCounted
## 2-2 (game-concept §14 "설정(볼륨, 키 바꾸기)"): the player's settings, one small text file (ConfigFile) next to the saves:
## <save root>/settings.cfg (so a test's --save-dir keeps its own). Only the start menu (ui/title_menu.gd) loads it: a game started from
## the command line (tests, bots, sessions started by flags) keeps the project's keys and full volume.
##
## Volume: two buses, Master (전체) and Sfx (효과음; core/sfx.gd plays on it), 0..100 % each (0 mutes). No music slider until there is music
## (● R59: BGM later). Keys: each action in ACTIONS has one key or mouse button the player picks (the action's first event in the project's
## input map); the other events stay (the arrow keys, the wheel). Picking a key another action holds swaps the two. The development keys
## (F3-F9) and Esc (the pause menu) are fixed.
## R101: [screen] low = true draws the 3D picture cheaper (View3D.low) for a machine it is too much for. (An older file's [art] set, the picture set
## from before R67, is not read: there is one set.)
## [screen] shake = 50 or 0: the camera shakes half as much, or never (PlayerCamera.shake_share); without it as it is meant to. The foes' own
## shudder, the held pose and the sounds stay.
## [screen] flash = false: 번쩍임 줄이기 (CastFx.less): a skill's burst and a rite's wave come up fainter.
## [play] rumble = false: the controller never shakes in the hand (Rumble.on), whatever the camera does.
## [play] aim_skills = true: 스킬 키를 누르고 있으면 겨눔 (SkillAim); without it a skill goes at the press.
## R91 (사람이 정함): [screen] mode = "full" or "window", what the player picked; a file without it: the full screen where the default window
## with its title bar does not fit the monitor (1080p: the picture would be 3x, not the 4x of ● R31), else the window (apply_window).
## 2-4: [together] addresses = the last rooms joined from the menu, the newest first (RoomAddress texts, at most ADDRESSES_MAX).

const FILE_NAME: String = "settings.cfg"
const SFX_BUS: StringName = &"Sfx"
const VOLUME_DEFAULT: int = 100
## `screen`: what the player picked ("" = nothing yet).
const SCREEN_FULL: String = "full"
const SCREEN_WINDOW: String = "window"
## `shake` (%): what the panel's button goes through.
const SHAKES: Array[int] = [100, 50, 0]
## 2-4 (PROVISIONAL): how many joined addresses are remembered.
const ADDRESSES_MAX: int = 4

## [action, Korean label] in the order the settings panel lists them. PROVISIONAL labels (NamesKo style).
const ACTIONS: Array[Array] = [
	[&"move_up", "위로"], [&"move_down", "아래로"], [&"move_left", "왼쪽"], [&"move_right", "오른쪽"],
	[&"use_item", "공격·사용"], [&"demolish", "철거"], [&"dash", "대시"], [&"walk", "걷기"], [&"interact", "줍기·상호작용"], [&"drop", "내려놓기"],
	[&"toggle_inventory", "가방·제작"], [&"craft_hand", "손 제작"], [&"collection", "컬렉션"],
	[&"hotbar_prev", "핫바 왼쪽"], [&"hotbar_next", "핫바 오른쪽"], [&"hotbar_swap", "무기 바꾸기"],
	[&"skill_1", "스킬 1"], [&"skill_2", "스킬 2"], [&"skill_3", "스킬 3"], [&"skill_signature", "고유 스킬"],
	[&"drink_heal", "회복 물약"],
]

## Playtest 12-11 (p2-menus-5a): short names for the keys the engine names with long English words ('BracketLeft', 'Kp 1', 'CapsLock'), shown
## by label (the settings' key buttons, the HUD's prompts and skill slots): punctuation as its glyph, the keypad as 숫 and its key. The other
## keys (letters, digits, F-keys, Space, Tab, Shift ...) keep the engine's names. PROVISIONAL (not in the docs): each fits a key button.
const SHORT_KEYS: Dictionary[Key, String] = {
	KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_MINUS: "-", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_SEMICOLON: ";", KEY_EQUAL: "=",
	KEY_BRACKETLEFT: "[", KEY_BACKSLASH: "\\", KEY_BRACKETRIGHT: "]", KEY_QUOTELEFT: "`",
	KEY_KP_0: "숫0", KEY_KP_1: "숫1", KEY_KP_2: "숫2", KEY_KP_3: "숫3", KEY_KP_4: "숫4", KEY_KP_5: "숫5", KEY_KP_6: "숫6", KEY_KP_7: "숫7",
	KEY_KP_8: "숫8", KEY_KP_9: "숫9", KEY_KP_MULTIPLY: "숫*", KEY_KP_DIVIDE: "숫/", KEY_KP_SUBTRACT: "숫-", KEY_KP_ADD: "숫+", KEY_KP_PERIOD: "숫.",
	KEY_KP_ENTER: "숫Enter", KEY_CAPSLOCK: "Caps", KEY_SCROLLLOCK: "ScrLk", KEY_BACKSPACE: "BkSp", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn",
}

var master: int = VOLUME_DEFAULT
var sfx: int = VOLUME_DEFAULT
## What the player picked; what is drawn is cheap().
var low: bool = false
## --low: the cheap picture for this run alone, until the player picks one (pick_low). Never written.
var low_flag: bool = false
var shake: int = SHAKES[0]
## CastFx.less: the skills' and the rites' light flashes less.
var less_flash: bool = false
## SkillAim.on: a skill's key shows where it goes while it is down, and lets it go when it comes up.
var aim_skills: bool = false
## Rumble.on: the controller shakes in the hand.
var rumble: bool = true
var addresses: PackedStringArray = []
var screen: String = ""
## action -> its picked event (only the ones changed from the project's).
var keys: Dictionary[StringName, InputEvent] = {}
## action -> its picked controller button (Pad.BUTTONS), only the ones changed from Pad.DEFAULTS (R89).
var pad: Dictionary[StringName, String] = {}
var path: String = ""
var _torn: bool = false  # what lies at `path` did not read
var _was: ConfigFile = null  # what these settings were read from while the file at `path` could not be opened (null: it was)

## The project's first event of each action, taken before any change (default_event).
static var _defaults: Dictionary[StringName, InputEvent] = {}
## Each action's other project events (the arrow keys, the wheel), kept to rebuild the map from (apply).
static var _default_rest: Dictionary[StringName, Array] = {}


static func file_for(save_root: String) -> String:
	return save_root.path_join(FILE_NAME)


## The last file read was no settings file any more and was put aside; the one before it is read instead, if there is one (the start menu says so
## once).
static var broken: bool = false
static var broken_none_before: bool = false
## The last file read was there and could not be opened (another program has it for itself): the one before it is read, and it stays as it is.
static var held: bool = false


## The settings in `p` (missing or unreadable: the defaults, with `path` set so save() writes there). `aside`: a torn file is put aside at once,
## for the one who says so (the start menu); false: it stays where it is until something is written over it (_torn), so that a game started by
## flags or a test does not take the word from the start menu.
static func load_from(p: String, aside: bool = true) -> GameSettings:
	_take_defaults()
	var s: GameSettings = GameSettings.new()
	s.path = p
	s.low_flag = CliOptions.current().low
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = _read(cfg, p)
	var shut: bool = err == ERR_FILE_CANT_OPEN
	s._torn = err == ERR_PARSE_ERROR
	if aside:
		held = shut
		broken = s._torn and not SaveStore.set_aside(p).is_empty()  # kept as <p>.broken: the next save() would have written the defaults over it
		s._torn = s._torn and not broken
	if err != OK:
		cfg = ConfigFile.new()
		err = _read(cfg, p + SaveStore.BAK_EXT)
	if err != OK:
		cfg = ConfigFile.new()
	if aside:
		broken_none_before = err != OK
	s._take(cfg)
	if shut:
		s._was = s._file()
	return s


## Reads the file at `p` into `cfg`, trying again for a moment when another program has it. ERR_FILE_CANT_OPEN: it has it still. What a power cut
## leaves (nothing, or zeros for text) is no settings file either: ConfigFile reads it without a word, and finds no section in it.
static func _read(cfg: ConfigFile, p: String) -> Error:
	var f: FileAccess = SaveStore._opened(p)
	if f == null:
		return ERR_FILE_CANT_OPEN if FileAccess.file_exists(p) else ERR_FILE_NOT_FOUND
	var bytes: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if bytes.has(0):
		return ERR_PARSE_ERROR
	var err: Error = cfg.parse(bytes.get_string_from_utf8())
	return ERR_PARSE_ERROR if err != OK or cfg.get_sections().is_empty() else OK


## These settings as `cfg` has them, the default for what it does not name.
func _take(cfg: ConfigFile) -> void:
	master = _pct(cfg.get_value("volume", "master", VOLUME_DEFAULT))
	sfx = _pct(cfg.get_value("volume", "sfx", VOLUME_DEFAULT))
	low = str(cfg.get_value("screen", "low", false)) == "true"
	var shaken: int = _pct(cfg.get_value("screen", "shake", SHAKES[0]))
	shake = shaken if SHAKES.has(shaken) else SHAKES[0]
	less_flash = str(cfg.get_value("screen", "flash", true)) == "false"
	aim_skills = str(cfg.get_value("play", "aim_skills", false)) == "true"
	rumble = str(cfg.get_value("play", "rumble", true)) != "false"
	var mode: String = str(cfg.get_value("screen", "mode", ""))
	screen = mode if mode == SCREEN_FULL or mode == SCREEN_WINDOW else ""
	addresses.clear()
	keys.clear()
	pad.clear()
	var kept: Variant = cfg.get_value("together", "addresses", PackedStringArray())
	if kept is PackedStringArray:
		var old_first: PackedStringArray = kept
		old_first.reverse()
		for a: String in old_first:
			remember_address(a)
	for row: Array in ACTIONS:
		var action: StringName = row[0]
		var ev: InputEvent = event_from(str(cfg.get_value("keys", String(action), "")))
		if ev != null:
			keys[action] = ev
		var code: String = Pad.known(str(cfg.get_value("pad", String(action), "")))
		if not code.is_empty() and code != Pad.START and Pad.DEFAULTS.has(action):
			bind_pad(action, code)
	_part_clashes()


## loop 12-23: one key, one action, for a file written before an action got its key too (R83 gave G to 'drop': a dash moved to G before that
## also dropped the stack in hand). The player's own choice stays; the action that has no choice goes where the chooser came from, as bind()
## swaps (a chain when that one is taken as well). Two choices of one key (a file edited by hand): the first keeps it.
func _part_clashes() -> void:
	var owner_of: Dictionary[String, StringName] = {}
	for row: Array in ACTIONS:
		var action: StringName = row[0]
		if not keys.has(action):
			continue
		var text: String = event_text(keys[action])
		if owner_of.has(text):
			keys.erase(action)
		else:
			owner_of[text] = action
	for row: Array in ACTIONS:
		var action: StringName = row[0]
		if keys.has(action) or not _defaults.has(action):
			continue
		var ev: InputEvent = _defaults[action]
		for i: int in ACTIONS.size():
			var chooser: StringName = owner_of.get(event_text(ev), &"")
			if chooser.is_empty() or not _defaults.has(chooser):
				break
			ev = _defaults[chooser]
		_put(action, ev)


## 2-4: `text` is the newest joined address (one that does not read is not kept).
func remember_address(text: String) -> void:
	var p: RoomAddress.Parsed = RoomAddress.parse(text)
	if not p.ok():
		return
	var at: int = addresses.find(p.text)
	if at >= 0:
		addresses.remove_at(at)
	addresses.insert(0, p.text)
	if addresses.size() > ADDRESSES_MAX:
		addresses.resize(ADDRESSES_MAX)


static func _pct(v: Variant) -> int:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return VOLUME_DEFAULT
	var n: float = v
	return clampi(roundi(n), 0, 100)


## Whether the picture is drawn cheaper now (View3D.low).
func cheap() -> bool:
	return low or low_flag


## The player's own pick, --low or not.
func pick_low(cheaper: bool) -> void:
	low = cheaper
	low_flag = false


## Writes these settings to `path`. Returns whether it did. A file that could not be opened at the start is no less good for it: it is read now, and
## only what changed since goes into it; while it still cannot be read nothing is written over it.
func save() -> bool:
	if path.is_empty():
		return false
	if _was != null:
		var there: ConfigFile = ConfigFile.new()
		var err: Error = _read(there, path)
		if err == ERR_FILE_CANT_OPEN:
			return false
		if err == OK:
			_onto(there, _was, _file())
			_take(there)
		_torn = err == ERR_PARSE_ERROR
		_was = null
	if _torn and FileAccess.file_exists(path) and SaveStore.set_aside(path).is_empty():
		return false
	_torn = false
	return SaveStore.write_atomic(path, _file().encode_to_text().to_utf8_buffer()).is_empty()


## Puts what is not in `now` as it was in `was` into `there`.
static func _onto(there: ConfigFile, was: ConfigFile, now: ConfigFile) -> void:
	for cfg: ConfigFile in [was, now] as Array[ConfigFile]:
		for section: String in cfg.get_sections():
			for key: String in cfg.get_section_keys(section):
				var v: Variant = now.get_value(section, key) if now.has_section_key(section, key) else null
				if v != (was.get_value(section, key) if was.has_section_key(section, key) else null):
					there.set_value(section, key, v)  # null: no longer


## These settings as the file has them.
func _file() -> ConfigFile:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("volume", "master", master)
	cfg.set_value("volume", "sfx", sfx)
	if low:
		cfg.set_value("screen", "low", true)
	if shake != SHAKES[0]:
		cfg.set_value("screen", "shake", shake)
	if less_flash:
		cfg.set_value("screen", "flash", false)
	if aim_skills:
		cfg.set_value("play", "aim_skills", true)
	if not rumble:
		cfg.set_value("play", "rumble", false)
	if not screen.is_empty():
		cfg.set_value("screen", "mode", screen)
	if not addresses.is_empty():
		cfg.set_value("together", "addresses", addresses)
	for action: StringName in keys:
		cfg.set_value("keys", String(action), event_text(keys[action]))
	for action: StringName in pad:
		cfg.set_value("pad", String(action), pad[action])
	return cfg


## Puts these settings into the running game (the buses' volumes, the input map).
func apply() -> void:
	_take_defaults()
	ensure_buses()
	_set_volume(&"Master", master)
	_set_volume(SFX_BUS, sfx)
	View3D.low = cheap()
	PlayerCamera.shake_share = shake / 100.0
	CastFx.less = less_flash
	SkillAim.on = aim_skills
	Rumble.on = rumble
	if not rumble:
		Rumble.still()
	# 2-2 review: one key, one action. A picked key leaves every other action's extra events too (interact on the Left arrow takes it
	# from move_left; use_item on the wheel takes the notch from the hotbar).
	Pad.bind(pad_binds(), event_for(&"use_item"), [event_for(&"interact"), event_for(&"skill_1")] as Array[InputEvent])
	var picked: Array[InputEvent] = []
	for row: Array in ACTIONS:
		var a: StringName = row[0]
		picked.append(event_for(a))
	for row: Array in ACTIONS:
		var action: StringName = row[0]
		_rebuild(action, event_for(action), picked)


## Puts the window as `screen` says. Apart from apply(): only the start menu and the settings' own button do this, so a game started by flags
## keeps its window. `at_start` (the start menu): --scale and --screenshot keep the window they picked. A window too big for the monitor
## (left for the full screen on 1080p) comes down to the scale that fits, so its title bar stays in reach.
func apply_window(at_start: bool = false) -> void:
	var flags: CliOptions = CliOptions.current()
	if DisplayServer.get_name() == "headless" or at_start and (flags.scale > 0 or not flags.screenshot.is_empty()):
		return
	var win: Window = _root()
	if win.mode == Window.MODE_MINIMIZED:
		return
	var usable: Vector2i = DisplayServer.screen_get_usable_rect().size
	var now: bool = is_full()
	var want: bool = wants_full(now, window_fits(usable, _title_bar()))
	if want != now:
		win.mode = Window.MODE_FULLSCREEN if want else Window.MODE_WINDOWED
	if win.mode == Window.MODE_WINDOWED and (win.size.x > usable.x or win.size.y + _title_bar() > usable.y):
		win.size = window_size_for(usable, _title_bar())
		win.move_to_center()


static func _title_bar() -> int:
	return DisplayServer.window_get_size_with_decorations().y - DisplayServer.window_get_size().y


## The largest whole scale of the picture, up to the default window's, that fits `usable` with `bar` px of title bar.
static func window_size_for(usable: Vector2i, bar: int) -> Vector2i:
	var most: int = Config.WINDOW_SIZE.x / Config.VIEW_SIZE.x
	return Config.VIEW_SIZE * clampi(mini(usable.x / Config.VIEW_SIZE.x, (usable.y - bar) / Config.VIEW_SIZE.y), 1, most)


## Whether the game is to fill the screen: the player's pick, else where the window does not fit (`fits`). A full screen it has already (`now`)
## stays: its own size says nothing of the window's.
func wants_full(now: bool, fits: bool) -> bool:
	if screen.is_empty():
		return now or not fits
	return screen == SCREEN_FULL


## Whether the default window (Config.WINDOW_SIZE), `bar` px of title bar and frame over and under it, fits `usable` (the screen without its
## taskbar). Its sides are not counted: Windows' side frames are invisible, and a 1920x1200 screen shows all of the picture.
static func window_fits(usable: Vector2i, bar: int) -> bool:
	return usable.x >= Config.WINDOW_SIZE.x and usable.y >= Config.WINDOW_SIZE.y + bar


## Whether the game fills the screen now.
static func is_full() -> bool:
	return _root().mode == Window.MODE_FULLSCREEN or _root().mode == Window.MODE_EXCLUSIVE_FULLSCREEN


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## The event `action` has now (its picked one, else the project's).
func event_for(action: StringName) -> InputEvent:
	_take_defaults()
	if keys.has(action):
		return keys[action]
	return _defaults[action] if _defaults.has(action) else null


## Gives `action` the event `ev`; an action that had `ev` gets `action`'s old one (a swap). Returns the swapped action ("" = none).
func bind(action: StringName, ev: InputEvent) -> StringName:
	var old: InputEvent = event_for(action)
	var swapped: StringName = &""
	for row: Array in ACTIONS:
		var other: StringName = row[0]
		if other != action and same_event(event_for(other), ev):
			_put(other, old)
			swapped = other
	_put(action, ev)
	return swapped


func reset_keys() -> void:
	keys.clear()
	pad.clear()


## Every action's controller button as it is now.
func pad_binds() -> Dictionary[StringName, String]:
	var out: Dictionary[StringName, String] = Pad.DEFAULTS.duplicate()
	for action: StringName in pad:
		out[action] = pad[action]
	return out


## bind() for the controller: gives `action` button `code`; the action that had it gets `action`'s old one. Returns that one ("" = none).
func bind_pad(action: StringName, code: String) -> StringName:
	var now: Dictionary[StringName, String] = pad_binds()
	var old: String = now[action]
	var swapped: StringName = &""
	for other: StringName in now:
		if other != action and now[other] == code:
			_put_pad(other, old)
			swapped = other
	_put_pad(action, code)
	return swapped


func _put_pad(action: StringName, code: String) -> void:
	if Pad.DEFAULTS[action] == code:
		pad.erase(action)
	else:
		pad[action] = code


func _put(action: StringName, ev: InputEvent) -> void:
	if _defaults.has(action) and same_event(ev, _defaults[action]):
		keys.erase(action)
	else:
		keys[action] = ev


## The Sfx bus under Master (made when the project has none).
static func ensure_buses() -> void:
	if AudioServer.get_bus_index(SFX_BUS) < 0:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, SFX_BUS)
		AudioServer.set_bus_send(i, &"Master")


static func _set_volume(bus: StringName, pct: int) -> void:
	var i: int = AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, pct <= 0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pct / 100.0, 0.0001)))


static func _take_defaults() -> void:
	if not _defaults.is_empty():
		return
	for row: Array in ACTIONS:
		var action: StringName = row[0]
		var evs: Array[InputEvent] = InputMap.action_get_events(action) if InputMap.has_action(action) else []
		if not evs.is_empty():
			_defaults[action] = evs[0]
			_default_rest[action] = evs.slice(1)


## `action` = its picked event, then its project extras that no action picked.
static func _rebuild(action: StringName, ev: InputEvent, picked: Array[InputEvent]) -> void:
	if ev == null or not InputMap.has_action(action):
		return
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ev)
	var rest: Array = _default_rest.get(action, [])
	for extra: Variant in rest:
		if not extra is InputEvent:
			continue
		var e: InputEvent = extra
		if not picked.any(func(p: InputEvent) -> bool: return same_event(p, e)):
			InputMap.action_add_event(action, e)


## A key (by its place on the keyboard) or a mouse button; anything else is null.
static func event_from(text: String) -> InputEvent:
	var parts: PackedStringArray = text.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int() or parts[1].to_int() <= 0:
		return null
	if parts[0] == "key":
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = parts[1].to_int() as Key
		return k
	if parts[0] == "mouse" and parts[1].to_int() <= MOUSE_BUTTON_XBUTTON2:
		var m: InputEventMouseButton = InputEventMouseButton.new()
		m.button_index = parts[1].to_int() as MouseButton
		return m
	return null


static func event_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: InputEventKey = ev as InputEventKey
		return "key:%d" % (k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	if ev is InputEventMouseButton:
		return "mouse:%d" % (ev as InputEventMouseButton).button_index
	return ""


static func same_event(a: InputEvent, b: InputEvent) -> bool:
	return a != null and b != null and event_text(a) == event_text(b) and not event_text(a).is_empty()


## What the HUD and the menu show for `ev` (a key's name or SHORT_KEYS, 좌클릭 ...).
static func label(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: InputEventKey = ev as InputEventKey
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return SHORT_KEYS.get(code, OS.get_keycode_string(code))
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "좌클릭"
			MOUSE_BUTTON_RIGHT:
				return "우클릭"
			MOUSE_BUTTON_MIDDLE:
				return "휠"  # playtest 12-11 (p2-menus-5a): short, like the keys
			MOUSE_BUTTON_WHEEL_UP:
				return "휠 위"
			MOUSE_BUTTON_WHEEL_DOWN:
				return "휠 아래"
		return "마우스 %d" % (ev as InputEventMouseButton).button_index
	return "?"


## What else the space bar may have been given to that an open crafting window has a use for.
const SPACE_TAKEN: Array[StringName] = [&"interact", &"toggle_inventory", &"craft_hand", &"drop", &"move_up", &"move_down", &"hotbar_prev", &"hotbar_next"]


## Whether the space bar makes the framed recipe there (Main._crafting_input): the left hand's Enter.
static func space_free() -> bool:
	return not SPACE_TAKEN.any(func(action: StringName) -> bool: return InputMap.has_action(action) and InputMap.action_get_events(action).any(is_space))


static func is_space(event: InputEvent) -> bool:
	return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_SPACE


## The label of the event `action` has in the running game (its first one): the prompts follow a changed key.
static func action_label(action: StringName) -> String:
	if Pad.on:
		return Pad.label_of(action)
	if not InputMap.has_action(action):
		return "?"
	var evs: Array[InputEvent] = InputMap.action_get_events(action)
	return label(evs[0]) if not evs.is_empty() else "?"
