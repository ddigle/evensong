extends SceneTree
## Whether what lies on a wide dungeon's floor is seen wherever it is: pools, then burning ground, beside the player in every room of both, each looked for in
## the picture where it should be. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --test-no-spawns --test-no-creatures --time=day
## Prints POOLS lines: those not seen, and how many were. Pictures of the first few not seen: OUT/unseen_<pools|fires>_<map>_<room>.png. Without the dungeon's
## art there are none.
const BESIDE: Array[Vector2] = [Vector2(-52, -8), Vector2(52, -8), Vector2(0, 40)]
const NEAR: int = 34  # px of the picture round the pool's middle that are compared
const ENOUGH: int = 200  # px that must be others with the pool there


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
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
		main.travel(map)
		await _wait(120)
		if View3D.live.delve == null:
			print("POOLS the dungeon's art is not in this build")
			break
		for fires: bool in [false, true]:
			await _map(main, out, fires)
	quit()


func _map(main: Main, out: String, fires: bool) -> void:
	var a: Arena = main.arenas[main.current_map]
	var what: String = "fires" if fires else "pools"
	var rooms: Array[Rect2i] = View3D.live.delve.plan.rooms
	var seen: int = 0
	var all: int = 0
	var kept: int = 0
	for i: int in rooms.size():
		var spot: Vector2 = Arena.spawn_feet(rooms[i].get_center() + Vector2i(0, 1))
		a.pools.clear()
		a.fires.clear()
		await _stand(main, a, spot, 40)
		var bare: Image = await _shot()
		var laid: Array[Vector2] = []
		for off: Vector2 in BESIDE:
			if a.add_pool(spot + off, 20.0, 90000, 90000, 0):
				laid.append(spot + off)
		if fires:
			a.fires.assign(a.pools)
			a.pools.clear()
		await _stand(main, a, spot, 6)
		var with: Image = await _shot()
		var gone: PackedStringArray = []
		for p: Vector2 in laid:
			all += 1
			var at: Vector2 = View3D.live.cam.unproject_position(View3D.live.ground.at(p)) * with.get_width() / root.get_visible_rect().size.x
			if _others(bare, with, at) >= ENOUGH:
				seen += 1
			else:
				gone.append(str(p))
		if not gone.is_empty():
			print("POOLS map %d %s, room %d at %s: not seen %s" % [main.current_map, what, i, spot, ", ".join(gone)])
			if kept < 3:
				kept += 1
				with.save_png("%s/unseen_%s_%d_%02d.png" % [out, what, main.current_map, i])
	a.pools.clear()
	a.fires.clear()
	print("POOLS map %d: %d of %d %s seen" % [main.current_map, seen, all, what])


## How many px round `at` are clearly others in `b` than in `a`.
func _others(a: Image, b: Image, at: Vector2) -> int:
	var n: int = 0
	for y: int in range(maxi(int(at.y) - NEAR, 0), mini(int(at.y) + NEAR, a.get_height())):
		for x: int in range(maxi(int(at.x) - NEAR * 2, 0), mini(int(at.x) + NEAR * 2, a.get_width())):
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.45:
				n += 1
	return n


func _stand(main: Main, a: Arena, spot: Vector2, frames: int) -> void:
	main.player.teleport(spot)
	main.camera.follow()
	a.heretics.clear()
	for i: int in frames:
		main.player.vitals.hp = Config.PLAYER_HP_MAX
		await process_frame


func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
