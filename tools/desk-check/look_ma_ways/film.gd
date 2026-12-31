extends SceneTree
## --look=ma: the player walks the picture's eight ways, stands, and dashes from standing. In each picture he should look the way he went, and the dash go there
## too (its trail). OUT/<walk | dash>_<right | down_right | down | down_left | left | up_left | up | up_right>.png
## Then he shoots to the right, 24 degrees over and under it, the mouse near and far: in all of them he should be seen from his side. OUT/shot_<over | level | under>_<px>.png
const FIELD: Vector2i = Vector2i(60, 74)
const NAMES: PackedStringArray = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
var _main: Main
var _view: View3D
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
	var p: Player = _main.player
	p.inventory.slots[0] = ItemStack.new(&"bow", 1, 0)
	p.inventory.select(0)
	p.teleport(Arena.spawn_feet(FIELD))
	await _wait(200)
	for i: int in 8:
		var seen: Vector2i = Aim.SECTOR_OFFSETS[i]
		p.teleport(Arena.spawn_feet(FIELD))
		p.vitals.stamina = Config.STAMINA_MAX
		_press(seen, true)
		await _wait(25)
		await _shot("walk_" + NAMES[i])
		_press(seen, false)
		await _wait(40)
		var from: Vector2 = p.sim_position
		Input.action_press(&"dash")
		await _wait(2)
		Input.action_release(&"dash")
		await _wait(6)
		await _shot("dash_" + NAMES[i])
		var gone: Vector2 = p.sim_position - from
		print("FILM   it went %.0f px, %.0f degrees off" % [gone.length(), rad_to_deg(MapCam.now.in_picture(gone).angle_to(Vector2(seen)))])
		await _wait(30)
	p.teleport(Arena.spawn_feet(FIELD))
	for deg: int in [-24, 0, 24] as Array[int]:
		for far: int in [24, 90] as Array[int]:
			p.test_aim = Combat.aim_origin(Vector2.ZERO) + MapCam.now.on_map(Vector2.from_angle(deg_to_rad(deg))) * far
			Input.action_press(&"use_item")
			await _wait(2)
			Input.action_release(&"use_item")
			await _wait(14)
			await _shot("shot_%s_%d" % [["over", "level", "under"][deg / 24 + 1], far])
			print("FILM   %d degrees, %d px: he looks %s, the picture %d (1 is the side)" % [deg, far, p.looks(), p.character.direction])
			await _wait(60)
	print("FILM done")
	quit()


func _press(seen: Vector2i, down: bool) -> void:
	var keys: Dictionary[StringName, bool] = {&"move_right": seen.x > 0, &"move_left": seen.x < 0, &"move_down": seen.y > 0, &"move_up": seen.y < 0}
	for key: StringName in keys:
		if keys[key] and down:
			Input.action_press(key)
		elif keys[key]:
			Input.action_release(key)


func _shot(what: String) -> void:
	var p: Player = _main.player
	print("FILM %s: looks %s on the map, drawn %s, the rules %s" % [what, p.looks(), RigData.DIR_NAMES[p.character.direction], RigData.DIR_NAMES[p.facing]])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
