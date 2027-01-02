extends "res://tests/base_test.gd"
## Falling stars (world/falling_star.gd): some nights, clear ones, always the same for the same seed and day; on free grass in the dark that one can
## walk to; two or three crystals of one element, once, in the tick it lands.


func run() -> Array[String]:
	_check_nights()
	_check_first()
	_check_landing()
	_check_door()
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


## docs/design/life-hours.md (the first three days): every world has had one by its second night. Only a world with none up to then is given one, in that
## night alone, and it is the same one in whatever order the nights are asked for and in a world that was closed and opened again.
func _check_first() -> void:
	var by: int = FallingStar.BY_NIGHT
	var given: int = 0
	for world_seed: int in range(1, 201):
		var drawn: Array[int] = []
		var all: Array[int] = []
		for night: int in range(1, by + 4):
			drawn.append(FallingStar._drawn(world_seed, night))
			all.append(FallingStar.tick_of(world_seed, night))
		var most: int = drawn.slice(0, by).max()
		var none: bool = most < 0
		var has: int = all.slice(0, by).max()
		check(has >= 0, "seed %d: one by the second night" % world_seed)
		if none:
			given += 1
			var t: int = all[by - 1]
			check(DayClock.phase_at(t) == DayClock.Phase.NIGHT and DayClock.phase_at(t - FallingStar.FALL_TICKS) == DayClock.Phase.NIGHT, "seed %d: in the dark" % world_seed)
			var w: Weather = Weather.at(world_seed, by, t)
			check(w.rain <= 0.0 and w.fog <= 0.0, "seed %d: under a clear sky" % world_seed)
			drawn[by - 1] = t
		check_eq(all, drawn, "seed %d: every other night as it was drawn" % world_seed)
		check_eq(FallingStar.tick_of(world_seed, by), all[by - 1], "seed %d: the same, asked after the others" % world_seed)
	check(given > 50 and given < 150, "some worlds need it: %d of 200" % given)
	var one: int = range(1, 50).filter(func(s: int) -> bool: return FallingStar._drawn(s, 1) < 0 and FallingStar._drawn(s, by) < 0)[0]
	var d: WorldData = SurfaceGen.generate(one)
	var lands: int = FallingStar.tick_of(one, by)
	var s: FallingStar = FallingStar.new()
	s.follow(d, by, lands - 10)
	var again: FallingStar = FallingStar.new()  # the world was closed before it fell, and opened as it falls
	again.follow(SurfaceGen.generate(one), by, lands - 10)
	check_eq([again.tick, again.at], [s.tick, s.at], "opened again: the same star on the same tile")
	var edits: Array[EditLog.WorldEdit] = s.landing(d, lands)
	if not check(edits.size() == 1, "it lands"):
		return
	EditLog.apply_to_data(d, edits[0])
	var after: FallingStar = FallingStar.new()
	after.follow(d, by, lands + 50)
	check(after.landing(d, lands + 50).is_empty() and after.lies(d, lands + 50) == s.at, "opened after it fell: it lies there, and no other comes")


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
			var s: FallingStar = FallingStar.new()
			s.follow(d, day, t - FallingStar.FALL_TICKS)
			check(s.at.x < 0 and not s.falls(t - FallingStar.FALL_TICKS), "not yet")
			s.follow(d, day, t - FallingStar.FALL_TICKS + 1)
			var c: Vector2i = s.at
			if not check(c.x >= 0 and s.falls(t), "seed %d day %d: there is a place" % [world_seed, day]):
				continue
			places[c] = true
			check(DecorView.free_grass(d, c) and not zone.is_in_safe_zone(Vector2(c * Config.TILE) + Vector2(8, 8)), "free grass out of the light: %s" % c)
			check(s.landing(d, t - 1).is_empty() and s.landing(d, t + 1).is_empty(), "only in its tick")
			var edits: Array[EditLog.WorldEdit] = s.landing(d, t)
			if not check(edits.size() == 1, "one drop"):
				continue
			check(s.lies(d, t).x < 0, "nothing lies there yet")
			var wrong: FallingStar = FallingStar.new()  # a guest who took another tile for it
			wrong.follow(d, day, t - 10)
			wrong.at = Vector2i(c.x + 20, c.y)
			EditLog.apply_to_data(d, edits[0])
			var late: FallingStar = FallingStar.new()  # whoever comes later
			late.follow(d, day, t + 50)
			check(wrong.lies(d, t).x < 0 and wrong.lies(d, t + FallingStar.LATE) == c, "found by what it is, when it had the time to come")
			var own: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), FallingStar.crystal(world_seed, day), FallingStar.many(world_seed, day), ItemDB.Grade.NONE,
				d.altar_rect.get_center() * Config.TILE)
			var kept: Dictionary[int, WorldData.Drop] = d.drops.duplicate()
			d.drops.clear()
			d.drops[own.id] = own
			var joined: FallingStar = FallingStar.new()
			joined.follow(d, day, t + 100)
			check(joined.lies(d, t + 100).x < 0, "one's own crystals by the altar are no star")
			own.pos = c * Config.TILE + Vector2i(8, 8)
			var fourth: FallingStar = FallingStar.new()
			fourth.follow(d, day, t - 10)
			check(fourth.lies(d, t + 100).x < 0, "nor are those that lay there before it came")
			d.drops.clear()
			for id: int in kept:
				d.drops[id] = kept[id]
			check(s.lies(d, t) == c, "there")
			s.forget()
			check(s.at == c, "who saw it lie there knows it, whatever way he went")
			check(s.lies(d, t) == c and late.at.x < 0 and late.lies(d, t + 50) == c, "then it does, for one who comes later too")
			var got: WorldItems.Outcome = WorldItems.pickup(d, Villagers.feet(c), "miner", Inventory.new(), c)
			check(got.ok() and s.took(d, got), "taken: it is the star that was taken (%s)" % got.why)
			got.gathered = true
			check(not s.took(d, got), "a flower on that tile is not")
			for drop: WorldData.Drop in d.drops.values():
				check(drop.count >= 2 and drop.count <= 3 and Element.CRYSTALS.has(drop.item), "two or three crystals: %d %s" % [drop.count, drop.item])
				items[drop.item] = true
			d.drops.clear()
			check(s.lies(d, t).x < 0, "taken: gone")
			# built on while it falls: beside it, and what one was told stays true
			d.set_value(WorldData.Layer.WALL, c, Walls.KIND_STONE)
			s.follow(d, day, t - 5)
			edits = s.landing(d, t)
			if check(s.at == c and edits.size() == 1, "it still comes down"):
				EditLog.apply_to_data(d, edits[0])
				var by: Vector2i = s.lies(d, t)
				check(by != c and maxi(absi(by.x - c.x), absi(by.y - c.y)) <= 2, "right beside: %s, %s" % [c, by])
			d.set_value(WorldData.Layer.WALL, c, 0)
			d.drops.clear()
			s.follow(d, -1, t)
			check(s.tick < 0 and s.at.x < 0 and s.landing(d, t).is_empty(), "no day, no star")
		check(tried >= 4, "seed %d has its stars" % world_seed)
	check(items.size() == 3 and places.size() > 8, "every element comes, at many places (%d, %d)" % [items.size(), places.size()])


