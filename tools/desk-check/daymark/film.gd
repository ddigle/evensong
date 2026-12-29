extends SceneTree
## Films the elite of the day (DayMark): the smith asking for a crystal and saying where, then the elite there, its trick's name over its head as the
## player comes near. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=1 --test-hello=smith --test-no-creatures
## Pictures: OUT/daymark_<asks | far | near>.png


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.folk == null or main.visit == null:
		await physics_frame
	main.player.local_input = false
	var p: WorldProgress = main.world_progress()
	var r: VillagerTalk.Request = main.visit.open_request(&"smith", p)
	while r == null or r.item != &"crystal_fire":
		p.day += 1
		r = main.visit.open_request(&"smith", p)
	main._mark_the_day()
	main.put_test_hello(&"smith")
	main.talk_to(&"smith")
	await _shot(out, blind, "asks", 60, main.visit.asks(&"smith", r))
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=mark"])))
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	a.spawn_timer = -100000  # nobody else comes
	var foe: HereticSim = a.mark.foe
	if foe == null:
		print("FILM no elite")
		quit(1)
		return
	await _shot(out, blind, "far", 40, "%s %s at %s" % [foe.kind, NamesKo.trick(foe), a.mark.spot.cell])
	var to: Vector2 = foe.pos + (main.player.sim_position - foe.pos).normalized() * 4.0 * Config.TILE
	if Movement.can_stand(a.data, to):
		main.player.teleport(to)
	await _shot(out, blind, "near", 20, "%.0f px away" % foe.pos.distance_to(main.player.sim_position))
	quit()


func _shot(out: String, blind: bool, what: String, ticks: int, words: String) -> void:
	for i: int in ticks:
		await physics_frame
	print("FILM %s: %s" % [what, words])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/daymark_%s.png" % [out, what])
