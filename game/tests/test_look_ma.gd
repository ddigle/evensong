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
	for turned: bool in [true, false] as Array[bool]:
		_check_corners(turned, 3)
	_check_corners(true, 4)  # an east wall climbs to one of its corners
	_check_places()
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
	for row: Vector3 in [Vector3(1280, 720, 540), Vector3(1440, 810, 540), Vector3(1920, 1080, 540), Vector3(2560, 1440, 540), Vector3(3440, 1440, 540), Vector3(2880, 1920, 640),
			Vector3(1280, 1024, 768)] as Array[Vector3]:
		MapCam.fit(Vector2(row.x, row.y))
		check(is_equal_approx(MapCam.dots, row.z), "a window of %dx%d: %.1f lines of dots" % [row.x, row.y, MapCam.dots])
		MapCam.larger = MapCam.LARGER
		MapCam.fit(Vector2(row.x, row.y))
		check(is_equal_approx(MapCam.dots, row.z / MapCam.LARGER), "and on the last step %.1f" % MapCam.dots)
		MapCam.larger = 1.0
	MapCam.fit(MapCam.PICTURE)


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
		_check_rock_goes_on(look.turns != 0)
	_check_rock_closed()
	MapCam.now = MapCam.OLD
	var deep: WorldData = DungeonGen.generate(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON])
	for turned: bool in [true, false] as Array[bool]:
		MapCam.asked = turned
		check_eq(DeepPlan.new(deep, null, DeepPlan.Buried.new()).turned, turned, "a dungeon that is built ahead goes by its own map's camera")
	MapCam.asked = false


## Seen over its corner no tile of the rock stands upright over the one beside it inside the rock, none got higher, and a wall's own edge stays where its stones go.
## As the older looks see it every tile is as it was.
func _check_rock_goes_on(turned: bool) -> void:
	var plan: DeepPlan = DeepPlan.new(DungeonGen.generate(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]), null, DeepPlan.Buried.new())
	plan.turned = turned
	var wrong: Array[Vector2i] = []
	var moved: int = 0
	for y: int in plan.size.y:
		for x: int in plan.size.x:
			if not plan.rock(x, y):
				continue
			var own: Vector2 = plan.high(x, y)
			var its: Vector4 = plan.tops(x, y)
			for k: int in 4:
				var at: Vector2i = Vector2i(x + k % 2, y + k / 2)
				var was: float = own[k / 2]
				moved += int(its[k] < was - 0.001)
				var open: bool = false
				var arch: bool = false
				var same: bool = true
				var most: float = was
				var least: float = was
				for o: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO] as Array[Vector2i]:
					var c: Vector2i = at + o
					open = open or not plan.rock(c.x, c.y) and not plan.dug(c.x, c.y)
					arch = arch or plan.by_the_arch(c.x, c.y)
					if plan.rock(c.x, c.y):
						same = same and absf(plan.tops(c.x, c.y)[-o.x + 2 * -o.y] - its[k]) < 0.001
						most = maxf(most, plan.high(c.x, c.y)[-o.y])
						least = minf(least, plan.high(c.x, c.y)[-o.y])
				if its[k] > was + 0.001 or (absf(its[k] - was) > 0.001 if open or arch or not turned or most - least > DeepPlan.CLIFF and Rect2i(Vector2i.ONE, plan.size - Vector2i.ONE).has_point(at) else not same):
					wrong.append(at)
	check(wrong.is_empty(), "turned %s: %d corners of the rock where its tiles part, or a wall's edge moved: %s" % [turned, wrong.size(), wrong.slice(0, 5)])
	check((moved > 100) == turned, "turned %s: %d corners are lower than their tile" % [turned, moved])


## Where two tiles of that rock still stand at two heights the face between them is laid, and past the map's edge, where nobody lays one, they never do: a map dug
## away by its east and south edges too. What points at the rock reckons with the heights it is drawn with.
func _check_rock_closed() -> void:
	var d: WorldData = DungeonGen.generate(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON])
	for y: int in d.size.y:
		for x: int in d.size.x:
			if (x > d.size.x - 10 or y > d.size.y - 10) and DeepPlan.hash01(x, y + 7) < 0.6 and Walls.is_wall(d, Vector2i(x, y)) and Walls.kind_at(d, Vector2i(x, y)) != Walls.KIND_BEDROCK:
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), 0)
	var plan: DeepPlan = DeepPlan.new(d, null, DeepPlan.Buried.new())
	plan.turned = true
	var shape: DeepShape = DeepShape.new(plan, Image.create(96, 96, false, Image.FORMAT_RF))
	var all: Rect2i = Rect2i(-16, -16, plan.size.x + 32, plan.size.y + 32)
	shape.measure()
	shape.swell(all)
	shape.lay(all)
	var cut: DeepCut = DeepCut.new(plan, shape)
	var walls: DeepWalls = DeepWalls.new(cut)
	var ledges: int = 0
	var open: Array[Vector2i] = []
	var off: Array[Vector2i] = []
	var parted: Array[Vector2i] = []  # where whoever digs comes to, no tile is cut off upright either
	var dug: int = 0
	for y: int in range(-8, plan.size.y + 8):
		for x: int in range(-8, plan.size.x + 8):
			if not plan.rock(x, y):
				continue
			for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE] as Array[Vector2i]:
				dug += int(not _stone_at(plan, Vector2i(x, y) + o) and [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO].any(func(q: Vector2i) -> bool: return plan.dug(x + o.x + q.x, y + o.y + q.y)))
			var its: Vector4 = shape.tops(x, y)
			if plan.inside(x, y) and absf(plan.high_at(Vector2(x + 0.5, y + 0.5)) - (its.x + its.y + its.z + its.w) / 4.0) > 0.001:
				off.append(Vector2i(x, y))
			for east: bool in [false, true] as Array[bool]:
				var next: Vector2i = Vector2i(x + int(east), y + int(not east))
				if not plan.rock(next.x, next.y):
					continue
				var other: Vector4 = shape.tops(next.x, next.y)
				var mine: Vector2 = Vector2(its.y, its.w) if east else Vector2(its.z, its.w)
				var theirs: Vector2 = Vector2(other.x, other.z) if east else Vector2(other.x, other.y)
				if mine.distance_to(theirs) < 0.02:
					continue
				ledges += 1
				for k: int in 2:
					var at: Vector2i = Vector2i(next.x, y + k) if east else Vector2i(x + k, next.y)
					if absf(mine[k] - theirs[k]) < 0.02 or _stone_at(plan, at):
						continue
					var heights: PackedFloat32Array = [plan.high(at.x - 1, at.y - 1).y, plan.high(at.x, at.y - 1).y, plan.high(at.x - 1, at.y).x, plan.high(at.x, at.y).x]
					heights.sort()
					while heights[0] <= 0.0:
						heights.remove_at(0)
					if heights[-1] - heights[0] <= DeepPlan.CLIFF:
						parted.append(at)
				var had: int = cut.solid.at.size()
				if plan.inside(x, y) and plan.inside(next.x, next.y):
					walls._side(x, y, DeepCut.Facing.EAST if east else DeepCut.Facing.SOUTH, its)
					walls._side(next.x, next.y, DeepCut.Facing.WEST if east else DeepCut.Facing.NORTH, other)
				if cut.solid.at.size() == had:
					open.append(Vector2i(x, y))
	check(dug > 50, "there are corners where only dug earth lies: %d" % dug)
	check(parted.is_empty(), "where it was dug its tiles meet, but for %d corners: %s" % [parted.size(), parted.slice(0, 5)])
	check(ledges > 20, "rock stands over rock here and there: %d" % ledges)
	check(open.is_empty(), "and the face between them is laid, %d are open: %s" % [open.size(), open.slice(0, 5)])
	check(off.is_empty(), "what points at it finds it as high as it is drawn, but for %d: %s" % [off.size(), off.slice(0, 5)])


## Whether a floor that was there from the start lies at corner `at`, or the arch over the stairs.
func _stone_at(plan: DeepPlan, at: Vector2i) -> bool:
	for o: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO] as Array[Vector2i]:
		var c: Vector2i = at + o
		if plan.by_the_arch(c.x, c.y) or not plan.rock(c.x, c.y) and not plan.dug(c.x, c.y):
			return true
	return false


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


