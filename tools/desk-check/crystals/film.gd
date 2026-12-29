extends SceneTree
## The three crystals of the elements as they lie on the ground, side by side and the green one alone. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=dusk --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --class=paladin
## Pictures: OUT/crystals_<village>_<phase>.png
const LAID: Array[Vector2i] = [Vector2i(-26, 26), Vector2i(0, 26), Vector2i(26, 26), Vector2i(-60, 4), Vector2i(60, 4)]
const WHICH: Array[StringName] = [&"crystal_ice", &"crystal_earth", &"crystal_fire", &"crystal_earth", &"crystal_earth"]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	for i: int in 60:
		await process_frame
	for i: int in WHICH.size():
		var d: WorldData.Drop = WorldData.Drop.new(main.world.data.new_drop_id(), WHICH[i], 1, ItemDB.normalize_grade(WHICH[i]), Vector2i(main.player.sim_position) + LAID[i])
		main.world.apply_edit(EditLog.WorldEdit.drop_put(d))
	for i: int in 90:
		await process_frame
	var name: String = "%s_%s" % [str(Village.Kind.keys()[Village.kind_of(main.world.data)]).to_lower(), "night" if main.day_clock.night() else "day"]
	print("CRYSTALS %s: %d lie there" % [name, main.world.data.drops.size()])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/crystals_%s.png" % [out, name])
	quit()
