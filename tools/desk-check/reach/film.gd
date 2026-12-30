extends SceneTree
## A firebomb's flask, outside a new dungeon: does the ground say where it burns, and how soon? For list.txt (--shot-name= starts the pictures' names).
## Pictures: OUT/<name>_<place>_<wind | fly>.png: half through the wind-up, and in the air.
const CELLS: Array[Vector2i] = [Vector2i(60, 74), Vector2i(76, 68), Vector2i(60, 44)]  # the river village's meadow, its road, by its altar
const OLD: Array[Vector2] = [Vector2(-130, 260), Vector2(70, 260)]  # from where an old map starts, out of the altar's light

var _main: Main
var _name: String = "reach"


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
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.local_input = false
	await _wait(120)
	var a: Arena = _main.arenas[_main.current_map]
	var places: Array[Vector2] = []
	if MapCam.now == MapCam.LAND:
		for c: Vector2i in CELLS:
			places.append(Arena.spawn_feet(c))
	else:
		for by: Vector2 in OLD:
			places.append(p.position + by)
	for k: int in places.size():
		var at: Vector2 = places[k]
		print("REACH %d stands %s" % [k, Arena.terrain_can_stand(_main.worlds[_main.current_map].data, at)])
		p.teleport(at)
		_main.camera.follow()
		a.heretics.clear()
		a.bombs.clear()
		await _wait(40)
		var h: HereticSim = a.spawn_heretic(at + Vector2(84, -26), HereticSim.FIREBOMB)
		for t: int in 30:
			h.pos = at + Vector2(84, -26)
			h.state = HereticSim.State.ATTACK
			h.state_ticks = int(h.telegraph() * 0.55)
			h.attack_at = at + Vector2(6, 2)
			p.vitals.reset()
			await physics_frame
		_main.combat_views[_main.current_map].heretics[h.id].modulate.a = 1.0
		await _look("%d_wind" % k)
		h.state = HereticSim.State.CHASE
		h.cooldown = 600
		a._throw_bomb(h, at + Vector2(6, 2))
		await _wait(14)
		await _look("%d_fly" % k)
	quit()


func _look(what: String) -> void:
	_main.set_physics_process(false)
	_main.player.set_physics_process(false)
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _name, what])
	_main.set_physics_process(true)
	_main.player.set_physics_process(true)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
