extends "res://tests/base_test.gd"
## ● R124, --look=ma (MapCam.MA): the ground turned by 45 degrees. The way from the picture to the map and back, that a card stands and is found where the
## camera sees it, that the picture is in whole dots with the player's feet on one, and that a game without the flag has none of it.

const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i(1, -1), Vector2i.RIGHT, Vector2i(1, 1), Vector2i.DOWN, Vector2i(-1, 1), Vector2i.LEFT, Vector2i(-1, -1)]


func run() -> Array[String]:
	_check_ways()
	_check_flag()
	_check_before()
	_check_rock()
	Village.new_kind = Village.Kind.RIVER
	for turned: bool in [true, false] as Array[bool]:
		await _check_game(turned)
	Village.new_kind = Village.Kind.NONE
	MapCam.asked = false
	return failures


func _check_ways() -> void:
	for cam: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.CAVE] as Array[MapCam]:
		check(cam.turns == 0 and not cam.dotted, "not turned")
		for way: Vector2i in WAYS:
			check(cam.key(way) == way and cam.on_map(way) == Vector2(way) and cam.in_picture(way) == Vector2(way) and cam.turned(Vector3(way.x, 0, way.y)) == Vector3(way.x, 0, way.y),
				"%s stays as it is" % way)
	var ma: MapCam = MapCam.MA
	check_eq([ma.key(Vector2i.ZERO), ma.key(Vector2i.UP), ma.key(Vector2i.RIGHT)], [Vector2i.ZERO, Vector2i(-1, -1), Vector2i(1, -1)], "up is the map's north-west, right its north-east")
	for way: Vector2i in WAYS:
		check(Vector2(ma.key(way)).normalized().is_equal_approx(ma.on_map(way).normalized()), "%s: the key goes where the stick goes" % way)
		check(ma.in_picture(ma.on_map(way)).is_equal_approx(way), "%s: there and back" % way)
	check(absf(ma.share - 0.1636) < 0.0002 or not is_equal_approx(MapCam.dots, 540.0), "a figure's share of the picture (%.4f)" % ma.share)
	var was: float = MapCam.dots
	for row: Vector2 in [Vector2(720, 720), Vector2(1080, 540), Vector2(1440, 720), Vector2(2160, 540)] as Array[Vector2]:
		MapCam.fit(row.x)
		check_eq(MapCam.dots, row.y, "a window %d high" % row.x)
	MapCam.fit(was)


func _check_flag() -> void:
	check(CliOptions.parse(PackedStringArray(["--look=ma"])).look == "ma" and CliOptions.parse(PackedStringArray()).look.is_empty(), "--look=ma")
	for wrong: String in ["--look=fa", "--look=", "--look=ma --host", "--look=ma --join=127.0.0.1"] as Array[String]:
		check(not CliOptions.parse(wrong.split(" ")).errors.is_empty(), "%s is refused" % wrong)


