extends SceneTree
## Films the young deer that stays behind the herd (LostFawn) on the third herd's day: with them as they graze, alone as he is told of it, him stroking it, it
## coming after him, with them again, him in the midst of them, and all of them running as he raises his weapon.
## For new.txt and old.txt (the new map, the old one):
##   script|film.gd|--map=new --seed=8 --test-altar-tier=1 --test-no-spawns --tag=river
##   script|film.gd|--seed=5 --village=oak --test-altar-tier=1 --test-no-spawns --tag=oak
## Pictures: OUT/fawn_<n>_<with | alone | stroked | comes_a..c | home | among | runs_a | runs_b><tag>.png (--tag=<word>); words on stdout.
var _out: String = ""
var _tag: String = ""
var _blind: bool = false
var _main: Main
var _herd: Creatures
var _n: int = 0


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
	_main.player.local_input = false
	await _wait(30)
	_main.world_progress().day = LostFawn.FIRST_DAY
	_main.day_clock.set_ticks(DeerHerd.LAST_LEG / 2 - 5 * 60)
	_herd = _main.arenas[Config.MAP_SURFACE].herd
	_herd.deer._came = -1
	for i: int in 60 * 10:  # late as it is, they come in
		_main.day_clock.set_ticks(60)
		if not DeerHerd.members(_herd).is_empty() and _main.fawn.me != null:
			break
		await physics_frame
	await _wait(20)
	_by(_main.fawn._at, 150.0)
	await _wait(60)
	await _shot("with")
	_main.day_clock.set_ticks(DeerHerd.LAST_LEG / 2)  # they go on, it stays
	_by(_main.fawn._at, 300.0)
	for i: int in 60 * 40:
		if _main.fawn.alone:
			break
		await physics_frame
	for i: int in 60 * 20:  # the notes before it are read
		if Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.contains("새끼")):
			break
		await physics_frame
	_by(_main.fawn._at, 60.0)
	await _wait(60)
	await _shot("alone")
	_main.player.teleport(_main.fawn._at + Vector2(16.0, 2.0))
	_main.player.aim_sector = Aim.sector(Vector2.LEFT)
	await _wait(20)
	_main.pick_up()
	await _wait(12)
	await _shot("stroked")
	for i: int in 60 * 40:
		if _main.fawn.home:
			break
		if i in [120, 300, 480]:
			await _shot("comes_%d" % i)
		if _main.player.sim_position.distance_to(_main.fawn._at) < 3.0 * Config.TILE:
			_step_toward(_herd.deer.at)
		await physics_frame
	await _wait(20)
	await _shot("home")
	await _wait(60 * 5)
	_by(_herd.deer.at, 12.0)
	await _wait(60 * 3)
	await _shot("among")
	_main.player.aim_sector = Aim.sector(DeerHerd._midst(DeerHerd.members(_herd)).pos - _main.player.sim_position)
	_main.player.tick_controls(Vector2i.ZERO, DeerHerd.members(_herd)[0].pos, true, true, true, 1.0 / 60.0)
	for part: String in ["a", "b"]:
		await _wait(14)
		await _shot("runs_" + part)
	quit()


func _by(at: Vector2, far: float) -> void:
	var way: Vector2 = (_main.world.data.altar_center_px() - at).normalized()
	for turn: int in 16:
		var spot: Vector2 = at + way.rotated(TAU * turn / 16.0) * far
		if Movement.can_stand(_main.world.data, spot):
			_main.player.teleport(spot)
			return


var _way: PackedVector2Array = []
var _way_for: int = 0


func _step_toward(to: Vector2) -> void:
	_way_for -= 1
	if _way_for < 0 or _way.is_empty():
		_way_for = 60
		_way = LostHare._way(_main.world.data, Aim.feet_cell(_main.player.sim_position), Aim.feet_cell(to))
	if not _way.is_empty():
		_main.player.teleport(_main.player.sim_position.move_toward(_way[0], Config.WALK_SPEED / 60.0))
		if _main.player.sim_position.distance_to(_way[0]) < 1.0:
			_way.remove_at(0)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	_n += 1
	print("FILM %d %s tick=%d me=%s fawn=%s home=%s trusts=%s does=%d notes=%s deer=%s" % [_n, what, _main.day_clock.ticks, Aim.feet_cell(_main.player.sim_position),
		Aim.feet_cell(_main.fawn._at), _main.fawn.home, _herd.deer.trusts, _main.fawn.does, _main.hud._note_texts,
		DeerHerd.members(_herd).map(func(c: CreatureSim) -> String: return "%s%s" % [Aim.feet_cell(c.pos), "!" if c.state == CreatureSim.State.FLEE else ""])])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/fawn_%d_%s%s.png" % [_out, _n, what, _tag])
