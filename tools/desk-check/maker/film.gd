extends SceneTree
## The character maker: every class's figure in it, as the start's flags have the map and the look (NewMap). OUT/<look>_<class>.png, and <...>_later.png 0.4 s on: the tall
## one walks.
var _said: PackedStringArray = PackedStringArray(["--title", "--save-dir=" + OS.get_temp_dir().path_join("evensong_film_maker_%d" % OS.get_process_id())])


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
	for id: String in Config.CLASSES:
		menu.set_new_class(id)
		await create_timer(0.6).timeout
		print("FILM %s: %s" % [id, "tall" if menu._preview.tall != null else "small"])
		for later: String in ["", "_later"] as Array[String]:
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join("%s_%s%s.png" % ["ma" if NewMap.turned([menu.options_override] as Array[CliOptions]) else "old",
					id, later]))
			await create_timer(0.4).timeout
	quit()
