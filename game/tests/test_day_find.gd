extends "res://tests/base_test.gd"
## The quiet thing of the day in the second dungeon (docs/design/foes.md "날마다 하나"; DayFind, Config.DAY_FIND_*): which and where, that it is laid once a day
## and out of sight, what becomes of the last one, what each gives, and that no foe comes up in the room whose lantern was lit.

const DAYS: int = 9

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_kinds()
	for wide: bool in [false, true]:
		_check_places(wide)
	_check_byte()
	_check_laid()
	_check_unseen()
	_check_load()
	_check_silver()
	_check_lamp()
	_check_told()
	_check_built_on()
	_check_far_from_it()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _check_kinds() -> void:
	for s: int in range(1, 21):
		var pairs: Dictionary[Vector2i, bool] = {}
		for day: int in range(1, 28):
			check(DayFind.kind_of(s, day) != DayFind.kind_of(s, day + 1), "seed %d day %d: not the day before's" % [s, day])
			pairs[Vector2i(posmod(day, 3), DayFind.kind_of(s, day))] = true
		for from: int in [3, 6, 21]:
			var three: Dictionary[int, bool] = {}
			for day: int in range(from, from + 3):
				three[DayFind.kind_of(s, day)] = true
			check_eq(three.size(), 3, "seed %d: each once in three days" % s)
		check_eq(pairs.size(), 9, "seed %d: with whatever else goes by threes each comes" % s)


func _check_places(wide: bool) -> void:
	var size: Vector2i = (DungeonSet.WIDE if wide else DungeonSet.OLD).sizes[Config.MAP_DUNGEON2]
	var none: int = 0
	for s: int in range(1, 31):
		var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON2)
		var d: WorldData = built[0]
		var gen: DungeonGen.Layout = built[1]
		var picks: QuietRooms.Picks = QuietRooms.of(s, size, Config.MAP_DUNGEON2)
		var boss: Rect2i = BossRoom.walk_of(gen.rooms[gen.boss_room] if gen.boss_room >= 0 else BossRoom.choose(d, gen, s).room)
		var tomb: Rect2i = Tomb.spot(d, picks.tombs, [] as Array[Vector2])
		for e: EditLog.WorldEdit in Tomb.edits(tomb, WorldData.PLACEABLE_TOMB_SEALED):
			EditLog.apply_to_data(d, e)
		var start: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(d))
		var before: int = _walked(d, start)
		for day: int in range(1, DAYS + 1):
			var spot: DayFind.Spot = DayFind.of_day(d, day)
			if spot == null:
				none += 1
				continue
			var what: String = "%s seed %d day %d (%s)" % ["wide" if wide else "old", s, day, DayFind.Kind.keys()[spot.kind]]
			check(DayFind.fits(d, spot) and spot.kind == DayFind.kind_of(s, day), "%s: free, and of its kind" % what)
			check(spot.room.has_point(spot.floor_cell()) and Movement.can_stand(d, Arena.spawn_feet(spot.floor_cell())), "%s: one can stand before it" % what)
			check(not picks.ambushes.has(spot.room) and not (tomb.has_area() and spot.room.encloses(tomb)) and not spot.room.intersects(boss)
				and not spot.room.has_point(start), "%s: in a room of its own (%s; ambushes %s, tomb %s, boss %s, start %s)" % [what, spot.room, picks.ambushes, tomb, boss, start])
			if spot.kind == DayFind.Kind.LOAD:
				check(DungeonGen.STEPS.any(func(step: Vector2i) -> bool: return Movement.is_blocked(d, spot.cell + step)), "%s: set down by a wall" % what)
			if spot.kind == DayFind.Kind.LAMP:
				EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, spot.cell, WorldData.PLACEABLE_LANTERN_OUT))
				check_eq(_walked(d, start), before - 1, "%s: it shuts nobody's way" % what)
				var shut: int = 0
				for i: int in 9:
					var c: Vector2i = spot.cell + Vector2i(i % 3 - 1, i / 3 - 1)
					shut += 1 if c != spot.cell and Movement.is_blocked(d, c) else 0
				check_eq(shut, 0, "%s: open all round it" % what)
				EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, spot.cell, WorldData.PLACEABLE_NONE))
	note("%s: %d of %d days without one" % ["wide" if wide else "old", none, 30 * DAYS])
	check(none <= 30 * DAYS / 10, "nearly every world has one a day (%d without)" % none)


