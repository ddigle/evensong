extends "res://tests/base_test.gd"
## The orders an ambush comes in (docs/design/foes.md "날마다 다른 매복", Config.AMBUSH_OTHERS): which one a day has, that the first a world beats is always Config.AMBUSH's,
## where that is kept, what is said as one is sprung, and that each of them begins and ends as the day's vow counts it (DayFights).

const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const MAPS: Array[int] = [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_rows()
	_check_days()
	_check_odd_numbers()
	_check_kept()
	_check_words()
	for map: int in MAPS:
		for turn: int in Ambush.orders(map):
			_check_fought(map, turn)
	_check_first()
	_check_not_beaten()
	_check_purified()
	await _check_main()
	for n: Node in _nodes:
		n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


func _arena(map: int, p: WorldProgress = null) -> Arena:
	var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[map], map)[0]
	d.progress = p
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.ambush = Ambush.new()
	a.ambush.setup(QuietRooms.ambushes(d.world_seed, d.size, map), QuietRooms.middles(d.world_seed, d.size, map))
	return a


func _day(d: int, first: int = 0, map: int = Config.MAP_DUNGEON) -> WorldProgress:
	var p: WorldProgress = WorldProgress.new()
	p.day = d
	if first != 0:
		p.tales[Ambush.KEYS[map]] = first
	return p


func _gap(map: int, turn: int) -> int:
	return Ambush._other(map, turn).get("gap", Config.AMBUSH_GAPS.get(map, Config.AMBUSH_GAP_TICKS))


func _together(map: int, turn: int) -> int:
	return Ambush._other(map, turn).get("together", Config.AMBUSH_TOGETHER.get(map, 1))


func _check_rows() -> void:
	for map: int in MAPS:
		var lives: Dictionary = Config.HERETIC_MIX[Config.MAP_NAMES[map]]
		var firsts: Dictionary[StringName, bool] = {}
		check_eq(Ambush.orders(map), 3, "map %d: three orders" % map)
		check(Ambush.wave(map, 100) == Ambush.wave(map, 100, 0) and Array(Ambush.wave(map, 100)) == Config.AMBUSH[map], "map %d: the first is AMBUSH's" % map)
		for turn: int in Ambush.orders(map):
			for people: int in [100, 175]:
				var kinds: Array[StringName] = Ambush.wave(map, people, turn)
				check(kinds.all(func(k: StringName) -> bool: return lives.has(k)), "map %d, order %d: only who lives there (%s)" % [map, turn, kinds])
				check(kinds[-1] != HereticSim.HOUND and kinds[-1] != HereticSim.PRIEST, "map %d, order %d: neither a hound nor a priest for its elite" % [map, turn])
			var ones: Array[StringName] = Ambush.wave(map, 100, turn).slice(0, _together(map, turn))
			firsts[ones[0]] = true
			check(turn == 0 or map == Config.MAP_DUNGEON or ones.all(func(k: StringName) -> bool: return k == ones[0]), "map %d, order %d: one kind alone comes first (%s)" % [map, turn, ones])
			check(_gap(map, turn) >= _gap(map, 0), "map %d, order %d: never sooner after each other" % [map, turn])
		check_eq(firsts.size(), Ambush.orders(map), "map %d: another kind first in each" % map)


