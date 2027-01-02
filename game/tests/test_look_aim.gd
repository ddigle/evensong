extends "res://tests/base_test.gd"
## ● R124: a whole game with --look=ma (test_look_ma has its camera, test_turned the ways): what the hands mean is where the picture shows it, on the surface
## and in a dungeon. The mouse on a figure hits it, on bare ground the shot goes that way, on rock and on a wall it takes that stone; the keys walk up,
## down and aside in the picture, the stick shoots its own way there; and what a session's host reckons to be in sight is all that the picture shows.

const C := preload("res://tests/test_combat.gd")
const M := preload("res://tests/test_map_cam.gd")
const WINDOWS: Array[Vector2] = [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1440), Vector2(2880, 1920), Vector2(3440, 1440)]


func run() -> Array[String]:
	var was: Vector2i = tree.root.size
	tree.root.size = Config.WINDOW_SIZE  # as wide as a player's: a square one shows ground nobody sees
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--look=ma", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	check(MapCam.now == MapCam.MA, "no picture yet: the hands go by it already")
	main.camera.lead_on = false
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	if check(View3D.live == view and MapCam.now == MapCam.MA and Combat.lifted(1.0).is_equal_approx(Vector2(-1, -1).normalized()), "setup: turned, up is the map's north-west"):
		await _check_all(main, view, "above")
		_check_walls(main, view)
		_check_by_wall()
		await _check_keys(main, view)
		_check_sight()
		await _check_small_shrine(main, view)
		main.travel(Config.MAP_DUNGEON)
		await await_frames(3)
		await _check_all(main, view, "below")
		var there: int = DeepLook._there
		main.travel(Config.MAP_SURFACE)
		await await_frames(3)
		DeepLook._there = 0  # without its art: the old dungeons' picture (Cave3D) in the new size
		main.travel(Config.MAP_DUNGEON)
		await await_frames(3)
		check(view.cave != null and view.delve == null and MapCam.now == MapCam.MA, "setup: without its art the old picture")
		await _check_all(main, view, "below, the old picture")
		DeepLook._there = there
	main.get_parent().remove_child(main)
	main.free()
	check(MapCam.now == MapCam.OLD, "closed: the old camera")
	Combat.look_from(null)
	MapCam.asked = false
	Village.new_kind = Village.Kind.NONE
	tree.root.size = was
	return failures


func _check_all(main: Main, view: View3D, where: String) -> void:
	main.player.inventory.slots[0] = ItemStack.new(&"bow", 1, 0)
	main.player.inventory.selected = 0
	await _check_heads(main, view, where)
	_check_ground(main, view, where)
	_check_stick(main, view, where)
	if view.cave != null:
		_stand_by_rock(main)
		await await_frames(3)
		view._off = Vector2.INF
		view._follow(1.0)
		_check_rock(main, view, where)


static func _on(view: View3D, at: Vector2, up: float = 0.0) -> Vector2:
	return view.cam.unproject_position(view.ground.at(at, up / MapCam.now.rise) + view.position)


