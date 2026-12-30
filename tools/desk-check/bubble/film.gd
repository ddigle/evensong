extends SceneTree
## Films what a villager says from wherever in the window he stands: up in the far blur, down in the near one, behind the hotbar, in a corner. For list.txt:
##   script|film.gd|--bot=wait:1 --seed=8 --time=9000 --test-no-spawns --test-no-creatures
## Pictures: OUT/bubble_<village>_<where>.png
const PARTS: Dictionary[String, Vector2] = {"far": Vector2(0.5, 0.26), "farther": Vector2(0.36, 0.1), "near": Vector2(0.25, 0.97), "hotbar": Vector2(0.52, 0.99),
	"corner": Vector2(0.97, 0.93), "beside": Vector2(0.53, 0.62)}
const WORDS: String = "오늘은 마을의 등을 손으로 켜는 날이에요. 해가 질 때 같이 켜 주시겠어요?"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).bot == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	await _wait(90)
	var v: VillagerView = VillagerView.new(&"farmer")
	main.world.entities.add_child(v)
	v.visible = true
	var where: String = str(Village.Kind.keys()[Village.kind_of(main.world.data)]).to_lower()
	for part: String in PARTS:
		if not blind:
			v.position = View3D.live.ground_under(root.get_visible_rect().size * PARTS[part]).round()
		v.say(WORDS)
		await _wait(20)
		print("FILM bubble_%s_%s" % [where, part])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/bubble_%s_%s.png" % [out, where, part])
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