## Which order a day has: the first till one was beaten and all that day, then every other in its turn and none on two days running.
func _check_days() -> void:
	check_eq(Ambush.order_on(null, 7, Config.MAP_DUNGEON), 0, "a world without progress")
	check_eq(Ambush.order_on(_day(9), 7, Config.MAP_SURFACE), 0, "a map without an ambush")
	for map: int in MAPS:
		var ways: Dictionary[int, bool] = {}
		for world_seed: int in range(1, 41):
			for won_on: int in [1, 2, 3, 40, WorldProgress.DAY_MAX - 9]:
				var p: WorldProgress = _day(maxi(won_on - 1, 1))
				var ok: bool = Ambush.order_on(p, world_seed, map) == 0
				p.day = won_on
				ok = ok and Ambush.order_on(p, world_seed, map) == 0
				Ambush.learnt(p, map)
				var had: Array[int] = [Ambush.order_on(p, world_seed, map)]
				for i: int in 8:
					p.day += 1
					had.append(Ambush.order_on(p, world_seed, map))
				ways[had[1]] = true
				ok = ok and had[0] == 0
				for i: int in had.size() - 1:
					ok = ok and had[i] != had[i + 1] and had[i + 1] < Ambush.orders(map)
				for i: int in had.size() - 2:
					ok = ok and had[i] != had[i + 2]
				check(ok, "map %d, seed %d, beaten on day %d: all three by turns (%s)" % [map, world_seed, won_on, had])
		check_eq(ways.size(), 2, "map %d: some worlds go one way round, some the other" % map)
	var p: WorldProgress = _day(5)
	Ambush.learnt(p, Config.MAP_DUNGEON)
	check(p.tale(Ambush.KEYS[Config.MAP_DUNGEON]) > 0 and p.tale(Ambush.KEYS[Config.MAP_DUNGEON2]) == 0, "each dungeon's is its own")
	var kept: Dictionary[StringName, int] = p.tales.duplicate()
	p.day = 6
	Ambush.learnt(p, Config.MAP_DUNGEON)
	check_eq(p.tales, kept, "the first one beaten alone counts")
	Ambush.learnt(null, Config.MAP_DUNGEON)
	Ambush.learnt(p, Config.MAP_SURFACE)
	check_eq(p.tales, kept, "nothing kept for a map without an ambush")


## A number that is none of this game's: the first order, as if nobody had beaten one yet, and the next one beaten puts it right.
func _check_odd_numbers() -> void:
	for odd: int in [-1, 4, 200, 255, 1 << 40]:
		var p: WorldProgress = _day(17, odd)
		check_eq(Ambush.order_on(p, 7, Config.MAP_DUNGEON), 0, "%d: the first order" % odd)
		Ambush.learnt(p, Config.MAP_DUNGEON)
		p.day += 1
		check(Ambush.order_on(p, 7, Config.MAP_DUNGEON) > 0, "%d: put right as the next is beaten" % odd)


## In the world file among the villagers' favours, by names no villager has: read back whatever the number, beside names nobody knows, and never sent.
func _check_kept() -> void:
	for map: int in Ambush.KEYS:
		check(String(Ambush.KEYS[map]).contains(":") and not VillagerTalk.IDS.has(Ambush.KEYS[map]) and not String(LampHelp.KEY + LostHare.KEY).contains(":"), "%s: no villager's name" % Ambush.KEYS[map])
	check(Ambush.KEYS.values().size() == MAPS.size() and Ambush.KEYS[MAPS[0]] != Ambush.KEYS[MAPS[1]], "a name for each dungeon")
	for number: int in [2, 255]:
		var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.fresh(9)
		var p: WorldProgress = rig.maps[Config.MAP_SURFACE].progress
		p.day = 12
		p.tales[&"smith"] = 1
		p.tales[&"ambush:9"] = 7  # a build that knows more
		p.tales[Ambush.KEYS[Config.MAP_DUNGEON]] = number
		p.tales[Ambush.KEYS[Config.MAP_DUNGEON2]] = 3
		var bytes: PackedByteArray = rig.capture()
		var s: WorldSave.Saved = WorldSave.read(bytes)
		if not check(s.ok() and s.fitted.is_empty(), "%d: the world opens, nothing fitted: %s %s" % [number, s.error, " ".join(s.fitted)]):
			continue
		var q: WorldProgress = s.maps[Config.MAP_SURFACE].progress
		check_eq(q.tales, p.tales, "%d: all four numbers come back" % number)
		check(SaveWorldTest.differing(bytes, SaveWorldTest.Rig.loaded(s).capture()).is_empty(), "%d: saved again the same" % number)
		check_eq(Ambush.order_on(q, 9, Config.MAP_DUNGEON), Ambush.order_on(p, 9, Config.MAP_DUNGEON), "%d: and the day has the same order" % number)
		check_eq(NetProtocol.tale_list(q), PackedByteArray([0, 0, 1]), "%d: guests are told of the villagers' alone" % number)


func _check_words() -> void:
	for map: int in MAPS:
		var said: Dictionary[String, bool] = {}
		for turn: int in Ambush.orders(map):
			said[NamesKo.told(NetProtocol.Note.AMBUSHED, turn, map)] = true
		check(said.size() == Ambush.orders(map) and said.has(NamesKo.AMBUSHED), "map %d: its own words for each (%s)" % [map, said.keys()])
		check_eq(NamesKo.told(NetProtocol.Note.AMBUSHED, 0, map), NamesKo.AMBUSHED, "map %d: the first's as ever" % map)
		for n: int in [Ambush.orders(map), 99, 255]:
			check_eq(NamesKo.told(NetProtocol.Note.AMBUSHED, n, map), NamesKo.AMBUSHED, "map %d: %d is no order this build knows" % [map, n])


