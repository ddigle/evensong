extends "res://tests/base_test.gd"
## The wild herbs, mushrooms and stones that come back in the morning (world/wild_growth.gd), and that the lone game does it as a day begins.


func run() -> Array[String]:
	_check_full()
	_check_back()
	_check_places()
	_check_ring()
	_check_kept()
	_check_sown()
	_check_sown_waits()
	_check_open_land()
	_check_rain()
	_check_entrance()
	_check_kept_by_entrance()
	await _check_entrance_told()
	await _check_ring_told()
	await _check_one_by_one()
	await _check_kept_told()
	await _check_guest_told()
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
		var wet: Array[EditLog.WorldEdit] = WildGrowth.edits(d, 2, true)
		check_eq([WildGrowth.count_of(wet, &"wild"), WildGrowth.count_of(wet, &"mushroom"), WildGrowth.count_of(wet, &"stone")], [6, 12, 7],
			"after rain twice the mushrooms, and them alone")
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
			var altar: Rect2i = d.altar_rect
			d.altar_rect = Rect2i()
			check(WildGrowth.ring(d, day, bodies).is_empty(), "the altar carried: none")
			d.altar_rect = altar
			_apply(d, ring)
			check(WildGrowth.ring(d, day, bodies).is_empty(), "one stands: no second")
			for e: EditLog.WorldEdit in ring:
				d.set_value(e.layer, e.cell, 0)
	check(foggy >= 8 and whole >= foggy * 3 / 4, "a ring on most mornings in fog: %d of %d" % [whole, foggy])
	check_eq(NamesKo.ring_grew(Vector2(0, -50)), "안개 낀 아침, 북쪽 들에 버섯이 둥글게 돋았습니다", "the note says where")


## The rules of a tile where no village hides them: its land takes in all the light there is.
func _check_open_land() -> void:
	var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, Village.Kind.NONE)
	_strip(d)
	d.progress = WorldProgress.new()
	var narrow: SafeZone = SafeZone.for_world(d)
	d.progress.altar_tier = 2
	var wide: SafeZone = SafeZone.for_world(d)
	var lost: int = 0
	var free: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			var far: float = ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(wide.center)
			if not WildGrowth.spot_ok(d, c, Terrain.GRASS, wide):
				lost += 1 if WildGrowth.spot_ok(d, c, Terrain.GRASS, narrow) else 0
				continue
			check(far >= wide.radius + Config.GATHER_CLEARANCE_TILES * Config.TILE, "out of the light as wide as it is now: %s" % c)
			free.append(c)
	check(lost > 50, "the altar raised: its wider light takes %d tiles" % lost)
	check(free.size() > 1000, "open land: %d tiles" % free.size())
	var grown: Array[EditLog.WorldEdit] = WildGrowth.edits(d, 2)
	check(grown.size() == 19 and grown.all(func(e: EditLog.WorldEdit) -> bool:
		return WildGrowth.spot_ok(d, e.cell, d.terrain_at(e.cell), wide)), "what grows keeps to such tiles")
	var at: Vector2i = free[free.size() / 2]
	d.set_value(WorldData.Layer.WALL, at, Walls.KIND_STONE)
	check(not WildGrowth.spot_ok(d, at, Terrain.GRASS, wide), "not on a wall")
	d.set_value(WorldData.Layer.WALL, at, 0)
	d.set_value(WorldData.Layer.WALL, at + Vector2i(0, -1), Walls.KIND_STONE)
	check(not WildGrowth.spot_ok(d, at, Terrain.GRASS, wide), "nor on the tile a wall's face covers")
	d.set_value(WorldData.Layer.WALL, at + Vector2i(0, -1), 0)
	check(WildGrowth.spot_ok(d, at, Terrain.GRASS, wide), "the wall gone: free again")
	var id: int = d.new_drop_id()
	d.drops[id] = WorldData.Drop.new(id, &"log", 1, ItemDB.Grade.NONE, at * Config.TILE + Vector2i(8, 8))
	check(not WildGrowth.spot_ok(d, at, Terrain.GRASS, wide), "nor where something lies")
	d.drops.erase(id)
	d.altar_rect = Rect2i()
	check(WildGrowth.edits(d, 2, true).is_empty(), "the altar carried: nothing grows, its place stays free")


