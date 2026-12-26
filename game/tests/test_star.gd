extends "res://tests/base_test.gd"
## Falling stars (world/falling_star.gd): some nights, clear ones, always the same for the same seed and day; on free grass in the dark that one can
## walk to; two or three crystals of one element, once, in the tick it lands.


func run() -> Array[String]:
	_check_nights()
	_check_landing()
	return failures


func _check_nights() -> void:
	var nights: int = 0
	var days: int = 200
	for day: int in range(1, days + 1):
		var t: int = FallingStar.tick_of(1, day)
		check_eq(t, FallingStar.tick_of(1, day), "the same night after night asked")
		if t < 0:
			continue
		nights += 1
		check(DayClock.phase_at(t) == DayClock.Phase.NIGHT and DayClock.phase_at(t - FallingStar.FALL_TICKS) == DayClock.Phase.NIGHT, "in the dark of the night (%d)" % t)
		check(Weather.at(1, day, t).rain <= 0.0, "not in the rain")
	check(nights > days / 6 and nights < days / 2, "some nights have one: %d of %d" % [nights, days])


func _check_landing() -> void:
	var items: Dictionary[StringName, bool] = {}
	var places: Dictionary[Vector2i, bool] = {}
	for world_seed: int in [1, 2, 3]:
		var d: WorldData = SurfaceGen.generate(world_seed)
		var zone: SafeZone = SafeZone.for_world(d)
		var tried: int = 0
		for day: int in range(1, 40):
			var t: int = FallingStar.tick_of(world_seed, day)
			if t < 0 or tried >= 6:
				continue
			tried += 1
			var c: Vector2i = FallingStar.spot(d, day)
			if not check(c.x >= 0, "seed %d day %d: there is a place" % [world_seed, day]):
				continue
			places[c] = true
			check(DecorView.free_grass(d, c) and not zone.is_in_safe_zone(Vector2(c * Config.TILE) + Vector2(8, 8)), "free grass out of the light: %s" % c)
			check(FallingStar.landing(d, day, t - 1).is_empty() and FallingStar.landing(d, day, t + 1).is_empty(), "only in its tick")
			check(FallingStar.landing(d, -1, t).is_empty(), "no day, no star")
			var edits: Array[EditLog.WorldEdit] = FallingStar.landing(d, day, t)
			if not check(edits.size() == 1, "one drop"):
				continue
			check(not FallingStar.lies(d, c), "nothing lies there yet")
			EditLog.apply_to_data(d, edits[0])
			check(FallingStar.lies(d, c) and FallingStar.spot(d, day) == c, "then it does, and the place is still the same")
			for drop: WorldData.Drop in d.drops.values():
				check(drop.count >= 2 and drop.count <= 3 and Element.CRYSTALS.has(drop.item), "two or three crystals: %d %s" % [drop.count, drop.item])
				items[drop.item] = true
			d.drops.clear()
			check(not FallingStar.lies(d, c), "taken: gone")
		check(tried >= 4, "seed %d has its stars" % world_seed)
	check(items.size() == 3 and places.size() > 8, "every element comes, at many places (%d, %d)" % [items.size(), places.size()])
