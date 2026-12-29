extends SceneTree
## Films a villager who sees that the local player brings all it asked for (VillagerHello.brought): the turn, the hop and the words. For list.txt:
##   script|brought.gd|--map=new --seed=8 --time=9000 --test-hello=farmer --test-no-spawns --test-no-creatures
## Pictures: OUT/brought_<weather>_<day or dusk ..>_<villager>_<ticks since it began>.png
const AGES: PackedInt32Array = [0, 4, 8, 12, 18, 60, 130]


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
	for other: StringName in VillagerTalk.IDS:
		main.hello.met(other, main.visit.today)  # nobody's hello comes between
	main.put_test_hello(id)
	main.talk_to(id)  # it asks
	for i: int in 60:  # the picture is dark at first where he is put
		await physics_frame
	for v: VillagerView in main.folk.views:
		v.bubble.hush()
	main.folk._hails.clear()
	var r: VillagerTalk.Request = main.visit.open_request(id, main.world_progress())
	if r == null:
		print("FILM no request")
		quit(1)
		return
	main.put_test_hello(id)
	main.player.inventory.add(r.item, r.count)
	var ticks: int = 0
	while not main.hello.brought or main.folk._hails.is_empty():
		await physics_frame
		ticks += 1
		if ticks > 600:
			print("FILM nobody saw it")
			quit(1)
			return
	var what: String = "%s_%s_%s" % [Weather.NAMES[main.weather().kind()], DayClock.PHASE_NAMES[main.day_clock.phase()], id]
	var shots: Dictionary[String, Image] = {}
	var age: int = 0
	for at: int in AGES:
		while age < at:
			await physics_frame
			age += 1
		var name: String = "brought_%s_%03d" % [what, at]
		print("FILM %s" % name)
		if not blind:
			await RenderingServer.frame_post_draw
			shots[name] = root.get_texture().get_image()
	for name: String in shots:
		shots[name].save_png("%s/%s.png" % [out, name])
	quit()
