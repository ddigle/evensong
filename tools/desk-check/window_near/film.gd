extends SceneTree
## How much of the player shows among the river village's trees: on one in eleven of the village's tiles where he can stand, a picture with him and one
## without. `seen.txt`: x, y and how many dots of the picture differ; `<x>_<y>.png`: he and what is round him.
const BOX: Rect2i = Rect2i(900, 560, 130, 130)
var _out: String = OS.get_environment("OUT")
var m: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _picture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	m = current_scene as Main
	await _wait(200)
	m.hud.visible = false
	var spots: Array[Vector2i] = []
	var village: Rect2i = Village.rect(m.world.data)
	for y: int in range(village.position.y, village.end.y):
		for x: int in range(village.position.x, village.end.x):
			if (x * 5 + y * 3) % 11 == 0:
				spots.append(Vector2i(x, y))
	var told: PackedStringArray = []
	for c: Vector2i in spots:
		if not Arena.terrain_can_stand(m.world.data, Arena.spawn_feet(c)):
			continue
		m.player.visible = true
		m.player.teleport(Arena.spawn_feet(c))
		m.camera.follow()
		await _wait(18)
		var there: Image = await _picture()
		m.player.visible = false
		await _wait(3)
		var gone: Image = await _picture()
		var n: int = 0
		for y: int in range(BOX.position.y, BOX.end.y):
			for x: int in range(BOX.position.x, BOX.end.x):
				var a: Color = there.get_pixel(x, y)
				var b: Color = gone.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.12:
					n += 1
		told.append("%d %d %d" % [c.x, c.y, n])
		there.get_region(Rect2i(780, 440, 360, 300)).save_png("%s/%d_%d.png" % [_out, c.x, c.y])
	var f: FileAccess = FileAccess.open(_out + "/seen.txt", FileAccess.WRITE)
	f.store_string("\n".join(told))
	f.close()
	quit()
