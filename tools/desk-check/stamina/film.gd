extends SceneTree
## Space without the stamina for a dash: the line over the skill row and the frame round the stamina bar (Player.dash_refused). For list.txt.
## Pictures: OUT/stamina_<before | 6 and 40 ticks after Space | over>.png; words: whether he dashed.

const SHOTS: PackedInt32Array = [6, 40]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var p: Player = (current_scene as Main).player
	Main.ready_kit(p)
	for i: int in 30 if blind else 200:
		await physics_frame
	p.vitals.stamina = 12
	p.vitals.stamina_wait = 90
	await _shot("stamina_before")
	var told: Array[int] = [0]
	p.dash_refused.connect(func() -> void: told[0] += 1)
	Input.action_press(&"dash")
	var dashed: bool = false
	for t: int in 90:
		await physics_frame
		dashed = dashed or p.vitals.dashing()
		if t == 3:
			Input.action_release(&"dash")
		if t in SHOTS:
			await _shot("stamina_%d" % t)
	await _shot("stamina_over")
	print("STAMINA told %d, dashed %s" % [told[0], dashed])
	quit()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
