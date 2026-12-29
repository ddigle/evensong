extends SceneTree
## Films a creature that lives in the light going after the local player who stroked it (VillageBeasts._follow): F beside it, then he walks off to the open
## side, it goes after him, and home; each that lives there in turn, but one without room to walk off straight. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=40000 --test-collection=5 --test-no-spawns --test-no-creatures
## Pictures: OUT/follow_<day or dusk ..>_<creature>_<stroked | off | after | home>.png
const WALKS_PX: float = 3.5 * Config.TILE


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	for i: int in 90:
		await physics_frame
	for b: VillageBeasts.Beast in main.beasts.beasts:
		var tries: int = 0
		while (b.sim.walking or b.shown < 1.0 or not b.run.is_empty()) and tries < 1800:
			await physics_frame
			tries += 1
		var d: WorldData = main.world.data
		var way: Vector2 = Vector2.ZERO
		for i: int in 16:
			var to: Vector2 = Vector2.from_angle(i * PI / 8.0)
			if i % 2 == 0 and way == Vector2.ZERO and VillageBeasts._is_leg(d, b.sim.pos, b.sim.pos + to * (WALKS_PX + 0.5 * Config.TILE)) \
					and SafeZone.for_world(d).is_in_safe_zone(b.sim.pos + to * (WALKS_PX + 0.5 * Config.TILE)):
				way = to
		if way == Vector2.ZERO:
			print("FILM no open side beside the %s" % b.kind)
			continue
		main.player.teleport(b.sim.pos + way * 16.0)
		main.camera.follow()
		main.player.local_input = false
		main.player.aim_sector = Aim.sector(-way)
		for i: int in 20:
			await physics_frame
		if not main.pick_up() or b.stroked == 0:
			print("FILM F does not stroke the %s" % b.kind)
			continue
		await _shot(main, b, "stroked", 30, blind, out)
		main.player.local_input = true
		var from: Vector2 = main.player.sim_position
		var keys: Array[StringName] = []
		if absf(way.x) > 0.3:
			keys.append(&"move_right" if way.x > 0.0 else &"move_left")
		if absf(way.y) > 0.3:
			keys.append(&"move_down" if way.y > 0.0 else &"move_up")
		for k: StringName in keys:
			Input.action_press(k)
		await _shot(main, b, "off", 50, blind, out)
		var ticks: int = 0
		while main.player.sim_position.distance_to(from) < WALKS_PX and ticks < 300:
			await physics_frame
			ticks += 1
		for k: StringName in keys:
			Input.action_release(k)
		await _shot(main, b, "after", 40, blind, out)
		while b.follows > 0 or not b.run.is_empty():
			await physics_frame
		await _shot(main, b, "home", 10, blind, out)
	quit()


func _shot(main: Main, b: VillageBeasts.Beast, what: String, wait: int, blind: bool, out: String) -> void:
	for i: int in wait:
		await physics_frame
	var name: String = "follow_%s_%s_%s" % [DayClock.PHASE_NAMES[main.day_clock.phase()], b.kind, what]
	print("FILM %s: %.0f px from him, walking=%s led=%s" % [name, b.sim.pos.distance_to(main.player.sim_position), b.sim.walking, b.led])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
