extends SceneTree
## A character made just now: the three keys under the bars, walked, struck, dodged.
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()
func _shot(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
func _press(a: StringName, ticks: int) -> void:
	Input.action_press(a)
	for i: int in ticks:
		await physics_frame
	Input.action_release(a)
func _go() -> void:
	var out: String = OS.get_environment("OUT")
	while not current_scene is Main or View3D.live == null:
		await process_frame
	var m: Main = current_scene
	for i: int in 120:
		await physics_frame
	print("KEYS %s" % [m.hud.first_key_lines()])
	await _shot(out, "a_new")
	await _press(&"move_down", 45)
	await _shot(out, "b_walked")
	for i: int in 60:
		await physics_frame
	print("KEYS %s" % [m.hud.first_key_lines()])
	await _press(&"dash", 4)
	await _shot(out, "c_dodged")
	for i: int in 60:
		await physics_frame
	print("KEYS %s" % [m.hud.first_key_lines()])
	quit()
