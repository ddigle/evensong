extends SceneTree
## Films what the line over the hotbar says of a crop the local player looks at in the village's garden (Main.prompt_for, NamesKo.crop_grows): dry, just
## watered, with water enough to ripen, ripe. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/ripe_<day or dusk ..>_<dry | watered | enough | ripe>.png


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
	for i: int in 60:
		await physics_frame
	var d: WorldData = main.world.data
	var kind: Village.Kind = Village.kind_of(d)
	var soil: Array[Vector2i] = []
	for off: Vector2i in Village.layout(kind).soil:
		soil.append(off + Village.origin_for(d.size, kind))
	var c: Vector2i = Vector2i(-1, -1)
	for at: Vector2i in soil:
		var by: Vector2i = at + Vector2i.LEFT
		if c.x < 0 and d.in_bounds(by) and d.blocked_grid()[by.y * d.size.x + by.x] == 0:
			c = at
	if c.x < 0:
		print("FILM no garden")
		quit(1)
		return
	var farm: Farm = main.farms[Config.MAP_SURFACE]
	for what: String in ["dry", "watered", "enough", "ripe"] as Array[String]:
		var stage: int = {"dry": 1, "watered": 1, "enough": 3, "ripe": Farming.RIPE_STAGE}[what]
		for at: Vector2i in soil:
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, at, Farming.Field.new(Farming.KIND_HEALING, stage).value()))
			farm.sync_cell(at)
			if what == "watered" or what == "enough":
				for e: EditLog.WorldEdit in farm.water(Arena.spawn_feet(at + Vector2i.LEFT), at).edits:
					main.world.apply_edit(e)
		main.player.teleport(Arena.spawn_feet(c + Vector2i.LEFT))
		main.player.aim_sector = Aim.Sector.EAST
		main.camera.follow()
		for i: int in 60:
			await physics_frame
		var name: String = "ripe_%s_%s" % [DayClock.PHASE_NAMES[main.day_clock.phase()], what]
		print("FILM %s: %s" % [name, " ".join(main.hud.prompt)])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	quit()
