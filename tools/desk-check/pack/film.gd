extends SceneTree
## Hounds in the second dungeon's tomb room: a dozen as the tomb brings them (those it hides him from wait: they look
## both ways and do not breathe as one), then those that find room to run down at the player from both sides, each looking where it goes. For list.txt:
##   script|film.gd|--map=new --class=paladin --test-room=tomb --test-no-creatures --weather=clear --test-no-spawns
##   script|film.gd|--class=paladin --test-room=tomb --test-no-creatures --weather=clear --test-no-spawns
## Pictures: OUT/<new|old>_wait_<0..2>.png, OUT/<new|old>_run_<0..7>.png. "new" is a build with the new dungeon's art.
const WAITING: int = 12
const BESIDE: Array[Vector2] = [Vector2(-90, 10), Vector2(-80, -10), Vector2(-70, 0)]
const FROM: Array[Vector2] = [Vector2(66, -120), Vector2(-40, -120), Vector2(40, -140), Vector2(-60, -100), Vector2(20, -110)]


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
	while main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var which: String = "new" if View3D.live.delve != null else "old"
	await _wait(main, 90)
	main.hud.visible = false
	if a.tomb == null:
		print("PACK %s: this world's second dungeon has no tomb" % which)
		quit()
		return
	a.heretics.clear()
	var here: Array[Player] = main.players_on(Config.MAP_DUNGEON2)
	while a.heretics.size() < WAITING:
		var at: Array[Vector2] = a.tomb._places(a, here, 2, false)
		if at.is_empty():
			break
		for feet: Vector2 in at:
			a.tomb._came(a, a.spawn_heretic(feet, HereticSim.HOUND), here)
	print("PACK %s: %d wait" % [which, a.heretics.size()])
	for i: int in 3:
		await _wait(main, 22)
		await _shot("%s/%s_wait_%d.png" % [out, which, i])
	a.heretics.clear()
	var me: Vector2 = main.player.sim_position
	for by: Vector2 in BESIDE:  # where the tomb does not hide him from them
		if Movement.can_stand(a.data, me + by):
			me += by
			break
	main.player.teleport(me)
	main.camera.follow()
	await _wait(main, 40)
	for by: Vector2 in FROM:
		if Movement.can_stand(a.data, me + by):
			a.spawn_heretic(me + by, HereticSim.HOUND)
	print("PACK %s: %d run" % [which, a.heretics.size()])
	for i: int in 8:
		await _wait(main, 6)
		await _shot("%s/%s_run_%d.png" % [out, which, i])
	quit()


func _wait(main: Main, ticks: int) -> void:
	for i: int in ticks:
		main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
