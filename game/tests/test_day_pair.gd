extends "res://tests/base_test.gd"
## Who most of those in the first dungeon are each day (docs/design/foes.md "오늘의 무리", DayPair): which pair on which day, how many of them come, that who was
## left from yesterday is drawn again out of sight and nobody else is, and who is told where.

const K := preload("res://tests/test_kinds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_days()
	_check_rolls()
	_check_turn()
	await _check_main()
	for n: Node in _nodes:
		n.free()
	return failures


func _check_days() -> void:
	var firsts: Dictionary[StringName, int] = {}
	var ways: Dictionary[StringName, bool] = {}
	for s: int in range(1, 61):
		check(DayPair.on(s, 1) == &"" and DayPair.on(s, 0) == &"" and DayPair.on(s, -4) == &"", "seed %d: none on the first day" % s)
		firsts[DayPair.on(s, 2)] = true
		ways[StringName("%s>%s" % [DayPair.on(s, 2), DayPair.on(s, 3)])] = true
		for day: int in range(2, 30):
			var two: Array = DayPair.two(DayPair.on(s, day))
			var next: Array = DayPair.two(DayPair.on(s, day + 1))
			check(not next.has(two[0]) and not next.has(two[1]), "seed %d, day %d: neither is of the next day's (%s, %s)" % [s, day, two, next])
			var five: Dictionary[StringName, bool] = {}
			for d: int in range(day, day + 5):
				five[DayPair.on(s, d)] = true
			check_eq(five.size(), 5, "seed %d: all five in the days from %d on" % [s, day])
	check(firsts.size() == 5 and ways.size() == 10, "not the same in every world (%d first, %d ways on)" % [firsts.size(), ways.size()])
	check(NamesKo.PAIRS.keys() == DayPair.PAIRS.keys(), "a line for each pair")
	for pair: StringName in DayPair.PAIRS:
		var of: Dictionary[StringName, int] = {}
		of.assign(DayPair.PAIRS[pair])
		var two: Array = DayPair.two(pair)
		check("%s_%s" % two == pair and of.size() == 5 and of.keys().all(func(k: StringName) -> bool: return Config.HERETIC_MIX["dungeon"].has(k)), "%s: all five who live there, its two first" % pair)
		var whole: int = 0
		for k: StringName in of:
			whole += of[k]
		check(whole == 100 and of[two[0]] + of[two[1]] >= 65 and of.keys().all(func(k: StringName) -> bool: return two.has(k) or of[k] < of[two[1]]), "%s: of a hundred, those two two in three and more (%s)" % [pair, of])


func _arena(s: int, day: int, map: int = Config.MAP_DUNGEON) -> Arena:
	var d: WorldData = DungeonGen.build(s, DungeonSet.WIDE.sizes[map], map)[0]
	d.progress = WorldProgress.new()
	d.progress.day = day
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.pairs_on = true
	return a


func _shares(a: Arena) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: int in range(1, 6001):
		var k: StringName = a.roll_kind(id)
		out[k] = out.get(k, 0) + 1
	return out


## Each kind in its share of the pair's; nothing on the first day, elsewhere, or not switched on.
func _check_rolls() -> void:
	var a: Arena = _arena(4, 1)
	var plain: Arena = _arena(4, 2)
	plain.pairs_on = false
	var as_ever: Dictionary[StringName, int] = _shares(plain)
	check(a.day_pair() == &"" and _shares(a) == as_ever and plain.day_pair() == &"", "the first day, and not switched on: as ever (%s)" % [as_ever])
	a.data.progress.day = 2
	check(a.day_pair() == DayPair.on(4, 2) and _shares(a) != as_ever, "the second day: the day's")
	for pair: StringName in DayPair.PAIRS:
		a.pair_as = pair
		var got: Dictionary[StringName, int] = _shares(a)
		for k: StringName in DayPair.PAIRS[pair]:
			var due: int = DayPair.PAIRS[pair][k]
			var came: int = got.get(k, 0)
			check(absf(came / 60.0 - due) < 3.0, "%s: %s %.1f for %d" % [pair, k, came / 60.0, due])
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON2]:
		var o: Arena = Arena.new()
		o.map_id = map
		o.pairs_on = true
		o.pair_as = &"priest_flagellant"
		check(o.day_pair() == &"", "map %d: nowhere else" % map)
		o.data = a.data
		o.kinds_on = true
		o._spawn_rolled(Vector2(200, 200), Vector2i(12, 12), [] as Array[Player])
		check(o.heretics.size() == 1 and o.rolled.is_empty(), "map %d: nor is it kept who came up" % map)