## How many tiles one gets to from `start`, past whatever stands there now.
static func _walked(d: WorldData, start: Vector2i) -> int:
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for step: Vector2i in DungeonGen.STEPS:
			if not seen.has(c + step) and d.in_bounds(c + step) and not Movement.is_blocked(d, c + step):
				seen[c + step] = true
				queue.append(c + step)
	return seen.size()


## The byte tells the last 255 days apart.
func _check_byte() -> void:
	var p: WorldProgress = WorldProgress.new()
	check_eq(DayFind.last_day(p), -1, "none yet")
	for day: int in [1, 2, 254, 255, 256, 300, 5000]:
		p.day = day
		DayFind.laid(p)
		check(DayFind.last_day(p) == day and p.tale(DayFind.KEY) in range(1, 256), "day %d" % day)
		p.day = day + 254
		check_eq(DayFind.last_day(p), day, "day %d, 254 days later" % day)


class Down:
	extends RefCounted
	var a: Arena
	var d: WorldData
	var ps: Array[Player]
	var door: Vector2

	## One second and what comes of it. Returns how many edits.
	func second() -> int:
		var n: int = 0
		for t: int in Config.NET_TICK_RATE:
			for e: EditLog.WorldEdit in a.find.step(a, ps):
				EditLog.apply_to_data(d, e)
				n += 1
		return n

	func spot() -> DayFind.Spot:
		return DayFind.of_day(d, d.progress.day)

	func value(c: Vector2i) -> int:
		return d.get_value(WorldData.Layer.PLACEABLE, c)


