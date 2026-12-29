extends SceneTree
## The numbers before the altar, over three struck heretics (hit), then one of each colour (tones). The pale stones are there only in a build
## with the river village's art. For list.txt:
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=day   (and night)
## Pictures: OUT/<hit | tones>_<day | night>.png.

const NEAR: Array[Vector2] = [Vector2(20, -22), Vector2(26, 10), Vector2(48, -4)]
const SAID: PackedStringArray = ["12", "17", "+20", "3", "34"]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		for i: int in 60:
			await process_frame
		quit()
		return
	while not current_scene is Main or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	for i: int in 260:
		await process_frame
	main.hud.visible = false
	var when: String = "night" if "--time=night" in OS.get_cmdline_user_args() else "day"
	var p: Player = main.player
	p.teleport(main.world.safe_zone.center + Vector2(-30.0, 78.0))
	main.camera.follow()
	for i: int in 60:
		await process_frame
	var a: Arena = main.arenas[main.current_map]
	var foes: Array[HereticSim] = []
	for off: Vector2 in NEAR:
		foes.append(a.spawn_heretic(p.sim_position + off))
	for t: int in 66:
		for i: int in foes.size():
			foes[i].pos = p.sim_position + NEAR[i]
			foes[i].state = HereticSim.State.IDLE
			if t == 50:
				foes[i].hp -= 9 + i
		await physics_frame
	await _shot("hit_" + when)
	a.heretics.clear()
	for i: int in 80:
		await physics_frame
	var feel: Feel = root.find_children("*", "Feel", true, false)[0]
	for tone: int in SAID.size():
		feel._word(p.sim_position + Vector2(-60 + 30 * tone, 14), 40, SAID[tone], tone)
		await process_frame
	for i: int in 14:
		await physics_frame
	await _shot("tones_" + when)
	quit()


func _shot(named: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), named])