## Every part of a figure's picture, wherever he stands round the player.
func _check_heads(main: Main, view: View3D, where: String) -> void:
	var feet: Vector2 = main.player.sim_position
	var arena: Arena = main.arenas[main.current_map]
	var none: Array[Player] = []
	arena.heretics.clear()
	await await_frames(2)
	for i: int in 16:
		var at: Vector2 = (feet + Vector2.from_angle(TAU * i / 16.0) * (44.0 if i % 2 == 0 else 70.0)).round()
		var beside: Vector2 = feet.direction_to(at).orthogonal() * 9.0
		if Movement.can_stand(arena.data, at) and [-1.0, 0.0, 1.0].all(func(k: float) -> bool: return Combat.line_clear(arena.data, Combat.body_point(feet) + beside * k, Combat.body_point(at) + beside * k)):
			arena.spawn_heretic(at)
	await await_frames(4)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	view._off = Vector2.INF
	view._follow(1.0)
	var right: Vector2 = MapCam.now.on_map(Vector2.RIGHT)
	var cards: Array[Cards3D.Card] = view.cards._alive.duplicate()
	var all: Array[Cards3D.Card] = cards.filter(func(c: Cards3D.Card) -> bool: return c.node is Heretic)
	var tries: int = 0
	var worst: float = 0.0
	var missed: PackedStringArray = []
	var behind: PackedStringArray = []
	var there: Array[HereticSim] = arena.heretics.duplicate()
	for h: HereticSim in there:
		var at: Vector2 = h.pos
		view.cards._alive.assign(all.filter(func(c: Cards3D.Card) -> bool: return c.at.distance_to(at) < 2.0))  # who stands before whom: test_turned
		for aside: float in [-4.0, 0.0, 4.0]:
			for up: float in [3.0, 14.0, 25.0]:
				var foot: Vector3 = view.ground.at(h.pos)
				var on: Vector2 = view.cam.unproject_position(foot + view.position + (MapCam.now.turned(Vector3.RIGHT) * aside + Vector3.UP * up / MapCam.now.rise) * Ground3D.PX)
				M._put_mouse(view, on)
				var meant: Vector2 = main.player.mouse_world()
				tries += 1
				worst = maxf(worst, meant.distance_to(h.pos + right * aside + Combat.lifted(up)))
				arena.heretics.assign([h])
				h.hp = Config.HERETIC_HP
				h.pos = at
				if Skills.on_ground(main.player, Skills.HOLY_BURST, meant).distance_to(at) > 1.0:
					behind.append("%s (%.0f, %.0f)" % [at - feet, aside, up])
				arena.shots.clear()
				arena.player_attack(main.player, &"bow", main.player.make_frame(Vector2i.ZERO, meant, true, false, false).aim)
				for t: int in 120:
					if arena.shots.is_empty():
						break
					h.pos = at  # he walks
					arena.step(none)
				if h.hp == Config.HERETIC_HP:
					missed.append("%s (%.0f, %.0f)" % [h.pos - feet, aside, up])
				h.pos = at
	view.cards._alive.assign(cards)
	arena.heretics.clear()
	arena.shots.clear()
	check(tries > 40 and worst < 1.5 and missed.is_empty(), "%s: a shot at any part of a figure's picture hits him (%d tries, %.2f px off, missed %s)" % [where, tries, worst, ", ".join(missed.slice(0, 5))])
	check(behind.is_empty(), "%s: and what works on the ground is meant for his feet (not %s)" % [where, ", ".join(behind.slice(0, 5))])
	main.process_mode = Node.PROCESS_MODE_INHERIT