func _check_rain() -> void:
	var wet: int = 0
	var wrong: int = 0
	for world_seed: int in [1, 2, 3, 4, 5]:
		for day: int in range(1, 81):
			var ends_in_rain: bool = Weather.kind_of(world_seed, day, Weather.SLOTS - 1) == Weather.Kind.RAIN
			wet += 1 if ends_in_rain else 0
			wrong += 1 if WildGrowth.rained_on(world_seed, day) != ends_in_rain else 0
	check_eq(wrong, 0, "a wet morning: the night before ended in rain")
	check_between(wet, 60, 140, "about a quarter of 400 mornings")


## Who spent the foggy morning below hears of the ring as he comes up, once.
## Round the first dungeon's entrance, once its shrine is broken: three healing herbs, made up each morning, near it, on clean grass; the fields have theirs besides.
func _check_entrance() -> void:
	for kind: Village.Kind in [Village.Kind.RIVER, Village.Kind.OAK] as Array[Village.Kind]:
		for world_seed: int in [1, 2, 3]:
			var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
			for c: Vector2i in WildGrowth.entrance_herbs(d):
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
			var way: Rect2i = SurfaceGen.entrance_rect(d)
			var first: Array[EditLog.WorldEdit] = WildGrowth.by_entrance(d, 5)
			check(first.size() == WildGrowth.ENTRANCE_HERBS and first.all(func(e: EditLog.WorldEdit) -> bool:
				return way.grow(WildGrowth.ENTRANCE_REACH[0]).has_point(e.cell) and e.value == WorldItems.value_of(&"wild_healing") and d.terrain_at(e.cell) == Terrain.GRASS),
				"seed %d: three near it" % world_seed)
			check(WildGrowth.by_entrance(d, 5, [Villagers.feet(way.end)] as Array[Vector2]).is_empty(), "none while somebody would see them come")
			_apply(d, first)
			check(WildGrowth.by_entrance(d, 6).is_empty(), "all there: no more")
			d.set_value(WorldData.Layer.VEGETATION, first[1].cell, 0)
			check_eq(WildGrowth.by_entrance(d, 6).size(), 1, "one picked: one comes")
			_strip(d)
			_apply(d, first)
			check_eq(WildGrowth.count_of(WildGrowth.edits(d, 5, false, [], true), &"wild"), 6 - NoonFlock.kept(&"wild", 5), "the fields' own herbs come back beside them")
			# the ash as far as it reached before the shrine broke
			for y: int in range(way.position.y - 4, way.end.y + 4):
				for x: int in range(way.position.x - 4, way.end.x + 4):
					d.set_value(WorldData.Layer.VEGETATION, Vector2i(x, y), 0)
					d.set_value(WorldData.Layer.CORRUPTION, Vector2i(x, y), CorruptionSpread.ENTRANCE_ZONE)
					if not way.has_point(Vector2i(x, y)):
						d.set_value(WorldData.Layer.FLOOR, Vector2i(x, y), Terrain.ASH)
			var out: Array[EditLog.WorldEdit] = WildGrowth.by_entrance(d, 7)
			check(not out.is_empty() and out.all(func(e: EditLog.WorldEdit) -> bool: return not way.grow(4).has_point(e.cell) and d.terrain_at(e.cell) == Terrain.GRASS), "ash round it: beyond that")


## The notes that stand and the words that wait to be said (Hud.note_while), as they are now.
static func _told(main: Main) -> Array:
	return Array(main.hud._note_texts) + main.hud._kept_back.map(main.hud._words_of).filter(func(t: String) -> bool: return not t.is_empty())


func _says_herbs(main: Main) -> bool:
	return "\n".join(_told(main)).contains("던전 입구 둘레에 약초가")


func _check_entrance_told() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	var d: WorldData = main.world.data
	for c: Vector2i in WildGrowth.entrance_herbs(d):
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	var dawn: Callable = func() -> void:
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.hud._kept_back.clear()
		main.day_clock.set_ticks(DayClock.cycle() - 1)
		main._show_daylight()
		main.step_day()
	check(main.spread != null and main.spread.entrance_open(), "the shrine stands")
	dawn.call()
	check(WildGrowth.entrance_herbs(d).is_empty() and not _says_herbs(main), "nothing comes while it does")
	var below: WorldData = main.spread.dungeon
	below.put_placeable(DungeonGen.shrine_rect(below), WorldData.PLACEABLE_SHRINE_BROKEN)
	dawn.call()
	check(WildGrowth.entrance_herbs(d).size() == WildGrowth.ENTRANCE_HERBS and _says_herbs(main), "the morning after it broke: three, and he is told: %s" % [main.hud._note_texts])
	d.set_value(WorldData.Layer.VEGETATION, WildGrowth.entrance_herbs(d)[0], 0)
	dawn.call()
	check(WildGrowth.entrance_herbs(d).size() == WildGrowth.ENTRANCE_HERBS and not _says_herbs(main), "one picked comes back; told of once")


