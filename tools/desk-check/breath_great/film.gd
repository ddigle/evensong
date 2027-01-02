extends SceneTree
## The saint's breath in one great circle (Breath.great_on) beside the saint's slam: whether it is read as the same warning. With --boss2, at one place in his room: first his
## slam, then such a circle, each as full and as long after it struck as the other. Without, on a great day's own floor: the first one beside him, then one round him.
## OUT/<slam | breath>_<full25 | full60 | full95 | after0 | after3 | after8 | after14>.png, OUT/floor_<beside | round>_<the same>.png
const FULL: Array[float] = [0.25, 0.6, 0.95]
const AFTER: Array[int] = [0, 3, 8, 14]
const STANDS: Vector2 = Vector2(0, 33)  # the player from its middle (px): as far as the saint stops from who shoots

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _main: Main
var _a: Arena


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.first_dodge.knows = true
	_main.player.local_input = false
	if Array(OS.get_cmdline_user_args()).any(func(s: String) -> bool: return s.begins_with("--boss2")):
		await _in_his_room()
	else:
		await _on_the_floor()
	print("FILM done")
	quit()


func _in_his_room() -> void:
	while _main.boss_fight() == null:
		await process_frame
	var f: BossFight = _main.boss_fight()
	_a = _main.arena_here()
	_a.breath = null  # it holds its breath while he is up, and would take this one away
	_main.player.teleport(f.sim.home + STANDS)
	await _wait(240, f)
	f.begin_attack(BossSim.Attack.SLAM, _main.player, _main.players_on(_main.current_map))
	for full: float in FULL:
		while f.sim.state_ticks < roundi(BossSim.strike_tick(BossSim.Attack.SLAM) * full):
			await _wait(1, f)
		await _shot("slam_full%d" % roundi(full * 100.0))
	while not f.flashes.any(func(l: BossFight.Flash) -> bool: return l.what == &"slam"):
		await _wait(1, f)
	await _after("slam", f)
	await _wait(120, f)
	_a.add_pool(f.sim.home, Config.BREATH_GREAT_PX, 0, Config.BREATH_INTERVAL_TICKS, Config.BREATH_GREAT_DAMAGE, false, Config.BREATH_RISE_TICKS)
	await _circle("breath", f)


func _on_the_floor() -> void:
	_main.travel(Config.MAP_DUNGEON2)
	_main.ensure_combat(Config.MAP_DUNGEON2)
	_a = _main.arenas[Config.MAP_DUNGEON2]
	_a.ambush = null
	_a.spawning = true  # it breathes only where things come by themselves; _wait keeps the others away
	_a.mixed_on = true
	_a.breath.wait = 100000
	_a.heretics.clear()
	var wp: WorldProgress = WorldProgress.of(_a.data)
	while not Breath.great_on(_a.data.world_seed, wp):
		wp.day += 1
	var p: Player = _main.player
	var ps: Array[Player] = [p]
	for which: String in ["beside", "round"] as Array[String]:
		var found: bool = false
		for i: int in _a.data.size.x * _a.data.size.y:
			var at: Vector2 = Breath.middle(Vector2i(i % _a.data.size.x, i / _a.data.size.x))
			if not Movement.can_stand(_a.data, at):
				continue
			p.teleport(at)
			var spots: Array[Vector2] = _a.breath.greats(_a, ps)
			if not spots.is_empty() and (spots[0].distance_to(at) <= Config.BREATH_GREAT_PX) == (which == "round"):
				found = true
				break
		if not found:
			print("FILM no place for one %s him" % which)
			continue
		await _wait(90)
		_a.breath.wait = 1
		for i: int in 2 * Breath.LOOK_TICKS:
			if not _a.pools.is_empty():
				break
			await _wait(1)
		_a.breath.wait = 100000
		await _circle("floor_%s" % which)


## The great circle that fills up now, and its landing.
func _circle(what: String, f: BossFight = null) -> void:
	if _a.pools.is_empty() or not _a.pools[0].great():
		print("FILM %s: no great circle" % what)
		return
	for full: float in FULL:
		while not _a.pools.is_empty() and _a.pools[0].risen() < full:
			await _wait(1, f)
		await _shot("%s_full%d" % [what, roundi(full * 100.0)])
	while not _a.pools.is_empty():
		await _wait(1, f)
	await _after(what, f)


func _after(what: String, f: BossFight = null) -> void:
	var age: int = 0
	for due: int in AFTER:
		await _wait(due - age, f)
		age = due
		await _shot("%s_after%d" % [what, due])
	await _wait(60, f)


## So many ticks on: nobody comes, the saint does nothing of his own, and the player stays up where he is.
func _wait(ticks: int, f: BossFight = null) -> void:
	for i: int in ticks:
		_a.spawn_timer = 0
		if f != null:
			f.sim.recover = 200
			f.sim.pos = f.sim.home
			_main.player.vitals.invuln_ticks = 6
			if _main.player.sim_position.distance_to(f.sim.home + STANDS) > 1.0:
				_main.player.teleport(f.sim.home + STANDS)
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String) -> void:
	var signs: Array[DeepSign] = DeepWarn.signs(_a)
	print("FILM %s: signs %s, landed %s, he has %d HP" % [what, signs.map(func(s: DeepSign) -> String: return "%s full %.2f%s" % [s.at, s.fill, " great" if s.great else ""]),
		_a.bursts.map(func(b: Arena.Burst) -> String: return "%d at %d" % [b.kind, b.age]), _main.player.vitals.hp])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_out, what])
