extends SceneTree
## What it costs that the plants and the shade ask for a warning: the graphics card's time for a frame in the field and under the village's trees, with no
## warning there, turn about as it is and with all of them asking all the same; and whether Flat3D.any knows of a warning when there is one.
const FIELD: Vector2i = Vector2i(60, 74)
const TURNS: int = 8
const SETTLES: int = 10
const FRAMES: int = 40
const FAR: float = 72.0
var _main: Main
var _asks: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	RenderingServer.frame_pre_draw.connect(_ask)
	_go()


func _ask() -> void:
	if not _asks or View3D.live == null:
		return
	var mats: Array[ShaderMaterial] = View3D.live.decor.told()
	if View3D.live.town != null:
		mats.append_array(View3D.live.town.told)
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(&"signs_any", true)


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	_main.player.local_input = false
	var look: String = "ma" if MapCam.now.dotted else "was"
	var middle: Vector2i = Vector2i(Village.rect(_main.world.data).get_center())
	for at: Array in [["field", FIELD], ["village", middle + Vector2i(0, 6)]] as Array[Array]:
		var c: Vector2i = at[1]
		_main.player.teleport(Arena.spawn_feet(c))
		await _wait(200)
		print("EVENSONG_FILM %s %s: any %s, drawn %d" % [look, at[0], View3D.live.flat.any, _drawn()])
		var ms: Array[Array] = [[], []]
		for i: int in TURNS * 2:
			_asks = i % 2 == 1
			for k: int in SETTLES:
				await process_frame
			var sum: float = 0.0
			for k: int in FRAMES:
				await process_frame
				sum += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			ms[i % 2].append(sum / FRAMES)
		_asks = false
		for half: Array in ms:
			half.sort()
		print("EVENSONG_FILM %s %s: gpu ms a frame, middle of %d: skips %.4f, asks %.4f; skips %s, asks %s" % [look, at[0], TURNS, ms[0][TURNS / 2], ms[1][TURNS / 2],
			ms[0].map(func(v: float) -> String: return "%.3f" % v), ms[1].map(func(v: float) -> String: return "%.3f" % v)])
	_main.player.teleport(Arena.spawn_feet(FIELD))
	await _wait(120)
	var h: HereticSim = _main.arena_here().spawn_heretic(Arena.spawn_feet(FIELD) + Vector2(-FAR, 0), HereticSim.CROSSBOW)
	var was: bool = false
	for i: int in 500:
		await physics_frame
		await process_frame
		if h.telegraphing() != was:
			was = h.telegraphing()
			await process_frame
			await process_frame
			await process_frame
			print("EVENSONG_FILM %s warned %s: any %s, drawn %d" % [look, was, View3D.live.flat.any, _drawn()])
			if not was:
				break
	print("EVENSONG_FILM done")
	quit()


func _drawn() -> int:
	return RenderingServer.viewport_get_render_info(View3D.live.flat.signs.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
