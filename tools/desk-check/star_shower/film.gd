extends SceneTree
## Films the night many stars fall (StarShower): the first as it shines up in the picture, on its way and going out of it, the ones after it over him, the
## note with all their sides, what lies there with its beam, and the note as one is taken; with --test-shower=0, the farmer's word in that day's morning.
## For list.txt:
##   script|film.gd|--map=new --seed=8 --test-shower=5 --test-no-spawns --test-no-creatures
##   script|film.gd|--map=new --seed=8 --test-shower=0 --test-no-spawns --test-no-creatures
##   (--test-shower=5:0.4: the first sets out nearer the picture's middle)
## Pictures: OUT/star_<first_a | first_b | first_c | second | third | lands | all | lies | taken | farmer><tag>.png (--tag=<word>)
var _out: String = ""
var _blind: bool = false
var _main: Main
var _tag: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	if CliOptions.current().test_shower == 0:
		await _the_farmer()
	else:
		await _the_night()
	quit()


func _the_farmer() -> void:
	while _main.folk == null:
		await physics_frame
	for i: int in 2400:  # he comes out of his house in a while, and walks
		if _main.folk.views[0].bubble.talking():
			break
		if i % 60 == 0 and _main.folk.views[0].visible:
			_main.player.teleport(_main.folk.views[0].position + Vector2(Config.TILE, 1.5 * Config.TILE))
		await physics_frame
	await _wait(30)
	await _shot("farmer")


func _the_night() -> void:
	_main.put_test_shower(2)  # again: the clock went on while the game came up
	_main.player.teleport(Arena.spawn_feet(_main.world.data.altar_rect.end + Vector2i(1, 1)))
	var up: int = StarShower.tick_of(0) - FallingStar.FALL_TICKS
	await _till(up + 12)
	await _shot("first_a")
	await _till(up + 70)
	await _shot("first_b")
	await _till(up + 130)
	await _shot("first_c")
	await _till(up + StarShower.GAP + 90)
	await _shot("second")
	await _till(up + 2 * StarShower.GAP + 110)
	await _shot("third")
	_main.player.teleport(Arena.spawn_feet(_main.shower.stars[3].at + Vector2i(1, 4)))  # where the fourth comes down
	await _till(StarShower.tick_of(3) + 25)
	await _shot("lands")
	await _till(StarShower.tick_of(4) - 60)
	await _shot("all")
	await _till(StarShower.tick_of(4) + 60)
	await _shot("lies")
	var c: Vector2i = _main.shower.stars[3].at
	_main.player.teleport(Arena.spawn_feet(c + Vector2i(0, 1)))
	_main.player.aim_sector = Aim.Sector.NORTH
	if not _main.pick_up():
		print("FILM F does not take it")
	await _wait(12)
	await _shot("taken")


func _shot(what: String) -> void:
	print("FILM star_%s: day=%d tick=%d me=%s | lie=%s | notes=%s | farmer: %s" % [what, _main.world_progress().day, _main.day_clock.ticks, Aim.feet_cell(_main.player.sim_position),
		_main.shower.left(_main.world.data, _main.day_clock.ticks), _main.hud._note_texts,
		_main.folk.views[0].bubble.lines if _main.folk != null else PackedStringArray()])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/star_%s%s.png" % [_out, what, _tag])


func _till(tick: int) -> void:
	while _main.day_clock.ticks < tick:
		await physics_frame


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
