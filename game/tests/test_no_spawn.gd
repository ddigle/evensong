extends "res://tests/base_test.gd"
## Where no enemy comes up (docs/design/foes.md, 발굴; Arena.kept_quiet): in a shelter, and on the surface round the lamps of a stretch of the pilgrims' road
## lit whole. They still walk through there.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")


func run() -> Array[String]:
	_check_road()
	_check_shelter()
	_check_tried()
	_check_root()
	await _check_words()
	return failures


## Lanterns wherever the road wants one, up to `n`.
static func light(d: WorldData, n: int) -> void:
	for i: int in n:
		var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
		if left.is_empty():
			return
		d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)


func _check_road() -> void:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 1  # the second road too
	for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d, [])):
		d.set_value(e.layer, e.cell, e.value)
	var a: Arena = K.game_arena(d, K.pinned("night"))
	a.road_on = true
	var none: Array[Player] = []
	light(d, PilgrimRoad.STRETCH - 1)
	var lamp: Vector2i = PilgrimRoad.posts(d)[0].lamp
	var by: Array[Vector2i] = []
	for y: int in range(-5, 6):
		for x: int in range(-5, 6):
			var c: Vector2i = lamp + Vector2i(x, y)
			if Vector2(x, y).length() <= 5.0 and a.spawn_ok(Arena.spawn_feet(c), none):
				by.append(c)
	check(by.size() > 20, "a stretch not whole yet: they come up by its lamps (%d tiles)" % by.size())
	light(d, 1)
	check(by.all(func(c: Vector2i) -> bool: return not a.spawn_ok(Arena.spawn_feet(c), none)), "lit whole: no more")
	a.road_on = false
	check(by.all(func(c: Vector2i) -> bool: return a.spawn_ok(Arena.spawn_feet(c), none)), "in a session, which shows no road, as before")
	a.road_on = true
	a.day = K.pinned("day")
	check(by.all(func(c: Vector2i) -> bool: return not a.spawn_ok(Arena.spawn_feet(c), none)), "by day too")
	a.day = K.pinned("night")
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(by[0]))
	check(Combat.box_outside_light(d, a.safe, h.pos) and Movement.can_stand(d, h.pos), "but one may stand there: it is not the altar's light")
	light(d, 20)
	for way: Rect2i in [SurfaceGen.entrance_rect(d), SurfaceGen.entrance2_rect(d)]:
		_check_way(d, a, way)
	d.set_value(WorldData.Layer.PLACEABLE, lamp, WorldData.PLACEABLE_NONE)
	check(by.all(func(c: Vector2i) -> bool: return a.spawn_ok(Arena.spawn_feet(c), none)), "a lamp taken away: as before")


## Round the way down `way`, the whole road lit: open up to 3 tiles from it, quiet from the 4th on.
func _check_way(d: WorldData, a: Arena, way: Rect2i) -> void:
	var none: Array[Player] = []
	var fourth: int = 0
	var by_way: Array[Vector2i] = []
	var past: Array[Vector2i] = []
	for y: int in range(way.position.y - 6, way.end.y + 6):
		for x: int in range(way.position.x - 6, way.end.x + 6):
			var c: Vector2i = Vector2i(x, y)
			if a.spawn_ok(Arena.spawn_feet(c), none):
				by_way.append(c)
			elif Movement.can_stand(d, Arena.spawn_feet(c)) and PilgrimRoad.guards(d, Arena.spawn_feet(c)):
				past.append(c)
				fourth += 1 if way.grow(4).has_point(c) else 0
	check(not past.is_empty() and past.all(func(c: Vector2i) -> bool: return not way.grow(3).has_point(c)), "the whole road lit: quiet up to 3 tiles from the way down %s" % way)
	check(fourth > 0, "and on the 4th tile (%d)" % fourth)
	check(by_way.any(func(c: Vector2i) -> bool: return way.grow(3).has_point(c) and PilgrimRoad.guards(d, Arena.spawn_feet(c))), "but not at its door")


