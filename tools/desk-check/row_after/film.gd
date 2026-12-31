extends SceneTree
## Films the row of the next step once there is none left (the altar at its second tier, Main._village_says): a villager who asks for something, all asked for
## handed over, and the day of the lamps. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
##   script|film.gd|--village=oak --seed=8 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --tag=oak
## Pictures: OUT/row<tag>_<asks | none | lamps>.png; the row on stdout.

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
	await _wait(60)
	await _day(5)
	await _shot("asks")
	for id: StringName in VillagerTalk.IDS:
		_main.world_progress().serve(id)
	await _wait(90)
	await _shot("none")
	await _day(LampEvening.next(_main.world.data.world_seed))
	for id: StringName in VillagerTalk.IDS:
		_main.world_progress().serve(id)
	await _wait(90)
	await _shot("lamps")
	quit()


func _day(day: int) -> void:
	_main.world_progress().day = day
	_main.day_clock.pinned = false
	_main.day_clock.set_ticks(9000)
	await _wait(120)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	print("FILM row%s %s: day %d, %s / %s" % [_tag, what, _main.world_progress().day, _main.hud.next_step, _main.hud.next_hint])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/row%s_%s.png" % [_out, _tag, what])
