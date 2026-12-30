extends SceneTree
## Films the flock of midday (NoonFlock): from as far off as it is first seen, to the north of him and to the south, from halfway, as it goes up before who comes, and what is left. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=17000 --test-flock --test-no-spawns --test-no-creatures --weather=clear
##   script|film.gd|--village=oak --seed=8 --time=17000 --test-flock --test-no-spawns --test-no-creatures --weather=clear --tag=oak
## Pictures: OUT/flock<tag>_<far | south | half | up_<n> | left>.png; where the birds are on stdout.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _tag: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = "_" + a.trim_prefix("--tag=")
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	var cells: Array[Vector2i] = NoonFlock.there(_main.world.data, _main.world_progress().day)
	if cells.is_empty():
		print("FILM flock%s: nothing came" % _tag)
		quit()
		return
	var at: Vector2 = Morning.middle_px(cells[0])
	await _go_to(at + Vector2(0, 12 * Config.TILE), 240)
	await _shot("far")
	await _go_to(at - Vector2(0, 9 * Config.TILE), 150)
	await _shot("south")
	await _go_to(at + Vector2(0, 6 * Config.TILE), 150)
	await _shot("half")
	_main.player.teleport(at + Vector2(0, 2 * Config.TILE))
	_main.camera.follow()
	for n: int in 3:
		await _wait(14)
		await _shot("up_%d" % n)
	await _wait(260)
	await _shot("left")
	quit()


func _go_to(feet: Vector2, ticks: int) -> void:
	_main.player.teleport(feet)
	_main.camera.follow()
	await _wait(ticks)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var birds: Dictionary[String, int] = {}
	if View3D.live != null and View3D.live.wild != null:
		for b: Wild3D.Beast in View3D.live.wild.beasts:
			if b.wheels:
				var does: String = Wild3D.Doing.find_key(b.doing)
				birds[does] = birds.get(does, 0) + 1
	print("FILM flock%s %s: %s, %s" % [_tag, what, birds, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/flock%s_%s.png" % [_out, _tag, what])
