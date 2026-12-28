extends "res://tests/base_test.gd"
## Where no enemy comes up (docs/design/foes.md, 발굴; Arena.kept_quiet): in a shelter, and on the surface round the lamps of a stretch of the pilgrims' road
## lit whole. They still walk through there.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")


func run() -> Array[String]:
	_check_road()
	_check_shelter()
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
	var a: Arena = K.game_arena(d, K.pinned("night"))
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
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(by[0]))
	check(Combat.box_outside_light(d, a.safe, h.pos) and Movement.can_stand(d, h.pos), "but one may stand there: it is not the altar's light")
	light(d, 20)
	var way: Rect2i = SurfaceGen.entrance_rect(d)
	var by_way: Array[Vector2i] = []
	var past: Array[Vector2i] = []
	for y: int in range(way.position.y - 6, way.end.y + 6):
		for x: int in range(way.position.x - 6, way.end.x + 6):
			var c: Vector2i = Vector2i(x, y)
			if a.spawn_ok(Arena.spawn_feet(c), none):
				by_way.append(c)
			elif Movement.can_stand(d, Arena.spawn_feet(c)) and PilgrimRoad.guards(d, Arena.spawn_feet(c)):
				past.append(c)
	check(not past.is_empty() and past.all(func(c: Vector2i) -> bool: return not way.grow(3).has_point(c)), "the whole road lit: quiet up to 3 tiles from the way down")
	check(by_way.any(func(c: Vector2i) -> bool: return way.grow(3).has_point(c) and PilgrimRoad.guards(d, Arena.spawn_feet(c))), "but not at its door")
	d.set_value(WorldData.Layer.PLACEABLE, lamp, WorldData.PLACEABLE_NONE)
	check(by.all(func(c: Vector2i) -> bool: return a.spawn_ok(Arena.spawn_feet(c), none)), "a lamp taken away: as before")


func _check_shelter() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var d: WorldData = C.open_world(Vector2i(60, 40))
		d.map_id = map
		var a: Arena = K.kind_arena(d)
		var r: Rect2i = Rect2i(10, 11, 5, 3)
		for y: int in range(r.position.y - 1, r.end.y + 1):
			for x: int in range(r.position.x - 1, r.end.x + 1):
				if not r.has_point(Vector2i(x, y)):
					d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
		d.set_value(WorldData.Layer.WALL, Vector2i(12, r.end.y), Walls.pack(Walls.KIND_DOOR, 0))
		var feet: Vector2 = Arena.spawn_feet(Vector2i(12, 13))
		check(a.spawn_ok(feet, [] as Array[Player]), "a dark room keeps nobody off (map %d)" % map)
		d.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 13), WorldData.PLACEABLE_LANTERN)
		check(Shelter.holds(d, Vector2i(12, 13)) and not a.spawn_ok(feet, [] as Array[Player]), "a shelter does (map %d)" % map)
		check(a.spawn_ok(Arena.spawn_feet(Vector2i(30, 30)), [] as Array[Player]), "outside they come up as before (map %d)" % map)
