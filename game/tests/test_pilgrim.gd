extends "res://tests/base_test.gd"
## The pilgrims' road (world/pilgrim_road.gd) and who comes in by it (world/pilgrim.gd).


const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]


func run() -> Array[String]:
	_check_places()
	_check_lamps()
	_check_one_each()
	_check_guards()
	await _check_night()
	_check_late()
	_check_barred()
	await _check_main()
	return failures


func _world(world_seed: int, tier: int = 0, kind: int = Village.Kind.OAK) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d, [])):
		d.set_value(e.layer, e.cell, e.value)
	return d


## Lanterns on the first `n` places wanted.
func _light(d: WorldData, n: int) -> void:
	for i: int in n:
		var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
		if left.is_empty():
			return
		d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)


## In each village, at each tier: places outside the altar's light that all take a lantern, and a way along all of them to the altar.
func _check_places() -> void:
	check_eq(range(1, 13).filter(func(day: int) -> bool: return PilgrimRoad.comes(day)), [3, 7, 11], "every fourth day")
	for kind: int in KINDS:
		for world_seed: int in [1, 2, 3, 4]:
			for tier: int in [0, 1, 2]:
				var d: WorldData = _world(world_seed, tier, kind)
				var here: String = "village %d seed %d tier %d" % [kind, world_seed, tier]
				var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
				var second: int = all.filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 1).size()
				check(all.size() - second >= 2 and all.size() <= 14 and (second > 0) == (tier >= Config.ENTRANCE2_TIER), "a road that ends: %d places, %d on the second, %s" % [
					all.size(), second, here])
				for p: PilgrimRoad.Post in all:
					var c: Vector2i = PilgrimRoad.spot(d, p)
					check(c.x >= 0 and p.lamp.x < 0, "a lantern can be built by %s, %s" % [p.at, here])
					check(Villagers.feet(p.at).distance_to(d.altar_center_px()) > WorldProgress.radius_px(d), "%s lies outside the light, %s" % [p.at, here])
				var asked: int = PilgrimRoad.wanted(all).size()
				check(asked >= 1 and asked <= PilgrimRoad.STRETCH, "a stretch at once: %d" % asked)
				_light(d, 20)
				all = PilgrimRoad.posts(d)
				check(PilgrimRoad.wanted(all).is_empty(), "each lamp built where one is wanted lights its place, %s" % here)
				for road: int in ([0, 1] if second > 0 else [0]) as Array[int]:
					var lamps: Array[PilgrimRoad.Post] = PilgrimRoad.lit(all, road)
					var way: PackedVector2Array = PilgrimRoad.way(d, lamps)
					check(way.size() > 1 and way[-1].distance_to(d.altar_center_px()) < Config.PRAYER_CIRCLE_RADIUS_PX + 3.0 * Config.TILE, "a way to the altar, road %d, %s" % [road, here])
					for p: PilgrimRoad.Post in lamps:
						var least: float = INF
						for at: Vector2 in way:
							least = minf(least, at.distance_to(Villagers.feet(p.lamp)))
						check(least <= (PilgrimRoad.NEAR + 1.0) * Config.TILE, "it leads by the lamp of %s, %s" % [p.at, here])
	check(PilgrimRoad.posts(null).is_empty(), "no world: no road")
	check(PilgrimRoad.posts(SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.NONE)).is_empty(), "no village: none either")


func _check_lamps() -> void:
	var d: WorldData = _world(1, 1)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).is_empty(), "dark: nobody comes")
	_light(d, 1)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).is_empty(), "one lamp of a stretch is not yet a way")
	_light(d, 2)
	check_eq(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).size(), 3, "a stretch lit whole: he follows it")
	_light(d, 20)
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	check(PilgrimRoad.wanted(all).is_empty(), "all lit: nothing wanted")
	check(PilgrimRoad.followed(all, 3)[0].road == 0 and PilgrimRoad.followed(all, 7)[0].road == 1, "by the two roads in turn")
	d.set_value(WorldData.Layer.PLACEABLE, all[0].lamp, WorldData.PLACEABLE_NONE)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3)[0].road == 1, "one taken away: that road is dark, he takes the other")


## A lantern lights one place only, the nearest: half way between two it is not both's.
func _check_one_each() -> void:
	var d: WorldData = _world(1)
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	for i: int in range(1, all.size()):
		var c: Vector2i = (all[i - 1].at + all[i].at) / 2
		var was: int = d.get_value(WorldData.Layer.PLACEABLE, c)
		d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN)
		check(PilgrimRoad.posts(d).filter(func(p: PilgrimRoad.Post) -> bool: return p.lamp.x >= 0).size() <= 1, "one lantern, one place: %s" % c)
		d.set_value(WorldData.Layer.PLACEABLE, c, was)