func _check_ring_told() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var home: WorldData = main.player.data
	var said: String = NamesKo.ring_grew(Vector2(0, -160))
	main.hud._note_texts.clear()
	main._ring_at = main.player.sim_position + Vector2(0, -160)
	_plant(home, Vector2i((main._ring_at / Config.TILE).floor()), WildGrowth.RING, WildGrowth.RING_OF[0])
	main._note_ring()
	check(not _told(main).has(said), "before the morning's fog: not yet")
	main.player.data = WorldData.new(Vector2i(20, 20))
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	main._note_ring()
	check(not _told(main).has(said) and main._ring_at.is_finite(), "he is below: kept for him")
	main.player.data = home
	main._note_ring()
	main._note_ring()
	check_eq(_told(main).count(said), 1, "up again: told of once")
	main.queue_free()
	await await_frames(1)


func _plant(d: WorldData, middle: Vector2i, round: Array[Vector2i], what: StringName) -> void:
	for off: Vector2i in round:
		d.set_value(WorldData.Layer.VEGETATION, middle + off, WorldItems.value_of(what) if not what.is_empty() else 0)


## A morning that brings everything is told of one thing after the other, with the way from where he is by then; the road's word before the rest if he is below.
func _check_one_by_one() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds: no road
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE
	main.set_physics_process(false)
	main.world_progress().day = 3
	var home: WorldData = main.player.data
	var at: Vector2 = main.player.sim_position
	var middle: Vector2i = Vector2i((at / Config.TILE).floor()) + Vector2i(0, -25)
	check(PilgrimRoad.comes(3) and not PilgrimRoad.posts(home).is_empty(), "setup: the pilgrim is due")
	var bring: Callable = func() -> void:
		var m: Morning = Morning.new()
		m.kept_at = Morning.middle_px(middle + WildGrowth.RING_HEART[0])
		_plant(home, middle, WildGrowth.RING_HEART, WildGrowth.HEART_OF[0])
		m.tales = {&"farmer": at + Vector2(400, 0)}
		main.take_morning(m)
		main.hud._kept_back.clear()
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
		main.hud.say_kept_back()
		check(main.hud._note_texts.size() == 1 and main.hud._note_texts[0].begins_with(NamesKo.DAWN), "the dawn's word by itself: %s" % [main.hud._note_texts])
	var next: Callable = func() -> String:
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.hud.say_kept_back()
		return main.hud._note_texts[0] if main.hud._note_texts.size() == 1 else str(main.hud._note_texts)
	bring.call()
	check_eq(next.call(), NamesKo.ring_kept(Vector2(0, -50)), "as that goes the ring's herbs")
	main.player.teleport(at + Vector2(800, 0))
	check_eq(next.call(), NamesKo.tale_new(&"farmer", Vector2(-50, 0)), "then the scarecrow, the way it lies now")
	check(str(next.call()).contains("순례자") and str(next.call()) == NamesKo.LANTERN_HOW and main.hud._kept_back.is_empty(), "the road's last, each once")
	# below at dawn: the road's, and the rest when he is up
	main.player.teleport(at)
	main.player.data = WorldData.new(Vector2i(20, 20))
	bring.call()
	check(main.hud._kept_back.size() == 2 and str(next.call()).contains("순례자"), "below: the road's before them")
	main.player.data = home
	main._note_ring()
	check(main.hud._kept_back.size() == 3 and str(next.call()) == NamesKo.LANTERN_HOW and str(next.call()) == NamesKo.ring_kept(Vector2(0, -50)), "up again: the ring's")
	main.player.data = WorldData.new(Vector2i(20, 20))
	check_eq(next.call(), NamesKo.tale_new(&"farmer", Vector2(50, 0)), "and down the stairs with one still to come: the way it lay from there")
	main.player.data = home
	# no news any more: what is picked bare, and where he has been while its word waited
	bring.call()
	main.player.teleport(at + Vector2(400, 0))
	main.hud.say_kept_back()
	main.player.teleport(at)
	_plant(home, middle, WildGrowth.RING_HEART, &"")
	check(str(next.call()).contains("순례자"), "neither the herbs he picked nor the scarecrow he went to: %s" % [_told(main)])
	main.queue_free()
	await await_frames(1)


## A ring left whole for a day has herbs in its middle the next morning; one that is picked from has none.
func _check_kept() -> void:
	var seen: int = 0
	var kinds: Dictionary[int, bool] = {}
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = _world(world_seed)
		for day: int in range(2, 30):
			check(WildGrowth.kept(d, day).is_empty(), "no ring stands: nothing (day %d)" % day)
			var ring: Array[EditLog.WorldEdit] = WildGrowth.ring(d, day)
			if ring.is_empty():
				continue
			seen += 1
			_apply(d, ring)
			var middle: Vector2i = ring[0].cell - WildGrowth.RING[0]
			check(WildGrowth.kept(d, day).is_empty(), "the morning it came: nothing yet")
			var herbs: Array[EditLog.WorldEdit] = WildGrowth.kept(d, day + 1)
			kinds[herbs[0].value if not herbs.is_empty() else 0] = true
			check(herbs.size() == 3 and WildGrowth.count_of(herbs, &"wild") == herbs.size(), "the next: %d herbs" % herbs.size())
			for e: EditLog.WorldEdit in herbs:
				check((e.cell - middle).length() < 2.0 and Config.GATHER_ON_GRASS.has(WorldItems.gatherable_for(e.value)) and e.value == herbs[0].value, "common ones, of a kind, in its middle: %s" % (e.cell - middle))
			check(_same(herbs, WildGrowth.kept(d, day + 1)), "the same herbs whoever asks")
			var altar: Rect2i = d.altar_rect
			d.altar_rect = Rect2i()
			check(WildGrowth.kept(d, day + 1).is_empty(), "the altar carried: nothing grows")
			d.altar_rect = altar
			d.set_value(WorldData.Layer.VEGETATION, ring[3].cell, 0)
			check(WildGrowth.kept(d, day + 1).is_empty(), "one picked: none")
			d.set_value(WorldData.Layer.VEGETATION, ring[3].cell, WorldItems.value_of(WildGrowth.RING_OF[0 if ring[3].value != WorldItems.value_of(WildGrowth.RING_OF[0]) else 1]))
			check(WildGrowth.kept(d, day + 1).is_empty(), "another mushroom in its place: none")
			d.set_value(WorldData.Layer.VEGETATION, ring[3].cell, ring[3].value)
			d.set_value(WorldData.Layer.PLACEABLE, middle + WildGrowth.RING_HEART[0], WorldData.PLACEABLE_LANTERN)
			check_eq(WildGrowth.kept(d, day + 1).size(), herbs.size() - 1, "a lantern in it: none on that tile")
			d.set_value(WorldData.Layer.PLACEABLE, middle + WildGrowth.RING_HEART[0], WorldData.PLACEABLE_NONE)
			check(WildGrowth.kept(d, day + 2).is_empty(), "the morning after that: none, as nearly always")
			for e: EditLog.WorldEdit in ring:
				d.set_value(e.layer, e.cell, 0)
	check(seen >= 20, "rings enough to tell: %d" % seen)
	check_eq(kinds.size(), WildGrowth.HEART_OF.size(), "one ring has these herbs, another those")
	# an old ring that stands by chance where one would have come up yesterday, had there been fog
	var d: WorldData = _world(1)
	var clear: int = 2
	while Weather.kind_of(1, clear, 0) == Weather.Kind.FOG:
		clear += 1
	var rng: RandomNumberGenerator = WildGrowth._ring_rng(d, clear)
	var value: int = WildGrowth._ring_value(rng)
	var at: Vector2i = Vector2i(-1, -1)
	while at.x < 0 or not (WildGrowth.RING + WildGrowth.RING_HEART).all(func(off: Vector2i) -> bool: return WildGrowth.spot_ok(d, at + off, Terrain.GRASS, SafeZone.for_world(d))):
		at = WildGrowth._ring_middle(rng, d)
	for off: Vector2i in WildGrowth.RING:
		d.set_value(WorldData.Layer.VEGETATION, at + off, value)
	check(WildGrowth.kept(d, clear + 1).is_empty(), "no fog yesterday: it is an old one, none")


