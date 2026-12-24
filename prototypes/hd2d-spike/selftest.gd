class_name SelfTest
extends Node
## --selftest: plays the trial by itself (keys and mouse sent like a person's) and says what went wrong. Works with --headless.

var main: Node
var bad: int = 0
var checks: int = 0


func _init(m: Node) -> void:
	main = m


func _ready() -> void:
	await _wait(5)
	await _mouse()
	await _walk()
	await _fight()
	await _wall()
	_round()
	print("SELFTEST %d checks, %d failed" % [checks, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		bad += 1
		print("FAILED: ", what)


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _hold(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _point(p: Vector2) -> void:
	var s: Vector2 = main.cam.unproject_position(main.map.world(p))
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = get_viewport().get_final_transform() * s
	e.global_position = e.position
	Input.parse_input_event(e)


func _click(b: MouseButton, down: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = get_viewport().get_final_transform() * get_viewport().get_mouse_position()
	e.global_position = e.position
	Input.parse_input_event(e)


## A point of the ground, shown on the screen and picked there again, is the same point (at any turn, tilt and zoom).
func _mouse() -> void:
	for view: Array in [[0.0, 38.3, 1.0], [35.0, 38.3, 1.0], [-20.0, 50.0, 1.6]]:
		main.yaw = view[0]
		main.pitch = view[1]
		main.zoom = view[2]
		await _wait(3)
		var worst: float = 0.0
		var seen: int = 0
		for j: int in range(-6, 7):
			for i: int in range(-10, 11):
				var p: Vector2 = main.hero.at + Vector2(i * 16.0, j * 13.0)
				var w: Vector3 = main.map.world(p)
				var from: Vector3 = main.cam.project_ray_origin(main.cam.unproject_position(w))
				var q: Vector2 = main.map.hit(from, main.cam.project_ray_normal(main.cam.unproject_position(w)))
				# a rise in front may hide the point: then the picked one lies nearer to the camera
				if q != Vector2.INF and from.distance_to(main.map.world(q)) < from.distance_to(w) - 0.3:
					continue
				seen += 1
				worst = maxf(worst, q.distance_to(p))
		_ok(seen > 200 and worst < 0.5, "mouse to ground at %s: %d points, worst %.2f px" % [view, seen, worst])
	main.yaw = 0.0
	main.pitch = 38.3
	main.zoom = 1.0


## A spot with nothing in the way for 44 px around.
func _open_spot() -> Vector2:
	for y: int in range(300, 500, 4):
		for x: int in range(200, 700, 4):
			var good: bool = true
			for k: int in 33:
				for a: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
					good = good and main.map.can_stand(Vector2(x, y) + a * k * 4.0 / 3.0)
			if good:
				return Vector2(x, y)
	_ok(false, "no open spot")
	return main.hero.at


func _walk() -> void:
	var spot: Vector2 = _open_spot()
	for k: Array in [[KEY_D, Vector2(1, 0)], [KEY_A, Vector2(-1, 0)], [KEY_S, Vector2(0, 1)], [KEY_W, Vector2(0, -1)]]:
		main.hero.at = spot
		var from: Vector2 = main.hero.at
		_hold(k[0], true)
		await _secs(0.5)
		_hold(k[0], false)
		var d: Vector2 = main.hero.at - from
		_ok(d.dot(k[1]) > 20.0 and d.dot(k[1]) < 60.0, "walk %s moved %s" % [k[1], d])
	# into the altar: stops at it
	main.hero.at = Vector2(424, 384)
	_hold(KEY_W, true)
	await _secs(1.2)
	_hold(KEY_W, false)
	_ok(main.map.can_stand(main.hero.at) and main.hero.at.y > 330.0, "the altar stops the walker: %s" % main.hero.at)


func _fight() -> void:
	for bow: bool in [false, true]:
		var foe: Object = main.foes[0]
		foe.hp = 3
		foe.fig.at = Vector2(330, 372)
		main.hero.at = Vector2(330 - (70 if bow else 16), 372)
		main.bow = bow
		await _secs(0.6)
		_point(foe.fig.at)
		await _wait(2)
		_ok(main.aim_at.distance_to(foe.fig.at) < 1.0, "aims at the foe: %s for %s" % [main.aim_at, foe.fig.at])
		_click(MOUSE_BUTTON_LEFT, true)
		await _secs(2.6)
		_click(MOUSE_BUTTON_LEFT, false)
		_ok(foe.hp <= 0, "%s kills: %d left" % ["bow" if bow else "sword", foe.hp])
	main.bow = false


func _wall() -> void:
	main.hero.at = Vector2(330, 372)
	await _secs(0.8)
	var c: Vector2i = Vector2i(22, 23)
	_point(Vector2(c) * 16.0 + Vector2(8, 8))
	await _wait(2)
	_click(MOUSE_BUTTON_RIGHT, true)
	_click(MOUSE_BUTTON_RIGHT, false)
	await _wait(2)
	_ok(main.walls.has(c) and not main.map.free_cell(c), "a wall stands on %s" % c)
	_hold(KEY_D, true)
	await _secs(0.4)
	_hold(KEY_D, false)
	_ok(main.hero.at.x < 352.0 or absf(main.hero.at.y - 376.0) > 6.0, "the wall stops the walker: %s" % main.hero.at)
	main.hero.at = Vector2(330, 372)
	await _secs(0.8)
	_point(Vector2(c) * 16.0 + Vector2(8, 8))
	await _wait(2)
	_click(MOUSE_BUTTON_RIGHT, true)
	_click(MOUSE_BUTTON_RIGHT, false)
	await _wait(2)
	_ok(not main.walls.has(c) and main.map.free_cell(c), "the wall is gone")


## The measuring walk goes all the way round and is never stuck.
func _round() -> void:
	var path: PackedVector2Array = Bench3D.round_path(main.map)
	_ok(path.size() > 80, "the round has a path: %d points" % path.size())
	var p: Vector2 = path[0]
	for to: Vector2 in path:
		var n: int = 0
		while p.distance_to(to) > 5.0 and n < 40:
			p = main.map.walk(p, to - p, 1.2)
			n += 1
		_ok(p.distance_to(to) <= 5.0, "the round reaches %s (at %s)" % [to, p])
