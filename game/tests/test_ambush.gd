extends "res://tests/base_test.gd"
## The ambush rooms (docs/design/foes.md, 발굴 2): where they are, what springs one, that its wave gets to the room, one after the other and the
## last an elite (deep in; nearer the arrival one that bears a crystal), its size by the players, its rest, and that it keeps the elites' rest.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_rooms()
	_check_wave()
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:
		_check_sprung(map, DungeonSet.OLD.sizes[map])
		_check_sprung(map, DungeonSet.WIDE.sizes[map])
	_check_lava_in_the_middle()
	_check_shut_in()
	_check_shut_out()
	_check_gaps()
	_check_sides()
	_check_roots()
	_check_behind_tomb()
	_check_fierce()
	_check_turns()
	_check_turns_of_two()
	_check_shelter()
	_check_past()
	_check_left_or_awake()
	_check_unseen()
	_check_corner()
	_check_close()
	_check_shooter()
	_check_back_off()
	_check_back_off_fine()
	_check_drawn_off()
	_check_no_way_back()
	_check_losses()
	_check_sought_in_vain()
	_check_sought_round_walls()
	_check_maps()
	_check_eyes()
	_check_again()
	_check_round_home()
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
	a.ambush.setup(QuietRooms.ambushes(d.world_seed, d.size, d.map_id), QuietRooms.middles(d.world_seed, d.size, d.map_id))
	return a


func _check_rooms() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:
		for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
			for s: int in range(1, 13):
				var size: Vector2i = by.sizes[map]
				var built: Array = DungeonGen.build(s, size, map)
				var d: WorldData = built[0]
				var gen: DungeonGen.Layout = built[1]
				var boss: BossRoom.Layout = BossRoom.for_saint(s, size) if map == Config.MAP_DUNGEON2 else BossRoom.for_demon(s, size) if map == Config.MAP_DUNGEON3 else BossRoom.for_seed(s, size)
				var rooms: Array[Rect2i] = QuietRooms.ambushes(s, size, map)
				var ok: bool = (rooms.size() == QuietRooms.AMBUSHES[map] or map == Config.MAP_DUNGEON3) and rooms == QuietRooms._pick(s, size, map).ambushes
				var middles: Array[Vector2i] = QuietRooms.middles(s, size, map)
				for i: int in rooms.size():
					var r: Rect2i = rooms[i]
					check(r.has_point(middles[i]) and (map == Config.MAP_DUNGEON3 or middles[i] == r.get_center()), "map %d, %s seed %d: sprung in the room, on its middle where there is no lava" % [map, size, s])
					check(map != Config.MAP_DUNGEON3 or QuietRooms._off(gen.rooms[gen.boss_room], r) >= QuietRooms.THIRD_OFF_BOSS, "map %d, %s seed %d: off the boss's" % [map, size, s])
					for k: int in 9:
						check(not WorldData.is_lava(d.get_value(WorldData.Layer.PLACEABLE, middles[i] + Vector2i(k % 3 - 1, k / 3 - 1))), "map %d, %s seed %d: no lava where it is sprung" % [map, size, s])
					ok = ok and not r.intersects(boss.room) and not r.intersects(gen.rooms[gen.arrival_room]) \
						and (gen.shrine_room < 0 or not r.intersects(gen.rooms[gen.shrine_room])) and not Arena.terrain_blocked(d, middles[i])
				if map == Config.MAP_DUNGEON:
					var chapel: Rect2i = QuietRooms.chapel(s, size, map)
					var best: Rect2i = _chapel_room(d, gen, by, boss.room)
					ok = ok and rooms.has(best) != (chapel == best) and (chapel == best or rooms == [best])  # the only room there is: the ambush's
				check(ok, "map %d seed %d %s: its ambush rooms %s" % [map, s, size, rooms])
				var all: Array[Rect2i] = rooms + QuietRooms.tombs(s, size, map)
				all.append(QuietRooms.chapel(s, size, map))
				check(all.all(func(r: Rect2i) -> bool: return not _boss_finds(d, map, r)), "map %d seed %d %s: the boss at home sees into none of its rooms %s" % [map, s, size, all])


## Whether the boss of `d` (dungeon `map`) at its place would go after a player on some floor tile of `r`.
func _boss_finds(d: WorldData, map: int, r: Rect2i) -> bool:
	d.map_id = map
	var a: Arena = K.kind_arena(d)
	a.boss = BossFight.new()
	a.boss.setup_for(a, map, d.world_seed)
	d.blockers.clear()  # its pillars fall in time
	var p: Player = _player(d, a.boss.room.home_feet())
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			p.sim_position = Arena.spawn_feet(Vector2i(x, y))
			if not Arena.terrain_blocked(d, Vector2i(x, y)) and a.boss.can_target(p):
				return true
	return false


## The floor of the room of `d` (as generated) that tile `c` is in.
static func _room_of(d: WorldData, c: Vector2i) -> Rect2i:
	var gen: DungeonGen.Layout = DungeonGen.build(d.world_seed, d.size, d.map_id)[1]
	for r: Rect2i in gen.rooms:
		if BossRoom.walk_of(r).has_point(c):
			return BossRoom.walk_of(r)
	return Rect2i()


## The room dungeon 1 keeps for the chapel: of those deep in (or if none is, of all) the farthest from the boss.
func _chapel_room(d: WorldData, gen: DungeonGen.Layout, by: DungeonSet, boss: Rect2i) -> Rect2i:
	var from: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
	var from_boss: Dictionary[Vector2i, int] = QuietRooms._reached(d, BossRoom.walk_of(boss).get_center(), Rect2i())
	var best: Vector2i = Vector2i(-1, -1)
	var out: Rect2i = Rect2i()
	for i: int in gen.rooms.size():
		var deep: int = BossRoom.room_distance(gen.rooms[i], from)
		var is_it: Vector2i = Vector2i(int(deep >= by.elite_from), BossRoom.room_distance(gen.rooms[i], from_boss))
		if i != gen.arrival_room and i != gen.shrine_room and BossRoom.walk_of(gen.rooms[i]) != BossRoom.walk_of(boss) and deep >= by.spawn_from and is_it > best \
				and not _boss_finds(d, Config.MAP_DUNGEON, BossRoom.walk_of(gen.rooms[i])):
			best = is_it
			out = BossRoom.walk_of(gen.rooms[i])
	return out


func _check_wave() -> void:
	check_eq(Ambush.wave(Config.MAP_DUNGEON, 100).size(), 3, "three for one player")
	check_eq(Ambush.wave(Config.MAP_DUNGEON, 175).size(), 5, "five for four")
	check_eq(Ambush.wave(Config.MAP_DUNGEON, 175)[-1], &"flagellant", "the elite's kind last")
	var one: Array[StringName] = Ambush.wave(Config.MAP_DUNGEON2, 100)
	check(one.size() == 2 * Config.AMBUSH_TOGETHER[Config.MAP_DUNGEON2] and one[-1] == HereticSim.BLOATED, "the second dungeon's for one player: twice as many as come at a time (%d)" % one.size())


