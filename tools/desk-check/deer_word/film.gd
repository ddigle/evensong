extends SceneTree
## Films the word of the day before the deer cross the fields (VillagerTalk.Visit.tells_of_deer): what the villager says as he comes near, then at each F. For
## list.txt (the day before the first of them: the innkeeper lives there by tier 1; before that it is the farmer's, after the evening's lamps):
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=1 --test-hello=innkeeper --test-no-spawns --test-no-creatures
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=0 --test-hello=farmer --test-no-spawns --test-no-creatures
## Pictures: OUT/deer_word_<villager>_<n>.png, those that say something new.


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
	while main.folk == null or main.visit == null:
		await physics_frame
	main.player.local_input = false
	main.world_progress().day = DeerHerd.FROM_DAY - 1
	for i: int in 60:  # what the day has for the villagers to say is looked for twice a second
		await physics_frame
	main.put_test_hello(id)
	var said: Array[String] = []
	for n: int in 6:
		if n > 0:
			main.talk_to(id)
		for i: int in 80:
			await physics_frame
		var words: String = ""
		for v: VillagerView in main.folk.views:
			if v.id == id and v.bubble.talking():
				words = " ".join(v.bubble.lines)
		print("FILM %d day=%d %s: %s" % [n, main.sky_day(), id, words])
		if words.is_empty() or said.has(words):
			continue
		said.append(words)
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/deer_word_%s_%d.png" % [out, id, n])
	quit()
