extends SceneTree
## The green south of the river village's plaza, bare and with six stations and chests on it. Whether its flowers are mown (game/tools/thin_town.gd) is the
## scene's own matter: for before and after it is to be run with a build before the tool and with one after it. For list.txt:
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=day --test-altar-tier=2
## Pictures: OUT/green_<sown | mown>_<day | night>_<bare | full>.png
const STAND: Vector2i = Vector2i(30, 27)
const THINGS: Dictionary[StringName, Vector2i] = {&"workbench": Vector2i(25, 26), &"storage_chest": Vector2i(27, 27), &"anvil": Vector2i(25, 28),
	&"alchemy_table": Vector2i(28, 28), &"relic_bench": Vector2i(25, 30), &"magic_circle": Vector2i(28, 30)}  # cells of the village


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	await _wait(260)
	main.hud.visible = false
	var d: WorldData = main.world.data
	var home: Vector2i = Village.origin_of(d)
	var p: Player = main.player
	p.sim_position = Arena.spawn_feet(home + STAND)
	p.tick_from = p.sim_position
	p.position = p.sim_position.round()
	main.camera.position = p.position
	View3D.held = true
	await _wait(50)
	var name: String = ""
	if not blind and ResourceLoader.exists(Town3D.SCENE):
		var scene: Node = (load(Town3D.SCENE) as PackedScene).instantiate()
		name = "%s_%s" % ["mown" if scene.has_meta(&"mown") else "sown", "night" if View3D.live._hour > 0.9 else "day"]
		scene.free()
	await _shot(name + "_bare")
	var stood: int = 0
	for id: StringName in THINGS:
		var c: Vector2i = home + THINGS[id]
		var hand: Inventory = Inventory.new()
		hand.add(id, 1)
		for by: Vector2i in DungeonGen.STEPS:
			var o: WorldItems.Outcome = WorldItems.place(d, Arena.spawn_feet(c + by), hand, 0, c)
			if not o.edits.is_empty():
				main._apply_offline(o, "place", c)
				stood += 1
				break
	await _wait(60)
	await _shot(name + "_full")
	print("FILM green %s: %d of %d stand" % [name, stood, THINGS.size()])
	quit()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/green_%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame
