extends "res://tests/base_test.gd"
## The flock of midday (world/noon_flock.gd): what comes up under it and when, that it is found again on the map, its word (Main._note_flock) and the
## sparrows themselves (view3d/wild3d.gd).

const VIEW: Vector2 = Vector2(480.0, 270.0)
const AT: int = NoonFlock.AT
const FIRST: int = NoonFlock.FROM_DAY


func run() -> Array[String]:
	for village: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		_check_days(village)
	_check_none()
	_check_sixth()
	_check_ahead()
	_check_ring()
	_check_birds()
	await _check_told()
	return failures


func _bare(world_seed: int, village: int, day: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	for c: Vector2i in WorldItems.gatherable_cells(d):
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	d.progress = WorldProgress.new()
	d.progress.day = day
	return d


func _put(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		d.set_value(e.layer, e.cell, e.value)


## The tiles one can walk to from beside the altar.
func _walked(d: WorldData) -> Dictionary[Vector2i, bool]:
	var shut: PackedByteArray = d.blocked_grid()
	var out: Dictionary[Vector2i, bool] = {}
	var next: Array[Vector2i] = [Vector2i(d.altar_rect.get_center().x, d.altar_rect.end.y + 1)]
	while not next.is_empty():
		var c: Vector2i = next.pop_back()
		if out.has(c) or not d.in_bounds(c) or shut[c.y * d.size.x + c.x] != 0:
			continue
		out[c] = true
		for by: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
			next.append(c + by)
	return out


## On bare fields, a morning and a midday together are a day's share as ever; the place is one he can walk to, and is found on the map till one is left.
func _check_days(village: int) -> void:
	for world_seed: int in [1, 2, 3]:
		var d: WorldData = _bare(world_seed, village, FIRST - 1)
		check(NoonFlock.grows(d, AT - 1, AT).is_empty(), "not before day %d" % NoonFlock.FROM_DAY)
		check_eq(WildGrowth.count_of(WildGrowth.edits(d, FIRST - 1), &"wild"), 6, "those mornings have it all")
		var reach: Dictionary[Vector2i, bool] = _walked(d)
		for day: int in range(NoonFlock.FROM_DAY, NoonFlock.FROM_DAY + 12):
			d = _bare(world_seed, village, day)
			var dawn: Array[EditLog.WorldEdit] = WildGrowth.edits(d, day)
			check_eq([WildGrowth.count_of(dawn, &"wild"), WildGrowth.count_of(dawn, &"mushroom")], [4, 4], "the morning leaves two of each")
			_put(d, dawn)
			check(NoonFlock.there(d, day).is_empty(), "seed %d, day %d: nothing there in the morning" % [world_seed, day])
			var noon: Array[EditLog.WorldEdit] = NoonFlock.grows(d, AT - 1, AT)
			if not check_eq([WildGrowth.count_of(noon, &"wild"), WildGrowth.count_of(noon, &"mushroom")], [2, 2], "seed %d, day %d: they come at midday" % [world_seed, day]):
				return
			check(NoonFlock.grows(d, AT, AT + 1).is_empty() and NoonFlock.grows(d, AT - 2, AT - 1).is_empty(), "at that tick alone")
			check(noon.all(func(e: EditLog.WorldEdit) -> bool: return reach.has(e.cell)), "seed %d, day %d: he can walk there: %s" % [world_seed, day, noon[0].cell])
			_put(d, noon)
			var cells: Array[Vector2i] = NoonFlock.there(d, day)
			check(cells.size() == 4 and noon.all(func(e: EditLog.WorldEdit) -> bool: return cells.has(e.cell)), "found on the map: %s" % [cells])
			for i: int in 3:
				check_eq(NoonFlock.there(d, day).size(), 4 - i, "%d picked" % i)
				d.set_value(WorldData.Layer.VEGETATION, cells[i], 0)
			check(NoonFlock.there(d, day).is_empty(), "one left: no place any more")


## With whole fields nothing comes; with what he picked since the dawn it does, and never more than a new world has. Nobody sees it come.
func _check_none() -> void:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	d.progress.day = 6
	check(NoonFlock.grows(d, AT - 1, AT).is_empty(), "whole fields: no walk for nothing")
	var left: int = 2
	for id: StringName in [&"wild_healing", &"mushroom_a"] as Array[StringName]:
		var cells: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool: return WorldItems.gatherable_at(d, c) == id)
		for i: int in left:
			d.set_value(WorldData.Layer.VEGETATION, cells[i], 0)
		left = 1  # of the mushrooms one: that is no pair
	var noon: Array[EditLog.WorldEdit] = NoonFlock.grows(d, AT - 1, AT)
	var ids: Array = noon.map(func(e: EditLog.WorldEdit) -> StringName: return WorldItems.gatherable_for(e.value))
	ids.sort()
	check_eq(ids, [&"wild_healing", &"wild_healing"], "what he picked that morning, and no more; the one mushroom waits for the dawn")
	if noon.is_empty():
		return
	var seen: Array[Vector2] = [Morning.middle_px(noon[0].cell)]
	for e: EditLog.WorldEdit in NoonFlock.grows(d, AT - 1, AT, seen):
		check(Morning.middle_px(e.cell).distance_to(seen[0]) >= Config.WILD_AWAY_TILES * Config.TILE, "not before somebody's eyes: %s" % e.cell)
	d.altar_rect = Rect2i()
	check(NoonFlock.grows(d, AT - 1, AT).is_empty(), "the altar carried: nothing")


## Who picks the fields bare every morning and never goes there: from the second such day on he finds as many as before (○ the lead, as the balance measured it):
## yesterday's stand there yet. So does who picks one family alone, or one herb.
func _check_sixth() -> void:
	for only: StringName in [&"wild", &"mushroom_", &"wild_healing"] as Array[StringName]:
		var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.OAK)
		d.progress = WorldProgress.new()
		for day: int in range(FIRST - 1, FIRST + 6):
			d.progress.day = day
			_put(d, WildGrowth.edits(d, day))
			var his: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool:
				return String(WorldItems.gatherable_at(d, c)).begins_with(only) and Config.GATHER_ON_GRASS.has(WorldItems.gatherable_at(d, c)))
			check(day < FIRST or his.size() == (4 if day == FIRST else 6), "who picks %s only, the morning of day %d: %d" % [only, day, his.size()])
			for c: Vector2i in his:
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
			_put(d, NoonFlock.grows(d, AT - 1, AT))
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = _bare(world_seed, Village.Kind.OAK, FIRST)
		for day: int in range(FIRST, FIRST + 4):
			d.progress.day = day
			_put(d, WildGrowth.edits(d, day))
			var herbs: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool: return WildGrowth.family(WorldItems.gatherable_at(d, c)) == &"wild")
			check_eq(herbs.size(), 4 if day == FIRST else 6, "seed %d, the morning of day %d" % [world_seed, day])
			for c: Vector2i in WorldItems.gatherable_cells(d):
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
			_put(d, NoonFlock.grows(d, AT - 1, AT))


