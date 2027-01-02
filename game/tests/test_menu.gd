extends "res://tests/base_test.gd"
## 2-2 (game-concept §14 첫 화면): the start flags (no flag / --title = the menu, --hair / --outfit), the settings file (volumes, a picked key
## and its swap, a fixed key refused, back to the defaults, the prompts' key names), the body colours (presets, the shader only on the body,
## the character file's "colors" kept and an unknown one fitted), the start menu (its rows, a bad name refused, a new character and world
## into the save flags, which a Main opens: class, colours, seed; written on quit and listed back; 지우기 twice), and the pause menu
## (offline it stops the tree, Esc and 계속하기 go on, 저장하고 첫 화면으로 while down).
## Playtest 12-11 (p2-menus): a click on the panel's own buttons while a key is picked, the short key names, one 정말? at a time, the class
## line's key, 뒤로 keeping a character not saved yet, the pause menu's word while down.
## 2-4: 같이 하기: the addresses (what is typed, this machine's ranked, the last ones kept), every reason a session ends with in Korean (real
## refusal payloads), the timeout, the room and address screens and their flags, coming back to them after a failed start, the host's
## question. tests/test_net_menu.gd plays it in real processes.

const TICK: float = 1.0 / 60.0
const SaveWorldTest := preload("res://tests/test_save_world.gd")

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_menu_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_flags()
	await _check_settings()
	_check_lost_settings()
	_check_colors()
	await _check_title_and_start()
	await _check_peek()
	await _check_pause()
	await _check_bound_buttons()
	_check_addresses()
	_check_reasons()
	await _check_together_screens()
	await _check_to_title()
	SaveWorldTest._remove_dir(_dir)
	return failures


## The project's keys and full volume for the next files, even when this one stopped early.
func cleanup() -> void:
	GameSettings.new().apply()
	super.cleanup()


func _check_flags() -> void:
	check(CliOptions.parse(PackedStringArray()).wants_title(), "no flag: the menu")
	check(CliOptions.parse(PackedStringArray(["--title", "--save-dir=x"])).wants_title(), "--title: the menu")
	check(not CliOptions.parse(PackedStringArray(["--seed=3"])).wants_title(), "a flag: the game at once")
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--hair=2", "--outfit=5"]))
	check(o.errors.is_empty() and o.hair == 2 and o.outfit == 5, "--hair / --outfit")
	check(not CliOptions.parse(PackedStringArray(["--hair=%d" % BodyColors.HAIR_PRESETS.size()])).errors.is_empty(), "--hair past the presets")


## A settings file a power cut emptied, or one another program has for itself: what the player had set is neither gone without a word nor written over.
func _check_lost_settings() -> void:
	var path: String = _dir.path_join("lost.cfg")
	var mine: GameSettings = GameSettings.new()
	mine.path = path
	mine.sfx = 35
	mine.master = 60
	check(mine.save() and mine.save(), "setup: the settings and the ones before them")
	var good: PackedByteArray = FileAccess.get_file_as_bytes(path)
	for row: Array in [["empty", PackedByteArray()], ["zeros", _zeros(good.size())], ["its end zeros", good.slice(0, 20) + _zeros(good.size() - 20)]]:
		var bytes: PackedByteArray = row[1]
		_put_bytes(path, bytes)
		_put_bytes(path + SaveStore.BAK_EXT, good)
		var quiet: GameSettings = GameSettings.load_from(path, false)
		check(quiet.sfx == 35 and not GameSettings.broken and FileAccess.get_file_as_bytes(path) == bytes, "%s: the ones before it; left for the start menu to tell of" % row[0])
		var s: GameSettings = GameSettings.load_from(path)
		check(s.sfx == 35 and s.master == 60 and GameSettings.broken and not GameSettings.broken_none_before, "%s: the ones before it, and it is told" % row[0])
		s.sfx = 45
		check(s.save() and FileAccess.get_file_as_bytes(path + SaveStore.BAK_EXT) == good and FileAccess.get_file_as_bytes(path + SaveStore.BROKEN_EXT) == bytes, "%s: a save leaves the good ones there" % row[0])
		check(GameSettings.load_from(path).sfx == 45 and not GameSettings.broken, "%s: and is read back" % row[0])
	_put_bytes(path, PackedByteArray())
	_put_bytes(path + SaveStore.BAK_EXT, PackedByteArray())
	check(GameSettings.load_from(path).sfx == GameSettings.VOLUME_DEFAULT and GameSettings.broken_none_before, "both empty: the defaults, told as such")
	GameSettings.broken = false
	_put_bytes(path, "[keys]\n\ndash=\"key:69\"\n".to_utf8_buffer())
	check(GameSettings.label(GameSettings.load_from(path).event_for(&"dash")) == "E" and not GameSettings.broken, "a file with keys alone is a settings file")
	# Another program has it: the ones before it, and nothing over it till it can be read; then only what changed.
	mine.sfx = 80
	mine.shake = 50
	mine.bind(&"dash", GameSettings.event_from("key:69"))
	check(mine.save(), "setup: newer ones")
	_put_bytes(path + SaveStore.BAK_EXT, good)
	var newer: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_shut(path, true)
	if not SaveStore.held(path):
		_shut(path, false)
		note("no file can be denied to this user: what another program holds is not checked")
		return
	var early: GameSettings = GameSettings.load_from(path)
	check(early.sfx == 35 and GameSettings.held and not GameSettings.broken, "held: the ones before it, and it is told")
	GameSettings.held = false
	early.master = 10
	check(not early.save() and FileAccess.get_file_as_bytes(path + SaveStore.BAK_EXT) == good, "still held: not saved, nothing pushed out")
	_shut(path, false)
	check_eq(FileAccess.get_file_as_bytes(path), newer, "the file is as it was")
	check(early.save() and early.master == 10 and early.sfx == 80, "let go: read now, with what he changed since")
	early.aim_skills = true
	check(early.save(), "and once more")
	var back: GameSettings = GameSettings.load_from(path)
	check(back.master == 10 and back.sfx == 80 and back.shake == 50 and back.aim_skills and GameSettings.label(back.event_for(&"dash")) == "E" and not GameSettings.held, "the key he had picked is still his")
	# The camera's shake alone changed meanwhile: it alone goes over what the file has; a number the button does not go through is none.
	_shut(path, true)
	var calm: GameSettings = GameSettings.load_from(path)
	calm.shake = 0
	_shut(path, false)
	check(calm.save() and calm.shake == 0, "held, and the shake turned off")
	var after: GameSettings = GameSettings.load_from(path)
	check(after.shake == 0 and after.master == 10 and after.sfx == 80 and after.aim_skills and GameSettings.label(after.event_for(&"dash")) == "E", "the shake alone changed in the file")
	GameSettings.held = false
	_put_bytes(path, "[volume]\n\nsfx=70\n\n[screen]\n\nshake=30\n".to_utf8_buffer())
	var odd: GameSettings = GameSettings.load_from(path)
	check(odd.shake == GameSettings.SHAKES[0] and odd.sfx == 70, "a shake it does not know: as it is meant to be, and the rest as written")


## --low is for that run: what is written stays the player's own pick, until he picks in the panel.
func _check_low_flag(path: String) -> void:
	CliOptions.current().low = true
	var panel: SettingsPanel = add_node(SettingsPanel.new(GameSettings.load_from(path))) as SettingsPanel
	CliOptions.current().low = false
	panel._changed()
	check(View3D.low and panel._low.text == "가볍게" and not GameSettings.load_from(path).low, "--low, and another setting changed: cheap now, not in the file")
	panel._toggle_low()
	check(not View3D.low and panel._low.text == "좋게" and not GameSettings.load_from(path).low, "the button: the full one")
	panel._toggle_low()
	check(View3D.low and GameSettings.load_from(path).low, "again: the cheap one, his own pick now")
	panel._toggle_low()
	panel.queue_free()


static func _zeros(n: int) -> PackedByteArray:
	var out: PackedByteArray = []
	out.resize(n)
	return out


static func _put_bytes(path: String, bytes: PackedByteArray) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## Denies the reading of `path`, or allows it again.
static func _shut(path: String, on: bool) -> void:
	if OS.get_name() == "Windows":
		OS.execute("icacls", [path.replace("/", "\\"), "/deny" if on else "/remove:d", "*S-1-1-0:(RD)" if on else "*S-1-1-0"])
	else:
		OS.execute("chmod", ["000" if on else "644", path])