## After a windy afternoon or night one sprout stands on a bare plot in the light, of what grows there already; not while one waits for water.
func _check_sown() -> void:
	var seen: int = 0
	var spots: Dictionary[Vector2i, bool] = {}
	for world_seed: int in [1, 2, 3]:
		for kind: int in [Farming.KIND_NONE, Farming.KIND_BUFF, Farming.KIND_POISON]:
			var d: WorldData = _world(world_seed)
			var soil: Array[Vector2i] = WildGrowth._cells_of(d, Terrain.SOIL)
			if kind != Farming.KIND_NONE:
				d.set_value(WorldData.Layer.VEGETATION, soil[0], Farming.Field.new(kind, 3).value())
			for day: int in range(2, 22):
				var got: Array[EditLog.WorldEdit] = WildGrowth.sown(d, day)
				var blew: bool = Weather.kind_of(world_seed, day - 1, 2) == Weather.Kind.WIND or Weather.kind_of(world_seed, day - 1, 3) == Weather.Kind.WIND
				check_eq(got.size(), 1 if blew else 0, "seed %d day %d, wind %s: sprouts" % [world_seed, day, blew])
				if got.is_empty():
					continue
				seen += 1
				var c: Vector2i = got[0].cell
				spots[c] = true
				var f: Farming.Field = Farming.Field.of(got[0].value)
				check(Farming.is_tilled(d, c) and d.get_value(WorldData.Layer.VEGETATION, c) == 0 and Farming.withers_at(d, c).is_empty(), "on a bare plot where it lives: %s" % c)
				check(f.stage == WildGrowth.SPROUT_STAGE and not f.wet and not f.withered and f.kind == (Farming.KIND_BUFF if kind == Farming.KIND_BUFF else Farming.KIND_HEALING),
					"a sprout of what grows there, never the herbalist's: %s" % f.describe())
				check(_same(got, WildGrowth.sown(d, day)), "the same whoever asks")
				var by: Array[Vector2] = [(Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE]
				var other: Array[EditLog.WorldEdit] = WildGrowth.sown(d, day, by)
				check(other.is_empty() or other[0].cell != c, "not under somebody's feet")
				var altar: Rect2i = d.altar_rect
				d.altar_rect = Rect2i()
				check(WildGrowth.sown(d, day).is_empty(), "the altar carried: none")
				d.altar_rect = altar
				# all but that plot sown or wet: a wet one keeps its water; one that waits for water keeps others away
				var was: PackedByteArray = d.layers[WorldData.Layer.VEGETATION].duplicate()
				for s: Vector2i in soil:
					d.set_value(WorldData.Layer.VEGETATION, s, Farming.Field.new(0, 0, true).value() if s == c else Farming.Field.new(1, 2).value())
				var last: Array[EditLog.WorldEdit] = WildGrowth.sown(d, day)
				check(last.size() == 1 and last[0].cell == c and Farming.Field.of(last[0].value).wet, "on wet soil it is wet")
				d.set_value(WorldData.Layer.VEGETATION, soil[1] if soil[1] != c else soil[2], Farming.Field.new(1, 1).value())
				check(WildGrowth.sown(d, day).is_empty(), "one waits for water: no more")
				for s: Vector2i in soil:
					d.set_value(WorldData.Layer.VEGETATION, s, Farming.Field.new(1, 2).value())
				check(WildGrowth.sown(d, day).is_empty(), "no plot is bare: none")
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
				d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_BAG)
				check(WildGrowth.sown(d, day).is_empty(), "a bag lies on the only bare one: none")
				d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)
				d.set_value(WorldData.Layer.CORRUPTION, c + Vector2i.RIGHT, 1)
				check(WildGrowth.sown(d, day).is_empty(), "corruption beside it: it would wither, none")
				d.set_value(WorldData.Layer.CORRUPTION, c + Vector2i.RIGHT, 0)
				for i: int in was.size():
					if d.layers[WorldData.Layer.VEGETATION][i] != was[i]:
						d.set_value(WorldData.Layer.VEGETATION, Vector2i(i % d.size.x, i / d.size.x), was[i])
	check(seen >= 30 and spots.size() >= 5, "often enough, and not always there: %d on %d plots" % [seen, spots.size()])


