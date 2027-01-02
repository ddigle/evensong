extends "res://tests/base_test.gd"
## Ground taken back round a broken shrine (world/reclaimed.gd): what it takes, what comes up there, and what is said of it.

const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.RIVER]


func run() -> Array[String]:
	for kind: int in KINDS:
		_check_what_it_takes(kind)
	_check_mornings()
	_check_guest()
	await _check_played()
	return failures


## A world of `kind` with its shrines, `broken` of them broken.
func _world(world_seed: int, kind: int = Village.Kind.OAK, broken: int = 3) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
	d.rare_zone = RareZone.place(d, world_seed)
	_apply(d, SurfaceGen.ash_shrine_edits(SurfaceGen.ash_shrine_spots(d, SurfaceGen.ash_zones_of(d))))
	for c: Vector2i in _shrines(d, WorldData.PLACEABLE_ASH_SHRINE).slice(0, broken):
		d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	return d


func _shrines(d: WorldData, value: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: Rect2i in d.footprints(value):
		out.append(r.position)
	return out


func _apply(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(d, e)


func _cleanse(d: WorldData, cells: Array[Vector2i]) -> void:
	_apply(d, Purify.edits_for(d, cells.filter(func(c: Vector2i) -> bool: return Purify.is_corrupted(d, c))))


## Nothing is taken back while its shrine stands or ash lies close round it; three holy waters do at the most, or one channel of the paladin's beside it.
func _check_what_it_takes(kind: int) -> void:
	for world_seed: int in range(1, 9):
		var name: String = "%s %d" % [Village.Kind.keys()[kind], world_seed]
		var d: WorldData = _world(world_seed, kind, 2)
		var stands: Vector2i = _shrines(d, WorldData.PLACEABLE_ASH_SHRINE)[0]
		var broken: Array[Vector2i] = _shrines(d, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
		_cleanse(d, Purify.channel_area(stands, 4))
		check(Reclaimed.grounds(d).is_empty(), "%s: not while it stands, nor with ash there" % name)
		check_between(Reclaimed.ash_left(d, broken[0]), 1, 13, "%s: the ash that counts" % name)
		for middle: Vector2i in [Vector2i.ZERO, Vector2i(-1, -1), Vector2i(1, 1)] as Array[Vector2i]:
			_cleanse(d, Purify.holy_water_area(broken[0] + middle))
		check_eq(Reclaimed.grounds(d), [broken[0]] as Array[Vector2i], "%s: three holy waters" % name)
		var by: Vector2i = broken[1] + Vector2i.DOWN
		_cleanse(d, Purify.channel_area(by, Purify.channel_reach(d, by)))
		check(Reclaimed.grounds(d).has(broken[1]), "%s: one channel" % name)
		d.set_value(WorldData.Layer.CORRUPTION, broken[0] + Vector2i(0, 2), 1)
		check(not Reclaimed.grounds(d).has(broken[0]) and Reclaimed.ash_left(d, broken[0]) == 1, "%s: ash crept back: no longer" % name)


## Three a ground, on one of them a morning, near it, none before somebody's eyes, and the fields have theirs besides.
func _check_mornings() -> void:
	var kinds: Dictionary[StringName, bool] = {}
	var where: Dictionary[Vector2i, bool] = {}
	for world_seed: int in range(1, 9):
		var d: WorldData = _world(world_seed)
		var lacks: int = WildGrowth.edits(d, 5).size()
		check(Reclaimed.grows(d, 5).is_empty(), "seed %d: nothing taken back: nothing" % world_seed)
		for c: Vector2i in _shrines(d, WorldData.PLACEABLE_ASH_SHRINE_BROKEN):
			_cleanse(d, Reclaimed.round_of(c))
			for t: Vector2i in Reclaimed.lying(d, c):
				d.set_value(WorldData.Layer.VEGETATION, t, 0)
		lacks = WildGrowth.edits(d, 5).size()
		var grounds: Array[Vector2i] = Reclaimed.grounds(d)
		check_eq(grounds.size(), 3, "seed %d: all three" % world_seed)
		for morning: int in 3:
			var out: Array[EditLog.WorldEdit] = Reclaimed.grows(d, 5 + morning)
			check_eq(out.size(), Reclaimed.MANY, "seed %d, morning %d: three" % [world_seed, morning])
			var at: Vector2i = Reclaimed.ground_of(d, out[0].cell)
			var kin: StringName = WildGrowth.family(WorldItems.gatherable_for(out[0].value))
			for e: EditLog.WorldEdit in out:
				check(Reclaimed.ground_of(d, e.cell) == at and WildGrowth.family(WorldItems.gatherable_for(e.value)) == kin, "seed %d: on one ground, of one family" % world_seed)
				check(not Purify.is_corrupted(d, e.cell) and WorldItems.gatherable_at(d, e.cell).is_empty(), "seed %d: on clean grass" % world_seed)
			check(not Reclaimed.grows(d, 5 + morning, [Villagers.feet(at)] as Array[Vector2]).any(func(e: EditLog.WorldEdit) -> bool: return Reclaimed.ground_of(d, e.cell) == at),
				"seed %d: not where somebody stands" % world_seed)
			kinds[kin] = true
			where[at - grounds[0]] = true
			_apply(d, out)
			grounds.erase(at)
		check(grounds.is_empty() and Reclaimed.grows(d, 8).is_empty(), "seed %d: each had its morning; all there: no more" % world_seed)
		check_eq(WildGrowth.edits(d, 5).size(), lacks, "seed %d: the fields grow as much as without them" % world_seed)
		var of: Vector2i = Reclaimed.grounds(d)[1]
		d.set_value(WorldData.Layer.VEGETATION, Reclaimed.lying(d, of)[0], 0)
		var one: Array[EditLog.WorldEdit] = Reclaimed.grows(d, 9)
		check(one.size() == 1 and Reclaimed.ground_of(d, one[0].cell) == of, "seed %d: one picked: one comes, there" % world_seed)
		d.progress = WorldProgress.new()
		d.progress.altar_tier = Reclaimed.ALL_TIER
		for c: Vector2i in Reclaimed.grounds(d):
			for t: Vector2i in Reclaimed.lying(d, c):
				d.set_value(WorldData.Layer.VEGETATION, t, 0)
		var on: Dictionary[Vector2i, int] = {}
		for e: EditLog.WorldEdit in Reclaimed.grows(d, 5):
			on[Reclaimed.ground_of(d, e.cell)] = on.get(Reclaimed.ground_of(d, e.cell), 0) + 1
		check_eq(on.values(), [Reclaimed.MANY, Reclaimed.MANY, Reclaimed.MANY], "seed %d, tier %d: on all three" % [world_seed, Reclaimed.ALL_TIER])
	check_eq(kinds.size(), 2, "herbs on some mornings, mushrooms on others")


## A guest counts what the host's edits bring (SessionClient): he is told of the same ground, and it is none of the fields'.
func _check_guest() -> void:
	var d: WorldData = _world(3)
	d.progress = WorldProgress.new()
	d.progress.day = 6
	for c: Vector2i in _shrines(d, WorldData.PLACEABLE_ASH_SHRINE_BROKEN):
		_cleanse(d, Reclaimed.round_of(c))
	var out: Array[EditLog.WorldEdit] = Reclaimed.grows(d, 6)
	var at: Vector2i = Reclaimed.ground_of(d, out[0].cell)
	_apply(d, out)
	var sprung: Dictionary[StringName, int] = {Reclaimed.GREW: 3}
	Reclaimed.note_grew(sprung, d, at)
	var m: Morning = Morning.look(d, [], sprung)
	check(m.reclaimed == [at] and m.grown == NamesKo.Grown.NONE, "a guest is told of it, and of no more")
	check(Morning.look(d, [], {&"wild": 1}).reclaimed.is_empty(), "and not on another morning")
	var every: Array[Vector2i] = [at]
	every.append_array(Reclaimed.grounds(d).filter(func(c: Vector2i) -> bool: return c != at))
	var fields: Dictionary[StringName, int] = {Reclaimed.GREW: 4}
	Reclaimed.note_grew(fields, d, every[1])
	Reclaimed.note_grew(fields, d, at)
	check_eq(Morning.look(d, [], fields).reclaimed, [at] as Array[Vector2i], "one of the fields' own by another came first: of that one he hears nothing, as the host")
	d.progress.altar_tier = Reclaimed.ALL_TIER
	var all: Dictionary[StringName, int] = sprung.duplicate()
	for c: Vector2i in every.slice(1):
		Reclaimed.note_grew(all, d, c)
	check_eq(Morning.look(d, [], all).reclaimed, every, "of each, where it was on all of them")
	var said: String = NamesKo.reclaimed_grew(d, every, Vector2(0, -100))
	check(said.begins_with("되찾은 터 3곳에 ") and NamesKo.reclaimed_grew(d, [at] as Array[Vector2i], Vector2(0, -100)).begins_with("되찾은 터에 "), said)
	var strays: Array[Vector2i] = Reclaimed.round_of(at).filter(func(t: Vector2i) -> bool: return t != at and not Reclaimed.lying(d, at).has(t))
	d.set_value(WorldData.Layer.VEGETATION, strays[0], WorldItems.value_of(WildGrowth.HEART_OF[0]))
	check(Morning.look(d, [], sprung).reclaimed.is_empty(), "nor as one of the fields' comes up where all three lie")


static func _told(main: Main) -> PackedStringArray:
	return PackedStringArray(Array(main.hud._note_texts) + main.hud._kept_back.map(main.hud._words_of).filter(func(t: String) -> bool: return not t.is_empty()))


func _forget(main: Main) -> void:
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.hud._kept_back.clear()


## In the game: the row by the broken shrine, the word when the last ash goes, and each morning's.
func _check_played() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	var d: WorldData = main.world.data
	var at: Vector2i = _shrines(d, WorldData.PLACEABLE_ASH_SHRINE)[0]
	var home: Vector2 = main.player.sim_position
	main.player.sim_position = Villagers.feet(at + Vector2i(1, 1))
	main._update_next_step()
	check(not _row(main).contains("오염") and main.ash_ring == Walls.NO_CELL, "it stands: no such row")
	d.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	main._update_next_step()
	check(_row(main).contains(NamesKo.ASH_LEFT.format({"n": Reclaimed.ash_left(d, at)})), "broken: how much is left (%s)" % _row(main))
	check_eq(main.ash_ring, at, "and the view is told of which ground")
	var p: Player = main.player
	p.inventory.clear()
	p.inventory.slots[0] = ItemStack.new(Purify.HOLY_WATER, 3, 0)
	p.action_slot = 0
	main._next_done = true  # past the first hour: the row is the line
	main.holy_water_impact(p, at)
	main._update_next_step()
	check(_row(main).contains(NamesKo.ASH_LEFT.format({"n": Reclaimed.ash_left(d, at)})) and Reclaimed.ash_left(d, at) > 0, "some gone: less (%s)" % _row(main))
	main.player.sim_position = home
	main._update_next_step()
	check(not _row(main).contains("오염") and main.ash_ring == Walls.NO_CELL and main.ash_back == Walls.NO_CELL, "away from it: no such row")
	main.player.sim_position = Villagers.feet(at + Vector2i(1, 1))
	main._update_next_step()
	_forget(main)
	for middle: Vector2i in [at + Vector2i(-1, -1), at + Vector2i(1, 1)] as Array[Vector2i]:
		check(not _told(main).has(NamesKo.RECLAIMED), "not before the last")
		p.sim_position = Villagers.feet(middle + Vector2i.DOWN)
		main.holy_water_impact(p, middle)
		main._update_next_step()
	main._update_next_step()
	check_eq(Array(_told(main)).count(NamesKo.RECLAIMED), 1, "the last: he is told once")
	check(main.ash_back == at and main.ash_ring == Walls.NO_CELL, "and the view, of that ground")
	main.ash_back = Walls.NO_CELL
	main._update_next_step()
	check_eq(main.ash_back, Walls.NO_CELL, "once too")
	check(not _row(main).contains("오염"), "and the row is over")
	main.player.sim_position = home
	for t: Vector2i in Reclaimed.lying(d, at):
		d.set_value(WorldData.Layer.VEGETATION, t, 0)
	for morning: int in 2:
		_forget(main)
		main.day_clock.set_ticks(DayClock.cycle() - 1)
		main._show_daylight()
		main.step_day()
		main._note_ring()
		var said: String = NamesKo.reclaimed_grew(d, [at] as Array[Vector2i], Morning.middle_px(at) - home)
		check(Reclaimed.lying(d, at).size() == Reclaimed.MANY and Array(_told(main)).count(said) == 1, "morning %d: three, and he is told where (%s)" % [morning, _told(main)])
		for t: Vector2i in Reclaimed.lying(d, at):
			d.set_value(WorldData.Layer.VEGETATION, t, 0)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


func _row(main: Main) -> String:
	return "%s|%s" % [main.hud.next_step, main.hud.next_hint]