## Seen over its corner a hewn wall goes round the rock's own corner without a joint there: no stone's picture ends with its dark columns. The older looks see one face alone.
func _check_corners(turned: bool, seed_: int) -> void:
	var plan: DeepPlan = DeepPlan.new(DungeonGen.generate(seed_, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]), null, DeepPlan.Buried.new())
	plan.turned = turned
	var shape: DeepShape = DeepShape.new(plan, Image.create(96, 96, false, Image.FORMAT_RF))
	var all: Rect2i = Rect2i(-16, -16, plan.size.x + 32, plan.size.y + 32)
	shape.measure()
	shape.swell(all)
	shape.lay(all)
	var ends: Dictionary[int, int] = {}  # which column of its picture a stone ends with there, and how many do
	var corners: int = 0
	var climbing: int = 0
	for y: int in plan.size.y:
		for x: int in plan.size.x:
			var cut: DeepCut = DeepCut.new(plan, shape)
			if not cut.hewn(x, y, DeepCut.Facing.SOUTH) or not cut.hewn(x, y, DeepCut.Facing.EAST):
				continue
			corners += 1
			var l: Vector2 = cut.edge(x, y, DeepCut.Facing.EAST)
			climbing += int(absf(l.x - l.y) > DeepMason.SLOPES)
			for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST] as Array[DeepCut.Facing]:
				cut = DeepCut.new(plan, shape)
				var mason: DeepMason = DeepMason.new(cut)
				var s0: int = x if DeepCut.across(side) else y
				for back: int in 3:  # a stone is laid with the tile it begins in
					var b: Vector2i = Vector2i(x, y) - DeepCut.along(side) * back
					if not cut.hewn(b.x, b.y, side):
						break
					mason.wall(b.x, b.y, side, DeepCut.plane_of(b.x, b.y, side), s0 - back, 0.0)
				for i: int in cut.solid.at.size():
					var s: float = cut.solid.at[i].x if DeepCut.across(side) else cut.solid.at[i].z
					var on: Vector2 = cut.solid.uv[i] * DeepCut.SIZE
					if s > s0 + 0.999 and on.y > DeepCut.FIRST[&"stone"].position.y - 1.0 and cut.solid.normal[i].dot(DeepCut.OUT[side]) > 0.9:
						var column: int = posmod(roundi(on.x) - 1, 50)
						ends[column] = (ends[column] if ends.has(column) else 0) + 1
	check(corners > (5 if seed_ == 3 else 3) and (climbing > 0 or seed_ == 3), "dungeon %d: the rock has corners: %d, %d where a wall climbs" % [seed_, corners, climbing])
	check(ends.size() == 1 and ends.has(48 - (DeepMason.JOINT if turned else 0)), "dungeon %d, turned %s: the stones at them end with %s" % [seed_, turned, ends])


## Till the game has had `times` ticks and has then been drawn as often: a drawn frame may have no tick in it (three in a row had none), and one may have them all.
func _a_while(times: int) -> void:
	for i: int in times + 1:  # the signal comes before the tick
		await tree.physics_frame
	await await_frames(times)


func _check_game(turned: bool) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--test-no-spawns", "--look=ma" if turned else "--look=old"]))
	add_node(main)
	await _a_while(2)
	main.camera.lead_on = false
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await _a_while(3)
	_check_told(main, view, turned)
	if turned:
		_check_wood(main, view)
		_check_glance(main)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON]:
		if map != main.current_map:
			main.travel(map)
			await _a_while(3)
		check(MapCam.now == (MapCam.MA if turned else MapCam.LAND if map == Config.MAP_SURFACE else MapCam.CAVE), "map %d through its camera" % map)
		check_eq(tree.root.content_scale_size, Vector2i(640, 360) if turned else Config.VIEW_SIZE, "map %d: the screen's layout" % map)
		await _check_cards(main, view, "map %d%s" % [map, ", turned" if turned else ""])
		_check_sign_dots(view, "map %d%s" % [map, ", turned" if turned else ""], turned)
		_check_warns(main, view, turned)
		if map == Config.MAP_SURFACE:
			await _check_fine(main, view, "turned" if turned else "straight")
			await _check_signs(main, view, turned)
			await _check_name(main, view, turned)
			await _check_low_name(main, view, turned)
			await _check_thin(main, view, turned)
		else:
			await _check_shrine_bar(main, view, turned)
		_check_broken(view, "map %d%s" % [map, ", turned" if turned else ""], turned)
		await _check_sack(main, view, "map %d%s" % [map, ", turned" if turned else ""])
		await _check_down(main, view, "map %d%s" % [map, ", turned" if turned else ""])
	for light: bool in [true, false] as Array[bool]:  # the light picture, whose edge is not the project's, and the full one
		View3D.low = light
		main.travel(Config.MAP_SURFACE)
		await _a_while(3)
		var told: int = View3D.edges_told
		for map: int in [Config.MAP_DUNGEON, Config.MAP_SURFACE, Config.MAP_DUNGEON, Config.MAP_SURFACE, Config.MAP_DUNGEON] as Array[int]:
			main.travel(map)
			await _a_while(3)
		check_eq(View3D.edges_told, told, "turned %s, light %s: down and up again, and the engine keeps the pipelines it has made" % [turned, light])
	if turned:  # another world whose village is still read: he may walk in the dark, by the keys of what he will see; and he gives it up
		view._stop()
		check(MapCam.now == MapCam.OLD, "setup: nothing is shown")
		view._wait(main.worlds[Config.MAP_SURFACE].data, 0.1)
		check(MapCam.now == MapCam.MA and tree.root.content_scale_size == MapCam.SCREEN, "while it waits the keys are the turned ground's")
	main.get_parent().remove_child(main)
	main.free()
	check(MapCam.now == MapCam.OLD and tree.root.scaling_3d_scale == 1.0 and tree.root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "closed: all given back")
	check_eq(tree.root.content_scale_size, Config.VIEW_SIZE, "closed: the screen's layout too")


## The dungeon's side is told as soon as its way in is off this picture, and the first stones' gate lies where the picture has the map's south.
func _check_told(main: Main, view: View3D, turned: bool) -> void:
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var stood: Vector2 = main.player.sim_position
	var way_in: Vector2 = Vector2(SurfaceGen.entrance_rect(main.world.data).get_center()) * Config.TILE
	var told: Array[String] = []
	for off: Vector2 in [Vector2(0, 5), Vector2(12, 0), Vector2(-12, 0)] as Array[Vector2]:
		main.player.sim_position = way_in + off * Config.TILE
		main.player.position = main.player.sim_position
		main.camera.global_position = main.player.position
		view._off = Vector2.INF
		view._follow(1.0)
		told.append(main._way_down())
	check_eq(told, ["", "북서쪽", "남동쪽"] if turned else ["", "서쪽", "동쪽"], "turned %s: by the way in, and 12 tiles to either side of it" % turned)
	check(NamesKo.next_step(NamesKo.NEXT_STONES, 0, 2).contains("마을 %s 문 밖" % ("남서쪽" if turned else "남쪽")), "turned %s: the gate" % turned)
	main.player.sim_position = stood
	main.player.position = stood
	main.camera.global_position = stood
	main.process_mode = Node.PROCESS_MODE_INHERIT


