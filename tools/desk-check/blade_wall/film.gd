extends SceneTree
## A blow by hand that meets nobody, its blade at a wall (the dungeon) or at a tree (the surface): from each of four sides one swing. The red cross stands where
## the bits should come off, a moment before; then the bits, 2, 5 and 9 frames after they start, and never over open ground. Last a foe between him and the wall:
## his blow meets the foe, and nothing comes off the wall.
## OUT/<class>_<flat | ma>_<right | left | up | down | foe>_<cross | 2 | 5 | 9>.png, the middle of the picture at three times its size.
const WAYS: Dictionary[String, Vector2] = {"right": Vector2.RIGHT, "left": Vector2.LEFT, "up": Vector2.UP, "down": Vector2.DOWN}
const AFTER: Array[int] = [2, 5, 9]
const CROP: Vector2i = Vector2i(240, 180)
var _main: Main
var _view: View3D
var _cross: Control
var _blind: bool = false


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
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = 100
	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(func() -> void:
		for r: Rect2 in [Rect2(-4, -1, 8, 2), Rect2(-1, -4, 2, 8)] as Array[Rect2]:
			_cross.draw_rect(r, Color(1.0, 0.2, 0.15)))
	over.add_child(_cross)
	_main.add_child(over)
	await _wait(200)
	_view = View3D.live
	var p: Player = _main.player
	for name: String in WAYS:
		var feet: Vector2 = _stand(p, WAYS[name])
		if feet == Vector2.INF:
			print("FILM %s: no place for it near him" % name)
			continue
		await _swing(name, feet, WAYS[name])
	var by: Vector2 = _stand(p, Vector2.RIGHT)
	if by != Vector2.INF:
		var foe: HereticSim = _main.arena_here().spawn_heretic(by + Vector2(10, 0))
		foe.hp = 1000
		foe.stun_ticks = 6000
		await _swing("foe", by, Vector2.RIGHT)
	print("FILM done")
	quit()


## Feet near him that have a wall or a tree `way` of them where the blade comes, and open ground behind; INF: none.
func _stand(p: Player, way: Vector2) -> Vector2:
	var d: WorldData = p.data
	var at: Vector2i = Aim.feet_cell(p.sim_position)
	for r: int in 50:
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				for back: int in range(0, 12, 2):
					var feet: Vector2 = Arena.spawn_feet(at + Vector2i(x, y)) + way * (6 - back)
					var meets: Vector2 = BladeWall.touches(d, Combat.body_point(feet), way)
					if meets == Vector2.INF or meets.distance_to(Combat.body_point(feet)) < 12.0 or not Movement.can_stand(d, feet) \
							or not Movement.can_stand(d, feet - way * 14.0) or not Movement.can_stand(d, feet - way * 28.0):
						continue
					return feet
	return Vector2.INF


func _swing(name: String, feet: Vector2, way: Vector2) -> void:
	var p: Player = _main.player
	var b: BladeWall = _main.combat_views[_main.current_map].blade
	p.teleport(feet)
	p.vitals.stamina = Config.STAMINA_MAX
	p.test_aim = Combat.aim_origin(feet) - feet + way * 40.0  # the aim is measured from there
	await _wait(60)
	var place: Vector2 = BladeWall.touches(p.data, Combat.body_point(feet), way)
	_cross.position = _seen(place, Config.SHOT_DRAW_LIFT_PX)
	_cross.visible = true
	await _shot(name, "cross", feet)
	_cross.visible = false
	var before: int = b.shown
	Input.action_press(&"use_item")
	await _wait(2)
	Input.action_release(&"use_item")
	var ticks: int = 2
	while b.shown == before and ticks < 40:
		await physics_frame
		ticks += 1
	print("FILM %s: %s after %d ticks at %s, the cross at %s" % [name, "bits" if b.shown > before else "nothing", ticks, b.at if b.shown > before else Vector2.INF, place])
	var gone: int = 0
	for f: int in AFTER:
		await _wait(f - gone)
		gone = f
		await _shot(name, str(f), feet)
	await _wait(60)


## Where ground point `at`, `up` px over it, is in the window.
func _seen(at: Vector2, up: float) -> Vector2:
	return _view.cam.unproject_position(_view.ground.at(at, up / MapCam.now.rise) + _view.position)


func _shot(name: String, what: String, feet: Vector2) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	var whole: Image = root.get_texture().get_image()
	var k: float = whole.get_width() / root.get_visible_rect().size.x
	var side: Vector2i = Vector2i(Vector2(CROP) * k)
	var from: Vector2i = (Vector2i(_seen(feet, 8.0) * k) - side / 2).clamp(Vector2i.ZERO, whole.get_size() - side)
	var part: Image = whole.get_region(Rect2i(from, side))
	part.resize(CROP.x * 3, CROP.y * 3, Image.INTERPOLATE_NEAREST)
	part.save_png("%s/%s_%s_%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), "ma" if MapCam.now == MapCam.MA else "flat", name, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
