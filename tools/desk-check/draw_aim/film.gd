extends SceneTree
## The four answers to a mouse that moves while the bow is drawn (DrawAim, --test-draw), one after another: he presses with the mouse (the red cross) to his
## right, and it goes 80 degrees round him, up, until the arrow leaves. OUT/<off | all | near | held>_<press | middle | leaves | flies>.png; "flies": the
## arrow where it is drawn nearest to the cross.
const FIELD: Vector2i = Vector2i(60, 74)
const FAR_PX: float = 70.0
const SWEEP: float = 80.0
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
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	var a: Arena = _main.arena_here()
	var leaves: int = Player.impact_tick_of(&"bow", RigData.Anim.BOW)
	for word: String in DrawAim.WORDS:
		p.drawing.follow = DrawAim.WORDS[word]
		a.shots.clear()
		_point(0.0)
		await _wait(5)
		Input.action_press(&"use_item")
		await physics_frame
		while p.action_anim < 0:
			await physics_frame
		Input.action_release(&"use_item")
		await _shot(word + "_press")
		var middle: bool = false
		while a.shots.is_empty() and p.action_anim >= 0:
			_point(minf(float(p.action_tick + 1) / leaves, 1.0))
			await physics_frame
			if not middle and p.action_tick >= leaves / 2:
				middle = true
				await _shot(word + "_middle")
		await _shot(word + "_leaves")
		while not a.shots.is_empty():
			var s: Arena.Shot = a.shots[0]
			var way: Vector2 = _drawn(s, s.speed / Config.NET_TICK_RATE) - _drawn(s)
			if (_on - _drawn(s)).dot(way) < way.length_squared() / 2.0:
				print("FILM   %s: it goes past %.1f px beside the mouse" % [word, absf((_on - _drawn(s)).cross(way.normalized()))])
				break
			await physics_frame
		await _shot(word + "_flies")
		await _wait(60)
	print("FILM done")
	quit()


## The mouse `part` of its way round (0..1), and what the game makes of it there (the desk's own cursor is let be).
func _point(part: float) -> void:
	var p: Player = _main.player
	var at: Vector2 = p.sim_position + MapCam.now.on_map(Vector2.from_angle(-deg_to_rad(SWEEP) * part)) * FAR_PX
	_on = _view.cam.unproject_position(_view.ground.at(at) + _view.position)
	p.test_aim = _view.meant_at(_on) + _view.past - p.sim_position
	_cross.position = _on
	_cross.queue_redraw()


func _drawn(s: Arena.Shot, on: float = 0.0) -> Vector2:
	return _view.cam.unproject_position(_view.ground.at(s.pos + s.dir * on, Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise) + _view.position)


func _shot(what: String) -> void:
	var p: Player = _main.player
	print("FILM %s: tick %d, he aims %d of 256, looks %s" % [what, p.action_tick, p.action_aim, p.shown.sector])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
