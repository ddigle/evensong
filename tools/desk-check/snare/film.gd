extends SceneTree
## An archer's snare on the open grass south of the river village: the ring under a lamp fox it can take, then the throw to the four sides of the picture. OUT/<day | night>_ring.png
## and OUT/<day | night>_<side>.png: a sheet, three in a row, so many ticks after the click (AT): his arm behind him, the rope as it leaves his hand, on its way and tight while his arm is out, and the catch.
const GRASS: Vector2i = Vector2i(60, 74)  # seed 8
const SIDES: Dictionary[String, Vector2] = {"right": Vector2.RIGHT, "down": Vector2.DOWN, "left": Vector2.LEFT, "up": Vector2.UP}
const AWAY: float = 34.0  ## px on the map
const AT: Array[int] = [3, 7, 10, 14, 19, 28]
const COLUMNS: int = 3
const CUT: Vector2i = Vector2i(620, 460)
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	await _wait(150)
	p.local_input = false
	_main.hud.canvas.visible = false
	var at: Vector2 = Arena.spawn_feet(GRASS)
	p.teleport(at)
	_main.camera.follow()
	p.inventory.slots[p.inventory.selected] = ItemStack.new(Capture.SNARE, 9, 0)
	p.inventory.changed.emit()
	await _wait(60)
	var herd: Creatures = _main.arena_here().herd
	for side: String in SIDES:
		var fox: CreatureSim = herd.spawn(&"lamp_fox", at + MapCam.now.on_map(SIDES[side]) * AWAY)
		fox.hp = 4
		fox.stun_ticks = 600
		await _wait(20)
		if side == "right" and not blind:
			(await _cut()).save_png("%s/%s_ring.png" % [OS.get_environment("OUT"), CliOptions.current().time_pin])
		var sheet: Image = null if blind else Image.create_empty(CUT.x * COLUMNS, CUT.y * ceili(float(AT.size()) / COLUMNS), false, Image.FORMAT_RGB8)
		p.tick_controls(Vector2i.ZERO, fox.pos, true, true, true, 1.0 / Config.NET_TICK_RATE)
		var threw: bool = fox.held()
		for t: int in range(1, AT[-1] + 1):
			await _wait(1, fox.pos)
			if AT.has(t) and not blind:
				sheet.blit_rect(await _cut(), Rect2i(Vector2i.ZERO, CUT), Vector2i(AT.find(t) % COLUMNS, AT.find(t) / COLUMNS) * CUT)
		if sheet != null:
			sheet.save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), CliOptions.current().time_pin, side])
		print("FILM %s: threw %s, caught %s" % [side, threw, herd.by_id(fox.id) == null])
		await _wait(30)
	print("FILM done")
	quit()


func _cut() -> Image:
	await RenderingServer.frame_post_draw
	var seen: Image = root.get_texture().get_image()
	seen.convert(Image.FORMAT_RGB8)
	return seen.get_region(Rect2i(Vector2i(seen.get_width() / 2, int(seen.get_height() * 0.58)) - CUT / 2, CUT))


## `n` ticks; `aim`: what he looks at once his keys are off (nobody else steps him then).
func _wait(n: int, aim: Vector2 = Vector2.ZERO) -> void:
	var p: Player = _main.player
	for i: int in n:
		p.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
		if not p.local_input:
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, aim, true, false, false, 1.0 / Config.NET_TICK_RATE)
