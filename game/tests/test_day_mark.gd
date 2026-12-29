extends "res://tests/base_test.gd"
## The elite of the day (docs/design/foes.md, 발굴 "오늘의 표적"): where, of which kind and trick on each day of every seed, that it comes once a day and
## unseen, shares the elites' rest, is found again in a world read, and that the villager who asks for a crystal tells the truth of it.

const K := preload("res://tests/test_kinds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_places()
	_check_day()
	_check_rest()
	_check_next_day()
	_check_read_back()
	_check_words()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _check_places() -> void:
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		var size: Vector2i = by.sizes[Config.MAP_DUNGEON]
		for s: int in range(1, 13):
			var name_of: String = "seed %d, %s" % [s, size]
			var cells: Array[Vector2i] = QuietRooms.marks(s, size, Config.MAP_DUNGEON)
			var a: Arena = _arena(s, by)
			check(not cells.is_empty(), "%s: a place" % name_of)
			for c: Vector2i in cells:
				check(a.deep_cells().has(c) and Movement.can_stand(a.data, Arena.spawn_feet(c)) and (a.chapel == null or not a.chapel.floor.has_point(c))
					and not QuietRooms.ambushes(s, size, Config.MAP_DUNGEON).any(func(r: Rect2i) -> bool: return r.has_point(c)), "%s: %s is deep, free and in no other's room" % [name_of, c])
				check(not a.boss.room.holds(Arena.spawn_feet(c)), "%s: %s is not the leader's" % [name_of, c])
			var kinds: Dictionary[String, bool] = {}
			for day: int in range(1, 120):
				var spot: DayMark.Spot = DayMark.of(s, size, day)
				var again: DayMark.Spot = DayMark.of(s, size, day)
				check(cells.has(spot.cell) and spot.cell == again.cell and spot.kind == again.kind and spot.trick == again.trick and spot.way == again.way, "%s, day %d: the same however often it is worked out" % [name_of, day])
				check(spot.kind != HereticSim.PRIEST, "%s, day %d: one that fights alone" % [name_of, day])
				kinds["%s %s" % [spot.kind, spot.trick]] = true
			check_eq(kinds.size(), 2 * ((Config.HERETIC_MIX["dungeon"] as Dictionary).size() - 1), "%s: every other kind with both its tricks in four months" % name_of)
			_check_turns(s, size, cells.size(), name_of)


## On the days somebody asks for a crystal, and no others are played: each time another place, every one of them visited.
func _check_turns(s: int, size: Vector2i, places: int, name_of: String) -> void:
	var last: DayMark.Spot = null
	var seen: Dictionary[Vector2i, int] = {}
	for day: int in range(1, 100):
		var asked: int = 0
		for id: StringName in VillagerTalk.IDS:
			asked += int(VillagerTalk.request(id, s, day, 1) != null and VillagerTalk.request(id, s, day, 1).item == &"crystal_fire")
		check_eq(VillagerTalk.crystals_asked(s, day) - VillagerTalk.crystals_asked(s, day - 1), asked, "%s, day %d: the requests counted" % [name_of, day])
		if asked == 0:
			continue
		var spot: DayMark.Spot = DayMark.of(s, size, day)
		check(last == null or places < 2 or asked > 1 or last.cell != spot.cell, "%s, day %d: not where the last one was" % [name_of, day])
		seen[spot.cell] = seen.get(spot.cell, 0) + 1
		last = spot
	check_eq(seen.size(), places, "%s: every place in its turn" % name_of)


## Dungeon 1 of seed `s` as Main and the host set it up, nobody coming of itself, the leader in his room.
func _arena(s: int, by: DungeonSet = DungeonSet.OLD) -> Arena:
	var a: Arena = K.game_arena(DungeonGen.generate(s, by.sizes[Config.MAP_DUNGEON]), K.pinned("day"))
	var o: CliOptions = CliOptions.new()
	WorldRules.setup_arena(a, K.pinned("day"), null, o)
	a.boss = BossFight.new()
	a.boss.setup_for(a, Config.MAP_DUNGEON, s)
	if a.chapel != null:
		a.chapel.rest = 1 << 30  # they stay away: only the elite of the day is looked at here
	a.spawn_timer = -60 * 60 * 60
	return a


## [the arena, somebody at the arrival, the players, day 1's spot], a tick from its looking for the elite.
func _begun(s: int = 1) -> Array:
	var a: Arena = _arena(s)
	var p: Player = Player.new()
	p.setup(a.data, "paladin", DungeonGen.arrival_point(a.data))
	_nodes.append(p)
	a.mark.spot = DayMark.of(s, a.data.size, 1)
	return [a, p, [p] as Array[Player]]


func _check_day() -> void:
	for s: int in [1, 4, 6]:
		var g: Array = _begun(s)
		var a: Arena = g[0]
		var ps: Array[Player] = g[2]
		K.ticks(a, ps, Config.NET_TICK_RATE + 1)
		if not check(a.mark.foe != null and a.heretics.size() == 1, "seed %d: in the morning it stands there" % s):
			continue
		var foe: HereticSim = a.mark.foe
		var spot: DayMark.Spot = a.mark.spot
		check(foe.elite and foe.kind == spot.kind and foe.trick == spot.trick and foe.pos == Arena.spawn_feet(spot.cell), "seed %d: an elite of the kind and the trick told, where it was told" % s)
		check(a.alive_heretics() == 0 and a.elite_rest == 0, "seed %d: the rest of the dungeon as it was" % s)
		K.ticks(a, ps, 5 * 60 * Config.NET_TICK_RATE / 10)
		check(a.mark.foe == foe and foe.pos.distance_to(Arena.spawn_feet(spot.cell)) < Config.TILE, "seed %d: it waits" % s)
		a.hit_heretic(foe, 100000)
		K.ticks(a, ps, 1)
		check(a.mark.foe == null and a.mark.fell_on == 1 and a.elite_rest >= Config.HERETIC_ELITE_REST_TICKS - 1, "seed %d: fallen, the elites rest" % s)
		a.elite_rest = 0
		K.ticks(a, ps, 3 * Config.NET_TICK_RATE)
		check(a.mark.foe == null and not a.heretics.any(func(h: HereticSim) -> bool: return h.alive()), "seed %d: one a day" % s)


## It waits for the elites' rest and for nobody to look, and stands beside its tile where that is built on.
func _check_rest() -> void:
	var g: Array = _begun()
	var a: Arena = g[0]
	var p: Player = g[1]
	var ps: Array[Player] = g[2]
	a.elite_rest = 2 * Config.NET_TICK_RATE
	K.ticks(a, ps, Config.NET_TICK_RATE + 1)
	check(a.mark.foe == null, "the elites rest: not yet")
	var home: Vector2 = Arena.spawn_feet(a.mark.spot.cell)
	var from: Vector2 = p.sim_position
	# farther off than anything comes up (Arena.stands_ok), but in sight
	var far: Vector2 = Vector2.INF
	for i: int in 64:
		for tiles: int in range(ceili(Config.HERETIC_SPAWN_MIN_PLAYER_PX / Config.TILE) + 2, 30):
			var feet: Vector2 = home + Vector2(tiles * Config.TILE, 0.0).rotated(TAU * i / 64.0)
			if far == Vector2.INF and Movement.can_stand(a.data, feet) and Combat.line_clear(a.data, Combat.body_point(feet), Combat.body_point(home)):
				far = feet
	if check(far != Vector2.INF, "setup: somewhere to see its place from"):
		p.sim_position = far
		a.elite_rest = 0
		a.mark._stand(a, ps)
		check(a.mark.foe == null or a.mark.foe.pos != home, "somebody sees the place: not before his eyes")
		a.heretics.clear()
		a.mark.foe = null
	p.sim_position = from
	a.data.set_value(WorldData.Layer.WALL, a.mark.spot.cell, Walls.pack(Walls.KIND_ROCK, 1))
	K.ticks(a, ps, Config.NET_TICK_RATE + 1)
	check(a.mark.foe != null and a.mark.foe.pos != home and a.mark.foe.pos.distance_to(home) <= Config.TILE + 0.01, "its tile walled: beside it")


## The next day's takes the place of one nobody met; one that is being fought stays and is nobody's mark.
func _check_next_day() -> void:
	for fought: bool in [false, true] as Array[bool]:
		var g: Array = _begun()
		var a: Arena = g[0]
		var ps: Array[Player] = g[2]
		K.ticks(a, ps, Config.NET_TICK_RATE + 1)
		var old: HereticSim = a.mark.foe
		var p: Player = g[1]
		if fought:
			p.sim_position = old.pos + Vector2(2.0, 0.0)
		a.mark.spot = DayMark.of(1, a.data.size, 2)
		K.ticks(a, ps, 1)
		check_eq(a.heretics.has(old), fought, "the day after, %s" % ("he before it: it stays" if fought else "nobody met it: it is gone"))
		check(a.mark.foe != old, "and it is not that day's")
		a.mark.spot = null
		K.ticks(a, ps, 1)
		check(a.mark.foe == null, "a day without one")


## The file keeps the elite but not its trick (HereticSim.trick): the one it has is taken for the day's, and no other comes beside it.
func _check_read_back() -> void:
	var g: Array = _begun()
	var a: Arena = g[0]
	var ps: Array[Player] = g[2]
	K.ticks(a, ps, Config.NET_TICK_RATE + 1)
	var foe: HereticSim = a.mark.foe
	var spot: DayMark.Spot = a.mark.spot
	foe.trick = not spot.trick
	a.mark = DayMark.new()
	a.mark.spot = spot
	K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe == foe and foe.trick == spot.trick and a.heretics.size() == 1, "a world read: the same one, its trick as it was told")


