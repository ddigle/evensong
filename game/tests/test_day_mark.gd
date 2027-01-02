extends "res://tests/base_test.gd"
## The elite of the day (docs/design/foes.md, 발굴 "오늘의 표적"): where, of which kind and trick on each day of every seed, that it comes once a day and
## unseen, shares the elites' rest, is found again in a world read, and that the villager who asks for a crystal tells the truth of it.

const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const NewWorldsTest := preload("res://tests/test_new_worlds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_places()
	_check_places_below()
	_check_maps()
	_check_day()
	_check_rest()
	_check_next_day()
	_check_read_back()
	_check_words()
	await _check_main()
	await _check_reopened()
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
				var off: Vector2 = Arena.spawn_feet(spot.cell) - DungeonGen.arrival_point(a.data)
				check(absf(off.angle_to(TOWARD[NamesKo.COMPASS[spot.way]])) < deg_to_rad(27.0), "%s, day %d: %s of the stairs, as told (%s)" % [name_of, day, NamesKo.COMPASS[spot.way], off])
				check(spot.kind != HereticSim.PRIEST, "%s, day %d: one that fights alone" % [name_of, day])
				kinds["%s %s" % [spot.kind, spot.trick]] = true
			check_eq(kinds.size(), 2 * ((Config.HERETIC_MIX["dungeon"] as Dictionary).size() - 1), "%s: every other kind with both its tricks in four months" % name_of)
			_check_turns(s, size, cells.size(), name_of)


## The second dungeon's: deep, free, and in no room that something else happens in (an ambush, the tomb, the quiet thing of the day), nor the saint's.
func _check_places_below() -> void:
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		var size: Vector2i = by.sizes[Config.MAP_DUNGEON2]
		for s: int in range(1, 13):
			var name_of: String = "below, seed %d, %s" % [s, size]
			var cells: Array[Vector2i] = QuietRooms.marks(s, size, Config.MAP_DUNGEON2)
			var picks: QuietRooms.Picks = QuietRooms.of(s, size, Config.MAP_DUNGEON2)
			var d: WorldData = DungeonGen.build(s, size, Config.MAP_DUNGEON2)[0]
			var steps: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
			var saint: BossRoom.Layout = BossRoom.for_saint(s, size)
			var others: Array[Rect2i] = picks.ambushes + picks.tombs
			for nook: DayFind.Nook in picks.finds:
				others.append(nook.room)
			check(cells.size() >= 2, "%s: two places to go by turns (%d)" % [name_of, cells.size()])
			for c: Vector2i in cells:
				check(Movement.can_stand(d, Arena.spawn_feet(c)) and steps.has(c) and steps[c] >= by.elite_from and not others.any(func(r: Rect2i) -> bool: return r.has_point(c))
					and not saint.room.has_point(c), "%s: %s is deep, free and in no other's room" % [name_of, c])
			var kinds: Dictionary[String, bool] = {}
			for day: int in range(1, 120):
				var spot: DayMark.Spot = DayMark.of(s, size, day, Config.MAP_DUNGEON2)
				var off: Vector2 = Arena.spawn_feet(spot.cell) - DungeonGen.arrival_point(d)
				check(spot.map == Config.MAP_DUNGEON2 and cells.has(spot.cell) and absf(off.angle_to(TOWARD[NamesKo.COMPASS[spot.way]])) < deg_to_rad(27.0), "%s, day %d: %s of the stairs" % [name_of, day, NamesKo.COMPASS[spot.way]])
				kinds["%s %s" % [spot.kind, spot.trick]] = true
			check_eq(kinds.size(), 2 * (Config.HERETIC_MIX["dungeon2"] as Dictionary).size() - 1, "%s: every kind with both its tricks, but for the leader of a pack" % name_of)
			check(not kinds.has("hound true"), "%s: who has no pack leads none" % name_of)


## The dungeons have it by turns, one for each day somebody asks for a crystal, and in each the places go by turns too; the first alone before the second is open.
func _check_maps() -> void:
	for s: int in range(1, 21):
		var p: WorldProgress = WorldProgress.new()
		var last: Dictionary[int, DayMark.Spot] = {}
		var was: int = -1
		for day: int in range(1, 120):
			p.day = day
			p.day_tier = 0
			check_eq(DayMark.map_of(s, p), Config.MAP_DUNGEON, "seed %d, day %d: the second still shut" % [s, day])
			p.day_tier = 1
			if not VillagerTalk.IDS.any(func(id: StringName) -> bool: return VillagerTalk.request(id, s, day, 1) != null and VillagerTalk.request(id, s, day, 1).item == &"crystal_fire"):
				continue
			var map: int = DayMark.map_of(s, p)
			p.altar_tier = 1 + day % 2
			if not check(map != was and DayMark.MAPS.has(map) and DayMark.map_of(s, p) == map, "seed %d, day %d: the other dungeon's turn, whatever the altar does by day" % [s, day]):
				return
			was = map
			var size: Vector2i = DungeonSet.WIDE.sizes[map]
			var spot: DayMark.Spot = DayMark.of(s, size, day, map, DayMark.turn(s, p) / 2)
			if not check(not last.has(map) or QuietRooms.marks(s, size, map).size() < 2 or last[map].cell != spot.cell, "seed %d, day %d: not where the last one was there" % [s, day]):
				return
			last[map] = spot
		check_eq(last.size(), 2, "seed %d: both" % s)


const TOWARD: Dictionary[String, Vector2] = {"동쪽": Vector2(1, 0), "남동쪽": Vector2(1, 1), "남쪽": Vector2(0, 1), "남서쪽": Vector2(-1, 1),
	"서쪽": Vector2(-1, 0), "북서쪽": Vector2(-1, -1), "북쪽": Vector2(0, -1), "북동쪽": Vector2(1, -1)}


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
	a.mark.give(a, DayMark.of(s, a.data.size, 1), _progress(1))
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
		check(not Runner._can_be_called(foe), "seed %d: nobody calls it away from there" % s)
		check(a.mark.to_be_found() and a.mark.progress.marked(WorldProgress.MARK_ELITE), "seed %d: it stood today" % s)
		check(a.alive_heretics() == 0 and a.elite_rest == 0, "seed %d: the rest of the dungeon as it was" % s)
		K.ticks(a, ps, 5 * 60 * Config.NET_TICK_RATE / 10)
		check(a.mark.foe == foe and foe.pos.distance_to(Arena.spawn_feet(spot.cell)) < Config.TILE, "seed %d: it waits" % s)
		a.hit_heretic(foe, 100000)
		K.ticks(a, ps, 1)
		check(a.mark.foe == null and not a.mark.to_be_found() and a.elite_rest >= Config.HERETIC_ELITE_REST_TICKS - 1, "seed %d: fallen, the elites rest" % s)
		a.elite_rest = 0
		K.ticks(a, ps, 3 * Config.NET_TICK_RATE)
		check(a.mark.foe == null and not a.heretics.any(func(h: HereticSim) -> bool: return h.alive()), "seed %d: one a day" % s)
		a.mark.progress.begin_day(2)
		K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
		check(a.mark.foe == null, "seed %d: the dawn, that day's not known yet: not yesterday's again" % s)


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
		a.mark.progress.begin_day(2)
		K.ticks(a, ps, Config.NET_TICK_RATE + 1)
		check(a.mark.foe == old and a.heretics.size() == 1, "the dawn before the next one is known: nothing new yet")
		a.mark.give(a, DayMark.of(1, a.data.size, 2), a.mark.progress)
		K.ticks(a, ps, 1)
		check_eq(a.heretics.has(old), fought, "the day after, %s" % ("he before it: it stays" if fought else "nobody met it: it is gone"))
		check(a.mark.foe != old, "and it is not that day's")
		a.mark.give(a, null, a.mark.progress)
		K.ticks(a, ps, 1)
		check(a.mark.foe == null, "a day without one")


## The file keeps the elite and that it stood, but not its trick (HereticSim.trick) nor which it is: the one whose home is there is taken for the
## day's wherever it was drawn to, and no other comes; nor does one where that one is no more.
func _check_read_back() -> void:
	var g: Array = _begun()
	var a: Arena = g[0]
	var ps: Array[Player] = g[2]
	K.ticks(a, ps, Config.NET_TICK_RATE + 1)
	var foe: HereticSim = a.mark.foe
	var spot: DayMark.Spot = a.mark.spot
	var p: WorldProgress = a.mark.progress
	var kind: StringName = HereticSim.KNIFE if spot.kind != HereticSim.KNIFE else HereticSim.CROSSBOW
	var other: HereticSim = a.spawn_heretic(foe.pos, kind, true)
	foe.trick = not spot.trick
	foe.called = false
	foe.pos = DungeonGen.arrival_point(a.data)
	a.mark = DayMark.new()
	a.mark.give(a, spot, p)
	check(a.mark.foe == foe and foe.trick == spot.trick and foe.called and a.mark.to_be_found(), "a world read: the same one, its trick as it was told")
	K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe == foe and a.heretics.size() == 2, "and no other beside it")
	a.heretics.assign([other])
	a.mark = DayMark.new()
	a.mark.give(a, spot, p)
	a.elite_rest = 0
	K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe == null and a.heretics.size() == 1 and not a.mark.to_be_found(), "it had fallen: none on that day")


