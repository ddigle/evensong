extends "res://tests/base_test.gd"
## The days on which heretics are among the corrupted of the second dungeon (● R124, docs/design/foes.md "섞이는 날", MixedDay): which days and which kind,
## how many of them come, that whoever is left goes on the next day, from a file too, and who is told where.

const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_days()
	_check_rolls()
	_check_comes()
	_check_leaves()
	_check_read_back()
	await _check_main()
	for n: Node in _nodes:
		n.free()
	return failures


func _check_days() -> void:
	var starts: Dictionary[int, bool] = {}
	var firsts: Dictionary[StringName, int] = {}
	for s: int in range(1, 61):
		var days: Array[int] = []
		var kinds: Array[StringName] = []
		for day: int in range(1, 100):
			var kind: StringName = MixedDay.kind_on(s, day)
			check_eq(MixedDay.kind_on(s, day), kind, "seed %d, day %d: the same however often it is asked" % [s, day])
			if kind != &"":
				days.append(day)
				kinds.append(kind)
		starts[days[0]] = true
		firsts[kinds[0]] = firsts.get(kinds[0], 0) + 1
		check(days.size() == 33 and days[0] <= MixedDay.EVERY and range(1, days.size()).all(func(i: int) -> bool: return days[i] == days[i - 1] + MixedDay.EVERY), "seed %d: one day in three (%s)" % [s, days])
		for i: int in kinds.size() - 4:
			var five: Dictionary[StringName, bool] = {}
			for k: StringName in kinds.slice(i, i + 5):
				five[k] = true
			check(five.size() == 5 and five.keys().all(func(k: StringName) -> bool: return Config.HERETIC_MIX["dungeon"].has(k)), "seed %d: all five of the first dungeon's by turns (%s)" % [s, kinds.slice(i, i + 5)])
	check(starts.size() == MixedDay.EVERY and firsts.size() == 5 and firsts.values().all(func(n: int) -> bool: return n <= 24), "not the same days in every world (%s), nor the same kind first (%s)" % [starts.keys(), firsts])
	check(MixedDay.kind_on(1, 0) == &"" and MixedDay.kind_on(1, -3) == &"", "no day, none")
	check((NamesKo.MIXED.keys() as Array).all(func(k: StringName) -> bool: return Config.HERETIC_MIX["dungeon"].has(k)) and NamesKo.MIXED.size() == 5, "a line for each kind")


## The second dungeon of world `s`, wide, on `day` of its progress.
func _arena(s: int, day: int, map: int = Config.MAP_DUNGEON2) -> Arena:
	var d: WorldData = DungeonGen.build(s, DungeonSet.WIDE.sizes[map], map)[0]
	d.progress = WorldProgress.new()
	d.progress.day = day
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.mixed_on = true
	return a


func _next(s: int, day: int, mixed: bool) -> int:
	while (MixedDay.kind_on(s, day) != &"") != mixed:
		day += 1
	return day


func _shares(a: Arena) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: int in range(1, 6001):
		var k: StringName = a.roll_kind(id)
		out[k] = out.get(k, 0) + 1
	return out


## The day's kind beside the others in its share, on no other day, in no other place, and nowhere it was not switched on.
func _check_rolls() -> void:
	var day: int = _next(4, 1, true)
	var kind: StringName = MixedDay.kind_on(4, day)
	var a: Arena = _arena(4, day)
	check_eq(a.mixed_kind(), kind, "the day's")
	var got: Dictionary[StringName, int] = _shares(a)
	var whole: int = 10 + MixedDay.WEIGHT
	for row: Array in [[kind, MixedDay.WEIGHT], [HereticSim.HOUND, 3], [HereticSim.BLOATED, 3], [HereticSim.ROOT, 4]]:
		var k: StringName = row[0]
		var w: int = row[1]
		var of_all: int = got.get(k, 0)
		check(absf(of_all / 6000.0 - w / float(whole)) < 0.03, "%s: %d of 6000 for %d in %d" % [k, of_all, w, whole])
	check_eq(got.size(), 4, "and nobody else (%s)" % [got])
	var plain: Arena = _arena(4, day)
	plain.mixed_on = false
	var as_ever: Dictionary[StringName, int] = _shares(plain)
	check(plain.mixed_kind() == &"" and as_ever.size() == 3 and not as_ever.has(kind), "not switched on (a session's): as ever (%s)" % [as_ever])
	a.data.progress.day = _next(4, day, false)
	check(a.mixed_kind() == &"" and _shares(a) == as_ever, "another day: as ever")
	a.mixed_as = HereticSim.PRIEST
	check(a.mixed_kind() == HereticSim.PRIEST and _shares(a).has(HereticSim.PRIEST), "the one a test asks for, whatever the day")
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON]:
		var o: Arena = Arena.new()
		o.map_id = map
		o.mixed_on = true
		o.mixed_as = HereticSim.PRIEST
		check(o.mixed_kind() == &"", "map %d: nowhere else" % map)
	check(Config.HERETIC_MIX["dungeon2"].size() == 3, "who lives there is as it was")


