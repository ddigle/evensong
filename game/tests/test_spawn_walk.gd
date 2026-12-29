extends "res://tests/base_test.gd"
## The ground a spawn try goes by (Arena._leads_away) is walked once and kept (_ground_of): the same comes up as when every try walked it anew, in
## every dungeon, and it is walked again when a way opens or shuts, somebody is where none was walked to, or the world is another.

const K := preload("res://tests/test_kinds.gd")
const Saves := preload("res://tests/test_save_world.gd")

var _nodes: Array[Node] = []


## Every try walks anew, as it was.
class Walker:
	extends Arena

	func _leads_away(c: Vector2i, players: Array[Player], _within: Array[Dictionary]) -> bool:
		var none: Dictionary[Vector2i, bool] = {}
		var all: Dictionary[Vector2i, bool] = {}
		var any: bool = false
		for feet: Vector2 in [DungeonGen.arrival_point(data)] + players.map(func(p: Player) -> Vector2: return p.sim_position):
			var at: Vector2i = Aim.feet_cell(feet)
			if not all.has(at) and Building.reaches(data, at, none, {}, -1, {}, true):
				var seen: Dictionary[Vector2i, bool] = {}
				Building.reaches(data, at, none, seen, data.size.x + data.size.y, {}, true)
				all.merge(seen)
				any = true
		return all.has(c) if any else Building.reaches(data, c, none, {}, -1, {}, true)


func run() -> Array[String]:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
			_check_same(map, by.sizes[map])
			_check_again(map, by.sizes[map])
			_check_deep(map, by.sizes[map])
	_check_sorted()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## spawn_cells is in order on every map, on the surface with ash come and gone too, and a pack takes the tiles that are in it (looked up by halves).
func _check_sorted() -> void:
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED) if map == Config.MAP_SURFACE else DungeonGen.build(1, DungeonSet.OLD.sizes[map], map)[0]
		var a: Arena = K.game_arena(d, K.pinned("day"))
		_check_order(a, "map %d" % map)
		if map != Config.MAP_SURFACE:
			continue
		var near: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor()) + Vector2i(26, 0)
		var before: int = a.spawn_cells.size()
		var ash: Array[Vector2i] = []
		for x: int in 6:
			var c: Vector2i = near + Vector2i(x, -x)
			if not Purify.is_corrupted(d, c):
				ash.append(c)
				d.set_value(WorldData.Layer.CORRUPTION, c, 1)
		a.spread_added(ash)
		var most: int = a.spawn_cells.size()
		_check_order(a, "the surface, ash come")
		for c: Vector2i in ash.slice(0, 3):
			d.set_value(WorldData.Layer.CORRUPTION, c, 0)
		a.sync_world()
		_check_order(a, "the surface, some of it gone")
		check(not ash.is_empty() and most > before and a.spawn_cells.size() < most, "setup: %d tiles, then %d, then %d" % [before, most, a.spawn_cells.size()])


func _check_order(a: Arena, what: String) -> void:
	var sorted: Array[Vector2i] = a.spawn_cells.duplicate()
	sorted.sort()
	check(not sorted.is_empty() and a.spawn_cells == sorted, "%s: the spawn tiles are in order" % what)
	var none: Array[Player] = []
	var came: int = 0
	var off: int = 0
	var may: Callable = func(c: Vector2i) -> bool:  # R116: on the surface a pack takes any free ground
		return Arena.terrain_can_stand(a.data, Arena.spawn_feet(c)) if a.map_id == Config.MAP_SURFACE else sorted.has(c)
	for i: int in 12:
		a.heretics.clear()
		var lead: HereticSim = a.spawn_heretic(Arena.spawn_feet(sorted[i * (sorted.size() - 1) / 11]), HereticSim.HOUND)
		var room: int = 0
		var at: Vector2i = Aim.feet_cell(lead.pos)
		for y: int in range(-3, 4):
			for x: int in range(-3, 4):
				var c: Vector2i = at + Vector2i(x, y)
				var feet: Vector2 = Arena.spawn_feet(c)
				var free: bool = may.call(c)
				room += int(c != at and free and a.spawn_ok(feet, none) and Combat.line_clear(a.data, Combat.body_point(lead.pos), Combat.body_point(feet)))
		came += a.spawn_pack(lead, none)
		off += absi(a.heretics.size() - 1 - mini(room, lead.num_i("pack") - 1))
		for h: HereticSim in a.heretics:
			var stands: bool = may.call(Aim.feet_cell(h.pos))
			off += int(not stands)
	check(came > 0 and off == 0, "%s: a pack takes the tiles there are (%d came, %d wrong)" % [what, came, off])
	a.heretics.clear()


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