func _progress(day: int) -> WorldProgress:
	var p: WorldProgress = WorldProgress.new()
	p.altar_tier = 1
	p.day_tier = 1
	p.day = day
	return p


func _check_words() -> void:
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(7)
	var both: int = 0
	for day: int in range(1, 57):
		var p: WorldProgress = _progress(day)
		var who: Array[StringName] = []
		for id: StringName in VillagerTalk.IDS:
			var r: VillagerTalk.Request = visit.open_request(id, p)
			if r != null and r.item == &"crystal_fire":
				who.append(id)
				var spot: DayMark.Spot = DayMark.of(7, Config.DUNGEON_SIZE, day)
				visit.mark = spot
				var text: String = visit.asks(id, r)
				check(text.contains(NamesKo.COMPASS[spot.way]) and text.contains(str(NamesKo.TRICKS[spot.kind][int(spot.trick)])) and text.contains(str(r.reward)), "day %d, %s: where, which and for how much: '%s'" % [day, id, text])
				visit.mark = null
				check(not visit.asks(id, r).contains("던전") and visit.asks(id, r).contains(NamesKo.ANY_CRYSTAL), "day %d, %s: none to be found, a crystal is asked for" % [day, id])
		check_eq(VillagerTalk.wants_crystal(7, p), not who.is_empty(), "day %d: whether anybody asks for one" % day)
		both += int(who.size() > 1)
		p.served.assign(VillagerTalk.IDS)
		check(not VillagerTalk.wants_crystal(7, p), "day %d: served, nobody does" % day)
	check_eq(both, 1, "the smith and the innkeeper ask for one on the same day once in 56")
	var bag: Inventory = Inventory.new()
	bag.add(&"crystal_ice", 1)
	check_eq(VillagerTalk.held(bag, &"crystal_fire"), 1, "any crystal does")
	var given: WorldProgress = _progress(1)
	while visit.open_request(&"smith", given).item != &"crystal_fire":
		given.day += 1
	var wants: VillagerTalk.Request = visit.open_request(&"smith", given)
	bag.add(&"crystal_earth", 1)
	check(VillagerTalk.hand_over(&"smith", wants, bag, given).is_empty() and VillagerTalk.held(bag, &"crystal_fire") == 1 and bag.count_of(ItemDB.MONEY) == wants.reward, "one of two is taken, and paid for")
	check(VillagerTalk.hand_over(&"smith", wants, bag, given) == VillagerTalk.WHY_SERVED and bag.count_of(ItemDB.MONEY) == wants.reward, "once a day")


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_day_mark")]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	var p: WorldProgress = main.world_progress()
	var s: int = main.world.data.world_seed
	p.altar_tier = 1
	p.day_tier = 1
	while VillagerTalk.wants_crystal(s, p):
		p.day += 1
	main._mark_the_day()
	check(main._day_mark == null and main.visit.mark == null, "nobody asks for one: none")
	while not VillagerTalk.wants_crystal(s, p):
		p.day += 1
	main._mark_the_day()
	var spot: DayMark.Spot = main.visit.mark
	if not check(spot != null and spot.day == p.day, "somebody does: it is told of"):
		return
	main.travel(Config.MAP_DUNGEON)
	main._physics_process(1.0 / 60.0)
	main._mark_the_day()
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.mark != null and a.mark.spot == spot and main.arenas[Config.MAP_SURFACE].mark == null, "and the first dungeon has it")
	check(DungeonSet.under(main.world.data).sizes[Config.MAP_DUNGEON] == a.data.size and s == a.data.world_seed, "worked out for the dungeon there is")
	a.mark._stand(a, [] as Array[Player])
	a.hit_heretic(a.mark.foe, 100000)
	main._physics_process(1.0 / 60.0)
	main._mark_the_day()
	check(main.visit.mark == null and main._day_mark == spot, "fallen: nobody is sent there any more")
	p.served.assign(VillagerTalk.IDS)
	main._mark_the_day()
	check(main._day_mark == spot, "the thing handed over: still that day's")
	p.day += 1
	a.heretics.clear()
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=mark"])))
	check(a.mark.foe != null and main.player.sim_position.distance_to(a.mark.foe.pos) < 11.0 * Config.TILE and Combat.line_clear(a.data, Combat.body_point(main.player.sim_position), Combat.body_point(a.mark.foe.pos)),
		"--test-room=mark: it is in sight")
	main.player.sim_position = a.mark.foe.pos + (main.player.sim_position - a.mark.foe.pos).normalized() * 2.0 * Config.TILE
	main._physics_process(1.0 / 60.0)
	main._update_trick_names()
	var node: Heretic = main._combat_view_of(Config.MAP_DUNGEON).heretics.get(a.mark.foe.id, null)
	var told: String = NamesKo.villager_ask(&"smith", &"crystal_fire", 1, 18, a.mark.spot)
	check(main._named_elite == a.mark.foe.id and node != null and node.trick_name != null and told.contains(NamesKo.trick(a.mark.foe)), "come near, its trick's name shows, as the smith says it")
	main.get_parent().remove_child(main)
	main.free()
