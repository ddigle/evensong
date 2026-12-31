extends SceneTree
## A crossbow aims at the player from the map's four sides and between them, in the open land south of the river village: the line it lays down just before it
## lets go, and its bolt on the way. The line is to go through his feet, from the shooter's. OUT/<look>_<from>_line.png, _bolt.png
const FROM: Dictionary[String, Vector2] = {"n": Vector2(0, -1), "e": Vector2(1, 0), "s": Vector2(0, 1), "w": Vector2(-1, 0), "ne": Vector2(0.7, -0.7), "sw": Vector2(-0.7, 0.7)}
const FAR: float = 72.0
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
	var at: Vector2 = Arena.spawn_feet(Vector2i(60, 74))
	p.teleport(at)
	await _wait(200)
	var arena: Arena = _main.arena_here()
	for from: String in FROM:
		var foe: Vector2 = at + FROM[from] * FAR
		if not Arena.terrain_can_stand(p.data, at) or not Arena.terrain_can_stand(p.data, foe):
			print("EVENSONG_FILM nobody stands %s" % from)
		p.vitals.hp = Config.PLAYER_HP_MAX
		var h: HereticSim = arena.spawn_heretic(foe, HereticSim.CROSSBOW)
		var bolts: int = arena.bolts.size()
		for i: int in 400:
			await physics_frame
			if h.telegraphing() and h.telegraph() - h.state_ticks <= 6:
				break
		await _shot("%s_%s_line" % [look, from])
		for i: int in 60:
			await physics_frame
			if arena.bolts.size() > bolts and arena.bolts[-1].pos.distance_to(foe) > FAR * 0.5:
				break
		await _shot("%s_%s_bolt" % [look, from])
		arena.heretics.erase(h)
		await _wait(90)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
