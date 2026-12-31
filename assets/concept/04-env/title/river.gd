extends SceneTree
## The picture of the river village at night that lies behind the start menu (TitleBack.RIVER): the game's own, through its own turned look, without people and signs.
## Its lamps stand where TitleBack.RIVER_LIGHTS says: taken from elsewhere, those go with it. How: prompts.md.
const FROM_ALTAR: Vector2 = Vector2(-3, -4)  # of the picture: tiles to the right, tiles down


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	View3D.held = true
	main.first_dodge.knows = true
	main.camera.lead_on = false
	await _wait(200)
	main.player.local_input = false
	main.hud.canvas.visible = false
	for n: Node in View3D.live.find_children("*", "GPUParticles3D", true, false):
		(n as GPUParticles3D).visible = false  # they would hang still in the air
	main.player.teleport(main.world.data.altar_center_px() + MapCam.now.on_map(FROM_ALTAR) * Config.TILE)
	main.camera.follow()
	main.player.visible = false
	await _wait(90)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/river_turned.png" % OS.get_environment("OUT"))
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