## The mouse on the middle of a small shrine's picture, which is wider than its tile: from wherever he shoots it is struck (Arena.shrine_beside).
func _check_small_shrine(main: Main, view: View3D) -> void:
	var arena: Arena = main.arenas[main.current_map]
	var was: Vector2 = main.player.sim_position
	if not check(arena.spreading() and not arena.spread.standing_shrines().is_empty(), "setup: a small shrine stands"):
		return
	var s: CorruptionSpread.Source = arena.spread.sources[arena.spread.standing_shrines()[0]]
	var mid: Vector2 = s.centre_px()
	var tries: int = 0
	var missed: PackedStringArray = []
	arena.heretics.clear()
	for w: int in 8:
		for far: float in [48.0, 88.0, 148.0]:
			var at: Vector2 = mid + Vector2.from_angle(TAU * w / 8.0) * far
			if not Movement.can_stand(arena.data, at) or not Combat.line_clear(arena.data, Combat.body_point(at), mid, s.rect):
				continue
			main.player.teleport(at)
			await await_frames(3)
			view._off = Vector2.INF
			view._follow(1.0)
			var node: Node2D = main.current_world().fixtures.nodes.get(s.rect.position, null)
			if not check(node != null and view.cards._of.has(node), "setup: and is in the picture"):
				return
			var body: MeshInstance3D = view.cards._of[node].body
			var solid: TriangleMesh = body.mesh.generate_triangle_mesh()
			var there: Transform3D = body.global_transform.affine_inverse()
			var box: AABB = body.get_aabb()
			var on: Rect2 = Rect2(view.cam.unproject_position(body.global_transform * box.get_center()), Vector2.ZERO)
			for i: int in 8:
				on = on.expand(view.cam.unproject_position(body.global_transform * box.get_endpoint(i)))
			for i: int in 12 * 12:
				var spot: Vector2 = on.position + on.size * (Vector2(i % 12, i / 12) + Vector2(0.5, 0.5)) / 12.0
				var met: Dictionary = solid.intersect_ray(there * view.cam.project_ray_origin(spot), (there.basis * view.cam.project_ray_normal(spot)).normalized())
				var up: Vector3 = met.get("position", Vector3.ZERO)
				if met.is_empty() or up.y < box.end.y / 3.0 or not view.get_viewport().get_visible_rect().has_point(spot):
					continue  # beside it, or on its foot
				M._put_mouse(view, spot)
				tries += 1
				s.hp = Config.ASH_SHRINE_HP
				arena.shots.clear()
				arena.player_attack(main.player, &"bow", main.player.make_frame(Vector2i.ZERO, main.player.mouse_world(), true, false, false).aim)
				for shot: Arena.Shot in arena.shots:
					for t: int in 120:
						arena._step_shot(shot, [] as Array[Player])
				if s.hp == Config.ASH_SHRINE_HP:
					missed.append("%s of %s from %s" % [spot - on.position, on.size, at - mid])
	s.hp = Config.ASH_SHRINE_HP
	arena.shots.clear()
	main.player.teleport(was)
	await await_frames(3)
	check(tries > 300 and missed.size() * 50 <= tries, "a shot at any part of a small shrine's picture over its foot strikes it (%d tries, %d missed: %s)" % [tries, missed.size(), ", ".join(missed.slice(0, 5))])


## Bare ground: the way of the shot, as it is drawn, against the way to the mouse from where it begins.
func _check_ground(main: Main, view: View3D, where: String) -> void:
	var feet: Vector2 = main.player.sim_position
	var lift: float = Config.SHOT_DRAW_LIFT_PX
	var start: Vector2 = Combat.body_point(feet)
	var said: PackedStringArray = []
	var worst: float = 0.0
	var tries: int = 0
	for far: float in [24.0, 32.0, 48.0, 64.0, 112.0, 160.0]:
		var off: float = 0.0
		for i: int in 72:
			var at: Vector2 = feet + Vector2.from_angle(TAU * i / 72.0) * far
			var mouse: Vector2 = _on(view, at)
			M._put_mouse(view, mouse)
			var meant: Vector2 = main.player.mouse_world()
			var from: Vector2 = _on(view, start, lift)
			if meant.distance_to(at) > 1.0 or view.past == Vector2.ZERO or mouse.distance_to(from) < 12.0 * view.get_viewport().get_visible_rect().size.y / MapCam.now.view_of(Vector2.ONE).y:
				continue  # rock or a wall before it; or on himself, where a px is many degrees
			tries += 1
			off = maxf(off, M.beside(view, start, Combat.aim_vector(main.player.make_frame(Vector2i.ZERO, meant, true, false, false).aim), mouse))
		said.append("%.0f px: %.1f" % [far, off])
		worst = maxf(worst, off)
	M._put_mouse(view, Vector2.ZERO)
	main.player._aim_past = Vector2.ZERO
	check(tries > 120 and worst < 1.5, "%s: a shot at bare ground goes where the mouse is (%d tries, degrees off at most, %s)" % [where, tries, ", ".join(said)])


