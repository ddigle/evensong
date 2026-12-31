extends "res://tests/base_test.gd"
## ● R124, --look=ma (MapCam.MA): the ground turned by 45 degrees. The way from the picture to the map and back, that a card stands and is found where the
## camera sees it, that the picture is in whole dots with the player's feet on one, and that a game without the flag has none of it.

const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i(1, -1), Vector2i.RIGHT, Vector2i(1, 1), Vector2i.DOWN, Vector2i(-1, 1), Vector2i.LEFT, Vector2i(-1, -1)]


func run() -> Array[String]:
	_check_ways()
	_check_flag()
	_check_before()
	_check_rock()
	_check_windows()
	Village.new_kind = Village.Kind.RIVER
	var was: Vector2i = tree.root.size
	tree.root.size = Config.WINDOW_SIZE
	for turned: bool in [true, false] as Array[bool]:
		await _check_game(turned)
	Village.new_kind = Village.Kind.NONE
	MapCam.asked = false
	tree.root.size = was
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
	for wrong: String in ["--look=fa", "--look=", "--look=old --join=127.0.0.1", "--look=ma --join=127.0.0.1"] as Array[String]:
		check(not CliOptions.parse(wrong.split(" ")).errors.is_empty(), "%s is refused" % wrong)
	check(CliOptions.parse(PackedStringArray(["--look=ma", "--host"])).errors.is_empty(), "a host's is everyone's (test_net_look)")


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
			plan.turned = look.turns != 0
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
	var deep: WorldData = DungeonGen.generate(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON])
	for turned: bool in [true, false] as Array[bool]:
		MapCam.asked = turned
		check_eq(DeepPlan.new(deep, null, DeepPlan.Buried.new()).turned, turned, "a dungeon that is built ahead goes by its own map's camera")
	MapCam.asked = false


## The screen's layout fills the window's height as well as the flat game's would, the finer one wherever both do.
func _check_windows() -> void:
	var was: Vector2i = MapCam.window
	for row: Array in [[1920, 1080, true], [2560, 1440, true], [3840, 2160, true], [1280, 720, true], [1920, 1200, true], [2560, 1600, true], [1440, 810, false], [960, 540, false], [480, 270, false]]:
		var wide: int = row[0]
		var high: int = row[1]
		var fine: bool = row[2]
		MapCam.window = Vector2i(wide, high)
		check_eq(MapCam.MA.screen(), MapCam.SCREEN if fine else Config.VIEW_SIZE, "a window of %s" % MapCam.window)
		check_eq(MapCam.LAND.screen(), Config.VIEW_SIZE, "the straight look in one of %s" % MapCam.window)
		var times: int = mini(MapCam.window.x / MapCam.MA.screen().x, MapCam.window.y / MapCam.MA.screen().y)
		check(times * MapCam.MA.screen().y >= MapCam.window.y * 0.9, "%s: no black bars worth a word" % MapCam.window)
	MapCam.window = was


func _check_game(turned: bool) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--test-no-spawns", "--look=ma" if turned else "--look=old"]))
	add_node(main)
	await await_frames(2)
	main.camera.lead_on = false
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	if turned:
		_check_wood(main, view)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON]:
		if map != main.current_map:
			main.travel(map)
			await await_frames(3)
		check(MapCam.now == (MapCam.MA if turned else MapCam.LAND if map == Config.MAP_SURFACE else MapCam.CAVE), "map %d through its camera" % map)
		check_eq(tree.root.content_scale_size, Vector2i(640, 360) if turned else Config.VIEW_SIZE, "map %d: the screen's layout" % map)
		await _check_cards(main, view, "map %d%s" % [map, ", turned" if turned else ""])
		if map == Config.MAP_SURFACE:
			await _check_fine(main, view, "turned" if turned else "straight")
		await _check_sack(main, view, "map %d%s" % [map, ", turned" if turned else ""])
		await _check_down(main, view, "map %d%s" % [map, ", turned" if turned else ""])
	main.get_parent().remove_child(main)
	main.free()
	check(MapCam.now == MapCam.OLD and tree.root.scaling_3d_scale == 1.0 and tree.root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "closed: all given back")
	check_eq(tree.root.content_scale_size, Config.VIEW_SIZE, "closed: the screen's layout too")


