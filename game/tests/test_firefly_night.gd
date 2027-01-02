extends "res://tests/base_test.gd"
## The night the fireflies lead him (world/firefly_night.gd): when it is, where they go, what comes up, that their picture (view3d/fireflies3d.gd) never jumps, and
## its word (Main._note_fireflies).

const AT: int = FireflyNight.AT


func run() -> Array[String]:
	_check_when()
	for village: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		_check_places(village)
	_check_followed()
	_check_left()
	await _check_main()
	return failures


func _land(world_seed: int, village: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 1
	d.progress.day = _night(world_seed)
	return d


func _night(world_seed: int) -> int:
	var day: int = FireflyNight.FROM_DAY
	while not FireflyNight.is_free(world_seed, day):
		day += 1
	return day


func _check_when() -> void:
	var soon: int = 0
	for world_seed: int in range(1, 41):
		soon += 1 if _night(world_seed) <= 24 else 0
		for day: int in range(FireflyNight.FROM_DAY, FireflyNight.FROM_DAY + 20):
			if FireflyNight.is_free(world_seed, day):
				var w: Weather = Weather.at(world_seed, day, AT + 3600)
				check(w.rain <= 0.0 and w.fog <= 0.0 and not Procession.comes(world_seed, day) and not Snuffer.comes(world_seed, day), "clear, and no heretics: seed %d day %d" % [world_seed, day])
	check(soon >= 20, "for most worlds it is soon: %d of 40" % soon)
	var d: WorldData = WorldData.new(Vector2i(8, 8))
	d.progress = WorldProgress.new()
	check_eq([FireflyNight.comes(d, _night(d.world_seed)), FireflyNight.comes(d, FireflyNight.FROM_DAY - 1), FireflyNight.comes(d, -1)], [true, false, false], "from that day on")


func _check_places(village: int) -> void:
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = _land(world_seed, village)
		var at: Array[Vector2i] = FireflyNight.places(d, d.progress.day)
		if not check_eq(at.size(), FireflyNight.PLACES, "village %d seed %d has the places" % [village, world_seed]):
			continue
		check_eq(at, FireflyNight.places(d, d.progress.day), "the same ones whenever asked")
		var zone: SafeZone = SafeZone.for_world(d)
		var walk: PackedByteArray = FallingStar.walkable(d, d.altar_rect.get_center() + Vector2i(0, d.altar_rect.size.y))
		var far: float = 0.0
		for c: Vector2i in at:
			var off: float = ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(zone.center)
			check(off > zone.radius + Config.TILE and off > far and walk[c.y * d.size.x + c.x] == 1, "out of the light, each farther, and he can go there: %s" % c)
			far = off


## Who follows them has the ring, all of it, and they never come again.
func _check_followed() -> void:
	var d: WorldData = _land(2, Village.Kind.RIVER)
	var day: int = d.progress.day
	var n: FireflyNight = FireflyNight.new()
	n.step(d, day, AT - 1, [])
	check(not n.is_seen(AT - 1), "not before the night has come")
	n.step(d, day, AT, [])
	check(n.waits() and n.is_seen(AT), "they gather")
	var ticks: int = AT + FireflyNight.FADE_TICKS
	var grown: Array[Vector2i] = []
	var jump: float = 0.0
	var was: Array[Vector3] = []
	var heard: Array[int] = [-1]
	for c: Vector2i in n.spots.duplicate():
		for i: int in 900:
			ticks += 1
			var feet: Array[Vector2] = [n.middle(n.spots.find(c))]
			for e: EditLog.WorldEdit in n.step(d, day, ticks, feet):
				EditLog.apply_to_data(d, e)
				grown.append(e.cell - n.spots[-1])
				check_eq(e.value, WildGrowth.ring_value(d, day), "of one kind")
			if Fireflies3D.rung(n, ticks) != heard[-1]:
				heard.append(Fireflies3D.rung(n, ticks))
				check_eq(heard[-1], grown.size() - 1, "each is heard as it comes up")
			var now: Array[Vector3] = []
			for fly: int in Fireflies3D.MOST:
				now.append(Fireflies3D.place(n, ticks, fly))
				if not was.is_empty():
					jump = maxf(jump, now[fly].distance_to(was[fly]))
			was = now
	check_eq(grown, WildGrowth.RING, "a whole ring, one after the other")
	check_eq(heard, range(-1, WildGrowth.RING.size()), "and nothing else is")
	check(jump < 6.0, "none of them ever jumps: %.1f px in a tick" % jump)
	check(n.gone >= 0 and not n.is_seen(ticks), "then they are gone")
	check_eq(d.progress.tale(FireflyNight.KEY), 1, "it is kept")
	check(not FireflyNight.comes(d, day), "and it does not come again")


## Nobody came: they go before the dawn, and come another night.
func _check_left() -> void:
	var d: WorldData = _land(3, Village.Kind.RIVER)
	var n: FireflyNight = FireflyNight.new()
	n.step(d, d.progress.day, AT, [])
	var near: Vector2 = n.middle(0)
	var ticks: int = AT + FireflyNight.FADE_TICKS
	n.step(d, d.progress.day, ticks - 1, [near])
	check(n.waits(), "they are not all there yet")
	n.step(d, d.progress.day, ticks, [near + Vector2(FireflyNight.NEAR_PX + 1.0, 0.0)])
	check(n.waits(), "he is not near enough")
	n.step(d, d.progress.day, ticks + 1, [near])
	n.step(d, d.progress.day, ticks + 2, [n.middle(1)])
	check_eq(n.leg, 1, "they are on their way, whoever is there before them")
	n.step(d, d.progress.day, FireflyNight.UNTIL, [])
	check(n.gone >= 0 and not n.is_seen(FireflyNight.UNTIL + FireflyNight.FADE_TICKS), "gone by the dawn")
	check(FireflyNight.comes(d, d.progress.day), "they will come again")


func _check_main() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	main.put_test_fireflies(0)
	check(main.fireflies.waits(), "they are there")
	check_eq(main._fireflies_words(), "", "he sees them: no word")
	main.player.teleport(main.world.data.altar_center_px() + (main.world.data.altar_center_px() - main.fireflies.middle(0)).normalized() * 3.0 * Config.TILE)
	check(main._fireflies_words().begins_with("반딧불이 모여듭니다 · "), "from the altar he is told: %s" % main._fireflies_words())
	main._ticks_run = Main.FLOCK_LOOK_TICKS
	main._note_fireflies()
	check(main.hud.keeps(main._fireflies_words), "the word waits for its turn")
	check_eq(main._fireflies_told, main.fireflies.day, "once a night")
	# the last place, in the game itself: he stands by it, and it is all there when they are gone
	var land: WorldData = main.world.data
	main.put_test_fireflies(2)
	var middle: Vector2i = main.fireflies.spots[2]
	main.player.teleport(main.fireflies.middle(2))
	for i: int in 3000:
		if main.fireflies.gone >= 0:
			break
		check(land.progress.tale(FireflyNight.KEY) == 0, "not kept till it is done")
		main.step_day()
	check(WildGrowth.RING.all(func(off: Vector2i) -> bool: return land.get_value(WorldData.Layer.VEGETATION, middle + off) == WildGrowth.ring_value(land, land.progress.day)), "the ring stands")
	check_eq(land.progress.tale(FireflyNight.KEY), 1, "and is kept")
	Village.new_kind = Village.Kind.NONE
