extends "res://tests/base_test.gd"
## Who carries the load of the day through the first dungeon (docs/design/foes.md, 발굴 "달아나는 자"; Hauler, Config.HAULER_*): his ways, when he is there, that
## he runs from whoever he sees, digs himself in at the end and is gone; what has him turn; what he leaves; once a day; and that no file keeps him.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

const START: Vector2i = Vector2i(20, 12)
const END: Vector2i = Vector2i(60, 12)
## Worlds of the wide dungeon whose every way leads past the ambush; the first one's second way neither begins nor ends in its room.
const PAST_AMBUSH: Array[int] = [28, 31, 35, 50, 55, 58, 60, 70, 77, 83]

var _a: Arena
var _ps: Array[Player] = []
var _h: Hauler
## What its arena said since the last look (Arena.told).
var _heard: Array[int] = []


func run() -> Array[String]:
	_check_as_made()
	_check_ways()
	_check_past_ambush()
	_check_comes()
	_check_runs_and_digs()
	_check_waits()
	_check_caught()
	_check_stopped()
	_check_come_upon()
	_check_round_him()
	_check_waited_for()
	_check_shut_in()
	_check_left()
	_check_emptied()
	_check_not_kept()
	await _check_main()
	return failures


## He stands at START with his load, a player `at`.
func _out(at: Vector2i, size: Vector2i = Vector2i(80, 24)) -> void:
	_a = K.kind_arena(C.open_world(size))
	_a.spawning = true
	_a.hauler = Hauler.new()
	_h = _a.hauler
	_h.progress = WorldProgress.new()
	_h.way = Hauler.Way.new()
	_h.way.start = START
	_h.way.end = END
	_heard.clear()
	_a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: _heard.append(note))
	var p: Player = Player.new()
	p.setup(_a.data, "paladin", C.feet(at))
	add_node(p)
	_ps = [p]
	_h._set_down(_a)


func _go(n: int) -> void:
	for i: int in n:
		_a.spawn_timer = 0  # nobody new comes up
		K.ticks(_a, _ps, 1)
		_ps[0].vitals.hp = Config.PLAYER_HP_MAX


## Until he does `what` (or not, in a minute).
func _until(what: Hauler.Does) -> bool:
	for i: int in 60 * 60:
		if _h.him == null or _h.does == what:
			break
		_go(1)
	return _h.him != null and _h.does == what


## A dungeon as generated is made once for all who look at its rooms, and none of them changes it.
func _check_as_made() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var size: Vector2i = DungeonSet.WIDE.sizes[map]
		var shared: WorldData = DungeonGen.as_made(4, size, map)[0]
		QuietRooms._known.clear()
		LostHare._rooms.clear()
		Hauler._known.clear()
		QuietRooms.of(4, size, map)
		if map == Config.MAP_DUNGEON:
			BossRoom.for_seed(4, size)
			Hauler.ways(4, size)
		else:
			BossRoom.for_saint(4, size)
		var again: WorldData = DungeonGen.as_made(4, size, map)[0]
		var fresh: WorldData = DungeonGen.build(4, size, map)[0]
		check(again == shared and again != fresh, "map %d: made once" % map)
		check_eq(again.content_hash(), fresh.content_hash(), "map %d: as it was made" % map)
	DungeonGen.as_made(5, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)
	check_eq(DungeonGen._made.size(), 1, "one world at a time")


func _check_ways() -> void:
	for size: Vector2i in [DungeonSet.OLD.sizes[Config.MAP_DUNGEON], DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]] as Array[Vector2i]:
		var some: int = 0
		for s: int in range(1, 9):
			var ways: Array[Hauler.Way] = Hauler.ways(s, size)
			some += int(not ways.is_empty())
			check(ways.size() <= Config.HAULER_WAYS, "seed %d: %d ways" % [s, ways.size()])
			var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON)
			var d: WorldData = built[0]
			var gen: DungeonGen.Layout = built[1]
			var picks: QuietRooms.Picks = QuietRooms.of(s, size, Config.MAP_DUNGEON)
			var a: Arena = K.kind_arena(d)
			var past: bool = Hauler._ways_round(d, gen, BossRoom.choose(d, gen, s).room, picks, picks.ambushes).is_empty()  # none but past the ambush
			for w: Hauler.Way in ways:
				check(w.tiles >= Config.HAULER_WAY_LEAST and w.tiles <= Config.HAULER_WAY_TILES, "seed %d: a way of %d tiles" % [s, w.tiles])
				for c: Vector2i in [w.start, w.end] as Array[Vector2i]:
					check(Movement.can_stand(d, C.feet(c)), "seed %d: he can stand at %s" % [s, c])
					check(not picks.chapel.has_point(c) and (past or not picks.ambushes.any(func(r: Rect2i) -> bool: return r.has_point(c))), "seed %d: %s in no room something else happens in" % [s, c])
				check(not Combat.line_clear(d, Combat.body_point(C.feet(picks.arrival)), Combat.body_point(C.feet(w.start))), "seed %d: not seen from the arrival" % s)
				var there: PackedVector2Array = Movement.way_to(d, C.feet(w.start), func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == w.end, 20000)
				check(not there.is_empty() and there.size() <= w.tiles + 2, "seed %d: his way is as long as it is said (%d, %d)" % [s, there.size(), w.tiles])
			if ways.size() > 1:
				check(Hauler.of_day(s, size, 4) != Hauler.of_day(s, size, 5), "seed %d: another way the next day" % s)
			a.data = null
		check(some >= 6, "%s: %d of 8 seeds have a way" % [size, some])