## Rooms walled off round one of them, doors opened, rock and walls broken, both going about: all that comes, its tick, kind and place.
func _come(a: Arena, map: int, size: Vector2i) -> Array:
	var d: WorldData = DungeonGen.build(2, size, map)[0]
	a.setup(d, 2)
	a.kinds_on = true
	a.spawning = true
	a.day = K.pinned("day")
	var ps: Array[Player] = [_player(d, DungeonGen.arrival_point(d)), _player(d, DungeonGen.arrival_point(d))]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var cells: Array[Vector2i] = a.spawn_cells.duplicate()
	var out: Array = []
	for t: int in 120:
		if t % 5 == 1:
			ps[rng.randi_range(0, 1)].sim_position = Arena.spawn_feet(cells[rng.randi_range(0, cells.size() - 1)])
		if t % 7 == 3:
			_wall_round(d, Aim.feet_cell(ps[0].sim_position))
		for i: int in 12:
			var w: Vector2i = Vector2i(rng.randi_range(2, size.x - 3), rng.randi_range(2, size.y - 3))
			match Walls.kind_at(d, w):
				Walls.KIND_DOOR:
					d.set_value(WorldData.Layer.WALL, w, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
				Walls.KIND_ROCK, Walls.KIND_STONE:
					if t % 3 == 0:
						d.set_value(WorldData.Layer.WALL, w, 0)
		a.sync_world()
		a.spawn_timer = a.spawn_interval() - 1
		var before: int = a.next_id
		a.step(ps)
		for h: HereticSim in a.heretics:
			if h.id >= before:
				out.append([t, h.id, h.kind, h.elite, h.pos])
		a.heretics.clear()
	out.append(a.stat("spawn_misses"))
	return out


func _wall_round(d: WorldData, c: Vector2i) -> void:
	for y: int in range(-3, 4):
		for x: int in range(-3, 4):
			var at: Vector2i = c + Vector2i(x, y)
			if maxi(absi(x), absi(y)) == 3 and d.in_bounds(at) and not Movement.is_blocked(d, at):
				d.set_value(WorldData.Layer.WALL, at, Walls.pack(Walls.KIND_DOOR if x == 0 or y == 0 else Walls.KIND_STONE, 0))


func _check_same(map: int, size: Vector2i) -> void:
	var kept: Arena = Arena.new()
	var now: Array = _come(kept, map, size)
	var was: Array = _come(Walker.new(), map, size)
	check(now.size() > 40 and now == was, "map %d %s: the same comes up at the same tick (%d and %d, %s misses)" % [map, size, now.size() - 1, was.size() - 1, now[-1]])
	check(kept.grounds_walked > 5, "map %d %s: with ways opened and shut meanwhile (%d walks)" % [map, size, kept.grounds_walked])


## The deep tiles are counted at the first tick somebody is there, not before the first try; again only once the terrain is another.
func _check_deep(map: int, size: Vector2i) -> void:
	var where: String = "map %d %s" % [map, size]
	var d: WorldData = DungeonGen.build(1, size, map)[0]
	var a: Arena = K.game_arena(d, K.pinned("day"))
	var ps: Array[Player] = [_player(d, DungeonGen.arrival_point(d))]
	a.step([] as Array[Player])
	check(a.stat("deep_built") == 0 and a.grounds_walked == 0, "%s: nobody there: not counted" % where)
	K.ticks(a, ps, 1)
	check(a.stat("deep_built") == 1 and a.grounds_walked == 0, "%s: he comes in: counted" % where)
	K.ticks(a, ps, 1)
	check(a.stat("deep_built") == 1 and a.grounds_walked == 1, "%s: the tick after, the ground walked" % where)
	K.ticks(a, ps, a.spawn_interval() + 5)
	a.idle_tick()
	K.ticks(a, ps, 2)
	check(a.stat("deep_built") == 1 and a.grounds_walked == 1 and a.stat("spawned") > 0, "%s: a try, out and in again: once in all (%d, %d)" % [where, a.stat("deep_built"), a.grounds_walked])
	var rocks: Array[Vector2i] = []
	for c: Vector2i in a.spawn_cells:
		if Walls.kind_at(d, c + Vector2i.DOWN) == Walls.KIND_ROCK:
			rocks.append(c + Vector2i.DOWN)
	a.idle_tick()
	d.set_value(WorldData.Layer.WALL, rocks[0], 0)
	K.ticks(a, ps, 2)
	check(a.stat("deep_built") == 2 and a.grounds_walked == 2, "%s: mined while nobody was there: as he comes in" % where)
	a.spawn_timer = 0
	d.set_value(WorldData.Layer.WALL, rocks[1], 0)
	K.ticks(a, ps, 5)
	check(a.stat("deep_built") == 2 and a.grounds_walked == 2, "%s: mined while he is there: not with every rock, before the next try" % where)


func _tries(a: Arena, ps: Array[Player], n: int = 6) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in n:
		a.heretics.clear()
		var h: HereticSim = a.try_spawn(ps)
		if h != null:
			out.append(Aim.feet_cell(h.pos))
	return out


func _check_again(map: int, size: Vector2i) -> void:
	var where: String = "map %d %s" % [map, size]
	var d: WorldData = DungeonGen.build(1, size, map)[0]
	var a: Arena = K.game_arena(d, K.pinned("day"))
	var p: Player = _player(d, DungeonGen.arrival_point(d))
	var ps: Array[Player] = [p]
	_tries(a, ps)
	check_eq(a.grounds_walked, 1, "%s: walked once for all the tries" % where)
	# a tile in the open, all round it free: what stands there cuts nothing off
	var open: Vector2i = Vector2i(-1, -1)
	var rock: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in a.spawn_cells:
		var free: bool = true
		for y: int in range(-1, 3):
			for x: int in range(-1, 2):
				free = free and not Movement.is_blocked(d, c + Vector2i(x, y))
		if open.x < 0 and free:
			open = c
		if rock.x < 0 and Walls.kind_at(d, c + Vector2i.DOWN) == Walls.KIND_ROCK:
			rock = c + Vector2i.DOWN
	if not check(open.x >= 0 and rock.x >= 0, "%s: setup: open ground and a rock" % where):
		return
	d.set_value(WorldData.Layer.WALL, rock, Walls.pack(Walls.KIND_ROCK, 1))
	_tries(a, ps)
	check_eq(a.grounds_walked, 1, "%s: a rock only cracked: not again" % where)
	var walks: int = 1
	for row: Array in [["a rock broken", rock, 0], ["a wall built", open, Walls.pack(Walls.KIND_STONE, 0)], ["a wall gone", open, 0], ["a door put up", open, Walls.pack(Walls.KIND_DOOR, 0)],
			["a door opened", open, Walls.pack(Walls.KIND_DOOR_OPEN, 0)], ["a door shut", open, Walls.pack(Walls.KIND_DOOR, 0)], ["a door gone", open, 0]]:
		var c: Vector2i = row[1]
		var v: int = row[2]
		d.set_value(WorldData.Layer.WALL, c, v)
		_tries(a, ps)
		walks += 1
		check_eq(a.grounds_walked, walks, "%s: %s: walked again, once" % [where, row[0]])
	d.blockers[open] = true  # a boss's pillar
	_tries(a, ps)
	check_eq(a.grounds_walked, walks + 1, "%s: a pillar: again" % where)
	d.blockers.erase(open)
	_tries(a, ps)
	walks += 2
	check_eq(a.grounds_walked, walks, "%s: it fell: again" % where)
	# a wing shut off: nobody comes up in it, till somebody is in it
	var cut: Array[Vector2i] = _shut_off(d, a)
	if not check(cut.size() > 0, "%s: setup: a part of the dungeon that can be shut off" % where):
		return
	a.sync_world()
	var in_cut: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cut:
		in_cut[c] = true
	check(_tries(a, ps, 200).all(func(c: Vector2i) -> bool: return not in_cut.has(c)), "%s: nobody comes up where nobody gets to" % where)
	check_eq(a.grounds_walked, walks + 1, "%s: a wing shut off: again" % where)
	p.sim_position = Arena.spawn_feet(cut[cut.size() / 2])
	var there: Array[Vector2i] = _tries(a, ps, 200)
	check(there.any(func(c: Vector2i) -> bool: return in_cut.has(c)), "%s: he is in it: there too" % where)
	check_eq(a.grounds_walked, walks + 2, "%s: he is where none was walked to: that one too" % where)
	p.sim_position = DungeonGen.arrival_point(d)
	check(_tries(a, ps, 200).all(func(c: Vector2i) -> bool: return not in_cut.has(c)), "%s: he left it: nobody there again" % where)
	p.sim_position = Arena.spawn_feet(cut[cut.size() / 2])
	_tries(a, ps)
	check_eq(a.grounds_walked, walks + 2, "%s: to and fro: both are kept" % where)
	# another world in the same arena
	var other: WorldData = DungeonGen.build(3, size, map)[0]
	a.setup(other, 3)
	a.kinds_on = true
	a.day = K.pinned("day")
	p.sim_position = DungeonGen.arrival_point(other)
	check(not _tries(a, ps).is_empty() and a.grounds_walked == 1, "%s: another world: its own ground" % where)


## Walls the deepest spawn tile's room off by one tile of the way to it: the tiles behind (none: no such tile).
func _shut_off(d: WorldData, a: Arena) -> Array[Vector2i]:
	var from: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
	var far: Array[Vector2i] = a.spawn_cells.duplicate()
	far.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return from[p] > from[q])
	for i: int in range(0, far.size(), 40):
		var c: Vector2i = far[i]
		var seen: Dictionary[Vector2i, bool] = {}
		var walls: Array[Vector2i] = []
		for r: int in range(7, 12):
			walls.clear()
			for y: int in range(-r, r + 1):
				for x: int in range(-r, r + 1):
					var at: Vector2i = c + Vector2i(x, y)
					if maxi(absi(x), absi(y)) == r and d.in_bounds(at) and not Movement.is_blocked(d, at):
						walls.append(at)
			if walls.is_empty() or walls.has(Aim.feet_cell(DungeonGen.arrival_point(d))):
				continue
			var kept: PackedByteArray = d.layers[WorldData.Layer.WALL].duplicate()
			for at: Vector2i in walls:
				d.set_value(WorldData.Layer.WALL, at, Walls.pack(Walls.KIND_STONE, 0))
			Building.reaches(d, c, {}, seen, d.size.x + d.size.y, {}, true)
			var in_it: Array[Vector2i] = []
			for at: Vector2i in seen:
				if a.spawn_cells.has(at) and Building.reaches(d, at, {}, {}, -1, {}, true):
					in_it.append(at)
			if in_it.size() > 20 and not seen.has(Aim.feet_cell(DungeonGen.arrival_point(d))):
				return in_it
			d.layers[WorldData.Layer.WALL] = kept
			d.layers_changed()
	return []


