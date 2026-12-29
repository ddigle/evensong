extends "res://tests/base_test.gd"
## The chapel (docs/design/foes.md, 발굴 4): where it is, that those at prayer see nobody and do not count toward the map's cap, what wakes
## them, the prayer broken off and done, its rest, no elite near the arrival, and what the solo game says.

const K := preload("res://tests/test_kinds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_rooms()
	var deep: int = -1
	var shallow: int = -1
	for s: int in range(1, 30):
		var d: WorldData = DungeonGen.generate(s)
		var room: Rect2i = QuietRooms.chapel(s, d.size, Config.MAP_DUNGEON)
		if not room.has_area():
			continue
		if _arena(d).deep_cells().has(room.get_center()):
			deep = s if deep < 0 else deep
		else:
			shallow = s if shallow < 0 else shallow
		if deep >= 0 and shallow >= 0:
			break
	check(deep >= 0 and shallow >= 0, "seeds with a deep and with a shallow chapel (%d, %d)" % [deep, shallow])
	_check_gather(deep, true)
	_check_gather(shallow, false)
	_check_broken(deep)
	_check_done(deep)
	_check_wakes(deep)
	_check_unseen(deep)
	_check_read_back(deep)
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _arena(d: WorldData) -> Arena:
	var a: Arena = K.game_arena(d, K.pinned("day"))
	var room: Rect2i = QuietRooms.chapel(d.world_seed, d.size, d.map_id)
	if room.has_area():
		a.chapel = Chapel.new()
		a.chapel.floor = room
		a.chapel.door = QuietRooms.chapel_door(d.world_seed, d.size, d.map_id)
	return a


## The arena of world `s` with its chapel gathered, and a player far off at the arrival.
func _gathered(s: int) -> Array:
	var d: WorldData = DungeonGen.generate(s)
	var a: Arena = _arena(d)
	var p: Player = Player.new()
	p.setup(d, "paladin", DungeonGen.arrival_point(d))
	_nodes.append(p)
	var ps: Array[Player] = [p]
	for t: int in 2 * Config.NET_TICK_RATE:
		K.ticks(a, ps, 1)
		if a.chapel.gathered():
			break
	return [a, p, ps]


## `p` where he sees the priest from `tiles` or a little more away, his way clear.
func _stand_off(a: Arena, p: Player, tiles: int) -> bool:
	var priest: HereticSim = a.chapel.priest
	for far: int in range(tiles, tiles + 3):
		for turn: int in 32:
			var feet: Vector2 = priest.pos + Vector2(far * Config.TILE, 0.0).rotated(TAU * turn / 32.0)
			var clear: bool = Movement.can_stand(a.data, feet) and Combat.line_clear(a.data, Combat.body_point(feet), Combat.body_point(priest.pos))
			for h: HereticSim in a.chapel._all():
				clear = clear and feet.distance_to(h.pos) > Config.CHAPEL_WAKE_PX + 2.0
			if clear:
				p.sim_position = feet
				return true
	return false


func _check_rooms() -> void:
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		for s: int in range(1, 13):
			var size: Vector2i = by.sizes[Config.MAP_DUNGEON]
			var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON)
			var d: WorldData = built[0]
			var gen: DungeonGen.Layout = built[1]
			var c: Rect2i = QuietRooms.chapel(s, size, Config.MAP_DUNGEON)
			var ok: bool = c.has_area() and not c.intersects(BossRoom.for_seed(s, size).room) and not c.intersects(gen.rooms[gen.arrival_room])
			for r: Rect2i in QuietRooms.ambushes(s, size, Config.MAP_DUNGEON):
				ok = ok and not r.intersects(c)
			check(ok and not Arena.terrain_blocked(d, c.get_center()), "seed %d %s: its chapel %s, no other's room" % [s, size, c])
	check(not QuietRooms.chapel(1, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2).has_area(), "none in the second dungeon")


