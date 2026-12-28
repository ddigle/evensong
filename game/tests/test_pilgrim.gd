extends "res://tests/base_test.gd"
## The pilgrims' road (world/pilgrim_road.gd) and who comes in by it (world/pilgrim.gd).


func run() -> Array[String]:
	_check_places()
	_check_lamps()
	await _check_night()
	_check_barred()
	await _check_main()
	return failures


func _world(world_seed: int, tier: int = 0) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, Village.Kind.OAK)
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


func _check_places() -> void:
	check_eq(range(1, 13).filter(func(day: int) -> bool: return PilgrimRoad.comes(day)), [3, 7, 11], "every fourth day")
	for world_seed: int in [1, 2, 3, 4, 5, 6]:
		for tier: int in [0, 1, 2]:
			var d: WorldData = _world(world_seed, tier)
			var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
			var second: int = all.filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 1).size()
			check(all.size() - second >= 4 and all.size() <= 14 and (second > 0) == (tier >= Config.ENTRANCE2_TIER), "a road that ends: %d places, %d on the second (seed %d tier %d)" % [
				all.size(), second, world_seed, tier])
			for p: PilgrimRoad.Post in all:
				var c: Vector2i = PilgrimRoad.spot(d, p)
				check(c.x >= 0 and p.lamp.x < 0, "a lantern can be built by %s (seed %d tier %d)" % [p.at, world_seed, tier])
			var asked: int = PilgrimRoad.wanted(all).size()
			check(asked >= 1 and asked <= PilgrimRoad.STRETCH, "a stretch at once: %d" % asked)
	check(PilgrimRoad.posts(null).is_empty(), "no world: no road")


func _check_lamps() -> void:
	var d: WorldData = _world(1, 1)
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	var feet: Vector2 = Villagers.feet(PilgrimRoad.spot(d, all[0])) + Vector2(20, 0)
	check(not PilgrimRoad.guards(d, feet) and PilgrimRoad.followed(all, 3).is_empty(), "dark: no guard, nobody comes")
	_light(d, 1)
	check(PilgrimRoad.guards(d, feet) and not PilgrimRoad.guards(d, feet + Vector2(0, (PilgrimRoad.GUARD + 2.0) * Config.TILE)), "round a lamp of the road")
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).is_empty(), "one lamp of a stretch is not yet a way")
	var off: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in [Vector2i(20, 85), Vector2i(100, 85), Vector2i(64, 88)] as Array[Vector2i]:
		if d.get_value(WorldData.Layer.PLACEABLE, c) == 0:
			off = c
	d.set_value(WorldData.Layer.PLACEABLE, off, WorldData.PLACEABLE_LANTERN)
	check(not PilgrimRoad.guards(d, Villagers.feet(off)), "a lantern off the road keeps nothing away")
	_light(d, 2)
	check_eq(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).size(), 3, "a stretch lit whole: he follows it")
	_light(d, 20)
	all = PilgrimRoad.posts(d)
	check(PilgrimRoad.wanted(all).is_empty(), "all lit: nothing wanted")
	check(PilgrimRoad.followed(all, 3)[0].road == 0 and PilgrimRoad.followed(all, 7)[0].road == 1, "by the two roads in turn")
	d.set_value(WorldData.Layer.PLACEABLE, all[0].lamp, WorldData.PLACEABLE_NONE)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3)[0].road == 1, "one taken away: that road is dark, he takes the other")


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
	main.step_day()
	check_eq(d.drops.size(), before + 1, "a crystal lies there at dawn")
	var last: WorldData.Drop = d.drops[d.drops.keys().max()]
	check(Element.CRYSTALS.has(last.item) and last.count == 1, "one crystal")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
