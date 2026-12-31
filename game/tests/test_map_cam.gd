extends "res://tests/base_test.gd"
## R112: a new-map world (--map=new) through its own cameras (MapCam.LAND, CAVE): where the mouse on somebody's head aims, that a dungeon's rock is
## found where it is seen and its torches burn where they hang. How it looks is for a window; the old maps: test_view3d, test_view3d_depth.

const AROUND: Array[Vector2] = [Vector2(40, 4), Vector2(-34, -20), Vector2(6, -44), Vector2(-28, 26)]


func run() -> Array[String]:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--look=old", "--test-no-spawns"]))
	add_node(main)
	await await_frames(2)
	main.camera.lead_on = false
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	if check(View3D.live == view and MapCam.now == MapCam.LAND, "the village has the land's camera"):
		await _check_heads(main, view, "in the open")
		_check_bare_ground(main, view, "in the open")
		_check_banks(main, view)
		main.travel(Config.MAP_DUNGEON)
		await await_frames(3)
		check(MapCam.now == MapCam.CAVE and view.cave != null and main.current_world().data.size == Config.WIDE_DUNGEON_SIZE, "its dungeon the cave's")
		await _check_heads(main, view, "below")
		_check_bare_ground(main, view, "below")
		_check_rock(main, view)
		main.travel(Config.MAP_SURFACE)
		await await_frames(3)
		var there: int = DeepLook._there
		DeepLook._there = 0  # without its art: the old dungeons' picture (Cave3D) in the new size
		main.travel(Config.MAP_DUNGEON)
		await await_frames(3)
		check(view.cave != null and view.delve == null, "and without its art the old picture")
		await _check_heads(main, view, "below, the old picture")
		_check_rock(main, view)
		_check_torches(main, view)
		DeepLook._there = there
	main.get_parent().remove_child(main)
	main.free()
	check(MapCam.now == MapCam.OLD, "closed: the old one")
	Village.new_kind = Village.Kind.NONE
	return failures


## The mouse on a figure, from its feet to its head, aims at it, as in the flat game: where the look meets the ground behind it lies twice as far off,
## and the shot would go over it. Past its head or beside it the ground is meant; the player himself is never in the way.
func _check_heads(main: Main, view: View3D, where: String) -> void:
	var feet: Vector2 = main.player.position + (Vector2(0, 40) if main.current_map == Config.MAP_DUNGEON else Vector2(-90, 60))
	var arena: Arena = main.arenas[main.current_map]
	arena.heretics.clear()  # of an earlier visit
	await await_frames(2)
	for off: Vector2 in AROUND:
		arena.spawn_heretic(feet + off)
	await await_frames(4)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.player.position = feet
	main.player.sim_position = feet
	main.player.tick_from = feet
	main.camera.follow()
	view._off = Vector2.INF
	view._follow(1.0)
	var worst: float = 0.0
	var missed: int = 0
	var astray: int = 0
	for h: HereticSim in arena.heretics:
		for up: float in [3.0, 12.0, 19.0, 26.0] as Array[float]:
			var on: Vector2 = view.cam.unproject_position(view.ground.at(h.pos, up / MapCam.now.rise) + view.position)
			var at: Vector2 = view.meant_at(on)
			worst = maxf(worst, at.distance_to(h.pos - Vector2(0.0, up)))
			missed += 0 if _hits(feet, at, h.pos) else 1
			astray += 0 if _hits(feet, view.ground_under(on), h.pos) else 1
		var past: Vector2 = view.cam.unproject_position(view.ground.at(h.pos, 34.0) + view.position)
		if h.pos.y < feet.y - 40.0:  # nobody stands behind that one
			check(view.meant_at(past) == view.ground_under(past), "%s: over his head the ground is meant" % where)
	check(arena.heretics.size() == AROUND.size() and worst < 1.5 and missed == 0, "%s: a mouse anywhere on a heretic aims at him (%.2f px off, %d miss; by the ground alone %d)" % [
		where, worst, missed, astray])
	check(astray > 0, "%s: which the ground alone does not give" % where)
	# two in a row, one right behind the other, in either order of the list: the front one is meant
	var two: Array[Cards3D.Card] = []
	for c: Cards3D.Card in view.cards._alive:
		if c.node is Heretic and two.size() < 2:
			two.append(c)
	for turn: int in 2:
		two[turn].at = feet + Vector2(50.0, 10.0)
		two[1 - turn].at = feet + Vector2(50.0, -5.0)
		var head: Vector2 = view.cam.unproject_position(view.ground.at(feet + Vector2(50.0, 10.0), 22.0) + view.position)
		check(view.meant_at(head).distance_to(feet + Vector2(50.0, -12.0)) < 1.5, "%s: of two the one in front (%s)" % [where, view.meant_at(head) - feet])
	var own: Vector2 = view.cam.unproject_position(view.ground.at(feet, 14.0) + view.position)
	check(view.meant_at(own) == view.ground_under(own), "%s: not the one who aims" % where)
	main.process_mode = Node.PROCESS_MODE_INHERIT


