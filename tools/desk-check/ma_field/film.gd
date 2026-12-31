extends SceneTree
## The river village's field with ripe crops on all of it, and the stall east of it, whose awning the turned look (--look=ma) has before two of its cells: from
## the field and beside it, from farther off, and as he comes to it and goes. OUT/<look>_<cell of the village>.png, <look>_walk_<n>.png
const PLACES: Array[Vector2i] = [Vector2i(34, 20), Vector2i(36, 20), Vector2i(36, 21), Vector2i(37, 20), Vector2i(34, 25), Vector2i(37, 25), Vector2i(39, 20), Vector2i(40, 25), Vector2i(33, 28)]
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
	var look: String = "ma" if MapCam.now.dotted else "was"
	await _wait(120)
	var data: WorldData = _main.world.data
	var from: Vector2i = Village.origin_of(data)
	for soil: Vector2i in Village.layout_of(data).soil:
		_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, from + soil, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE, true).value()))
	for c: Vector2i in PLACES:
		var at: Vector2 = Arena.spawn_feet(from + c)
		if not Arena.terrain_can_stand(data, at):
			print("EVENSONG_FILM nobody stands on %s" % c)
			continue
		p.teleport(at)
		await _shot("%s_%d_%d" % [look, c.x, c.y], 60)
	p.teleport(Arena.spawn_feet(from + Vector2i(40, 20)))
	await _wait(40)
	for i: int in 12:  # west, onto the field
		for t: int in 5:
			p.apply_input(Vector2i(-1, 0), 1.0 / 60.0)
			await physics_frame
		await _shot("%s_walk_%02d" % [look, i], 0)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
