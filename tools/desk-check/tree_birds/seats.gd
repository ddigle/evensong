extends SceneTree
## Where the sparrows sit in the day's trees (Wild3D._seat): each tree from some sides, him far enough off that the leaves stay whole. OUT/seats<tag>_<tree>_<side>.png,
## 600x450 round the crown, a dot of it as large as on the screen.
const SIDES: Array[Vector2i] = [Vector2i(-3, -3), Vector2i(-5, -1), Vector2i(-1, -5), Vector2i(-4, 2)]
const CUT: Vector2i = Vector2i(600, 450)


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	var main: Main = current_scene
	while main.world == null or main.world.data == null or View3D.live == null or View3D.live.wild == null:
		await physics_frame
	var tag: String = ""
	for a: String in OS.get_cmdline_user_args():
		tag = "_" + a.trim_prefix("--look=") if a.begins_with("--look=") else tag
	var d: WorldData = main.world.data
	await _wait(400)  # the word of the morning goes
	for tree: Vector2i in TreeBirds.there(d, d.progress.day).keys():
		for side: Vector2i in SIDES:
			if not Arena.terrain_can_stand(d, Arena.spawn_feet(tree + side)):
				continue
			main.player.teleport(Arena.spawn_feet(tree + side))
			await _wait(70)
			await RenderingServer.frame_post_draw
			var of: Array[Wild3D.Beast] = View3D.live.wild.beasts.filter(func(b: Wild3D.Beast) -> bool: return b.herd == tree + Wild3D.TREE_KEY)
			if of.is_empty():
				continue
			var im: Image = root.get_texture().get_image()
			var eye: Camera3D = View3D.live.cam
			if eye != null and of[0].mesh.is_inside_tree():
				var at: Vector2 = eye.unproject_position(of[0].mesh.global_position) * Vector2(im.get_size()) / eye.get_viewport().get_visible_rect().size
				var from: Vector2i = (Vector2i(at) - Vector2i(CUT.x / 2, CUT.y / 3)).clamp(Vector2i.ZERO, im.get_size() - CUT)
				im = im.get_region(Rect2i(from, CUT))
			im.save_png("%s/seats%s_%d_%d_%d.png" % [OS.get_environment("OUT"), tag, tree.x, tree.y, SIDES.find(side)])
	print("EVENSONG_FILM done")
	quit()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