func _check_settings() -> void:
	var path: String = GameSettings.file_for(_dir)
	var s: GameSettings = GameSettings.load_from(path)
	check_eq(s.master, 100, "no file: full volume")
	check_eq(GameSettings.label(s.event_for(&"interact")), "F", "no file: the project's F")
	var g: InputEventKey = InputEventKey.new()
	g.physical_keycode = KEY_H  # R83: G is the drop key now
	check_eq(s.bind(&"interact", g), &"", "H was free")
	var e_key: InputEventKey = InputEventKey.new()
	e_key.physical_keycode = KEY_E
	check_eq(s.bind(&"dash", e_key), &"hotbar_next", "E held by hotbar_next: swapped")
	check_eq(GameSettings.label(s.event_for(&"hotbar_next")), "Space", "hotbar_next took dash's Space")
	s.sfx = 40
	check(s.save(), "settings written")
	var back: GameSettings = GameSettings.load_from(path)
	check_eq(back.sfx, 40, "volume read back")
	check_eq(GameSettings.label(back.event_for(&"interact")), "H", "picked key read back")
	# A file cut short: the defaults, but the old text stays beside it (the next save wrote the defaults over it).
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var torn: String = path.get_base_dir().path_join("torn.cfg")
	var out: FileAccess = FileAccess.open(torn, FileAccess.WRITE)
	out.store_buffer(whole.slice(0, whole.size() - 3))
	out.close()
	allow_error("ConfigFile parse error", -1)
	var quiet: GameSettings = GameSettings.load_from(torn, false)
	check(quiet.sfx == GameSettings.VOLUME_DEFAULT and not GameSettings.broken and FileAccess.file_exists(torn), "a game started by flags leaves it for the start menu to tell of")
	quiet.path = torn + "2"
	DirAccess.copy_absolute(torn, torn + "2")
	check(quiet.save() and FileAccess.get_file_as_bytes(torn + "2" + SaveStore.BROKEN_EXT) == whole.slice(0, whole.size() - 3), "but writes nothing over it")
	var fresh: GameSettings = GameSettings.load_from(torn)
	check(fresh.sfx == GameSettings.VOLUME_DEFAULT and GameSettings.broken and GameSettings.broken_none_before, "a torn file: the defaults, and it is told")
	check(fresh.save() and FileAccess.get_file_as_bytes(torn + SaveStore.BROKEN_EXT) == whole.slice(0, whole.size() - 3), "the old one kept beside it")
	GameSettings.broken = false
	fresh.sfx = 55
	check(fresh.save() and fresh.save() and FileAccess.get_file_as_bytes(torn + SaveStore.BROKEN_EXT) == whole.slice(0, whole.size() - 3),
		"and it stays there however often the settings are saved")
	check(s.save() and s.save() and not FileAccess.file_exists(path + SaveStore.BROKEN_EXT), "a whole file leaves none")
	DirAccess.remove_absolute(torn)
	check_eq(GameSettings.load_from(torn).sfx, 55, "the file gone (cut off while it was put in place): the one before it")
	# loop 12-23: a file from before an action had its key (R83: drop took G): the player's choice stays and no key does two things.
	for row: Array in [[{"dash": "key:71"}, "dash", "drop", "Space"], [{"dash": "key:71", "interact": "key:32"}, "dash", "drop", "F"],
			[{"interact": "key:71", "dash": "key:71"}, "dash", "drop", "Space"], [{"dash": "key:52"}, "dash", "drink_heal", "Space"]]:
		var kept: Dictionary = row[0]
		var cfg: ConfigFile = ConfigFile.new()
		for action: String in kept:
			cfg.set_value("keys", action, kept[action])
		cfg.save(path + ".r82")
		var old: GameSettings = GameSettings.load_from(path + ".r82")
		var chose: String = row[1]
		var moved: String = row[2]
		check_eq(GameSettings.label(old.event_for(StringName(moved))), row[3], "%s: %s goes where the chooser came from" % [kept, moved])
		var seen: Dictionary[String, StringName] = {}
		for a: Array in GameSettings.ACTIONS:
			var action: StringName = a[0]
			var text: String = GameSettings.event_text(old.event_for(action))
			check(not seen.has(text), "%s: %s is on %s and %s" % [kept, text, seen.get(text, &""), action])
			seen[text] = action
		check_eq(GameSettings.event_text(old.event_for(StringName(chose))), kept[chose], "the player's own choice stays")
	back.apply()
	check_eq(GameSettings.action_label(&"interact"), "H", "applied: the input map's first event")
	var arrows: Array[InputEvent] = InputMap.action_get_events(&"move_left")
	check_eq(arrows.size(), 2, "move_left keeps its arrow key")
	var bus: int = AudioServer.get_bus_index(GameSettings.SFX_BUS)
	check(bus >= 0 and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.4)) < 0.01, "효과음 bus at 40%")
	# The panel: a fixed key is refused, Esc keeps the old key.
	var panel: SettingsPanel = add_node(SettingsPanel.new(back)) as SettingsPanel
	panel._pick(&"dash")
	var f5: InputEventKey = InputEventKey.new()
	f5.physical_keycode = KEY_F5
	check(not panel.take(f5), "F5 (a development key) refused")
	panel._pick(&"dash")
	var esc: InputEventKey = InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	check(not panel.take(esc), "Esc keeps the old key")
	panel._pick(&"dash")
	var m4: InputEventMouseButton = InputEventMouseButton.new()
	m4.button_index = MOUSE_BUTTON_XBUTTON1
	m4.pressed = true
	check(panel.take(SettingsPanel.picked_event(m4)), "a mouse button taken")
	check_eq(GameSettings.action_label(&"dash"), "마우스 8", "dash on the side button")
	# Playtest 12-11 (p2-menus-2): while a key is picked, a click on one of the panel's own buttons is that button's (닫기 closes) and the
	# pick is off, as with Esc; a click on the waiting key button itself is the new key.
	await await_frames(2)  # the rows placed
	var closes: Array[int] = [0]
	panel.closed.connect(func() -> void: closes[0] += 1)
	panel._pick(&"move_up")
	_click(panel.find_child("Close", true, false) as Control)
	check(panel._waiting.is_empty() and closes[0] == 1, "a click on 닫기 while picking: no pick, the panel closes")
	check(GameSettings.label(back.event_for(&"move_up")) == "W" and GameSettings.label(back.event_for(&"use_item")) == "좌클릭",
		"and 위로 keeps W, 공격·사용 its left click")
	panel._pick(&"move_up")
	_click(panel._rows[&"move_up"])
	check(panel._waiting.is_empty() and GameSettings.label(back.event_for(&"move_up")) == "좌클릭",
		"a click on the waiting key button itself: the new key")
	# Playtest 12-11 (p2-menus-5a): short names where the engine's are long English words; the keys the playtest picked keep the panel at
	# its width, and every such key fits its button.
	var picks: Array[Array] = [[&"skill_1", KEY_KP_1, "숫1"], [&"skill_2", KEY_BRACKETLEFT, "["], [&"toggle_inventory", KEY_CAPSLOCK, "Caps"]]
	for row: Array in picks:
		var action: StringName = row[0]
		var code: Key = row[1]
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = code
		back.bind(action, k)
		check_eq(GameSettings.label(back.event_for(action)), str(row[2]), "%s reads %s" % [OS.get_keycode_string(code), row[2]])
	var mid: InputEventMouseButton = InputEventMouseButton.new()
	mid.button_index = MOUSE_BUTTON_MIDDLE
	back.bind(&"hotbar_swap", mid)
	check_eq(GameSettings.label(back.event_for(&"hotbar_swap")), "휠", "the wheel click reads 휠")
	panel._refresh()
	check(panel.get_combined_minimum_size().x <= SettingsPanel.SIZE.x, "with them the panel keeps its width (%s)" % panel.get_combined_minimum_size())
	var misfits: PackedStringArray = []
	for code: Key in [KEY_APOSTROPHE, KEY_SEMICOLON, KEY_BRACKETLEFT, KEY_BACKSLASH, KEY_BRACKETRIGHT, KEY_QUOTELEFT, KEY_KP_0, KEY_KP_MULTIPLY,
			KEY_KP_DIVIDE, KEY_KP_SUBTRACT, KEY_KP_PERIOD, KEY_KP_ADD, KEY_KP_ENTER, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK, KEY_BACKSPACE,
			KEY_PAGEUP, KEY_PAGEDOWN, KEY_INSERT, KEY_DELETE, KEY_ENTER, KEY_SHIFT, KEY_META]:
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = code
		back.bind(&"skill_1", k)
		panel._refresh()
		if panel._rows[&"skill_1"].get_combined_minimum_size().x > SettingsPanel.KEY_WIDTH:
			misfits.append(GameSettings.label(k))
	check(misfits.is_empty(), "every long-named key fits its button: %s" % ", ".join(misfits))
	back.reset_keys()
	back.apply()
	# One key, one action: the Left arrow picked for interact leaves move_left; the defaults give it back.
	var left: InputEventKey = InputEventKey.new()
	left.physical_keycode = KEY_LEFT
	back.bind(&"interact", left)
	back.apply()
	check_eq(InputMap.action_get_events(&"move_left").size(), 1, "move_left gives up the arrow interact took")
	back.reset_keys()
	back.apply()
	check_eq(InputMap.action_get_events(&"move_left").size(), 2, "the defaults give move_left its arrow back")
	check_eq(GameSettings.action_label(&"interact"), "F", "back to the project's keys")
	check_eq(GameSettings.action_label(&"dash"), "Space", "dash back on Space")
	# R91: the full screen: nothing picked: only where the default window does not fit, and one it has stays; a pick holds everywhere.
	check(GameSettings.window_fits(Vector2i(2560, 1400), 39) and GameSettings.window_fits(Vector2i(1920, 1152), 39), "1440p and 1920x1200: the window fits")
	check(not GameSettings.window_fits(Vector2i(1920, 1032), 39) and not GameSettings.window_fits(Vector2i(1920, 1080), 39), "1080p, taskbar or not: it does not")
	check_eq(GameSettings.window_size_for(Vector2i(1920, 1032), 39), Vector2i(1440, 810), "1080p: the window comes down to 3x")
	check_eq(GameSettings.window_size_for(Vector2i(3840, 2112), 39), Vector2i(1920, 1080), "4K: no larger than the default")
	check(back.screen.is_empty() and back.wants_full(false, false) and not back.wants_full(false, true) and back.wants_full(true, true), "no pick: as it fits")
	check_eq(panel._screen.text, "끔", "the button says how the window is")
	(panel.find_child("Screen", true, false) as Button).pressed.emit()
	check_eq(panel._screen.text, "켬", "a press: on")
	var full: GameSettings = GameSettings.load_from(path)
	check(full.screen == GameSettings.SCREEN_FULL and full.wants_full(false, true), "written, and read back")
	(panel.find_child("Screen", true, false) as Button).pressed.emit()
	check(panel._screen.text == "끔" and not GameSettings.load_from(path).wants_full(false, false), "again: the window, also where it does not fit")
	var odd: ConfigFile = ConfigFile.new()
	odd.set_value("screen", "mode", "sideways")
	odd.save(path + ".odd")
	check(GameSettings.load_from(path + ".odd").screen.is_empty(), "a mode it does not know: no pick")
	DirAccess.remove_absolute(path + ".odd")
	panel._low.text = "가볍게"
	check(panel.get_combined_minimum_size().x <= SettingsPanel.SIZE.x, "the row's longest words fit the panel (%s)" % panel.get_combined_minimum_size())
	panel._refresh()
	# R101: the picture as it is meant to be, or cheaper.
	check(panel._low.text == "좋게" and not View3D.low and not GameSettings.load_from(path + ".none").low, "no pick: the full picture")
	(panel.find_child("Low", true, false) as Button).pressed.emit()
	check(panel._low.text == "가볍게" and View3D.low and GameSettings.load_from(path).low, "a press: the cheap one, at once and written")
	(panel.find_child("Low", true, false) as Button).pressed.emit()
	check(panel._low.text == "좋게" and not View3D.low and not GameSettings.load_from(path).low, "again: the full one")
	_check_low_flag(path)
	for row: Array in [[panel._low, panel._shake], [panel._screen, panel._rumble], [panel._shake, panel._aim], [panel._rumble, panel._flash]] as Array[Array]:
		var over: Button = row[0]
		check_eq(over.find_valid_focus_neighbor(SIDE_BOTTOM), row[1], "down from %s: the row under it" % over.name)
	check_eq([panel._aim.find_valid_focus_neighbor(SIDE_TOP), panel._flash.find_valid_focus_neighbor(SIDE_TOP)], [panel._shake, panel._rumble], "and back up")
	for row: Array in [[panel._low, panel._screen], [panel._shake, panel._rumble], [panel._aim, panel._flash]] as Array[Array]:
		var by: Array[Button] = []
		by.assign(row)
		check(by[0].find_valid_focus_neighbor(SIDE_RIGHT) == by[1] and by[1].find_valid_focus_neighbor(SIDE_LEFT) == by[0], "across from %s, and back" % by[0].name)
	# The controller's own shake, another switch than the camera's: on till the player turns it off.
	check(panel._rumble.text == "켬" and Rumble.on and not GameSettings.load_from(path)._file().has_section_key("play", "rumble"), "no pick: it shakes in the hand")
	for on: bool in [false, true]:
		(panel.find_child("Rumble", true, false) as Button).pressed.emit()
		check(panel._rumble.text == ("켬" if on else "끔") and Rumble.on == on and GameSettings.load_from(path).rumble == on and PlayerCamera.shake_share == 1.0,
			"a press: %s, at once and written, the camera's as it was" % on)
	# The camera's shake: as it is, half, none.
	for want: Array in [["절반", 50], ["끔", 0], ["그대로", 100]]:
		var word: String = want[0]
		var pct: int = want[1]
		(panel.find_child("Shake", true, false) as Button).pressed.emit()
		check(panel._shake.text == word and PlayerCamera.shake_share == pct / 100.0 and GameSettings.load_from(path).shake == pct, "a press: %s, at once and written" % word)
	for said: Variant in ["none", 70, -5, true] as Array[Variant]:
		var by_hand: ConfigFile = ConfigFile.new()
		by_hand.set_value("screen", "shake", said)
		by_hand.save(path + ".odd")
		check_eq(GameSettings.load_from(path + ".odd").shake, 0 if said is int and said == -5 else 100, "shake written by hand as %s" % said)
	DirAccess.remove_absolute(path + ".odd")
	check(panel._aim.find_valid_focus_neighbor(SIDE_BOTTOM) == panel._list and panel._list.find_valid_focus_neighbor(SIDE_TOP) == panel._flash
		and panel._flash.find_valid_focus_neighbor(SIDE_BOTTOM) == panel._list, "and on, and back")
	# 번쩍임 줄이기: the light of skills flashes as it is meant to till the player says otherwise.
	check(panel._flash.text == "끔" and not CastFx.less and not GameSettings.load_from(path)._file().has_section_key("screen", "flash"), "no pick: they flash")
	for on: bool in [true, false]:
		(panel.find_child("Flash", true, false) as Button).pressed.emit()
		check(panel._flash.text == ("켬" if on else "끔") and CastFx.less == on and GameSettings.load_from(path).less_flash == on, "a press: less of it, %s, at once and written" % on)
	# docs/design/combat.md "겨누어 보기": a skill goes at the press till the player picks the other.
	check(panel._aim.text == "누르자마자" and not SkillAim.on and not GameSettings.load_from(path).aim_skills, "no pick: a skill goes at the press")
	(panel.find_child("Aim", true, false) as Button).pressed.emit()
	check(panel._aim.text == "겨누다 뗄 때" and SkillAim.on and GameSettings.load_from(path).aim_skills, "a press: aimed while the key is down, at once and written")
	(panel.find_child("Aim", true, false) as Button).pressed.emit()
	check(not SkillAim.on and not GameSettings.load_from(path).aim_skills, "again: as it was")
	for said: Variant in ["yes", 1, "TRUE", "", true] as Array[Variant]:
		var by_hand: ConfigFile = ConfigFile.new()
		by_hand.set_value("play", "aim_skills", said)
		by_hand.save(path)
		check_eq(GameSettings.load_from(path).aim_skills, said is bool, "written by hand as %s (%s)" % [said, type_string(typeof(said))])
	DirAccess.remove_absolute(path)  # the menu below reads no changed keys