## A world with no way but past its ambush: he goes through that room and nothing comes; it comes at who runs after him, and he runs on.
func _check_past_ambush() -> void:
	var size: Vector2i = DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]
	var none: int = 0
	for s: int in PAST_AMBUSH:
		none += int(Hauler.ways(s, size).is_empty())
	check_eq(none, 0, "worlds that had none without it")
	for followed: bool in [false, true]:
		var a: Arena = Arena.new()
		var d: WorldData = DungeonGen.build(PAST_AMBUSH[0], size, Config.MAP_DUNGEON)[0]
		a.setup(d, PAST_AMBUSH[0])
		WorldRules.setup_arena(a, K.pinned("day"), null, CliOptions.parse(PackedStringArray()))
		var day: WorldProgress = WorldProgress.new()
		day.day = 1
		a.hauler.stand_for_test(a, day)
		var him: HereticSim = a.hauler.him
		var room: Rect2i = a.ambush.places[0].floor
		if not check(not room.has_point(a.hauler.way.start) and not room.has_point(a.hauler.way.end), "setup: only past it"):
			return
		var p: Player = Player.new()
		p.setup(a.data, "paladin", DungeonGen.arrival_point(a.data))
		add_node(p)
		a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: _heard.append(note))
		_heard.clear()
		him.hp -= 1  # somebody hit him from afar
		var inside: int = 0
		var after: int = 0
		for i: int in 60 * 60:
			if a.hauler.him == null:
				break
			a.spawn_timer = 1
			a.step([p] as Array[Player])
			p.vitals.hp = Config.PLAYER_HP_MAX
			if a.hauler.him != null and room.has_point(Aim.feet_cell(him.pos)):
				inside += 1
				if followed and him.pos.y < C.feet(room.get_center()).y - 3.0 * Config.TILE:
					p.teleport(C.feet(room.get_center()))  # past him already
			if a.hauler.him != null and a.ambush.sprung > 0:
				after += int(a.hauler.does == Hauler.Does.RUNS)
		check(inside > 60 and (after > 10 or not followed), "he runs through the ambush's room, and on as it comes (%d, %d ticks)" % [inside, after])
		check_eq(a.ambush.sprung, int(followed), "it waits for a player")
		check_eq(_heard.count(NetProtocol.Note.HAULER_GONE), 1, "he gets away, whoever fights there")
		check_eq(a.stat("haulers_turned"), 0, "and never turned")
		a.data = null


func _check_comes() -> void:
	var size: Vector2i = DungeonSet.WIDE.sizes[Config.MAP_DUNGEON]
	var d: WorldData = DungeonGen.build(3, size, Config.MAP_DUNGEON)[0]
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.hauler = Hauler.new()
	var p: Player = Player.new()
	p.setup(d, "paladin", C.feet(QuietRooms.of(3, size, Config.MAP_DUNGEON).arrival))
	add_node(p)
	var ps: Array[Player] = [p]
	K.ticks(a, ps, 90)
	check(a.hauler.him == null, "with no day given him he does not come")
	var day: WorldProgress = WorldProgress.new()
	day.mark(WorldProgress.MARK_LADEN)
	a.hauler.give(day)
	K.ticks(a, ps, 90)
	check(a.hauler.him == null, "nor once he has been there today")
	day.marks = 0
	var before: int = a.alive_heretics()
	var w: Hauler.Way = Hauler.of_day(3, size, day.day)
	p.sim_position = C.feet(w.start)
	K.ticks(a, ps, 90)
	check(a.hauler.him == null, "nor before somebody's eyes")
	p.sim_position = C.feet(QuietRooms.of(3, size, Config.MAP_DUNGEON).arrival)
	K.ticks(a, ps, 61)
	var him: HereticSim = a.hauler.him
	check(him != null and him.laden and him.pos.distance_to(C.feet(w.start)) < 2.0, "today's stands where his way begins")
	check(a.heretics.any(func(h: HereticSim) -> bool: return h != him and h.pos.distance_to(C.feet(w.middle)) <= Config.HAULER_WAY_TILES * Config.TILE / 3.0), "somebody else is on his way")
	check(a.alive_heretics() - before <= 1, "he takes nobody's place in the dungeon")
	check(day.marks == 0, "his day is not over")


