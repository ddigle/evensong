extends SceneTree
## --look=ma --test-boss: the heretic leader's fire in fine dots: what his staff leaves over its fan (OurRings3D), his bolts and what they end in (Stuck3D, Burst3D), the
## sparks he gathers, and his circles going up with the hero inside one: the flames before the hero stay under the waist.
## OUT/<sweep_right | sweep_left | gather | bolts | ends | fire>_<ticks since it began>.png.
const AGES: Array[int] = [0, 3, 6, 10, 14, 20]
var _out: String = ""
var _blind: bool = false
var _kept: Dictionary[String, Image] = {}  # written at the end: writing one holds the game up, and the ticks it owes then run all at once
var _main: Main
var _stands: Vector2 = Vector2(0, 30)  # the hero from him (px)


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.boss_fight() == null:
		await process_frame
	_main.first_dodge.knows = true
	var f: BossFight = _main.boss_fight()
	await _wait(f, 240)
	for right: bool in [true, false]:
		_stands = MapCam.now.on_map(Vector2(34.0 if right else -34.0, 0.0))
		await _wait(f, 20)
		_begin(f, BossSim.Attack.CLEAVE)
		await _till(f, func() -> bool: return f.sim.state_ticks >= BossSim.strike_tick(BossSim.Attack.CLEAVE))
		await _series(f, "sweep_right" if right else "sweep_left", AGES)
	_stands = MapCam.now.on_map(Vector2(90.0, 30.0))
	await _wait(f, 20)
	_begin(f, BossSim.Attack.VOLLEY)
	await _wait(f, 12)
	await _series(f, "gather", [0, 9, 18] as Array[int])
	await _till(f, func() -> bool: return not f.bolts.is_empty())
	await _series(f, "bolts", [1, 8, 16] as Array[int], 0)
	await _till(f, func() -> bool: return not _view().bursts.is_empty())
	await _series(f, "ends", [0, 3, 6, 9, 12, 15] as Array[int])
	await _wait(f, 120)
	_stands = Vector2(0, 50)
	await _wait(f, 20)
	_begin(f, BossSim.Attack.BURN)
	await _till(f, func() -> bool: return f.circles.any(func(c: BossFight.Circle) -> bool: return c.erupted))
	await _series(f, "fire", AGES)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


func _view() -> BossFightView:
	return (_main.combat_views[_main.current_map] as CombatView).boss_view


func _begin(f: BossFight, attack: int) -> void:
	f.begin_attack(attack, _main.player, _main.players_on(_main.current_map))


func _till(f: BossFight, so: Callable) -> void:
	for i: int in 300:
		if so.call():
			return
		await _wait(f, 1)
	print("FILM it never came")


func _series(f: BossFight, name: String, ages: Array[int], rest: int = 60) -> void:
	var age: int = 0
	for due: int in ages:
		await _wait(f, due - age)
		age = due
		await process_frame
		var burning: int = 0
		for b: Burst3D in View3D.live.bursts:
			burning += b.broken.size() if b.kind in [Burst3D.FLARE, Burst3D.BLAZE, Burst3D.GATHER] else 0
		print("FILM %s_%02d on the ground %d, in the air %d, standing %d" % [name, due, View3D.live.our_rings.get_child_count(), View3D.live.stuck.flying.size(), burning])
		if _blind:
			continue
		await RenderingServer.frame_post_draw
		_kept["%s_%02d" % [name, due]] = root.get_texture().get_image()
	await _wait(f, rest)


## So many ticks on.
func _wait(f: BossFight, ticks: int) -> void:
	for i: int in ticks:
		_keep(f)
		await physics_frame


## He does nothing of his own, and nobody is hurt or moved.
func _keep(f: BossFight) -> void:
	f.sim.recover = 200
	f.sim.pos = f.sim.home
	_main.player.vitals.hp = Config.PLAYER_HP_MAX
	_main.player.vitals.invuln_ticks = 6
	if _main.player.sim_position.distance_to(f.sim.home + _stands) > 1.0:
		_main.player.teleport(f.sim.home + _stands)