func _check_gather(s: int, deep: bool) -> void:
	var made: Array = _gathered(s)
	var a: Arena = made[0]
	var p: Player = made[1]
	var ps: Array[Player] = made[2]
	check(a.chapel.gathered(), "seed %d: gathered while nobody is near" % s)
	if not a.chapel.gathered():
		return
	var priest: HereticSim = a.chapel.priest
	check(priest.elite == deep and priest.bearer == not deep, "seed %d: the priest an elite only deep in (deep: %s)" % [s, deep])
	check_eq(a.heretics.size(), 1 + Config.CHAPEL_FLOCK.size(), "with his flock")
	var way: Dictionary[Vector2i, int] = Arena.arrival_distances(a.data)
	var first: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in way:
		if a.chapel.floor.has_point(c) and (first.x < 0 or way[c] < way[first]):
			first = c
	var before: Vector2i = first + a.chapel.door
	check(first.x >= 0 and not a.chapel.floor.has_point(before) and way.has(before) and way[before] < way[first], "the door is where the way from the arrival comes in")
	for h: HereticSim in a.chapel._all():
		check_eq(h.facing, RigData.facing_toward(Vector2(a.chapel.door), Vector2.ZERO), "its back to the door")
		var off: Vector2 = h.pos - priest.pos
		check(h == priest or absf(off.angle_to(Vector2(a.chapel.door))) > PI / 6.0, "nobody between the door and the priest")
	check_eq(a.alive_heretics(), 0, "and the map's cap is left as it was")
	check(a.elite_rest > 0, "the elites rest after it")
	K.ticks(a, ps, 60)
	check_eq(a.chapel.prayed, 0, "unseen: the prayer waits")
	check(_stand_off(a, p, 4), "a place to watch from")
	var at: Array[Vector2] = []
	for h: HereticSim in a.heretics:
		at.append(h.pos)
	K.ticks(a, ps, 120)
	check(a.chapel.prayed > 100 and a.chapel.take_events() == ([&"seen"] as Array[StringName]), "seen: it runs, said once")
	for i: int in a.heretics.size():
		check(a.heretics[i].pos == at[i] and not a.heretics[i].has_target and a.heretics[i].praying, "none of them has seen him")


func _check_broken(s: int) -> void:
	var made: Array = _gathered(s)
	var a: Arena = made[0]
	var ps: Array[Player] = made[2]
	_stand_off(a, ps[0], 4)
	K.ticks(a, ps, 30)
	a.chapel.priest.hp = 0
	a.chapel.priest.state = HereticSim.State.DEAD
	K.ticks(a, ps, 1)
	check_eq(a.chapel.take_events(), [&"seen", &"broken"] as Array[StringName], "the priest dead first: broken off")
	for h: HereticSim in a.chapel.flock:
		check(not h.praying and h.stunned() and h.shield == 0, "the others are awake and stunned")
	for h: HereticSim in a.chapel.flock:
		h.hp = 0
		h.state = HereticSim.State.DEAD
	K.ticks(a, ps, 1)
	check(not a.chapel.gathered() and a.chapel.rest > 0, "all dead: the chapel rests")


func _check_done(s: int) -> void:
	var made: Array = _gathered(s)
	var a: Arena = made[0]
	var ps: Array[Player] = made[2]
	_stand_off(a, ps[0], 4)
	K.ticks(a, ps, 2)
	a.chapel.prayed = Config.CHAPEL_PRAYER_TICKS - 1
	K.ticks(a, ps, 1)
	check_eq(a.chapel.take_events(), [&"seen", &"done"] as Array[StringName], "done")
	for h: HereticSim in a.chapel._all():
		check(h.shield > 0 and not h.praying, "every one of them awake, with a shield")
	check_eq(a.chapel.fill(), 0.0, "no ring any more")


func _check_wakes(s: int) -> void:
	for how: String in ["hit", "near"]:
		var made: Array = _gathered(s)
		var a: Arena = made[0]
		var ps: Array[Player] = made[2]
		var h: HereticSim = a.chapel.flock[0]
		_stand_off(a, ps[0], 4)
		K.ticks(a, ps, 2)
		if how == "hit":
			h.hp -= 1
		else:
			ps[0].sim_position = h.pos + (h.pos - a.chapel.priest.pos).normalized() * 20.0
		K.ticks(a, ps, 1)
		check(a.chapel._all().all(func(o: HereticSim) -> bool: return not o.praying), "%s: all of them wake" % how)
		check(a.chapel.prayed > 0 and a.alive_heretics() == a.heretics.size(), "%s: the prayer goes on, and now they count" % how)
	var gone: Array = _gathered(s)
	var b: Arena = gone[0]
	var none: Array[Player] = gone[2]
	b.heretics.clear()
	K.ticks(b, none, 1)
	check(not b.chapel.gathered() and b.chapel.rest > 0, "taken off the map whole: over, not stuck")