## Five minutes of such a day: they come as the others do, no more at once than on any day.
func _check_comes() -> void:
	for kind: StringName in Config.HERETIC_MIX["dungeon"]:
		var a: Arena = _arena(4, 1)
		a.mixed_as = kind
		var p: Player = Player.new()
		p.setup(a.data, "paladin", DungeonGen.arrival_point(a.data))
		_nodes.append(p)
		var ps: Array[Player] = [p]
		var came: Dictionary[StringName, int] = {}
		var known: Dictionary[int, bool] = {}
		var most: int = 0
		for t: int in 5 * 60 * 60:
			p.vitals.hp = Config.PLAYER_HP_MAX
			K.ticks(a, ps, 1)
			for h: HereticSim in a.heretics:
				if not known.has(h.id):
					known[h.id] = true
					came[h.kind] = came.get(h.kind, 0) + 1
			most = maxi(most, a.alive_heretics())
			if t % 1800 == 0:
				for h: HereticSim in a.heretics.duplicate():
					a.hit_heretic(h, 9999, p.get_instance_id())
		var of_it: int = came.get(kind, 0)
		check(of_it > 0 and came.size() == 4, "%s: among the others (%s)" % [kind, came])
		check(most <= a.cap() + roundi(HereticSim.kind_num(HereticSim.HOUND, "pack")) - 1, "%s: no more at once than ever (%d of %d)" % [kind, most, a.cap()])


## The day after: whoever is no more of the day goes, but not from before anybody's eyes nor out of a fight; the corrupted stay, and so does the new day's kind.
func _check_leaves() -> void:
	var day: int = _next(4, 1, true)
	var a: Arena = _arena(4, day)
	var kind: StringName = a.mixed_kind()
	var cells: Array[Vector2i] = Arena.dungeon_spawn_cells(a.data)
	var at: Vector2 = Arena.spawn_feet(cells[0])
	var p: Player = Player.new()
	p.setup(a.data, "paladin", DungeonGen.arrival_point(a.data))
	_nodes.append(p)
	var ps: Array[Player] = [p]
	check(not Ambush._seen(a, ps, at), "setup: out of his sight")
	var left: HereticSim = a.spawn_heretic(at, kind)
	var lives: HereticSim = a.spawn_heretic(at, HereticSim.BLOATED)
	check_eq(MixedDay.leave(a, ps), 0, "on the day itself they all stay")
	a.data.progress.day = day + 1
	left.has_target = true
	check(MixedDay.leave(a, ps) == 0 and a.heretics.has(left), "after somebody: he fights on")
	left.has_target = false
	left.pos = p.sim_position + Vector2(8, 0)
	check(MixedDay.leave(a, ps) == 0 and a.heretics.has(left), "seen: he stays till nobody looks")
	left.pos = at
	a.mixed_as = kind
	check_eq(MixedDay.leave(a, ps), 0, "his kind's day again: he stays")
	a.mixed_as = &""
	a.mixed_on = false
	check(MixedDay.leave(a, ps) == 1 and not a.heretics.has(left) and a.heretics.has(lives), "then he is gone, in a session too, and who lives there is not")
	left = a.spawn_heretic(at, kind)
	a.mixed_on = true
	a.spawn_timer = a.spawn_interval() - 1
	K.ticks(a, ps, 1)
	check(not a.heretics.has(left) and a.heretics.has(lives), "by itself, as the next ones come")
	var above: Arena = _arena(4, day + 1, Config.MAP_DUNGEON)
	var home: HereticSim = above.spawn_heretic(Arena.spawn_feet(Arena.dungeon_spawn_cells(above.data)[0]), kind)
	check(MixedDay.leave(above, [] as Array[Player]) == 0 and above.heretics.has(home), "where he lives nobody sends him off")


