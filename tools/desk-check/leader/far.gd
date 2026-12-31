extends SceneTree
## Films the leader's fire bolts (volley) loosed at one who stands far off, beside him as the picture has it: does the player see it coming? For far.txt:
##   script|far.gd|--class=archer --test-no-spawns --test-no-creatures --map=new --test-boss=0,4 --test-boss-attack=volley [--look=ma]
## Pictures: OUT/far_<look>_<ticks since the blow began>.png; words: a FILM line for each, with how far off he and the nearest bolt are.

const AT: PackedInt32Array = [6, 20, 34, 46, 58, 70, 82, 94, 106, 118, 130, 142]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).boss_fight() == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var f: BossFight = main.boss_fight()
	var look: String = "ma" if MapCam.asked else "now"
	var at: Vector2 = _far_off(main, f)
	for i: int in 200:
		_keep(main, f, at)
		await physics_frame
	f.begin_attack(BossSim.Attack.VOLLEY, main.player, [main.player] as Array[Player])
	var began: int = f.sim.fight_ticks
	for tick: int in AT:
		while f.sim.fight_ticks - began < tick:
			_keep(main, f, at)
			await physics_frame
		var bolt: float = INF
		for b: BossFight.Bolt in f.bolts:
			bolt = minf(bolt, b.pos.distance_to(Combat.body_point(main.player.sim_position)))
		print("FILM far_%s_%03d: he is %.0f px off, the nearest of %d bolts %.0f" % [look, tick, f.sim.pos.distance_to(main.player.sim_position), f.bolts.size(), bolt])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/far_%s_%03d.png" % [out, look, tick])
	quit()


## The farthest place in the room he is seen from, as near to straight beside him in the turned picture as there is.
func _far_off(main: Main, f: BossFight) -> Vector2:
	var best: Vector2 = main.player.sim_position
	for far: int in range(224, 120, -8):
		for turn: int in [0, 180, 15, -15, 165, 195, 30, -30, 150, 210]:
			var to: Vector2 = f.sim.home + MapCam.MA.on_map(Vector2.from_angle(deg_to_rad(turn))) * far
			if f.room.holds(to) and Movement.can_stand(main.player.data, to) and Combat.line_clear(main.player.data, Combat.body_point(f.sim.home), Combat.body_point(to)):
				return to
	return best


func _keep(main: Main, f: BossFight, at: Vector2) -> void:
	f.sim.recover = 400
	f.sim.pos = f.sim.home
	main.player.vitals.hp = Config.PLAYER_HP_MAX
	if main.player.sim_position.distance_to(at) > 1.0:
		main.player.teleport(at)