## Somebody of `class_id` at the arrival of the second dungeon, on the first day from the second on with a thing of `kind`.
func _down(kind: int, class_id: String = "paladin") -> Down:
	var out: Down = Down.new()
	out.d = DungeonGen.build(3, DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	out.d.progress = WorldProgress.new()
	out.d.progress.day = 2
	for i: int in 9:  # days: each kind comes in them
		if DayFind.kind_of(3, out.d.progress.day) == kind:
			break
		out.d.progress.day += 1
	check_eq(DayFind.kind_of(3, out.d.progress.day), kind, "setup: a day of that kind")
	out.a = Arena.new()
	out.a.setup(out.d, 3)
	out.a.spawning = true
	out.a.find = DayFind.new()
	out.door = DungeonGen.arrival_point(out.d)
	var p: Player = Player.new()
	p.setup(out.d, class_id, out.door)
	_nodes.append(p)
	out.ps = [p]
	return out


func _check_laid() -> void:
	for kind: int in DayFind.KINDS:
		var m: Down = _down(kind)
		var spot: DayFind.Spot = m.spot()
		var what: String = DayFind.Kind.keys()[kind]
		check(m.second() > 0 and not DayFind.fits(m.d, spot), "%s: laid as somebody comes down" % what)
		check(m.second() == 0 and DayFind.last_day(m.d.progress) == m.d.progress.day, "%s: once" % what)
		m.a.find = DayFind.new()
		check_eq(m.second(), 0, "%s: nor again in a world opened anew" % what)
		m.d.progress.day += 1
		var next: DayFind.Spot = m.spot()
		check(next.kind != kind and m.second() > 0 and not DayFind.fits(m.d, next), "%s: the next day's is laid" % what)
		check(DayFind.fits(m.d, spot) == (kind == DayFind.Kind.LAMP), "%s: only the lantern leaves its place free (loose ore and a load lie on)" % what)
		if kind == DayFind.Kind.SILVER:
			check(Walls.hits_at(m.d, spot.cell) == 0 and Walls.kind_at(m.d, spot.cell) == Walls.KIND_ROCK, "the rock is whole again")


func _check_unseen() -> void:
	for kind: int in DayFind.KINDS:
		var m: Down = _down(kind)
		var spot: DayFind.Spot = m.spot()
		m.ps[0].sim_position = Arena.spawn_feet(spot.room.get_center())
		check_eq(m.second() + m.second(), 0, "%s: not before somebody's eyes" % DayFind.Kind.keys()[kind])
		check_eq(DayFind.last_day(m.d.progress), -1, "and it is still to come")
		m.ps[0].sim_position = m.door
		var h: HereticSim = m.a.spawn_heretic(Arena.spawn_feet(spot.floor_cell()), HereticSim.HOUND, false)
		check_eq(m.second(), 0, "nor on a foe")
		h.pos = m.door
		check(m.second() > 0, "they gone, it is laid")
		m.d.progress.day += 1
		m.ps[0].sim_position = Arena.spawn_feet(spot.floor_cell() + (Vector2i.DOWN if kind == DayFind.Kind.LAMP else Vector2i.ZERO))
		check_eq(m.second(), 0, "nor is it taken away before somebody's eyes")


func _check_load() -> void:
	var m: Down = _down(DayFind.Kind.LOAD)
	var spot: DayFind.Spot = m.spot()
	var bag: Vector2i = spot.room.get_center() if spot.room.get_center() != spot.cell else spot.room.get_center() + Vector2i.LEFT
	m.d.set_value(WorldData.Layer.PLACEABLE, bag, WorldData.PLACEABLE_BAG)
	m.second()
	check(m.value(spot.cell) == WorldData.PLACEABLE_NONE, "somebody's bag lies in that room: none beside it")
	m.d.set_value(WorldData.Layer.PLACEABLE, bag, WorldData.PLACEABLE_NONE)
	m.a.drops_due.resize(Config.MAX_DROPS - m.d.drops.size() - Config.DAY_FIND_LOAD.size() + 1)
	m.second()
	check(m.value(spot.cell) == WorldData.PLACEABLE_NONE, "no room on the ground for all of it: none")
	m.a.drops_due.clear()
	m.second()
	check(m.value(spot.cell) == WorldData.PLACEABLE_LOAD and m.d.drops_at(spot.cell).size() == Config.DAY_FIND_LOAD.size(), "a pilgrim's things")
	check(Movement.can_stand(m.d, Arena.spawn_feet(spot.cell)), "it is in nobody's way")
	check(WorldItems.oldest_plain_drops(m.d, 9).is_empty(), "nor cleared away for others' things")
	var day: int = m.d.progress.day
	for i: int in 9:  # days: the next load's is among them
		m.d.progress.day += 1
		m.second()
		if m.spot().kind == DayFind.Kind.LOAD:
			break
	check(m.spot().kind == DayFind.Kind.LOAD and m.d.progress.day > day, "setup: the next one's day")
	check(m.value(spot.cell) == WorldData.PLACEABLE_LOAD and m.d.layers[WorldData.Layer.PLACEABLE].count(WorldData.PLACEABLE_LOAD) == 1, "%d days later it lies there, and no other" % (m.d.progress.day - day))
	var p: Player = m.ps[0]
	p.sim_position = Arena.spawn_feet(spot.cell)
	var had: Array[int] = []
	for row: Array in Config.DAY_FIND_LOAD:
		var item: StringName = row[0]
		had.append(p.inventory.count_of(item))
	var o: WorldItems.Outcome = WorldItems.pickup(m.d, p.sim_position, "paladin", p.inventory, spot.cell)
	check(o.ok(), "F takes it (%s)" % o.why)
	for e: EditLog.WorldEdit in o.edits:
		EditLog.apply_to_data(m.d, e)
	for i: int in Config.DAY_FIND_LOAD.size():
		var item: StringName = Config.DAY_FIND_LOAD[i][0]
		var n: int = Config.DAY_FIND_LOAD[i][1]
		check_eq(p.inventory.count_of(item) - had[i], n, "%s" % item)
	check(m.value(spot.cell) == WorldData.PLACEABLE_NONE and m.d.drops_at(spot.cell).is_empty(), "nothing is left")
	for d: int in 9:
		p.sim_position = m.door
		m.d.progress.day += 1
		m.second()
	check(m.d.layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_LOAD), "taken, another comes")