## A left click (pressed and let go) pushed into the window at the middle of `c`, as tests/fixtures/menu_driver.gd clicks.
func _click(c: Control) -> void:
	var at: Vector2 = c.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		tree.root.push_input(e, true)


func _check_colors() -> void:
	check(BodyColors.material(0, 0) == null, "preset 0, 0: no shader")
	for i: int in range(1, BodyColors.HAIR_PRESETS.size()):
		var r: Array[Color] = BodyColors.ramp_for(BodyColors.HAIR, BodyColors.HAIR_PRESETS[i])
		check(r[0].v >= r[r.size() - 1].v, "hair preset %d keeps light to dark" % i)
		check(r[0] != BodyColors.HAIR[0], "hair preset %d is another colour" % i)
	var m: ShaderMaterial = BodyColors.material(2, 3)
	var count: int = m.get_shader_parameter(&"count") if m != null else 0
	check_eq(count, BodyColors.HAIR.size() + BodyColors.OUTFIT.size(), "both ramps swapped")
	var c: Character = add_node(Character.new()) as Character
	c.set_colors(2, 3)
	check(c.body.material != null, "the body has the swap")
	for slot: StringName in c.slots:
		check(c.slots[slot].material == null, "signature layer %s keeps its colours" % slot)
	# The character file: kept, missing = 0, an unknown preset fitted to 0.
	var sheet: CharacterSave.Sheet = CharacterSave.Sheet.new()
	sheet.class_id = "archer"
	sheet.hair = 4
	sheet.outfit = 1
	var r1: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(sheet))
	check(r1.ok() and r1.character.hair == 4 and r1.character.outfit == 1 and r1.fitted.is_empty(), "colors read back")
	var text: String = CharacterSave.encode(sheet).get_string_from_ascii()
	var old: String = text.replace('"colors"', '"colours_unknown"')
	var r2: CharacterSave.Result = CharacterSave.read(old.to_ascii_buffer())
	check(r2.ok() and r2.character.hair == 0 and r2.character.outfit == 0, "a file without colors (before 2-2): drawn colours")
	var bad: String = text.replace('"hair": 4', '"hair": 99')
	var r3: CharacterSave.Result = CharacterSave.read(bad.to_ascii_buffer())
	check(r3.ok() and r3.character.hair == 0 and r3.fitted.size() == 1, "an unknown hair preset: fitted to 0")


func _title() -> TitleMenu:
	TitleMenu._booted = true  # the runner's own flags must not forward it to the game
	var t: TitleMenu = TitleMenu.new()
	t.options_override = CliOptions.parse(PackedStringArray(["--title", "--save-dir=" + _dir]))
	add_node(t)
	return t


