extends SceneTree
## The wood behind the river village as one walks north out of it: standing still every tile and a half, then its going and its coming back, a picture every 6 ticks.
var _out: String = OS.get_environment("OUT")
var m: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _to(c: Vector2) -> void:
	m.player.teleport(Arena.spawn_feet(Vector2i(c.floor())) + Vector2(0.0, (c.y - floorf(c.y)) * Config.TILE))
	m.camera.follow()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	m = current_scene as Main
	await _wait(200)
	m.hud.visible = false
	for y: int in range(36, 25, -1):
		_to(Vector2(65, y))
		await _wait(60)
		await _shot("y%d" % y)
	for way: String in ["go", "back"]:
		_to(Vector2(65, 35 if way == "go" else 30))
		await _wait(90)
		var from: float = 35.0 if way == "go" else 30.0
		for i: int in 14:
			_to(Vector2(65, from + (-0.35 if way == "go" else 0.35) * i))
			await _wait(6)
			await _shot("%s_%02d" % [way, i])
	for x: int in [92, 93, 94, 96]:  # out by the east side, the wood to the north of him
		_to(Vector2(x, 31))
		await _wait(60)
		await _shot("east_%d" % x)
	quit()
