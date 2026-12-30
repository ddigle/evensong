extends SceneTree
## Films the lamp fox leading the local player in the morning (VillageBeasts._lead): F beside it, he walks after it by the way it goes, stands still once
## so that it waits for him, and it stands at the light's edge looking where FoxWay says. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=300 --test-altar-tier=2 --test-collection=3 --test-no-spawns --test-no-creatures
## With --time=53900 a morning in fog begins (the seeds in list.txt), with a ring of mushrooms.
## Pictures: OUT/fox_way_<ring | tracks>_<stroked | walks | waits | looks | home>.png
const NEAR_PX: float = 26.0
const KEYS: Dictionary[StringName, Vector2] = {&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT, &"move_up": Vector2.UP, &"move_down": Vector2.DOWN}
var _out: String = ""
var _blind: bool = false
var _main: Main
var _fox: VillageBeasts.Beast
var _name: String = ""
var _trail: PackedVector2Array = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(90)
	while _main.day_clock.night():
		await physics_frame
	_main.day_clock.set_ticks(300)  # the same moment however long the window took to open
	await _wait(60)
	for b: VillageBeasts.Beast in _main.beasts.beasts:
		_fox = b if b.kind == &"lamp_fox" else _fox
	while _fox != null and (_fox.sim.walking or _fox.shown < 1.0):
		await physics_frame
	var way: Vector2 = Vector2.ZERO
	for i: int in 4:
		var to: Vector2 = Vector2.from_angle(PI / 2.0 + i * PI / 2.0)
		if _fox != null and way == Vector2.ZERO and VillageBeasts.is_way(_main.world.data, _fox.sim.pos, _fox.sim.pos + to * 20.0):
			way = to
	if way == Vector2.ZERO:
		print("FILM no fox, or no room beside it")
		quit()
		return
	_main.player.teleport(_fox.sim.pos + way * 16.0)
	_main.camera.follow()
	_main.player.local_input = false
	_main.player.aim_sector = Aim.sector(-way)
	await _wait(20)
	if not _main.pick_up():
		print("FILM F does not stroke the fox")
	await _wait(2)
	if _fox.goal == null:
		print("FILM it leads nowhere: day %d tick %d" % [_main.sky_day(), _main.day_clock.ticks])
		quit()
		return
	_name = str(FoxWay.Kind.keys()[_fox.goal.kind]).to_lower()
	await _wait(28)
	await _shot("stroked")
	_main.player.local_input = true
	var ticks: int = 0
	var far: float = _length()
	var stood: bool = false
	while _fox.goal != null and _fox.greets_at != _fox.run[_fox.run.size() - 1] and ticks < 3000:
		await _after()
		ticks += 1
		if ticks == VillageBeasts.STROKE_TICKS + 40:
			await _shot("walks")
		if not stood and far > 8.0 * Config.TILE and _length() < far * 0.5:
			stood = true
			_press(Vector2.ZERO)
			for i: int in 110:
				_note_way()
				await physics_frame
			await _shot("waits")
	for i: int in 50:
		await _after()
	_press(Vector2.ZERO)
	await _wait(30)
	await _shot("looks")
	while not _fox.run.is_empty():
		await physics_frame
	await _shot("home")
	quit()


## How far it has yet to go (px).
func _length() -> float:
	var out: float = _fox.greets_at.distance_to(_fox.run[_fox.next])
	for i: int in range(_fox.next + 1, _fox.run.size()):
		out += _fox.run[i].distance_to(_fox.run[i - 1])
	return out


## One tick of his walking the way it went.
func _after() -> void:
	var me: Vector2 = _main.player.sim_position
	_note_way()
	while _trail.size() > 1 and me.distance_to(_trail[0]) < 5.0:
		_trail.remove_at(0)
	_press(_trail[0] - me if me.distance_to(_fox.sim.pos) > NEAR_PX else Vector2.ZERO)
	await physics_frame


func _note_way() -> void:
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(_fox.sim.pos) > 6.0:
		_trail.append(_fox.sim.pos)


func _press(way: Vector2) -> void:
	for k: StringName in KEYS:
		if way.dot(KEYS[k]) > 2.0:  # px off: else he hangs on a corner
			Input.action_press(k)
		else:
			Input.action_release(k)


func _shot(what: String) -> void:
	print("FILM fox_way_%s_%s: tick=%d | fox=%s facing=%s walking=%s running=%s waits=%s | me=%s (%.0f px) | looks at %s" % [_name, what, _main.day_clock.ticks, Aim.feet_cell(_fox.sim.pos),
		RigData.Dir.keys()[_fox.sim.facing], _fox.sim.walking, _fox.sim.state == CreatureSim.State.FLEE, _fox.holds, Aim.feet_cell(_main.player.sim_position), _main.player.sim_position.distance_to(_fox.sim.pos),
		(_fox.goal.look / Config.TILE).floor() if _fox.goal != null else "nothing"])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/fox_way_%s_%s.png" % [_out, _name, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