static func _hits(from: Vector2, mouse: Vector2, feet: Vector2) -> bool:
	return Combat.points_at(from, Combat.aim_vector(Combat.aim_code(mouse - Combat.aim_origin(from))), 200.0, feet, Config.BODY_HIT_RADIUS_PX, Config.BODY_HIT_HEIGHT_PX)


## By how many degrees, from where it begins, a shot from `start` along `way` is seen to pass beside the mouse: over a bank its picture is no straight line.
static func beside(view: View3D, start: Vector2, way: Vector2, mouse: Vector2) -> float:
	var at: PackedVector2Array = PackedVector2Array()
	for i: int in 65:
		at.append(view.cam.unproject_position(view.ground.at(start + way * i * 4.0, Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise) + view.position))
	var near: float = INF
	for i: int in 64:
		near = minf(near, Geometry2D.get_closest_point_to_segment(mouse, at[i], at[i + 1]).distance_to(mouse))
	return rad_to_deg(atan(near / mouse.distance_to(at[0])))


## The same where a bank rises before him and one falls away behind him, as by the river (the village's own art has such; without it the land is flat).
func _check_banks(main: Main, view: View3D) -> void:
	var hm: PackedFloat32Array = PackedFloat32Array()
	for j: int in 81:
		for i: int in 81:
			hm.append(14.0 * smoothstep(46.0, 50.0, i) + 10.0 * (1.0 - smoothstep(28.0, 34.0, j)) - 8.0 * smoothstep(46.0, 49.0, j))
	var hill: Ground3D = Ground3D.new()
	hill.set_heights(hm, 81, 81, 4.0, Vector2(320, 320), main.player.sim_position - Vector2(160, 160))
	var was: Ground3D = view.ground
	view.ground = hill
	_check_bare_ground(main, view, "among banks")
	view.ground = was
	view._off = Vector2.INF
	view._follow(1.0)


