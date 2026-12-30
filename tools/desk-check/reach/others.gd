extends SceneTree
## What else is about to hurt somewhere, outside a new dungeon, in the look of a flask's circle (film.gd): a bloated one that swells, one with the other trick (its
## pools round it), a leader's ring of fires, a pool that rises. For list.txt (--shot-name= starts the pictures' names). Pictures: OUT/<name>_<what>.png, two
## thirds through.
const MEADOW: Vector2i = Vector2i(60, 74)  # the river village's
const OLD: Vector2 = Vector2(-130, 260)  # from where an old map starts, out of the altar's light
const WHAT: Array[StringName] = [&"bloated", &"bloated_trick", &"fires", &"pool"]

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
	var at: Vector2 = Arena.spawn_feet(MEADOW) if MapCam.now == MapCam.LAND else p.position + OLD
	print("REACH stands %s" % Arena.terrain_can_stand(_main.worlds[_main.current_map].data, at))
	p.teleport(at)
	_main.camera.follow()
	for what: StringName in WHAT:
		a.heretics.clear()
		a.pools.clear()
		await _wait(40)
		if what == &"pool":
			a.add_pool(at + Vector2(10, 14), 16.0, 600, 60, 1, false, 60)
			await _wait(40)
			print("REACH pool %.2f" % a.pools[0].risen())
		else:
			var h: HereticSim = a.spawn_heretic(at + Vector2(34, 10), HereticSim.FIREBOMB if what == &"fires" else HereticSim.BLOATED, what != &"bloated")
			for t: int in 30:
				h.pos = at + Vector2(34, 10)
				h.trick = what != &"bloated"
				h.ring = what == &"fires"
				h.state = HereticSim.State.ATTACK
				h.state_ticks = int(h.telegraph() * 0.66)
				p.vitals.reset()
				await physics_frame
			_main.combat_views[_main.current_map].heretics[h.id].modulate.a = 1.0
			print("REACH %s %d circles" % [what, HereticKindsView.reaches(a).size()])
		await _look(what)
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
