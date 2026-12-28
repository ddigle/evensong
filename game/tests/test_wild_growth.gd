extends "res://tests/base_test.gd"
## The wild herbs, mushrooms and stones that come back in the morning (world/wild_growth.gd), and that the lone game does it as a day begins.


func run() -> Array[String]:
	_check_full()
	_check_back()
	_check_places()
	_check_ring()
	return failures


func _world(world_seed: int) -> WorldData:
	return SurfaceGen.generate(world_seed, Config.MAP_SIZE, Village.Kind.OAK)


func _apply(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		d.set_value(e.layer, e.cell, e.value)


func _strip(d: WorldData) -> void:
	for c: Vector2i in WorldItems.gatherable_cells(d):
		d.set_value(WorldData.Layer.VEGETATION, c, 0)


func _check_full() -> void:
	var d: WorldData = _world(1)
	check(WildGrowth.edits(d, 2, true).is_empty(), "nothing taken: nothing grows")


func _check_back() -> void:
	for world_seed: int in [1, 2, 3]:
		var d: WorldData = _world(world_seed)
		_strip(d)
		var first: Array[EditLog.WorldEdit] = WildGrowth.edits(d, 2)
		check_eq([WildGrowth.count_of(first, &"wild"), WildGrowth.count_of(first, &"mushroom"), WildGrowth.count_of(first, &"stone")], [6, 6, 7],
			"a bare field: a quarter of each family (seed %d)" % world_seed)
		var again: Array[EditLog.WorldEdit] = WildGrowth.edits(d, 2)
		check_eq(again.map(func(e: EditLog.WorldEdit) -> Vector2i: return e.cell), first.map(func(e: EditLog.WorldEdit) -> Vector2i: return e.cell),
			"the same morning twice")
		check_eq(WildGrowth.count_of(WildGrowth.edits(d, 2, true), &"mushroom"), 12, "after rain twice the mushrooms")
		_apply(d, first)
		for day: int in range(3, 9):
			_apply(d, WildGrowth.edits(d, day))
		var by_item: Dictionary[StringName, int] = {}
		for c: Vector2i in WorldItems.gatherable_cells(d):
			var id: StringName = WorldItems.gatherable_at(d, c)
			by_item[id] = by_item.get(id, 0) + 1
		var over: int = 0
		for id: StringName in by_item:
			var most: int = Config.GATHER_ON_GRASS.get(id, 0) + Config.GATHER_ON_ASH.get(id, 0)
			over += maxi(by_item[id] - most, 0)
		check_eq(over, 0, "never more of an item than a new world has (seed %d)" % world_seed)
		check(WorldItems.gatherable_cells(d).size() >= 70, "a week later the fields are full again: %d of 74" % WorldItems.gatherable_cells(d).size())


func _check_places() -> void:
	var d: WorldData = _world(1)
	_strip(d)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 2
	var zone: SafeZone = SafeZone.for_world(d)
	var stands: Vector2 = Vector2(30, 30) * Config.TILE
	var bodies: Array[Vector2] = [stands]
	for day: int in range(2, 12):
		for e: EditLog.WorldEdit in WildGrowth.edits(d, day, true, bodies):
			var middle: Vector2 = (Vector2(e.cell) + Vector2(0.5, 0.5)) * Config.TILE
			var on_ash: bool = Config.GATHER_ON_ASH.has(WorldItems.gatherable_for(e.value))
			check(d.terrain_at(e.cell) == (Terrain.ASH if on_ash else Terrain.GRASS) and not Village.near(d, e.cell, 1), "on its own ground, off the village: %s" % e.cell)
			check(not zone.is_in_safe_zone(middle), "out of the light as wide as it is now: %s" % e.cell)
			check(middle.distance_to(stands) >= Config.WILD_AWAY_TILES * Config.TILE, "nothing pops up before somebody's eyes: %s" % e.cell)
	var c: Vector2i = WildGrowth.edits(d, 2)[0].cell
	var ground: int = d.terrain_at(c)
	check(WildGrowth.spot_ok(d, c, ground, zone), "a free tile")
	d.set_value(WorldData.Layer.FLOOR_PIECE, c, 1)
	check(not WildGrowth.spot_ok(d, c, ground, zone), "not on a floor somebody laid")
	d.set_value(WorldData.Layer.FLOOR_PIECE, c, 0)
	d.set_value(WorldData.Layer.PLACEABLE, c + Vector2i(1, 3), WorldData.PLACEABLE_STUMP)
	check(not WildGrowth.spot_ok(d, c, ground, zone), "nor behind a crown")


func _check_ring() -> void:
	var foggy: int = 0
	var whole: int = 0
	for world_seed: int in [1, 2, 3]:
		var d: WorldData = _world(world_seed)
		var zone: SafeZone = SafeZone.for_world(d)
		var bodies: Array[Vector2] = [Vector2(d.size) * Config.TILE / 2.0]
		for day: int in range(2, 22):
			var ring: Array[EditLog.WorldEdit] = WildGrowth.ring(d, day, bodies)
			if Weather.kind_of(world_seed, day, 0) != Weather.Kind.FOG:
				check(ring.is_empty(), "no fog this morning: no ring (day %d)" % day)
				continue
			foggy += 1
			if ring.is_empty():
				continue
			whole += 1
			check(ring.size() == 8 and WildGrowth.count_of(ring, &"mushroom") == 8, "eight mushrooms")
			for e: EditLog.WorldEdit in ring:
				check(WildGrowth.spot_ok(d, e.cell, Terrain.GRASS, zone, bodies) and e.value == ring[0].value, "each on a free tile, all of one kind: %s" % e.cell)
			_apply(d, ring)
			check(WildGrowth.ring(d, day, bodies).is_empty(), "one stands: no second")
			for e: EditLog.WorldEdit in ring:
				d.set_value(e.layer, e.cell, 0)
	check(foggy >= 8 and whole >= foggy * 3 / 4, "a ring on most mornings in fog: %d of %d" % [whole, foggy])
	check_eq(NamesKo.ring_grew(Vector2(0, -50)), "안개 속 북쪽 들에 버섯이 둥글게 돋았습니다", "the note says where")