## What would not come at midday the morning does not keep back: one herb short, or a ring of mushrooms over what the fields have. The herbs come all the same, by
## themselves, and the entrance's own do not count for the fields' once its shrine is broken.
func _check_ahead() -> void:
	var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	d.progress.day = 7
	var herbs: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool: return WildGrowth.family(WorldItems.gatherable_at(d, c)) == &"wild")
	d.set_value(WorldData.Layer.VEGETATION, herbs[0], 0)
	check_eq(WildGrowth.count_of(WildGrowth.edits(d, 7), &"wild"), 1, "one herb is short: it is there in the morning")
	for c: Vector2i in herbs:
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	for off: Vector2i in WildGrowth.RING:
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(20, 20) + off, WorldItems.value_of(&"mushroom_a"))
	var dawn: Array[EditLog.WorldEdit] = WildGrowth.edits(d, 7)
	check_eq(WildGrowth.count_of(dawn, &"wild"), 4, "bare of herbs: two of the six wait")
	_put(d, dawn)
	var noon: Array[EditLog.WorldEdit] = NoonFlock.grows(d, AT - 1, AT)
	check_eq([WildGrowth.count_of(noon, &"wild"), WildGrowth.count_of(noon, &"mushroom")], [2, 0], "the ring stands: herbs alone")
	_put(d, noon)
	check_eq(NoonFlock.there(d, 7).size(), 2, "and that is a place for the flock")
	for e: EditLog.WorldEdit in noon:
		d.set_value(e.layer, e.cell, 0)
	for c: Vector2i in herbs.slice(0, 17):
		d.set_value(WorldData.Layer.VEGETATION, c, WorldItems.value_of(&"wild_healing"))  # 4 + 17 of 24, the entrance's three among them
	var by: Rect2i = SurfaceGen.entrance_rect(d)
	var own: int = 0
	for c: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(-2, 0)] as Array[Vector2i]:
		own += 1
		d.set_value(WorldData.Layer.VEGETATION, by.position + c, WorldItems.value_of(&"wild_healing"))
	check_eq(own, 3, "setup: the entrance's own")
	check_eq([WildGrowth.count_of(NoonFlock.grows(d, AT - 1, AT), &"wild"), WildGrowth.count_of(NoonFlock.grows(d, AT - 1, AT, [], true), &"wild")], [0, 2],
		"they are none of the fields'")