func _check_title_and_start() -> void:
	var t: TitleMenu = _title()
	await await_frames(1)
	check_eq(t.screen, TitleMenu.Screen.MAIN, "the menu opens on its first screen")
	check(t.character_rows().is_empty() and t.world_rows().is_empty(), "an empty saves folder")
	# Every screen fits the view of a 16:9 window.
	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
	t.size = Vector2(Config.VIEW_SIZE)
	for s: TitleMenu.Screen in t._screens:
		t.show_screen(s)
		await await_frames(2)
		var r: Rect2 = (t._screens[s].get_child(0) as Control).get_global_rect()
		check(Rect2(Vector2.ZERO, t.size).encloses(r), "screen %s lies on the screen (%s of %s)" % [TitleMenu.Screen.keys()[s], r, t.size])
	# loop 12-24: and with the longest names there may be (32 Hangul syllables): the buttons beside them stay on it.
	var long: String = "가".repeat(Config.SAVE_NAME_MAX)
	check(TitleMenu.cut_name(long.left(31) + "나") != TitleMenu.cut_name(long.left(31) + "다"), "names that differ at the end stay apart")
	check_eq(TitleMenu.cut_name("abcdefghijklmnopqrstuvwxyz"), "abcdefghijklmnopqrstuvwxyz", "a Latin one of 26 is whole")
	for path: String in [t.store.character_path(long), t.store.world_path(long)]:
		SaveWorldTest._write(path, PackedByteArray([1, 2, 3]))
	t.picked_character = long
	t.room_world = long
	for s: TitleMenu.Screen in [TitleMenu.Screen.CHARACTERS, TitleMenu.Screen.WORLDS, TitleMenu.Screen.MODE, TitleMenu.Screen.ROOM, TitleMenu.Screen.JOIN] as Array[TitleMenu.Screen]:
		t.show_screen(s)
		await await_frames(2)
		var r: Rect2 = (t._screens[s].get_child(0) as Control).get_global_rect()
		check(Rect2(Vector2.ZERO, t.size).encloses(r), "long names: screen %s lies on the screen (%s of %s)" % [TitleMenu.Screen.keys()[s], r, t.size])
	for path: String in [t.store.character_path(long), t.store.world_path(long)]:
		SaveStore.remove(path)
	t.picked_character = ""
	t.room_world = ""
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Playtest 12-11 (p2-menus-6): the paladin's line says the key picked in 설정 after the screen was built.
	var g_key: InputEventKey = InputEventKey.new()
	g_key.physical_keycode = KEY_G
	var rebound: GameSettings = GameSettings.new()
	rebound.bind(&"interact", g_key)
	rebound.apply()
	t.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	check(t._class_only.text.begins_with("G 키로"), "새 캐릭터 after interact went to G: %s" % t._class_only.text)
	GameSettings.new().apply()  # the project's keys again
	t.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	t._char_name.text = "Bad Name!"
	check(not t.create_character(), "a name with a space and ! refused")
	check(not t._char_error.text.is_empty(), "and why is shown")
	# Playtest 12-11 (start-10): Enter on a refused name keeps the field taking keys, and Enter in a new world's name tries it like 만들기.
	check(t._char_name.keep_editing_on_text_submit and t._world_name.keep_editing_on_text_submit and t._world_seed.keep_editing_on_text_submit,
		"after Enter the name fields still take keys")
	t._world_name.text = "Bad World!"
	t._world_error.text = ""
	t._world_name.text_submitted.emit(t._world_name.text)
	check(not t._world_error.text.is_empty(), "Enter in the world's name tries it (refused here, and why is shown)")
	t._char_name.text = "안나"  # R83 (start-10): a Hangul name
	t.set_new_class("archer")
	t.step_color(-1, 2)
	t.step_color(1, -1)
	check(t._preview.body.material != null, "the preview shows the colours")
	check(t.create_character(), "a new character")
	check_eq(t.screen, TitleMenu.Screen.MODE, "on to alone, a room or a friend's room (2-4)")
	# Playtest 12-11 (p2-menus-3): 뒤로 (the button, or Esc) while the new character has no file yet: 새 캐릭터 as it was made, not a list
	# without it.
	var esc_back: InputEventAction = InputEventAction.new()
	esc_back.action = &"ui_cancel"
	esc_back.pressed = true
	for how: String in ["뒤로", "Esc"]:
		if how == "Esc":
			t._unhandled_input(esc_back)
		else:
			_button_in(t._screens[TitleMenu.Screen.MODE], "뒤로").pressed.emit()
		check(t.screen == TitleMenu.Screen.NEW_CHARACTER and t._char_name.text == "안나" and t.new_class == "archer"
			and t._class_buttons["archer"].button_pressed and t._hair_label.text == BodyColors.hair_name(2),
			"%s before its first world: 새 캐릭터 with 안나, the archer and her colours (%s)" % [how, t._char_name.text])
		check(t.create_character() and t.screen == TitleMenu.Screen.MODE, "and 만들기 again")
	t.pick_mode(false)
	check_eq(t.screen, TitleMenu.Screen.WORLDS, "혼자 하기: on to the worlds")
	t.show_screen(TitleMenu.Screen.NEW_WORLD)
	t._world_name.text = "w1"
	t._world_seed.text = "abc"
	check(not t.create_world(), "a seed that is no number refused")
	var flags: CliOptions = t.start_flags("w1", 7)
	check(flags.errors.is_empty(), "the menu's flags parse: %s" % ", ".join(flags.errors))
	check(flags.world_name == "w1" and flags.character_name == "안나" and flags.class_id == "archer" and flags.world_seed == 7,
		"world, character, class and seed")
	check_eq(flags.hair, 2, "hair preset 2")
	check_eq(flags.outfit, BodyColors.OUTFIT_PRESETS.size() - 1, "outfit stepped back past 0")
	check_eq(flags.save_root(), _dir, "the menu's saves folder")
	check(not flags.no_save, "it saves")
	t._no_save = true
	check(t.start_flags("w1", 7).no_save, "a menu opened with --no-save starts games that do not")
	t._no_save = false
	for bad: Array in [["_abc", "시작"], ["-1", "시작"], ["con", "Windows"], ["COM1", "Windows"], ["_a b", "까지"], ["a.b", "까지"], ["", "넣으세요"], ["ㅋㅋ", "낱글자"], ["바다ㅎ", "낱글자"], ["\u1112\u1161", "낱글자"]]:
		var why: String = t._name_refusal(str(bad[0]), false)
		check(why.contains(str(bad[1])), "the name '%s': %s" % [bad[0], why])
	var zero: CliOptions = t.start_flags("w1", 0)
	check(zero.seed_given and zero.world_seed == 0, "seed 0 is a seed like any other")
	# The Main those flags open (main.tscn as the menu starts it, without changing the runner's scene).
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = flags
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	check(main.player != null and main.player.class_id() == "archer", "the game starts with the new archer")
	check(main.player.character.hair_color == 2 and main.player.character.body.material != null, "in its colours")
	check_eq(main.world.data.world_seed, 7, "in the new world of seed 7")
	main.get_parent().remove_child(main)
	main.free()  # quit: written on _exit_tree
	var rows: Array[Array] = t.character_rows()
	var listed: bool = rows.size() == 1 and str(rows[0][1]) == "안나 · 아처" and str(rows[0][2]) == "true"
	check(listed, "the menu lists 안나 · 아처: %s" % str(rows))
	var wrows: Array[Array] = t.world_rows()
	check(wrows.size() == 1 and str(wrows[0][1]) == "w1 · 지형 번호 7", "and w1 · 지형 번호 7: %s" % str(wrows))
	Village.new_kind = Village.Kind.RIVER
	check_eq(str(t.world_rows()[0][1]), "w1 · 지형 번호 7 · 옛 마을", "R130: where a new world is the river village's, another says so")
	var longest: String = "%s · 지형 번호 %d · %s" % [TitleMenu.cut_name("가".repeat(Config.SAVE_NAME_MAX)), 999999999999999999, NamesKo.OLD_VILLAGE]
	check(UiText.width(longest) <= 400, "the longest such row stands in the list beside 지우기 (%d px)" % UiText.width(longest))
	Village.new_kind = Village.Kind.NONE
	var saved: CharacterSave.Result = CharacterSave.load_from(t.store.character_path("안나"))
	check(saved.ok() and saved.character.hair == 2, "the colours are in 안나's file")
	# A saved character and world: no --class, no colours, no seed (theirs).
	t.picked_character = "안나"
	var again: CliOptions = t.start_flags("w1", 99)
	check(again.class_id.is_empty() and again.hair == 0 and not again.seed_given, "a saved one's flags give only the names")
	t.show_screen(TitleMenu.Screen.MODE)
	_button_in(t._screens[TitleMenu.Screen.MODE], "뒤로").pressed.emit()
	check_eq(t.screen, TitleMenu.Screen.CHARACTERS, "a saved one's 뒤로: the list")
	# 지우기 of a world whose last save is not in place yet (something stands where its backup goes, as when another program holds it): nothing
	# goes and the list says why; the way free, the character of that save is the new one before the world goes.
	var w0: String = t.store.world_path("w0")  # w1 again, first in the list
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(t.store.world_path("w1"))
	saved.character.hair = 3
	saved.character.place_world = "w0"
	saved.character.place_map = Config.MAP_DUNGEON
	saved.character.bag_world = "w1"
	saved.character.bag_map = Config.MAP_SURFACE
	SaveWorldTest._write(w0, bytes)
	SaveWorldTest._write((w0 + SaveStore.BAK_EXT).path_join("x"), PackedByteArray([1]))
	check_eq(t.store.write_together([SaveStore.part(w0, bytes),
		SaveStore.part(t.store.character_path("안나"), CharacterSave.encode(saved.character))]), "", "a save that waits")
	t.show_screen(TitleMenu.Screen.WORLDS)
	_press_delete(t._world_list)
	check(FileAccess.file_exists(w0) and t._world_list_error.visible, "held: the world stays, with the reason (%s)" % t._world_list_error.text)
	SaveWorldTest._remove_dir(w0 + SaveStore.BAK_EXT)
	await await_frames(1)
	(t._world_list.get_child(0).get_child(1) as Button).grab_focus()  # the keyboard's way there
	_press_delete(t._world_list)
	check(not SaveStore.exists(w0) and not t._world_list_error.visible, "free: the world is gone")
	await await_frames(1)
	check(t.get_viewport().gui_get_focus_owner() != null, "and the keyboard is on a button of the list still")
	var kept: CharacterSave.Sheet = CharacterSave.load_from(t.store.character_path("안나")).character
	check_eq(kept.hair, 3, "and its character is the last save's")
	check(kept.place_world.is_empty() and kept.bag_world == "w1", "who comes back to no dungeon of a new world of its name, but knows a bag elsewhere")
	# Its file saved long ago, maybe by a newer build with words this one does not know: only the place and the bag go.
	kept.place_world = "w0"
	kept.place_map = Config.MAP_DUNGEON
	kept.hp = 41
	var old: String = CharacterSave.encode(kept).get_string_from_ascii()
	var stamp: String = JSON.parse_string(old)["saved"]
	old = old.replace(stamp, "2026-01-02T03:04:05").replace("\"hp\"", "\"later\": [1, 2.5], \"hp\"")
	var less: Dictionary = JSON.parse_string(CharacterSave.without_world(old.to_ascii_buffer(), "w0").get_string_from_ascii())
	var whole: Dictionary = JSON.parse_string(old)
	check(whole.erase("place") and less == whole, "the rest of the file is as it was")
	check(CharacterSave.without_world(old.to_ascii_buffer(), "w1").get_string_from_ascii().contains("\"map\": 1") \
		and CharacterSave.without_world(old.to_ascii_buffer(), "w2").is_empty(), "a bag's world; and one he has nothing in")
	# Another world's last save that is not in place yet, with a character who has a place in the deleted one: both are there after it.
	SaveWorldTest._write(w0, bytes)
	kept.place_world = "w0"
	kept.place_map = Config.MAP_DUNGEON
	kept.hair = 2
	SaveWorldTest._write(t.store.character_path("안나"), CharacterSave.encode(kept))
	kept.hair = 4
	var w1: String = t.store.world_path("w1")
	var newer: WorldSave.Saved = WorldSave.read(bytes)
	SaveWorldTest._remove_dir(w1 + SaveStore.BAK_EXT)
	DirAccess.remove_absolute(w1 + SaveStore.BAK_EXT)
	SaveWorldTest._write((w1 + SaveStore.BAK_EXT).path_join("x"), PackedByteArray([1]))
	check_eq(t.store.write_together([SaveStore.part(w1, bytes), SaveStore.part(t.store.character_path("안나"), CharacterSave.encode(kept))]), "",
		"setup: w1's save waits (%s)" % newer.ok())
	var note: int = Array(DirAccess.get_files_at(_dir)).filter(func(f: String) -> bool: return f.ends_with(SaveStore.NOTE_EXT)).size()
	check_eq(note, 1, "setup: its note is there")
	t.show_screen(TitleMenu.Screen.WORLDS)
	_press_delete(t._world_list)
	check(not SaveStore.exists(w0), "w0 is gone")
	SaveWorldTest._remove_dir(w1 + SaveStore.BAK_EXT)
	check_eq(t.store.finish([w1]), "", "the way free: w1's save is put in place")
	var after: CharacterSave.Sheet = CharacterSave.load_from(t.store.character_path("안나")).character
	check(after.hair == 4 and FileAccess.get_file_as_bytes(w1) == bytes, "with its character's (%d)" % after.hair)
	await await_frames(1)
	# Playtest 12-11 (p2-menus-4): one 정말? at a time, and the armed button keeps its width.
	SaveWorldTest._write(t.store.character_path("하나"), CharacterSave.encode(saved.character))
	t.show_screen(TitleMenu.Screen.CHARACTERS)
	await await_frames(2)
	var del_a: Button = t._char_list.get_child(0).get_child(1) as Button
	var del_z: Button = t._char_list.get_child(1).get_child(1) as Button
	var wide: float = del_z.size.x
	del_z.pressed.emit()
	del_a.pressed.emit()
	await await_frames(2)
	check(del_a.text == "정말?" and del_z.text == "지우기", "arming 안나's 지우기 puts 하나's back: one 정말?")
	check_eq(del_a.size.x, wide, "the armed 지우기 keeps its width")
	del_z.pressed.emit()
	check(SaveStore.exists(t.store.character_path("하나")) and del_a.text == "지우기", "하나's 지우기 after that only asks")
	del_z.pressed.emit()
	check(not SaveStore.exists(t.store.character_path("하나")), "and the next press removes 하나")
	# R91: a character that holds a boss's relic: a question of its own after 정말?, the keyboard on 취소, and Esc keeps it too.
	for id: StringName in [Config.BOSS_RELIC, Config.SAINT_RELIC] as Array[StringName]:
		var holder: CharacterSave.Sheet = CharacterSave.load_from(t.store.character_path("안나")).character
		holder.stacks[5] = ItemStack.new(id, 1, ItemDB.Grade.NONE)
		SaveWorldTest._write(t.store.character_path("가온"), CharacterSave.encode(holder))
		for way: String in ["취소", "Esc", "지우기"]:
			t.show_screen(TitleMenu.Screen.CHARACTERS)
			_press_delete(t._char_list)
			await await_frames(2)
			check(t.screen == TitleMenu.Screen.RELIC and SaveStore.exists(t.store.character_path("가온")), "%s: asked before it goes" % id)
			check(t._relic_text.text.replace("\n", " ").contains(NamesKo.josa(NamesKo.item(id), "을", "를")) and t._relic_title.text.contains("가온"),
				"with its name and the relic's: %s" % t._relic_text.text)
			var asked: Control = t._screens[TitleMenu.Screen.RELIC]
			check_eq(t.get_viewport().gui_get_focus_owner(), _button_in(asked, "취소"), "the keyboard is on 취소")
			var box: Control = asked.get_child(0) as Control
			check(box.size.x <= 480.0 and box.size.y <= 270.0 - TitleMenu.NAME_HEIGHT - 6.0, "the question fits the view (%s)" % box.size)
			if way == "Esc":
				var out: InputEventAction = InputEventAction.new()
				out.action = &"ui_cancel"
				out.pressed = true
				t._unhandled_input(out)
			else:
				_button_in(asked, way).pressed.emit()
			check_eq(t.screen, TitleMenu.Screen.CHARACTERS, "%s: back to the list" % way)
			check_eq(SaveStore.exists(t.store.character_path("가온")), way != "지우기", "%s: %s" % [way, "gone" if way == "지우기" else "kept"])
	# 지우기 twice.
	t.show_screen(TitleMenu.Screen.CHARACTERS)
	var row: HBoxContainer = t._char_list.get_child(0) as HBoxContainer
	var del: Button = row.get_child(1) as Button
	del.pressed.emit()
	check(SaveStore.exists(t.store.character_path("안나")), "the first 지우기 only asks")
	del.pressed.emit()
	check(not SaveStore.exists(t.store.character_path("안나")), "the second removes the file and its backup")