## What tells of the effects on someone: in whole dots it is written over him as his bar is, in that order over his head and none of it on another, and the
## stars are the only sign of a stun; elsewhere it is on his card, as ever.
func _check_signs(main: Main, view: View3D, turned: bool) -> void:
	var where: String = "turned" if turned else "straight"
	var a: Arena = main.arenas[main.current_map]
	a.heretics.clear()
	var foes: Array[HereticSim] = []
	for i: int in 2:
		foes.append(a.spawn_heretic(main.player.sim_position + Vector2(40, 10), HereticSim.KNIFE))
		foes[i].hp = 5
		foes[i].stun_ticks = 600
	main.player.vitals.buff_ticks = 600
	await _a_while(3)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var none: Array[Heretic] = []
	for h: HereticSim in foes:
		h.poison_ticks = 600  # an icon that comes later is another sprite
		none.append(main.combat_views[main.current_map].heretics[h.id])
		none[-1].show_sim(h)
	view.cards.follow(main.player.position, 1.0)
	view.cards.follow(main.player.position, 1.0)
	var spans: Array[Vector2] = []
	for v: Heretic in none:
		var c: Cards3D.Card = view.cards._of[v]
		check_eq([c.lofted.has(v.marks), c.lofted.has(v.stun_stars), c.glows.has(v.stun_stars), v.marks._sprites.any(func(s: Sprite2D) -> bool: return c.glows.has(s))],
			[turned, turned, not turned, not turned], "%s: his signs are on his card or over it, never both" % where)
		check_eq(v.marks.shown, [EffectMarks.Kind.POISON] as Array[int] if turned else [EffectMarks.Kind.POISON, EffectMarks.Kind.STUN] as Array[int], "%s: one sign of a stun" % where)
		if turned:
			var over: float = v.bar_y() - 1.0
			var stars: Rect2 = Rect2(0.0, v.stun_stars.position.y - v.stun_stars.texture.get_height() / 2.0, 1.0, v.stun_stars.texture.get_height())
			var low: float = v.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE
			check(stars.end.y - Heretic.STARS_FREE < over and over - stars.end.y < 3.0, "the stars go right over the bar (%s, %s)" % [stars, over])
			check(low <= stars.end.y - Heretic.STARS_FREE - Heretic.STARS_HIGH and low - EffectMarks.FABLE_SIZE == v.bar_y() - v.marks_over_bar(), "and the marks over those (%s)" % low)
			spans.append(Vector2(c.loft_at.y + v.bar.position.y - v.bar_up - v.marks_over_bar(), c.loft_at.y + v.bar.position.y - v.bar_up + Heretic.BAR_SIZE.y))
	if turned:
		check(spans[0].y < spans[1].x or spans[1].y < spans[0].x, "two on one place: one's bar and signs over all of the other's (%s)" % [spans])
	var mine: Cards3D.Card = view.cards._of[main.player]
	check(main.player.effect_marks.shown.has(EffectMarks.Kind.BUFF) and mine.lofted.has(main.player.effect_marks) == turned, "%s: the player's own" % where)
	check_eq(int(main.player.effect_marks.position.y) + EffectMarks.MARK_Y + EffectMarks.SIZE, EffectMarks.FABLE_BOTTOM, "%s: over his head, and a friend's bar, not twice as high" % where)
	a.heretics.clear()
	main.player.vitals.buff_ticks = 0
	main.process_mode = Node.PROCESS_MODE_INHERIT


## A foe's warning is drawn alike wherever the picture is of whole dots (DeepWarn), and the flat game's own of it rests then; what gives way to it is told where it is.
func _check_warns(main: Main, view: View3D, turned: bool) -> void:
	var where: String = "map %d, turned %s" % [main.current_map, turned]
	var w: DeepWarn = view.delve.warn if view.delve != null else view.warn
	check_eq([w != null, DeepWarn.tells], [turned or view.delve != null, turned or view.delve != null], "%s: who draws the warnings" % where)
	check(view.warn == null or view.delve == null, "%s: never both" % where)
	if view.warn == null:
		return
	var a: Arena = main.arenas[main.current_map]
	a.heretics.clear()
	main.process_mode = Node.PROCESS_MODE_DISABLED
	view.warn.follow(a, Vector2.INF, 0.0, false)
	check(not view.warn.warns and view.warn.mask.signs.is_empty(), "%s: nobody threatens" % where)
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(60, 0), HereticSim.CROSSBOW)
	h.state = HereticSim.State.ATTACK
	h.state_ticks = 8
	h.attack_dir = Vector2.LEFT
	view.warn.follow(a, Vector2.INF, 0.0, false)
	check(view.warn.warns and view.warn.multimesh.visible_instance_count >= 1, "%s: the bolt's way" % where)
	check_eq(view.warn.mask.signs.size(), view.warn.multimesh.visible_instance_count, "%s: told to all that gives way" % where)
	check(view.warn.material_override.render_priority > view.aim_mark.ring.material_override.render_priority, "%s: over his own ring" % where)
	a.heretics.clear()
	view.warn.follow(a, Vector2.INF, 0.0, false)
	check(view.warn.mask.signs.is_empty(), "%s: and over" % where)
	main.process_mode = Node.PROCESS_MODE_INHERIT


## The name of the elite who is near lies on nobody's bar or signs: those behind him go over it, whether his own bar shows yet or not.
func _check_name(main: Main, view: View3D, turned: bool) -> void:
	var where: String = "turned" if turned else "straight"
	var a: Arena = main.arenas[main.current_map]
	a.heretics.clear()
	var foes: Array[HereticSim] = []
	for off: Vector2 in [Vector2(0, 0), Vector2(10, -14), Vector2(-16, -20)] as Array[Vector2]:  # in the picture: he, and two behind him
		foes.append(a.spawn_heretic(main.player.sim_position + MapCam.now.on_map(Vector2(60, 10) + off), HereticSim.KNIFE))
	foes[1].hp = 5
	foes[1].poison_ticks = 600
	foes[2].hp = 5
	await _a_while(3)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var them: Array[Heretic] = []
	for h: HereticSim in foes:
		them.append(main.combat_views[main.current_map].heretics[h.id])
	for hurt: bool in [false, true] as Array[bool]:
		foes[0].hp = 5 if hurt else foes[0].max_hp()
		var tops: Array[float] = []
		for named: bool in [false, true, false] as Array[bool]:
			for i: int in 3:
				them[i].show_sim(foes[i])
			them[0].show_trick("여럿을 덮는 손", named)
			view.cards.follow(main.player.position, 1.0)
			view.cards.follow(main.player.position, 1.0)
			var its: Rect2 = Cards3D._name_place(view.cards._of[them[0]], -them[0].bar_up) if named else Rect2()
			for v: Heretic in them.slice(0 if hurt else 1):
				var c: Cards3D.Card = view.cards._of[v]
				var over: float = float(v.marks_over_bar())
				var bar: Rect2 = Rect2(c.loft_at + Vector2(-Heretic.BAR_SIZE.x / 2.0, v.bar.position.y - v.bar_up - over), Vector2(Heretic.BAR_SIZE.x, Heretic.BAR_SIZE.y + over))
				check(v.bar.visible and not (named and bar.intersects(its)), "%s, his own bar %s: the name %s is not on %s" % [where, hurt, its, bar])
				if v == them[1]:
					tops.append(bar.position.y)
		check(tops[1] < tops[0] and (tops[2] == tops[0] or hurt), "%s, his own bar %s: who is behind goes over the name and comes back, unless the other bar is as near (%s)" % [where, hurt, tops])
	a.heretics.clear()
	main.process_mode = Node.PROCESS_MODE_INHERIT


