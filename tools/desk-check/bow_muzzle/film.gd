extends SceneTree
## --look=ma: what a player shoots leaves his bow or his staff (art/tall/<class>, "muzzle" of "bow") and comes onto its line in 40 px. He stands in a field and shoots
## to the right, down, to the left and up the picture. OUT/<class>_<right | down | left | up>_<00 | 03 | 08>.png: so many ticks after the shot is there. The lines
## "FILM" say where his sheet has it (px from his feet; "small": no figure of his own). What foes let go: foes_muzzle.
const FIELD: Vector2i = Vector2i(60, 74)
const SIDES: Dictionary[String, Vector2] = {"right": Vector2.RIGHT, "down": Vector2.DOWN, "left": Vector2.LEFT, "up": Vector2.UP}
const AFTER: Array[int] = [0, 3, 8]
const FAR_PX: float = 90.0
var _main: Main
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
	var p: Player = _main.player
	p.inventory.slots[0] = ItemStack.new(Combat.class_weapon(p.class_id()), 1, 0)
	p.inventory.select(0)
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	var a: Arena = _main.arena_here()
	for side: String in SIDES:
		a.shots.clear()
		p.test_aim = MapCam.now.on_map(SIDES[side] * Vector2(1.0, Ground3D.per_px())).normalized() * FAR_PX
		await _wait(5)
		Input.action_press(&"use_item")
		for t: int in 120:
			await physics_frame
			if not a.shots.is_empty():
				break
		Input.action_release(&"use_item")
		var tall: TallFigure = p.character.tall
		print("FILM %s %s: %d let go, %s" % [p.class_id(), side, a.shots.size(), "small" if tall == null else str(tall.muzzle())])
		var gone: int = 0
		for after: int in AFTER:
			await _wait(after - gone)
			gone = after
			await _shot("%s_%s_%02d" % [p.class_id(), side, after])
		await _wait(60)
	print("FILM done")
	quit()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _shot(called: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(called + ".png"))