## One of each, to its end: all of them come when they are due and find him, one elite, and it is on from the word that it was sprung to the word that it is over, which come once each:
## off the arena as alone and off the words as in a session.
func _check_fought(map: int, turn: int) -> void:
	var where: String = "map %d, order %d" % [map, turn]
	var a: Arena = _arena(map)
	var room: Rect2i = a.ambush.places[0].floor
	var p: Player = _player(a.data, Arena.spawn_feet(a.ambush.places[0].middle))
	var ps: Array[Player] = [p]
	var words: Array[Array] = []
	var heard: DayFights = DayFights.new()
	var hears: Callable = func(note: int, cell: Vector2i, n: int) -> void:
		words.append([note, n])
		heard.hear(note, cell, map, p.sim_position, a, 0)
	a.told.connect(hears)
	a.ambush.always = turn
	var kinds: Array[StringName] = Ambush.wave(map, 100, turn)
	var came: Array[HereticSim] = []
	var at: Array[int] = []
	var due: Array[int] = []
	for i: int in kinds.size():
		due.append(1 + Config.AMBUSH_WARN_TICKS + i / _together(map, turn) * _gap(map, turn))
	var found: Dictionary[int, bool] = {}
	var agree: bool = true
	var ends: int = 0
	for t: int in range(1, 90 * 60):
		p.vitals.hp = Config.PLAYER_HP_MAX
		a.spawn_timer = 0
		K.ticks(a, ps, 1)
		for h: HereticSim in a.ambush.came:
			if not came.has(h):
				came.append(h)
				at.append(t)
			if h.has_target:
				found[h.id] = true
		var alone: DayFights = DayFights.of(a)
		agree = agree and alone.sprung == 1 and alone.on == (alone.beaten == 0)
		if map == Config.MAP_DUNGEON2:
			agree = agree and heard.sprung == alone.sprung and heard.on == alone.on and heard.beaten == alone.beaten and heard.shut == alone.shut and not alone.shut
		if alone.beaten > 0:
			ends = t
			break
		if found.size() == kinds.size():  # one falls every second tick, the last ones to come first
			if t % 2 == 0:
				for i: int in range(came.size() - 1, -1, -1):
					if came[i].alive():
						a.hit_heretic(came[i], 9999, p.get_instance_id())
						break
	check_eq(at, due, "%s: when they come" % where)
	check(came.map(func(h: HereticSim) -> StringName: return h.kind) == Array(kinds) and found.size() == kinds.size(), "%s: all of them come and find him (%s of %s, %d did)" % [where,
		came.map(func(h: HereticSim) -> StringName: return h.kind), kinds, found.size()])
	check(came.all(func(h: HereticSim) -> bool: return h.elite == (h == came[-1] and a.deep_cells().has(a.ambush.places[0].middle))), "%s: the last alone an elite" % where)
	check(agree and ends > 0 and came.all(func(h: HereticSim) -> bool: return not h.alive()), "%s: on till the last of them falls, told and seen alike" % where)
	K.ticks(a, ps, 5)
	check_eq(words, [[NetProtocol.Note.AMBUSHED, turn], [NetProtocol.Note.AMBUSH_BEATEN, 0]] + ([[NetProtocol.Note.AMBUSH_MORE, Ambush.told_of(Ambush.Ring.OPEN, 0)]] if Config.AMBUSH_MORE.has(map) else []),
		"%s: said once each, the first with its order, and the ring it leaves" % where)
	a.told.disconnect(hears)  # or each would hold the other for good