func _check_runs_and_digs() -> void:
	_out(START + Vector2i(-12, 0))
	_go(60)
	check(_h.does == Hauler.Does.WAITS and _heard.is_empty(), "farther off than he sees he stands there")
	_ps[0].sim_position = C.feet(START + Vector2i(-8, 0))
	_go(1)
	check(_h.does == Hauler.Does.STARTS and _heard.size() == 1 and _heard[0] == NetProtocol.Note.HAULER_RUNS, "he sees somebody: said")
	var from: Vector2 = _h.him.pos
	_go(Config.HAULER_STARTS_TICKS - 2)
	check(_h.him.pos == from, "first he shoulders his load")
	check(_until(Hauler.Does.RUNS), "then he runs")
	from = _h.him.pos
	_go(60)
	check_between(_h.him.pos.distance_to(from), Config.HAULER_SPEED - 4.0, Config.HAULER_SPEED + 1.0, "so far in a second")
	check(Config.HAULER_SPEED > Config.WALK_SPEED, "faster than anybody walks")
	check(not _h.him.has_target, "and minds nobody")
	check(_until(Hauler.Does.DIGS) and _h.him.pos.distance_to(C.feet(END)) <= 2.0 * Config.TILE, "at the end of his way he digs")
	var id: int = _h.him.id
	_a.bursts.clear()
	_ps[0].sim_position = _h.him.pos - Vector2(Config.HAULER_FOUND_PX + 8.0, 0)
	var dust: Dictionary[int, bool] = {}
	for i: int in Config.HAULER_DIGS_TICKS - 2:
		_go(1)
		for b: Arena.Burst in _a.bursts:
			dust[b.id] = b.kind == Arena.BurstKind.ROOT_DUG
	check(_h.him != null and dust.size() >= 2 and not dust.values().has(false), "dust flies (%d), whoever looks on" % dust.size())
	_go(4)
	check(_h.him == null and not _a.heretics.any(func(h: HereticSim) -> bool: return h.id == id), "then he is gone")
	check_eq(_heard, [NetProtocol.Note.HAULER_RUNS, NetProtocol.Note.HAULER_GONE] as Array[int], "said")
	check(_h.progress.marked(WorldProgress.MARK_LADEN) and _a.take_drops_due().is_empty(), "his day is over, and he left nothing")


func _check_waits() -> void:
	_out(START + Vector2i(-6, 0))
	for y: int in _a.data.size.y:
		C.wall(_a.data, Vector2i(START.x - 3, y))
	_go(60)
	check(_h.does == Hauler.Does.WAITS, "through a wall he sees nobody")
	_out(START + Vector2i(-12, 0))
	_go(5)
	_a.hit_heretic(_h.him, 1, _ps[0].get_instance_id())
	_go(2)
	check(_h.does == Hauler.Does.STARTS, "shot from afar he is off too")


func _check_caught() -> void:
	_out(START + Vector2i(-8, 0))
	_until(Hauler.Does.RUNS)
	_go(30)
	var ents: Node2D = Node2D.new()
	add_node(ents)
	var view: CombatView = CombatView.new()
	add_node(view)
	view.setup(_a, ents)
	view.sync(_ps)
	var shown: Heretic = view.heretics[_h.him.id]
	check_eq(shown.marks.shown, [EffectMarks.Kind.TAUNT] as Array[int], "a mark over him as he runs")
	_a.hit_heretic(_h.him, 9999, _ps[0].get_instance_id())
	view.sync(_ps)
	check_eq(shown.marks.shown, [] as Array[int], "none over him once he is down")
	view.clear()
	var fell: Array[EditLog.WorldEdit] = _a.take_drops_due()
	_go(2)
	check(_h.him == null and _h.progress.marked(WorldProgress.MARK_LADEN), "killed on the way: his day is over")
	check_eq(_heard, [NetProtocol.Note.HAULER_RUNS, NetProtocol.Note.HAULER_CAUGHT] as Array[int], "said")
	var lies: Dictionary[StringName, int] = {}
	for e: EditLog.WorldEdit in fell:
		lies[e.drop.item] = lies.get(e.drop.item, 0) + e.drop.count
	check_eq(lies, {&"ore_iron": 3} as Dictionary[StringName, int], "he leaves three iron ores and nothing else")


