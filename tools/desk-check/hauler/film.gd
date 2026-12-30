extends SceneTree
## Films who carries the load of the day (Hauler): standing with it, running, digging himself in, and what he leaves when he is caught there. For list.txt:
##   script|film.gd|--map=new --seed=3 --class=archer --test-room=hauler --test-no-creatures --test-no-spawns
## Pictures: OUT/hauler_<stands | runs | digs | left>.png


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.current_map != Config.MAP_DUNGEON or main.arenas[Config.MAP_DUNGEON].hauler.him == null:
		await physics_frame
	main.player.local_input = false
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	a.spawning = true  # he takes his steps only in a dungeon that lives
	a.spawn_timer = -100000  # nobody else comes
	var h: Hauler = a.hauler
	var him: HereticSim = h.him
	await _shot(out, blind, "stands", 40, main, h)
	_beside(main, a, him, Config.HAULER_SEES_PX - Config.TILE)
	while h.does != Hauler.Does.RUNS:
		await physics_frame
	await _shot(out, blind, "runs", 50, main, h)
	while h.does == Hauler.Does.RUNS:
		await physics_frame
	_beside(main, a, him, Config.HAULER_FOUND_PX + 1.5 * Config.TILE)
	await _shot(out, blind, "digs", 25, main, h)
	a.hit_heretic(him, 9999, main.player.get_instance_id())
	await _shot(out, blind, "left", 50, main, h)
	quit()


## The player `off` px from `him`, in his sight and as far from where he runs as there is room.
func _beside(main: Main, a: Arena, him: HereticSim, off: float) -> void:
	for k: int in 32:
		var to: Vector2 = him.pos + Vector2(off, 0).rotated(TAU * k / 32.0)
		if Movement.can_stand(a.data, to) and Combat.line_clear(a.data, Combat.body_point(him.pos), Combat.body_point(to)) \
				and (him.march.is_empty() or (him.march[0] - him.pos).dot(to - him.pos) <= 0.0):
			main.player.teleport(to)
			main.camera.follow()
			return


func _words(main: Main, h: Hauler) -> String:
	var who: String = "%s, %.0f px off" % [Hauler.Does.keys()[h.does], h.him.pos.distance_to(main.player.sim_position)] if h.him != null else "gone"
	return "%s, lying about %d, notes %s" % [who, main.arenas[Config.MAP_DUNGEON].data.drops.size(), ", ".join(main.hud._note_texts)]


func _shot(out: String, blind: bool, what: String, ticks: int, main: Main, h: Hauler) -> void:
	for i: int in ticks:
		await physics_frame
	print("FILM %s: %s" % [what, _words(main, h)])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/hauler_%s.png" % [out, what])
