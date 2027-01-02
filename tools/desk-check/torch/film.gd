extends SceneTree
## Films a torch thrown into the darkest place of the dungeon that takes one (items/torch_throw.gd): does its light go with it, and does it burn on where it lies?
##   script|film.gd|--start-map=dungeon --class=paladin --test-no-spawns --test-no-creatures
## Pictures: OUT/torch_<tip | mark | red | air_a | air_b | air_c | there | burns | pad | pad_lean>.png: the name in hand with how it is thrown, the mark where it would go, where
## it may not go, in the air 4, 12 and 20 ticks after it left the hand, as it comes down and a second later. Then with a controller's stick pushed
## out toward that same wall: the mark before it and not red, and the name with the stick's words; and leaned only: no mark, the torch goes down beside him.
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.set_process_input(false)  # the desktop's own mouse is not his
	_main.hud.hover_point = Hud.NOWHERE
	await _wait(60)
	var p: Player = _main.player
	var spot: Array[Vector2i] = _darkest(p.data)
	if spot.is_empty():
		print("FILM no place to throw to")
		quit()
		return
	p.teleport(_feet(spot[0]))
	p.test_aim = TorchThrow.middle(spot[1]) - p.sim_position
	_main.camera.follow()
	await _wait(100)  # the picture is dark at first where he is put
	for slot: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(slot)
		if s != null and s.id == TorchThrow.TORCH:
			p.inventory.select(slot)
	await _wait(8)
	await _shot("tip")
	_shift(true)
	await _wait(6)
	await _shot("mark")
	var at: Vector2 = p.test_aim
	p.test_aim = TorchThrow.middle(spot[2]) - p.sim_position
	await _wait(6)
	await _shot("red")
	p.test_aim = at
	await _wait(6)
	Input.action_press(&"use_item")
	await _wait(3)
	Input.action_release(&"use_item")
	_shift(false)
	var waited: int = 0
	while _main.torch_out == null and waited < 90:
		await _wait(1)
		waited += 1
	print("FILM thrown=%s from %s to %s after %d ticks" % [_main.torch_out != null, spot[0], spot[1], waited])
	for named: String in ["air_a", "air_b", "air_c"] as Array[String]:
		await _wait(4 if named == "air_a" else 8)
		await _shot(named)
	while _main.torch_out != null:
		await _wait(1)
	await _shot("there")
	await _wait(60)
	await _shot("burns")
	print("FILM stands=%s" % (p.data.get_value(WorldData.Layer.PLACEABLE, spot[1]) == WorldData.PLACEABLE_TORCH))
	Pad.on = true
	p.test_aim = null
	var slot_was: int = p.inventory.selected
	for push: float in [1.0, 0.55] as Array[float]:
		p.inventory.select((slot_was + 1) % p.inventory.hotbar_size)
		Pad.right = MapCam.now.in_picture(TorchThrow.middle(spot[2]) - p.sim_position).normalized() * push
		Pad._turned = true
		await _wait(10)
		p.inventory.select(slot_was)
		await _wait(10)
		await _shot("pad" if push == 1.0 else "pad_lean")
		print("FILM stick %.2f out toward %s: %s, words '%s'" % [push, spot[2], p.throw_cell, _main.hud._held_name])
	quit()


static func _feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + 8, c.y * Config.TILE + 14)


## Where he stands, the tile six off that lies farthest from every torch, and one beside it that takes none.
func _darkest(d: WorldData) -> Array[Vector2i]:
	var fires: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			if d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) in [WorldData.PLACEABLE_WALL_TORCH, WorldData.PLACEABLE_SHRINE]:
				fires.append(Vector2i(x, y))
	var best: float = 0.0
	var out: Array[Vector2i] = []
	for y: int in range(8, d.size.y - 8):
		for x: int in range(8, d.size.x - 8):
			var c: Vector2i = Vector2i(x, y)
			var dark: float = INF
			for f: Vector2i in fires:
				dark = minf(dark, Vector2(f - c).length())
			if dark <= best or not WorldItems.tile_refusal(d, c, false).is_empty():
				continue
			for off: Vector2i in [Vector2i(-5, 1), Vector2i(5, 1), Vector2i(-4, 3), Vector2i(4, 3)] as Array[Vector2i]:
				var wall: Vector2i = _wall_near(d, c + off, c)
				if Movement.can_stand(d, _feet(c + off)) and TorchThrow.refusal(d, _feet(c + off), c).is_empty() and wall != TorchThrow.NOWHERE:
					best = dark
					out = [c + off, c, wall]
					break
	return out


func _wall_near(d: WorldData, from: Vector2i, c: Vector2i) -> Vector2i:
	for r: int in range(1, 4):
		for off: Vector2i in [Vector2i(0, -r), Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r)] as Array[Vector2i]:
			var far: Vector2i = TorchThrow.aimed(_feet(from), TorchThrow.middle(c + off))
			if far == c + off and not TorchThrow.refusal(d, _feet(from), far).is_empty():
				return far
	return TorchThrow.NOWHERE


static func _shift(down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = down
	Input.parse_input_event(e)


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(named: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/torch_%s.png" % [_out, named])
