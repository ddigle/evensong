extends SceneTree
## Films the row under the next step's line where the village has something for him that he has not heard of yet (Main._row_under): the farmer's request, the
## same day once he heard it (the potions' advice is back), the day the lamps are lit by hand, by day and at dusk, and the row below in the dungeon.
## Pictures: OUT/village_row_<what><tag>.png (--tag=<word>); each row on stdout. For list.txt:
##   script|film.gd|--test-no-spawns --test-no-creatures --tag=oak
##   script|film.gd|--map=new --test-no-spawns --test-no-creatures --tag=river

var _out: String = ""
var _tag: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.folk == null or _main.visit == null:
		await physics_frame
	_main.player.local_input = false
	var p: WorldProgress = _main.world_progress()
	_main._next_met.assign([Crafting.WORKBENCH, Crafting.ANVIL])  # on to the leader
	_main.player.inventory.add(Main.weapon_wanted(_main.player.inventory, _main.player.class_id()), 1)
	_main.day_clock.set_ticks(9000)
	await _shot("first_day")
	p.day = 2
	await _shot("asks")
	_main.put_test_hello(&"farmer")
	_main.talk_to(&"farmer")
	await _shot("heard")
	p.day = LampEvening.next(_main.world.data.world_seed)
	await _shot("lamps")
	_main.travel(Config.MAP_DUNGEON)
	await _shot("below")
	_main.travel(Config.MAP_SURFACE)
	_main.day_clock.set_ticks(LampEvening.FROM - 300)
	await _shot("dusk")
	quit()


## After the notes of a new day have gone.
func _shot(what: String) -> void:
	for i: int in 200 if _blind else 400:
		await physics_frame
	print("FILM %s day=%d line=%s row=%s" % [what, _main.sky_day(), _main.hud.next_step, _main.hud.next_hint])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/village_row_%s%s.png" % [_out, what, _tag])
