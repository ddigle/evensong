extends SceneTree
## The bell tower of the oak village at each of its stages on its plot (tiles (19, 17) to (21, 18)), from before it, from beside it and from behind it, then its bell
## as it is struck. The stages are put up here by hand: who builds it, and when, is the village's.
const PLOT: Vector2 = Vector2(20.5, 18.0)
const FROM: Dictionary[String, Vector2i] = {"front": Vector2i(21, 20), "side": Vector2i(23, 18), "behind": Vector2i(20, 15)}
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
	var foot: Vector2 = (Vector2(o) + PLOT) * Config.TILE
	var stage: SolidStage = View3D.live.solids.stage
	var tag: String = "night" if "--time=night" in OS.get_cmdline_args() + OS.get_cmdline_user_args() else "day"
	await _wait(200)
	var tower: SolidStage.Seen = null
	for i: int in Solids3D.TOWERS.size():
		if tower != null:
			stage.drop(tower)
			tower.sprite.queue_free()
		tower = stage.make(Solids3D.TOWERS[i], foot)
		_main.world.entities.add_child(tower.sprite)
		if i == Solids3D.TOWERS.size() - 1:
			var hung: SolidStage.Seen = stage.make(Solids3D.BELL, foot)
			tower.hang(hung.sprite, Solids3D.BELL_AT)
			_main.world.entities.add_child(hung.sprite)
		for what: String in FROM:
			if what != "front" and i < 3:
				continue
			var c: Vector2i = o + FROM[what]
			print("EVENSONG_FILM %s stands: %s" % [what, Arena.terrain_can_stand(p.data, Arena.spawn_feet(c))])
			p.teleport(Arena.spawn_feet(c))
			await _wait(50)
			await _shot("%s_%d_%s" % [tag, i, what])
	p.teleport(Arena.spawn_feet(o + FROM["front"]))
	await _wait(50)
	stage.strike(stage.all().back())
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