## The real game: down, up and down again, a wall put up meanwhile; and the world read from its file.
func _check_main() -> void:
	var dir: String = OS.get_user_data_dir().path_join("test_spawn_walk")
	var built: PackedByteArray = []
	Saves._remove_dir(dir)
	for again: bool in [false, true]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--world=Walk", "--seed=1", "--save-dir=" + dir]))
		add_node(main)
		main.set_physics_process(false)
		await await_frames(1)
		main.player.local_input = false
		main.travel(Config.MAP_DUNGEON)
		var a: Arena = main.arenas[Config.MAP_DUNGEON]
		var ps: Array[Player] = [main.player]
		check(a.grounds_walked == 0 and not _tries(a, ps).is_empty() and a.grounds_walked == 1, "%s: walked at the first try" % ("read from its file" if again else "new"))
		if not again:
			main.travel(Config.MAP_SURFACE)
			main.travel(Config.MAP_DUNGEON)
			_tries(a, ps)
			check_eq(a.grounds_walked, 1, "up and down, nothing changed: kept")
			main.travel(Config.MAP_SURFACE)
			check(a.data.set_value(WorldData.Layer.WALL, a.spawn_cells[a.spawn_cells.size() / 2], Walls.pack(Walls.KIND_STONE, 0)), "setup: a wall")
			main.travel(Config.MAP_DUNGEON)
			_tries(a, ps)
			check_eq(a.grounds_walked, 2, "a wall put up while he was away: again")
			check(main.save_now("test"), "saved")
			built = a.data.layers[WorldData.Layer.WALL].duplicate()
		else:
			check(a.data.layers[WorldData.Layer.WALL] == built, "with the wall put up")
		main.get_parent().remove_child(main)
		main.free()
	Saves._remove_dir(dir)
