extends SceneTree
## The turned look in windows of several sizes, as it is and on its last step (the light picture): OUT/<time>_<height>_<whole|low>.png.
const SIZES: Array[Vector2i] = [Vector2i(1366, 768), Vector2i(1440, 810), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(2880, 1920)]
const AT: Vector2i = Vector2i(69, 53)
var _main: Main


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
	var p: Player = _main.player
	p.local_input = false
	var at: Vector2 = Arena.spawn_feet(AT)
	print("EVENSONG_FILM stands %s" % Arena.terrain_can_stand(_main.world.data, at))
	p.teleport(at)
	p.test_aim = Vector2(1.0, 1.0) * 40.0
	await _wait(120)
	for size: Vector2i in SIZES:
		root.size = size
		for low: bool in [false, true] as Array[bool]:
			View3D.low = low
			await _wait(60)
			await RenderingServer.frame_post_draw
			print("EVENSONG_FILM %s low %s: %.0f lines of dots, mode %d, a figure %.3f of the picture" % [root.size, low, MapCam.dots, root.scaling_3d_mode, MapCam.MA.share])
			_edge(p)
			root.get_texture().get_image().save_png("%s/%s_%dx%d_%s.png" % [OS.get_environment("OUT"), CliOptions.current().time_pin, size.x, size.y, "low" if low else "whole"])
	print("EVENSONG_FILM done")
	quit()


## How far from him the picture's edges are, and how many of the ways round him a heretic may come out in it: at the least distance, and at the night's greatest.
func _edge(p: Player) -> void:
	var v: View3D = View3D.live
	var whole: Rect2 = Rect2(Vector2.ZERO, v.get_viewport().get_visible_rect().size)
	var seen: Array[int] = [0, 0]
	var most: float = 0.0
	for i: int in 64:
		var way: Vector2 = Vector2.from_angle(TAU * i / 64.0)
		for k: int in 2:
			var off: float = [Config.HERETIC_SPAWN_MIN_PLAYER_PX, Config.HERETIC_NIGHT_SPAWN_MAX_PLAYER_PX][k]
			seen[k] += int(whole.has_point(v.cam.unproject_position(v.ground.at(p.position + way * off) + v.position)))
		for off: int in range(20, 420, 5):
			if whole.has_point(v.cam.unproject_position(v.ground.at(p.position + way * off) + v.position)):
				most = maxf(most, off)
	print("EVENSONG_FILM edge: the farthest seen %.0f px off, of 64 ways %d show at the least distance and %d at the night's greatest" % [most, seen[0], seen[1]])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
