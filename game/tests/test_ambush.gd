extends "res://tests/base_test.gd"
## The ambush rooms (docs/design/foes.md, 발굴 2): where they are, what springs one, that its wave gets to the room, one after the other and the
## last an elite (deep in; nearer the arrival one that bears a crystal), its size by the players, its rest, and that it keeps the elites' rest.

const K := preload("res://tests/test_kinds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_rooms()
	_check_wave()
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		_check_sprung(map, DungeonSet.OLD.sizes[map])
		_check_sprung(map, DungeonSet.WIDE.sizes[map])
	_check_shut_in()
	_check_corner()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


func _arena(d: WorldData) -> Arena:
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.ambush = Ambush.new()
	a.ambush.setup(QuietRooms.ambushes(d.world_seed, d.size, d.map_id))
	return a


func _check_rooms() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
			for s: int in range(1, 13):
				var size: Vector2i = by.sizes[map]
				var built: Array = DungeonGen.build(s, size, map)
				var d: WorldData = built[0]
				var gen: DungeonGen.Layout = built[1]
				var boss: BossRoom.Layout = BossRoom.for_saint(s, size) if map == Config.MAP_DUNGEON2 else BossRoom.for_seed(s, size)
				var rooms: Array[Rect2i] = QuietRooms.ambushes(s, size, map)
				var ok: bool = rooms.size() == QuietRooms.AMBUSHES[map] and rooms == QuietRooms._pick(s, size, map).ambushes
				for r: Rect2i in rooms:
					ok = ok and not r.intersects(boss.room) and not r.intersects(gen.rooms[gen.arrival_room]) \
						and (gen.shrine_room < 0 or not r.intersects(gen.rooms[gen.shrine_room])) and not Arena.terrain_blocked(d, r.get_center())
				check(ok, "map %d seed %d %s: its ambush rooms %s" % [map, s, size, rooms])


func _check_wave() -> void:
	check_eq(Ambush.wave(Config.MAP_DUNGEON, 100).size(), 3, "three for one player")
	check_eq(Ambush.wave(Config.MAP_DUNGEON, 175).size(), 5, "five for four")
	check_eq(Ambush.wave(Config.MAP_DUNGEON, 175)[-1], &"flagellant", "the elite's kind last")


func _check_sprung(map: int, size: Vector2i) -> void:
	var where: String = "map %d %s" % [map, size]
	var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, size, map)[0]
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var deep: bool = a.deep_cells().has(room.get_center())
	var p: Player = _player(d, Arena.spawn_feet(room.position))
	var ps: Array[Player] = [p]
	K.ticks(a, ps, 5)
	check_eq(a.ambush.sprung, 0, "%s: not at its edge" % where)
	p.sim_position = Arena.spawn_feet(room.get_center())
	a.elite_rest = Config.AMBUSH_WARN_TICKS + 3
	K.ticks(a, ps, 1)
	check_eq(a.ambush.sprung, 0, "%s: not while the elites rest" % where)
	K.ticks(a, ps, 3)
	check(a.ambush.sprung == 1 and a.heretics.is_empty(), "%s: sprung on its middle, nobody there yet" % where)
	var many: int = Ambush.wave(map, 100).size()
	var came: Array[int] = []
	var elites: int = 0
	var last: HereticSim = null
	var reached: Dictionary[int, bool] = {}
	for t: int in 30 * 60:
		p.vitals.hp = Config.PLAYER_HP_MAX
		K.ticks(a, ps, 1)
		for h: HereticSim in a.heretics:
			if not came.has(h.id):
				came.append(h.id)
				elites += 1 if h.elite else 0
				check(not room.has_point(Aim.feet_cell(h.pos)) and h.pos.distance_to(p.sim_position) >= Config.HERETIC_SPAWN_MIN_PLAYER_PX - 8.0, "%s: from outside" % where)
				if came.size() == many:
					check(h.elite == deep and h.bearer == not deep, "%s: the last is the elite, or bears a crystal (deep: %s)" % [where, deep])
					last = h
			if h.has_target or room.has_point(Aim.feet_cell(h.pos)):
				reached[h.id] = true
		if came.size() >= many and reached.size() >= many:
			break
	check(came.size() == many and elites == (1 if deep else 0) and reached.size() == many, "%s: all come, all find him (%d, %d elites, %d there)" % [where, came.size(), elites, reached.size()])
	check(a.elite_rest > 0, "%s: the elites rest after it" % where)
	if last != null:
		_check_drop(a, last, where)
	a.heretics.clear()
	a.elite_rest = 0
	a.spawning = true
	K.ticks(a, ps, 5)
	check(a.ambush.sprung == 1 and a.ambush.places[0].rest > 0, "%s: the room rests" % where)


