extends SceneTree
## Films the morning the hares are in the farmer's field (docs/design/life-hours.md, the seventh day): from afar, as he walks in and they run off, with the first by him,
## and all three with the farmer's word. For list.txt:
##   script|film.gd|--test-field-hares --class=paladin --map=new --look=ma --seed=2 --test-no-spawns --test-no-creatures
## Pictures: OUT/hares_<far | off | first | all>.png. The FILM lines: the tick, how far off each is (px), what the farmer says.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).folk == null or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	while main.field_hares.hares.is_empty():
		await physics_frame
	var h: FieldHares = main.field_hares
	var at: Vector2 = h.places[0]
	for p: Vector2 in h.places:
		if DungeonGen.STEPS.all(func(s: Vector2i) -> bool: return h.places.has(p + Vector2(s * Config.TILE))):
			at = p
			break
	_stand(main, at + Vector2(0.0, 5.0 * Config.TILE))
	await _wait(70)
	await _shot(main, "far")
	while main.player.sim_position.distance_to(at) > 1.0:
		_stand(main, main.player.sim_position.move_toward(at, Config.WALK_SPEED / Config.NET_TICK_RATE))
		await physics_frame
	await _shot(main, "off")
	for i: int in 1200:
		if h.hares.any(func(a: FieldHares.Hare) -> bool: return a.comes and a.sits()):
			break
		await physics_frame
	await _shot(main, "first")
	for i: int in 1200:
		if h.by_him():
			break
		await physics_frame
	await _wait(40)
	await _shot(main, "all")
	quit()


func _stand(main: Main, at: Vector2) -> void:
	main.player.teleport(at)
	main.camera.follow()


func _shot(main: Main, what: String) -> void:
	var off: Array = main.field_hares.hares.map(func(a: FieldHares.Hare) -> int: return roundi(a.at().distance_to(main.player.sim_position)))
	print("FILM hares_%s: tick=%d off=%s farmer=%s" % [what, main.day_clock.ticks, off, main.folk.views[0].bubble.words])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/hares_%s.png" % [_out, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