## Rock two tiles to his west, so its east side is in the picture.
static func _stand_by_rock(main: Main) -> void:
	var d: WorldData = main.current_world().data
	var near: Vector2i = Aim.cell_of(main.player.position)
	var best: Vector2i = Walls.NO_CELL
	for y: int in range(3, d.size.y - 3):
		for x: int in range(3, d.size.x - 4):
			var c: Vector2i = Vector2i(x, y)
			if (best == Walls.NO_CELL or c.distance_squared_to(near) < best.distance_squared_to(near)) and range(15).all(func(i: int) -> bool:
					var t: Vector2i = c + Vector2i(i % 3 - 2, i / 3 - 2)
					return Cave3D.rock(d, t) if i % 3 == 0 else Arena.terrain_can_stand(d, Arena.spawn_feet(t))):
				best = c
	if best != Walls.NO_CELL:
		main.player.teleport(Arena.spawn_feet(best))


## A dungeon's rock: its tops, its faces and the sides that the old camera never saw.
func _check_rock(main: Main, view: View3D, where: String) -> void:
	var d: WorldData = main.current_world().data
	var here: Vector2i = Aim.cell_of(main.player.position)
	var window: Rect2 = view.get_viewport().get_visible_rect()
	var missed: PackedStringArray = []
	var seen: Array[int] = [0, 0]
	for y: int in range(-14, 15):
		for x: int in range(-14, 15):
			var c: Vector2i = here + Vector2i(x, y)
			if not d.in_bounds(c) or not Cave3D.rock(d, c):
				continue
			var spots: Array[Vector3] = [view.cave.surface(Vector2(c * Config.TILE) + Vector2(8.0, 9.5))[0]]
			if d.in_bounds(c + Vector2i.RIGHT) and not Walls.is_wall(d, c + Vector2i.RIGHT) and not Walls.is_wall(d, c + Vector2i(1, -1)):
				spots.append(Vector3(spots[0].x + (8.0 - 0.02) * Ground3D.PX, spots[0].y * 0.5, spots[0].z))  # halfway up its east side
			for k: int in spots.size():
				var on: Vector2 = view.cam.unproject_position(spots[k] + view.position)
				if not window.has_point(on):
					continue
				var from: Vector3 = view._eye(on)
				var dir: Vector3 = view.cam.project_ray_normal(on)
				if _behind_rock(view, spots[k], -dir) if view.delve != null else not view.cave.clear(from + dir * ((from.y - view.cave.up * Ground3D.PX) / -dir.y), spots[k] + Vector3(0.1, 0.1, 0.1)):
					continue  # it cannot be seen from there
				seen[k] += 1
				if Aim.cell_of(view.ground_under(on)) != c:
					missed.append("%s %s->%s" % ["side" if k == 1 else "top", c, Aim.cell_of(view.ground_under(on))])
	check(seen[0] > 30 and seen[1] > 5 and missed.size() * 20 < seen[0], "%s: the rock the mouse is on is meant (%s seen, %d not: %s)" % [where, seen, missed.size(), ", ".join(missed.slice(0, 6))])


## Whether rock of a wide dungeon, every tile of which has its own height, stands before `spot` for who looks along -`back` (units): the way back to the eye.
func _behind_rock(view: View3D, spot: Vector3, back: Vector3) -> bool:
	var p: Vector3 = spot + back * 0.1  # off its own stone, which slopes
	while p.y < DeepPlan.FIRST + (DeepPlan.MOST + DeepPlan.MORE) * DeepPlan.COURSE:
		var c: Vector2i = Vector2i(floori(p.x), floori(p.z))
		if view.delve.plan.rock(c.x, c.y) and p.y < view.delve.high_at(Vector2(p.x, p.z)):
			return true
		p += back * 0.02
	return false


