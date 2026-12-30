extends SceneTree
## The river village's conifers at night (and by day, by the game's --time): from tiles where one can stand, near and far of them. Pictures: OUT/<time>_<x>_<y>.png
const SPOTS: Array[Vector2i] = [Vector2i(74, 32), Vector2i(43, 32), Vector2i(60, 33), Vector2i(83, 33), Vector2i(94, 34), Vector2i(88, 44)]
var _out: String = OS.get_environment("OUT")


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	for i: int in 220:
		await physics_frame
	main.hud.visible = false
	var time: String = "night" if View3D.live._hour > 0.9 else "day" if View3D.live._hour < 0.1 else "dusk"
	for c: Vector2i in SPOTS:
		var feet: Vector2 = Arena.spawn_feet(c)
		if not Arena.terrain_can_stand(main.world.data, feet):
			print("NO STANDING at ", c)
			continue
		main.player.teleport(feet)
		main.camera.follow()
		for i: int in 60:
			await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d_%d.png" % [_out, time, c.x, c.y])
	quit()
