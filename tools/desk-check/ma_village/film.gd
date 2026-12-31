extends SceneTree
## Behind each house of the river village as the camera has it (toward the picture's top), with the altar high enough that all of them stand: he is to be
## seen through the roof; and by the gate and in the groves. The build needs the village's own pictures (art/river_village/town). OUT/<ma|was>_<what>.png
const WX: PackedFloat64Array = [2.00, -24.50, 11.50, 15.00, 19.50, 23.00, -14.50, 13.50, 18.50]
const WZ: PackedFloat64Array = [-6.70, 0.00, -2.90, -1.35, -2.90, -2.70, -11.20, -14.00, -14.60]
var _main: Main
var _as: String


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
	_main.camera.lead_on = false
	_main.player.local_input = false
	_as = "ma" if "--look=ma" in OS.get_cmdline_user_args() else "was"
	await _wait(200)
	print("EVENSONG_FILM town %s" % [View3D.live.town != null])
	var town: Town3D = View3D.live.town
	var mid: Vector2 = Vector2(town.position.x, town.position.z)
	var up: Vector2 = Vector2(-1, -1).normalized() if _as == "ma" else Vector2(0, -1)
	for i: int in WX.size():
		await _behind("h%d" % i, Vector2(WX[i], WZ[i]) + mid, up, 1.6)
	await _behind("gate", Vector2(1.5, 20.0) + mid, up, 1.0)
	await _behind("gate_far", Vector2(1.5, 20.0) + mid, up, 4.0)
	for c: Vector2i in [Vector2i(74, 32), Vector2i(43, 32), Vector2i(60, 32)] as Array[Vector2i]:
		await _at("c%d_%d" % [c.x, c.y], Arena.spawn_feet(c))
	print("EVENSONG_FILM done")
	quit()


## The first place anybody can stand at from `out` tiles off `middle` on, going `up`.
func _behind(what: String, middle: Vector2, up: Vector2, out: float) -> void:
	for step: int in 24:
		var c: Vector2i = Vector2i((middle + up * (out + step * 0.25)).floor())
		if Arena.terrain_can_stand(_main.world.data, Arena.spawn_feet(c)):
			print("EVENSONG_FILM %s at %s" % [what, c])
			await _at(what, Arena.spawn_feet(c))
			return
	print("EVENSONG_FILM no place behind %s" % what)


func _at(what: String, feet: Vector2) -> void:
	if not Arena.terrain_can_stand(_main.world.data, feet):
		print("EVENSONG_FILM cannot stand at %s" % what)
		return
	_main.player.teleport(feet)
	await _wait(45)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _as, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