func _check_sprung(map: int, size: Vector2i) -> void:
	var where: String = "map %d %s" % [map, size]
	var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, size, map)[0]
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var deep: bool = a.deep_cells().has(a.ambush.places[0].middle)
	var p: Player = _player(d, Arena.spawn_feet(room.position))
	var ps: Array[Player] = [p]
	K.ticks(a, ps, 5)
	check_eq(a.ambush.sprung, 0, "%s: not at its edge" % where)
	p.sim_position = Arena.spawn_feet(a.ambush.places[0].middle + Vector2i(Config.AMBUSH_MIDDLE_TILES + 1, 0))
	K.ticks(a, ps, 2)
	check_eq(a.ambush.sprung, 0, "%s: not a step off its middle" % where)
	p.sim_position = Arena.spawn_feet(a.ambush.places[0].middle)
	a.spawning = false
	K.ticks(a, ps, 2)
	check_eq(a.ambush.sprung, 0, "%s: not where nobody spawns" % where)
	a.spawning = true
	a.elite_rest = Config.AMBUSH_WARN_TICKS + 3
	K.ticks(a, ps, 1)
	check_eq(a.ambush.sprung, 0, "%s: not while the elites rest" % where)
	K.ticks(a, ps, 3)
	check(a.ambush.sprung == 1 and a.heretics.is_empty(), "%s: sprung on its middle, nobody there yet" % where)
	var many: int = Ambush.wave(map, 100).size()
	var came: Array[int] = []
	var elites: int = 0
	var roots: int = 0
	var last: HereticSim = null
	var reached: Dictionary[int, bool] = {}
	for t: int in 40 * 60:
		p.vitals.hp = Config.PLAYER_HP_MAX
		a.spawn_timer = 0
		K.ticks(a, ps, 1)
		for h: HereticSim in a.heretics:
			if not came.has(h.id):
				came.append(h.id)
				elites += 1 if h.elite else 0
				if h.rooted():
					roots += 1
					check(room.has_point(Aim.feet_cell(h.pos)) and Purify.is_corrupted(d, Aim.feet_cell(h.pos)) and h.pos.distance_to(p.sim_position) >= Config.AMBUSH_ROOT_OFF_PX
						and h.cooldown > 0, "%s: a root in the room itself, on corrupted ground and off him, and not shooting at once" % where)
				else:
					check(not room.has_point(Aim.feet_cell(h.pos)) and h.pos.distance_to(p.sim_position) >= Config.HERETIC_SPAWN_MIN_PLAYER_PX - 8.0, "%s: from outside" % where)
				if came.size() == many:
					check(h.elite == deep and h.bearer == not deep, "%s: the last is the elite, or bears a crystal (deep: %s)" % [where, deep])
					last = h
			if h.has_target or room.has_point(Aim.feet_cell(h.pos)):
				reached[h.id] = true
		if came.size() >= many and reached.size() >= many:
			break
	check(came.size() == many and elites == (1 if deep else 0) and reached.size() == many, "%s: all come, all find him (%d, %d elites, %d there)" % [where, came.size(), elites, reached.size()])
	check(roots == 0 or map == Config.MAP_DUNGEON2, "%s: roots in the second dungeon's alone (%d)" % [where, roots])
	check(a.elite_rest > 0, "%s: the elites rest after it" % where)
	if last != null:
		_check_drop(a, last, where)
	a.heretics.clear()
	a.elite_rest = 0
	a.spawning = true
	K.ticks(a, ps, 5)
	check(a.ambush.sprung == 1 and a.ambush.places[0].rest > 0, "%s: the room rests" % where)


## A deep room of the third dungeon with lava on its middle is sprung beside it, and its last is an elite as in any other.
func _check_lava_in_the_middle() -> void:
	for s: int in range(1, 30):
		var d: WorldData = DungeonGen.build(s, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON3], Config.MAP_DUNGEON3)[0]
		var a: Arena = _arena(d)
		for place: Ambush.Place in a.ambush.places:
			if not WorldData.is_lava(d.get_value(WorldData.Layer.PLACEABLE, place.floor.get_center())) or not a.deep_cells().has(place.middle):
				continue
			var p: Player = _player(d, Arena.spawn_feet(place.middle))
			var ps: Array[Player] = [p]
			for t: int in 30 * 60:
				p.vitals.hp = Config.PLAYER_HP_MAX
				a.spawn_timer = 0
				K.ticks(a, ps, 1)
				if t > 0 and not a.ambush.under_way():
					break
			check(a.ambush.sprung == 1 and a.ambush.came.size() == Ambush.wave(d.map_id, 100).size() and a.ambush.came[-1].elite, "seed %d: sprung beside the lava, its last an elite" % s)
			return
	check(false, "setup: no deep room with lava on its middle")


## What the last one leaves: a crystal, and an elite its money with it.
func _check_drop(a: Arena, last: HereticSim, where: String) -> void:
	var before: int = a.drops_due.size()
	var iron: int = a.stat("elite_iron")
	a._drop_elite_reward(last)
	var rows: Array = Config.BEARER_DROPS
	if last.elite:
		rows = Config.THIRD_ELITE_DROPS if last.deep() else Config.CORRUPTED_ELITE_DROPS if last.corrupted() else Config.HERETIC_ELITE_DROPS
	check_eq(a.drops_due.size() - before, rows.size() + a.stat("elite_iron") - iron, "%s: the last leaves its reward" % where)
	a.drops_due.resize(before)


## No way in (walled up): nothing happens, and it is not spent.
func _check_shut_in() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	_wall_up(d, room)
	var ps: Array[Player] = [_player(d, Arena.spawn_feet(room.get_center()))]
	K.ticks(a, ps, 5)
	check(a.ambush.sprung == 0 and a.ambush.places[0].rest <= Config.NET_TICK_RATE, "walled in: none, and it is not spent")


func _wall_up(d: WorldData, room: Rect2i) -> void:
	for y: int in range(room.position.y - 2, room.end.y + 1):
		for x: int in range(room.position.x - 1, room.end.x + 1):
			var c: Vector2i = Vector2i(x, y)
			if not room.has_point(c) and d.in_bounds(c) and not Movement.is_blocked(d, c):
				d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))


## Walled up once the steps are heard, or after the first has come: at the third time there is no way in the rest give up, the map's ordinary
## heretics come again, and it is over when whoever came has fallen. The elites have not rested for it.
func _check_shut_out() -> void:
	for came: int in 2:
		var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
		var a: Arena = _arena(d)
		var room: Rect2i = a.ambush.places[0].floor
		var ps: Array[Player] = [_player(d, Arena.spawn_feet(room.get_center()))]
		K.ticks(a, ps, 1 + came * Config.AMBUSH_WARN_TICKS)
		check(a.ambush.sprung == 1 and a.ambush.came.size() == came, "setup: %d came before the wall" % came)
		_wall_up(d, room)
		var t: int = 0
		while a.ambush.under_way() and t < 20000:
			K.ticks(a, ps, 1)
			t += 1
		var due: int = Config.AMBUSH_GAP_TICKS * (Config.AMBUSH_SHUT_OUT - 1 + came) + (0 if came > 0 else Config.AMBUSH_WARN_TICKS)
		check(t == due and a.ambush.came.size() == came, "shut out with %d in: the rest give up (after %d ticks, due %d)" % [came, t, due])
		K.ticks(a, ps, 2)
		check_eq(a.ambush.beaten, 1 - came, "with %d in" % came)
		for h: HereticSim in a.ambush.came.duplicate() as Array[HereticSim]:
			a.hit_heretic(h, 999, ps[0].get_instance_id())
		K.ticks(a, ps, 2)
		check(a.ambush.beaten == 1 and a.elite_rest == 0, "shut out, whoever came fallen: over, the elites not rested")


