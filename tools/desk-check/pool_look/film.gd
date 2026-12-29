extends SceneTree
## The corrupted's pools as they lie, small and an elite's, on four open floors of the second dungeon (seed 8: sick ground and clean),
## then both cleaned away. The first line needs a build with the new dungeon's art: without it the old floor would be taken for the new. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --test-no-spawns --test-no-creatures --time=day
##   script|film.gd|--seed=8 --class=paladin --test-no-spawns --test-no-creatures --time=day
## Pictures: OUT/pool_<new|old>_<room>_<0..3>.png (about a quarter of the loop between them, at 60 frames a second), pool_<new|old>_gone_<0..3>.png.
const SMALL: Vector2 = Vector2(-62, -6)
const LARGE: Vector2 = Vector2(66, -10)
const ROOMS: int = 4
const APART: int = 12  # frames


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
	var a: Arena = main.arenas[main.current_map]
	var which: String = "new" if a.data.size == DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2] else "old"
	if which == "new" and View3D.live.delve == null:
		print("POOL new: this build has no art of the new dungeon: nothing taken")
		quit()
		return
	var made: int = 0
	var last: Vector2 = Vector2.ZERO
	for y: int in range(4, a.data.size.y - 4):
		for x: int in range(6, a.data.size.x - 6):
			var spot: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if made >= ROOMS or spot.distance_to(last) < 260.0 or not _open(a, Vector2i(x, y)):
				continue
			a.pools.clear()
			if not a.add_pool(spot + SMALL, 20.0, 90000, 90000, 0) or not a.add_pool(spot + LARGE, 34.0, 90000, 90000, 0):
				continue
			last = spot
			await _stand(main, a, spot, 50)
			for i: int in 4:
				await _stand(main, a, spot, APART)
				await _shot("%s/pool_%s_%d_%d.png" % [out, which, made, i])
			made += 1
	for p: Arena.Fire in a.pools.duplicate():
		a.add_burst(Arena.BurstKind.POOL_CLEAN, p.pos, p.radius, 0, 0)
	a.pools.clear()
	var gone: Array[Image] = []
	for i: int in 16:
		await RenderingServer.frame_post_draw
		if i % 4 == 2:
			gone.append(root.get_texture().get_image())
	for i: int in gone.size():
		gone[i].save_png("%s/pool_%s_gone_%d.png" % [out, which, i])
	print("POOL %s: %d places" % [which, made])
	quit()


## Floor all round `c`, as far as the pools reach.
func _open(a: Arena, c: Vector2i) -> bool:
	for y: int in range(-2, 2):
		for x: int in range(-5, 7):
			if Movement.is_blocked(a.data, c + Vector2i(x, y)):
				return false
	return true


func _stand(main: Main, a: Arena, spot: Vector2, frames: int) -> void:
	main.player.teleport(spot)
	main.camera.follow()
	a.heretics.clear()
	for i: int in frames:
		main.player.vitals.hp = Config.PLAYER_HP_MAX
		await process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
