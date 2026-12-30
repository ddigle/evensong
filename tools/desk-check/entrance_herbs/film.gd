extends SceneTree
## Films the herbs round the first dungeon's entrance (WildGrowth.by_entrance): its heretic shrine is broken, a day begins, and he hears of it by the altar,
## then stands before the entrance. For list.txt:
##   script|film.gd|--map=new --seed=8 --test-no-spawns --test-no-creatures --tag=eight
## Pictures: OUT/herbs_<told | entrance><tag>.png (--tag=<word>)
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
	await _wait(30)
	var below: WorldData = _main.spread.dungeon
	below.put_placeable(DungeonGen.shrine_rect(below), WorldData.PLACEABLE_SHRINE_BROKEN)
	_main.day_clock.set_ticks(DayClock.cycle() - 5)
	await _wait(30)
	while not Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.contains("던전 입구")):  # the morning's words come one by one
		await physics_frame
	await _shot("told")
	_main.day_clock.set_ticks(3 * 60 * 60)
	_main.player.teleport(DungeonGen.arrival_below(SurfaceGen.entrance_rect(_main.world.data)) + Vector2(0.0, 2.0 * Config.TILE))
	await _wait(60)
	await _shot("entrance")
	quit()


func _shot(what: String) -> void:
	var data: WorldData = _main.world.data
	print("FILM herbs_%s: day=%d me=%s entrance=%s herbs=%s notes=%s" % [what, _main.world_progress().day, Aim.feet_cell(_main.player.sim_position),
		SurfaceGen.entrance_rect(data), WildGrowth.entrance_herbs(data), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/herbs_%s%s.png" % [_out, what, _tag])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