## The first button under `root` that says `text`.
static func _button_in(root: Node, text: String) -> Button:
	for n: Node in root.find_children("*", "Button", true, false):
		if (n as Button).text == text:
			return n as Button
	return null


## 지우기 pressed twice in the first row of `list`.
static func _press_delete(list: VBoxContainer) -> void:
	var b: Button = list.get_child(0).get_child(1) as Button
	b.pressed.emit()
	b.pressed.emit()


## 새 캐릭터 tells of the picked class's weapon and three skills: pointed at, each says what it does beside the figure that does it.
func _check_peek() -> void:
	var t: TitleMenu = _title()
	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
	t.size = Vector2(Config.VIEW_SIZE)
	t.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	var peek: ClassPeek = t._peek
	peek.set_process(false)  # by hand below
	for id: String in Config.CLASSES:
		t.pick_class(id)
		await await_frames(2)
		var panel: Rect2 = (t._screens[TitleMenu.Screen.NEW_CHARACTER].get_child(0) as Control).get_global_rect()
		check(Rect2(Vector2.ZERO, t.size).encloses(panel) and panel.encloses(peek.get_global_rect()), "%s: all of it lies on the screen (%s)" % [id, panel])
		check(t._preview.action == ItemDB.get_def(Combat.class_weapon(id)).action and not peek.card.visible, "%s, picked: strikes a blow, and no card is in the way" % id)
		for i: int in peek._buttons.size():
			var b: Button = peek._buttons[i]
			var what: StringName = Combat.class_weapon(id) if i == 0 else Skills.kit_skill(id, ClassPeek.SLOTS[i - 1])
			var says: String = NamesKo.item(what) if i == 0 else NamesKo.skill(what)
			check(b.text == says and b.icon != null, "%s's %d: %s and its picture (%s)" % [id, i, says, b.text])
			b.mouse_entered.emit()
			check(peek.card.visible and peek.card.content.title == says and peek.card.content.blocks.size() > 1, "%s: its card" % says)
			check(Rect2(Vector2.ZERO, t.size).encloses(Rect2(peek.card.rect)) and not Rect2(peek.card.rect).intersects(t._stage.get_global_rect())
				and not Rect2(peek.card.rect).intersects(peek.get_global_rect()), "%s: which hides neither the figure nor the buttons (%s)" % [says, peek.card.rect])
			var anim: int = ItemDB.get_def(what).action if i == 0 else Skills.num_i(what, "anim")
			check(t._preview.action == anim and t._preview.direction == RigData.Dir.EAST and t._preview.tick == 0, "%s: the figure does it, from its beginning (%d)" % [says, t._preview.action])
			peek._process((Player.action_ticks(anim) - 1.5) / Config.NET_TICK_RATE)
			b.pressed.emit()
			check(t._preview.tick > 0 and t._preview.land > 0, "%s: a click does not begin it again" % says)
			peek._process(3.0 / Config.NET_TICK_RATE)
			check(t._preview.action < 0 and t._preview.direction == RigData.Dir.SOUTH and t._preview.walking and peek.card.visible, "%s: once, and it walks on" % says)
			b.pressed.emit()
			check(t._preview.action == anim, "%s: now a click does" % says)
			b.mouse_exited.emit()
			check(not peek.card.visible, "%s: the card goes with the mouse" % says)
	peek._buttons[1].mouse_entered.emit()
	peek._buttons[2].focus_entered.emit()
	peek._buttons[1].mouse_exited.emit()
	check(peek.card.visible and peek.card.content.title == peek._buttons[2].text, "the card is of the last one pointed at")
	t.show_screen(TitleMenu.Screen.CHARACTERS)
	check(not peek.card.visible and t._preview.action < 0, "no card over another screen")
	t.get_parent().remove_child(t)
	t.free()