## One comes AMBUSH_WARN_TICKS after it is sprung and the others AMBUSH_GAP_TICKS apart (in the second dungeon AMBUSH_TOGETHER at a time, AMBUSH_GAPS apart); with
## nobody left to chase they stand in the room, round its middle, each on a tile of its own.
func _check_gaps() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:
		var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.OLD.sizes[map], map)[0]
		var a: Arena = _arena(d)
		var room: Rect2i = a.ambush.places[0].floor
		var p: Player = _player(d, Arena.spawn_feet(a.ambush.places[0].middle))
		var ps: Array[Player] = [p]
		K.ticks(a, ps, 1)
		p.sim_position = DungeonGen.arrival_point(d)
		var at: Array[int] = []
		var due: Array[int] = []
		for i: int in Ambush.wave(map, 100).size():
			due.append(Config.AMBUSH_WARN_TICKS + (i * Config.AMBUSH_GAP_TICKS if map == Config.MAP_DUNGEON else i / Config.AMBUSH_TOGETHER[map] * Config.AMBUSH_GAPS[map]))
		for t: int in range(1, 60 * 60):
			a.spawn_timer = 0
			K.ticks(a, ps, 1)
			while a.ambush.came.size() > at.size():
				at.append(t)
		check_eq(at, due, "map %d: when they come" % map)
		var tiles: Dictionary[Vector2i, bool] = {}
		var walkers: Array[HereticSim] = a.heretics.filter(func(h: HereticSim) -> bool: return not h.rooted())
		for h: HereticSim in walkers:
			var c: Vector2i = Aim.feet_cell(h.pos)
			check(room.has_point(c) and BossRoom.cheb(c, a.ambush.places[0].middle) <= 2 and not h.walking, "map %d: %s stands by the middle (%s)" % [map, h.kind, c])
			tiles[c] = true
		check(tiles.size() == walkers.size() and walkers.size() > 2, "map %d: each on its own tile (%d of %d)" % [map, tiles.size(), walkers.size()])


## Those who come together come from every side there is: the first from one of the nearest places, each next from the one farthest from all before it.
func _check_sides() -> void:
	var ways: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(9, 0), Vector2i(10, 0), Vector2i(5, 6)]
	var taken: Array[Vector2i] = [ways[1]]
	for i: int in 2:
		taken.append(Ambush._far_from(taken, ways))
	check_eq(taken, [Vector2i(1, 0), Vector2i(10, 0), Vector2i(5, 6)] as Array[Vector2i], "the farthest from all of them each time")