## The lamp of a friend who lies there (FriendMarks) hangs right over their bar, or their name, in either look: it covers neither, wherever in the picture they are.
func _check_down(main: Main, view: View3D, where: String) -> void:
	var a: Player = main.add_ally("archer", false)
	if a.get_parent() != main.current_world().entities:
		a.reparent(main.current_world().entities)
	a.set_world(main.current_world().data, main.player.sim_position + Vector2(20, 12))
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	var bar: Cards3D.Card = null
	for i: int in 120:  # a drawn frame may have no tick in it
		await await_frames(1)
		for c: Cards3D.Card in view.cards._over:
			bar = c if c.node.name.begins_with("DownBar_") else bar
		if bar != null and main.hud.friend_marks.friends.has(a):
			break
	if check(bar != null and a.vitals.life == Vitals.Life.DOWN and main.hud.friend_marks.friends.has(a), "%s: a friend is down, with a bar and a mark" % where):
		var screen: Vector2 = view.get_viewport().get_visible_rect().size
		var marks: FriendMarks = main.hud.friend_marks
		marks.hung = view.hung
		var named: HeadName = HeadName.new()
		named.show_name("Nora", true)
		var most: float = 0.0
		for off: Vector2 in [Vector2.ZERO, Vector2(40, 24), Vector2(-50, 10), Vector2(10, -40)] as Array[Vector2]:
			var at: Vector2 = main.player.position + off
			bar.node.position = at
			a.position = at
			a.head_name = null
			var top: Vector2 = _seen_at(view, at + view.cards.over(bar.node, bar.high, 90.0).origin + Vector2(0.0, CombatView.DOWN_BAR_Y - 1))
			most = maxf(most, top.distance_to(marks.top_of(a)))
			var mark: Vector2 = FriendMarks.over(marks.top_of(a), screen)
			var free: float = top.y - mark.y - FriendMarks.TIP
			check(free >= 1.0 and free <= 3.0 and absf(mark.x - top.x) <= 1.0, "%s: %s of the player, right over the bar (%s, %s)" % [where, off, mark, top])
			a.head_name = named
			var hangs: Vector2 = at - view.cards.up_of(at, Cards3D.head())  # as Cards3D has it
			most = maxf(most, _seen_at(view, hangs + Vector2(0.0, HeadName.TOP_Y + named.position.y)).distance_to(marks.top_of(a)))
			check(_seen_at(view, hangs + Vector2(0.0, HeadName.BARE_BOTTOM)).y <= top.y and marks.top_of(a).y < top.y - UiText.LINE / 2.0, "%s: %s of the player, over their name, which is over the bar" % [where, off])
		check(most < 0.1, "%s: the bar and the name are where they are taken to be (%.2f px off)" % [where, most])
		a.head_name = null
		named.free()
	main.allies.erase(a)
	a.queue_free()
	await await_frames(2)


## Where in the picture `p` of what is drawn over all is seen.
static func _seen_at(view: View3D, p: Vector2) -> Vector2:
	return view.cam.unproject_position(view.cards.lies(p) + view.position)


## The glint of a dead one's sack is seen in its mouth, and in the flat game it is back on the picture's knot.
func _check_sack(main: Main, view: View3D, where: String) -> void:
	var c: Vector2i = Vector2i(main.player.position / Config.TILE) + Vector2i(1, 0)
	var had: int = view.world.data.get_value(WorldData.Layer.PLACEABLE, c)
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_BAG))
	var node: Node2D = view.world.fixtures.nodes[c]
	var glint: Sprite2D = node.get_node(^"Glint") as Sprite2D
	var flat: Vector2 = glint.position
	await await_frames(2)
	var card: Cards3D.Card = view.cards._of[node]
	var box: AABB = card.body.mesh.get_aabb()
	var mouth: Vector3 = card.body.global_transform * (box.position + box.size * Vector3(0.5, 1.0, 0.5))
	var at: Vector2 = (glint.position + glint.texture.get_size() / 2.0) * Vector2(1.0, -1.0 / MapCam.now.rise) * Ground3D.PX
	var seen: Vector3 = view.ground.at(node.position) + MapCam.now.turned(Vector3(at.x, at.y, 0.0))
	var px: float = view.cam.unproject_position(mouth).distance_to(view.cam.unproject_position(mouth + MapCam.now.turned(Vector3.RIGHT) * Ground3D.PX))
	var off: float = view.cam.unproject_position(seen).distance_to(view.cam.unproject_position(mouth)) / px
	check(off < 1.5, "%s: the glint is on the sack's mouth (%.2f px off)" % [where, off])
	view.cards._body_parts(card, 1)
	check_eq(glint.position, flat, "%s: and as it was in the flat game" % where)
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, had))