## However far off, nobody sees them come out of nowhere: they gather once he has turned the corner.
func _check_unseen(s: int) -> void:
	var made: Array = _gathered(s)
	var a: Arena = made[0]
	var p: Player = made[1]
	var ps: Array[Player] = made[2]
	var middle: Vector2 = Arena.spawn_feet(a.chapel.floor.get_center())
	a.heretics.clear()
	a.chapel._over()
	var far: float = 0.0
	for y: int in a.data.size.y:
		for x: int in a.data.size.x:
			var feet: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if feet.distance_to(middle) > far and Movement.can_stand(a.data, feet) and Combat.line_clear(a.data, Combat.body_point(feet), Combat.body_point(middle)):
				far = feet.distance_to(middle)
				p.sim_position = feet
	# the farthest he sees it from: the distance any spawn keeps (spawn_ok) is not what holds them back
	var min_ok: bool = a.spawn_ok(middle, ps)
	for t: int in 3 * Config.NET_TICK_RATE:
		a.chapel.rest = 0
		a.elite_rest = 0
		K.ticks(a, ps, 1)
	check(min_ok and not a.chapel.gathered(), "in sight from %d px (far enough to spawn: %s): they do not gather" % [far, min_ok])
	p.sim_position = DungeonGen.arrival_point(a.data)
	for t: int in 3 * Config.NET_TICK_RATE:
		a.chapel.rest = 0
		a.elite_rest = 0
		K.ticks(a, ps, 1)
	check(a.chapel.gathered(), "out of sight: they do")


## A world saved with them at prayer and read back has them as ordinary heretics and a chapel that knows nothing of them: no second flock comes while
## one of them is left in the room.
func _check_read_back(s: int) -> void:
	var g: Array = _gathered(s)
	var a: Arena = g[0]
	var ps: Array[Player] = g[2]
	var floor: Rect2i = a.chapel.floor
	var n: int = a.heretics.size()
	a.chapel = Chapel.new()
	a.chapel.floor = floor
	for h: HereticSim in a.heretics:
		h.praying = false
	for t: int in 3 * Config.NET_TICK_RATE:
		a.elite_rest = 0
		K.ticks(a, ps, 1)
	check(not a.chapel.gathered() and n > 0, "the old flock of %d still there: no other" % n)
	for h: HereticSim in a.heretics.duplicate():
		a.hit_heretic(h, 100000)
	for t: int in 3 * Config.NET_TICK_RATE:
		a.elite_rest = 0
		K.ticks(a, ps, 1)
	check(a.chapel.gathered(), "they are gone: they gather")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_chapel")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main.travel(Config.MAP_DUNGEON)
	main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.chapel != null and main.arenas[Config.MAP_SURFACE].chapel == null, "the solo game's dungeon has it")
	a.chapel._events.append(&"seen")
	main._physics_process(1.0 / 60.0)
	check(main.hud._note_texts.has(NamesKo.CHAPEL[&"seen"]), "and says it")
	main.hud._note_texts.clear()
	main.net.role = NetSession.Role.CLIENT
	a.chapel._events.append(&"done")
	main._note_chapel()
	check(main.hud._note_texts.is_empty(), "in a session nothing is said of it")
	main.net.role = NetSession.Role.OFFLINE
	a.chapel.take_events()
	a.heretics.clear()
	a.chapel._over()
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=chapel"])))
	main._physics_process(1.0 / 60.0)
	main._physics_process(1.0 / 60.0)
	check(a.chapel.gathered() and a.chapel.priest.praying and a.chapel.prayed > 0, "--test-room=chapel: they pray, seen and not woken")
	var rings: Array[DeepSign] = DeepWarn.signs(a).filter(func(g: DeepSign) -> bool: return g.shape == DeepSign.Shape.RING)
	var shown: Object = HereticKindsView._shown.get_ref()
	var flat: HereticKindsView = shown as HereticKindsView
	check(not DeepWarn.tells and flat != null and flat.arena == a and flat._drawn_any, "the ordinary dungeon's ground is drawn anew while they pray")
	check(is_equal_approx(rings[0].wide, a.chapel.ring_px()) and a.chapel.ring_px() > Config.TILE / 2.0 and a.chapel.ring_px() <= Config.CHAPEL_RING_PX, "the ring closes (%.1f px)" % a.chapel.ring_px())
	check(rings.size() == 1 and rings[0].fill == 1.0 and DeepSign.ring(Vector2.ZERO, 10.0).fill == 0.0, "its ring is the gold one, not the player's")
	main.get_parent().remove_child(main)
	main.free()