## Nor does the bar that went under the feet of a foe right before the player: it goes up onto his own shins, not down over the head of him whose name it is.
func _check_low_name(main: Main, view: View3D, turned: bool) -> void:
	var where: String = "turned" if turned else "straight"
	var a: Arena = main.arenas[main.current_map]
	var met: int = 0
	for down: int in range(20, 72, 4):
		a.heretics.clear()
		var near: HereticSim = a.spawn_heretic(main.player.sim_position + MapCam.now.on_map(Vector2(3, 8)), HereticSim.KNIFE)
		var far: HereticSim = a.spawn_heretic(main.player.sim_position + MapCam.now.on_map(Vector2(-6, 8 + down)), HereticSim.KNIFE)
		near.hp = 5
		await _a_while(3)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		near.pos = main.player.sim_position + MapCam.now.on_map(Vector2(3, 8))
		far.pos = main.player.sim_position + MapCam.now.on_map(Vector2(-6, 8 + down))
		var his: Heretic = main.combat_views[main.current_map].heretics[near.id]
		var other: Heretic = main.combat_views[main.current_map].heretics[far.id]
		var bars: Array[Rect2] = []
		var name_at: Rect2 = Rect2()
		for named: bool in [false, true, false] as Array[bool]:
			his.show_sim(near)
			other.show_sim(far)
			other.show_trick("여럿을 덮는 손", named)
			for k: int in 3:
				view.cards.follow(main.player.position, 1.0)
			var c: Cards3D.Card = view.cards._of[his]
			check(c.low and his.bar.visible, "%s, %d px: his bar is under his feet" % [where, down])
			bars.append(Rect2(c.loft_at + Vector2(-Heretic.BAR_SIZE.x / 2.0, his.bar.position.y), Heretic.BAR_SIZE))
			if named:
				name_at = Cards3D._name_place(view.cards._of[other], 0.0)
				var spot: Vector2 = other.position
				var most: float = 0.0
				for k: int in 8:    # he sways half a px, as who fights does
					other.position = spot + MapCam.now.on_map(Vector2(0.0, 0.5 if k % 2 == 0 else -0.5))
					view.cards.follow(main.player.position, 1.0)
					most = maxf(most, absf(c.loft_at.y + his.bar.position.y - bars[1].position.y))
				other.position = spot
				check(most < 2.0, "%s, %d px: it does not leap there and back (%.1f)" % [where, down, most])
		met += int(bars[0].intersects(name_at))
		check(not bars[1].grow(3.0).intersects(name_at), "%s, %d px: the bar %s is not on the name %s, nor right at it" % [where, down, bars[1], name_at])
		check_between(bars[0].position.y - bars[1].position.y, 0.0, 22.0, "%s, %d px: up, and no farther than over the name" % [where, down])
		check_eq(bars[2], bars[0], "%s, %d px: the name gone, it comes back" % [where, down])
		main.process_mode = Node.PROCESS_MODE_INHERIT
	check(met >= 2, "%s: the name would have lain under it (%d)" % [where, met])
	for down: int in [48, 52, 56] as Array[int]:    # two right before him, one bar over the other: both go over the name, and neither onto the other
		a.heretics.clear()
		var at: Array[Vector2] = [Vector2(3, 8), Vector2(-4, 6), Vector2(-6, 8 + down)]
		var foes: Array[HereticSim] = []
		for k: int in 3:
			foes.append(a.spawn_heretic(main.player.sim_position + MapCam.now.on_map(at[k]), HereticSim.KNIFE))
		await _a_while(3)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		var them: Array[Heretic] = []
		for k: int in 3:
			foes[k].pos = main.player.sim_position + MapCam.now.on_map(at[k])
			foes[k].hp = 5 if k < 2 else foes[k].max_hp()
			them.append(main.combat_views[main.current_map].heretics[foes[k].id])
			them[k].show_sim(foes[k])
		them[2].show_trick("여럿을 덮는 손", true)
		for k: int in 3:
			view.cards.follow(main.player.position, 1.0)
		var bars: Array[Rect2] = []
		for k: int in 2:
			var c: Cards3D.Card = view.cards._of[them[k]]
			bars.append(Rect2(c.loft_at + Vector2(-Heretic.BAR_SIZE.x / 2.0, them[k].bar.position.y), Heretic.BAR_SIZE))
			check(c.low and them[k].bar.visible and not bars[k].intersects(Cards3D._name_place(view.cards._of[them[2]], 0.0)), "%s, %d px: bar %d of two is not on the name" % [where, down, k])
		check(not bars[0].intersects(bars[1]), "%s, %d px: nor on the other (%s)" % [where, down, bars])
		main.process_mode = Node.PROCESS_MODE_INHERIT
	a.heretics.clear()


func _no_numbers() -> void:
	for n: Node in Feel._live.get_children():
		if n is Feel.Number:
			n.free()


## The name of the elite who is near lets the player be seen where it lies on him, on his marks or on his number: once it has been read, and he alone.
func _check_thin(main: Main, view: View3D, turned: bool) -> void:
	var where: String = "turned" if turned else "straight"
	var a: Arena = main.arenas[main.current_map]
	a.heretics.clear()
	_no_numbers()  # (of the foe before, still rising)
	var foe: HereticSim = a.spawn_heretic(main.player.sim_position, HereticSim.KNIFE)
	await await_frames(3)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	TickWay.part = 1.0  # he is moved, and no tick goes by
	var it: Heretic = main.combat_views[main.current_map].heretics[foe.id]
	var on: Vector2 = Vector2(14, 20)
	var off: Vector2 = Vector2(90, 20)
	if turned:
		_check_aside(main, view, it, foe)
	else:
		check_eq(_solid(main, view, it, foe, on, 0.5, UiText.INK), 1.0, "%s: over his face it is first read" % where)
		check(absf(_solid(main, view, it, foe, on, 1.0, UiText.INK) - HeadName.THIN) < 0.001, "%s: and then lets him be seen" % where)
		check(view.cards._hero_place(view.cards._of[main.player]).intersects(Cards3D._name_place(view.cards._of[it], -it.bar_up)), "%s: it does lie on him" % where)
		check(absf(_solid(main, view, it, foe, off, 0.3, UiText.INK) - HeadName.THIN) < 0.001, "%s: only just off him, still" % where)
		check_eq(_solid(main, view, it, foe, off, 0.5, UiText.INK), 1.0, "%s: off him it is whole again" % where)
		it.show_trick("", false)
		check_eq(_solid(main, view, it, foe, on, 0.5, UiText.INK), 1.0, "%s: named anew, it is read first" % where)
		check_eq(it.trick_name.position.x, 0.0, "%s: and stays over its bearer" % where)
	_solid(main, view, it, foe, on, 1.0, UiText.INK)
	check_eq(_solid(main, view, it, foe, on, 1.0, Hud.WARN_INK), 1.0, "%s: of one to be struck it stays whole" % where)
	var over: Vector2 = on
	while over.y > -40.0 and view.cards._hero_place(view.cards._of[main.player]).intersects(_unmoved(view, it)):
		over.y -= 1.0
		_solid(main, view, it, foe, over, 0.0, UiText.INK)
	check_eq(_solid(main, view, it, foe, over, 1.0, UiText.INK), 1.0, "%s: right over his head it is whole" % where)
	Feel._live._number(main.player, main.player.sim_position, Feel.HEAD_UP, 8, Feel.Tone.HURT)
	check(Feel.told_of(main.player).size() == 1 and Feel.told_of(it).is_empty(), "%s: his number, no foe's" % where)
	over.x = 0.0  # his number stands a little to one side of him or the other, never the same
	check(absf(_solid(main, view, it, foe, over, 1.0, UiText.INK) - HeadName.THIN) < 0.001, "%s: but not on what he lost" % where)
	_no_numbers()
	_solid(main, view, it, foe, off, 1.0, UiText.INK)
	Feel._live._number(it, foe.pos, it._number_up(), 21, Feel.Tone.FOE)
	check_eq(_solid(main, view, it, foe, off, 1.0, UiText.INK), 1.0, "%s: his own number starts clear of it" % where)
	var other: Feel.Number = Feel._live._word(foe.pos, 0, "28", Feel.Tone.FOE)
	other.whose = -1  # another foe's
	other.position = Cards3D._name_place(view.cards._of[it], -it.bar_up).get_center()
	check(Feel.told_of(main.player).is_empty() and Feel.told_of(null).size() == 2, "%s: two numbers, none of them the player's" % where)
	check(absf(_solid(main, view, it, foe, off, 1.0, UiText.INK) - (HeadName.THIN if turned else 1.0)) < 0.001, "%s: another foe's that comes up under it is read where it is of whole dots" % where)
	a.heretics.clear()
	main.process_mode = Node.PROCESS_MODE_INHERIT
	TickWay.part = -1.0