## Built walls on open ground: the top and the east side take the wall's tile, the south side its face, the ground behind it itself.
func _check_walls(main: Main, view: View3D) -> void:
	var d: WorldData = main.world.data
	var at: Vector2i = Aim.cell_of(main.player.position)
	var c: Vector2i = Walls.NO_CELL
	for off: int in 400:
		var t: Vector2i = at + Vector2i(off % 20 - 10, off / 20 - 10)
		if range(25).all(func(i: int) -> bool: return Arena.terrain_can_stand(d, Arena.spawn_feet(t + Vector2i(i % 5 - 2, i / 5 - 2)))):
			c = t
			break
	if not check(c != Walls.NO_CELL, "setup: an open place near him"):
		return
	for row: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT] as Array[Vector2i]:
		d.layers[WorldData.Layer.WALL][(c.y + row.y) * d.size.x + c.x + row.x] = Walls.KIND_STONE
		main.world.builds.update_cell(c + row)
	view._follow(1.0)
	var east: Vector2i = c + Vector2i.RIGHT
	for wall: Vector2i in [c, east]:
		var foot: Rect2 = Walls3D.foot_of(d, wall)
		var low: float = Walls3D.stands(view.ground, foot).y
		var top: float = low + Walls3D.HEIGHT * Ground3D.PX
		for part: float in [0.1, 0.5, 0.9]:
			var x: float = foot.position.x + foot.size.x * part
			var y: float = foot.position.y + foot.size.y * part
			_picks(view, Vector3(x * Ground3D.PX, top, y / Ground3D.A * Ground3D.PX), wall, "the top of %s" % (wall - c))
			_picks(view, Vector3(x * Ground3D.PX, lerpf(low, top, part), foot.end.y / Ground3D.A * Ground3D.PX), wall + Vector2i.DOWN, "the south side of %s" % (wall - c))
			if wall == east:
				_picks(view, Vector3(foot.end.x * Ground3D.PX, lerpf(low, top, part), y / Ground3D.A * Ground3D.PX), wall, "its east side")
	var before: Vector2 = Vector2(east * Config.TILE) + Vector2(40.0, 40.0)
	check(view.ground_under(_on(view, before)).distance_to(before) < 1.0, "the ground before them is the ground")
	var behind: Vector2 = Vector2(c * Config.TILE) + Vector2(-40.0, -40.0)
	check(view.ground_under(_on(view, behind)).distance_to(behind) < 1.0, "and far enough behind")
	for row: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT] as Array[Vector2i]:
		d.layers[WorldData.Layer.WALL][(c.y + row.y) * d.size.x + c.x + row.x] = 0
		main.world.builds.update_cell(c + row)


func _picks(view: View3D, stone: Vector3, tile: Vector2i, what: String) -> void:
	var got: Vector2 = view.ground_under(view.cam.unproject_position(stone + view.position))
	check_eq(Aim.feet_cell(got), tile, "%s: that stone (%s)" % [what, got])


## test_combat's _check_shot_by_wall with the ground turned: flush on a wall, whichever side it is on, a shot at any height of a foe along it hits him, as far
## as the two see each other.
func _check_by_wall() -> void:
	var none: Array[Player] = []
	var missed: PackedStringArray = []
	var tries: int = 0
	for side: int in 4:  # north, east, south, west of him
		var d: WorldData = C.open_world(Vector2i(40, 40))
		for i: int in range(6, 34):
			var c: Vector2i = [Vector2i(i, 18), Vector2i(21, i), Vector2i(i, 20), Vector2i(19, i)][side]
			C.wall(d, c)
		var spot: Vector2 = Vector2(20.5 * Config.TILE, 20.0 * Config.TILE - (0.0 if side != 0 else -Config.FEET_HEIGHT))
		while side % 2 == 1 and Movement.can_stand(d, spot + Vector2(1.0 if side == 1 else -1.0, 0.0)):
			spot.x += 1.0 if side == 1 else -1.0
		var a: Arena = Arena.new()
		a.setup(d, 1)
		a.spawning = false
		var p: Player = Player.new()
		p.setup(d, "archer", spot)
		check(Movement.can_stand(d, spot), "setup: he stands flush on wall %d" % side)
		for dist: float in [-120.0, -60.0, 60.0, 90.0, 120.0]:
			for lift: float in [2.0, 6.0, 10.0, 14.0, 20.0, 26.0]:
				a.heretics.clear()
				var h: HereticSim = a.spawn_heretic(spot + (Vector2(dist, 0) if side % 2 == 0 else Vector2(0, dist)))
				a.player_attack(p, &"bow", p.make_frame(Vector2i.ZERO, h.pos + Combat.lifted(lift), true, false, false).aim)
				for t: int in 120:
					if a.shots.is_empty():
						break
					a.step(none)
				a.shots.clear()
				tries += 1
				if h.hp == Config.HERETIC_HP:
					missed.append("wall %d, %.0f px, %.0f up" % [side, dist, lift])
		p.free()
	check(Combat.lifted(1.0).is_equal_approx(Vector2(-1, -1).normalized()), "setup: and the ground was turned all the while")
	check(missed.is_empty(), "%d shots at a heretic along a wall: every one hits (missed %s)" % [tries, ", ".join(missed.slice(0, 8))])