func _check_silver() -> void:
	var m: Down = _down(DayFind.Kind.SILVER)
	var spot: DayFind.Spot = m.spot()
	m.second()
	check(Walls.kind_at(m.d, spot.cell) == Walls.KIND_ROCK and Walls.ore_at(m.d, spot.cell) == Walls.ORE_NONE, "no silver is seen in the rock: there is none")
	check_eq(Walls.crack_stage(Walls.hits_at(m.d, spot.cell), Walls.max_hits(m.d, spot.cell)), 3, "it was struck, as wide as cracks get")
	var loose: Array[WorldData.Drop] = m.d.drops_at(spot.floor_cell())
	check(loose.size() == 1 and loose[0].item == &"ore_silver" and loose[0].count == Config.DAY_FIND_ORE, "ore lies before it")
	var p: Player = m.ps[0]
	p.sim_position = Arena.spawn_feet(spot.floor_cell())
	var had: int = p.inventory.count_of(&"ore_silver")
	check(WorldItems.pickup(m.d, p.sim_position, "paladin", p.inventory, spot.floor_cell()).ok() and p.inventory.count_of(&"ore_silver") == had + Config.DAY_FIND_ORE,
		"F picks it up, with no pickaxe")
	var dug: int = Walls.pack(Walls.KIND_NONE, 0)
	EditLog.apply_to_data(m.d, EditLog.WorldEdit.new(WorldData.Layer.WALL, spot.cell, dug))
	p.sim_position = m.door
	m.d.progress.day += 1
	m.second()
	check_eq(m.d.get_value(WorldData.Layer.WALL, spot.cell), dug, "a rock dug out since stays so")


func _check_lamp() -> void:
	var m: Down = _down(DayFind.Kind.LAMP)
	var spot: DayFind.Spot = m.spot()
	m.second()
	check_eq(m.value(spot.cell), WorldData.PLACEABLE_LANTERN_OUT, "a lantern that is out")
	var tiles: Array[Vector2i] = []
	for y: int in range(spot.room.position.y, spot.room.end.y):
		for x: int in range(spot.room.position.x, spot.room.end.x):
			if Movement.can_stand(m.d, Arena.spawn_feet(Vector2i(x, y))):
				tiles.append(Vector2i(x, y))
	var kept: Callable = func(c: Vector2i) -> bool: return m.a.kept_quiet(Arena.spawn_feet(c))
	m.second()
	check(tiles.size() > 8 and not tiles.any(kept), "out: a room as any other")
	var o: WorldItems.Outcome = Building.toggle_door(m.d, Arena.spawn_feet(spot.cell + Vector2i.DOWN), spot.cell)
	check(o.ok() and o.item == &"lit", "F lights it")
	for e: EditLog.WorldEdit in o.edits:
		EditLog.apply_to_data(m.d, e)
	m.second()
	check(tiles.all(kept) and not m.a.kept_quiet(m.door), "lit: no foe comes up in its room, elsewhere as before")
	m.a.find = DayFind.new()
	m.second()
	check(tiles.all(kept), "nor in a world opened anew")
	m.ps[0].sim_position = Arena.spawn_feet(spot.cell + Vector2i.DOWN)
	m.d.progress.day += 1
	m.second()
	check(m.value(spot.cell) == WorldData.PLACEABLE_LANTERN and not tiles.any(kept), "the day over they come up again, though it burns while somebody looks")
	m.ps[0].sim_position = m.door
	m.second()
	check_eq(m.value(spot.cell), WorldData.PLACEABLE_NONE, "and then it is gone")