## A world saved on such a day and opened again: who was there is, and goes the day after; nothing else is kept of it.
func _check_read_back() -> void:
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.fresh(9)
	var p: WorldProgress = rig.maps[Config.MAP_SURFACE].progress
	p.day = _next(9, 1, true)
	rig.maps[Config.MAP_DUNGEON2] = DungeonGen.build(9, DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	rig.add_dungeon2(9)
	var a: Arena = rig.arenas[Config.MAP_DUNGEON2]
	a.mixed_on = true
	var kind: StringName = a.mixed_kind()
	var at: Vector2 = Arena.spawn_feet(Arena.dungeon_spawn_cells(a.data)[0])
	a.spawn_heretic(at, kind, true)
	a.spawn_heretic(at, HereticSim.ROOT)
	var bytes: PackedByteArray = rig.capture()
	var s: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok() and s.fitted.is_empty() and s.maps.has(Config.MAP_DUNGEON2), "the world opens, nothing fitted: %s %s" % [s.error, " ".join(s.fitted)]):
		return
	var b: Arena = SaveWorldTest.Rig.loaded(s).arenas[Config.MAP_DUNGEON2]
	b.mixed_on = true
	check_eq(b.heretics.map(func(h: HereticSim) -> Array: return [h.kind, h.elite]), [[kind, true], [HereticSim.ROOT, false]], "both are there again")
	check(b.mixed_kind() == kind and MixedDay.leave(b, [] as Array[Player]) == 0, "on the same day: his day still")
	WorldProgress.of(b.data).day += 1
	check(MixedDay.leave(b, [] as Array[Player]) == 1 and b.heretics.size() == 1, "opened again, a day later: he goes")


## The solo game: told once a day by the way down, or down there who did not hear it above; nothing on other days, nor far off, nor in the first dungeon.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_mixed_day")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	var p: WorldProgress = main.world_progress()
	var s: int = main.world.data.world_seed
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	check(a.mixed_on and a.mixed_as == &"", "switched on alone")
	p.day = _next(s, 1, true)
	var line: String = NamesKo.MIXED[MixedDay.kind_on(s, p.day)]
	var way: Rect2i = SurfaceGen.entrance2_rect(main.world.data)
	var by: Vector2 = Arena.spawn_feet(Vector2i(way.get_center().x, way.end.y))
	main.player.sim_position = by
	main._note_mixed()
	check(not main.hud._note_texts.has(line), "the second way down still shut: nothing")
	p.altar_tier = Config.ENTRANCE2_TIER
	main.world.altar_tier_changed()
	main.player.sim_position = Arena.spawn_feet(Vector2i(way.get_center().x, way.end.y + 20)) if way.end.y + 24 < main.world.data.size.y else Arena.spawn_feet(Vector2i(way.get_center().x, way.position.y - 20))
	main._note_mixed()
	check(not main.hud._note_texts.has(line), "far from it: nothing")
	main.player.sim_position = by
	main._note_mixed()
	main._note_mixed()
	check_eq(main.hud._note_texts.count(line), 1, "by the way down: said, once")
	main.travel(Config.MAP_DUNGEON2)
	main.hud._note_texts.clear()
	main._note_mixed()
	check(not main.hud._note_texts.has(line), "heard above: not again below")
	p.day = _next(s, p.day + 1, true)
	line = NamesKo.MIXED[MixedDay.kind_on(s, p.day)]
	check(a.mixed_kind() == MixedDay.kind_on(s, p.day), "the dungeon's day is the world's")
	main._note_mixed()
	check(main.hud._note_texts.has(line), "another such day begins down there: said there")
	main.hud._note_texts.clear()
	p.day += 1
	main._note_mixed()
	check(main.hud._note_texts.is_empty(), "a day like any other: nothing (%s)" % [main.hud._note_texts])
	var asked: CliOptions = CliOptions.parse(PackedStringArray(["--test-mixed=priest"]))
	check(asked.errors.is_empty() and asked.test_mixed == HereticSim.PRIEST and not CliOptions.parse(PackedStringArray(["--test-mixed=hound"])).errors.is_empty(), "the kinds there are to ask for")
	main.get_parent().remove_child(main)
	main.free()