## An altar with walls all round and its door shut: one can still go out.
func _check_door() -> void:
	var d: WorldData = SurfaceGen.generate(1)
	var ring: Rect2i = d.altar_rect.grow(6)
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			var c: Vector2i = Vector2i(x, y)
			if not ring.grow(-1).has_point(c):
				d.set_value(WorldData.Layer.PLACEABLE, c, 0)
				d.set_value(WorldData.Layer.WALL, c, Walls.KIND_STONE)
	check(FallingStar.spot(d, 2).x < 0, "walled in: nowhere to go")
	for side: Vector2i in [Vector2i(d.altar_rect.get_center().x, ring.end.y - 1), Vector2i(ring.end.x - 1, d.altar_rect.get_center().y)] as Array[Vector2i]:
		d.set_value(WorldData.Layer.WALL, side, Walls.KIND_DOOR)
		check(FallingStar.spot(d, 2).x >= 0, "through the shut door at %s" % side)
		d.set_value(WorldData.Layer.WALL, side, Walls.KIND_STONE)
	d.set_value(WorldData.Layer.WALL, Vector2i(ring.end.x - 1, d.altar_rect.get_center().y), Walls.KIND_DOOR)
	var t: int = Time.get_ticks_usec()
	for day: int in 20:
		FallingStar.spot(d, day)
	print("star spot: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
