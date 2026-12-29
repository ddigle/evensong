extends SceneTree
## Films the note that counts what a villager asked for (Main._note_errands): the first of it, one more, all of it, beside another note. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-hello=farmer --test-no-spawns --test-no-creatures
## Pictures: OUT/errand_<day or dusk ..>_<villager>_<first | more | whole>.png


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var id: StringName = CliOptions.current().test_hello
	while main.folk == null:
		await physics_frame
	main.player.local_input = false
	main.put_test_hello(id)
	main.talk_to(id)  # it asks
	for i: int in 90:
		await physics_frame
	var r: VillagerTalk.Request = main.visit.open_request(id, main.world_progress())
	if r == null:
		print("FILM no request")
		quit(1)
		return
	for what: String in ["first", "more", "whole"] as Array[String]:
		var have: int = VillagerTalk.held(main.player.inventory, r.item)
		main.player.inventory.add(r.item, r.count - have if what == "whole" else 1)
		if what == "more":
			main.hud.note(NamesKo.STAR_FALLS.format({"way": NamesKo.COMPASS[0]}))  # another comes between
		for i: int in 40:
			await physics_frame
		var name: String = "errand_%s_%s_%s" % [DayClock.PHASE_NAMES[main.day_clock.phase()], id, what]
		print("FILM %s: %s" % [name, " | ".join(main.hud._note_texts)])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	quit()