## What keeps the wind's sprout away from the one bare plot there is, and what does not.
func _check_sown_waits() -> void:
	var d: WorldData = _world(1)
	var soil: Array[Vector2i] = WildGrowth._cells_of(d, Terrain.SOIL)
	var windy: Array[int] = []
	for w: int in range(2, 60):
		if WildGrowth.blew_on(d.world_seed, w - 1):
			windy.append(w)
	var cells: Dictionary[Vector2i, bool] = {}
	for w: int in windy:
		cells[WildGrowth.sown(d, w)[0].cell] = true
	check(cells.size() >= 4, "in one world another plot another day: %d over %d mornings" % [cells.size(), windy.size()])
	for c: Vector2i in soil:
		d.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(1, 2).value())
	var bare: Vector2i = soil[0]
	d.set_value(WorldData.Layer.VEGETATION, bare, 0)
	var day: int = windy[0]
	check_eq(WildGrowth.sown(d, day).size(), 1, "the one bare plot")
	var middle: Vector2 = (Vector2(bare) + Vector2(0.5, 0.5)) * Config.TILE
	for off: Vector2 in [Vector2.RIGHT, Vector2.UP] as Array[Vector2]:
		var near: Array[Vector2] = [middle + off * 1.9 * Config.TILE]
		var clear: Array[Vector2] = [middle + off * 2.1 * Config.TILE]
		check(WildGrowth.sown(d, day, near).is_empty() and not WildGrowth.sown(d, day, clear).is_empty(), "not within two tiles of somebody (%s)" % off)
	var id: int = d.new_drop_id()
	d.drops[id] = WorldData.Drop.new(id, &"log", 1, ItemDB.Grade.NONE, bare * Config.TILE + Vector2i(8, 8))
	check(WildGrowth.sown(d, day).is_empty(), "something lies on it: none")
	d.drops.erase(id)
	# stage, wet, withered: whether the wind still sows
	for row: Array in [[0, false, false, false], [0, true, false, true], [1, false, false, false], [1, true, false, true], [1, false, true, true],
			[2, false, false, true], [4, false, false, true], [4, false, true, true]] as Array[Array]:
		var stage: int = row[0]
		var wet: bool = row[1]
		var withered: bool = row[2]
		d.set_value(WorldData.Layer.VEGETATION, soil[1], Farming.Field.new(1, stage, wet, false, withered).value())
		check_eq(not WildGrowth.sown(d, day).is_empty(), row[3], "beside a crop at stage %d, wet %s, withered %s" % [stage, wet, withered])


func _same(a: Array[EditLog.WorldEdit], b: Array[EditLog.WorldEdit]) -> bool:
	return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return a[i].cell == b[i].cell and a[i].value == b[i].value)


