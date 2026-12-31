extends SceneTree
## Films the local player handing over what a villager asked for: it flies there, the villager hops, the money flies back (Takes3D.handed). For list.txt:
##   script|film.gd|--map=new --seed=8 --time=21000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/hand_<village>_<villager>_<ticks since he gave it>.png
const AGES: PackedInt32Array = [-1, 6, 14, 22, 30, 36, 44, 52, 70]
const WHO: Array[StringName] = [&"farmer", &"smith"]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.folk == null:
		await physics_frame
	main.player.local_input = false
	var village: String = str(Village.Kind.keys()[Village.kind_of(main.world.data)]).to_lower()
	for id: StringName in WHO:
		main.put_test_favour(id, false)
		for i: int in 60:  # the picture is dark at first where he is put
			await physics_frame
		if main.visit.open_request(id, main.world_progress()) == null:
			print("FILM no request of %s" % id)
			continue
		var money: int = main.player.inventory.count_of(ItemDB.MONEY)
		var shots: Dictionary[String, Image] = {}
		var age: int = -1
		for at: int in AGES:
			while age < at:
				if age == -1:
					main.talk_to(id)
				await physics_frame
				age += 1
			if not blind:
				await RenderingServer.frame_post_draw
				shots["hand_%s_%s_%02d" % [village, id, at]] = root.get_texture().get_image()
		print("FILM hand_%s_%s paid=%d" % [village, id, main.player.inventory.count_of(ItemDB.MONEY) - money])
		for name: String in shots:
			shots[name].save_png("%s/%s.png" % [out, name])
	quit()
