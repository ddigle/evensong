extends SceneTree
## The players' bodies in the turned look (--look=ma), one of them beside another class's: in all eight ways as he runs and as he stands, slowly, in a dash,
## struck, falling and lying, with a mark over the head; in the village and in the dungeon. A class with a figure of its own (actors/tall/) is shown by it.
## OUT/<class>_<what>.png
const WAYS: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]
const NAMES: PackedStringArray = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]  # in the picture
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null or _main.allies.is_empty():
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	var a: Player = _main.allies[0]
	p.local_input = false
	var at: Vector2 = Arena.spawn_feet(Vector2i(60, 74))
	print("EVENSONG_FILM %s stands %s, tall %s and %s" % [p.class_id(), Arena.terrain_can_stand(p.data, at), p.character.get(&"tall") != null, a.character.get(&"tall") != null])
	for i: int in 8:
		var back: Vector2 = Vector2(WAYS[i]).normalized() * -40.0
		p.teleport(at + back)
		a.teleport(at + Vector2(24, 0))
		await _wait(300 if i == 0 else 20)
		for t: int in 33:
			p.apply_input(WAYS[i], 1.0 / 60.0)
			await physics_frame
		await _shot("run_" + NAMES[i], 0)
		await _wait(40)
		await _shot("stand_" + NAMES[i], 0)
	p.teleport(at)
	p.vitals.buff_ticks = 600
	await _wait(20)
	for i: int in [2, 0]:  # struck as he looks down, and to the right
		p.apply_input(WAYS[i], 1.0 / 60.0)
		await _wait(60)
		p.take_hit(1)
		for k: int in 3:
			await _shot("struck_%s_%d" % [NAMES[i], k], 3)
	a.teleport(at + Vector2(24, -24))
	await _wait(40)
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	for i: int in 6:
		await _shot("falls_%d" % i, 5)
	await _shot("lies", 60)
	a.revive_now()
	await _shot("up", 30)
	_main.travel(Config.MAP_DUNGEON)
	await _wait(400)
	at = p.sim_position
	for t: int in 20:
		p.apply_input(Vector2i(0, 1), 1.0 / 60.0)
		await physics_frame
	await _shot("cave_run", 0)
	await _wait(40)
	await _shot("cave_stand", 0)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String, ticks: int) -> void:
	await _wait(ticks)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
