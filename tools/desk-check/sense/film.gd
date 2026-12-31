extends SceneTree
## The ore the earth dust shows (DustView.sense): at the places of a dungeon with the most of it about, one of them with the ore's rock south of the
## floor, one with it north; and where some is about but none of it in the picture (Dust.to_tell: the line says which way), as far in as he needs to walk
## there. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --test-no-spawns --test-no-creatures --start-map=dungeon
##   script|film.gd|--map=new --seed=8 --class=paladin --test-no-spawns --test-no-creatures --start-map=dungeon2
##   script|film.gd|--seed=8 --class=paladin --test-no-spawns --test-no-creatures --start-map=dungeon
## Pictures: OUT/sense_<new | old><map>_<north | south | away>.png, and each again 0.3 s later (_b). A _ma after the map: --look=ma.
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while View3D.live == null and not blind:
		await process_frame
	await _wait(30 if blind else 200)
	_main.player.local_input = false
	var tag: String = "%s%d%s" % ["new" if OS.get_cmdline_user_args().has("--map=new") else "old", _main.current_map, "_ma" if MapCam.now.turns != 0 else ""]
	for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.ZERO] as Array[Vector2i]:
		_main.player.teleport(_place(side) if side != Vector2i.ZERO else _bare_place())
		_main.camera.follow()
		await _wait(60)
		_main.sense_ore()
		print("SENSE %s %s: %d, %s" % [tag, side, _main.current_world().dust_view.sensed.size(), ", ".join(Array(_main.hud._note_texts).filter(func(t: String) -> bool: return t.contains("광석")))])
		for i: int in 2:
			await _wait(18)
			if not blind:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/sense_%s_%s%s.png" % [out, tag, "north" if side == Vector2i.UP else "south" if side == Vector2i.DOWN else "away", "" if i == 0 else "_b"])
	quit()


## The free place with the most ore within six tiles on that side of it.
func _place(side: Vector2i) -> Vector2:
	var d: WorldData = _main.current_world().data
	var ores: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			if Walls.ore_at(d, Vector2i(x, y)) != Walls.ORE_NONE:
				ores.append(Vector2i(x, y))
	var best: Vector2 = _main.player.sim_position
	var most: int = 0
	for ore: Vector2i in ores:
		for far: int in [1, 2, 3]:
			var c: Vector2i = ore - side * far
			var feet: Vector2 = Vector2(c * Config.TILE) + Vector2(8.0, 12.0)
			if not d.in_bounds(c) or not Movement.can_stand(d, feet):
				continue
			var n: int = 0
			for o: Vector2i in ores:
				var by: Vector2i = o - c
				if by.length_squared() <= 36 and signi(by.y) == side.y:
					n += 1
			if n > most:
				most = n
				best = feet
	return best


## The free place with the most ore the dust shows, the nearest of it ten tiles off: in the turned look that is out of the picture on most sides.
func _bare_place() -> Vector2:
	var d: WorldData = _main.current_world().data
	var best: Vector2 = _main.player.sim_position
	var most: int = 0
	for y: int in range(2, d.size.y - 2):
		for x: int in range(2, d.size.x - 2):
			var feet: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if not Movement.can_stand(d, feet):
				continue
			var ores: Array[Vector2i] = Dust.ores_near(d, feet)
			if ores.size() > most and ores.all(func(c: Vector2i) -> bool: return Dust.middle_of(c).distance_to(feet) >= 10.0 * Config.TILE):
				most = ores.size()
				best = feet
	return best


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