## The lone game: the ring of a foggy morning left alone, the day goes by, the herbs are there and told of.
func _check_kept_told() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var day: int = 2
	while Weather.kind_of(d.world_seed, day, 0) != Weather.Kind.FOG or Weather.kind_of(d.world_seed, day + 1, 0) == Weather.Kind.FOG:
		day += 1
	_dawn(main, day)
	check(main._ring_at.is_finite() and not main._kept_at.is_finite(), "a ring this morning")
	var middle: Vector2i = Vector2i((main._ring_at / Config.TILE).floor())
	_dawn(main, day + 1)
	for off: Vector2i in WildGrowth.RING_HEART:
		check(WildGrowth.HEART_OF.has(WorldItems.gatherable_at(d, middle + off)), "a herb in its middle: %s" % off)
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	var said: String = NamesKo.ring_kept(main._kept_at - main.player.sim_position)
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	main._note_ring()
	check_eq(_told(main).count(said), 1, "told of once")
	check(not "\n".join(_told(main)).contains("둥글게"), "no new ring to tell of")
	# the wind's sprout: the farm takes it up, and it grows once watered
	var blown: int = 2
	while not WildGrowth.blew_on(d.world_seed, blown - 1):
		blown += 1
	for c: Vector2i in WildGrowth._cells_of(d, Terrain.SOIL):
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	main.farms[Config.MAP_SURFACE].plots.clear()
	_dawn(main, blown)
	check_eq(main.farms[Config.MAP_SURFACE].plots.size(), 1, "the farm has it among its plots")
	for c: Vector2i in WildGrowth._cells_of(d, Terrain.SOIL):
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	# he stands by the only bare plot as the day begins: none before his eyes
	var plots: Array[Vector2i] = WildGrowth._cells_of(d, Terrain.SOIL)
	for c: Vector2i in plots:
		d.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(1, 2).value() if c != plots[0] else 0)
	var stood: Vector2 = main.player.sim_position
	main.player.sim_position = (Vector2(plots[0]) + Vector2(0.5, 0.5)) * Config.TILE
	_dawn(main, blown)
	check_eq(d.get_value(WorldData.Layer.VEGETATION, plots[0]), 0, "not where he stands")
	main.player.sim_position = stood
	_dawn(main, blown)
	check(d.get_value(WorldData.Layer.VEGETATION, plots[0]) != 0, "he went: there it is")
	for c: Vector2i in plots:
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	# the two flags leave one who is on another map where he is
	main.player.data = WorldData.new(Vector2i(20, 20))
	main.hud._note_texts.clear()
	main.put_test_sown()
	main.put_test_ring()
	check(main.player.sim_position == stood and main.hud._note_texts.is_empty() and plots.all(func(c: Vector2i) -> bool: return d.get_value(WorldData.Layer.VEGETATION, c) == 0),
		"--test-sown, --test-ring: nothing for one below")
	main.player.data = d
	main.put_test_sown()
	var sprouts: Array[Vector2i] = WildGrowth._cells_of(d, Terrain.SOIL).filter(func(c: Vector2i) -> bool: return d.get_value(WorldData.Layer.VEGETATION, c) != 0)
	check(sprouts.size() == 1 and (sprouts[0] - Aim.feet_cell(main.player.sim_position)).length() <= 2.0, "--test-sown: he stands beside the one: %s" % [sprouts])
	main.hud._note_texts.clear()
	main._ring_due = false
	main.put_test_ring()
	check("\n".join(_told(main)).contains("북쪽"), "--test-ring: and it is told of: %s" % [_told(main)])
	check(d.get_value(WorldData.Layer.VEGETATION, Aim.feet_cell(main.player.sim_position) + Vector2i(0, -5) + WildGrowth.RING_HEART[0]) == WorldItems.value_of(WildGrowth.HEART_OF[0]), "--test-ring: he stands before one")
	main.queue_free()
	Village.new_kind = Village.Kind.NONE
	await await_frames(1)


## The herbs in yesterday's ring come up by the first dungeon's entrance: a guest (Morning.look) takes them neither for the entrance's own, three as they are,
## nor off the fields' count.
func _check_kept_by_entrance() -> void:
	var met: int = 0
	for world_seed: int in range(1, 9):
		var whole: WorldData = _world(world_seed)
		for day: int in range(2, 400):
			if met >= 3:
				break
			var ring: Array[EditLog.WorldEdit] = WildGrowth.ring(whole, day)
			if ring.is_empty() or not SurfaceGen.entrance_rect(whole).grow(WildGrowth.ENTRANCE_REACH[-1]).has_point(ring[0].cell):
				continue
			var d: WorldData = _world(world_seed)
			_apply(d, ring)
			var herbs: Array[EditLog.WorldEdit] = WildGrowth.kept(d, day + 1)
			var by: int = herbs.filter(func(e: EditLog.WorldEdit) -> bool: return WildGrowth.is_by_entrance(d, e.cell, e.value)).size()
			if by < WildGrowth.ENTRANCE_HERBS:
				continue
			met += 1
			_apply(d, herbs)
			d.progress = WorldProgress.new()
			d.progress.day = day + 1
			var m: Morning = Morning.look(d, [], {Morning.BY_ENTRANCE: by, &"wild": 1})
			check(not m.herbs_at.is_finite() and m.kept_at.is_finite(), "seed %d, day %d: the ring's, not the entrance's" % [world_seed, day])
			check(m.grown != NamesKo.Grown.NONE, "and the one of the fields is not taken for the ring's")
			check(Morning.look(d, [], {Morning.BY_ENTRANCE: by + 3}).herbs_at.is_finite(), "three more: its own")
	check(met > 0, "setup: a ring of healing herbs by the entrance")


