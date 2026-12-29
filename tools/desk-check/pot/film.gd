extends SceneTree
## The evening's pot (assets/concept/04-env/hd2d-props/src/pot.py) on the tile before the altar, with its fire over it: from the south, from beside it, and
## with somebody before it. The game does not hang it up yet: this script does. For list.txt, by dusk and by night in the villages:
##   script|film.gd|--map=new --seed=9 --time=dusk --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear --class=paladin
## Pictures: OUT/pot_<village>_<phase>_<0..2>.png
const FOOT: Vector2 = Vector2(24, 45)
const FIRE: Vector2 = Vector2(18, 34)
const FRAMES: int = 5
const FROM: Array[Vector2] = [Vector2(-34, 20), Vector2(40, 2), Vector2(4, 13)]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or out.is_empty():
		quit()
		return
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	var altar: Rect2i = main.world.data.altar_rect
	var pot: Node2D = Node2D.new()
	pot.name = "EveningPot"
	pot.position = Arena.spawn_feet(Vector2i(altar.position.x + altar.size.x / 2, altar.end.y)) + Vector2(-Config.TILE / 2.0 if altar.size.x % 2 == 0 else 0.0, 0.0)
	pot.add_child(_part("Sprite", "res://art/env/evening_pot_f01.png", -FOOT))
	var fire: Sprite2D = _part("Flame", "res://art/env/evening_pot_fire_f01.png", FIRE - FOOT)
	fire.hframes = FRAMES
	fire.material = FixtureView.unshaded_material()
	pot.add_child(fire)
	main.player.get_parent().add_child(pot)
	main.hud.visible = false
	var name: String = "%s_%s" % [str(Village.Kind.keys()[Village.kind_of(main.world.data)]).to_lower(), "night" if main.day_clock.night() else "dusk"]
	for i: int in FROM.size():
		main.player.teleport(pot.position + FROM[i])
		main.camera.follow()
		for f: int in 60:
			fire.frame = (f / 8) % (FRAMES - 1)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/pot_%s_%d.png" % [out, name, i])
	print("POT %s at %s, altar %s" % [name, pot.position, altar])
	quit()


func _part(called: String, path: String, at: Vector2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = called
	s.texture = load(path)
	s.centered = false
	s.position = at
	s.light_mask = Config.LIGHT_LAYER_ACTORS
	return s
