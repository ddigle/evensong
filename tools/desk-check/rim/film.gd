extends SceneTree
## Where the altar's safe light ends on the river village's land (town/laid.gdshader): on the painted earth and grass beside the altar, on the way, and on soil that
## was tilled across its edge. For list.txt:
##   script|film.gd|--map=new --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=night
## Pictures: OUT/rim_<earth | way | grass | soil>.png.
const PLACES: Dictionary[String, Vector2] = {"earth": Vector2(1.0, 0.15), "way": Vector2(-0.15, 1.0), "grass": Vector2(-0.8, 0.6), "soil": Vector2(-0.55, 0.85)}  # from the altar


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or out.is_empty():
		await _wait(60)
		quit()
		return
	while not current_scene is Main or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	View3D.held = true
	await _wait(260)
	if View3D.live.town == null:
		print("RIM the village's art is not in this build")
		quit()
		return
	main.hud.visible = false
	main.set_physics_process(false)
	var zone: SafeZone = main.world.safe_zone
	for name: String in PLACES:
		var at: Vector2 = zone.center + PLACES[name].normalized() * zone.radius
		if name == "soil":
			for y: int in range(-3, 4):
				for x: int in range(-4, 5):
					main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, Vector2i(at / Config.TILE) + Vector2i(x, y), Terrain.SOIL))
		var stand: Vector2 = at + Vector2(-64.0, 0.0)
		main.player.sim_position = stand
		main.player.tick_from = stand
		main.player.position = stand
		main.camera.position = at
		await _wait(60)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/rim_%s.png" % [out, name])
	print("RIM done, the zone is %s, %.0f px" % [zone.center, zone.radius])
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