func _check_shelter() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var d: WorldData = C.open_world(Vector2i(60, 40))
		d.map_id = map
		var a: Arena = K.kind_arena(d)
		var r: Rect2i = Rect2i(10, 11, 5, 3)
		_wall_in(d, r)
		var feet: Vector2 = Arena.spawn_feet(Vector2i(12, 13))
		check(a.spawn_ok(feet, [] as Array[Player]), "a dark room keeps nobody off (map %d)" % map)
		d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 13), WorldData.PLACEABLE_LANTERN)
		check(Shelter.holds(d, Vector2i(12, 13)) and not a.spawn_ok(feet, [] as Array[Player]), "a shelter does (map %d)" % map)
		check(a.spawn_ok(Arena.spawn_feet(Vector2i(30, 30)), [] as Array[Player]), "outside they come up as before (map %d)" % map)


## A shelter long enough that a walk leads Config.BUILD_SEAL_REACH_TILES away in it (in a shorter closed room nobody comes up anyway: _leads_away), by the
## spawning itself: ash, by day.
func _check_tried() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	d.map_id = Config.MAP_SURFACE
	var r: Rect2i = Rect2i(10, 12, 14, 2)  # the upper row is the wall's face
	_wall_in(d, r)
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.spawning = true
	a.spawn_cells.clear()
	for x: int in range(r.position.x, r.end.x):
		a.spawn_cells.append(Vector2i(x, 13))
	var far: Player = Player.new()
	add_node(far)
	far.setup(d, "paladin", Arena.spawn_feet(Vector2i(50, 35)))
	for lit: bool in [false, true]:
		if lit:
			d.set_value(WorldData.Layer.PLACEABLE, Vector2i(17, 12), WorldData.PLACEABLE_TORCH)
		check(Shelter.holds(d, Vector2i(13, 13)) == lit, "fourteen tiles of floor, lit: %s" % lit)
		var came: int = 0
		for i: int in 40:
			came += 1 if a.try_spawn([far] as Array[Player]) != null else 0
			a.heretics.clear()
		check(came == 0 if lit else came > 0, "%d of 40 came up in it" % came)


func _wall_in(d: WorldData, r: Rect2i) -> void:
	for y: int in range(r.position.y - 1, r.end.y + 1):
		for x: int in range(r.position.x - 1, r.end.x + 1):
			if not r.has_point(Vector2i(x, y)):
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.WALL, Vector2i(r.position.x + 2, r.end.y), Walls.pack(Walls.KIND_DOOR, 0))


## A named root does not come up in a shelter either.
func _check_root() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	d.map_id = Config.MAP_DUNGEON2
	_wall_in(d, Rect2i(10, 11, 7, 3))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(24, 13)), HereticSim.ROOT)
	var c: Vector2i = Vector2i(13, 13)
	d.set_value(WorldData.Layer.CORRUPTION, c, 1)
	check(a._comes_up(h, c), "corrupted ground in a dark room: a root may come up")
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 13), WorldData.PLACEABLE_LANTERN)
	check(not a._comes_up(h, c), "in a shelter it may not")


## The lantern's card tells of the road where the rule is in force, of a lit room elsewhere. (A session: the rule is its host's, Main has no arenas there.)
func _check_words() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_no_spawn"), "--no-save"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main._physics_process(1.0 / 60.0)
	check(main.arenas[Config.MAP_SURFACE].road_on and NamesKo.item_note(Building.LANTERN).ends_with(NamesKo.LANTERN_ROAD), "played alone: the road's words")
	main.arenas.erase(Config.MAP_SURFACE)
	main.combat_on = false
	main._physics_process(1.0 / 60.0)
	check(NamesKo.item_note(Building.LANTERN).ends_with(NamesKo.LANTERN_ROOM), "no arena of its own: a lit room's")
	main.queue_free()
	await await_frames(1)
