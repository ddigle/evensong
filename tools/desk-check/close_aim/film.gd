extends SceneTree
## A paladin strikes three times at one who stands right before him, the mouse (the red cross) on that one's head, from three sides of the picture. Side by side, on the same
## tick: as it was, the blow alone to the foe, the tip at his feet with it (CloseAim, --test-close=off | foe | mark). OUT/<right | below | left>_<tick>.png, every
## second tick from 20 before the press on: about 25 s to play, 30 pictures a second to put together.
const FIELD: Vector2i = Vector2i(60, 74)
const FAR_PX: float = 18.0
const HEAD_PX: float = 25.0
const SIDES: Dictionary[String, Vector2] = {"right": Vector2(1, 0), "below": Vector2(0, 1), "left": Vector2(-1, 0)}
const BEFORE: int = 20
const LASTS: int = 150
const PART: Vector2i = Vector2i(420, 400)  # of the window, round him
var _main: Main
var _view: View3D
var _cross: Control
var _says: Label
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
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
	_overlay()
	var p: Player = _main.player
	p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
	p.inventory.select(0)
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	for side: String in SIDES:
		var films: Array[Dictionary] = []
		for word: String in CloseAim.WORDS:
			CloseAim.way = CloseAim.WORDS[word]
			_says.text = word
			films.append(await _fight(side, word))
		_save(side, films)
	print("FILM done")
	quit()


func _fight(side: String, word: String) -> Dictionary:
	var out: Dictionary = {}
	var p: Player = _main.player
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	p.teleport(Arena.spawn_feet(FIELD))
	p.strokes = Strokes.new()
	var stands: Vector2 = p.sim_position + MapCam.now.on_map(SIDES[side]) * FAR_PX
	var h: HereticSim = a.spawn_heretic(stands)
	h.cooldown = 1000000
	var began: int = Engine.get_physics_frames() + 40
	var told: String = ""
	while Engine.get_physics_frames() - began < LASTS:
		var t: int = Engine.get_physics_frames() - began
		h.pos = stands
		h.hp = h.max_hp()
		p.vitals.reset()
		var on: Vector2 = _view.cam.unproject_position(_view.ground.at(stands, HEAD_PX / MapCam.now.rise) + _view.position)
		p.test_aim = _view.meant_at(on) - p.sim_position
		_cross.position = on
		if t == 0:
			Input.action_press(&"use_item")
		if p.action_anim >= 0 and not told.ends_with(str(p.action_aim)):
			told = "FILM %s %s: the blow goes %.0f degrees aside of him" % [side, word, absf(rad_to_deg((stands - p.sim_position).angle_to(Combat.aim_vector(p.action_aim))))]
			print(told)
			told += str(p.action_aim)
		if not _blind and t >= -BEFORE:
			await RenderingServer.frame_post_draw
			var him: Vector2 = _view.on_screen(p.sim_position)
			var img: Image = root.get_texture().get_image()
			out[t] = img.get_region(Rect2i(Vector2i(him) - PART / 2, PART))
		await physics_frame
	Input.action_release(&"use_item")
	await _wait(60)
	return out


## The three beside each other, each as it was last seen by that tick.
func _save(side: String, films: Array[Dictionary]) -> void:
	if _blind:
		return
	for t: int in range(-BEFORE, LASTS, 2):
		var all: Image = Image.create_empty(PART.x * films.size(), PART.y, false, Image.FORMAT_RGBA8)
		for i: int in films.size():
			var at: int = t
			while not films[i].has(at) and at > -BEFORE:
				at -= 1
			if films[i].has(at):
				var one: Image = films[i][at]
				one.convert(Image.FORMAT_RGBA8)
				all.blit_rect(one, Rect2i(Vector2i.ZERO, PART), Vector2i(PART.x * i, 0))
		all.save_png("%s/%s_%03d.png" % [_out, side, t + BEFORE])


func _overlay() -> void:
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = 100
	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(func() -> void:
		for r: Rect2 in [Rect2(-7, -1, 14, 2), Rect2(-1, -7, 2, 14)] as Array[Rect2]:
			_cross.draw_rect(r.grow(1.0), Color.BLACK)
			_cross.draw_rect(r, Color(1.0, 0.2, 0.15)))
	over.add_child(_cross)
	_says = Label.new()
	_says.add_theme_font_size_override(&"font_size", 28)
	_says.position = Vector2(-150, 120)
	_cross.add_child(_says)
	_main.add_child(over)


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