## Who stands behind what is told by the picture: with the ground turned, to the map's north-west of it.
func _check_before() -> void:
	var box: Rect2 = Rect2(-20.0, -48.0, 40.0, 48.0)  # a picture whose foot is at (0, 0)
	for look: MapCam in [MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.now = look
		for way: Vector2i in WAYS:
			var feet: Vector2 = look.on_map(Vector2(way)) * 12.0
			check_eq(VillageView.covers(box, 0.0, feet, 4.0), way.y < 0, "%d turns, %s of it in the picture" % [look.turns, way])
			check((Cards3D.before_boss(feet, Vector2.ZERO, null) > 0.0) == (way.y < 0), "%d turns, %s of a boss" % [look.turns, way])
	MapCam.now = MapCam.OLD


## No rock of a wide dungeon hides more than the first stones of a floor behind it, a room's corner neither (the arch of the stairs opens: gate.gdshaderinc).
func _check_rock() -> void:
	for look: MapCam in [MapCam.CAVE, MapCam.MA] as Array[MapCam]:
		MapCam.now = look
		var way: Vector2i = -look.key(Vector2i.UP)  # toward the camera
		var asked: int = 0
		var wrong: Array[Vector2i] = []
		for world_seed: int in [3, 8] as Array[int]:
			var plan: DeepPlan = DeepPlan.new(DungeonGen.generate(world_seed), null, DeepPlan.Buried.new())
			for y: int in plan.size.y:
				for x: int in plan.size.x:
					if plan.rock(x, y):
						continue
					for k: int in range(1, DeepPlan.MOST + 1):
						var c: Vector2i = Vector2i(x, y) + way * k
						if plan.rock(c.x, c.y) and not plan.by_the_arch(c.x, c.y):
							asked += 1
							var high: Vector2 = plan.high(c.x, c.y)
							if maxf(high.x, high.y) > DeepPlan.FIRST + k * DeepPlan.COURSE + 0.001:
								wrong.append(Vector2i(x, y))
		check(asked > 1000 and wrong.is_empty(), "%d turns: rock before %d of %d floors is too high: %s" % [look.turns, wrong.size(), asked, wrong.slice(0, 5)])
	MapCam.now = MapCam.OLD


func _check_game(turned: bool) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--test-no-spawns"] + (["--look=ma"] if turned else [])))
	add_node(main)
	await await_frames(2)
	main.camera.lead_on = false
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON]:
		if map != main.current_map:
			main.travel(map)
			await await_frames(3)
		check(MapCam.now == (MapCam.MA if turned else MapCam.LAND if map == Config.MAP_SURFACE else MapCam.CAVE), "map %d through its camera" % map)
		check_eq(tree.root.content_scale_size, Vector2i(640, 360) if turned else Config.VIEW_SIZE, "map %d: the screen's layout" % map)
		await _check_cards(main, view, "map %d%s" % [map, ", turned" if turned else ""])
	main.get_parent().remove_child(main)
	main.free()
	check(MapCam.now == MapCam.OLD and tree.root.scaling_3d_scale == 1.0 and tree.root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "closed: all given back")
	check_eq(tree.root.content_scale_size, Config.VIEW_SIZE, "closed: the screen's layout too")


## Cards3D reckons by itself where a place is seen; the camera must say the same. A card's breadth lies along the picture's.
func _check_cards(main: Main, view: View3D, where: String) -> void:
	main.process_mode = Node.PROCESS_MODE_DISABLED
	view._off = Vector2.INF
	view._follow(1.0)
	var size: Vector2 = view.get_viewport().get_visible_rect().size
	var feet: Vector2 = main.player.position
	var worst: float = 0.0
	for off: Vector2 in [Vector2.ZERO, Vector2(60, 0), Vector2(0, 40), Vector2(-45, -30), Vector2(30, -50)] as Array[Vector2]:
		var at: Vector3 = view.ground.at(feet + off, 12.0)
		worst = maxf(worst, view.cards._drawn_on(at, size).distance_to(view.cam.unproject_position(at + view.position)))
	check(worst < 0.5, "%s: a place is seen where the cards take it to be (%.2f px off)" % [where, worst])
	var own: Cards3D.Card = null
	for c: Cards3D.Card in view.cards._alive:
		own = c if c.node == main.player else own
	if check(own != null, "%s: the player has a card" % where):
		var along: Vector3 = own.mesh.global_basis.x.normalized()
		check(absf(along.dot(view.cam.global_basis.x) - 1.0) < 0.001, "%s: his card faces the camera (%s)" % [where, along])
	check((view.cam.attributes == null and not view.lens.visible) or not MapCam.now.dotted, "%s: whole dots have no blur over them" % where)
	if MapCam.now.dotted:
		var on: Vector2 = view.cam.unproject_position(view.ground.at(view.cards.hero_at)) * MapCam.dots / size.y
		check((on - on.round()).length() < 0.05 or (on - on.floor() - Vector2(0.5, 0.5)).length() < 0.05, "%s: his feet are on a dot (%s)" % [where, on])
	main.process_mode = Node.PROCESS_MODE_INHERIT
