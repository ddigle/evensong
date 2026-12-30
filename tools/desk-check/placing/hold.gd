extends SceneTree
## A workbench taken into the hand, the mouse then left alone, in ordinary play (nothing is set by hand but the slot, the mouse's place and the walk): is it still
## said where it goes? For list.txt (--shot-name= starts the pictures' names). Pictures: OUT/<name>_<at once | still | walks | no>.png; HOLD lines.
const CELL: Vector2i = Vector2i(60, 74)  # the river village's meadow
const OLD: Vector2 = Vector2(-130, 260)  # from where an old map starts
const REST: int = 90  # ticks: Config.AIM_HOLD_SEC is over

var _main: Main
var _name: String = "hold"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			_name = arg.get_slice("=", 1)
	var p: Player = _main.player
	p.inventory.add(&"workbench", 1)
	await _wait(120)
	var at: Vector2 = Arena.spawn_feet(CELL) if MapCam.now == MapCam.LAND else p.position + OLD
	print("HOLD stands %s" % Arena.terrain_can_stand(_main.worlds[_main.current_map].data, at))
	p.teleport(at)
	_main.camera.follow()
	await _wait(30)
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = root.get_visible_rect().size * Vector2(0.5, 0.8)
	m.global_position = m.position
	root.push_input(m)
	for i: int in p.inventory.slots.size():
		if p.inventory.slots[i] != null and p.inventory.slots[i].id == &"workbench":
			p.inventory.select(i)
	await _wait(6)
	await _look("once")
	await _wait(REST)
	await _look("still")
	Input.action_press(&"move_right")
	await _wait(40)
	await _look("walks")
	Input.action_release(&"move_right")
	quit()


func _look(what: String) -> void:
	var g: BuildGhost = _main.build_ghost
	print("HOLD %s: shown %s may %s on %s, a click goes to %s" % [what, g.visible, g.allowed, g.rect, _main.player.aim_cell])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _name, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