## An arrow, and the staff's light, at bare ground is seen to go through the mouse, near as far. (A swing takes the ground itself, as every tile and every point does.)
func _check_bare_ground(main: Main, view: View3D, where: String) -> void:
	main.process_mode = Node.PROCESS_MODE_DISABLED
	view._off = Vector2.INF
	view._follow(1.0)
	var p: Player = main.player
	var feet: Vector2 = p.sim_position
	var bag: Array[ItemStack] = p.inventory.slots.duplicate()
	var hand: int = p.inventory.selected
	p.inventory.slots[0] = ItemStack.new(&"bow", 1, 0)
	p.inventory.slots[1] = ItemStack.new(&"sword", 1, 0)
	p.inventory.slots[2] = ItemStack.new(&"holy_light", 1, 0)
	var job: String = p.character.class_id
	var lift: float = Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise
	var from: Vector2 = view.cam.unproject_position(view.ground.at(Combat.body_point(feet), lift) + view.position)
	var said: PackedStringArray = []
	var worst: float = 0.0
	var tries: int = 0
	for far: float in [24.0, 32.0, 48.0, 80.0, 160.0]:
		var off: float = 0.0
		for i: int in 72:
			var at: Vector2 = feet + Vector2.from_angle(TAU * i / 72.0) * far
			var mouse: Vector2 = view.cam.unproject_position(view.ground.at(at) + view.position)
			_put_mouse(view, mouse)
			var meant: Vector2 = p.mouse_world()
			if meant.distance_to(at) > 1.0 or view.past == Vector2.ZERO or mouse.distance_to(from) < 12.0 * view.get_viewport().get_visible_rect().size.y / MapCam.now.view_of(Vector2.ONE).y:
				continue  # rock, a bank or somebody before it; or on himself, where a px is many degrees
			p.inventory.selected = 0
			var way: Vector2 = Combat.aim_vector(p.make_frame(Vector2i.ZERO, meant, true, false, false).aim)
			off = maxf(off, beside(view, Combat.body_point(feet), way, mouse))
			tries += 1
			var shoots: int = p.make_frame(Vector2i.ZERO, meant, true, false, false).aim
			p.inventory.selected = 2
			check(p.make_frame(Vector2i.ZERO, meant, true, false, false).aim == shoots, "%s: the staff's light flies as an arrow does" % where)
			p.inventory.selected = 1
			check(p.make_frame(Vector2i.ZERO, meant, true, false, false).aim == Combat.aim_code(at - Combat.aim_origin(feet)) or meant != at, "%s: a swing at the ground itself" % where)
			p.character.class_id = "archer"
			check(p.make_frame(Vector2i.ZERO, meant, false, false, false, false, false, true).aim == shoots, "%s: the piercing arrow too, whatever is in the hand" % where)
			p.character.class_id = job
			p.clear_input_buffer()
		said.append("%.0f px: %.1f" % [far, off])
		worst = maxf(worst, off)
	_put_mouse(view, Vector2.ZERO)
	p._aim_past = Vector2.ZERO
	p.inventory.slots = bag
	p.inventory.selected = hand
	check(tries > 200 and worst < 1.5, "%s: a shot at bare ground goes through the mouse (%d tries, degrees off at most, %s)" % [where, tries, ", ".join(said)])
	main.process_mode = Node.PROCESS_MODE_INHERIT


## The window's own mouse (without a window the engine's is what the last event said).
static func _put_mouse(view: View3D, on: Vector2) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = view.get_viewport().get_screen_transform() * on
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## The px of every face and every top the camera sees is what the mouse over it takes.
func _check_rock(main: Main, view: View3D) -> void:
	var missed: PackedStringArray = []
	var seen: int = 0
	var here: Vector2i = Vector2i(main.player.position / Config.TILE)
	var window: Rect2 = view.get_viewport().get_visible_rect()
	for y: int in range(-16, 7):
		for x: int in range(-14, 15):
			var p: Vector2 = Vector2((here + Vector2i(x, y)) * Config.TILE) + Vector2(8.0, 9.5)
			var at: Vector3 = view.cave.surface(p)[0]
			var on: Vector2 = view.cam.unproject_position(at)
			if at.y <= 0.0 or not window.has_point(on):
				continue
			seen += 1
			var found: Vector2 = view.ground_under(on)
			if view.delve != null and found.y > p.y + Config.TILE and view.delve.surface(found)[0].y > 0.0:
				continue  # hidden: its rock is not everywhere as high, a higher wall stands before it
			if found.distance_to(p) > 2.0:
				missed.append("%s->%s" % [p, found])
	check(seen > 40 and missed.size() * 20 < seen, "the rock is where the mouse finds it (%d of %d not: %s)" % [missed.size(), seen, ", ".join(missed.slice(0, 5))])


## A torch's flame is drawn by its card, before its solid: on the wall it hangs on, not on the ground behind that wall.
func _check_torches(main: Main, view: View3D) -> void:
	var n: int = 0
	for c: Cards3D.Card in view.cards._alive:
		if c.on_wall and c.body != null and c.cell >= 0 and c.of.texture == FixtureView.FABLE_WALL_TORCH:
			n += 1
			var foot: Vector3 = view.cards._foot(c, c.node.position)
			check(absf(foot.z - c.body.position.z) < 0.1 and absf(foot.x - c.body.position.x) < 1.0, "a flame on its torch (%s, %s)" % [foot, c.body.position])
			check(c.body.scale == MapCam.now.model() and c.body.scale.y < 0.8, "which is no longer stretched")
	check(n > 0, "%d torches" % n)
	check(main.current_world().data.map_id == Config.MAP_DUNGEON, "in the dungeon")