## Who is left from yesterday: drawn again where he stands if he came by himself, is whole and nobody sees him, once a day; everybody else stays who he is.
func _check_turn() -> void:
	var a: Arena = _arena(4, 1)
	var p: Player = Player.new()
	p.setup(a.data, "paladin", DungeonGen.arrival_point(a.data))
	_nodes.append(p)
	var ps: Array[Player] = [p]
	check(DayPair.turn(a, ps) == 0 and a.pair_day == 1, "the first day: nobody to draw again")
	var far: Array[Vector2] = []
	for c: Vector2i in Arena.dungeon_spawn_cells(a.data):
		var feet: Vector2 = Arena.spawn_feet(c)
		if not Ambush._seen(a, ps, feet) and far.all(func(o: Vector2) -> bool: return o.distance_to(feet) > 48.0):
			far.append(feet)
	if not check(far.size() >= 8, "room for eight out of sight (%d)" % far.size()):
		return
	var left: Array[HereticSim] = []
	for i: int in 7:
		left.append(a.spawn_heretic(far[i], HereticSim.KNIFE, i == 1))
		a.rolled[left[i].id] = true
	a.rolled.erase(left[2].id)  # a room's, or the hauler
	left[3].hp -= 1
	left[4].has_target = true
	left[5].errand = true
	left[6].pos = p.sim_position + Vector2(8, 0)
	var next: int = a.next_id
	check(DayPair.turn(a, ps) == 0, "later that day: nobody")
	a.data.progress.day = 2
	check(DayPair.turn(a, [] as Array[Player]) == 0 and a.pair_day == 1, "the next, nobody down there: not yet")
	check_eq(DayPair.turn(a, ps), 1, "somebody comes: who was left and whole")
	check(not a.heretics.has(left[0]) and range(1, 7).all(func(i: int) -> bool: return a.heretics.has(left[i])), "nobody else: the elite, who came with a room, who is hurt, after somebody, on his way or seen")
	var new: HereticSim = a.heretics[-1]
	check(a.heretics.size() == 7 and new.id == next and new.pos == far[0] and new.kind == a.roll_kind(next) and a.rolled.has(next), "another where he stood, of the day's")
	check(DayPair.turn(a, ps) == 0, "once a day")
	left[4].has_target = false
	a.data.progress.day = 3
	check_eq(DayPair.turn(a, ps), 2, "the day after that: he, and who has lost his foe since")
	var off: Arena = _arena(4, 1)
	off.pairs_on = false
	off.rolled[off.spawn_heretic(far[0]).id] = true
	off.data.progress.day = 2
	check(DayPair.turn(off, ps) == 0, "not switched on: nobody")
	# By itself, as the fights go on: a minute of the second day, and who came up is of the day's draw.
	var b: Arena = _arena(4, 2)
	for t: int in 60 * 60:
		p.vitals.hp = Config.PLAYER_HP_MAX
		K.ticks(b, ps, 1)
	check(b.pair_day == 2 and not b.rolled.is_empty(), "a minute down there: %d came up" % b.rolled.size())
	check(b.heretics.filter(func(h: HereticSim) -> bool: return b.rolled.has(h.id)).all(func(h: HereticSim) -> bool: return h.kind == b.roll_kind(h.id)), "each of the day's draw")


## The solo game: told once a day by the way down, or down there who did not hear it above; nothing on the first day, nor far off.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_day_pair")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	var p: WorldProgress = main.world_progress()
	var s: int = main.world.data.world_seed
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.pairs_on and a.pair_as == &"", "switched on alone")
	var way: Rect2i = SurfaceGen.entrance_rect(main.world.data)
	var by: Vector2 = Arena.spawn_feet(Vector2i(way.get_center().x, way.end.y))
	var said: Callable = func() -> int: return Array(main.hud._note_texts).filter(func(t: String) -> bool: return NamesKo.PAIRS.values().has(t)).size()
	main.player.sim_position = by
	main._note_pair()
	check_eq(said.call(), 0, "the first day: nothing")
	p.day = 2
	main.player.sim_position = Arena.spawn_feet(way.get_center() + Vector2i(0, 20 if way.end.y + 24 < main.world.data.size.y else -20))
	main._note_pair()
	check_eq(said.call(), 0, "far from it: nothing")
	main.player.sim_position = by
	main._note_pair()
	main._note_pair()
	check_eq(main.hud._note_texts.count(NamesKo.PAIRS[DayPair.on(s, 2)]), 1, "by the way down: said, once")
	main.travel(Config.MAP_DUNGEON)
	main.hud._note_texts.clear()
	main._note_pair()
	check_eq(said.call(), 0, "heard above: not again below")
	p.day = 3
	check_eq(a.day_pair(), DayPair.on(s, 3), "the dungeon's day is the world's")
	main._note_pair()
	check_eq(main.hud._note_texts.count(NamesKo.PAIRS[DayPair.on(s, 3)]), 1, "another day begins down there: said there")
	var asked: CliOptions = CliOptions.parse(PackedStringArray(["--test-pair=knife_crossbow"]))
	check(asked.errors.is_empty() and asked.test_pair == &"knife_crossbow" and not CliOptions.parse(PackedStringArray(["--test-pair=knife"])).errors.is_empty(), "the pairs there are to ask for")
	main.get_parent().remove_child(main)
	main.free()
