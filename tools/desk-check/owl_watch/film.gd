extends SceneTree
## Films the ash owl watching for the night's star (VillageBeasts._watch): F beside it at dusk, it minds him, flies off and sits at the light's edge looking
## that way; he walks up to it; the star comes down there; it looks at what lies there still; that is taken and it flies home. With --night=none, a night with no star: it
## looks round once and goes after him. With --night=many, the night many fall. The altar's step: --tier=<0..2> (2).
## Pictures: OUT/owl_<n>_<what><tag>.png (--tag=<word>); words on stdout. For list.txt:
##   script|film.gd|--test-collection=5 --test-no-spawns --test-no-creatures --tag=oak
##   script|film.gd|--map=new --test-collection=5 --test-no-spawns --test-no-creatures --tag=river
##   script|film.gd|--map=new --test-collection=5 --test-no-spawns --test-no-creatures --night=none --tag=none
##   script|film.gd|--map=new --test-collection=5 --test-no-spawns --test-no-creatures --night=many --tag=many
var _out: String = ""
var _tag: String = ""
var _night: String = "one"
var _tier: int = 2
var _blind: bool = false
var _main: Main
var _owl: VillageBeasts.Beast
var _n: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
		elif arg.begins_with("--night="):
			_night = arg.get_slice("=", 1)
		elif arg.begins_with("--tier="):
			_tier = arg.get_slice("=", 1).to_int()
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	var d: WorldData = _main.world.data
	_main.world_progress().altar_tier = _tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, _tier):
		_main.world.apply_edit(e)
	var day: int = 2
	while not _is_it(d, day):
		day += 1
	_main.world_progress().day = day
	_main.day_clock.set_ticks(VillageBeasts.WATCH_FROM + 300)
	await _wait(200)  # the houses come up, and it goes to its seat in the wider light
	for b: VillageBeasts.Beast in _main.beasts.beasts:
		_owl = b if b.kind == &"ash_owl" else _owl
	if _owl == null or not _beside(_owl.sim.pos):
		print("FILM no owl, or no room beside it")
		quit()
		return
	await _wait(10)
	await _shot("before")
	if not _main.pick_up():
		print("FILM F does not stroke it")
	await _wait(20)
	await _shot("minds")
	await _wait(30)
	await _shot("round")
	await _wait(80)
	await _shot("flies")
	if _night == "none":
		await _wait(300)
		await _shot("after")
		quit()
		return
	while _owl.sim.walking:
		await _wait(1)
	await _shot("sits_far")
	_beside(_owl.sim.pos)
	await _wait(60)
	await _shot("sits")
	var lands: int = StarShower.tick_of(0) if _night == "many" else FallingStar.tick_of(d.world_seed, day)
	print("FILM sits %d s before the star comes down" % ((lands - _main.day_clock.ticks) / Config.NET_TICK_RATE))
	_main.day_clock.set_ticks(lands - FallingStar.FALL_TICKS - 20)
	await _wait(20 + FallingStar.FALL_TICKS * 2 / 3)
	await _shot("star")
	if _night == "many":
		for n: int in range(1, StarShower.MANY):
			await _wait(StarShower.GAP)
			await _shot("star_%d" % n)
		await _wait(500)
	await _wait(120)
	await _shot("lies")
	var c: Vector2i = Aim.feet_cell(_owl.sees)
	_main.player.teleport(Villagers.feet(c))
	await _wait(60)
	await _shot("there")
	print("FILM F there: %s" % _main.pick_up())
	await _wait(30)
	_beside(_owl.sim.pos)
	await _wait(120)
	await _shot("home")
	quit()


func _is_it(d: WorldData, day: int) -> bool:
	var many: bool = StarShower.night_of(d.world_seed) == day
	var star: bool = FallingStar.tick_of(d.world_seed, day) >= 0
	return many if _night == "many" else not many and star == (_night == "one")


## He stands beside `at` and looks at it.
func _beside(at: Vector2) -> bool:
	for i: int in 8:
		var way: Vector2 = Vector2.from_angle(PI / 2.0 + i * PI / 4.0)
		if Movement.can_stand(_main.world.data, at + way * 16.0):
			_main.player.teleport(at + way * 16.0)
			_main.camera.follow()
			_main.player.aim_sector = Aim.sector(-way)
			return true
	return false


func _shot(what: String) -> void:
	_n += 1
	print("FILM owl_%d_%s: tick=%d me=%s owl=%s looks=%s sees=%s walks=%s shown=%.2f star=%s prompt=%s" % [_n, what, _main.day_clock.ticks,
		Aim.feet_cell(_main.player.sim_position), Aim.feet_cell(_owl.sim.pos), ["south", "north", "east", "west"][[RigData.Dir.SOUTH, RigData.Dir.NORTH, RigData.Dir.EAST,
		RigData.Dir.WEST].find(_owl.sim.facing)], Aim.feet_cell(_owl.sees) if _owl.sees.is_finite() else null, _owl.sim.walking, _owl.shown, _main.star.at,
		_main.prompt_for(_main.player)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/owl_%d_%s%s.png" % [_out, _n, what, _tag])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