## In this look it steps aside of him instead: to the side on which its bearer is, whole all the while, no farther than it must, and back once it is out of his way.
func _check_aside(main: Main, view: View3D, it: Heretic, foe: HereticSim) -> void:
	for x: float in [-30.0, -14.0, -9.0, -3.0, 3.0, 9.0, 14.0, 30.0] as Array[float]:
		it.show_trick("", false)
		for secs: float in [0.05, 0.1, 0.4, 1.0, 1.0] as Array[float]:
			check_eq(_solid(main, view, it, foe, Vector2(x, 20), secs, UiText.INK), 1.0, "aside %d: it is never let through" % x)
		var him: Rect2 = view.cards._hero_place(view.cards._of[main.player])
		var its: Rect2 = Cards3D._name_place(view.cards._of[it], -it.bar_up)
		check(not him.intersects(its) and signf(its.get_center().x - him.get_center().x) == signf(x), "aside %d: beside him, on his side (%s, %s)" % [x, him, its])
		var gap: float = its.position.x - him.end.x if x > 0.0 else him.position.x - its.end.x
		var off: float = it.trick_name.position.x
		if absf(x) == 30.0:
			check_eq(off, 0.0, "aside %d: clear of him, it stays over its bearer's head" % x)
		else:
			check(gap <= 2.0 and off * x > 0.0, "aside %d: no farther than it must (%.1f, %.0f)" % [x, gap, off])
	_solid(main, view, it, foe, Vector2(6, 20), 1.0, UiText.INK)
	_solid(main, view, it, foe, Vector2(-2, 20), 1.0, UiText.INK)
	check(it.trick_name.position.x > 0.0, "a few px past him it does not change sides")
	_solid(main, view, it, foe, Vector2(-14, 20), 1.0 / 60.0, UiText.INK)
	check(it.trick_name.position.x < 0.0 and not view.cards._hero_place(view.cards._of[main.player]).intersects(Cards3D._name_place(view.cards._of[it], -it.bar_up)), "well past him it does, and never lies on him on its way")
	_solid(main, view, it, foe, Vector2(90, 20), 0.3, UiText.INK)
	check(it.trick_name.position.x < 0.0, "only just off him it still stands aside")
	_solid(main, view, it, foe, Vector2(90, 20), 0.3, UiText.INK)
	_solid(main, view, it, foe, Vector2(90, 20), 1.0, UiText.INK)
	check_eq(it.trick_name.position.x, 0.0, "then it goes back over its bearer's head")
	_solid(main, view, it, foe, Vector2(3, 20), 0.1, UiText.INK)
	check(it.trick_name.position.x > 0.0 and it.trick_name.position.x <= HeadName.STEPS * 0.1 + 1.0, "it does not jump there (%.0f)" % it.trick_name.position.x)
	_solid(main, view, it, foe, Vector2(3, 20), 1.0, UiText.INK)
	_solid(main, view, it, foe, Vector2(3, 20), 1.0, Hud.WARN_INK)
	check_eq(it.trick_name.position.x, 0.0, "one to be struck is told right over his own head")


## Where that name would be had it not stepped aside.
func _unmoved(view: View3D, it: Heretic) -> Rect2:
	var its: Rect2 = Cards3D._name_place(view.cards._of[it], -it.bar_up)
	its.position.x -= it.trick_name.position.x
	return its


## How solid the name over `it` is once it has been `aside` of the player (px in the picture) for `secs`.
func _solid(main: Main, view: View3D, it: Heretic, foe: HereticSim, aside: Vector2, secs: float, ink: Color) -> float:
	foe.pos = main.player.position + MapCam.now.on_map(aside)
	it.position = foe.pos
	it.show_sim(foe)
	it.show_trick("물러서는 칼", true, ink)
	view.cards.follow(main.player.position, 0.0)
	view.cards.follow(main.player.position, secs)
	return it.trick_name.modulate.a


## The lamp of a friend who lies there (FriendMarks) hangs right over their bar, or their name, in either look: it covers neither, wherever in the picture they are.
func _check_down(main: Main, view: View3D, where: String) -> void:
	var a: Player = main.add_ally("archer", false)
	if a.get_parent() != main.current_world().entities:
		a.reparent(main.current_world().entities)
	a.set_world(main.current_world().data, main.player.sim_position + Vector2(20, 12))
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	var bar: Cards3D.Card = null
	for i: int in 120:
		await _a_while(1)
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
	await _a_while(2)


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
	await _a_while(2)
	var card: Cards3D.Card = view.cards._of[node]
	var box: AABB = card.body.mesh.get_aabb()
	var mouth: Vector3 = card.body.global_transform * (box.position + box.size * Vector3(0.5, 1.0, 0.5))
	var at: Vector2 = (glint.position + glint.texture.get_size() / 2.0) * Vector2(1.0, -1.0 / MapCam.now.rise) * Ground3D.PX
	var seen: Vector3 = view.ground.at(node.position) + view.position + MapCam.now.turned(Vector3(at.x, at.y, 0.0))
	var px: float = view.cam.unproject_position(mouth).distance_to(view.cam.unproject_position(mouth + MapCam.now.turned(Vector3.RIGHT) * Ground3D.PX))
	var off: float = view.cam.unproject_position(seen).distance_to(view.cam.unproject_position(mouth)) / px
	check(off < 1.5, "%s: the glint is on the sack's mouth (%.2f px off)" % [where, off])
	view.cards._body_parts(card, 1)
	check_eq(glint.position, flat, "%s: and as it was in the flat game" % where)
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, had))


## A machine this is too much for: the leaves' halves go, the glow, and last, where the window has dots to spare, their number. "가볍게" is all of it.
func _check_steps(view: View3D, where: String) -> void:
	const DUE: float = 1000.0 / 60.0
	var glows: bool = view.env.glow_enabled
	for window: Vector2 in [Vector2(1440, 810), Vector2(1920, 1080)] as Array[Vector2]:
		var last: int = View3D.DOT_LARGER
		MapCam.larger = 1.0
		MapCam.fit(window)
		View3D.eased = 0
		view._set_low()
		view._ease_begin()
		var seen: Array[int] = [0]
		for i: int in View3D.EASE_SKIP * 5 + View3D.EASE_FRAMES * View3D.EASE_TIMES * 5:
			view._ease_frame(21.0, 16.6, DUE)
			if View3D.eased != seen.back():
				seen.append(View3D.eased)
				check(view.env.glow_enabled == (glows and View3D.eased < View3D.DOT_CHEAP) and View3D.cheap() == (View3D.eased >= View3D.DOT_CHEAP), "%s: step %d and the glow" % [where, View3D.eased])
				check(MapCam.larger == (MapCam.LARGER if View3D.eased == View3D.DOT_LARGER else 1.0), "%s: step %d and the dots" % [where, View3D.eased])
				check_eq(View3D.cuts_dots(), View3D.eased < View3D.DOT_PLAIN, "%s: step %d and the leaves' halves" % [where, View3D.eased])
				check(not View3D.plain_shade(), "%s: step %d and the shadows' edge, whose change would halt the game" % [where, View3D.eased])
		check_eq(seen, range(last + 1).filter(func(step: int) -> bool: return view.delve == null or step != View3D.DOT_PLAIN), "%s: %s, one step after the other" % [where, window])
		View3D.eased = 0
		view._ease_begin()
		for i: int in View3D.EASE_SKIP + View3D.NEW_FRAMES * View3D.NEW_TIMES:
			view._ease_frame(45.0, 42.0, DUE)
		check_eq(View3D.eased, View3D.DOT_CHEAP, "%s: far too slow: two steps soon" % where)
	_check_drawn(view, where)
	View3D.eased = 0
	View3D.eased_when.clear()
	View3D.low = true
	check(not view.env.glow_enabled and not View3D.cuts_dots() and MapCam.larger == MapCam.LARGER, "%s: the light picture has it all" % where)
	View3D.low = false
	check(view.env.glow_enabled == glows and View3D.cuts_dots() and MapCam.larger == 1.0, "%s: and back" % where)
	MapCam.fit(MapCam.PICTURE)
	view._ease_begin()


