extends SceneTree
## The mark of what is aimed at in the turned look (--look=ma, AimMark3D): the tip six ways, a hoe's tile on level ground and a slope, a pickaxe by walls
## and rock, a torch to be thrown and where it may not go. OUT/<where>_<what>.png.
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	var p: Player = _main.player
	var bag: Dictionary[StringName, int] = {&"holy_light": 1, &"hoe": 1, &"axe": 1, &"pickaxe": 1, &"log": 9, TorchThrow.TORCH: 3}
	for id: StringName in bag:
		if _slot(id) < 0:
			p.inventory.add(id, bag[id])
	_hold(&"holy_light")
	await _at("town", Vector2i(69, 53), 500)
	for way: int in [0, 3, 6, 10, 12, 15]:
		_aim(way)
		await _shot("town_%02d" % way)
	_hold(&"hoe")
	for s: int in 8:
		p.test_aim = Vector2(Aim.SECTOR_OFFSETS[s]) * 16.0
		if s % 3 == 0:
			await _shot("town_hoe_%d" % s)
	await _at("grass", Vector2i(60, 74), 60)
	p.test_aim = Vector2(16, 16)
	await _shot("grass_hoe")
	await _at("slope", Vector2i(44, 42), 60)
	for s: int in [0, 2, 5]:
		p.test_aim = Vector2(Aim.SECTOR_OFFSETS[s]) * 16.0
		await _shot("slope_hoe_%d" % s)
	_hold(&"pickaxe")
	await _built("built_pick")
	_hold(TorchThrow.TORCH)
	_shift(true)
	for row: Array in [["torch_far", Vector2(56, 0)], ["torch_wall", Vector2(16, 0)]]:
		var what: String = row[0]
		var to: Vector2 = row[1]
		p.test_aim = to
		await _shot(what)
	_shift(false)
	_main.travel(Config.MAP_DUNGEON)
	await _wait(400)
	await _shot("cave_still")
	var d: WorldData = p.data
	_hold(&"pickaxe")
	var on: Vector2i = Aim.feet_cell(p.sim_position)
	for s: int in 8:
		var best: Vector2i = Vector2i(-1, -1)
		for y: int in range(-22, 23):
			for x: int in range(-22, 23):
				var c: Vector2i = on + Vector2i(x, y)
				if absi(x) + absi(y) < 9 or not d.in_bounds(c) or not Arena.terrain_can_stand(d, Arena.spawn_feet(c)):
					continue
				if Combat.is_mining_swing(d, &"pickaxe", c + Aim.SECTOR_OFFSETS[s]) and (best.x < 0 or on.distance_squared_to(c) < on.distance_squared_to(best)):
					best = c
		if best.x >= 0:
			p.teleport(Arena.spawn_feet(best))
			p.test_aim = Vector2(Aim.SECTOR_OFFSETS[s]) * 16.0
			print("EVENSONG_FILM rock %d at %s" % [s, best])
			await _shot("rock_%d" % s, 90)
	print("EVENSONG_FILM done")
	quit()


func _shift(down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = down
	Input.parse_input_event(e)


## Beside a wall he built.
func _built(name: String) -> void:
	var p: Player = _main.player
	p.teleport(Arena.spawn_feet(Vector2i(70, 55)))
	for s: int in [0, 5]:
		p.test_aim = Vector2(Aim.SECTOR_OFFSETS[s]) * 16.0
		await _shot("%s_%d" % [name, s], 90)


func _slot(id: StringName) -> int:
	for i: int in _main.player.inventory.hotbar_size:
		var s: ItemStack = _main.player.inventory.stack_at(i)
		if s != null and Gear.base(s.id) == id:
			return i
	return -1


func _hold(id: StringName) -> void:
	print("EVENSONG_FILM holds %s at %d" % [id, _slot(id)])
	_main.player.inventory.select(_slot(id))


## So that the tip goes way `way` of the sixteen on the picture.
func _aim(way: int) -> void:
	var p: Player = _main.player
	var on: Vector2 = MapCam.now.on_map(Ground3D.over_ground(Vector2.from_angle(way * TAU / 16.0) * 40.0))
	p.test_aim = Combat.aim_origin(p.sim_position) - p.sim_position + on


func _at(name: String, c: Vector2i, ticks: int) -> void:
	print("EVENSONG_FILM %s stands %s" % [name, Arena.terrain_can_stand(_main.world.data, Arena.spawn_feet(c))])
	_main.player.teleport(Arena.spawn_feet(c))
	await _wait(ticks)


func _shot(name: String, ticks: int = 8) -> void:
	await _wait(ticks)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
