extends SceneTree
## Follows who carries the load of the day (Hauler) at a walk, along his own way, till he has dug himself in: whether the screen shows where he went, and whether the
## dust and the sound last as long as he digs. For list.txt:
##   script|chase.gd|--map=new --seed=3 --class=archer --test-room=hauler --test-no-creatures --test-no-spawns [--look=ma]
## Pictures: OUT/hauler_chase_<look>_run<tick>.png every EVERY ticks of his flight, _dig<tick>.png every DIG_EVERY of the digging, _gone.png. A line each time the
## shovel is heard, with the tick of the digging.

const EVERY: int = 45
const DIG_EVERY: int = 10
const KEEP: float = Config.HAULER_FOUND_PX + 1.5 * Config.TILE  # nearer he turns


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.current_map != Config.MAP_DUNGEON or main.arenas[Config.MAP_DUNGEON].hauler.him == null:
		await physics_frame
	main.player.local_input = false
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	a.spawning = true  # he takes his steps only in a dungeon that lives
	a.spawn_timer = -100000  # nobody else comes
	var h: Hauler = a.hauler
	var him: HereticSim = h.him
	var look: String = "ma" if MapCam.asked else "now"
	_near(main, a, him)
	while h.does != Hauler.Does.RUNS:
		await physics_frame
	var trail: PackedVector2Array = [main.player.sim_position, him.pos]
	var heard: int = _shovels()
	var t: int = 0
	while h.him != null and h.does in [Hauler.Does.RUNS, Hauler.Does.DIGS]:
		await physics_frame
		t += 1
		if h.him == null:
			break
		trail.append(him.pos)
		_walk(main, trail, him)
		var digging: int = h._ticks if h.does == Hauler.Does.DIGS else -1
		if _shovels() > heard:
			heard = _shovels()
			print("FILM %s: the shovel at %d of the digging" % [look, digging])
		if digging < 0 and t % EVERY == 0:
			await _shot(out, blind, "%s_run%03d" % [look, t], main, him)
		elif digging >= 0 and digging % DIG_EVERY == 5:
			await _shot(out, blind, "%s_dig%03d" % [look, digging], main, him)
	for i: int in 20:
		await physics_frame
	await _shot(out, blind, "%s_gone" % look, main, him)
	quit()


## The player where he is just seen.
func _near(main: Main, a: Arena, him: HereticSim) -> void:
	for k: int in 32:
		var to: Vector2 = him.pos + Vector2(Config.HAULER_SEES_PX - Config.TILE, 0).rotated(TAU * k / 32.0)
		if Movement.can_stand(a.data, to) and Combat.line_clear(a.data, Combat.body_point(him.pos), Combat.body_point(to)):
			main.player.teleport(to)
			main.camera.follow()
			return


## A step of a walk along where he went, as long as he is far enough off.
func _walk(main: Main, trail: PackedVector2Array, him: HereticSim) -> void:
	var left: float = Config.WALK_SPEED * Config.NET_TICK
	var at: Vector2 = main.player.sim_position
	while left > 0.0 and trail.size() > 1 and at.distance_to(him.pos) > KEEP:
		var step: float = minf(left, at.distance_to(trail[1]))
		at = at.move_toward(trail[1], step)
		left -= step
		if at.distance_to(trail[1]) < 0.01:
			trail.remove_at(1)
	main.player.teleport(at)
	main.camera.follow()


func _shovels() -> int:
	return Sfx._live.played.get(&"root_dug", 0) if Sfx._live != null else 0


func _shot(out: String, blind: bool, what: String, main: Main, him: HereticSim) -> void:
	print("FILM %s: he is %.0f px off" % [what, him.pos.distance_to(main.player.sim_position)])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/hauler_chase_%s.png" % [out, what])
