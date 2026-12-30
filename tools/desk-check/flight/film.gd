extends SceneTree
## Eight of each thing that flies, hung in the air round the player, a way over the ground apart by an eighth of a turn: does each lie along the line from
## him to it? For list.txt. Pictures: OUT/flight_<arrow | pierce | light | bolt | spit>.png; stdout: how many hang there.
const FAR: float = 56.0
const WHAT: Array[String] = ["arrow", "pierce", "light", "bolt", "spit"]

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	while _main.current_world() == null or _main.current_world().data == null:
		await physics_frame
	_main.player.teleport(_open(_main.current_world().data, _main.player.sim_position))
	await _wait(500)  # the first words on screen are gone
	var a: Arena = _main.arena_here()
	for what: String in WHAT:
		for i: int in 8:
			_hang(a, what, Vector2.from_angle(TAU * i / 8.0))
		await _wait(20)
		print("FLIGHT %s: %d" % [what, a.shots.size() + a.bolts.size() + a.spits.size()])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/flight_%s.png" % [OS.get_environment("OUT"), what])
		a.shots.clear()
		a.bolts.clear()
		a.spits.clear()
		await _wait(10)
	quit()


## The nearest place to `from` with nothing in the way as far as they hang.
func _open(data: WorldData, from: Vector2) -> Vector2:
	var best: Vector2 = from
	var near: float = INF
	for y: int in data.size.y:
		for x: int in data.size.x:
			var at: Vector2 = Vector2(x + 0.5, y + 1) * Config.TILE
			if at.distance_to(from) >= near or not Movement.can_stand(data, at):
				continue
			var free: bool = true
			for i: int in 8:
				var end: Vector2 = at + Vector2.from_angle(TAU * i / 8.0) * (FAR + Config.TILE)
				free = free and Movement.can_stand(data, end) and Combat.line_clear(data, Combat.body_point(at), Combat.body_point(end))
			if free:
				best = at
				near = at.distance_to(from)
	return best


func _hang(a: Arena, what: String, way: Vector2) -> void:
	var from: Vector2 = Combat.body_point(_main.player.sim_position)
	if what in ["bolt", "spit"]:
		var b: BossFight.Bolt = BossFight.Bolt.new()
		b.id = a.next_id
		b.origin = from
		b.pos = from + way * FAR
		b.dir = way
		b.left = 1000
		b.born = a.now
		(a.bolts if what == "bolt" else a.spits).append(b)
	else:
		var s: Arena.Shot = Arena.Shot.new()
		s.id = a.next_id
		s.kind = Combat.Kind.BOLT if what == "light" else Combat.Kind.ARROW
		s.pierce = what == "pierce"
		s.origin = from
		s.pos = from + way * FAR
		s.dir = way
		s.left = 1000
		s.born = a.now
		a.shots.append(s)
	a.next_id += 1


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
