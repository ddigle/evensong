extends "res://tests/base_test.gd"
## 2-2 (game-concept §14 첫 화면): the start flags (no flag / --title = the menu, --hair / --outfit), the settings file (volumes, a picked key
## and its swap, a fixed key refused, back to the defaults, the prompts' key names), the body colours (presets, the shader only on the body,
## the character file's "colors" kept and an unknown one fitted), the start menu (its rows, a bad name refused, a new character and world
## into the save flags, which a Main opens: class, colours, seed; written on quit and listed back; 지우기 twice), and the pause menu
## (offline it stops the tree, Esc and 계속하기 go on).

const TICK: float = 1.0 / 60.0
const SaveWorldTest := preload("res://tests/test_save_world.gd")

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_menu_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_flags()
	_check_settings()
	_check_colors()
	await _check_title_and_start()
	await _check_pause()
	SaveWorldTest._remove_dir(_dir)
	return failures


## The project's keys and full volume for the next files, even when this one stopped early; and the old picture set, which every game
## started by flags draws (the start menu's default, the new set, must not reach the next files: their worlds would start in the village).
func cleanup() -> void:
	GameSettings.new().apply()
	ArtStyle.fable = false
	super.cleanup()


func _check_flags() -> void:
	check(CliOptions.parse(PackedStringArray()).wants_title(), "no flag: the menu")
	check(CliOptions.parse(PackedStringArray(["--title", "--save-dir=x"])).wants_title(), "--title: the menu")
	check(not CliOptions.parse(PackedStringArray(["--seed=3"])).wants_title(), "a flag: the game at once")
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--hair=2", "--outfit=5"]))
	check(o.errors.is_empty() and o.hair == 2 and o.outfit == 5, "--hair / --outfit")
	check(not CliOptions.parse(PackedStringArray(["--hair=%d" % BodyColors.HAIR_PRESETS.size()])).errors.is_empty(), "--hair past the presets")