## An ambush room with no way in but through the sealed tomb's (the wide world 2), where nothing comes up: they come from beyond that.
func _check_behind_tomb() -> void:
	var d: WorldData = DungeonGen.build(2, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var a: Arena = _arena(d)
	var rooms: Array[Rect2i] = QuietRooms.tombs(2, d.size, d.map_id)
	var at: Rect2i = Tomb.spot(d, rooms, [])
	for e: EditLog.WorldEdit in Tomb.edits(at, WorldData.PLACEABLE_TOMB_SEALED):
		EditLog.apply_to_data(d, e)
	a.tomb = Tomb.new()
	a.tomb.setup(at, rooms)
	var may: Callable = func(c: Vector2i) -> bool: return Ambush._may_come(a, [] as Array[Player], Arena.spawn_feet(c))
	var there_is: Tomb = a.tomb
	check(not BuriedRoom.cells(there_is.floor).any(may), "nobody comes up in the tomb's room")
	a.tomb = null
	check(BuriedRoom.cells(there_is.floor).any(may), "setup: with no tomb in it they would")
	a.tomb = there_is
	var shut: int = 0
	for place: Ambush.Place in a.ambush.places:
		var middle: Vector2i = place.floor.get_center()
		var ps: Array[Player] = [_player(d, Arena.spawn_feet(middle))]
		var ways: Array[Vector2i] = Ambush._ways_in(a, ps, place.floor, middle, Config.AMBUSH_SIDES)
		check(ways.size() >= Config.AMBUSH_ABREAST and not ways.any(func(c: Vector2i) -> bool: return a.tomb.keeps(d, c)), "a way in to %s, not out of the tomb's room (%d)" % [place.floor, ways.size()])
		var steps: Dictionary[Vector2i, int] = _steps_out(d, place.floor, middle)
		if not ways.all(func(c: Vector2i) -> bool: return steps.get(c, 99) > Config.AMBUSH_FROM_TILES[1]):
			continue
		shut += 1
		K.ticks(a, ps, 1 + Config.AMBUSH_WARN_TICKS)
		var walkers: Array[HereticSim] = a.ambush.came.filter(func(h: HereticSim) -> bool: return not h.rooted())
		var there: Dictionary[int, bool] = {}
		for t: int in 20 * 60:
			ps[0].vitals.hp = Config.PLAYER_HP_MAX
			ps[0].sim_position = Arena.spawn_feet(middle)
			K.ticks(a, ps, 1)
			for h: HereticSim in walkers:
				if h.has_target:
					there[h.id] = true
		check(walkers.size() > 1 and there.size() == walkers.size(), "through it they come (%d of %d)" % [there.size(), walkers.size()])
	check_eq(shut, 1, "setup: one of them lies behind the tomb")


## What makes a fierce hound worse is how soon it is at it again, never a shorter warning: it crouches as long as any (Config.HERETIC_KINDS telegraph) each time,
## and stands as long where its leap ended.
func _check_fierce() -> void:
	var warned: Array[int] = [99999, 99999]  # the shortest
	var stood: Array[int] = [99999, 99999]
	var leaps: Array[int] = [0, 0]
	for fierce: int in 2:
		var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
		var a: Arena = _arena(d)
		a.ambush = null
		var at: Vector2 = Arena.spawn_feet(QuietRooms.ambushes(d.world_seed, d.size, d.map_id)[0].get_center())
		var p: Player = _player(d, at)
		var h: HereticSim = a.spawn_heretic(at + Vector2(40.0, 0.0), HereticSim.HOUND)
		h.fierce = fierce == 1
		var crouch: int = 0
		var rest: int = 0
		for t: int in 30 * 60:
			a.spawn_timer = 0
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.sim_position = at
			K.ticks(a, [p] as Array[Player], 1)
			if h.state == HereticSim.State.ATTACK and not h.charging():
				crouch += 1
			elif crouch > 0:
				warned[fierce] = mini(warned[fierce], crouch)
				leaps[fierce] += 1
				crouch = 0
			if h.rest_left() > 0:
				rest += 1
			elif rest > 0:
				stood[fierce] = mini(stood[fierce], rest)
				rest = 0
	var due: int = Config.HERETIC_KINDS[HereticSim.HOUND]["telegraph"]
	check(leaps[0] > 5 and warned[0] >= due and warned[1] == warned[0], "it warns as long as any: at least %d and %d ticks of %d" % [warned[0], warned[1], due])
	check_eq(stood[1], stood[0], "and stands as long after its leap")
	check(leaps[1] * 10 >= leaps[0] * 12, "but is at it again sooner: %d leaps for %d" % [leaps[1], leaps[0]])


## The turns are each player's own: two with five hounds each are warned by more than one alone would be.
func _check_turns_of_two() -> void:
	var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var a: Arena = _arena(d)
	var ps: Array[Player] = []
	for i: int in 2:
		var at: Vector2 = Arena.spawn_feet(a.ambush.places[i].floor.get_center())
		ps.append(_player(d, at))
		for k: int in 5:
			a.spawn_heretic(at + Vector2(44.0, 0.0).rotated(TAU * k / 5.0), HereticSim.HOUND).crowd = true
	a.ambush = null
	var most: int = 0
	for t: int in 10 * 60:
		a.spawn_timer = 0
		for p: Player in ps:
			p.vitals.hp = Config.PLAYER_HP_MAX
		K.ticks(a, ps, 1)
		most = maxi(most, a.heretics.filter(func(h: HereticSim) -> bool: return h.state == HereticSim.State.ATTACK and h.state_ticks <= h.telegraph()).size())
	check(most > Config.CROWD_AT_ONCE and most <= 2 * Config.CROWD_AT_ONCE, "two players: %d warn at once" % most)


## No root comes up in a closed shelter somebody built in the room.
func _check_shelter() -> void:
	var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var a: Arena = _arena(d)
	var middle: Vector2i = a.ambush.places[0].floor.get_center()
	var hut: Rect2i = Rect2i(middle - Vector2i(3, 3), Vector2i(7, 7))
	for c: Vector2i in BuriedRoom.cells(hut):
		var side: bool = not hut.grow(-1).has_point(c)
		d.set_value(WorldData.Layer.WALL, c, (Walls.KIND_DOOR if c == middle + Vector2i(0, 3) else Walls.KIND_STONE) if side else 0)
		d.set_value(WorldData.Layer.CORRUPTION, c, 255)
	var none: Array[Player] = []
	for lit: bool in [false, true]:
		d.set_value(WorldData.Layer.PLACEABLE, middle + Vector2i(2, -1), WorldData.PLACEABLE_LANTERN if lit else WorldData.PLACEABLE_NONE)
		check(Shelter.holds(d, middle) == lit, "setup: a shelter %s" % lit)
		check_eq(Ambush._root_ground(a, none, hut.grow(-1)) == Walls.NO_CELL, lit, "a shelter %s: no root" % lit)


## Of a crowd no more than CROWD_AT_ONCE warn one player at a time, hounds and roots together, and each gets its turn; hounds like any do not wait for
## each other.
func _check_turns() -> void:
	for crowd: bool in [true, false]:
		var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
		var a: Arena = _arena(d)
		var room: Rect2i = a.ambush.places[0].floor
		a.ambush = null
		var at: Vector2 = Arena.spawn_feet(room.get_center())
		var p: Player = _player(d, at)
		for i: int in 7:
			var h: HereticSim = a.spawn_heretic(at + Vector2(44.0 if i < 5 else 60.0, 0.0).rotated(TAU * i / 7.0), HereticSim.HOUND if i < 5 else HereticSim.ROOT)
			h.crowd = crowd
		var most: int = 0
		var struck: Dictionary[int, bool] = {}
		for t: int in 20 * 60:
			a.spawn_timer = 0
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.sim_position = at
			K.ticks(a, [p] as Array[Player], 1)
			var warn: int = 0
			for h: HereticSim in a.heretics:
				if h.state == HereticSim.State.ATTACK and h.state_ticks <= h.telegraph():
					warn += 1
					struck[h.id] = true
			most = maxi(most, warn)
		check((most == Config.CROWD_AT_ONCE) if crowd else (most > Config.CROWD_AT_ONCE), "a crowd %s: at most %d warn at once" % [crowd, most])
		check_eq(struck.size(), 7, "a crowd %s: each has its turn" % crowd)


## A root comes up on corrupted ground alone, off every player and two tiles from the next root; with none such (the floor purified: the way to make the room
## easier) a hound comes in its place from outside, and nothing of the wave is lost.
func _check_roots() -> void:
	for clean: bool in [false, true]:
		var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
		var a: Arena = _arena(d)
		var room: Rect2i = a.ambush.places[0].floor
		if clean:
			for i: int in room.get_area():
				d.set_value(WorldData.Layer.CORRUPTION, room.position + Vector2i(i % room.size.x, i / room.size.x), 0)
		var ps: Array[Player] = [_player(d, Arena.spawn_feet(room.get_center()))]
		K.ticks(a, ps, 1 + Config.AMBUSH_WARN_TICKS)
		var roots: Array[HereticSim] = a.ambush.came.filter(func(h: HereticSim) -> bool: return h.rooted())
		check(a.ambush.came.size() == Config.AMBUSH_TOGETHER[d.map_id] and roots.is_empty() == clean, "purified %s: %d come, %d roots" % [clean, a.ambush.came.size(), roots.size()])
		check(a.ambush.came.all(func(h: HereticSim) -> bool: return h.fierce and h.crowd), "all of them fierce, and a crowd")
		var walkers: Array[HereticSim] = a.ambush.came.filter(func(h: HereticSim) -> bool: return not h.rooted())
		for h: HereticSim in walkers:
			check(walkers.all(func(o: HereticSim) -> bool: return o == h or o.pos.distance_to(h.pos) >= 2.0 * Config.TILE), "they come in apart from each other")
		for h: HereticSim in roots:
			check(roots.all(func(o: HereticSim) -> bool: return o == h or o.pos.distance_to(h.pos) >= 2.0 * Config.TILE), "off each other")
		if clean:
			continue
		var b: Arena = _arena(d)
		var best: Vector2i = Ambush._root_ground(b, [] as Array[Player], room)
		var on_it: Vector2i = Ambush._root_ground(b, [_player(d, Arena.spawn_feet(best))] as Array[Player], room)
		check(best != Walls.NO_CELL and on_it != best and (on_it == Walls.NO_CELL or Arena.spawn_feet(on_it).distance_to(Arena.spawn_feet(best)) >= Config.AMBUSH_ROOT_OFF_PX), "not where somebody stands")
		var many: int = 0
		while best != Walls.NO_CELL and many < 99:
			b.spawn_heretic(Arena.spawn_feet(best), HereticSim.ROOT)
			many += 1
			best = Ambush._root_ground(b, [] as Array[Player], room)
		check(many > 1 and many < 99 and b.heretics.all(func(h: HereticSim) -> bool: return b.heretics.all(func(o: HereticSim) -> bool: return o == h or o.pos.distance_to(h.pos) >= 2.0 * Config.TILE)),
			"the room full of roots two tiles apart, no more come up (%d)" % many)


## Whoever stands outside the room, on their way or beyond it, is not walked past: each strikes him (their leash is not measured from the room,
## and at its end they do not turn back to where they first saw him).
func _check_past() -> void:
	for row: Array in [[Config.MAP_DUNGEON, 1, 0, Vector2(45.5, 37.7)], [Config.MAP_DUNGEON2, 1, 1, Vector2(56.5, 40.7)], [Config.MAP_DUNGEON2, 1, 1, Vector2(66.5, 40.7)]]:
		var map: int = row[0]
		var s: int = row[1]
		var at: Vector2 = row[3] * Config.TILE
		var d: WorldData = DungeonGen.build(s, DungeonSet.OLD.sizes[map], map)[0]
		var a: Arena = _arena(d)
		if map == Config.MAP_DUNGEON:
			a.ambush.setup([_room_of(d, Vector2i(37, 36))])
		var room: Rect2i = a.ambush.places[row[2]].floor
		var p: Player = _player(d, Arena.spawn_feet(room.get_center()))
		var ps: Array[Player] = [p]
		K.ticks(a, ps, 1)
		p.sim_position = at
		var by: Dictionary[int, int] = {}
		var struck: Dictionary[int, bool] = {}
		var since: Dictionary[int, int] = {}
		var slowest: int = 0  # from its coming to its first blow
		var turned: Dictionary[int, bool] = {}
		var passed: Dictionary[int, bool] = {}
		for t: int in 40 * 60:
			a.spawn_timer = 0
			p.vitals.hp = Config.PLAYER_HP_MAX
			p.sim_position = at
			K.ticks(a, ps, 1)
			for h: HereticSim in a.ambush.came:
				if h.rooted():
					continue
				if h.state == HereticSim.State.RETURN:
					turned[h.id] = true
				if not since.has(h.id):
					since[h.id] = t
				if h.state == HereticSim.State.ATTACK:
					if not struck.has(h.id):
						slowest = maxi(slowest, t - since[h.id])
					struck[h.id] = true
				elif not by.has(h.id) and h.pos.distance_to(at) <= 24.0:
					by[h.id] = t
				if by.has(h.id) and not struck.has(h.id) and t - by[h.id] > 120:
					passed[h.id] = true
		var many: int = Ambush.wave(map, 100).size()
		var stuck: int = a.ambush.came.filter(func(h: HereticSim) -> bool: return h.rooted()).size()  # in the room, where they came up
		check(a.ambush.came.size() == many and struck.size() == many - stuck and passed.is_empty() and turned.is_empty() and slowest <= (15 if map == Config.MAP_DUNGEON else 20) * 60,
			"map %d, at %s: %d of %d strike, %d went by, %d turned back, the slowest after %d ticks" % [map, row[3], struck.size(), many - stuck, passed.size(), turned.size(), slowest])


## The map's last player leaves: who had not come does not. With the boss awake none is sprung.
func _check_left_or_awake() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var ps: Array[Player] = [_player(d, Arena.spawn_feet(a.ambush.places[0].floor.get_center()))]
	K.ticks(a, ps, 2)
	check(a.ambush.sprung == 1 and a.ambush.under_way(), "setup: sprung")
	a.on_emptied()
	for t: int in 30 * 60:
		a.spawn_timer = 0
		K.ticks(a, ps, 1)
	check(a.heretics.is_empty() and a.ambush.beaten == 0 and not a.ambush.under_way(), "left: the rest do not come, and no end is told")
	a.ambush.places[0].rest = 0
	a.boss = BossFight.new()
	a.boss.setup_with(a, BossRoom.for_seed(d.world_seed, d.size), d.world_seed)
	a.boss.sim.state = BossSim.State.CHASE
	a.ambush.step(a, ps)
	check_eq(a.ambush.sprung, 1, "the boss awake: none")
	a.boss.sim.state = BossSim.State.SLEEP
	a.ambush.step(a, ps)
	check_eq(a.ambush.sprung, 2, "asleep: sprung")


## They come from where nobody sees, wherever there is such a place on the ways in.
func _check_unseen() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:
		var hidden: int = 0
		for s: int in range(1, 9):
			var d: WorldData = DungeonGen.build(s, DungeonSet.OLD.sizes[map], map)[0]
			var a: Arena = _arena(d)
			for place: Ambush.Place in a.ambush.places:
				var middle: Vector2i = place.middle
				var ps: Array[Player] = [_player(d, Arena.spawn_feet(middle))]
				var ways: Array[Vector2i] = Ambush._ways_in(a, ps, place.floor, middle, Config.AMBUSH_ABREAST)
				var seen: int = ways.filter(func(c: Vector2i) -> bool:
					return Combat.line_clear(d, Combat.body_point(ps[0].sim_position), Combat.body_point(Arena.spawn_feet(c)))).size()
				hidden += 1 if not ways.is_empty() and seen == 0 else 0
				var steps: Dictionary[Vector2i, int] = _steps_out(d, place.floor, middle)
				check(ways.all(func(c: Vector2i) -> bool: return steps[c] >= Config.AMBUSH_FROM_TILES[0] and steps[c] <= Config.AMBUSH_FROM_TILES[1]), "map %d seed %d: some steps off" % [map, s])
				check(ways.size() >= 1 and (seen == 0 or seen == ways.size()), "map %d seed %d: %d of its %d ways in are seen" % [map, s, seen, ways.size()])
		check(hidden >= 6 * QuietRooms.AMBUSHES[map], "map %d: most rooms have a way in out of sight (%d)" % [map, hidden])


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


## In the second after it lost its prey it still sees who stands within AMBUSH_CLOSE_PX, not who is farther.
func _check_close() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var middle: Vector2i = a.ambush.places[0].floor.get_center()
	for near: bool in [true, false]:
		a.heretics.clear()
		var ps: Array[Player] = [_player(d, Arena.spawn_feet(middle))]
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(middle) + Vector2(Config.AMBUSH_CLOSE_PX + (-8.0 if near else 8.0), 0), &"knife")
		h.march = PackedVector2Array([h.pos, h.pos + Vector2(48, 0)])
		h.blind_ticks = Config.AMBUSH_BLIND_TICKS
		h.look_now = false
		a._step_heretic(h, ps)
		check(h.has_target == near, "blind, he is %s: seen %s" % ["close" if near else "farther", h.has_target])


