extends SceneTree
## Films the deer that cross the fields together (DeerHerd) on their first day: the morning's note, the herd at its first meadow, on the way in a file, the
## moment one takes fright and all of them run, him driving them against the altar's light, and those by him as the dusk comes.
## For new.txt and old.txt (the new map, the old one):
##   script|film.gd|--map=new --seed=8 --test-altar-tier=1 --test-no-spawns --tag=river
##   script|film.gd|--seed=5 --village=oak --test-altar-tier=1 --test-no-spawns --tag=oak
## Pictures: OUT/deer_<told | graze | file | fright | run_a..run_c | driven | leave_a | leave_b><tag>.png (--tag=<word>)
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
	_main.world_progress().day = DeerHerd.FROM_DAY - 1
	_main.day_clock.set_ticks(DayClock.cycle() - 5)
	for i: int in 60 * 60:
		if Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.contains("사슴 떼")):
			break
		await physics_frame
	await _wait(20)
	await _shot("told")
	var herd: Creatures = _main.arenas[Config.MAP_SURFACE].herd
	_by(herd, 120.0)
	await _wait(90)
	await _shot("graze")
	_main.day_clock.set_ticks(DeerHerd.LAST_LEG / (DeerHerd.GROUNDS + 1))  # they set out for the next one
	_by(herd, 240.0)
	await _wait(8 * 60)
	_by(herd, 120.0, true)
	await _wait(60)
	await _shot("file")
	_by(herd, 60.0, true)
	await _wait(8)
	await _shot("fright")
	for part: String in ["a", "b", "c"]:
		await _wait(20)
		await _shot("run_" + part)
	for i: int in 25 * 60:  # after the nearest, wherever it goes
		var mine: Array[CreatureSim] = DeerHerd.members(herd)
		if mine.is_empty() or i > 600 and mine.any(func(c: CreatureSim) -> bool: return c.state == CreatureSim.State.FLEE and not c.walking):
			break
		_step_toward(DeerHerd._midst(mine).pos)
		await physics_frame
	await _shot("driven")
	_main.day_clock.set_ticks(DeerHerd.UNTIL - 10)  # the dusk comes and he stands by them
	await _wait(5)
	_by(herd, 90.0)
	for part: String in ["a", "b"]:
		await _wait(120)
		await _shot("leave_" + part)
	quit()


## He stands `far` px from the middle of them, on the altar's side; `beside`: to the side of their way.
func _by(herd: Creatures, far: float, beside: bool = false) -> void:
	var at: Vector2 = DeerHerd._midst(DeerHerd.members(herd)).pos
	var way: Vector2 = (_main.world.data.altar_center_px() - at).normalized()
	if beside and herd.deer._trail.size() > 1:
		way = (herd.deer.at - herd.deer._trail[0]).normalized().orthogonal()
	for turn: int in 16:
		var spot: Vector2 = at + way.rotated(TAU * turn / 16.0) * far
		if Movement.can_stand(_main.world.data, spot):
			_main.player.teleport(spot)
			return


func _step_toward(to: Vector2) -> void:
	var dir: Vector2i = Movement.along(PackedVector2Array([to]), _main.player.sim_position)
	var next: Vector2 = Movement.step(_main.world.data, _main.player.sim_position, dir, Config.NET_TICK)
	if next != _main.player.sim_position:
		_main.player.teleport(next)


func _shot(what: String) -> void:
	var herd: Creatures = _main.arenas[Config.MAP_SURFACE].herd
	print("FILM deer_%s: day=%d tick=%d me=%s | herd at %s: %s | notes=%s" % [what, _main.world_progress().day, _main.day_clock.ticks, Aim.feet_cell(_main.player.sim_position),
		Aim.feet_cell(herd.deer.at) if herd.deer.at.is_finite() else "none", DeerHerd.members(herd).map(func(c: CreatureSim) -> String: return "%s %s" % [Aim.feet_cell(c.pos), CreatureSim.STATE_NAMES[c.state]]),
		_main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/deer_%s%s.png" % [_out, what, _tag])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
