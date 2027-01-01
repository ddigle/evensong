extends SceneTree
## --look=ma: what is said by the way down to the first dungeon of who most of those down there are today (DayPair, NamesKo.PAIRS). The player stands before the
## way down on the first day, when nothing is said, and on the five after it: OUT/<day1 | the pair's key>.png.
var _out: String = ""
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	if View3D.live == null:
		main.add_child(View3D.new(main))
	while View3D.live == null or main.arena_here() == null or main.world_progress() == null:
		await process_frame
	main.arena_here().spawning = false
	var way: Rect2i = SurfaceGen.entrance_rect(main.world.data)
	main.player.teleport(Arena.spawn_feet(Vector2i(way.get_center().x, way.end.y + 2)))
	for day: int in range(1, 7):
		for text: String in main.hud._note_texts.duplicate():
			main.hud.unsay(text)
		if day > 1:
			main.world_progress().begin_day(day)
		for i: int in 90:
			await physics_frame
		var pair: StringName = DayPair.on(main.world.data.world_seed, main.world_progress().day)
		print("FILM day %d, %s: %s" % [main.world_progress().day, pair, main.hud._note_texts])
		if not _blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [_out, pair if pair != &"" else &"day1"])
	print("FILM done")
	quit()