## Only a stretch lit whole keeps the night off, and what is kept of it is looked up anew as lanterns come and go.
func _check_guards() -> void:
	var d: WorldData = _world(1, 1)
	var first: Vector2i = PilgrimRoad.spot(d, PilgrimRoad.posts(d)[0])
	var feet: Vector2 = Villagers.feet(first) + Vector2(20, 0)
	check(not PilgrimRoad.guards(d, feet), "dark: none")
	_light(d, 1)
	check(not PilgrimRoad.guards(d, feet), "one lamp of three: not yet")
	_light(d, 2)
	check(PilgrimRoad.guards(d, feet) and not PilgrimRoad.guards(d, feet + Vector2(0, (PilgrimRoad.GUARD + 2.0) * Config.TILE)), "the stretch whole: round its lamps")
	var off: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in [Vector2i(20, 85), Vector2i(100, 85), Vector2i(64, 88)] as Array[Vector2i]:
		if d.get_value(WorldData.Layer.PLACEABLE, c) == 0:
			off = c
	d.set_value(WorldData.Layer.PLACEABLE, off, WorldData.PLACEABLE_LANTERN)
	check(not PilgrimRoad.guards(d, Villagers.feet(off)), "a lantern off the road keeps nothing away")
	check(not PilgrimRoad.guards(_world(2, 1), feet), "another world's lamps are not this one's")
	d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.posts(d)[1].lamp, WorldData.PLACEABLE_NONE)
	check(not PilgrimRoad.guards(d, feet), "one taken away: no more")


func _check_night() -> void:
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = _world(world_seed)
		var parent: Node2D = add_node(Node2D.new()) as Node2D
		var one: Pilgrim = Pilgrim.new()
		one.step(parent, d, 3, Pilgrim.SETS_OUT)
		check(one.way.is_empty() and one.view == null, "a dark road: nobody")
		one.clear()
		_light(d, 20)
		one.step(parent, d, 4, Pilgrim.SETS_OUT)
		check(one.view == null, "nor on another day")
		one.step(parent, d, 3, Pilgrim.SETS_OUT - 1)
		check(one.view == null, "nor before the night")
		var blocked: int = 0
		var leaps: int = 0
		var gifts: int = 0
		var was: Vector2 = Vector2.INF
		var t: int = Pilgrim.SETS_OUT
		while t < DayClock.cycle():
			one.step(parent, d, 3, t, d.altar_center_px())
			if one.view != null and one.view.visible:
				var at: Vector2 = one.spot(d, t).pos
				leaps += 1 if was.is_finite() and at.distance_to(was) > 2.0 else 0
				blocked += 0 if Movement.can_stand(d, at) else 1
				was = at
			gifts += one.gift(d, t).size()
			if t == Pilgrim.LEAVES - 1:
				var far: float = was.distance_to(d.altar_center_px())
				check(not one.view.walking and far > Config.PRAYER_CIRCLE_RADIUS_PX and far < Config.PRAYER_CIRCLE_RADIUS_PX + 3.0 * Config.TILE,
					"he stands by the altar, out of the prayer's circle: %.0f px (seed %d)" % [far, world_seed])
			t += 1
		check(leaps == 0 and gifts == 1, "no leap, one gift (seed %d: %d, %d)" % [world_seed, leaps, gifts])
		check_eq(blocked, 0, "his feet keep to open ground (seed %d)" % world_seed)
		check(one.view == null or not one.view.visible, "gone by the morning (seed %d)" % world_seed)
		one.step(parent, d, 4, 0)
		await await_frames(1)
		check_eq(parent.get_child_count(), 0, "and his picture with him")


