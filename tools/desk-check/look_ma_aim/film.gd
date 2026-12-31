extends SceneTree
## What the hands mean with --look=ma: a red cross is where the mouse is. An arrow at bare ground goes through it eight ways round; on the head, the middle and the
## feet of a foe it hits him; the brackets lie on the wall whose top, east side or south side the mouse is on (the south side: the tile before it); and the
## key to the right walks right. OUT/<shot_0..7 | foe_head | foe_middle | foe_feet | wall_top | wall_east | wall_south | walk_0 | walk_1>.png
## With --bank (it needs the river village's own art, whose ground is not flat): arrows up its banks go through the cross as well. OUT/bank_<tile>.png
const FIELD: Vector2i = Vector2i(60, 74)
const FAR_PX: float = 70.0
## Where he stands (seed 8), and where from his feet the mouse is (world px): there the shot went 13 and 8 degrees beside it.
const BANKS: Dictionary[Vector2i, Vector2] = {Vector2i(88, 42): Vector2(18, -44), Vector2i(70, 44): Vector2(0, -48)}
var _main: Main
var _view: View3D
var _cross: Control
var _blind: bool = false
var _on: Vector2 = Vector2.ZERO


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.folk == null:
		await process_frame
	_view = View3D.live
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = 100
	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(func() -> void:
		for r: Rect2 in [Rect2(-7, -1, 14, 2), Rect2(-1, -7, 2, 14)] as Array[Rect2]:
			_cross.draw_rect(r.grow(1.0), Color.BLACK)
			_cross.draw_rect(r, Color(1.0, 0.2, 0.15)))
	over.add_child(_cross)
	_main.add_child(over)
	var p: Player = _main.player
	p.inventory.slots[0] = ItemStack.new(&"bow", 1, 0)
	p.inventory.select(0)
	if OS.get_cmdline_user_args().has("--bank"):
		for c: Vector2i in BANKS:
			p.teleport(Arena.spawn_feet(c))
			await _wait(200)
			_point(p.sim_position + BANKS[c])
			print("FILM   the ground there is %.1f px higher than his" % ((_view.ground.height(p.sim_position + BANKS[c]) - _view.ground.height(p.sim_position)) / Ground3D.PX))
			await _shoot("bank_%d_%d" % [c.x, c.y])
		quit()
		return
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	var a: Arena = _main.arena_here()
	for i: int in 8:
		_point(p.sim_position + MapCam.now.on_map(Vector2.from_angle(i * PI / 4.0)) * FAR_PX)
		await _shoot("shot_%d" % i)
	var foe: HereticSim = a.spawn_heretic(p.sim_position + MapCam.now.on_map(Vector2(0.8, -0.6)) * 80.0)
	await _wait(3)
	for part: String in ["feet", "middle", "head"]:
		foe.hp = Config.HERETIC_HP
		foe.pos = p.sim_position + MapCam.now.on_map(Vector2(0.8, -0.6)) * 80.0
		await _wait(2)
		var up: float = 3.0 if part == "feet" else 14.0 if part == "middle" else 25.0
		_point(foe.pos, up)
		await _shoot("foe_" + part)
		await _wait(8)
		print("FILM   %s: he has %d of %d left" % [part, foe.hp, Config.HERETIC_HP])
	a.heretics.clear()
	a.shots.clear()
	var c: Vector2i = FIELD + Vector2i(-1, -2)
	_main.world.data.layers[WorldData.Layer.WALL][c.y * _main.world.data.size.x + c.x] = Walls.KIND_STONE
	_main.world.builds.update_cell(c)
	p.inventory.slots[1] = ItemStack.new(&"pickaxe", 1, 0)
	p.inventory.select(1)
	p.teleport(Arena.spawn_feet(FIELD + Vector2i(0, -1)))
	await _wait(30)
	var foot: Rect2 = Walls3D.foot_of(_main.world.data, c)
	var top: float = Walls3D.stands(_view.ground, foot).y + Walls3D.HEIGHT * Ground3D.PX
	var mid: Vector3 = Vector3(foot.get_center().x * Ground3D.PX, top, foot.get_center().y / Ground3D.A * Ground3D.PX)
	var half: Vector3 = Vector3(foot.size.x / 2.0, Walls3D.HEIGHT / 2.0, foot.size.y / 2.0 / Ground3D.A) * Ground3D.PX
	for side: String in ["top", "east", "south"]:
		var at: Vector3 = mid if side == "top" else mid + (Vector3(half.x, -half.y, 0) if side == "east" else Vector3(0, -half.y, half.z))
		_mouse(_view.cam.unproject_position(at + _view.position))
		await _wait(6)
		print("FILM   the wall is %s" % c)
		await _shot("wall_" + side)
	_cross.visible = false
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(20)
	await _shot("walk_0")
	var was: Vector2 = p.sim_position
	Input.action_press(&"move_right")
	await _wait(40)
	Input.action_release(&"move_right")
	print("FILM   he went %s on the map" % (p.sim_position - was))
	await _shot("walk_1")
	print("FILM done")
	quit()


## The mouse on what stands `up` px over world px `at`.
func _point(at: Vector2, up: float = 0.0) -> void:
	_mouse(_view.cam.unproject_position(_view.ground.at(at, up / MapCam.now.rise) + _view.position))


## The desk's own cursor is let be: what the game makes of a mouse there (View3D.meant_at, and `past` for a bow) is given as the test's aim.
func _mouse(on: Vector2) -> void:
	_on = on
	var p: Player = _main.player
	var meant: Vector2 = _view.meant_at(on)
	p.test_aim = meant + (_view.past if p._aim_shoots() else Vector2.ZERO) - p.sim_position
	_cross.position = on
	_cross.queue_redraw()


## Lets an arrow go, and takes the picture where it is drawn nearest to the mouse (it goes 4 px of the ground a tick).
func _shoot(what: String) -> void:
	var a: Arena = _main.arena_here()
	a.shots.clear()
	Input.action_press(&"use_item")
	await _wait(3)
	Input.action_release(&"use_item")
	var off: float = INF
	for i: int in 90:
		if not a.shots.is_empty():
			var s: Arena.Shot = a.shots[0]
			var way: Vector2 = _drawn(s, s.speed / Config.NET_TICK_RATE) - _drawn(s)
			off = absf((_on - _drawn(s)).cross(way.normalized()))
			if (_on - _drawn(s)).dot(way) < way.length_squared() / 2.0:
				print("FILM   it goes past %.1f px beside the mouse" % off)
				break
		elif off < INF:
			break  # it has hit
		await physics_frame
	await _shot(what)
	await _wait(40)


func _drawn(s: Arena.Shot, on: float = 0.0) -> Vector2:
	return _view.cam.unproject_position(_view.ground.at(s.pos + s.dir * on, Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise) + _view.position)


func _shot(what: String) -> void:
	var a: Arena = _main.arena_here()
	var p: Player = _main.player
	print("FILM %s: mouse %s meant %s aim %d shot %s cell %s" % [what, _on.round(), (_view.meant_at(_on) - p.sim_position).round(), p.action_aim,
		(a.shots[0].pos - p.sim_position).round() if not a.shots.is_empty() else "none", p.aim_cell])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
