extends SceneTree
## The stream frozen as the ice dust does it (three by three tiles), at the places given; somebody stands on it.
var _out: String = OS.get_environment("OUT")


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	for i: int in 200:
		await physics_frame
	main.hud.visible = false
	var name: String = "x"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			name = arg.get_slice("=", 1)
	var w: GameWorld = main.worlds[main.current_map]
	var wet: Array[Vector2i] = []
	for y: int in range(26, 80):
		for x: int in range(30, 100):
			if w.data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_VILLAGE_WATER:
				wet.append(Vector2i(x, y))
	var k: int = 0
	for c: Vector2i in [Vector2i(54, 56), Vector2i(56, 45), Vector2i(57, 40), Vector2i(50, 60), Vector2i(56, 33)] as Array[Vector2i]:
		var made: Array[Vector2i] = []
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				if wet.has(c + Vector2i(x, y)):
					made.append(c + Vector2i(x, y))
					w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c + Vector2i(x, y), WorldData.PLACEABLE_ICE))
		if made.is_empty():
			print("DRY ", c)
			continue
		var on: Vector2i = c if made.has(c) else made[0]
		main.player.teleport(Arena.spawn_feet(on))
		main.camera.follow()
		for i: int in 70:
			await physics_frame
		await RenderingServer.frame_post_draw
		print("AT ", c, " tiles ", made.size(), " stands ", Arena.terrain_can_stand(w.data, main.player.sim_position))
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [_out, name, k])
		k += 1
	quit()
