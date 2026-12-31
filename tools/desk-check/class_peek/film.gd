extends SceneTree
## The character maker (ClassPeek): each class as it is picked, on the tick its blow lands, and with the mouse on each of its three skills. OUT/<class>_<0 .. 3>.png,
## <class>_walks.png: nothing pointed at.
var _said: PackedStringArray = PackedStringArray(["--title", "--save-dir=" + OS.get_temp_dir().path_join("evensong_film_peek_%d" % OS.get_process_id())])


func _initialize() -> void:
	_go()


func _go() -> void:
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--map=") or raw.begins_with("--look="):
			_said.append(raw)
	var menu: TitleMenu = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	menu.options_override = CliOptions.parse(_said)
	root.add_child(menu)
	current_scene = menu
	await create_timer(2.0).timeout
	menu.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	var peek: ClassPeek = menu._peek
	peek.set_process(false)  # it stands still for its picture
	for id: String in Config.CLASSES:
		menu.set_new_class(id)
		await create_timer(0.4).timeout
		await _shot("%s_walks" % id)
		menu.pick_class(id)
		await _landed(peek, "%s_0" % id)
		for i: int in range(1, 4):
			peek._buttons[i].mouse_entered.emit()
			await _landed(peek, "%s_%d" % [id, i])
			peek._buttons[i].mouse_exited.emit()
		peek.hush()
	quit()


func _landed(peek: ClassPeek, name: String) -> void:
	peek._process((peek._land + 0.5) / Config.NET_TICK_RATE)
	await _shot(name)


func _shot(name: String) -> void:
	for i: int in 3:
		await process_frame
	print("FILM %s: panel %s" % [name, ((current_scene as TitleMenu)._peek.get_parent().get_parent() as Control).get_global_rect()])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(name + ".png"))
