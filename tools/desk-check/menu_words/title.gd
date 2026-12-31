extends SceneTree
## Every screen of the start menu, with saves and addresses made up here (never this machine's own). OUT/<screen>.png
var _dir: String = OS.get_temp_dir().path_join("evensong_film_menus_%d" % OS.get_process_id())


func _initialize() -> void:
	_go()


func _go() -> void:
	var menu: TitleMenu = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	menu.options_override = CliOptions.parse(PackedStringArray(["--title", "--save-dir=" + _dir]))
	root.add_child(menu)
	current_scene = menu
	await _wait(120)
	await _shot("main")
	menu.show_screen(TitleMenu.Screen.CHARACTERS)
	await _shot("characters_none")
	menu.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	await _shot("new_character")
	menu.show_screen(TitleMenu.Screen.CHARACTERS)
	menu._clear(menu._char_list)
	for row: Array in [["a", "리나 · 성직자", true], ["b", "도윤 · 광부", true]]:
		menu._char_list.add_child(menu._save_row(row, func() -> void: pass, func() -> void: pass))
	await _shot("characters")
	menu.picked_character = "리나"
	menu.show_screen(TitleMenu.Screen.MODE)
	await _shot("mode")
	menu.show_screen(TitleMenu.Screen.WORLDS)
	menu._clear(menu._world_list)
	menu._world_list.add_child(menu._save_row(["a", "강 마을 · 지형 번호 8", true], func() -> void: pass, func() -> void: pass))
	await _shot("worlds")
	menu._world_list.add_child(menu._save_row(["b", "%s · 지형 번호 999999999999999999" % TitleMenu.cut_name("가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나다라"), true],
		func() -> void: pass, func() -> void: pass))
	await _shot("worlds_long")
	menu.show_screen(TitleMenu.Screen.NEW_WORLD)
	await _shot("new_world")
	menu.room_world = "강 마을"
	menu.show_screen(TitleMenu.Screen.ROOM)
	var made_up: Array[Array] = [["100.64.0.7", RoomAddress.TAILSCALE], ["192.168.0.12", RoomAddress.LAN]]
	menu._room_addresses.fill(made_up, menu.room_port)
	await _shot("room")
	menu.room_world = "가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나다라"
	menu.show_screen(TitleMenu.Screen.ROOM)
	var longest: Array[Array] = [["100.100.100.100", RoomAddress.TAILSCALE], ["192.168.100.112", RoomAddress.LAN], ["192.168.100.113", RoomAddress.LAN]]
	menu._room_addresses.fill(longest, 25003)
	await _shot("room_long")
	menu.settings.addresses.clear()
	menu._join_address.text = ""
	menu.show_screen(TitleMenu.Screen.JOIN)
	await _shot("join")
	menu.show_screen(TitleMenu.Screen.SETTINGS)
	await _shot("settings")
	DirAccess.remove_absolute(_dir)
	quit()


func _shot(name: String) -> void:
	await _wait(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame
