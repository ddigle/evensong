extends SceneTree
## The collection with the choice of key 3's skill under it (nothing opened; both, out of the altar's light and in it), and the pause menu as a game begun
## from the start menu has it, and a host's (its addresses made up here). OUT/<what>.png
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	var p: Player = _main.player
	p.local_input = false
	await _wait(400)
	_stand(false)
	await _wait(60)
	_main.toggle_collection()
	await _wait(10)
	print("EVENSONG_FILM choice waits %d %d" % [_main.hud.choice.waits(0), _main.hud.choice.waits(1)])
	await _shot("choice_open" if CliOptions.current().test_choice else "choice_none")
	if CliOptions.current().test_choice:
		_stand(true)
		await _wait(60)
		print("EVENSONG_FILM lit %s at %s" % [_main.hud.choice.lit(), p.sim_position])
		await _shot("choice_lit")
	_main.toggle_collection()
	await _wait(4)
	_main.pause_menu.open()
	_main.pause_menu._to_title.visible = true
	for i: int in 20:
		await process_frame
	await _shot("pause")
	var made_up: Array[Array] = [["100.64.0.7", RoomAddress.TAILSCALE], ["192.168.0.12", RoomAddress.LAN]]
	_main.pause_menu._addresses.fill(made_up, Config.DEFAULT_PORT)
	_main.pause_menu._addresses.visible = true
	var rows: PackedStringArray = []
	var classes: PackedStringArray = ["paladin", "miner", "herbalist"]
	for i: int in 3:  # as long as a line of the room's list gets
		var deed: StringName = NamesKo.VOWS.keys()[i]
		rows.append(NamesKo.room_line("가나다라마바사아자차카타", classes[i], i == 0, deed))
	_main.pause_menu._room.text = "함께 있는 사람 3명\n" + "\n".join(rows)
	_main.pause_menu._room.visible = true
	for i: int in 20:
		await process_frame
	await _shot("pause_host")
	_main.pause_menu.close()
	quit()


## Puts him on a cell in the altar's light, or on the nearest one out of it.
func _stand(lit: bool) -> void:
	var a: Arena = _main.arena_here()
	var from: Vector2 = _main.player.sim_position
	var best: Vector2 = Vector2.INF
	for y: int in _main.world.data.size.y:
		for x: int in _main.world.data.size.x:
			var feet: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if feet.distance_to(from) < best.distance_to(from) and a.in_light(feet) == lit and Arena.terrain_can_stand(_main.world.data, feet):
				best = feet
	_main.player.teleport(best)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
