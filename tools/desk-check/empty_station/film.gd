extends SceneTree
## An alchemy table opened before the first herb: no row in its window, and the card beside it says what is made there. For list.txt: OUT/empty.png.
const FIELD: Vector2i = Vector2i(60, 74)
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	await _wait(30)
	main.first_dodge.knows = true
	main.player.local_input = false
	main.player.teleport(Arena.spawn_feet(FIELD))
	var w: GameWorld = main.current_world()
	var on: Rect2i = Rect2i(FIELD + Vector2i(1, -2), WorldItems.FOOTPRINT_OF[WorldData.PLACEABLE_ALCHEMY])
	w.data.put_placeable(on, WorldData.PLACEABLE_ALCHEMY)
	for x: int in on.size.x:
		for y: int in on.size.y:
			w.fixtures.update_cell(on.position + Vector2i(x, y))
			w.decor.update_cell(on.position + Vector2i(x, y))
	await _wait(30 if _blind else 240)  # the picture comes up out of the dark at the start
	var at: Crafting.StationAt = Crafting.station_near(w.data, main.player.sim_position)
	if at == null:
		print("EVENSONG_FILM no table here")
		quit()
		return
	main.open_crafting(at)
	await _wait(20)
	var c: InfoCard.Content = main.hud.card_now()
	print("EVENSONG_FILM %s rows %d, card %s" % [at.kind, main.hud.crafting.recipes.size(), c.blocks if c != null else []])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out + "/empty.png")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
