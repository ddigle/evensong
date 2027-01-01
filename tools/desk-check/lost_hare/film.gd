extends SceneTree
## Films the hare of the dungeon (LostHare): in its room, stroked, coming after him, cowering while a foe is after him, up the stairs with him and off
## to the village; with --test-hare=home, by the farmer's garden and round him as he strokes it. For list.txt:
##   script|film.gd|--map=new --seed=8 --test-hare --time=night --test-no-spawns
##   script|film.gd|--map=new --seed=8 --test-hare=home --time=300 --test-no-creatures
##   (--test-night-glow=1.5: it, and the foe, half as bright again)
##   script|film.gd|--look=ma --map=new --seed=8 --test-hare --test-altar-tier=1 --time=night --test-no-spawns
##   (the leader is beaten there, so it is in the second dungeon)
## Pictures: OUT/hare_<room | stroked | comes | cowers | stairs | runs | garden | lap>.png
const KEYS: Dictionary[StringName, Vector2] = {&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT, &"move_up": Vector2.UP, &"move_down": Vector2.DOWN}
const PACE: float = Config.WALK_SPEED / Config.NET_TICK_RATE
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	_main.player.local_input = false
	_main.player.vitals.hp = Config.PLAYER_HP_MAX
	if CliOptions.current().test_altar_tier > 0:
		_main.world_progress().boss_defeated = true
		_main.put_test_hare(false)
		await _wait(20)
	if CliOptions.current().test_hare == "home":
		await _by_the_garden()
	else:
		await _up()
	quit()


func _by_the_garden() -> void:
	_main.put_test_hare(true)  # again: the merchant has taken his place since, and the hare keeps away from it
	_look()
	await _wait(20)
	await _shot("garden")
	_main.player.teleport(_main.hare._at + Vector2(0.0, 1.3 * Config.TILE))  # there is room there to run round him
	_look()
	await _wait(5)
	_stroke()
	await _wait(LostHare.MINDS_TICKS + 25)
	await _shot("lap")


func _up() -> void:
	_look()
	await _wait(5)
	await _shot("room")
	_stroke()
	await _wait(20)
	await _shot("stroked")
	var data: WorldData = _main.current_world().data
	var stairs: Vector2i = QuietRooms.arrival(data.world_seed, data.size, data.map_id)
	var steps: Dictionary[Vector2i, int] = LostHare._steps(data, stairs)
	var c: Vector2i = Aim.feet_cell(_main.player.sim_position)
	var gone: int = 0
	var cowered: bool = false
	while c != stairs:
		for d: Vector2i in DungeonGen.STEPS:
			if steps.get(c + d, 9999) < steps[c]:
				c += d
				break
		gone += 1
		while _main.player.sim_position != Villagers.feet(c):
			if _main.player.sim_position.distance_to(_main.hare._at) < 4.5 * Config.TILE:
				_main.player.teleport(_main.player.sim_position.move_toward(Villagers.feet(c), PACE))
			await physics_frame
			_main.player.vitals.hp = Config.PLAYER_HP_MAX
			if _main.hare.does == LostHare.Does.COWERS:
				if not cowered:
					await _wait(20)
					await _shot("cowers")
				cowered = true
				for h: HereticSim in _main.arenas[data.map_id].heretics.duplicate():
					_main.arenas[data.map_id].hit_heretic(h, 9999)
		if gone == 8:
			await _shot("comes")
		if gone == 12:
			var from: Vector2i = c
			for i: int in 6:
				for d: Vector2i in DungeonGen.STEPS:
					if steps.get(from + d, 9999) < steps[from]:
						from += d
						break
			_main.arenas[data.map_id].spawn_heretic(Arena.spawn_feet(from))
	var ticks: int = 0
	while _main.hare._at.distance_to(_main.player.sim_position) > LostHare.HEEL_PX + 2.0 and ticks < 1200:
		ticks += 1
		await physics_frame
	await _shot("stairs")
	_main.travel(Config.MAP_SURFACE)
	await _wait(LostHare.MINDS_TICKS + 40)
	await _shot("runs")


## The mouse had him look elsewhere till now.
func _look() -> void:
	_main.player.aim_sector = Aim.sector(_main.hare._at - _main.player.sim_position)


func _stroke() -> void:
	_look()
	if not _main.pick_up():
		print("FILM F does not stroke the hare")


func _shot(what: String) -> void:
	print("FILM hare_%s: day=%d tick=%d map=%d | hare=%s %s facing=%s walking=%s | me=%s (%.0f px)" % [what, _main.world_progress().day, _main.day_clock.ticks, _main.current_map,
		Aim.feet_cell(_main.hare._at), LostHare.Does.keys()[_main.hare.does], RigData.Dir.keys()[_main.hare._facing], _main.hare.me != null and _main.hare.me.sim.walking,
		Aim.feet_cell(_main.player.sim_position), _main.player.sim_position.distance_to(_main.hare._at)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/hare_%s.png" % [_out, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
