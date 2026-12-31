extends SceneTree
## What lies dropped before the player, whose tiers are to be told apart (FineDrops): a sword, a bow, an ingot and an ore, each of the three tiers beside each
## other. For list.txt:
##   script|film.gd|--look=ma --map=new --class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=day --shot-name=day    (and by night, and in the dungeon)
## Pictures: OUT/tiers_<name>.png and its middle, twice as large, OUT/tiers_<name>_near.png; where each lies on stdout.
const THINGS: Array[StringName] = [&"sword", &"sword_t1", &"sword_t2", &"bow", &"bow_t1", &"bow_t2", &"ingot_copper", &"ingot_iron", &"ingot_silver",
	&"ore_copper", &"ore_iron", &"ore_silver"]

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	await _wait(150)
	var world: GameWorld = main.current_world()
	var name: String = "day"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot-name="):
			name = a.trim_prefix("--shot-name=")
	var right: Vector2i = Vector2i(MapCam.now.on_map(Vector2.RIGHT).sign())  # from tile to tile, as the picture has it: along its corners where the ground is turned
	var down: Vector2i = Vector2i(MapCam.now.on_map(Vector2.DOWN).sign())
	var on: Array[Vector2i] = [Vector2i.ZERO]  # from his tile: his own, and two rows of two kinds, one on either side of him
	for i: int in THINGS.size():
		on.append(right * (i % 6 - (3 if i % 6 < 3 else 2)) + down * (i / 6 * 2 - 1))  # none behind him
	var from: Vector2i = Vector2i((main.player.sim_position / Config.TILE).floor())
	var feet: Vector2i = from
	var best: float = INF
	for i: int in 61 * 61:  # the nearest place where all of it lies on open ground
		var c: Vector2i = from + Vector2i(i % 61 - 30, i / 61 - 30)
		if from.distance_squared_to(c) < best and on.all(func(by: Vector2i) -> bool: return Movement.can_stand(world.data, _middle(c + by))):
			best = from.distance_squared_to(c)
			feet = c
	main.player.teleport(_middle(feet))
	main.camera.follow()
	for i: int in THINGS.size():
		world.apply_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(world.data.new_drop_id(), THINGS[i], 1, 0, Vector2i(_middle(feet + on[i + 1])))))
	print("FILM tiers %s: he stands on %s, %.1f tiles off, all on open ground %s" % [name, feet, sqrt(best), best < INF])
	await _wait(90)
	print("FILM tiers %s: %d lie there" % [name, world.data.drops.size()])
	if not _blind:
		main.hud.visible = false
		await _wait(4)
		await RenderingServer.frame_post_draw
		var im: Image = root.get_texture().get_image()
		im.save_png("%s/tiers_%s.png" % [_out, name])
		var part: Vector2i = im.get_size() * 3 / 5
		var near: Image = im.get_region(Rect2i((im.get_size() - part) / 2, part))
		near.resize(part.x * 2, part.y * 2, Image.INTERPOLATE_NEAREST)
		near.save_png("%s/tiers_%s_near.png" % [_out, name])
	quit()


func _middle(c: Vector2i) -> Vector2:
	return Vector2(c * Config.TILE) + Vector2.ONE * Config.TILE / 2.0


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