## Beside that corner a crossbow backed off out of his sight, came on again, and did not shoot for up to 55 s.
func _check_shooter() -> void:
	var d: WorldData = DungeonGen.build(2, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	var a: Arena = _arena(d)
	var at: Vector2 = Vector2(312, 536)
	var ps: Array[Player] = [_player(d, at)]
	var room: Rect2i = a.ambush.places[0].floor
	var middle: Vector2i = room.get_center()
	for c: Vector2i in Ambush._ways_in(a, ps, room, middle, 40):
		a.heretics.clear()
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(c), &"crossbow")
		h.march = Movement.way_to(d, h.pos, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == middle, Config.AMBUSH_WAY_TILES)
		h.alert_by = ps[0].get_instance_id()
		h.alert_ticks = Config.HERETIC_ALERT_TICKS
		var last: int = -1
		var gap: int = 0
		for t: int in 60 * 60:
			a.spawn_timer = 0
			ps[0].vitals.hp = Config.PLAYER_HP_MAX
			ps[0].sim_position = at
			K.ticks(a, ps, 1)
			if h.state == HereticSim.State.ATTACK or (last < 0 and not h.has_target):
				last = t if h.state == HereticSim.State.ATTACK else last
			elif last < 0:
				last = t
			gap = maxi(gap, t - maxi(last, 0)) if last >= 0 else gap
		check(last > 3000 and gap <= 8 * 60, "from %s it shoots on, never %d ticks without" % [c, gap])


## Walking steps from room `room` to the tiles outside it.
func _steps_out(d: WorldData, room: Rect2i, middle: Vector2i) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {middle: 0}
	var queue: Array[Vector2i] = [middle]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for by: Vector2i in DungeonGen.STEPS:
			if not out.has(c + by) and not Movement.is_blocked(d, c + by) and out[c] < 30:
				out[c + by] = 0 if room.has_point(c + by) else out[c] + 1
				queue.append(c + by)
	return out