func _check_stopped() -> void:
	_out(START + Vector2i(-8, 0))
	_until(Hauler.Does.RUNS)
	_go(30)
	_ps[0].sim_position = _h.him.pos + Vector2(-Config.HAULER_STOPPED_PX + 6.0, 0)
	_go(1)
	check(_h.does == Hauler.Does.RUNS, "who is behind him does not stop him")
	_ps[0].sim_position = _h.him.pos + Vector2(Config.HAULER_STOPPED_PX - 4.0, 0)
	_go(1)
	check(_h.does == Hauler.Does.FIGHTS, "who is before him does")
	_go(5)
	check(_h.him.has_target and not _h.him.flees and _h.him.pace == 1.0, "and he fights like any knife")
	_out(START + Vector2i(-8, 0))
	_until(Hauler.Does.RUNS)
	_h.him.taunt_by = _ps[0].get_instance_id()
	_h.him.taunt_ticks = 120
	_go(2)
	check(_h.does == Hauler.Does.FIGHTS, "taunted he turns")


func _check_come_upon() -> void:
	_out(START + Vector2i(-8, 0))
	_until(Hauler.Does.DIGS)
	_go(10)
	_ps[0].sim_position = _h.him.pos - Vector2(Config.HAULER_FOUND_PX - 4.0, 0)
	_go(1)
	check(_h.does == Hauler.Does.FIGHTS, "come upon while he digs he turns")
	_a.hit_heretic(_h.him, 9999, _ps[0].get_instance_id())
	_go(1)
	check(_heard[-1] == NetProtocol.Note.HAULER_CAUGHT, "and can be caught there")


## Somebody between him and his room: he goes round them.
func _check_round_him() -> void:
	_out(START + Vector2i(8, 0))
	var at: Vector2 = _ps[0].sim_position
	_until(Hauler.Does.RUNS)
	var near: float = INF
	while _h.him != null and _h.does == Hauler.Does.RUNS:
		_go(1)
		near = minf(near, _h.him.pos.distance_to(at))
	check(_h.does == Hauler.Does.DIGS and near >= Config.HAULER_ROUND_PX - 2.0, "round who stands in the way (%.0f px)" % near)


## A friend waits behind the one door on his way, out of his sight: he does not know, runs, and turns as he meets him.
func _check_waited_for() -> void:
	_out(START + Vector2i(-8, 0))
	for y: int in _a.data.size.y:
		if y != 3 and y != 4:
			C.wall(_a.data, Vector2i(30, y))
	var friend: Player = Player.new()
	friend.setup(_a.data, "archer", C.feet(Vector2i(32, 5)))
	add_node(friend)
	_ps.append(friend)
	check(_until(Hauler.Does.RUNS) and not _h.him.march.is_empty(), "he runs, though somebody he cannot see waits on his way")
	check(_until(Hauler.Does.FIGHTS) and _h.him.pos.distance_to(friend.sim_position) <= Config.HAULER_STOPPED_PX + 2.0, "and turns as he meets him (%s)" % _h.him.pos)


func _check_shut_in() -> void:
	_out(START + Vector2i(-8, 0))
	for y: int in _a.data.size.y:
		C.wall(_a.data, Vector2i(40, y))
	check(_until(Hauler.Does.FIGHTS) and _h.him.pos == C.feet(START), "no way to his room: he turns where he stands")
	_out(START + Vector2i(-8, 0))
	_until(Hauler.Does.RUNS)
	_go(20)
	for y: int in _a.data.size.y:
		C.wall(_a.data, Vector2i(40, y))
	check(_until(Hauler.Does.FIGHTS), "shut in on the way: he turns")


