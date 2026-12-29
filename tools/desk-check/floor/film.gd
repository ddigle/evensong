extends SceneTree
## The floors of the second wide dungeon's rooms (DeepSpots, DeepLaid), with nobody there and then with three heretics about to strike and a pool. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --test-no-spawns --test-no-creatures --time=day
## Pictures: OUT/floor_<seed>_<room>.png, floor_<seed>_fight_<room>.png. Without the dungeon's art there are none.
const KINDS: Array[StringName] = [HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.FLAGELLANT]
const STAND: Array[Vector2] = [Vector2(74, -22), Vector2(-66, -30), Vector2(-30, 40)]
const POOL: Array[Vector2] = [Vector2(40, 44), Vector2(-14, 46), Vector2(70, 30), Vector2(-70, 34)]
const FIGHTS: int = 5


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or out.is_empty():
		await _wait(60)
		quit()
		return
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	var main: Main = current_scene
	View3D.held = true
	await _wait(150)
	main.hud.visible = false
	main.travel(Config.MAP_DUNGEON2)
	await _wait(120)
	if View3D.live.delve == null:
		print("FLOOR the dungeon's art is not in this build")
		quit()
		return
	var rooms: Array[Rect2i] = View3D.live.delve.plan.rooms
	var shots: Dictionary[String, Image] = {}
	for i: int in rooms.size():
		var spot: Vector2 = Arena.spawn_feet(rooms[i].get_center() + Vector2i(0, 1))
		await _stand(main, spot, [], 45)
		shots["%s/floor_%d_%02d.png" % [out, main.world.data.world_seed, i]] = await _shot()
		if i >= FIGHTS or i == View3D.live.delve.plan.boss_room:
			continue
		var a: Arena = main.arenas[main.current_map]
		var foes: Array[HereticSim] = []
		for k: int in KINDS.size():
			var h: HereticSim = a.spawn_heretic(spot + STAND[k], KINDS[k])
			h.attack_dir = -STAND[k].normalized()
			h.facing = RigData.Dir.WEST if STAND[k].x > 0.0 else RigData.Dir.EAST
			h.attack_at = spot + Vector2(22, -26)
			foes.append(h)
		for at: Vector2 in POOL:  # none lies in the light of a lamp
			if a.add_pool(spot + at, 20.0, 9000, 9000, 0, true):
				break
		await _stand(main, spot, foes, 50)
		shots["%s/floor_%d_fight_%02d.png" % [out, main.world.data.world_seed, i]] = await _shot()
		a.heretics.clear()
		a.pools.clear()
	for path: String in shots:
		shots[path].save_png(path)
	print("FLOOR done, ", rooms.size(), " rooms")
	quit()


func _stand(main: Main, spot: Vector2, foes: Array[HereticSim], frames: int) -> void:
	main.player.teleport(spot)
	main.camera.follow()
	if foes.is_empty():
		main.arenas[main.current_map].heretics.clear()
	for i: int in frames:
		main.player.vitals.hp = Config.PLAYER_HP_MAX
		for k: int in foes.size():
			foes[k].pos = spot + STAND[k]
			foes[k].state = HereticSim.State.ATTACK
			foes[k].state_ticks = int(foes[k].telegraph() * 0.62)
		await process_frame


func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