## The trees past the map's edge hide nothing that lies on it: a line from the camera over any point of them meets the ground outside.
func _check_wood(main: Main, view: View3D) -> void:
	var map: Rect2 = main.world.map_rect_px().grow(-1.0)
	var down: Vector3 = MapCam.MA.turned(Vector3.BACK) / tan(MapCam.MA.angle)
	var sides: Array[int] = [0, 0]  # past the south's edge, and the east's
	var over: Array[Vector2] = []
	for tree: int in 10:
		var points: PackedVector3Array = Solids3D.mesh(StringName("tree_%d" % tree)).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for n: Node in view.get_children():
			if not n is MeshInstance3D or (n as MeshInstance3D).mesh != Solids3D.mesh(StringName("tree_%d" % tree)):
				continue
			var at: Vector3 = (n as MeshInstance3D).position
			var foot: Vector2 = Vector2(at.x, at.z) / Ground3D.PX
			if map.has_point(foot) or foot.y < map.end.y and foot.x < map.end.x:
				continue
			sides[int(foot.x > map.end.x)] += 1
			for i: int in range(0, points.size(), 7):
				var p: Vector3 = points[i] - down * points[i].y
				if map.has_point(foot + Vector2(p.x, p.z) / Ground3D.PX):
					over.append(foot)
					break
	check(sides[0] > 60 and sides[1] > 60 and over.is_empty(), "%s trees to the south and the east, %d hide a part of the map: %s" % [sides, over.size(), over.slice(0, 4)])


## A crop and a thing somebody dropped: in the turned look out of the fine sheets, dot for dot; in the straight one the flat game's own pictures.
func _check_fine(main: Main, view: View3D, where: String) -> void:
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.cell_of(main.player.position) + Vector2i(2, 1)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(1, 2, false, false, false).value()))
	w.data.drops[990002] = WorldData.Drop.new(990002, &"log", 1, 0, (c + Vector2i(1, 0)) * Config.TILE)
	w.items.update_drop(990002)
	await await_frames(3)
	var found: int = 0
	for card: Cards3D.Card in view.cards._plain:
		var s: Sprite2D = card.node as Sprite2D
		var crop: bool = s.region_enabled and s.texture == FieldView.crop_sheet(false) and Aim.cell_of(s.position - Vector2(0.0, 1.0)) == c
		if not crop and s.name != &"Drop_990002":
			continue
		found += 1
		var worn: Texture2D = (card.mesh.material_override as ShaderMaterial).get_shader_parameter(&"sheet")
		var turned: bool = MapCam.now.dotted
		check(worn == (s.texture if not turned else FinePlants.sheet() if crop else FineDrops.of(s.texture)), "%s: %s out of its own sheet" % [where, s.name])
		check(card.as_far == (-1.0 if turned else 0.0), "%s: %s dot for dot" % [where, s.name])
	check_eq(found, 2, "%s: the crop and the log have cards" % where)
	w.apply_edit(EditLog.WorldEdit.drop_remove(990002))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
	await await_frames(1)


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
		if own.cell >= 0:
			check(own.coarse == (MapCam.now.dotted and not own.tall), "%s: its picture's px are cut into the picture's dots" % where)
		if own.coarse:
			var foot: Vector3 = own.mesh.global_position
			var one: Vector2 = Vector2(view.cam.unproject_position(foot).distance_to(view.cam.unproject_position(foot + own.mesh.global_basis.x)) / own.box.size.x,
				view.cam.unproject_position(foot).distance_to(view.cam.unproject_position(foot + own.mesh.global_basis.y)) / own.box.size.y) * MapCam.dots / size.y
			check((one - Vector2.ONE * MapCam.DOTS_PX).length() < 0.15, "%s: each is so many of them wide and high (%s)" % [where, one])
	check((SkillVfx.look() == FixtureView.unshaded_material()) != MapCam.now.dotted, "%s: and those of a skill's strip" % where)
	check((view.cam.attributes == null and not view.lens.visible) or not MapCam.now.dotted, "%s: whole dots have no blur over them" % where)
	if MapCam.now.dotted:
		var marks: ShaderMaterial = view.aim_mark._mats[0]
		var names: ShaderMaterial = view._over.material_override
		check(marks.render_priority > 22 and names.render_priority > marks.render_priority, "%s: the marks on the ground are drawn after the shade of trees, and the names after them" % where)
		var on: Vector2 = view.cam.unproject_position(view.ground.at(view.cards.hero_at)) * MapCam.dots / size.y
		check((on - on.round()).length() < 0.05 or (on - on.floor() - Vector2(0.5, 0.5)).length() < 0.05, "%s: his feet are on a dot (%s)" % [where, on])
	main.process_mode = Node.PROCESS_MODE_INHERIT
