extends SceneTree
## Films the local player picking wild things off the ground: a herb, a mushroom, a stone, each the nearest to him (Debris3D.PICKED, Takes3D), and a
## ripe herb of a field cut beside him. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/pick_<village>_<thing>[_light_<--test-bits>]_<ticks since it was picked>.png, and beside it _x5.png: the place alone, five times as large
const AGES: PackedInt32Array = [-1, 2, 6, 12, 20, 32]
const KINS: Array[StringName] = [&"wild", &"mushroom", &"stone", &"field"]
## The place in the large picture: so many of the window's px about it.
const PLACE: Vector2i = Vector2i(220, 200)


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
	var o: CliOptions = CliOptions.current()
	var how: String = "_light_%.2f_%.1f" % [o.test_bits_light, o.test_bits_size] if o.test_bits_light >= 0.0 else ""
	for kin: StringName in KINS:
		var c: Vector2i = _nearest(main, kin if kin != &"field" else KINS[0])
		if c.x < 0:
			print("FILM no %s" % kin)
			continue
		var id: StringName = WorldItems.gatherable_at(main.world.data, c)
		if kin == &"field":  # on the next herb's tile
			id = kin
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL))
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value()))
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
					if kin == &"field":
						main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_NONE, 0).value()))
					else:
						main.pick_up()
				await physics_frame
				age += 1
			if not blind:
				await RenderingServer.frame_post_draw
				var name: String = "pick_%s_%s%s_%02d" % [village, id, how, at]
				shots[name] = root.get_texture().get_image()
				var view: View3D = View3D.live
				var on: Vector2 = view.cam.unproject_position(view.ground.at((Vector2(c) + Vector2(0.5, 0.0)) * Config.TILE))
				on *= Vector2(shots[name].get_size()) / root.get_visible_rect().size  # the camera speaks of the game's px, the picture has the window's
				var part: Rect2i = Rect2i(Vector2i(on) - PLACE / 2, PLACE).intersection(Rect2i(Vector2i.ZERO, shots[name].get_size()))
				if part.has_area():
					var near: Image = shots[name].get_region(part)
					near.resize(part.size.x * 5, part.size.y * 5, Image.INTERPOLATE_NEAREST)
					shots[name + "_x5"] = near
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