## The step is what is drawn: as many dots in any window, the edges of those that are no whole px of it made even until that costs too much (then they are smoothed), and
## fewer on the last. Whatever scale is asked of the engine by another way is not kept.
func _check_drawn(view: View3D, where: String) -> void:
	var root: Window = view.get_window()
	var was: Vector2i = root.size
	root.size = Vector2i(1440, 810)
	for step: int in [View3D.DOT_CHEAP, View3D.DOT_LARGER, 0] as Array[int]:
		View3D.eased = step
		view._set_low()
		for i: int in 3:
			view._off = Vector2.INF
			view._follow(1.0)
		var high: float = view._whole_picture().y
		var dot: float = 1.5 * (MapCam.LARGER if step == View3D.DOT_LARGER else 1.0)
		check_eq([root.scaling_3d_mode, snappedf(root.scaling_3d_scale, 0.001), roundi(MapCam.dots)], [Viewport.SCALING_3D_MODE_NEAREST if step == 0 else Viewport.SCALING_3D_MODE_BILINEAR,
			snappedf(1.0 / dot, 0.001), roundi(high / dot)], "%s: step %d in a window of %s" % [where, step, root.size])
	check(view._even.get_index() == 0, "%s: its edges are made even under all that lies on the picture" % where)
	for row: Array in [[Vector2i(1440, 810), true, Vector2(960, 540)], [Vector2i(1920, 1080), false, Vector2(960, 540)], [Vector2i(3440, 1440), true, Vector2(1290, 540)], [Vector2i(480, 270), false, Vector2(960, 540)]]:
		var size: Vector2i = row[0]
		var other: bool = root.size != size
		root.size = size
		check(not other or not view._even.visible, "%s: a window that changes is not made even by the old one's dots" % where)
		for i: int in 3:
			view._off = Vector2.INF
			view._follow(1.0)
		var dots: Vector2 = (view._even.material as ShaderMaterial).get_shader_parameter(&"dots")
		check_eq([view._even.visible, dots], [row[1], row[2]], "%s: the edges in a window of %s" % [where, root.size])
	root.size = was
	for i: int in 3:
		view._off = Vector2.INF
		view._follow(1.0)


## Each map is on its own steps, and those of the turned look are not those of the straight one.
func _check_places() -> void:
	var look: MapCam = MapCam.now
	var step: int = View3D.eased
	MapCam.now = MapCam.MA
	View3D._take_steps()
	View3D.eased = View3D.DOT_CHEAP
	View3D._eased_on[View3D._place()] = View3D.eased
	View3D._take_steps()
	check_eq(View3D.eased, View3D.DOT_CHEAP, "back on the same map: where it was")
	View3D._eased_on.erase(View3D._place())
	View3D._take_steps()
	check_eq(View3D.eased, 0, "one not seen yet is begun as it is meant to be")
	View3D.eased = View3D.DOT_CHEAP
	View3D._eased_on[MapCam.CAVE] = View3D.DOT_CHEAP
	MapCam.now = MapCam.CAVE
	View3D._take_steps()
	check_eq([View3D.eased, View3D._eased_on.size()], [0, 0], "a wide dungeon seen straight does not begin on a step of the turned look")
	View3D.eased = 3
	MapCam.now = MapCam.MA
	View3D._take_steps()
	check_eq(View3D.eased, 0, "nor the other way")
	MapCam.now = look
	View3D._take_steps()
	View3D.eased = step
	View3D._eased_on.clear()


## The altar is raised from a relic bench on the village's own grass (the green south of the plaza, the store yard): from every place there and as near as one must be
## to it (Config.STATION_REACH_TILES) the camera goes and shows the altar, or it is seen well as it is, and the player stays in the picture.
func _check_glance(main: Main) -> void:
	var d: WorldData = main.world.data
	var altar: Vector2 = d.altar_center_px()
	var camera: PlayerCamera = main.camera
	var was: Vector2 = camera.target.global_position
	var zoom: Vector2 = camera.zoom
	var from: Dictionary[Vector2i, bool] = {}
	var wide: int = 2 * Config.STATION_REACH_TILES + 1
	for y: int in range(Village.rect(d).position.y, Village.rect(d).end.y):
		for x: int in range(Village.rect(d).position.x, Village.rect(d).end.x):
			if d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_NONE and d.terrain_at(Vector2i(x, y)) == Terrain.GRASS:
				for i: int in wide * wide:
					var c: Vector2i = Vector2i(x + i % wide, y + i / wide) - Vector2i.ONE * Config.STATION_REACH_TILES
					if Arena.terrain_can_stand(d, Arena.spawn_feet(c)):
						from[c] = true
	for fewer: float in [1.0, 1.0 / MapCam.LARGER] as Array[float]:  # also the smallest picture a window may have
		camera.zoom = zoom / fewer
		var half: Vector2 = camera.get_viewport_rect().size / camera.zoom / 2.0
		var low: Vector2 = Vector2(0.0, MapCam.now.below(half.y * 2.0))  # his place in the picture, from its middle
		var went: int = 0
		var never: Array[Vector2i] = []
		for c: Vector2i in from:
			var feet: Vector2 = Arena.spawn_feet(c)
			camera.target.global_position = feet
			var by: Vector2 = PlayerCamera._shift(feet, altar, half * 2.0)
			var shown: Vector2 = (MapCam.now.in_picture(altar - feet - by) / PlayerCamera._deep() + low).abs()
			var he: Vector2 = (MapCam.now.in_picture(-by) / PlayerCamera._deep() + low).abs()
			went += 1 if by != Vector2.ZERO else 0
			if (by != Vector2.ZERO) != (camera.glance(altar, 1.0) > 0.0) or shown.x > half.x or shown.y > half.y or he.x > half.x or he.y > half.y:
				never.append(c - d.altar_rect.get_center())
			camera._glance_age = -1.0
		check(went > 40 and never.is_empty(), "the altar's raising is shown from every place on the grass and round it (%d of %d need it, of a picture of %s); not from %s" % [went, from.size(), half * 2.0, never])
	camera.zoom = zoom
	camera.target.global_position = was


## The sun's shadows are drawn for all that is seen: from what stands high on the ground at the picture's lower edge to what lies low at its upper one.
func _check_reach(view: View3D, where: String) -> void:
	var size: Vector2 = view.get_viewport().get_visible_rect().size
	var ahead: Vector3 = -view.cam.global_basis.z
	var foot: float = view.ground.at(view.cards.hero_at).y
	var reach: Vector2 = Vector2(view.cam.near, view.sun.directional_shadow_max_distance * view.sun.directional_shadow_fade_start)
	for side: float in [0.0, size.x]:
		var from: Vector3 = view.cam.project_ray_origin(Vector2(side, size.y))
		var way: Vector3 = view.cam.project_ray_normal(Vector2(side, size.y))
		var high: float = ((foot + View3D.DOTS_TALL - from.y) / way.y * way).dot(ahead)
		way = view.cam.project_ray_normal(Vector2(side, 0.0))
		var low: float = ((foot - 3.0 - from.y) / way.y * way).dot(ahead)
		check(reach.x < high + 0.5 and reach.y > low, "%s: the shadows reach from %.1f to %.1f, what is seen from %.1f to %.1f" % [where, reach.x, reach.y, high, low])
	check(reach.y - reach.x < 80.0, "%s: and not over the air before it" % where)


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


## What grows on tile `c` stands in its middle where the look is turned, and what flies off it and into the hand comes from there; else on its lower edge. The flat game's own
## picture stays on the edge.
func _check_middle(view: View3D, card: Cards3D.Card, c: Vector2i, where: String) -> void:
	var turned: bool = MapCam.now.dotted
	var at: Vector2 = (Vector2(c) + Vector2(0.5, 0.5 if turned else 1.0)) * Config.TILE
	check_eq(view.cards._stands(card), at, "%s: %s stands on its tile" % [where, card.node.name])
	check_eq(card.node.position, FieldView.crop_position(c), "%s: %s, flat, is where it was" % [where, card.node.name])
	check_eq(Takes3D.place_of(view.world.data, EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0)), at, "%s: into the hand from there" % where)
	check_eq(Debris3D.on_tile(c), at - Vector2(0.0, 0.0 if turned else 0.3 * Config.TILE), "%s: and leaves fly off it there" % where)
	if turned:
		var ground: Vector3 = view.ground.at(at)
		var off: Vector3 = card.mesh.position - ground
		check(Vector2(off.x, off.z).length() < 0.6, "%s: so it is drawn (%s from there)" % [where, off])