## A shooter of a wave backs off from who comes near, as any does; where that would hide him from it, it stands as if it had not tried.
func _check_back_off() -> void:
	var d: WorldData = DungeonGen.build(2, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var middle: Vector2 = Arena.spawn_feet(room.get_center())
	var backed: int = 0
	var stood: int = 0
	var wrong: PackedStringArray = []
	var p: Player = _player(d, Vector2(312, 536))  # by a corner
	for y: int in range(-100, 101, 2):
		for x: int in range(-100, 101, 4):
			var h: HereticSim = HereticSim.new()
			var at: Vector2 = p.sim_position + Vector2(x, y)
			h.kind = &"crossbow"
			h.pos = at
			h.march = PackedVector2Array([middle])
			if at == p.sim_position or not Movement.can_stand(d, at) or not a._in_sight(h, p):
				continue
			var was: Array = [h.step_from, h.bound_for, h.nearest_yet, h.aside, h.walking]
			if a._back_off(h, p):
				backed += 1
				if h.pos == at or not h.walking or not a._in_sight(h, p):
					wrong.append("%s backed" % at)
			else:
				stood += 1
				if h.pos != at or [h.step_from, h.bound_for, h.nearest_yet, h.aside, h.walking] != was:
					wrong.append("%s stood" % at)
	check(wrong.is_empty(), "in sight, or as if it had not tried (not: %s)" % ", ".join(wrong.slice(0, 6)))
	check(backed > 100 and stood > 0, "some back off (%d), some may not (%d)" % [backed, stood])


## Where there are finely divided walls (WorldData.fine: a village's) a step changes more of it (Arena._move_toward): all that goes back too.
func _check_back_off_fine() -> void:
	var d: WorldData = DungeonGen.build(2, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	d.fine = {0: 0xffff} as Dictionary[int, int]  # a corner nobody gets to: enough for the rule
	var a: Arena = _arena(d)
	var p: Player = _player(d, Vector2(312, 536))
	var stood: int = 0
	var wrong: int = 0
	for y: int in range(-100, 101, 2):
		for x: int in range(-100, 101, 4):
			var h: HereticSim = HereticSim.new()
			h.kind = &"crossbow"
			h.pos = p.sim_position + Vector2(x, y)
			h.march = PackedVector2Array([p.sim_position])
			h.bound_for = Vector2(1, 2)
			h.nearest_yet = 3.0
			h.aside = 4
			if h.pos != p.sim_position and Movement.can_stand(d, h.pos) and a._in_sight(h, p) and not a._back_off(h, p) and h.pos == p.sim_position + Vector2(x, y):
				stood += 1
				wrong += int(h.bound_for != Vector2(1, 2) or h.nearest_yet != 3.0 or h.aside != 4)
	check(stood > 3 and wrong == 0, "with fine walls about: %d of %d that stood have it changed" % [wrong, stood])


## Drawn off to the farthest place there is, each of a wave comes back to its own place, in the wide dungeons too, and none of them waits long for
## the way, not even while somebody hits a wall; no tick looks at more than MARCH_MAP_STEP tiles.
func _check_drawn_off() -> void:
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		var d: WorldData = DungeonGen.build(1, by.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
		var a: Arena = _arena(d)
		var room: Rect2i = a.ambush.places[0].floor
		a.ambush.middle = room.get_center()
		var root: Vector2i = room.get_center()
		var whole: Array[Vector2i] = QuietRooms._reached(d, root, Rect2i()).keys()
		var far: Vector2i = whole[-1]
		var map: WayMap = WayMap.new(root, 0)
		while not map.done():
			check(map.grow(d, Config.MARCH_MAP_STEP) <= Config.MARCH_MAP_STEP, "so many at a time")
		check(whole.all(func(c: Vector2i) -> bool: return map._next.has(c)), "%s: the whole dungeon is on the map (%d of %d)" % [d.size, map._next.size(), whole.size()])
		var ends: Dictionary[int, Vector2i] = {}
		for i: int in 4:
			var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(far), &"hound")
			ends[h.id] = a.ambush._place_of(a, room, i)
			h.march = PackedVector2Array([Arena.spawn_feet(ends[h.id])])
			h.march_by = root
			h.look_now = false
			a._march_on(h)
		var ps: Array[Player] = []
		var waits: int = 0
		var maps: int = 0
		var corner: int = d.layers[WorldData.Layer.WALL][0]
		for t: int in 120 * 60:
			if a.heretics.any(func(h: HereticSim) -> bool: return h.astray):
				waits += 1
				maps = maxi(maps, a._way_maps.size())
				d.layers[WorldData.Layer.WALL][0] = Walls.pack(Walls.KIND_ROCK, t % 3)  # hit every tick
			for h: HereticSim in a.heretics:
				a._step_heretic(h, ps)
			a._grow_way_maps()
			if a.heretics.all(func(h: HereticSim) -> bool: return h.march.is_empty()):
				break
		d.layers[WorldData.Layer.WALL][0] = corner
		check(waits > 0 and waits <= 30, "%s: they wait %d ticks for the way" % [d.size, waits])
		for h: HereticSim in a.heretics:
			check(Aim.feet_cell(h.pos) == ends[h.id], "%s: from %s it comes to its own place %s (%s)" % [d.size, far, ends[h.id], Aim.feet_cell(h.pos)])
		check_eq(maps, 1, "%s: one map for them all" % d.size)
		for t: int in Config.MARCH_MAP_REST_TICKS + 1:
			a._grow_way_maps()
		check(a._way_maps.is_empty(), "%s: which is dropped after a while" % d.size)


## Shut off from the room it is an ordinary one where it is; so is one held up on its way for long.
func _check_no_way_back() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var at: Vector2i = Ambush._ways_in(a, [] as Array[Player], room, room.get_center(), 1)[0]
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(at), &"knife")
	h.march = PackedVector2Array([Arena.spawn_feet(room.get_center())])
	h.march_by = room.get_center()
	_wall_up(d, room)
	a._march_on(h)
	for t: int in 30:
		a._march(h)
		a._grow_way_maps()
	check(h.march.is_empty() and not h.astray, "no way back: its march is over")
	var next: Vector2 = Vector2.ZERO
	for by: Vector2i in DungeonGen.STEPS:
		if Movement.is_blocked(d, at + by):
			next = Vector2(by) * 40.0
	check(next != Vector2.ZERO, "setup: a wall beside it")
	h.march = PackedVector2Array([h.pos + next])
	var ticks: int = 0
	while not h.march.is_empty() and ticks < 1000:
		a._march(h)
		ticks += 1
	check(ticks >= Config.HERETIC_HOME_STUCK_TICKS and ticks < Config.HERETIC_HOME_STUCK_TICKS + 60, "held up it gives up after a while (%d ticks)" % ticks)


## Who loses him again and again without a blow goes to where it last saw him, and at last no farther; a blow and it counts anew.
func _check_losses() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var middle: Vector2 = Arena.spawn_feet(room.get_center())
	var ps: Array[Player] = [_player(d, middle)]
	var h: HereticSim = a.spawn_heretic(middle + Vector2(40, 0), &"knife")
	h.march_by = room.get_center()
	h.post = room.get_center()
	for n: int in range(1, 2 * Config.AMBUSH_LOSSES + 1):
		h.march = PackedVector2Array([middle + Vector2(-32, 0)])
		h.seeking = n > Config.AMBUSH_LOSSES
		h.home = middle + Vector2(0, -30)
		h.has_target = true
		h.seen_at = middle + Vector2(0, 16)
		h.look_now = false
		h.blind_ticks = 0
		a._step_heretic(h, [] as Array[Player])
		check_eq(h.losses, n, "lost once more")
		if n < Config.AMBUSH_LOSSES:
			check(h.march[-1] == middle + Vector2(-32, 0) and h.blind_ticks == Config.AMBUSH_BLIND_TICKS and not h.seeking, "the %d. time: on with its march" % n)
		elif n < 2 * Config.AMBUSH_LOSSES:
			check(h.march[-1] == h.seen_at and h.blind_ticks == Config.AMBUSH_SEEK_TICKS and h.seeking, "the %d. time: to where it saw him" % n)
		else:
			check(h.march.is_empty() and h.home == h.pos and not h.seeking and h.post.x < 0, "the %d. time: no farther" % n)
	ps[0].sim_position = h.pos + Vector2(10, 0)
	h.cooldown = 0
	for t: int in 60:
		a._step_heretic(h, ps)
		if h.state == HereticSim.State.ATTACK:
			break
	check(h.state == HereticSim.State.ATTACK and h.losses == 0, "a blow: anew")
	# hit from hiding twice a second it looks up, has him for some ticks and loses him: no more than one of those a second counts; seen by itself on its
	# march, or from its place in the room, every one
	h.kind = &"knife"
	ps[0].sim_position = middle
	var none: Array[Player] = []
	for how: String in ["hit from hiding", "seen on its march", "seen from its place"]:
		var hit: bool = how == "hit from hiding"
		h.post = room.get_center()
		h.home = middle + Vector2(40, 0)
		h.seeking = false
		h.blind_ticks = 0
		h.march.clear()
		h.pos = middle + Vector2(40, 0)
		h.state = HereticSim.State.CHASE
		h.has_target = false
		h.losses = 0
		h.lost_at = h.clock - Config.AMBUSH_BLIND_TICKS
		h.cooldown = 1000
		var counted: PackedInt32Array = []
		for t: int in 90:
			if how != "seen from its place":
				h.march = PackedVector2Array([middle + Vector2(-32, 0)])
				h.blind_ticks = 100 if hit and not h.has_target else 0
			h.look_now = t % 30 == 0
			var had: int = h.losses
			a._step_heretic(h, ps if t % 30 < 4 else none)
			if h.losses > had:
				counted.append(t)
		check(counted == (PackedInt32Array([4, 64]) if hit else PackedInt32Array([4, 34, 64])), "%s: the losses that count: %s" % [how, counted])
	# one just come, hit from hiding on its blind walk: what it loses in its first second does not count
	var fresh: HereticSim = a.spawn_heretic(middle + Vector2(40, 0), &"knife")
	fresh.march = PackedVector2Array([middle + Vector2(-32, 0)])
	fresh.march_by = room.get_center()
	fresh.blind_ticks = 100
	fresh.look_now = true
	a._step_heretic(fresh, ps)
	a._step_heretic(fresh, none)
	check(fresh.stirred and not fresh.has_target and fresh.losses == 0, "one just come: its first loss does not count (%d)" % fresh.losses)
	h.losses = 2
	h.kind = &"crossbow"
	a._start_attack(h, Vector2.RIGHT)
	check_eq(h.losses, 0, "a shot too")


## Where it last saw him is where he was then, and there it goes by the shortest way, not by the room; with nobody there it goes back to its own
## place, by the wave's middle, and is as any other once there. So does one that struck him on the way and lost him again.
func _check_sought_in_vain() -> void:
	var d: WorldData = DungeonGen.build(1, DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var a: Arena = _arena(d)
	var room: Rect2i = a.ambush.places[0].floor
	var none: Array[Player] = []
	var p: Player = _player(d, Arena.spawn_feet(room.get_center()))
	var ps: Array[Player] = [p]
	K.ticks(a, ps, Config.AMBUSH_WARN_TICKS + 2)
	var h: HereticSim = a.ambush.came[2] if a.ambush.came.size() > 2 else null  # the first one's place is the middle itself, the second is a root
	if not check(h != null and h.march_by == room.get_center() and h.post == a.ambush._place_of(a, room, 2) and h.post != h.march_by, "it knows the wave's middle and its own place"):
		return
	a.heretics = [h]
	for struck: bool in [false, true]:
		var away: Vector2i = Ambush._ways_in(a, none, room, room.get_center(), 60)[-1]
		var by: Vector2i = away
		for step: Vector2i in DungeonGen.STEPS:
			if Movement.can_stand(d, Arena.spawn_feet(away + step * 2)) and Movement.can_stand(d, Arena.spawn_feet(away + step)):
				by = away + step * 2
		check(by != away and not Combat.line_clear(d, Combat.body_point(Arena.spawn_feet(by)), Combat.body_point(Arena.spawn_feet(h.post))), "setup: open ground outside, walls between")
		h.pos = Arena.spawn_feet(away)
		h.home = h.pos
		h.state = HereticSim.State.CHASE
		h.march = PackedVector2Array([WayMap.middle_of(h.post)])
		h.astray = false
		h.blind_ticks = 0
		h.losses = Config.AMBUSH_LOSSES - 1
		h.look_now = true
		h.cooldown = 1000
		p.sim_position = Arena.spawn_feet(by)
		a._step_heretic(h, ps)
		check(h.has_target and h.seen_at == p.sim_position, "it sees him, and knows where")
		a._step_heretic(h, none)
		check(h.seeking and Aim.feet_cell(h.march[-1]) == by, "lost: there")
		if struck:
			h.has_target = true  # as if it had: a blow, and the eyes for him open that
			h.losses = 0
			h.blind_ticks = 0
			a._step_heretic(h, none)
			check(not h.seeking and h.losses == 1 and Aim.feet_cell(h.march[-1]) == h.post and h.blind_ticks == Config.AMBUSH_BLIND_TICKS, "it struck and lost him: on to the room")
		var there: bool = false
		var home: bool = false
		var farthest: float = 0.0
		var blind: int = -1  # as it turns back
		for t: int in 60 * 60:
			a._step_heretic(h, none)
			a._grow_way_maps()
			if not h.seeking and blind < 0:
				blind = h.blind_ticks
			if h.seeking:
				farthest = maxf(farthest, h.pos.distance_to(p.sim_position))
			there = there or Aim.feet_cell(h.pos) == by
			home = not h.seeking and h.march.is_empty()
			if home:
				break
		check(struck or there and farthest <= 3.0 * Config.TILE, "straight to where it saw him (%s, %.0f px off at most)" % [there, farthest])
		check(struck or blind == 0, "on its way back it looks about it (blind for %d)" % blind)
		check(home and Aim.feet_cell(h.pos) == h.post, "nobody there: back in its own place %s (%s)" % [h.post, Aim.feet_cell(h.pos)])
	_check_home(a, p, h)
	# one of no room (none has a march yet but the waves) stays where it looked
	h.post = Vector2i(-1, -1)
	h.pos = p.sim_position
	h.seeking = true
	h.march.clear()
	a._step_heretic(h, none)
	check(not h.seeking and h.march.is_empty(), "of no room: it stays")


## There and back with walls in the straight way both times, on eyes that are open: it goes all the way there, and home by the wave's middle. Lost
## where it looks, that counts too.
func _check_sought_round_walls() -> void:
	var d: WorldData = DungeonGen.build(1, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	var a: Arena = _arena(d)
	var post: Vector2i = Vector2i(37, 36)
	a.ambush.setup([_room_of(d, post)])
	var room: Rect2i = a.ambush.places[0].floor
	var none: Array[Player] = []
	var spot: Vector2i = Vector2i(51, 28)
	check(room.has_point(post) and not Movement.is_blocked(d, post) and not Movement.is_blocked(d, spot), "setup: its place in the room %s, and one far off" % room)
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(post), &"knife")
	h.march_by = room.get_center()
	h.post = post
	h.seen_at = Arena.spawn_feet(spot)
	h.losses = Config.AMBUSH_LOSSES
	a._seek(h)
	h.blind_ticks = 0
	var there: bool = false
	var ticks: int = 0
	while (h.seeking or not h.march.is_empty()) and ticks < 60 * 60:
		a._step_heretic(h, none)
		a._grow_way_maps()
		there = there or Aim.feet_cell(h.pos) == spot
		ticks += 1
	check(there and Aim.feet_cell(h.pos) == post, "there (%s) and back in its place %s: %s" % [there, post, Aim.feet_cell(h.pos)])
	h.seeking = true
	h.losses = 0
	h.has_target = true
	h.look_now = false
	a._step_heretic(h, none)
	check_eq(h.losses, 1, "seen and lost where it looked")


## Drawn off a little by somebody who shows himself and is gone, one of the wave goes back to its place; the third time in a row it goes to look for him
## first. One of no room makes where it lost him its home, as ever.
func _check_home(a: Arena, p: Player, h: HereticSim) -> void:
	var none: Array[Player] = []
	var post: Vector2i = h.post
	var at: Vector2 = WayMap.middle_of(post)
	var off: Vector2 = Vector2.ZERO
	for i: int in 16:
		var v: Vector2 = Vector2(80, 0).rotated(TAU * i / 16.0)
		if off == Vector2.ZERO and Movement.can_stand(a.data, at + v) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(at + v)):
			off = v
	check(off != Vector2.ZERO, "setup: open ground by its place")
	var draw: Callable = func() -> void:
		p.sim_position = at + off
		h.look_now = true
		for t: int in 20:
			a._step_heretic(h, [p] as Array[Player])
		for t: int in 60:
			a._step_heretic(h, none)
	for posted: bool in [false, true]:
		h.post = post if posted else Vector2i(-1, -1)
		h.pos = at
		h.home = at
		h.losses = 0
		h.state = HereticSim.State.IDLE
		h.march.clear()
		h.cooldown = 1000000
		for turn: int in 2:
			draw.call()
		if not posted:
			check(h.pos.distance_to(at) > 20.0 and h.losses == 0, "one of no room, drawn off twice: %.0f px off" % h.pos.distance_to(at))
	check(h.pos.distance_to(at) <= Config.HERETIC_HOME_IDLE_PX and h.losses == 2 and not h.seeking, "drawn off twice: back in its place (%.1f px)" % h.pos.distance_to(at))
	draw.call()
	check(h.seeking and h.march[-1] == at + off, "a third time: to where it saw him")
	for t: int in 60 * 60:
		a._step_heretic(h, none)
		a._grow_way_maps()
		if not h.seeking and h.march.is_empty():
			break
	check(Aim.feet_cell(h.pos) == post, "nobody there: back in its place")
	h.pos = at
	h.home = at
	for turn: int in 20:
		h.losses = 0
		draw.call()
	check(h.home == at and h.pos.distance_to(at) <= Config.HERETIC_HOME_IDLE_PX, "twenty times: its place has not moved (%.1f px)" % h.home.distance_to(at))
	# with no way back to it, it stays where it is held up
	h.home = at + off * 100.0
	h.state = HereticSim.State.RETURN
	for t: int in 60 * 60:
		a._step_heretic(h, none)
	check(h.state == HereticSim.State.IDLE and h.home == h.pos, "no way back: there")


## The maps of all who wait look at no more than MARCH_MAP_STEP tiles a tick together; one is made anew once the terrain is another, and with the last
## player they go.
func _check_maps() -> void:
	var d: WorldData = DungeonGen.build(1, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var a: Arena = _arena(d)
	var none: Array[Player] = []
	var ends: Array[Vector2i] = [a.ambush.places[0].floor.get_center(), a.ambush.places[1].floor.get_center(), a.ambush.places[0].floor.position]
	var hs: Array[HereticSim] = []
	for end: Vector2i in ends:
		var h: HereticSim = a.spawn_heretic(DungeonGen.arrival_point(d), &"knife")
		h.march = PackedVector2Array([WayMap.middle_of(end)])
		h.march_by = end
		a._march_on(h)
		hs.append(h)
	var most: int = 0
	var ticks: int = 0
	while hs.any(func(h: HereticSim) -> bool: return h.astray) and ticks < 200:
		var before: int = 0
		for m: WayMap in a._way_maps.values():
			before += m._i
		for h: HereticSim in hs:
			a._way_back(h) if h.astray else true
		a._grow_way_maps()
		var after: int = 0
		for m: WayMap in a._way_maps.values():
			after += m._i
		most = maxi(most, after - before)
		ticks += 1
	check(a._way_maps.size() == 3 and most == Config.MARCH_MAP_STEP and ticks < 100, "three maps, %d tiles a tick at most, all found after %d ticks" % [most, ticks])
	var old: WayMap = a._way_maps[ends[0]]
	a._grow_way_maps()
	a._march_on(hs[0])
	a._way_back(hs[0])
	check(a._way_maps[ends[0]] == old, "the terrain as it was: the same map")
	a._grow_way_maps()
	a._grow_way_maps()
	_wall_up(d, a.ambush.places[0].floor)
	a._march_on(hs[0])
	for t: int in 100:
		if hs[0].astray:
			a._way_back(hs[0])
			a._grow_way_maps()
	check(a._way_maps[ends[0]] != old and hs[0].march.is_empty(), "walled up since: another, and no way")
	a.on_emptied()
	check(a._way_maps.is_empty(), "the last player gone: none")


## A hit opens the eyes of one that walks on blind; and it knows who sprang it, from farther than it sees.
func _check_eyes() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var middle: Vector2 = Arena.spawn_feet(a.ambush.places[0].floor.get_center())
	var ps: Array[Player] = [_player(d, middle)]
	var h: HereticSim = a.spawn_heretic(middle + Vector2(Config.AMBUSH_CLOSE_PX + 12.0, 0), &"flagellant")
	h.march = PackedVector2Array([h.pos + Vector2(48, 0)])
	h.blind_ticks = 1000
	h.look_now = false
	a._step_heretic(h, ps)
	check(not h.has_target, "setup: blind")
	a.hit_heretic(h, 1, ps[0].get_instance_id())
	for t: int in 60:
		a._step_heretic(h, ps)
	check(h.has_target, "hit, it turns on him")
	# and goes for him, from where it cannot reach him at once
	var off: Vector2 = Vector2.ZERO
	for i: int in 32:
		var v: Vector2 = Vector2(60, 0).rotated(TAU * i / 32.0)
		if off == Vector2.ZERO and Movement.can_stand(d, middle + v) and Combat.line_clear(d, Combat.body_point(middle), Combat.body_point(middle + v)):
			off = v
	a.heretics.clear()
	h = a.spawn_heretic(middle, &"knife")
	h.march = PackedVector2Array([middle - off])
	h.blind_ticks = Config.AMBUSH_SEEK_TICKS
	h.look_now = false
	ps[0].sim_position = middle + off
	a.hit_heretic(h, 1, ps[0].get_instance_id())
	for t: int in 90:
		a._step_heretic(h, ps)
	check(off != Vector2.ZERO and h.pos.distance_to(ps[0].sim_position) < 30.0, "hit from farther off it comes for him (%.0f px)" % h.pos.distance_to(ps[0].sim_position))
	ps[0].sim_position = middle
	a.heretics.clear()
	ps.append(_player(d, middle + Vector2(16, 0)))
	K.ticks(a, ps, 1)
	var who: int = a.ambush.after
	check(who == ps[0].get_instance_id(), "setup: the first sprang it")
	K.ticks(a, ps, Config.AMBUSH_WARN_TICKS + 1)
	check(a.ambush.came.size() == 1 and a.ambush.came[0].alert_by == who and a.ambush.came[0].alert_ticks > 0, "it comes for who sprang it")


## Sprung again, one counts only its own; what kept the last one's out for a while does not count for this one, nor what came before a way was open
## again. They do not all come by the one nearest place.
func _check_again() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = _arena(d)
	var middle: Vector2i = a.ambush.places[0].floor.get_center()
	var ps: Array[Player] = [_player(d, Arena.spawn_feet(middle))]
	var from: Dictionary[Vector2i, bool] = {}
	for n: int in 12:
		var old: HereticSim = a.spawn_heretic(Arena.spawn_feet(middle), &"knife")
		a.ambush.came = [old]
		a.ambush.shut_out = 2
		a.ambush.places[0].rest = 0
		a.ambush._spring(a, ps, a.ambush.places[0], ps[0])
		check(a.ambush.came.is_empty() and a.ambush.shut_out == 0, "anew")
		a.ambush.shut_out = 1
		a.heretics.clear()
		a.ambush._send(a, ps)
		check(a.ambush.shut_out == 0 and a.ambush.came.size() == 1, "a way in: counted anew")
		from[Aim.feet_cell(a.ambush.came[0].pos)] = true
		a.ambush.emptied()
		a.elite_rest = 0
	check(from.size() > 1, "from more than one place (%d)" % from.size())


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
	main._physics_process(1.0 / 60.0)
	check(a.ambush.beaten == 1 and main.hud._note_texts.count(NamesKo.AMBUSH_BEATEN) == 1, "the last one down: said (%d, %s)" % [a.ambush.beaten, main.hud._note_texts])
	main.hud._note_texts.clear()
	main._on_told(NetProtocol.Note.AMBUSHED, Walls.NO_CELL, 0, Config.MAP_DUNGEON)
	check(main.hud._note_texts == PackedStringArray([NamesKo.AMBUSHED]), "a session's word (NetSession.told) is said the same way: %s" % [main.hud._note_texts])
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


## Drawn off into a dead end, a wall between it and its room: one of a wave comes home round it; walled in, it stays where that leaves it and does not
## try again for good; any other foe stops at the wall as ever.
func _check_round_home() -> void:
	for how: String in ["round", "shut", "no wave's"]:
		var d: WorldData = C.open_world(Vector2i(40, 24))
		for y: int in range(6, 19):
			C.wall(d, Vector2i(20, y))
		if how == "shut":
			for y: int in 24:
				C.wall(d, Vector2i(20, y))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(24, 12)), HereticSim.HOUND)
		h.home = C.feet(Vector2i(12, 12))
		h.post = Vector2i(12, 12) if how != "no wave's" else Vector2i(-1, -1)
		var p: Player = Player.new()
		p.setup(d, "paladin", C.feet(Vector2i(38, 22)))
		p.vitals.hp = 0
		add_node(p)
		var ps: Array[Player] = [p]
		K.ticks(a, ps, 900)
		var at: Vector2 = h.pos
		check((Aim.feet_cell(at) == Vector2i(12, 12)) == (how == "round"), "%s: after a while it stands on %s" % [how, Aim.feet_cell(at)])
		K.ticks(a, ps, 300)
		check(h.pos == at and h.state == HereticSim.State.IDLE and h.march.is_empty(), "%s: and there it rests" % how)