## The controller's right stick: an arrow is drawn flying the stick's own way.
func _check_stick(main: Main, view: View3D, where: String) -> void:
	var p: Player = main.player
	var start: Vector2 = Combat.body_point(p.sim_position)
	var from: Vector2 = _on(view, start, Config.SHOT_DRAW_LIFT_PX)
	var off: float = 0.0
	Pad.on = true
	for i: int in 24:
		Pad.right = Vector2.from_angle(TAU * i / 24.0)
		Pad._turned = true
		var way: Vector2 = Combat.aim_vector(p.make_frame(Vector2i.ZERO, p.mouse_world(), true, false, false).aim)
		off = maxf(off, absf(rad_to_deg((_on(view, start + way * 40.0, Config.SHOT_DRAW_LIFT_PX) - from).angle_to(Pad.right))))
	Pad.on = false
	Pad.right = Vector2.ZERO
	Pad._aim = Vector2.ZERO
	Pad._tilt = 0.0
	check(off < 2.0, "%s: the stick shoots its own way in the picture (%.1f degrees off at most)" % [where, off])


## The four keys walk up, down and aside in the picture, on the map's diagonals.
func _check_keys(main: Main, view: View3D) -> void:
	var p: Player = main.player
	var ways: Dictionary[StringName, Vector2] = {&"move_up": Vector2.UP, &"move_down": Vector2.DOWN, &"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT}
	for key: StringName in ways:
		var from: Vector2 = p.sim_position
		Input.action_press(key)
		await await_frames(12)
		Input.action_release(key)
		await await_frames(2)
		var gone: Vector2 = _on(view, p.sim_position) - _on(view, from)
		check(gone.length() > 1.0 and absf(rad_to_deg(gone.angle_to(ways[key]))) < 3.0, "%s: he goes %s in the picture" % [key, gone])
		p.teleport(from)


## In every window all the ground of the picture, its camera pulled aside as far as it goes, lies in what the host tells a guest of (PlayerCamera.widest).
func _check_sight() -> void:
	var area: Rect2 = Rect2(-4000, -4000, 8000, 8000)
	for window: Vector2 in WINDOWS:
		MapCam.fit(window)
		var view: Vector2 = MapCam.now.view_of(window)
		var box: Rect2 = PlayerCamera.widest(Vector2.ZERO, area, MapCam.now.told())
		var all: Rect2 = Rect2()
		for corner: Vector2 in MapCam.now.corners(view):
			for i: int in 8:
				all = all.expand(corner + Vector2.from_angle(i * PI / 4.0) * Config.CAMERA_LEAD_MAX_PX)
		check(box.encloses(all), "a window of %s: it shows %s, told of %s" % [window, all, box])
	MapCam.fit(MapCam.PICTURE)