## The dark under what stands there: as wide as its feet, along the picture, under the very part of the picture that they are in, turned over or not.
func _check_under(view: View3D, card: Cards3D.Card, where: String) -> void:
	var spot: Transform3D = view.cards._under(card)
	var feet: Vector3 = FineDrops.feet(card.fallen) if card.fallen != null else FineFinds.feet(card.shown) if card.fine_find else FinePlants.feet(card.shown)
	var right: Vector3 = MapCam.now.turned(Vector3.RIGHT)
	check(feet.y > 2.0 and absf(spot.basis.x.length() - feet.y * Ground3D.PX) < 0.01 and spot.basis.x.normalized().dot(right) > 0.95, "%s: a shade as wide as its feet (%s)" % [where, feet])
	var over: bool = card.fine_plant and FinePlants.turned(card.node as Sprite2D)
	var off: Vector3 = spot.origin - view.ground.at(view.cards._stands(card))
	check(absf(off.dot(right) - feet.x * Ground3D.PX * (-1.0 if over else 1.0)) < 0.001 and off.length() < 0.2, "%s: and under them (%s, turned over: %s)" % [where, off, over])


## A crop and a thing somebody dropped: in the turned look out of the fine sheets, dot for dot; in the straight one the flat game's own pictures.
func _check_fine(main: Main, view: View3D, where: String) -> void:
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.cell_of(main.player.position) + Vector2i(2, 1)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(1, 2, false, false, false).value()))
	w.data.drops[990002] = WorldData.Drop.new(990002, &"log", 1, 0, (c + Vector2i(1, 0)) * Config.TILE)
	w.items.update_drop(990002)
	w.data.drops[990003] = WorldData.Drop.new(990003, &"crystal_earth", 1, 0, (c + Vector2i(1, 0)) * Config.TILE)  # in the very same place
	w.items.update_drop(990003)
	var stone: Vector2i = c + Vector2i(0, 1)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, stone, WorldItems.GATHERABLES.find(&"stone_a") + 1))
	await _a_while(3)
	_check_lying(view, where, (c + Vector2i(1, 0)) * Config.TILE)
	var found: int = 0
	for card: Cards3D.Card in view.cards._plain:
		var s: Sprite2D = card.node as Sprite2D
		if s.name == StringName("Gather_%d_%d" % [stone.x, stone.y]):
			found += 1
			_check_middle(view, card, stone, where)
			if MapCam.now.dotted:
				var its: Texture2D = (card.mesh.material_override as ShaderMaterial).get_shader_parameter(&"sheet")
				_check_under(view, card, where)
				check(card.mesh.mesh == Cards3D.unit() and its == FineFinds.sheet() and card.as_far == -1.0, "%s: a stone is a picture, dot for dot" % where)
			else:
				check(card.mesh.mesh == Solids3D.mesh(&"stone_a", "props"), "%s: a stone is a solid" % where)
			continue
		var crop: bool = s.region_enabled and s.texture == FieldView.crop_sheet(false) and Aim.cell_of(s.position - Vector2(0.0, 1.0)) == c
		if not crop and s.name != &"Drop_990002":
			continue
		found += 1
		if crop:
			_check_middle(view, card, c, where)
		var worn: Texture2D = (card.mesh.material_override as ShaderMaterial).get_shader_parameter(&"sheet")
		var turned: bool = MapCam.now.dotted
		check(worn == (s.texture if not turned else FinePlants.sheet() if crop else FineDrops.dropped(&"log")), "%s: %s out of its own sheet" % [where, s.name])
		if turned:
			_check_under(view, card, where)
			var turns: Variant = card.mesh.get_instance_shader_parameter(&"turns")
			check_eq(turns, Vector2(0.0, -1.0), "%s: and no shadow a hand's breadth away from %s" % [where, s.name])
		check((card.glint != null) == (turned and not crop), "%s: %s glints" % [where, s.name])
		check(card.as_far == (-1.0 if turned else 0.0), "%s: %s dot for dot" % [where, s.name])
	var low: int = view.cards._plain.filter(func(card: Cards3D.Card) -> bool: return card.shown.has_area()).size()
	check((low > 3) == MapCam.now.dotted and view.cards.under_plain.multimesh.visible_instance_count == low, "%s: a shade under each that grows or lies there (%d)" % [where, low])
	check_eq(found, 3, "%s: the crop, the log and the stone have cards" % where)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, stone, 0))
	w.apply_edit(EditLog.WorldEdit.drop_remove(990002))
	w.apply_edit(EditLog.WorldEdit.drop_remove(990003))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
	await _a_while(1)
	check_eq(view.cards.under_plain.multimesh.visible_instance_count, low - 4 if MapCam.now.dotted else 0, "%s: no shade is left where they were" % where)
	var his: Cards3D.Card = view.cards._of[main.player]
	check(his.slope.x.normalized().dot(MapCam.now.turned(Vector3.RIGHT)) > 0.95, "%s: the dark under his feet is wide along the picture (%s)" % [where, his.slope.x])
	check(view.cards._fallen.is_empty() and view.cards.lying(4).is_empty(), "%s: nothing lies there any more" % where)


## The bar of a hurt shrine hangs over the thing itself, right under where its name ends; the middle of its south side lies at the turned picture's lower left.
func _check_shrine_bar(main: Main, view: View3D, turned: bool) -> void:
	var where: String = "turned" if turned else "straight"
	var a: Arena = main.arenas[main.current_map]
	var rect: Rect2i = a.shrine_rect()
	check(rect.has_area(), "%s: a shrine in the dungeon" % where)
	a.shrine_hp = Config.SHRINE_HP / 2
	await _a_while(3)
	var combat: CombatView = main.combat_views[main.current_map]
	check(combat.shrine_bar != null and view.cards._of.has(combat.shrine_bar), "%s: hurt, it has a bar" % where)
	if combat.shrine_bar != null and view.cards._of.has(combat.shrine_bar):
		var c: Cards3D.Card = view.cards._of[combat.shrine_bar]
		var hangs: Transform2D = view.cards.over(c.node, c.high, 90.0)
		var bar: Vector2 = hangs * (combat.shrine_bar.position + Vector2(0.0, CombatView.shrine_bar_y(WorldData.PLACEABLE_SHRINE)))
		var middle: Vector2 = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Config.TILE
		if turned:
			var top: Vector2 = view.cards.written(view.ground.at(middle, Main.SHRINE_TOP[WorldData.PLACEABLE_SHRINE]))
			var half: Vector2 = view.cards.written(view.ground.at(middle, Main.SHRINE_TOP[WorldData.PLACEABLE_SHRINE] / 2.0))
			check(absf(bar.x - top.x) < 1.5 and bar.y > top.y and bar.y < half.y, "%s: the bar %s is over its middle, in its upper half (%s)" % [where, bar, top])
			var high: Vector2 = view.cards.written(view.ground.at(middle, CombatView.SHRINE_BAR_HIGH[WorldData.PLACEABLE_SHRINE]))
			check(bar.distance_to(high) < 1.5, "%s: and as high as it is to be (%s, %s)" % [where, bar, high])
		else:
			check_eq([combat.shrine_bar.position, c.high], [FixtureView.foot_of(rect), 40.0], "%s: as it was" % where)
	a.shrine_hp = Config.SHRINE_HP
	await _a_while(3)
	check(combat.shrine_bar == null, "%s: whole again, none" % where)
	var small: Rect2i = Rect2i(Vector2i(10, 20), Vector2i.ONE)
	check_eq([CombatView.shrine_bar_at(small), CombatView.shrine_bar_y(WorldData.PLACEABLE_ASH_SHRINE)],
		[Vector2(168, 328), -roundi(19.0 * MapCam.now.rise)] if turned else [Vector2(168, 336), -32], "%s: and a small one's" % where)