func _progress(day: int) -> WorldProgress:
	var p: WorldProgress = WorldProgress.new()
	p.altar_tier = 1
	p.day_tier = 1
	p.day = day
	return p


func _check_words() -> void:
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(7)
	var both: int = 0
	var d: WorldData = SurfaceGen.generate(7, Config.MAP_SIZE, Village.Kind.OAK)
	var early: int = 0
	for day: int in range(1, 20):
		var none: WorldProgress = _progress(day)
		none.altar_tier = 0
		none.day_tier = 0
		early += VillagerTalk.IDS.filter(func(id: StringName) -> bool: return VillagerTalk.request(id, 7, day, 0) != null and VillagerTalk.request(id, 7, day, 0).item == &"crystal_fire").size()
		check(not VillagerTalk.wants_crystal(d, none), "day %d, the altar as it was found: who would ask for one does not live here yet" % day)
	check(early > 0, "setup: some would")
	NewWorldsTest.put(d, Village.raise_edits(d, 1))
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
				check(text.contains("층계에서 " + NamesKo.COMPASS[spot.way]), "day %d, %s: from where" % [day, id])
				visit.mark = null
				check(not visit.asks(id, r).contains("던전") and visit.asks(id, r).contains(NamesKo.ANY_CRYSTAL), "day %d, %s: none to be found, a crystal is asked for" % [day, id])
		check_eq(VillagerTalk.wants_crystal(d, p), not who.is_empty(), "day %d: whether anybody asks for one" % day)
		both += int(who.size() > 1)
		p.served.assign(VillagerTalk.IDS)
		check(not VillagerTalk.wants_crystal(d, p), "day %d: served, nobody does" % day)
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
	for row: Array in [[2, 2, 1, &"crystal_earth"], [2, 1, 2, &"crystal_ice"], [3, 2, 2, &"crystal_fire"], [2, 4, 0, &"crystal_fire"]]:
		var pairs: Inventory = Inventory.new()
		for i: int in 3:
			var n: int = row[i]
			if n > 0:
				pairs.add(Element.CRYSTALS[i], n)
		var gone: StringName = row[3]
		var had: int = pairs.count_of(gone)
		given.served.clear()
		check(VillagerTalk.hand_over(&"smith", wants, pairs, given).is_empty() and pairs.count_of(gone) == had - 1, "%s: an odd one goes first, not one of a pair" % [row])


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_day_mark")]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	var p: WorldProgress = main.world_progress()
	var d: WorldData = main.world.data
	var s: int = d.world_seed
	for day: int in range(1, 20):
		p.day = day
		main._mark_the_day()
		check(main._day_mark == null and main.visit.mark == null, "day %d, the altar as it was found: nobody asks, none stands" % day)
	p.altar_tier = 1
	p.day_tier = 1
	main.raise_village(true)
	while VillagerTalk.wants_crystal(d, p):
		p.day += 1
	main._mark_the_day()
	check(main._day_mark == null and main.visit.mark == null, "nobody asks for one: none")
	while not VillagerTalk.wants_crystal(d, p) or DayMark.map_of(s, p) != Config.MAP_DUNGEON:
		p.day += 1
	main._mark_the_day()
	var spot: DayMark.Spot = main.visit.mark
	if not check(spot != null and spot.day == p.day, "somebody does: it is told of"):
		return
	var under: Arena = main.arenas[Config.MAP_DUNGEON]
	main.arenas.erase(Config.MAP_DUNGEON)
	main.net.role = NetSession.Role.CLIENT
	main._mark_the_day()
	check(main.visit.mark != null and main.visit.mark.cell == spot.cell and main.visit.mark.day == p.day, "a guest, who has no dungeon of his own: told of the same one")
	for id: StringName in VillagerTalk.IDS:
		main.visit._told[id] = p.day
	main._on_told(NetProtocol.Note.DAY_MARK_FELL, Walls.NO_CELL, DayMark.day_byte(p.day), Config.MAP_DUNGEON)
	main._mark_the_day()
	check(main.visit.mark == null and not main.hud._note_texts.has(NamesKo.DAY_MARK_FELL), "until the host says it is no more: not sent there, without a word though he was asked")
	main._day_mark_of = -1  # as in a Main just made: the host's note comes right after its world, before the first look
	main._on_told(NetProtocol.Note.DAY_MARK_FELL, Walls.NO_CELL, DayMark.day_byte(p.day), Config.MAP_DUNGEON)
	main._mark_the_day()
	check(main._day_mark_gone == DayMark.day_byte(p.day) and main._day_mark != null and main.visit.mark == null, "nor who comes after it fell and is told before anything else")
	main.visit._told.clear()
	d.world_seed = s + 1
	main._mark_the_day()
	check(main._day_mark == null or main._day_mark != spot and main._day_mark_gone == -1, "another host's world: worked out anew")
	d.world_seed = s
	main._mark_the_day()
	main._day_mark_gone = -1
	main.net.role = NetSession.Role.HOST
	main.net.options = CliOptions.new()
	main.net.host = SessionHost.new(main.net)
	main.net.host.arenas[Config.MAP_DUNGEON] = under
	under.mark.give(under, spot, p)
	main._mark_the_day()
	check(main.visit.mark == spot, "a host: what stands in his session's dungeon")
	p.mark(WorldProgress.MARK_ELITE)
	main._mark_the_day()
	check(main.visit.mark == null and under.mark.gone(), "and not once it is no more")
	p.marks = 0
	main.net.host = null
	main.net.options = null
	main.net.role = NetSession.Role.OFFLINE
	main._mark_the_day()
	check(main.visit.mark == null, "left alone without the dungeon: nobody is sent there")
	main.arenas[Config.MAP_DUNGEON] = under
	main._day_mark_gone = DayMark.day_byte(p.day)
	main._mark_the_day()
	check(main.visit.mark == null and p.marked(WorldProgress.MARK_ELITE), "alone with it on the day it fell in the session: none stands up again")
	p.marks = 0
	main._day_mark_gone = DayMark.day_byte(p.day - 1)
	main._mark_the_day()
	check(main.visit.mark != null and not p.marked(WorldProgress.MARK_ELITE), "that was yesterday: today's is to come")
	spot = main.visit.mark
	main.travel(Config.MAP_DUNGEON)
	main._physics_process(1.0 / 60.0)
	main._mark_the_day()
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.mark != null and a.mark.spot == spot and main.arenas[Config.MAP_SURFACE].mark == null, "and the first dungeon has it")
	check(DungeonSet.under(main.world.data).sizes[Config.MAP_DUNGEON] == a.data.size and s == a.data.world_seed, "worked out for the dungeon there is")
	a.mark._stand(a, [] as Array[Player])
	for id: StringName in VillagerTalk.IDS:
		main.visit._told[id] = p.day
	a.hit_heretic(a.mark.foe, 100000)
	main._physics_process(1.0 / 60.0)
	main._mark_the_day()
	check(not main.hud._note_texts.has(NamesKo.DAY_MARK_FELL) and a.mark.take_fallen() == Walls.NO_CELL, "alone he needs no word that it fell, and none is left for later")
	main.visit._told.clear()
	check(main.visit.mark == null and a.mark.gone() and main._day_mark == spot, "fallen: nobody is sent there any more")
	main._on_told(NetProtocol.Note.DAY_MARK_FELL, Vector2i(3, 3), DayMark.day_byte(p.day), Config.MAP_DUNGEON)
	check(not main.hud._note_texts.has(NamesKo.DAY_MARK_FELL), "in a session who was told of none hears nothing of it")
	for id: StringName in VillagerTalk.IDS:
		main.visit._told[id] = p.day
	main._on_told(NetProtocol.Note.DAY_MARK_FELL, Vector2i(3, 3), DayMark.day_byte(p.day), Config.MAP_DUNGEON)
	check(main.hud._note_texts.has(NamesKo.DAY_MARK_FELL), "who was does")
	p.served.assign(VillagerTalk.IDS)
	main._mark_the_day()
	check(main._day_mark == spot, "the thing handed over: still that day's")
	_check_below(main, a)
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