func _check_left() -> void:
	_out(START + Vector2i(-8, 0))
	_until(Hauler.Does.RUNS)
	_ps[0].sim_position = _h.him.pos + Vector2(Config.HAULER_STOPPED_PX - 4.0, 0)
	for i: int in Config.HAULER_LEFT_TICKS / 10 + 10:
		_go(10)
		_ps[0].sim_position = _h.him.pos + Vector2(20.0, 0) if _h.him != null else _ps[0].sim_position
	check(_h.him != null and _h.does == Hauler.Does.FIGHTS, "with somebody to fight he stays")
	_ps[0].sim_position = C.feet(Vector2i(75, 20))
	_go(Config.HAULER_LEFT_TICKS - 30)
	check(_h.him != null, "left alone in a fight he is still there a while")
	_go(60 * 20)
	check(_h.him == null and _heard[-1] == NetProtocol.Note.HAULER_GONE, "then he is gone")


func _check_emptied() -> void:
	_out(START + Vector2i(-12, 0))
	_go(5)
	_a.on_emptied()
	check(_h.him != null and _h.progress.marks == 0, "he waits on, whoever leaves the dungeon unseen")
	_ps[0].sim_position = C.feet(START + Vector2i(-8, 0))
	_until(Hauler.Does.RUNS)
	_a.on_emptied()
	check(_h.him == null and _h.progress.marked(WorldProgress.MARK_LADEN), "who runs from him up the stairs has lost him")


func _check_not_kept() -> void:
	_out(START + Vector2i(-12, 0))
	var other: HereticSim = _a.spawn_heretic(C.feet(Vector2i(30, 5)), HereticSim.KNIFE)
	check_eq(WorldSave._kept_heretics(_a), [other] as Array[HereticSim], "no file keeps him")
	check_eq(_a.alive_heretics(), 1, "nor does he count")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_hauler")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	for map: int in [Config.MAP_DUNGEON2, Config.MAP_DUNGEON]:
		main.travel(map)
		main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.hauler != null and main.arenas[Config.MAP_SURFACE].hauler == null and main.arenas[Config.MAP_DUNGEON2].hauler == null, "only the first dungeon has him")
	check(Hauler._known.has(Vector3i(a.data.world_seed, a.data.size.x, a.data.size.y)), "his ways are known before anybody comes down")
	main._mark_the_day()
	check(a.hauler.progress == main.world_progress(), "alone he has the world's day")
	main.net.role = NetSession.Role.HOST
	a.hauler.give(null)
	main._mark_the_day()
	check(a.hauler.progress == null, "a session's host gives it him (SessionHost), not its Main")
	a.hauler.give(main.world_progress())
	main._mark_the_day()
	check(a.hauler.progress == main.world_progress(), "nor takes it from him")
	main.net.role = NetSession.Role.CLIENT
	main._mark_the_day()
	check(a.hauler.progress == null, "a guest's machine has none come: the host does")
	main.net.role = NetSession.Role.OFFLINE
	for note: int in [NetProtocol.Note.HAULER_RUNS, NetProtocol.Note.HAULER_CAUGHT, NetProtocol.Note.HAULER_GONE] as Array[int]:
		main.hud._note_texts.clear()
		main._on_told(note, Aim.feet_cell(main.player.sim_position), 0, Config.MAP_DUNGEON)
		check(main.hud._note_texts.has(NamesKo.TOLD[note]), "said: %s" % NamesKo.TOLD[note])
	for note: int in [NetProtocol.Note.HAULER_CAUGHT, NetProtocol.Note.HAULER_GONE]:
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._on_told(NetProtocol.Note.HAULER_RUNS, Aim.feet_cell(main.player.sim_position), 0, Config.MAP_DUNGEON)
		main._on_told(note, Aim.feet_cell(main.player.sim_position), 0, Config.MAP_DUNGEON)
		check_eq(main.hud._note_texts, PackedStringArray([NamesKo.TOLD[note]]), "he runs no more: that is not said any longer")
		check_eq(main.hud._note_until.size(), 1, "nor its time kept")
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._on_told(NetProtocol.Note.HAULER_RUNS, Aim.feet_cell(main.player.sim_position) + Vector2i(-40, 0), 0, Config.MAP_DUNGEON)
		check_eq(main.hud._note_texts, PackedStringArray([NamesKo.HAULER_FAR.format({"at": "서쪽 40칸"})]), "a friend found him far off: which way that is")
		main._on_told(note, Aim.feet_cell(main.player.sim_position), 0, Config.MAP_DUNGEON)
		check_eq(main.hud._note_texts, PackedStringArray([NamesKo.TOLD[note]]), "nor is that said any longer")
	main.get_parent().remove_child(main)
	main.free()