## Loop 12-26: actions moved to mouse buttons and to Enter, in the open windows.
func _check_bound_buttons() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village", "--save-dir=" + _dir]))
	add_node(main)
	await await_frames(2)
	var side: InputEventMouseButton = _button(MOUSE_BUTTON_XBUTTON1, Vector2.ZERO)
	_bound(&"toggle_inventory", side)
	var on_bag: Vector2 = Vector2(Hud.slot_origin(12, main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(8, 8)
	_press(MOUSE_BUTTON_XBUTTON1, on_bag, main)
	check(main.hud.open, "the side button opens the bag")
	_press(MOUSE_BUTTON_XBUTTON1, on_bag, main)
	check(not main.hud.open, "and closes it with the pointer on it")
	# A skill on the left button: a click on the open bag is the bag's.
	main.hud.set_open(true)
	_bound(&"dash", _button(MOUSE_BUTTON_RIGHT, Vector2.ZERO))
	main.player._keys_taken = -1
	_press(MOUSE_BUTTON_RIGHT, on_bag, main)
	check_eq(main.player._keys_taken, Engine.get_physics_frames(), "a dash on the right button: no dash from the bag")
	main.hud.set_open(false)
	# The pick-up key on the left button: a click beside the window makes nothing, Enter does.
	_bound(&"interact", _button(MOUSE_BUTTON_LEFT, Vector2.ZERO))
	main.player.inventory.clear()
	main.player.inventory.add(&"log", 30)
	main.toggle_hand()
	if check(main.crafting_open(), "setup: the hand crafting is open"):
		main._crafting_input(_button(MOUSE_BUTTON_LEFT, Vector2(3, 200)))
		check_eq(main.player.inventory.count_of(&"log"), 30, "a click beside the window spends nothing")
		check(not NamesKo.hint("craft").contains("좌클릭"), "nor does its hint name the click twice (%s)" % NamesKo.hint("craft"))
		_bound(&"interact", _button(MOUSE_BUTTON_RIGHT, Vector2.ZERO))
		_press(MOUSE_BUTTON_RIGHT, on_bag, main)
		main._crafting_input(_button(MOUSE_BUTTON_RIGHT, Vector2(3, 200)))
		check_eq(main.player.inventory.count_of(&"log"), 30, "on the right button: neither a click on the bag nor one beside the window")
		check(not main.crafting_open() and not NamesKo.hint("craft").contains("우클릭"), "it closes the window, and is not named")
		_bound(&"interact", _key(KEY_SPACE))
		check_eq(NamesKo.hint("craft"), "클릭 · Enter: 만들기", "Space opens and closes: not named as what makes")
		main.toggle_hand()
		main._crafting_input(_key(KEY_SPACE))
		check(not main.crafting_open() and main.player.inventory.count_of(&"log") == 30, "and makes nothing")
		_bound(&"interact", _key(KEY_ENTER))
		check_eq(NamesKo.hint("craft"), "클릭 · Space: 만들기", "nor is Enter, if that does")
		main.toggle_hand()
		_bound(&"craft_hand", _key(KEY_ENTER))
		check(not NamesKo.hint("craft").contains("Enter") and NamesKo.hint("buy").contains("Enter"), "Enter closes it: not named as what makes (%s)" % NamesKo.hint("craft"))
		main._crafting_input(_key(KEY_ENTER))
		check(not main.crafting_open() and main.player.inventory.count_of(&"log") == 30, "the key that opened it closes it")
	GameSettings.new().apply()
	main.get_parent().remove_child(main)
	main.free()


static func _bound(action: StringName, ev: InputEvent) -> void:
	var s: GameSettings = GameSettings.new()
	s.bind(action, ev)
	s.apply()


static func _button(b: MouseButton, at: Vector2) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = b
	e.pressed = true
	e.position = at
	return e


static func _key(k: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	return e


## Button `b` pressed and let go over view px `at` of the HUD.
static func _press(b: MouseButton, at: Vector2, main: Main) -> void:
	for down: bool in [true, false]:
		var e: InputEventMouseButton = _button(b, main.hud.canvas.get_global_transform_with_canvas() * at)
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func _check_pause() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	check(main.pause_menu != null and not main.pause_menu.is_open(), "the pause menu is there, closed")
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	main.hud.note("a note", 10000)
	main._unhandled_input(esc)
	check(main.pause_menu.is_open() and main.get_tree().paused, "Esc: offline the game stops")
	main.hud._note_until[0] = Time.get_ticks_msec() + 40  # a note with a little left: the pause is longer
	OS.delay_msec(80)
	main.pause_menu._unhandled_input(esc)
	check(not main.pause_menu.is_open() and not main.get_tree().paused, "Esc again: it goes on")
	check(main.hud._note_until[0] > Time.get_ticks_msec(), "the note's time stood still in the pause")
	main.pause_menu.open()
	check(not main.pause_menu._note.visible, "standing: no word about leaving")
	var to_title: Button = main.pause_menu.find_child("ToTitle", true, false) as Button
	to_title.mouse_entered.emit()
	check(to_title.has_focus(), "the button under the mouse takes the focus: one button lit")
	(main.pause_menu.find_child("Resume", true, false) as Button).pressed.emit()
	check(not main.get_tree().paused, "계속하기: it goes on")
	main.hud.set_open(true)
	main._unhandled_input(esc)
	check(not main.hud.open and not main.pause_menu.is_open() and not main.get_tree().paused, "Esc with the Tab inventory open closes it, no pause")
	main._unhandled_input(esc)
	check(main.pause_menu.is_open(), "the next Esc pauses")
	main.pause_menu._unhandled_input(esc)
	check(not main.get_tree().paused, "and the Esc after it goes on")
	# A client (--join: not from the start menu) with the menu open when its host goes: the game is its own now, so the menu stops it.
	var p: Player = main.player
	for pair: Array in [[p.died, main._on_died], [p.respawn_due, main._on_respawn_due], [p.hurt, main._on_hurt]]:
		var sig: Signal = pair[0]
		var to: Callable = pair[1]
		sig.disconnect(to.bind(p))  # a client's are not connected; _go_offline_combat connects them
	main.net.role = NetSession.Role.CLIENT
	main.pause_menu.open()
	check(not main.get_tree().paused and p.ui_locked, "in a session: only a cover")
	main.hud.dead_waits = true
	main._on_net_ended("lost the host", NetSession.EXIT_FAILED)
	check(not main.hud.dead_waits, "alone now: no line about an altar someone carries")
	check(main.pause_menu.is_open() and main.get_tree().paused and not p.ui_locked and main.pause_menu._title.text == "일시정지",
		"the host went: the same menu stops the game (%s)" % main.pause_menu._title.text)
	main.pause_menu.close()
	check(not main.get_tree().paused, "and lets it go on")
	# The press that closed it (Space or a click on 계속하기, over within the frame) is still "just pressed" for the next tick: nobody's. Alone,
	# where nothing locks the player.
	main.pause_menu.open()
	check(not main.pause_menu._locked_here and main.get_tree().paused, "alone the game stops, the player is not locked")
	for action: StringName in [&"use_item", &"dash"]:
		Input.action_press(action)
	main.pause_menu.close()
	var first: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, p.sim_position, true, true, true, true, false, true, 1)
	check(not first.dash and first.anim < 0 and first.op == NetProtocol.Op.NONE, "the click on 계속하기 is no blow, dash or skill")
	for action: StringName in [&"use_item", &"dash"]:
		Input.action_release(action)
	await await_frames(3)
	main.pause_menu.open()
	main.pause_menu.close()
	p.make_frame(Vector2i.ZERO, p.sim_position, true, false, true, false)
	check(not p._hold_taken, "closed with Esc: a button held since before is not swallowed")
	# One that went down in the menu (on a slider) is, until it is up; let go in there, it is not.
	for let_go: bool in [false, true]:
		p.clear_input_buffer()
		p.make_frame(Vector2i.ZERO, p.sim_position, true, false, false)
		await await_frames(3)
		main.pause_menu.open()
		for down: bool in ([true, false] if let_go else [true]) as Array[bool]:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = Vector2(-9000, -9000)  # (on no button)
			click.global_position = click.position
			main.get_viewport().push_input(click)
		main.pause_menu.close()
		for i: int in 3:
			var held: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, p.sim_position, true, false, true)
			if not let_go:
				check(p._hold_taken and held.op == NetProtocol.Op.NONE, "tick %d: pressed in the menu, still down as it closed: no blow" % i)
			elif i == 0:
				check_eq(held.op, NetProtocol.Op.USE, "pressed and let go in the menu: held after it, it is a blow")
	p.clear_input_buffer()
	p.make_frame(Vector2i.ZERO, p.sim_position, true, false, false)
	# The button that went down on a panel is the panel's until it is let go, closed with Tab over it or not.
	p.ui_locked = true
	p.make_frame(Vector2i.ZERO, p.sim_position, true, false, false)
	Input.action_press(&"use_item")
	main.close_crafting()
	for i: int in 3:
		var on: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, p.sim_position, true, i == 0, true)
		check(not p.ui_locked and on.anim < 0 and on.op == NetProtocol.Op.NONE, "tick %d after a panel closed, the button still down: no blow" % i)
	Input.action_release(&"use_item")
	p.make_frame(Vector2i.ZERO, p.sim_position, true, false, false)
	check(p.make_frame(Vector2i.ZERO, p.sim_position, true, true, true).op == NetProtocol.Op.USE, "let go and pressed again: a blow")
	main.pause_menu.open()
	main.open_chest(Rect2i(Vector2i.ZERO, Vector2i.ONE))
	check(main._paused_over() and not main.chest_open(), "no chest opens under the pause menu")
	main.pause_menu.close()
	await await_frames(3)
	var later: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, p.sim_position, true, false, false, true)
	check(later.dash or p._buffer_dash > 0, "a press after that counts")
	# What the HUD's redraw key does not hold: a skill's key picked in 설정, a note that pushes the oldest out.
	var draws: Array[int] = [0]
	main.hud.canvas.draw.connect(func() -> void: draws[0] += 1)
	main.pause_menu.open()
	main.pause_menu._open_settings()
	await await_frames(3)
	var focus: Control = main.get_viewport().gui_get_focus_owner()
	check(focus != null and main.pause_menu._settings.is_ancestor_of(focus), "the keyboard is in the settings (%s)" % focus)
	check(main.pause_menu._settings.size.y <= Config.VIEW_SIZE.y, "설정 in the pause menu (the whole height) fits the view")
	var list: ScrollContainer = main.pause_menu._settings.find_children("", "ScrollContainer", true, false)[0]
	var key: Button = main.pause_menu._settings._rows[&"skill_1"]
	var cut: float = fposmod(list.size.y, key.size.y + (key.get_parent() as GridContainer).get_theme_constant(&"v_separation"))
	check(cut < 1.0 or cut >= key.size.y, "no row of keys is cut: an F cut in half reads as an E (%.0f px of one show)" % cut)
	var z: InputEventKey = InputEventKey.new()
	z.physical_keycode = KEY_Z
	main.pause_menu._settings._pick(&"skill_1")
	check(main.pause_menu._settings.take(z) and GameSettings.action_label(&"skill_1") == "Z", "스킬 1 on Z")
	draws[0] = 0
	main.pause_menu.close()
	await await_frames(2)
	check(draws[0] >= 1, "back in the game: the HUD draws the new key")
	for i: int in Config.NOTES_SHOWN:
		main.hud.note("note %d" % i)
	await await_frames(3)
	draws[0] = 0
	main.hud.note("one more")
	await await_frames(2)
	check(draws[0] >= 1 and main.hud._note_texts.size() == Config.NOTES_SHOWN, "a note more than fit: drawn at once")
	main.get_parent().remove_child(main)
	main.free()