## The next one asked for is the second dungeon's: it stands there, none in the first, and the smith says so.
func _check_below(main: Main, first: Arena) -> void:
	var p: WorldProgress = main.world_progress()
	var d: WorldData = main.world.data
	p.begin_day(p.day + 1)
	while not VillagerTalk.wants_crystal(d, p):
		p.begin_day(p.day + 1)
	main._mark_the_day()
	var second: Arena = main.arenas[Config.MAP_DUNGEON2]
	var spot: DayMark.Spot = main.visit.mark
	if not check(spot != null and spot.map == Config.MAP_DUNGEON2 and second.mark.spot == spot and first.mark.spot == null, "the next one is the second dungeon's, and none in the first"):
		return
	check(second.data.size == DungeonSet.under(d).sizes[Config.MAP_DUNGEON2] and QuietRooms.marks(d.world_seed, second.data.size, Config.MAP_DUNGEON2).has(spot.cell), "at a place of its own")
	second.elite_rest = 0
	second.mark._stand_if_due(second, [] as Array[Player])
	first.mark._stand_if_due(first, [] as Array[Player])
	if not check(second.mark.foe != null and second.mark.foe.elite and first.mark.foe == null, "it stands there"):
		return
	var told: String = NamesKo.villager_ask(&"smith", &"crystal_fire", 1, 18, spot)
	check(told.contains("타락한 던전") and told.contains(NamesKo.trick(second.mark.foe)), "the smith says where and which: %s" % told)
	second.hit_heretic(second.mark.foe, 100000)
	second.mark.step(second, [] as Array[Player])
	main._mark_the_day()
	check(main.visit.mark == null and second.mark.gone(), "fallen: nobody is sent there any more")


