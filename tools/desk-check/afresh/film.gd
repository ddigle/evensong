extends SceneTree
## Films a run begun with empty hands (docs/design/gear-late.md, "빈손으로 다시"): the menu's new world for one who beat the saint, never and once before; what
## is said as it begins, the gear window's day, the saint fallen on the fourth (his relic and the record, then the days, then the name) and the names' card. For list.txt:
##   script|film.gd|--title --map=new
## Pictures: OUT/afresh_<menu | menu_again | begun | bag | fell | done | named | card>.png. The character and the world are files of its own, in a folder it makes and deletes.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _dir: String = OS.get_temp_dir().path_join("evensong_film_afresh_%d" % OS.get_process_id())


func _initialize() -> void:
	_go()


func _go() -> void:
	_write(0)
	var menu: TitleMenu = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	menu.options_override = CliOptions.parse(PackedStringArray(["--title", "--save-dir=" + _dir]))
	root.add_child(menu)
	current_scene = menu
	await _wait(30)
	menu.pick_character("runner")
	menu.pick_mode(false)
	menu.show_screen(TitleMenu.Screen.NEW_WORLD)
	await _shot("menu", 60, func() -> String: return menu._world_afresh.text)
	_write(12)
	menu.show_screen(TitleMenu.Screen.NEW_WORLD)
	await _shot("menu_again", 30, func() -> String: return menu._world_afresh.text)
	menu._world_name.text = "anew"
	menu._world_seed.text = "7"
	if not menu.create_world():
		print("AFRESH: no world: %s" % menu._world_error.text)
		quit()
		return
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	await _shot("begun", 60, func() -> String: return str(main.hud._note_texts))
	main.world_progress().day = 3
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.hud.set_open(true)
	await _shot("bag", 30, func() -> String: return main.hud.worn.run_said())
	main.hud.set_open(false)
	main.world_progress().day = 4
	main.world_progress().defeat_boss2()
	main.hud.note(NamesKo.SAINT_FELL)  # what his fight says, gives and shows
	main.player.inventory.add(Config.SAINT_RELIC, 1)
	var won: FightRecord = FightRecord.new()
	won.ticks = 95 * 60
	main.hud.show_record(NamesKo.fight_record(won, true, main.player.get_instance_id(), "paladin", 0))
	await _shot("fell", 60, func() -> String: return "%s, %s" % [main.hud._note_texts, main.hud.record_now()])
	var ends: Dictionary[String, String] = {"done": NamesKo.afresh_done(4, 12), "named": NamesKo.AFRESH_NAMED.get_slice("{", 0)}
	for what: String in ends:
		var says: String = ends[what]
		for t: int in 20 * 60:
			await physics_frame
			if "\n".join(main.hud._note_texts).contains(says):
				break
		await _shot(what, 30, func() -> String: return "%s, %s" % [main.hud._note_texts, main.hud.record_now()])
	main.player.inventory.slots[Config.START_WEAPON_SLOT] = ItemStack.new(&"sword_t2", 1, 0)
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.hud.set_open(true)
	await _wait(20)
	main.hud.hover_point = Rect2(main.hud.worn.named()).get_center()
	await _shot("card", 5, func() -> String: return "%s, fewest %d" % [main.vow.names, main.vow.fewest])
	current_scene.free()  # it saves as it goes: before the folder does
	_delete(_dir)
	quit()


## The character, back from beating the saint, with nothing on him; `fewest`: his record.
func _write(fewest: int) -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "runner"
	c.class_id = "paladin"
	c.seen = [Afresh.relic()]
	c.vow.fewest = fewest
	if fewest > 0:
		c.vow.names = [&"empty_handed"]
	var path: String = SaveStore.new(_dir).character_path(c.name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(CharacterSave.encode(c))
	f.close()


func _delete(dir: String) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		_delete(dir.path_join(sub))
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, after: int, said: Callable) -> void:
	await _wait(after)
	print("AFRESH %s: %s" % [what, said.call()])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/afresh_%s.png" % [_out, what])