## Main.to_title, 저장하고 첫 화면으로 pressed while down: the player dies first, the files hold it, and the start menu opens in a running tree.
## Last in run(): the start menu it opens applies this machine's settings (cleanup puts them back).
func _check_to_title() -> void:
	var dir: String = _dir.path_join("leave")
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=leavew", "--character=leavec", "--class=paladin"]))
	main.from_title = true
	add_node(main)
	tree.current_scene = main  # after _ready: the runner keeps its own close button (Main._owns_close)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.inventory.add(&"stone_a", 10)
	main.player.sim_position = main.world.spawn_point(0) + Vector2(0, 90)
	main.player.take_hit(Config.PLAYER_HP_MAX * 4)
	check_eq(main.player.vitals.life, Vitals.Life.DOWN, "setup: the player is down")
	main.pause_menu.open()
	check(main.pause_menu._to_title.visible and tree.paused, "a game from the menu: the button is there, the game stopped")
	# Playtest 12-11 (p2-menus-1a): down in a world a file keeps, the menu says that leaving now is a death.
	check(main.pause_menu._note.visible and main.pause_menu._note.text.replace("\n", " ").begins_with("지금 나가면 죽은 것으로"),
		"down: the menu says leaving now is a death (%s)" % main.pause_menu._note.text.replace("\n", " "))
	# In a session the game goes on behind the menu: helped up, then down again.
	var role: NetSession.Role = main.net.role
	main.net.role = NetSession.Role.CLIENT
	main.player.vitals.life = Vitals.Life.ALIVE
	main.pause_menu._process(0.0)
	check(not main.pause_menu._note.visible, "helped up while it is open: no such word")
	main.player.vitals.life = Vitals.Life.DOWN
	main.pause_menu._process(0.0)
	check(main.pause_menu._note.visible, "down while it is open: said")
	# Shift+G twice before the host's answer: half, then half of what is left.
	main.player.vitals.life = Vitals.Life.ALIVE
	main.player.inventory.clear()
	main.player.inventory.add(&"log", 10)
	main.player.inventory.select(0)
	var asked: int = main.net.local_ops.size()
	for i: int in 2:
		main.drop_selected(true)
	main.player.inventory.remove(0, 5)
	main.drop_selected(true)
	var counts: Array[int] = []
	for op: NetProtocol.InputFrame in main.net.local_ops.slice(asked):
		counts.append(op.count)
	check_eq(counts, [5, 3, 1] as Array[int], "each half is of what will be left, the answer come or not")
	main._on_request_made(Main.request(NetProtocol.Op.DROP, main.player.inventory.slots.size() - 1, 1))
	main.net.local_ops.clear()
	main.drop_selected(true)
	check_eq(main.net.local_ops[0].count, 3, "after a refused drop it goes by what the hand holds")
	# The same of another slot of the bag (a controller's Y).
	main.net.local_ops.clear()
	main.player.inventory.slots[9] = ItemStack.new(&"log", 8, 0)
	for i: int in 2:
		main.drop_slot(9, true)
	check_eq(main.net.local_ops.map(func(op: NetProtocol.InputFrame) -> Array: return [op.slot, op.count]), [[9, 4], [9, 2]], "of a slot that is not in hand")
	main.player.inventory.slots[9] = null
	main.net.local_ops.clear()
	main.player.inventory.add(&"stone_a", 10)
	main.player.vitals.life = Vitals.Life.DOWN
	main.net.role = role
	main.pause_menu._to_title.pressed.emit()
	await await_frames(3)
	var title: TitleMenu = tree.current_scene as TitleMenu
	check(title != null and title.can_process() and not tree.paused, "the start menu is open and takes input")
	tree.paused = false
	if title != null:
		title.queue_free()
	var store: SaveStore = SaveStore.new(dir)
	check(CharacterSave.load_from(store.character_path("leavec")).ok(), "the character is written")
	var w: WorldSave.Saved = WorldSave.load_from(store.world_path("leavew"))
	check(w.ok() and w.deaths == 1 and w.maps[Config.MAP_SURFACE].count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG) == 1,
		"left while down: the world file holds the death and its bag")


func _check_addresses() -> void:
	for row: Array in [["127.0.0.1", "127.0.0.1", Config.DEFAULT_PORT], ["  127.0.0.1:25000\r\n", "127.0.0.1:25000", 25000],
			["127.0.0.1:%d" % Config.DEFAULT_PORT, "127.0.0.1", Config.DEFAULT_PORT], ["my-desktop", "my-desktop", Config.DEFAULT_PORT],
			["[::1]:25000", "[::1]:25000", 25000], ["::1", "::1", Config.DEFAULT_PORT]]:
		var p: RoomAddress.Parsed = RoomAddress.parse(str(row[0]))
		check(p.ok() and p.text == str(row[1]) and p.port == int(str(row[2])), "'%s' reads as %s (%s %d %s)" % [row[0], row[1], p.text, p.port, p.error])
		var o: CliOptions = CliOptions.parse(PackedStringArray(["--join=" + p.text]))
		check(o.errors.is_empty() and o.join_address == p.address and o.port == p.port, "and --join=%s is the same room" % p.text)
	for bad: String in ["", "   ", "127.0.0.1:0", "127.0.0.1:70000", "127.0.0.1:abc", ":25000", "127.0.0", "127.0.0.300", "친구집", "a/b"]:
		check(not RoomAddress.parse(bad).ok(), "'%s' refused" % bad)
	# This machine's: Tailscale first, then private ones; no IPv6, loopback, 169.254, virtual adapter or public address (made-up rows).
	var rows: Array[Dictionary] = [
		{"friendly": "vEthernet (WSL (Hyper-V firewall))", "addresses": ["172.16.0.1"]}, {"friendly": "Loopback", "addresses": ["::1", "127.0.0.1"]},
		{"friendly": "Wi-Fi", "addresses": ["fe80::1", "169.254.0.1"]}, {"friendly": "Ethernet", "addresses": ["203.0.113.1", "192.168.0.1"]},
		{"friendly": "Tailscale", "addresses": ["fd7a::1", "100.64.0.1"]}, {"friendly": "Other", "addresses": ["100.128.0.1"]}]
	check_eq(RoomAddress.rank(rows), [["100.64.0.1", RoomAddress.TAILSCALE], ["192.168.0.1", RoomAddress.LAN]] as Array[Array], "useful addresses, best first")
	check(RoomAddress.rank([] as Array[Dictionary]).is_empty(), "no network: none")
	# A machine with no such address (loop 12-23: net_menu failed in a network namespace with only loopback): the port is still said.
	var box: AddressBox = add_node(AddressBox.new()) as AddressBox
	for some: Array[Array] in [[] as Array[Array], RoomAddress.rank(rows)] as Array[Array]:
		box.fill(some, 25003)
		check(box._port.text.contains("포트 25003 (UDP)") and box._port.text.contains("Tailscale을 켜세요") == some.is_empty(),
			"the port is told with %d address(es): %s" % [some.size(), box._port.text])
	box.fill(RoomAddress.rank(rows), Config.DEFAULT_PORT)
	check_eq(box._port.text, AddressBox.FAR_READY, "the usual port is nobody's to type")
	box.fill([["192.168.0.1", RoomAddress.LAN]] as Array[Array], Config.DEFAULT_PORT)
	check_eq(box._port.text, AddressBox.FAR_NEEDS, "without a Tailscale address: what a friend elsewhere needs")
	var beside: AddressBox = AddressBox.new()  # the pause menu's, with the longest line of who is in the room at its side
	beside.small = true
	beside.theme = MenuTheme.get_theme()
	add_node(beside)
	beside.fill([["100.100.100.100", RoomAddress.TAILSCALE], ["192.168.100.112", RoomAddress.LAN]] as Array[Array], Config.DEFAULT_PORT)
	var wide: float = beside.get_combined_minimum_size().x + PauseMenu.ROOM_GAP + NamesKo.ROOM_LINE_MAX_W + 2.0 * MenuTheme.get_theme().get_stylebox(&"panel", &"PanelContainer").get_minimum_size().x
	check(wide <= 480.0, "a host's pause menu fits the screen (%d px)" % wide)
	var path: String = GameSettings.file_for(_dir)
	var s: GameSettings = GameSettings.load_from(path)
	check(s.addresses.is_empty(), "no address yet")
	for i: int in GameSettings.ADDRESSES_MAX + 2:
		s.remember_address("127.0.0.1:%d" % (25000 + i))
	s.remember_address("127.0.0.1:25003")
	s.remember_address("not an address!")
	check(s.save(), "written")
	var back: PackedStringArray = GameSettings.load_from(path).addresses
	check(back.size() == GameSettings.ADDRESSES_MAX and back[0] == "127.0.0.1:25003" and back.count("127.0.0.1:25003") == 1 \
		and back[1] == "127.0.0.1:25005", "the last %d, the newest first, each once: %s" % [GameSettings.ADDRESSES_MAX, ", ".join(back)])


