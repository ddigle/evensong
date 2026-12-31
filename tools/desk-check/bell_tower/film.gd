extends SceneTree
## The bell tower at each of its stages on its plot, in the oak village and in the new one, from before it, from beside it and from behind it, then its bell as it is
## struck. The stages are put up here by hand: who builds it, and when, is the village's.
## OUT/<oak | was | ma>_<day | dusk | night>_<stage>_<from where>.png, .._ring_<n>.png
const PLOT: Dictionary[int, Vector2] = {Village.Kind.OAK: Vector2(20.5, 18.0), Village.Kind.RIVER: Vector2(27.5, 9.0)}
const FROM: Dictionary[int, Array] = {Village.Kind.OAK: [Vector2i(21, 20), Vector2i(23, 18), Vector2i(20, 15)], Village.Kind.RIVER: [Vector2i(24, 8), Vector2i(27, 10), Vector2i(26, 7)]}
const NAMES: Array[String] = ["front", "side", "behind"]
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	var o: Vector2i = Village.origin_of(p.data)
	var kind: int = Village.kind_of(p.data)
	var places: Array = FROM[kind]
	var foot: Vector2 = (Vector2(o) + PLOT[kind]) * Config.TILE
	var stage: SolidStage = View3D.live.solids.stage
	var tag: String = "oak" if kind == Village.Kind.OAK else "ma" if MapCam.now.turns != 0 else "was"
	for a: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a.begins_with("--time="):
			tag += "_" + a.trim_prefix("--time=")
	await _wait(200)
	var tower: SolidStage.Seen = null
	var hung: SolidStage.Seen = null
	for i: int in Solids3D.TOWERS.size():
		if tower != null:
			stage.drop(tower)
			tower.sprite.queue_free()
		tower = stage.make(Solids3D.TOWERS[i], foot)
		_main.world.entities.add_child(tower.sprite)
		if i == Solids3D.TOWERS.size() - 1:
			hung = stage.make(Solids3D.BELL, foot)
			tower.hang(hung.sprite, Solids3D.BELL_AT)
			_main.world.entities.add_child(hung.sprite)
		for k: int in places.size():
			if k > 0 and i < 3:
				continue
			var c: Vector2i = places[k]
			c += o
			print("EVENSONG_FILM %s stands: %s" % [NAMES[k], Arena.terrain_can_stand(p.data, Arena.spawn_feet(c))])
			p.teleport(Arena.spawn_feet(c))
			await _wait(50)
			await _shot("%s_%d_%s" % [tag, i, NAMES[k]])
	var at: Vector2i = places[0]
	p.teleport(Arena.spawn_feet(o + at))
	await _wait(50)
	stage.strike(hung)
	for i: int in 6:
		await _wait(12)
		await _shot("%s_ring_%d" % [tag, i])
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