## In a world of its own the first is Config.AMBUSH's, beaten or not, and the day after it was beaten another; one whose rest gave up at a wall taught nobody.
func _check_first() -> void:
	for map: int in MAPS:
		var p: WorldProgress = _day(4)
		var a: Arena = _arena(map, p)
		var ps: Array[Player] = [_player(a.data, Arena.spawn_feet(a.ambush.places[0].floor.get_center()))]
		for d: int in [4, 5]:
			p.day = d
			K.ticks(a, ps, 1)
			check(a.ambush.sprung == d - 3 and a.ambush.order == 0 and p.tales.is_empty(), "map %d, day %d: the first order, none beaten yet" % [map, d])
			if d == 5:
				break
			a.ambush.emptied()  # he ran
			a.ambush.places[0].rest = 0
		a.ambush.waiting.clear()
		K.ticks(a, ps, 1)
		check(a.ambush.beaten == 1 and p.tales.keys() == [Ambush.KEYS[map]], "map %d: beaten, and kept (%s)" % [map, p.tales])
		a.ambush.places[0].rest = 0
		K.ticks(a, ps, 1)
		check(a.ambush.sprung == 3 and a.ambush.order == 0, "map %d: the same again that day" % map)
		a.ambush.emptied()
		a.ambush.places[0].rest = 0
		p.day = 6
		K.ticks(a, ps, 1)
		check(a.ambush.sprung == 4 and a.ambush.order == Ambush.order_on(p, a.data.world_seed, map) and a.ambush.order > 0 and a.ambush.waiting == Ambush.wave(map, 100, a.ambush.order),
			"map %d: another the next day (%d)" % [map, a.ambush.order])


func _check_not_beaten() -> void:
	var p: WorldProgress = _day(4)
	var a: Arena = _arena(Config.MAP_DUNGEON, p)
	var ps: Array[Player] = [_player(a.data, Arena.spawn_feet(a.ambush.places[0].floor.get_center()))]
	K.ticks(a, ps, 1)
	a.ambush.waiting.clear()
	a.ambush.shut_out = Config.AMBUSH_SHUT_OUT
	K.ticks(a, ps, 1)
	check(a.ambush.beaten == 1 and p.tales.is_empty(), "who shut them out has not learnt how they come (%s)" % [p.tales])


## No corrupted ground left in the room: an order that begins with the roots has nothing to begin with, so it is the first one.
func _check_purified() -> void:
	for turn: int in Ambush.orders(Config.MAP_DUNGEON2):
		var a: Arena = _arena(Config.MAP_DUNGEON2)
		var room: Rect2i = a.ambush.places[0].floor
		for i: int in room.get_area():
			a.data.set_value(WorldData.Layer.CORRUPTION, room.position + Vector2i(i % room.size.x, i / room.size.x), 0)
		a.ambush.always = turn
		var ps: Array[Player] = [_player(a.data, Arena.spawn_feet(room.get_center()))]
		K.ticks(a, ps, 1)
		var roots_first: bool = Ambush.wave(Config.MAP_DUNGEON2, 100, turn)[0] == HereticSim.ROOT
		check(a.ambush.sprung == 1 and a.ambush.order == (0 if roots_first else turn), "purified, order %d: comes as %d" % [turn, a.ambush.order])
		a.ambush.waiting = [HereticSim.ROOT, HereticSim.ROOT]
		a.ambush._one(a, ps, room, Aim.feet_cell(DungeonGen.arrival_point(a.data)))
		a.ambush._one(a, ps, room, Aim.feet_cell(DungeonGen.arrival_point(a.data)))
		check_eq(a.ambush.came.map(func(h: HereticSim) -> StringName: return h.kind), [HereticSim.HOUND, HereticSim.BLOATED], "a root without ground: a hound, and for the elite a body")


## The solo game: --test-room=ambush2:2 shows one of the others, in its own words; and what its world has beaten is the progress every map shares.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_ambush_days")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	var asked: CliOptions = CliOptions.parse(PackedStringArray(["--test-room=ambush2:2"]))
	check(asked.errors.is_empty() and not CliOptions.parse(PackedStringArray(["--test-room=ambush:7"])).errors.is_empty(), "the rooms there are to ask for")
	main.put_test_room(asked)
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	check(main.current_map == Config.MAP_DUNGEON2 and a.ambush.sprung == 1 and a.ambush.order == 2, "sprung, in the order asked for")
	check(main.hud._note_texts.has(NamesKo.AMBUSHED_BY[Config.MAP_DUNGEON2][1]) and not main.hud._note_texts.has(NamesKo.AMBUSHED), "in its own words (%s)" % [main.hud._note_texts])
	a.ambush.waiting.clear()
	main._physics_process(1.0 / 60.0)
	check(a.ambush.beaten == 1 and main.world_progress().tale(Ambush.KEYS[Config.MAP_DUNGEON2]) > 0, "beaten: the world knows")
	main.get_parent().remove_child(main)
	main.free()