## A client session (no connection) of an archer.
func _client_session() -> NetSession:
	var s: NetSession = NetSession.new()
	add_node(s)
	s.set_physics_process(false)
	s.options = CliOptions.parse(PackedStringArray(["--join=127.0.0.1", "--class=archer"]))
	s.role = NetSession.Role.CLIENT
	s.client = SessionClient.new(s)
	return s


func _check_reasons() -> void:
	var taken: PackedStringArray = ["paladin", "archer"]
	for row: Array in [[NetProtocol.Refusal.FULL, "가득"], [NetProtocol.Refusal.VERSION, "모두 게임 버전이 같아야"], [NetProtocol.Refusal.CLASS_TAKEN, "다른 캐릭터로"],
			[NetProtocol.Refusal.CHARACTER, "이 캐릭터를 읽지 못했습니다"], [NetProtocol.Refusal.CLASS, "게임 버전이 같아야"], [NetProtocol.Refusal.BAD_HELLO, "게임 버전이 같아야"]]:
		var refusal: NetProtocol.Refusal = row[0]
		var s: NetSession = _client_session()
		s.client.on_refused(NetProtocol.encode_refusal(refusal, taken, "slot 3: unknown item 200"))
		var text: String = RoomText.ended(s, s.end_reason, NetSession.EXIT_REFUSED)
		check(s.over and text.contains(str(row[1])), "%s: %s" % [NetProtocol.REFUSAL_NAMES[refusal], text])
		check(not text.contains("unknown item"), "no English log line in it")
		if refusal == NetProtocol.Refusal.CLASS_TAKEN:
			check(text.contains("아처") and text.ends_with("빈 직업: 광부, 인도자, 약초사"), "the class and the free ones: %s" % text)
	var nobody: String = RoomText.refused("class_taken", Config.CLASSES, "miner")
	check(nobody.contains("빈 직업이 없습니다") and not nobody.contains("다른 캐릭터로 들어가세요"), "every class taken: no advice to try another (%s)" % nobody)
	var near: String = TitleMenu.cut_name("very-long-host-name.some-tailnet.ts.net:7001", TitleMenu.ADDRESS_W, TitleMenu.ADDRESS_TAIL)
	check(near.ends_with(".net:7001") and near.contains(NamesKo.CUT_MARK) and UiText.width(near) <= TitleMenu.ADDRESS_W, "a long address keeps its end (%s)" % near)
	# No answer: the connect timeout ends the session (SessionClient.before_tick), and the text says what to check.
	var late: NetSession = _client_session()
	var limit: int = int(Config.NET_CONNECT_TIMEOUT_SEC * 1000.0)
	check(late.client.before_tick(limit, 0) and not late.over, "within the limit: still trying")
	check(not late.client.before_tick(limit + 1, 0) and late.over, "past it: over")
	var none: String = RoomText.ended(late, late.end_reason, NetSession.EXIT_FAILED)
	check(none.begins_with("답이 없습니다") and none.contains("방화벽") and none.contains(str(Config.DEFAULT_PORT)), "no answer: %s" % none)
	late.client.receiver.chunks = 3
	check(RoomText.ended(late, late.end_reason, NetSession.EXIT_FAILED).contains("월드를 다 받지"), "the world did not come whole")
	check(RoomText.ended(late, "lost the host", NetSession.EXIT_FAILED).contains("끊겼습니다"), "the host went while joining")
	check(RoomText.ended(late, "world mismatch: x", NetSession.EXIT_WORLD_MISMATCH).contains("게임 버전이 같아야"), "another world")
	check_eq(RoomText.ended(late, "left", NetSession.EXIT_OK), "", "left or cancelled: nothing to say")
	# format-29 (review 6): a welcome this build does not read: another build's words, here one that names a dungeon generator this game has
	# not. On a real join the world's chunks came before it, so the count of them must not make it "the world did not come whole".
	var w: NetProtocol.Welcome = NetProtocol.Welcome.new()
	w.packed_size = 1
	w.chunk_count = 1
	var ours: PackedByteArray = NetProtocol.encode_welcome(w)
	w.dungeon_gen = WorldSave.DUNGEON_GEN + 1
	var theirs: PackedByteArray = NetProtocol.encode_welcome(w)
	check(NetProtocol.decode_welcome(ours).ok and not NetProtocol.decode_welcome(theirs).ok, "setup: a welcome that reads, and the same of another generator")
	for payload: PackedByteArray in [theirs, PackedByteArray([1, 2, 3])]:
		var other: NetSession = _client_session()
		other.client.receiver.chunks = 3
		other.client.on_welcome(payload)
		var said: String = RoomText.ended(other, other.end_reason, NetSession.EXIT_FAILED)
		check(other.over and other.end_reason == SessionClient.BAD_WELCOME and said == "방과 말이 통하지 않습니다. " + RoomText.SAME_BUILD,
			"a welcome that is none (%d B), its chunks here: the room speaks another build's words (%s: %s)" % [payload.size(), other.end_reason, said])
		check(not said.contains("월드를 다 받지") and not said.contains("bad welcome"), "not the slow line's words, and no English log line")


## The room and the address screens: their flags (the ones the command line has), the notes, and coming back to them.
func _check_together_screens() -> void:
	var t: TitleMenu = _title()
	await await_frames(1)
	t.set_new_class("miner")
	t._char_name.text = "mina"
	check(t.create_character() and t.screen == TitleMenu.Screen.MODE, "a new character: alone, a room or a friend's room")
	t.pick_mode(true)
	t.show_screen(TitleMenu.Screen.NEW_WORLD)
	t._world_name.text = "room1"
	t._world_seed.text = "5"
	check(t.create_world() and t.screen == TitleMenu.Screen.ROOM and t.started == null, "방 열기: the room first, nothing started")
	t._step_back()
	check(t.screen == TitleMenu.Screen.NEW_WORLD and t._world_name.text == "room1" and t._world_seed.text == "5", "back: the world named just now, as it was")
	check(t.create_world() and t.screen == TitleMenu.Screen.ROOM, "and on again")
	var host: CliOptions = t.start_flags(t.room_world, t.room_seed, "--host=%d" % t.room_port)
	check(host.errors.is_empty() and host.host and host.port == Config.DEFAULT_PORT and host.world_name == "room1" and host.world_seed == 5
		and host.class_id == "miner", "the host's flags: --host --world --seed --character --class")
	# w1 was played alone (_check_title_and_start); 2-4c: a room has all of it, so the room screen says nothing about it.
	t.pick_world("w1")
	check(t.screen == TitleMenu.Screen.ROOM and t.room_world == "w1" and t.started == null, "a world played alone opens as a room the same way")
	t._step_back()
	check(t.screen == TitleMenu.Screen.WORLDS, "back from a saved one: the list")
	t.show_screen(TitleMenu.Screen.JOIN)
	check_eq(t._join_address.text, "127.0.0.1:25003", "the last address is in the field")
	check_eq(t._join_recent.get_child_count(), GameSettings.ADDRESSES_MAX, "and the last ones below")
	t._join_address.text = "127.0.0.1:x"
	check(not t.join() and t._join_error.visible and t.started == null, "a bad address: why, and nothing started")
	var join_flags: CliOptions = t.start_flags("", 0, "--join=127.0.0.1:25003")
	check(join_flags.errors.is_empty() and join_flags.join and join_flags.join_address == "127.0.0.1" and join_flags.port == 25003
		and join_flags.world_name.is_empty() and join_flags.character_name == "mina", "the guest's flags: --join --character --class, no world")
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	t._unhandled_input(esc)
	check_eq(t.screen, TitleMenu.Screen.MODE, "Esc: back to the choice")
	# A failed join comes back to the address with the reason and the same new character (it has no file).
	t._join_address.text = "127.0.0.1:25003"
	t._note_attempt(TitleMenu.Screen.JOIN)
	TitleMenu.last_error = "이유"
	var again: TitleMenu = _title()
	await await_frames(1)
	check(again.screen == TitleMenu.Screen.JOIN and again._join_error.visible and again._join_error.text == "이유", "back at the address with why")
	check(again.picked_character == "mina" and again.new_class == "miner" and again._join_address.text == "127.0.0.1:25003", "as it was")
	check(TitleMenu.attempt == null and TitleMenu.last_error.is_empty(), "once")
	var fresh: TitleMenu = _title()
	await await_frames(1)
	check_eq(fresh.screen, TitleMenu.Screen.MAIN, "the next time: the first screen")