## A lamp set up late, one taken away before he leaves, a lamp shut in, and the picture put away.
func _check_late() -> void:
	var d: WorldData = _world(1)
	var one: Pilgrim = Pilgrim.new()
	one.follow(d, 3, Pilgrim.SETS_OUT)
	check(one.way.is_empty(), "dark at nightfall")
	_light(d, 20)
	var late: int = Pilgrim.SETS_OUT + 10 * Pilgrim.LOOK_TICKS
	one.follow(d, 3, late)
	check(one.way.size() > 1 and one.since == late and one.spot(d, late).pos == one.way[0], "lit later that night: he sets out then, from the last lamp")
	one.hide()
	one.follow(d, 3, late + 1)
	check(one.way.size() > 1 and one.gift(d, Pilgrim.LEAVES).size() == 1, "not shown (he is in a dungeon): his night goes on, and he leaves his gift")
	for p: PilgrimRoad.Post in PilgrimRoad.posts(d):
		d.set_value(WorldData.Layer.PLACEABLE, p.lamp, WorldData.PLACEABLE_NONE)
	check(one.gift(d, Pilgrim.LEAVES).is_empty(), "the lamps taken away behind him: nothing")
	one.clear()
	one.follow(d, 3, Pilgrim.SETS_OUT)
	_light(d, 20)
	one.follow(d, 3, (Pilgrim.LEAVES - 600) / Pilgrim.LOOK_TICKS * Pilgrim.LOOK_TICKS)
	check(one.way.is_empty(), "lit as it nearly dawns: too late for tonight")
	# a lamp in a closed room: the way goes by it
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	for y: int in range(-2, 3):
		for x: int in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				d.set_value(WorldData.Layer.WALL, all[1].lamp + Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	check(PilgrimRoad.way(d, PilgrimRoad.lit(all, 0)).size() > 1, "a lamp walled in: he comes all the same")


func _check_barred() -> void:
	var d: WorldData = _world(1)
	_light(d, 20)
	d.altar_rect = Rect2i()
	check(PilgrimRoad.way(d, PilgrimRoad.followed(PilgrimRoad.posts(d), 3)).is_empty(), "the altar carried: no way to it")
	check(NamesKo.road_wants(Vector2(50, -50), 3, false).contains("북동쪽 길에 등불 기둥 3개"), "the morning's word")
	check_eq(NamesKo.road_wants(Vector2.ZERO, 0, true), NamesKo.ROAD_WHOLE, "nothing wanted")
	check_ne(NamesKo.pilgrim_line(0, 0), NamesKo.pilgrim_line(1, 0), "another tale on another visit")


## The whole game, played alone: the morning's word, a lamp built, the night and what lies there in the morning.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	main.day_clock.pinned = false
	main.world_progress().day = 2
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main._show_daylight()
	main.step_day()
	check("\n".join(main.hud._note_texts).contains("등불 기둥 3개를 세우면"), "the third morning: he is due: %s" % [main.hud._note_texts])
	main._ticks_run = 0
	main.step_road()
	check_eq(main.road_wanted.size(), 3, "three beams stand")
	for i: int in 3:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, main.road_wanted[0], WorldData.PLACEABLE_LANTERN))
		main.step_road()
		check_eq(main.hud._note_texts[0], NamesKo.ROAD_LAMP.format({"n": 2 - i}) if i < 2 else NamesKo.ROAD_STRETCH, "lamp %d is told of" % i)
	check_eq(main.hud._note_texts.count(NamesKo.ROAD_STRETCH), 1, "the stretch once")
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.posts(d)[0].lamp, WorldData.PLACEABLE_NONE))
	main.step_road()
	if PilgrimRoad.posts(d).size() > 3:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, PilgrimRoad.posts(d)[3]), WorldData.PLACEABLE_LANTERN))
		main.step_road()
		var more: int = PilgrimRoad.posts(d).filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 0 and p.stretch == 1).size() - 1
		check_eq(main.hud._note_texts[0], NamesKo.ROAD_LAMP.format({"n": more}) if more > 0 else NamesKo.ROAD_STRETCH, "a lamp of the second stretch counts for that one")
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, PilgrimRoad.posts(d)[0]), WorldData.PLACEABLE_LANTERN))
	main.step_road()
	main.day_clock.set_ticks(Pilgrim.SETS_OUT - 1)
	main.step_day()
	main.step_road()
	check(main.hud._note_texts[0] == NamesKo.ROAD_COMES and main.pilgrim.view != null and main.road_wanted.is_empty(), "the night: he comes, no beams: %s" % [main.hud._note_texts])
	main.day_clock.set_ticks(Pilgrim.LEAVES - 1)
	main.step_road()
	main.player.teleport(main.pilgrim.view.position + Vector2(0, 20))
	main.step_road()
	check(main.pilgrim.view.bubble.talking(), "he tells who comes near")
	var before: int = d.drops.size()
	main.world.visible = false
	main.step_road()
	check(main.pilgrim.view == null, "down in a dungeon: no picture")
	main.step_day()
	check_eq(d.drops.size(), before + 1, "a crystal lies there at dawn all the same")
	main.world.visible = true
	var last: WorldData.Drop = d.drops[d.drops.keys().max()]
	check(Element.CRYSTALS.has(last.item) and last.count == 1, "one crystal")
	var o: CliOptions = CliOptions.current()
	var kept: Array = [o.screenshot, o.test_road]
	o.screenshot = "a.png"
	check(main.sky_day() == -1 and main._road_day() == -1, "a screenshot: no day")
	o.test_road = 0
	check_eq(main._road_day(), main.world_progress().day, "but with --test-road the road has one")
	o.screenshot = kept[0]
	o.test_road = kept[1]
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
