extends SceneTree
## Films another player hopping in the village's dance as this machine draws him (Main._step_dance_too), beside the local one. The other is an offline
## ally walked round by this script: a session's are drawn by the same lines (tests/test_net_life.gd has the session). For list.txt:
##   script|with.gd|--seed=8 --time=37200 --test-altar-tier=2 --village=near --test-dance=4 --test-ally=archer --test-no-spawns --test-no-creatures
## Pictures: OUT/with_<ticks since the turn began>_<own hop, px * 10>_<the other's>.png, over a beat and a half, then one at the ring's rest.
const AGES: PackedInt32Array = [300, 306, 312, 318, 324, 330, 336, 342, 348, 354]
const REST: int = 14


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var middle: Vector2 = main.world.data.altar_center_px()
	var ally: Player = main.allies[0]
	ally.teleport(Feast.point(middle, 0.9))
	var turn: int = maxi(ceili((main.day_clock.ticks - Feast.TURNS_FROM) / float(Feast.TURN_TICKS)), 0)
	var from: int = Feast.TURNS_FROM + turn * Feast.TURN_TICKS
	var shots: Dictionary[String, Image] = {}
	var ages: PackedInt32Array = AGES.duplicate()
	ages.append(Feast.round_ticks() + REST)
	for age: int in ages:
		while main.day_clock.ticks < from + age:
			if main.feast:
				ally.tick_controls(DanceAlong.steer(main.day_clock.ticks, ally.sim_position, middle), ally.sim_position, false, false, false, 1.0 / 60.0)
			await physics_frame
		if not blind:
			await RenderingServer.frame_post_draw
		var name: String = "with_%03d_%02d_%02d" % [main.day_clock.ticks - from, roundi(-main.player.character.rig.position.y * 10.0),
			roundi(-ally.character.rig.position.y * 10.0)]
		print("FILM ", name)
		if not blind:
			shots[name] = root.get_texture().get_image()
	for name: String in shots:
		shots[name].save_png("%s/%s.png" % [out, name])
	quit()