## A wall that is broken or built, as the edit tells it: in the turned look its lumps come down at the foot of its own face, which the rock of a wide dungeon has on its
## own edge, and what somebody built two tiles down; a door is wood, and a pickaxe brings down less than a foe. (What the dungeon still shows is waited for: test_ma_splash.)
func _check_broken(view: View3D, where: String, turned: bool) -> void:
	var there: int = DeepLook._there
	var falls: Array[Debris3D.Crumble] = view.debris.falls
	var me: Player = view.main.player
	var c: Vector2i = Aim.feet_cell(me.sim_position) + Vector2i(2, 0)
	var wall: int = WorldData.Layer.WALL
	var deep: Deep3D = Deep3D.new()  # one that is at work on that tile
	deep._building.append(c)
	for wide: int in [0, 1] as Array[int]:
		DeepLook._there = wide
		var edge: float = 1.0 if turned and Deep3D.is_drawn(view.world.data) else 2.0
		var at: String = "%s, %s" % [where, "a wide dungeon's" if edge == 1.0 else "another's"]
		for row: Array in [[Walls.KIND_ROCK, maxf(edge, Debris3D.FOOTING)], [Walls.KIND_STONE, 2.0]] as Array[Array]:
			for swings: bool in [false, true] as Array[bool]:
				view.debris._frame = -1  # as another frame
				falls.clear()
				var was: int = row[0]
				var down: float = row[1]
				var built: bool = was == Walls.KIND_STONE
				me.action_anim = RigData.Anim.PICKAXE if swings else -1
				Debris3D.edited(view.world, EditLog.WorldEdit.new(WorldData.Layer.ORE, c, Walls.ORE_NONE), Walls.ORE_NONE + 1)
				Debris3D.edited(view.world, EditLog.WorldEdit.new(wall, c, 0), was)
				me.action_anim = -1
				if not check_eq(falls.size(), 1 if turned else 0, "%s: a wall comes down with its ore" % at) or not turned:
					continue
				check(falls[0].at.is_equal_approx((Vector2(c) + Vector2(0.5, down)) * Config.TILE), "%s: %s at its face's foot (%s)" % [at, "a built one" if built else "rock", falls[0].at])
				check(falls[0].ore.a > 0.0 and falls[0].small == (swings and not built), "%s: with its ore, and less of it for a pickaxe in rock" % at)
				check_eq(falls[0].row(), falls[0].stone + (Debris3D.STONES.size() if swings and not built else 0), "%s: by its row of the sheet" % at)
				check_eq(view.debris.follow(deep), built, "%s: what was built is gone at once, rock when the dungeon shows it" % at)
				var dust: Vector3 = (view.debris.get_child(-1) as Node3D).position
				if not built:
					check(dust.distance_to(view.ground.at((Vector2(c) + Vector2(0.5, 0.1 + edge)) * Config.TILE)) < 1.0, "%s: and bits fly off its face at once (%s)" % [at, dust])
		view.debris._frame = -1
		falls.clear()
		Debris3D.edited(view.world, EditLog.WorldEdit.new(wall, c, 0), Walls.KIND_DOOR)
		check(falls.is_empty(), "%s: a door has no stones" % at)
		Debris3D.edited(view.world, EditLog.WorldEdit.new(wall, c, Walls.KIND_STONE), 0)
		var puff: Vector3 = (view.debris.get_child(-1) as Node3D).position
		check(puff.distance_to(view.ground.at((Vector2(c) + Vector2(0.5, 2.1)) * Config.TILE)) < 0.3, "%s: one that is built raises dust before it (%s)" % [at, puff])
	falls.clear()
	deep.free()
	DeepLook._there = there
	if turned:
		var ahead: Vector2 = MapCam.now.on_map(Vector2(0.0, 1.0))
		check_eq(Burst3D.before_wall(-ahead * 20.0), Burst3D.WALL_BEFORE, "%s: behind the wall" % where)
		check(Burst3D.before_wall(ahead * 6.0) < 6.0 and Burst3D.before_wall(ahead * 40.0) == Burst3D.WALL_BEFORE, "%s: it never comes down before him who stands before it" % where)


## A log and a crystal dropped at `at`: over that place in the picture, as large as they are, the small one before the large one, on grass that lies down.
func _check_lying(view: View3D, where: String, at: Vector2) -> void:
	var fore: Dictionary[StringName, float] = {}
	for c: Cards3D.Card in view.cards._fallen:
		var off: Vector3 = c.mesh.position - view.ground.at(at)
		var tilt: Basis = Basis(Vector3.UP, MapCam.now.yaw) * Basis(Vector3.RIGHT, -MapCam.now.angle)
		check(absf(off.dot(tilt.x)) < 0.02 and absf(off.dot(tilt.y)) < 0.15, "%s: %s lies where it was dropped (%.2f, %.2f)" % [where, c.node.name, off.dot(tilt.x), off.dot(tilt.y)])
		var much: Variant = c.mesh.get_instance_shader_parameter(&"fore")
		fore[c.node.name] = much
		check_eq(c.mesh.scale.x, (32.0 if c.node.name == &"Drop_990002" else 18.0) / 64.0, "%s: %s: a dot of it a dot of the picture" % [where, c.node.name])
	check_eq(fore.size(), 2 if MapCam.now.dotted else 0, "%s: how many lie there" % where)
	if fore.size() == 2:
		check(fore[&"Drop_990003"] > fore[&"Drop_990002"], "%s: the crystal is seen on the log" % where)
	if view.decor == null:
		return
	var down: int = fore.size() + (view.prints.under(Decor3D.PRESSED).size() if view.prints != null else 0)  # a rare creature's tracks press it down too
	check_eq(view.decor._pressed.size(), down, "%s: the grass knows of them" % where)
	var told: Variant = Decor3D._mat.get_shader_parameter(&"lies_n")
	check_eq(told, down, "%s: so does its material" % where)


## What the signs on the ground lie on knows where their picture lies, and cuts its steps where the dots are finer than its px (signed.gdshaderinc).
func _check_sign_dots(view: View3D, where: String, turned: bool) -> void:
	var on: Dictionary[String, ShaderMaterial] = {"the floor": view._floor_mat, "what covers it": view._signs_mat}
	if view.town != null:
		on["the village's land"] = view.town.laid
	if view.delve != null:
		on["the dungeon's"] = view.delve._laid
	for what: String in on:
		var m: ShaderMaterial = on[what]
		var signs: Texture2D = m.get_shader_parameter(&"signs")
		check(signs == view.flat.signs.get_texture(), "%s: %s has the signs' picture" % [where, what])
		check_eq([m.get_shader_parameter(&"flat_at"), m.get_shader_parameter(&"flat_size")], [view.flat.corner, Vector2(view.flat.size)], "%s: %s knows where it lies" % [where, what])
		check_eq(m.get_shader_parameter(&"signs_fine"), turned, "%s: %s has it in the picture's dots" % [where, what])
		check(m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == "signs_fine"), "%s: %s asks for it" % [where, what])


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
			check((one - Vector2(1.0, cos(MapCam.now.angle) / MapCam.now.rise) * MapCam.DOTS_PX).length() < 0.15, "%s: each is so many of them wide, and as high as all that goes by it takes it to be (%s)" % [where, one])
	var strip: Texture2D = SkillVfx.cut(&"slam", 360.0)
	var drawn: ShaderMaterial = SkillVfx.look(strip) as ShaderMaterial
	var its: Texture2D = drawn.get_shader_parameter(&"strip") if drawn != null else null
	check(its == (strip if MapCam.now.dotted else null), "%s: and those of a skill's strip" % where)
	for m: ShaderMaterial in [Solids3D.material("props"), Solids3D.material("dungeon"), view.walls._mat] as Array[ShaderMaterial]:
		var worn: Texture2D = m.get_shader_parameter(&"atlas")
		check(("_fine" in worn.resource_path) == MapCam.now.dotted, "%s: the solids and the walls wear %s" % [where, worn.resource_path])
	check((view.cam.attributes == null and not view.lens.visible) or not MapCam.now.dotted, "%s: whole dots have no blur over them" % where)
	if MapCam.now.dotted:
		var marks: ShaderMaterial = view.aim_mark._mats[0]
		var names: ShaderMaterial = view._over.material_override
		check(marks.render_priority > 22 and names.render_priority > marks.render_priority, "%s: the marks on the ground are drawn after the shade of trees, and the names after them" % where)
		var on: Vector2 = view.cam.unproject_position(view.ground.at(view.cards.hero_at) + view.position) * MapCam.dots / size.y
		_check_reach(view, where)
		check((on - on.round()).length() < 0.05 or (on - on.floor() - Vector2(0.5, 0.5)).length() < 0.05, "%s: his feet are on a dot (%s)" % [where, on])
		_check_steps(view, where)
	main.process_mode = Node.PROCESS_MODE_INHERIT