## What the last one leaves: a crystal, and an elite its money with it.
func _check_drop(a: Arena, last: HereticSim, where: String) -> void:
	var before: int = a.drops_due.size()
	a._drop_elite_reward(last)
	var rows: Array = Config.BEARER_DROPS
	if last.elite:
		rows = Config.CORRUPTED_ELITE_DROPS if last.corrupted() else Config.HERETIC_ELITE_DROPS
	check_eq(a.drops_due.size() - before, rows.size(), "%s: the last leaves its reward" % where)
	a.drops_due.resize(before)


## No way in (walled up): nothing happens, and it is not spent.
func _check_shut_in() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	for y: int in range(room.position.y - 2, room.end.y + 1):
		for x: int in range(room.position.x - 1, room.end.x + 1):
			var c: Vector2i = Vector2i(x, y)
			if not room.has_point(c) and d.in_bounds(c) and not Movement.is_blocked(d, c):
				d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))
	var ps: Array[Player] = [_player(d, Arena.spawn_feet(room.get_center()))]
	K.ticks(a, ps, 5)
	check(a.ambush.sprung == 0 and a.ambush.places[0].rest <= Config.NET_TICK_RATE, "walled in: none, and it is not spent")


## At a corner that shows the player and hides him by turns one of the wave stepped to and fro for good, outside the room: now each gets in, from
## wherever by the way in it lost him.
func _check_corner() -> void:
	var d: WorldData = DungeonGen.build(2, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var p: Player = _player(d, Vector2(16.0, 26.3) * Config.TILE)
	check(room.has_point(Aim.feet_cell(p.sim_position)), "setup: he stands in seed 2's ambush room (%s)" % room)
	var middle: Vector2i = room.get_center()
	var whole: int = p.vitals.hp
	var out: PackedStringArray = []
	var n: int = 0
	for i: int in 36:
		var at: Vector2 = Vector2(17.6 + 0.3 * (i % 6), 33.4 + 0.3 * (i / 6)) * Config.TILE
		if not Movement.can_stand(d, at):
			continue
		n += 1
		a.heretics.clear()
		var h: HereticSim = a.spawn_heretic(at, &"crossbow")
		h.march = Movement.way_to(d, at, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == middle, Config.AMBUSH_WAY_TILES)
		h.home = Arena.spawn_feet(middle)
		h.alert_by = p.get_instance_id()
		h.alert_ticks = Config.HERETIC_ALERT_TICKS
		var near: bool = false
		for t: int in 15 * Config.NET_TICK_RATE:
			a.spawn_timer = 0
			p.vitals.hp = whole
			a.step([p] as Array[Player])
			near = h.state == HereticSim.State.ATTACK
			if near:
				break
		if not near:
			out.append("%s" % (at / Config.TILE).snapped(Vector2(0.1, 0.1)))
	check(n > 12 and out.is_empty(), "each of %d comes to where it shoots (stuck from: %s)" % [n, ", ".join(out)])


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_ambush")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main.travel(Config.MAP_DUNGEON)
	main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.ambush != null and a.ambush.places.size() == 1 and main.arenas[Config.MAP_SURFACE].ambush == null, "the solo game's dungeon has its room")
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=ambush"])))
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	check(main.hud._note_texts.has(NamesKo.AMBUSHED), "and says it when sprung")
	# each falls as it comes: the gaps between them are not the end, the last one's fall is, once
	var fell: int = 0
	var early: int = 0
	var many: int = Ambush.wave(Config.MAP_DUNGEON, 100).size()
	a.heretics.clear()
	for t: int in 20 * 60:
		main.player.vitals.hp = Config.PLAYER_HP_MAX
		main._physics_process(1.0 / 60.0)
		if fell == many:
			break
		early += a.ambush.beaten
		for h: HereticSim in a.heretics:
			if h.alive() and a.ambush.came.has(h):
				a.hit_heretic(h, 999, main.player.get_instance_id())
				fell += 1
	check(fell == many and early == 0, "no word of an end while more are to come (%d fell, %d ticks too early)" % [fell, early])
	main._physics_process(1.0 / 60.0)  # the notes are looked at before the fight is stepped
	check(a.ambush.beaten == 1 and main.hud._note_texts.count(NamesKo.AMBUSH_BEATEN) == 1, "the last one down: said (%d, %s)" % [a.ambush.beaten, main.hud._note_texts])
	main.hud._note_texts.clear()
	for i: int in 120:
		main._physics_process(1.0 / 60.0)
	check(a.ambush.beaten == 1 and not main.hud._note_texts.has(NamesKo.AMBUSH_BEATEN), "and not again")
	a.ambush.came.append(a.spawn_heretic(main.player.sim_position + Vector2(40, 0), &"knife"))
	main.travel(Config.MAP_SURFACE)
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	main.travel(Config.MAP_DUNGEON)
	for i: int in 3:
		main._physics_process(1.0 / 60.0)
	check(a.ambush.came.is_empty() and a.ambush.beaten == 1 and not main.hud._note_texts.has(NamesKo.AMBUSH_BEATEN), "left before the end: nothing is said")
	main.get_parent().remove_child(main)
	main.free()