## Told only while it is lit before one's eyes, in its room.
func _check_told() -> void:
	var m: Down = _down(DayFind.Kind.LAMP)
	var spot: DayFind.Spot = m.spot()
	var here: Vector2 = Arena.spawn_feet(spot.room.get_center())
	var near: DayFind.Watch = DayFind.Watch.new()
	var far: DayFind.Watch = DayFind.Watch.new()
	var steps: Array[int] = [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_LANTERN_OUT, WorldData.PLACEABLE_LANTERN_OUT, WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_LANTERN,
		WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_LANTERN]
	for i: int in steps.size():
		EditLog.apply_to_data(m.d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, spot.cell, steps[i]))
		check_eq(near.lit(m.d, m.d.progress, here), i == 3, "step %d: told as it is lit, and never else" % i)
		check(not far.lit(m.d, m.d.progress, m.door), "nor somebody elsewhere")
	check(not DayFind.Watch.new().lit(m.d, m.d.progress, here), "nor who comes to one that burns")


func _check_built_on() -> void:
	for kind: int in DayFind.KINDS:
		var m: Down = _down(kind)
		var spot: DayFind.Spot = m.spot()
		EditLog.apply_to_data(m.d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, spot.floor_cell(), WorldData.PLACEABLE_LANTERN))
		check(m.second() == 0 and not m.a.kept_quiet(Arena.spawn_feet(spot.room.get_center())), "%s: somebody's lantern stands there: none that day" % DayFind.Kind.keys()[kind])
		m.d.progress.day += 1
		check(m.second() > 0 and m.value(spot.floor_cell()) == WorldData.PLACEABLE_LANTERN, "the next day's is laid, and his lantern stands")


func _check_far_from_it() -> void:
	var m: Down = _down(DayFind.Kind.LAMP)
	m.d.progress = null
	check_eq(m.second(), 0, "a world without days has none")
	var up: WorldData = DungeonGen.build(3, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	check(DayFind.of_day(up, 4) == null, "nor has the first dungeon")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_day_find")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	for kind: int in DayFind.KINDS:
		main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=find:%d" % kind])))
		main._physics_process(1.0 / 60.0)
		var d: WorldData = main.current_world().data
		var spot: DayFind.Spot = DayFind.of_day(d, main.world_progress().day)
		if not check(d.map_id == Config.MAP_DUNGEON2 and spot != null and spot.kind == kind and not DayFind.fits(d, spot), "--test-room=find:%d" % kind):
			continue
		check(spot.room.has_point(Aim.feet_cell(main.player.sim_position)), "in its room")
		check(main.arenas[Config.MAP_DUNGEON2].find != null and main.arenas[Config.MAP_SURFACE].find == null, "the second dungeon's arena has it")
		var beside: Vector2i = spot.floor_cell() + (Vector2i.DOWN if kind == DayFind.Kind.LAMP else Vector2i.ZERO)
		main.player.teleport(Arena.spawn_feet(beside))
		main._physics_process(1.0 / 60.0)
		check(not main.hud._note_texts.has(NamesKo.FIND_LIT), "nothing is said of it")
		if kind == DayFind.Kind.LOAD:
			var word: PackedStringArray = main.prompt_for(main.player)
			check(word.has("줍기 · " + NamesKo.FIND_LOAD), "F's word for the load (%s)" % word)
			var seen: FixtureView = main.current_world().fixtures
			check(seen.nodes.has(spot.cell) and String(seen.nodes[spot.cell].name).begins_with("Load_"), "one sees it")
			seen.setup(seen.data, seen.entities, seen.decals, seen.lights)
			check(seen.nodes.has(spot.cell), "and does in a world that opens with it")
			main.pick_up()
			main._physics_process(1.0 / 60.0)
			check(d.get_value(WorldData.Layer.PLACEABLE, spot.cell) == WorldData.PLACEABLE_NONE and not seen.nodes.has(spot.cell), "F takes it")
		if kind == DayFind.Kind.LAMP:
			main.toggle_door(spot.cell)
			main._physics_process(1.0 / 60.0)
			check(main.hud._note_texts.has(NamesKo.FIND_LIT), "lit, one is told what for (%s)" % main.hud._note_texts)
			main.hud._note_texts.clear()
			main._physics_process(1.0 / 60.0)
			check(not main.hud._note_texts.has(NamesKo.FIND_LIT), "once")
	var wide: int = UiText.width(NamesKo.FIND_LIT)
	check(wide <= 344, "it fits (%d px)" % wide)
	main.get_parent().remove_child(main)
	main.free()
