@warning_ignore_start("unsafe_cast", "unsafe_call_argument", "unsafe_property_access", "unsafe_method_access")
extends SceneTree
## How near one can stand to the middle of four trunks of the river village (tools/village/plan.json, "trunks"): trunk_<0..3>.png, and a line of each.

const TRUNKS: Array[Rect2] = [
	Rect2(-20.9, 17.28, 0.84, 0.5), Rect2(23.1, 10.78, 0.84, 0.5), Rect2(-23.1, -3.72, 0.84, 0.5), Rect2(-12.5, 9.28, 0.84, 0.5),
]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	var main: Main = current_scene
	var out: String = OS.get_environment("OUT")
	await _wait(260)
	View3D.held = true
	var home: Vector2 = Vector2(Village.origin_of(main.world.data)) + Vector2(29.5, 21.5)
	for i: int in TRUNKS.size():
		var mid: Vector2 = (home + TRUNKS[i].get_center()) * Config.TILE
		var best: Vector2 = Vector2.INF
		for y: int in range(-24, 25):
			for x: int in range(-24, 25):
				var p: Vector2 = mid.round() + Vector2(x, y)
				if p.distance_to(mid) < best.distance_to(mid) and Movement.can_stand(main.world.data, p):
					best = p
		print("TRUNKS %d: one can stand %.1f px from its middle; it is %.0f x %.0f px" % [i, best.distance_to(mid), TRUNKS[i].size.x * 16.0, TRUNKS[i].size.y * 16.0])
		if out.is_empty() or DisplayServer.get_name() == "headless":
			continue
		main.player.sim_position = best
		main.player.tick_from = best
		main.player.position = best.round()
		main.camera.position = main.player.position
		await _wait(44)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("trunk_%d.png" % i))
	quit()
