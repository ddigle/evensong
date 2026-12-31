extends SceneTree
## --look=ma: the skill whose blade goes round him (key 2 of the paladin, the miner, the herbalist), at a foe who stands on the picture's right, lower right, below
## and upper left, a red cross under his feet. The blade's arc should open toward the cross, and the miner's stones lie on it; the foe is thrown that way.
## OUT/<class>_<right | down_right | down | up_left>_<blade | lands>.png
const FIELD: Vector2i = Vector2i(60, 74)
const WAYS: Dictionary[String, Vector2i] = {"right": Vector2i(1, 0), "down_right": Vector2i(1, 1), "down": Vector2i(0, 1), "up_left": Vector2i(-1, -1)}
const FAR_PX: float = 18.0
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
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	var a: Arena = _main.arena_here()
	for name: String in WAYS:
		a.heretics.clear()
		p.teleport(Arena.spawn_feet(FIELD))
		p.skills.cooldowns = PackedInt32Array([0, 0, 0, 0])
		p.vitals.stamina = Config.STAMINA_MAX
		var off: Vector2 = MapCam.now.on_map(Vector2(WAYS[name]).normalized()) * FAR_PX
		var foe: HereticSim = a.spawn_heretic(p.sim_position + off)
		foe.stun_ticks = 600
		p.test_aim = Combat.aim_origin(p.sim_position) - p.sim_position + off  # the aim is measured from there
		await _wait(20)
		_cross.position = _view.cam.unproject_position(_view.ground.at(foe.pos) + _view.position)
		Input.action_press(&"skill_2")
		await _wait(2)
		Input.action_release(&"skill_2")
		var burst: Arena.Burst = null
		for i: int in 90:
			for b: Arena.Burst in a.bursts:
				if CombatView.is_arc(b.kind):
					burst = b
			if burst != null:
				break
			await physics_frame
		if burst == null:
			print("FILM   %s: nothing came" % name)
			continue
		await _wait(2)
		await _shot("%s_%s_blade" % [p.class_id(), name], burst, foe)
		await _wait(9)
		await _shot("%s_%s_lands" % [p.class_id(), name], burst, foe)
		await _wait(60)
	print("FILM done")
	quit()


func _shot(what: String, b: Arena.Burst, foe: HereticSim) -> void:
	var n: Node2D = _main.combat_views[_main.current_map].bursts.get(b.id)
	print("FILM %s: the blade is turned to %d degrees in the picture, the foe is at %d" % [what, roundi(rad_to_deg((n.get_node(^"Sprite") as Sprite2D).rotation)) if n != null else 999,
		roundi(rad_to_deg(MapCam.now.in_picture(foe.pos - _main.player.sim_position).angle()))])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