func _check_settings() -> void:
	var path: String = GameSettings.file_for(_dir)
	var s: GameSettings = GameSettings.load_from(path)
	check_eq(s.master, 100, "no file: full volume")
	check_eq(GameSettings.label(s.event_for(&"interact")), "F", "no file: the project's F")
	var g: InputEventKey = InputEventKey.new()
	g.physical_keycode = KEY_G
	check_eq(s.bind(&"interact", g), &"", "G was free")
	var e_key: InputEventKey = InputEventKey.new()
	e_key.physical_keycode = KEY_E
	check_eq(s.bind(&"dash", e_key), &"hotbar_next", "E held by hotbar_next: swapped")
	check_eq(GameSettings.label(s.event_for(&"hotbar_next")), "Space", "hotbar_next took dash's Space")
	s.sfx = 40
	check(s.save(), "settings written")
	var back: GameSettings = GameSettings.load_from(path)
	check_eq(back.sfx, 40, "volume read back")
	check_eq(GameSettings.label(back.event_for(&"interact")), "G", "picked key read back")
	back.apply()
	check_eq(GameSettings.action_label(&"interact"), "G", "applied: the input map's first event")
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
	# 2-2b: the picture set is saved and applied, but a running game keeps its set until the next start. 2-3 (● R70): the new set is the
	# default, also for a file from before R70 (its [art] fable = false was only the old default); the old set stays a choice.
	check(GameSettings.load_from(path + ".none").fable_art, "no file: the new set")
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value("art", "fable", false)
	legacy.save(path + ".old")
	check(GameSettings.load_from(path + ".old").fable_art, "a file from before R70: the new set")
	DirAccess.remove_absolute(path + ".old")
	back.fable_art = false
	check(back.save() and not GameSettings.load_from(path).fable_art, "the old set picked and read back")
	back.fable_art = true
	check(back.save() and GameSettings.load_from(path).fable_art, "the picture set read back")
	ArtStyle.fable = false  # the key checks above applied the default (the new set): a game started with the old one
	ArtStyle.locked = true
	back.apply()
	check(not ArtStyle.fable, "in a running game the set does not change")
	ArtStyle.locked = false
	back.apply()
	check(ArtStyle.fable, "applied before a game: the new set")
	back.fable_art = false
	back.apply()
	check(not ArtStyle.fable, "and back")
	DirAccess.remove_absolute(path)  # the menu below reads no changed keys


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
	# ● R70: the start menu draws the new set by default, so the game it starts below does too (cleanup puts the old set back).
	check(ArtStyle.fable and not ArtStyle.forced, "no settings file: the start menu picks the new set")
	check(t.character_rows().is_empty() and t.world_rows().is_empty(), "an empty saves folder")
	t.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	t._char_name.text = "Bad Name!"
	check(not t.create_character(), "a name with a space and ! refused")
	check(not t._char_error.text.is_empty(), "and why is shown")
	t._char_name.text = "Anna"
	t.set_new_class("archer")
	t.step_color(-1, 2)
	t.step_color(1, -1)
	check(t._preview.body.material != null, "the preview shows the colours")
	check(t.create_character(), "a new character")
	check_eq(t.screen, TitleMenu.Screen.WORLDS, "on to the worlds")
	t.show_screen(TitleMenu.Screen.NEW_WORLD)
	t._world_name.text = "w1"
	t._world_seed.text = "abc"
	check(not t.create_world(), "a seed that is no number refused")
	var flags: CliOptions = t.start_flags("w1", 7)
	check(flags.errors.is_empty(), "the menu's flags parse: %s" % ", ".join(flags.errors))
	check(flags.world_name == "w1" and flags.character_name == "anna" and flags.class_id == "archer" and flags.world_seed == 7,
		"world, character, class and seed")
	check_eq(flags.hair, 2, "hair preset 2")
	check_eq(flags.outfit, BodyColors.OUTFIT_PRESETS.size() - 1, "outfit stepped back past 0")
	check_eq(flags.save_root(), _dir, "the menu's saves folder")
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
	var listed: bool = rows.size() == 1 and str(rows[0][1]) == "anna · 궁수" and str(rows[0][2]) == "true"
	check(listed, "the menu lists anna · 궁수: %s" % str(rows))
	var wrows: Array[Array] = t.world_rows()
	check(wrows.size() == 1 and str(wrows[0][1]) == "w1 · 씨앗 7", "and w1 · 씨앗 7: %s" % str(wrows))
	var saved: CharacterSave.Result = CharacterSave.load_from(t.store.character_path("anna"))
	check(saved.ok() and saved.character.hair == 2, "the colours are in anna's file")
	# A saved character and world: no --class, no colours, no seed (theirs).
	t.picked_character = "anna"
	var again: CliOptions = t.start_flags("w1", 99)
	check(again.class_id.is_empty() and again.hair == 0 and not again.seed_given, "a saved one's flags give only the names")
	# 지우기 twice.
	t.show_screen(TitleMenu.Screen.CHARACTERS)
	var row: HBoxContainer = t._char_list.get_child(0) as HBoxContainer
	var del: Button = row.get_child(1) as Button
	del.pressed.emit()
	check(SaveStore.exists(t.store.character_path("anna")), "the first 지우기 only asks")
	del.pressed.emit()
	check(not SaveStore.exists(t.store.character_path("anna")), "the second removes the file and its backup")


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
	main._unhandled_input(esc)
	check(main.pause_menu.is_open() and main.get_tree().paused, "Esc: offline the game stops")
	main.pause_menu._unhandled_input(esc)
	check(not main.pause_menu.is_open() and not main.get_tree().paused, "Esc again: it goes on")
	main.pause_menu.open()
	(main.pause_menu.find_child("Resume", true, false) as Button).pressed.emit()
	check(not main.get_tree().paused, "계속하기: it goes on")
	main.get_parent().remove_child(main)
	main.free()