## A session's guest (Main._look_for_morning): the word of a morning a moment after it, and what it brought once he is on the surface.
func _check_guest_told() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE
	main.set_physics_process(false)
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	var foggy: int = 3
	while Weather.kind_of(d.world_seed, foggy, 0) != Weather.Kind.FOG:
		foggy += 1
	var wait: Callable = func() -> void:
		for i: int in Main.MORNING_WAIT_TICKS + 2:
			main._look_for_morning()
	wait.call()
	main.net.client.hour = NetProtocol.WorldState.new()
	p.day = foggy - 1  # the day he came in on
	main.hud._note_texts.clear()
	wait.call()
	check(main.hud._note_texts.is_empty(), "the day he came in on is no morning: %s" % [main.hud._note_texts])
	p.begin_day(foggy)
	for e: EditLog.WorldEdit in WildGrowth.ring(d, foggy):
		main.world.apply_edit(e)
	main.net.client.sprung = {&"mushroom": 9}  # the ring's eight, and one that came up by itself
	wait.call()
	check(main.hud._note_texts.is_empty(), "the host's dawn is late: he waits for it")
	main.net.client.hour.day = foggy
	main._look_for_morning()
	check(main.hud._note_texts.is_empty(), "not at once: it is on its way")
	wait.call()
	var ring: String = NamesKo.ring_grew(Morning.middle_px(WildGrowth.ring_there(d, foggy)) - main.player.sim_position)
	var grown: String = NamesKo.dawn(NamesKo.Grown.AFTER_RAIN if WildGrowth.rained_on(d.world_seed, foggy - 1) else NamesKo.Grown.SOME)
	check(_told(main).count(ring) == 1 and _told(main).count(grown) == 1, "what came up and the ring, each once: %s" % [_told(main)])
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	wait.call()
	check(_told(main).is_empty(), "and no more that day")
	# below as the next one breaks: the bare word there, the rest when he is up
	main.current_map = Config.MAP_DUNGEON
	p.tales[&"farmer"] = VillageTales.GIVES
	p.served.append(&"farmer")
	main._look_for_morning()
	p.begin_day(foggy + 1)
	main.net.client.hour.day = foggy + 1
	wait.call()
	var tale: String = NamesKo.tale_new(&"farmer", VillageTales.foot(d, &"farmer") - main.player.sim_position)
	check_eq(_told(main), [NamesKo.dawn(NamesKo.Grown.NONE)], "below: only that it is morning")
	p.begin_day(foggy + 2)
	main.net.client.hour.day = foggy + 2
	wait.call()
	main.current_map = Config.MAP_SURFACE
	main._look_for_morning()
	check_eq(_told(main).count(tale), 1, "up again two mornings on: the farmer's scarecrow: %s" % [_told(main)])
	# herbs by the first dungeon's entrance: told of on the first morning that brings all of them
	for day: int in [foggy + 3, foggy + 4, foggy + 5] as Array[int]:
		main.hud._note_texts.clear()
		main.hud._kept_back.clear()
		p.begin_day(day)
		main.net.client.hour.day = day
		main.net.client.sprung = {Morning.BY_ENTRANCE: WildGrowth.ENTRANCE_HERBS - int(day == foggy + 3)}
		_apply(d, WildGrowth.by_entrance(d, day))
		wait.call()
		check_eq(_says_herbs(main), day == foggy + 4, "the herbs by the entrance, day %d: %s" % [day, _told(main)])
	# ground taken back round a broken shrine: told of the same way, once
	var by: Vector2i = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)[0].position
	d.set_value(WorldData.Layer.PLACEABLE, by, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	_apply(d, Purify.edits_for(d, Reclaimed.round_of(by)))
	for c: Vector2i in Reclaimed.lying(d, by):
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	for day: int in [foggy + 6, foggy + 7] as Array[int]:
		main.hud._note_texts.clear()
		main.hud._kept_back.clear()
		p.begin_day(day)
		main.net.client.hour.day = day
		var back: Array[EditLog.WorldEdit] = Reclaimed.grows(d, day)
		main.net.client.sprung.clear()
		if not back.is_empty():
			main.net.client.sprung = {Reclaimed.GREW: back.size()}
			Reclaimed.note_grew(main.net.client.sprung, d, by)
		_apply(d, back)
		wait.call()
		var said: String = NamesKo.reclaimed_grew(d, [by] as Array[Vector2i], Morning.middle_px(by) - main.player.sim_position)
		check_eq(_told(main).count(said), int(day == foggy + 6), "ground taken back, day %d: %s" % [day, _told(main)])
	main.net.role = NetSession.Role.OFFLINE
	main.net.client = null
	main.queue_free()


## The dawn of day `day` in `main`, played alone.
static func _dawn(main: Main, day: int) -> void:
	main.world_progress().day = day
	main._break_day(VillageTales.standing(main.world_progress()))
