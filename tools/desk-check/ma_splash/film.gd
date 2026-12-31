extends SceneTree
## Thrown potions that break, in the turned look (--look=ma) and in the other, on the open ground south of the river village: each kind beside him, then one of each round
## the feet of who stands there. OUT/<ma | was>_<day | night>_<kind>_<beside | on>_<ticks>.png
const FIELD: Vector2i = Vector2i(60, 74)
const KINDS: Array[StringName] = [&"potion_healing", &"potion_buff", &"potion_poison"]
var _main: Main
var _look: String


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	_look = "%s_%s" % ["ma" if MapCam.now.dotted else "was", CliOptions.current().time_pin]
	var right: Vector2 = MapCam.now.on_map(Vector2.RIGHT)
	var down: Vector2 = MapCam.now.on_map(Vector2.DOWN)
	var at: Vector2 = Arena.spawn_feet(FIELD)
	print("EVENSONG_FILM %s stands %s" % [_look, Arena.terrain_can_stand(p.data, at)])
	p.teleport(at)
	await _wait(260)
	p.tick_controls(Vector2i.ZERO, at + down * 60.0, true, false, false, 1.0 / 60.0, false)
	var a: Arena = _main.arena_here()
	var id: int = 90000
	for on: bool in [false, true] as Array[bool]:
		for e: int in KINDS.size():
			var kind: StringName = KINDS[e]
			print("EVENSONG_FILM %s is %d" % [kind, Potions.effect_of(kind)])
			var s: Arena.Splash = Arena.Splash.new()
			id += 1
			s.id = id
			s.item = kind
			s.pos = Combat.body_point(at) if on else at + right * 42.0 + down * 8.0
			a.splashes.append(s)
			for t: int in Config.SPLASH_SHOW_TICKS:
				await physics_frame
				if t % 2 == 1:
					await _shot("%d_%s_%02d" % [e, "on" if on else "beside", t])
			await _wait(30)
	var hill: Vector2 = Arena.spawn_feet(Vector2i(70, 36))  # over the meadow
	print("EVENSONG_FILM hill stands %s, ground at %.2f" % [Arena.terrain_can_stand(p.data, hill), View3D.live.ground.height(hill)])
	p.teleport(hill)
	await _wait(120)
	for e: int in KINDS.size():
		var s: Arena.Splash = Arena.Splash.new()
		id += 1
		s.id = id
		s.item = KINDS[e]
		s.pos = hill + right * 42.0 + down * 8.0
		a.splashes.append(s)
		for t: int in Config.SPLASH_SHOW_TICKS:
			await physics_frame
			if t % 4 == 1:
				await _shot("%d_hill_%02d" % [e, t])
		await _wait(30)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(660, 260, 800, 560)).save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
