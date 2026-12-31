extends SceneTree
## Each class's row of skills as it stands in the game, its resource full: the icons under their keys' plates. The herbalist once more with a potion in
## the hand (without one the throw is dim). OUT/<class>.png, OUT/herbalist_potion.png


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	while main.world == null or main.world.data == null or main.folk == null:
		await physics_frame
	main.first_dodge.knows = true
	var p: Player = main.player
	p.local_input = false
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 5)
	await _shot(main, p.class_id())
	if p.class_id() == "herbalist":
		p.inventory.add(&"potion_healing", 1)
		for i: int in p.inventory.hotbar_size:
			if p.inventory.slots[i] != null and p.inventory.slots[i].id == &"potion_healing":
				p.inventory.select(i)
		assert(p.inventory.selected_stack().id == &"potion_healing")
		await _shot(main, "herbalist_potion")
	quit()


func _shot(main: Main, called: String) -> void:
	main.process_mode = Node.PROCESS_MODE_INHERIT
	for i: int in 240:
		await physics_frame
		main.player.skills.resource = 100
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.hud.canvas.queue_redraw()
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	print("EVENSONG_FILM %s, the row at %s of %s" % [called, Hud.skill_slot_origin(0, main.player.inventory.hotbar_size, main.hud.view_size()), main.hud.view_size()])
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), called])
