extends SceneTree
## Films a villager saying hello to the local player (VillagerHello): the turn, the hop and the words. For list.txt:
##   script|film.gd|--seed=8 --time=9000 --test-hello=farmer --test-no-spawns --test-no-creatures
## Pictures: OUT/hello_<villager>_<ticks since it began>.png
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
	var ticks: int = 0
	while main.folk == null or main.folk._hails.is_empty():
		await physics_frame
		ticks += 1
		if ticks > 600:
			print("FILM no hello")
			quit(1)
			return
	var id: StringName = CliOptions.current().test_hello
	var shots: Dictionary[String, Image] = {}
	var age: int = 0
	for at: int in AGES:
		while age < at:
			await physics_frame
			age += 1
		var name: String = "hello_%s_%03d" % [id, at]
		print("FILM %s" % name)
		if not blind:
			await RenderingServer.frame_post_draw
			shots[name] = root.get_texture().get_image()
	for name: String in shots:
		shots[name].save_png("%s/%s.png" % [out, name])
	quit()
