extends SceneTree
## The wood behind the river village from the tiles at the village's edge where one can stand: along the way up to the north wood (x 60), out by the east side
## and out by the south; then its going and its coming back on that way, a picture every 6 ticks.
const SPOTS: Array[Vector2i] = [
	Vector2i(60, 34), Vector2i(60, 33), Vector2i(60, 32), Vector2i(60, 31), Vector2i(60, 30), Vector2i(74, 31), Vector2i(43, 31),
	Vector2i(94, 31), Vector2i(95, 31), Vector2i(96, 31), Vector2i(95, 45), Vector2i(60, 69), Vector2i(60, 70), Vector2i(60, 72),
]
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


## False where one cannot stand: no picture is taken there.
func _to(at: Vector2) -> bool:
	var feet: Vector2 = Arena.spawn_feet(Vector2i(at.floor())) + Vector2(0.0, (at.y - floorf(at.y)) * Config.TILE)
	if not Arena.terrain_can_stand(m.world.data, feet):
		print("NO STANDING at ", at)
		return false
	m.player.teleport(feet)
	m.camera.follow()
	return true


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	m = current_scene as Main
	await _wait(200)
	m.hud.visible = false
	for c: Vector2i in SPOTS:
		if _to(Vector2(c)):
			await _wait(60)
			await _shot("at_%d_%d" % [c.x, c.y])
	for way: String in ["go", "back"]:
		var from: float = 34.0 if way == "go" else 30.0
		_to(Vector2(60, from))
		await _wait(90)
		for i: int in 14:
			if _to(Vector2(60, from + (-0.3 if way == "go" else 0.3) * i)):
				await _wait(6)
				await _shot("%s_%02d" % [way, i])
	quit()
