extends SceneTree
## Films the local player picking wild things off the ground: a herb, a mushroom, a stone, each the nearest to him (Debris3D.PICKED, Takes3D). For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/pick_<village>_<thing>_<ticks since it was picked>.png
const AGES: PackedInt32Array = [-1, 2, 6, 12, 20, 32]
const KINS: Array[StringName] = [&"wild", &"mushroom", &"stone"]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	for i: int in 90:
		await physics_frame
	var village: String = str(Village.Kind.keys()[Village.kind_of(main.world.data)]).to_lower()
	for kin: StringName in KINS:
		var c: Vector2i = _nearest(main, kin)
		if c.x < 0:
			print("FILM no %s" % kin)
			continue
		var id: StringName = WorldItems.gatherable_at(main.world.data, c)
		main.player.teleport(Arena.spawn_feet(c + Vector2i.LEFT))
		main.player.aim_sector = Aim.Sector.EAST
		main.camera.follow()
		for i: int in 60:
			await physics_frame
		var shots: Dictionary[String, Image] = {}
		var age: int = -1
		for at: int in AGES:
			while age < at:
				if age == -1:
					main.pick_up()
				await physics_frame
				age += 1
			if not blind:
				await RenderingServer.frame_post_draw
				shots["pick_%s_%s_%02d" % [village, id, at]] = root.get_texture().get_image()
		print("FILM pick_%s_%s at %s taken=%s" % [village, id, c, main.world.data.get_value(WorldData.Layer.VEGETATION, c) == 0])
		for name: String in shots:
			shots[name].save_png("%s/%s.png" % [out, name])
	quit()


## The nearest thing of family `kin` with room to stand west of it.
func _nearest(main: Main, kin: StringName) -> Vector2i:
	var d: WorldData = main.world.data
	var best: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in WorldItems.gatherable_cells(d):
		if WildGrowth.family(WorldItems.gatherable_at(d, c)) != kin or Movement.is_blocked(d, c + Vector2i.LEFT) or Purify.is_corrupted(d, c):
			continue
		if best.x < 0 or c.distance_squared_to(d.altar_rect.position) < best.distance_squared_to(d.altar_rect.position):
			best = c
	return best
