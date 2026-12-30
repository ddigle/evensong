extends SceneTree
## Films the evening the village's lamps are lit by hand (LampEvening), at the altar's step --tier=<0..2> (2): the dusk with all of them out, the first before,
## as and after it is lit, the ring on the ground, the last, and all of them a moment after; then the night of another evening on which nobody lit any.
## Pictures: OUT/lamps_<n>_<what><tag>.png (--tag=<word>); words on stdout. For list.txt:
##   script|film.gd|--test-no-spawns --test-no-creatures --tag=oak
##   script|film.gd|--map=new --test-no-spawns --test-no-creatures --tag=river
const FAR: float = 1.4 * Config.TILE
var _out: String = ""
var _tag: String = ""
var _tier: int = 2
var _blind: bool = false
var _main: Main
var _n: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = "_" + arg.get_slice("=", 1)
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
	_main.world_progress().day = LampEvening.FROM_DAY
	await _wait(150)  # the houses come up
	_main.day_clock.set_ticks(LampEvening.FROM - 2)
	await _wait(30)
	await _shot("begins")
	_hour(0.7)
	await _wait(20)
	var lamps: LampEvening = _main.lamp_evening
	var first: int = _nearest(lamps)
	_stand(lamps.posts[first].foot)
	await _wait(40)
	await _shot("out")
	_main.pick_up()
	for age: int in [10, 14, 40] as Array[int]:
		await _wait(age)
		await _shot("lit_%d" % age)
	while lamps.out.size() > 1:
		_stand(lamps.posts[_nearest(lamps)].foot)
		await _wait(6)
		_main.pick_up()
		if not _blind:
			await _wait(20)
	var last: Vector2 = lamps.posts[lamps.out[0]].foot
	_stand(last)
	await _wait(40)
	await _shot("last_out")
	_main.pick_up()
	await _wait(45)
	await _shot("all")
	_main.player.teleport(DungeonGen.arrival_below(Rect2i(d.altar_rect.position, d.altar_rect.size)) + Vector2(0.0, 2.0 * Config.TILE))
	await _wait(90)
	await _shot("altar")
	_main.world_progress().day = LampEvening.FROM_DAY + LampEvening.EVERY
	_main.world_progress().marks = 0
	_main.day_clock.set_ticks(LampEvening.UNTIL - 60)
	await _wait(50)
	await _shot("nobody")
	await _wait(60 + LampEvening.SELF_GAP * 9 + 60)
	await _shot("night")
	quit()


func _hour(share: float) -> void:
	_main.day_clock.set_ticks(LampEvening.FROM + int(share * Config.DUSK_TICKS))


## Before the lamp whose foot is at `foot`, or beside it, wherever there is room; he looks at it.
func _stand(foot: Vector2) -> void:
	for i: int in 16:
		var way: Vector2 = Vector2.from_angle(PI / 2.0 + ceili(i / 2.0) * (TAU / 16.0) * (1.0 if i % 2 == 0 else -1.0))
		if Movement.can_stand(_main.world.data, foot + way * FAR):
			_main.player.teleport(foot + way * FAR)
			_main.player.aim_sector = posmod(roundi((-way).angle() / (TAU / 8.0)), 8)
			return
	print("FILM no room by %s" % foot)


func _shot(what: String) -> void:
	_n += 1
	var lamps: LampEvening = _main.lamp_evening
	print("FILM lamps_%d_%s: tick=%d me=%s lit=%d/%d bright=%s prompt=%s notes=%s" % [_n, what, _main.day_clock.ticks, Aim.feet_cell(_main.player.sim_position),
		lamps.lit(), lamps.total, lamps.bright(), _main.prompt_for(_main.player), _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/lamps_%d_%s%s.png" % [_out, _n, what, _tag])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _nearest(lamps: LampEvening) -> int:
	var best: int = lamps.out[0]
	for i: int in lamps.out:
		if lamps.posts[i].foot.distance_to(_main.player.sim_position) < lamps.posts[best].foot.distance_to(_main.player.sim_position):
			best = i
	return best