func _open(dir: String, more: Array[String] = []) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=marked", "--character=hero"] + more))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
		main.step_folk()  # its villagers, and what they say
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


## The world's file and back: the one that stood, drawn far off, is known again; the one that fell does not stand up again on its day.
func _check_reopened() -> void:
	Village.new_kind = Village.Kind.OAK
	var dir: String = OS.get_temp_dir().path_join("evensong_test_day_mark_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	await _reopen_in(dir)
	SaveWorldTest._remove_dir(dir)


func _reopen_in(dir: String) -> void:
	var main: Main = await _open(dir, ["--class=paladin"])
	if not check(main.world_progress() != null, "setup: a new world, saved in its own folder"):
		_quit(main)
		return
	var p: WorldProgress = main.world_progress()
	p.altar_tier = 1
	p.day_tier = 1
	main.raise_village(true)
	while not VillagerTalk.wants_crystal(main.world.data, p) or DayMark.map_of(main.world.data.world_seed, p) != Config.MAP_DUNGEON:
		p.day += 1
	main._mark_the_day()
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	a.mark._stand(a, [] as Array[Player])
	if not check(a.mark.foe != null, "setup: it stands"):
		_quit(main)
		return
	var id: int = a.mark.foe.id
	var day: int = p.day
	var trick: bool = a.mark.spot.trick
	var far: Vector2 = DungeonGen.arrival_point(a.data)
	check(far.distance_to(a.mark.foe.home) > Config.DAY_MARK_APART_TILES * Config.TILE, "setup: far from its place")
	a.mark.foe.pos = far
	_quit(main)
	main = await _open(dir)
	a = main.arenas[Config.MAP_DUNGEON]
	check(main.loaded != null and main.world_progress().day == day and a.mark.foe == null, "opened again on that day")
	main._mark_the_day()
	check(a.mark.foe != null and a.mark.foe.id == id and a.mark.foe.trick == trick and main.visit.mark != null, "drawn far off and saved there: the same one")
	a.elite_rest = 0
	a.mark._stand_if_due(a, [] as Array[Player])
	check_eq(a.heretics.filter(func(h: HereticSim) -> bool: return h.elite and h.alive()).size(), 1, "and no second")
	if a.mark.foe != null:
		a.hit_heretic(a.mark.foe, 100000)
		a.mark.step(a, [] as Array[Player])
	a.heretics.clear()
	_quit(main)
	main = await _open(dir)
	a = main.arenas[Config.MAP_DUNGEON]
	main._mark_the_day()
	a.elite_rest = 0
	a.mark._stand_if_due(a, [] as Array[Player])
	check(main.world_progress().day == day and a.mark.foe == null and a.heretics.is_empty() and main.visit.mark == null, "fallen, saved and opened again: none on that day")
	main.world_progress().begin_day(day + 1)
	while not VillagerTalk.wants_crystal(main.world.data, main.world_progress()) or DayMark.map_of(main.world.data.world_seed, main.world_progress()) != Config.MAP_DUNGEON:
		main.world_progress().begin_day(main.world_progress().day + 1)
	main._mark_the_day()
	a.mark._stand_if_due(a, [] as Array[Player])
	check(a.mark.foe != null and main.visit.mark != null, "the next day somebody asks: the next one")
	_quit(main)