## A ring of mushrooms with its herbs is not taken for it, wherever it stands.
func _check_ring() -> void:
	var d: WorldData = _bare(2, Village.Kind.OAK, 7)
	for middle: Vector2i in [Vector2i(20, 20), Vector2i(64, 70), Vector2i(100, 30)] as Array[Vector2i]:
		for off: Vector2i in WildGrowth.RING:
			d.set_value(WorldData.Layer.VEGETATION, middle + off, WorldItems.value_of(&"mushroom_a"))
		for off: Vector2i in WildGrowth.RING_HEART:
			d.set_value(WorldData.Layer.VEGETATION, middle + off, WorldItems.value_of(&"wild_buff"))
	for day: int in range(5, 60):
		check(NoonFlock.there(d, day).is_empty(), "day %d: a ring is no flock's" % day)


## They are there, some of them in the air; nobody jumps as they go up and down; who comes near sends them all up, and one left on the ground is none's.
func _check_birds() -> void:
	var d: WorldData = _bare(1, Village.Kind.OAK, 5)
	_put(d, NoonFlock.grows(d, AT - 1, AT))
	var cells: Array[Vector2i] = NoonFlock.there(d, 5)
	if not check(not cells.is_empty(), "setup: a flock's place"):
		return
	var middle: Vector2 = Morning.middle_px(cells[0])
	var clear: Weather = Weather.new()
	var nobody: Dictionary[int, Vector2] = {}
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 3
	w.setup(d, Ground3D.new())
	var ours: Callable = func(b: Wild3D.Beast) -> bool: return b.wheels
	var high: int = 0
	var low: int = 0
	var was: Dictionary[Wild3D.Beast, Vector3] = {}
	for i: int in 2400:
		w.follow(middle, VIEW, nobody, 0.0, clear, 1.0 / 60.0, MapCam.now.corners(VIEW))
		for b: Wild3D.Beast in w.beasts.filter(ours):
			var at: Vector3 = Vector3(b.at.x, b.at.y, b.up)
			if was.has(b) and not check(at.distance_to(was[b]) < 6.0, "no jump: %s to %s, doing %d" % [was[b], at, b.doing]):
				w.free()
				return
			was[b] = at
			high += 1 if b.up > 30.0 else 0
			low += 1 if b.up == 0.0 else 0
	var many: int = w.beasts.filter(ours).size()
	check(many >= Wild3D.NOON_FLOCK.x and many <= Wild3D.NOON_FLOCK.y, "one flock: %d" % many)
	check(high > 2400 and low > 2400, "all the while some wheel and some sit: %d, %d" % [high, low])
	var hunter: Dictionary[int, Vector2] = {1: middle + Vector2(0.0, 30.0)}
	w.follow(middle, VIEW, hunter, 0.0, clear, 0.02, MapCam.now.corners(VIEW))
	check(w.beasts.filter(ours).all(func(b: Wild3D.Beast) -> bool: return b.doing == Wild3D.Doing.FLEE), "somebody comes: all are off, from the air too")
	w.free()


## What the game says of the flock now, nothing else being said.
func _words(main: Main) -> String:
	main._note_flock()
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.hud.say_kept_back()
	for t: String in main.hud._note_texts:
		if t.contains("참새 떼"):
			return t
	return ""


## Its word: once a day, not in the morning, not when he sees it, not below but as he comes up, and not once the dusk is there.
func _check_told() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE
	main.set_physics_process(false)
	main.day_clock.pinned = false
	var home: WorldData = main.world.data
	for c: Vector2i in WorldItems.gatherable_cells(home):
		home.set_value(WorldData.Layer.VEGETATION, c, 0)
	main._ticks_run = 0
	main.world_progress().day = 5
	main.hud._kept_back.clear()
	main.day_clock.set_ticks(AT - 1)
	check(_words(main).is_empty(), "nothing before midday")
	main.step_day()
	var cells: Array[Vector2i] = NoonFlock.there(home, 5)
	check(cells.size() == 4, "the clock brings it: %s" % [cells])
	if cells.is_empty():
		return
	var far: Vector2 = main.player.sim_position
	main.player.data = WorldData.new(Vector2i(20, 20))
	check(_words(main).is_empty(), "below: not yet")
	main.player.data = home
	check_eq(_words(main), NamesKo.flock_down(Morning.middle_px(cells[0]) - far, true, true), "up again: told, with the way")
	check(NamesKo.flock_down(far, false, true).begins_with("버섯이 돋은 들에") and NamesKo.flock_down(far, true, false).begins_with("약초가 돋은 들에"), "and what stands there")
	check(_words(main).is_empty(), "once")
	main._flock_told = 0
	main.player.sim_position = Morning.middle_px(cells[0]) + Vector2(0.0, 60.0)
	check(_words(main).is_empty(), "not to who sees it")
	main.player.sim_position = far
	main._note_flock()
	main.day_clock.set_ticks(NoonFlock.UNTIL)
	check(_words(main).is_empty(), "kept back till the dusk: not said any more")
	main.queue_free()
	await await_frames(1)
