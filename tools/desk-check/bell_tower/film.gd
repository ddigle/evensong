extends SceneTree
## The bell tower (Belfry) from close by: at each stage with its four shares before it, the last two from its side and from behind it too, then its bell as the
## evening strikes it. (tools/desk-check/belfry films how it is built and heard.)
## OUT/<oak | was | ma>_<day | dusk | night>_<stage>_<from where>.png, .._ring_<n>.png
const FROM: Dictionary[String, Vector2] = {"front": Vector2(-8, 30), "side": Vector2(40, -8), "behind": Vector2(0, -44)}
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
	var tag: String = "oak" if Village.kind_of(p.data) == Village.Kind.OAK else "ma" if MapCam.now.turns != 0 else "was"
	for a: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a.begins_with("--time="):
			tag += "_" + a.trim_prefix("--time=")
	var foot: Vector2 = Belfry.foot(p.data)
	await _wait(200)
	for stage: int in range(1, Belfry.STAGES + 2):
		p.teleport(foot + FROM["front"])
		_main.world_progress().tales[Belfry.KEY] = stage * Belfry.SIXTEEN + (15 if stage <= Belfry.STAGES else 0)
		_main.raise_village()
		await _wait(150)
		for what: String in FROM:
			if what != "front" and stage < Belfry.STAGES:
				continue
			var at: Vector2 = foot + FROM[what]
			print("EVENSONG_FILM %s stands: %s" % [what, Arena.terrain_can_stand(p.data, at)])
			p.teleport(at)
			await _wait(50)
			await _shot("%s_%d_%s" % [tag, stage, what])
	p.teleport(foot + FROM["front"])
	await _wait(50)
	_main.world.village.ring_bell()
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
