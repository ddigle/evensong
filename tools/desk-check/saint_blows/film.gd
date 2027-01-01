extends SceneTree
## --look=ma --boss2: what the corrupted saint's blows leave on the ground (OurRings3D: slam, landings, the cross's beams, both ways), and a bloated one's front.
## OUT/<slam | cross | cross2 | land | sack>_<ticks since it struck>.png. And how long the first picture of them holds the game up (our_blow.gdshader is drawn for the first
## time in this fight): the lines "FRAMES <first | again>" have each frame's time (ms) from 5 before the slam lands to 15 after.
const AGES: Array[int] = [0, 3, 6, 10, 14, 20]
const STANDS: Vector2 = Vector2(0, 58)  # the player from him (px)
var _out: String = ""
var _blind: bool = false
var _kept: Dictionary[String, Image] = {}  # written at the end: writing one holds the game up, and the ticks it owes then run all at once
var _main: Main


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
	for which: String in ["first", "again"] as Array[String]:
		_begin(f, BossSim.Attack.SLAM)
		await _till(f, func() -> bool: return f.sim.state_ticks >= BossSim.strike_tick(BossSim.Attack.SLAM) - 8)
		await _times(f, which)
		await _wait(f, 90)
	_begin(f, BossSim.Attack.SLAM)
	await _till(f, func() -> bool: return f.flashes.any(func(l: BossFight.Flash) -> bool: return l.what == &"slam"))
	await _series(f, "slam")
	for name: String in ["cross", "cross2"] as Array[String]:
		_begin(f, BossSim.Attack.CROSS)
		await _till(f, func() -> bool: return f.beams.any(func(b: BossFight.Beam) -> bool: return b.struck))
		await _series(f, name)
	_begin(f, BossSim.Attack.SCATTER)
	await _till(f, func() -> bool: return f.flashes.any(func(l: BossFight.Flash) -> bool: return l.what == &"land"))
	await _series(f, "land")
	_main.arena_here().pools.clear()
	_main.arena_here().add_burst(Arena.BurstKind.BODY_BURST, f.sim.home + Vector2(50, 50), 32.0)
	await _series(f, "sack")
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


func _begin(f: BossFight, attack: int) -> void:
	f.begin_attack(attack, _main.player, _main.players_on(_main.current_map))


func _till(f: BossFight, so: Callable) -> void:
	for i: int in 300:
		if so.call():
			return
		await _wait(f, 1)
	print("FILM it never came")


## Each frame's time from now till twenty ticks are over.
func _times(f: BossFight, which: String) -> void:
	var line: String = ""
	var most: float = 0.0
	var until: int = Engine.get_physics_frames() + 24
	var last: int = Time.get_ticks_usec()
	while Engine.get_physics_frames() < until:
		_keep(f)
		await process_frame
		var now: int = Time.get_ticks_usec()
		most = maxf(most, (now - last) / 1000.0)
		line += " %.1f%s" % [(now - last) / 1000.0, "*" if f.flashes.any(func(l: BossFight.Flash) -> bool: return l.what == &"slam") else ""]
		last = now
	print("FRAMES %s: longest %.1f ms; each (* the slam is seen):%s" % [which, most, line])


func _series(f: BossFight, name: String) -> void:
	var age: int = 0
	for due: int in AGES:
		await _wait(f, due - age)
		age = due
		await process_frame
		print("FILM %s_%02d drawn %d" % [name, due, View3D.live.our_rings.get_child_count()])
		if _blind:
			continue
		await RenderingServer.frame_post_draw
		_kept["%s_%02d" % [name, due]] = root.get_texture().get_image()
	await _wait(f, 60)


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
	if _main.player.sim_position.distance_to(f.sim.home + STANDS) > 1.0:
		_main.player.teleport(f.sim.home + STANDS)
