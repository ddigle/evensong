extends SceneTree
## Films the local player dancing with the village (DanceAlong). For list.txt:
##   script|film.gd|--seed=8 --time=37200 --test-altar-tier=2 --village=near --test-dance --test-no-spawns --test-no-creatures
## What it finds goes to OUT/film_dance_<how high he may, px>.txt too (the runner's own log is one for all the lines of this script).
## Pictures: OUT/dance_<ticks since the turn began>_<his hop, px * 10>_<how high he may, px>.png: a beat and a half of hops in the first whole turn, then its rest (the second light).
const HOPS: PackedInt32Array = [300, 306, 312, 318, 324, 330, 336, 342, 348, 354]
const REST: PackedInt32Array = [4, 14, 26, 40, 60]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.day_clock.ticks < Feast.TURNS_FROM:
		await physics_frame
	var turn: int = ceili((main.day_clock.ticks - Feast.TURNS_FROM) / float(Feast.TURN_TICKS))
	var from: int = Feast.TURNS_FROM + turn * Feast.TURN_TICKS
	var ages: PackedInt32Array = HOPS.duplicate()
	for t: int in REST:
		ages.append(Feast.round_ticks() + t)
	var log_to: FileAccess = null if blind else FileAccess.open("%s/film_dance_%d.txt" % [out, roundi(main.along.high.x)], FileAccess.WRITE)
	var shots: Dictionary[String, Image] = {}
	for age: int in ages:
		while main.day_clock.ticks < from + age:
			await physics_frame
		if not blind:
			await RenderingServer.frame_post_draw
		var name: String = "dance_%03d_%02d_%d" % [main.day_clock.ticks - from, roundi(main.along.hop * 10.0), roundi(main.along.high.x)]
		var line: String = "FILM %s rounds=%d" % [name, main.along.rounds]
		print(line)
		if not blind:
			log_to.store_line(line)
			log_to.flush()
			shots[name] = root.get_texture().get_image()
	for name: String in shots:
		shots[name].save_png("%s/%s.png" % [out, name])
	quit()
