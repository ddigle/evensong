extends "res://tests/base_test.gd"
## Config.FOES_BREAK_ROCK (docs/design/foes.md "적이 바위를 친다"): the rock a flagellant runs into comes down, and the one nearest to a bloated one that
## bursts; what is in it lies there; what stays; somebody digging there, the ways and the loose roof; and the same ground at a host's guest.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const MiningTest := preload("res://tests/test_mining.gd")
const NetMapsTest := preload("res://tests/test_net_maps.gd")
const WALL := WorldData.Layer.WALL


func run() -> Array[String]:
	Mining.crystals_on = false
	_check_run()
	_check_burst()
	_check_stays()
	_check_boss_room()
	_check_buried()
	_check_full()
	_check_dug()
	_check_ways()
	_check_roof()
	await _check_session()
	Mining.crystals_on = true
	return failures


## A hall of 20 x 9 tiles in the rock, its floor from (5, 5).
static func _hall(map: int = Config.MAP_DUNGEON) -> WorldData:
	var d: WorldData = MiningTest._cave(Vector2i(30, 20), [Rect2i(5, 5, 20, 9)])
	d.map_id = map
	return d


static func _walls(d: WorldData) -> PackedByteArray:
	return d.layers[WALL].duplicate()


## The tiles whose rock is gone since `was`.
static func _gone(d: WorldData, was: PackedByteArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in was.size():
		if was[i] != 0 and d.layers[WALL][i] == 0:
			out.append(Vector2i(i % d.size.x, i / d.size.x))
	return out


static func _steps(a: Arena, ps: Array[Player], n: int) -> void:
	for i: int in n:
		for e: EditLog.WorldEdit in a.step(ps):
			EditLog.apply_to_data(a.data, e)


static func _lies(d: WorldData) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: int in d.drops:
		out.append(d.drops[id].item)
	return out


## What lies there lies on floor somebody can walk to.
func _on_floor(d: WorldData, what: String) -> void:
	for id: int in d.drops:
		var at: Vector2i = d.drops[id].pos / Config.TILE
		check(not Movement.is_blocked(d, at), "%s: it lies on the floor (%s)" % [what, at])


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	add_node(p)
	p.setup(d, "miner", at)
	return p


## One of `kind` at `from` runs at somebody who stood `way` off and is gone by then: [what came down, it, he].
func _run(d: WorldData, from: Vector2i, way: Vector2i, kind: StringName = HereticSim.FLAGELLANT) -> Array:
	var was: PackedByteArray = _walls(d)
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(from), kind)
	var p: Player = _player(d, h.pos + Vector2(way * 24))
	var ps: Array[Player] = [p]
	_steps(a, ps, 2)
	check(h.telegraphing(), "setup: it crouches (%s from %s)" % [kind, from])
	p.sim_position = C.feet(Vector2i(15, 9))
	while h.telegraphing():
		_steps(a, ps, 1)
	while a.stat("charge_walls") == 0 and h.state == HereticSim.State.ATTACK:
		_steps(a, ps, 1)
	check_eq(a.stat("charge_walls"), 1, "setup: it ran into the wall (%s %s)" % [kind, way])
	return [_gone(d, was), h, p]


func _check_run() -> void:
	# The row its feet are on, and to the north the rock whose face stopped it.
	for row: Array in [[Vector2i(7, 9), Vector2i.LEFT, Vector2i(4, 9)], [Vector2i(22, 9), Vector2i.RIGHT, Vector2i(25, 9)],
			[Vector2i(10, 8), Vector2i.UP, Vector2i(10, 4)], [Vector2i(10, 11), Vector2i.DOWN, Vector2i(10, 14)]]:
		var d: WorldData = _hall()
		d.collection = Collection.new()
		var from: Vector2i = row[0]
		var way: Vector2i = row[1]
		var got: Array = _run(d, from, way)
		var h: HereticSim = got[1]
		var p: Player = got[2]
		check_eq(got[0], [row[2]] as Array[Vector2i], "running %s it brings down the rock it ran into at once, no other" % way)
		check_eq(_lies(d), [Config.MINED_ROCK_ITEM] as Array[StringName], "its stone lies there (%s)" % way)
		_on_floor(d, "%s" % way)
		check(h.stunned(), "and it is stunned as ever (%s)" % way)
		check(p.inventory.count_of(Config.MINED_ROCK_ITEM) == 0 and var_to_str(d.collection.counts) == var_to_str(Collection.new().counts), "nobody dug it (%s)" % way)
	var dog: Array = _run(_hall(), Vector2i(7, 9), Vector2i.LEFT, HereticSim.HOUND)
	check_eq(dog[0], [] as Array[Vector2i], "a hound's leap brings nothing down")


## The arena of `d` with a bloated one killed at each of `at`, run to the tick they burst.
func _bursting(d: WorldData, at: Array[Vector2], boss: BossFight = null) -> Arena:
	var a: Arena = K.kind_arena(d)
	a.boss = boss
	for pos: Vector2 in at:
		a.hit_heretic(a.spawn_heretic(pos, HereticSim.BLOATED), 999)
	for i: int in 200:
		if a.stat("bodies_burst") == at.size():
			break
		_steps(a, [] as Array[Player], 1)
	check_eq(a.stat("bodies_burst"), at.size(), "setup: it burst")
	return a


## What comes down after bursts at `at`.
func _burst(d: WorldData, at: Array[Vector2], boss: BossFight = null) -> Array[Vector2i]:
	var was: PackedByteArray = _walls(d)
	_steps(_bursting(d, at, boss), [] as Array[Player], Config.BURST_ROCK_TICKS + 2)
	return _gone(d, was)


func _check_burst() -> void:
	for row: Array in [[Vector2i(5, 9), Vector2i(4, 9)], [Vector2i(10, 6), Vector2i(10, 4)], [Vector2i(24, 9), Vector2i(25, 9)], [Vector2i(10, 13), Vector2i(10, 14)]]:
		var d: WorldData = _hall()
		var from: Vector2i = row[0]
		check_eq(_burst(d, [C.feet(from)]), [row[1]] as Array[Vector2i], "burst at %s: the nearest rock, no other" % from)
		check_eq(_lies(d), [Config.MINED_ROCK_ITEM] as Array[StringName], "its stone lies there")
		_on_floor(d, "burst at %s" % from)
	check_eq(_burst(_hall(), [C.feet(Vector2i(15, 9))]), [] as Array[Vector2i], "in the middle of the hall: none")
	var two: WorldData = _hall()
	check_eq(_burst(two, [C.feet(Vector2i(5, 9)), C.feet(Vector2i(24, 9))]).size(), 2, "two in one tick: one each")
	check_eq(_lies(two).size(), 2, "and both stones lie there")
	var late: WorldData = _hall()
	var was: PackedByteArray = _walls(late)
	var a: Arena = _bursting(late, [C.feet(Vector2i(5, 9))])
	_steps(a, [] as Array[Player], Config.BURST_ROCK_TICKS - 1)
	check(_gone(late, was).is_empty(), "not with the burst, which would hide it")
	_steps(a, [] as Array[Player], 1)
	check_eq(_gone(late, was).size(), 1, "but %d ticks after" % Config.BURST_ROCK_TICKS)
	var ore: WorldData = _hall(Config.MAP_DUNGEON2)
	ore.set_value(WorldData.Layer.ORE, Vector2i(4, 9), Walls.ORE_SILVER)
	check_eq(_burst(ore, [C.feet(Vector2i(5, 9))]), [Vector2i(4, 9)] as Array[Vector2i], "silver ore comes down too")
	check(_lies(ore) == ([Walls.ORE_ITEMS[Walls.ORE_SILVER]] as Array[StringName]) and ore.get_value(WorldData.Layer.ORE, Vector2i(4, 9)) == 0, "and lies there (%s)" % [_lies(ore)])


func _check_stays() -> void:
	var made: Dictionary[String, Callable] = {
		"iron": func(d: WorldData, c: Vector2i) -> void: d.set_value(WorldData.Layer.ORE, c, Walls.ORE_IRON),
		"bedrock": func(d: WorldData, c: Vector2i) -> void: d.set_value(WALL, c, Walls.pack(Walls.KIND_BEDROCK, 0)),
		"a built wall": func(d: WorldData, c: Vector2i) -> void: d.set_value(WALL, c, Walls.pack(Walls.KIND_STONE, 0)),
		"what a torch hangs on": func(d: WorldData, c: Vector2i) -> void: d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH)}
	for what: String in made:
		for burst: bool in [false, true] as Array[bool]:
			var d: WorldData = _hall()
			for y: int in range(3, 17):
				made[what].call(d, Vector2i(4, y))
				made[what].call(d, Vector2i(3, y))
			var fell: Array = _burst(d, [C.feet(Vector2i(5, 9))]) if burst else _run(d, Vector2i(7, 9), Vector2i.LEFT)[0]
			check(fell.is_empty() and d.drops.is_empty(), "%s stays (%s): %s" % [what, "a burst" if burst else "a run", fell])
	check_eq(_burst(_hall(Config.MAP_SURFACE), [C.feet(Vector2i(5, 9))]), [] as Array[Vector2i], "above ground none")


func _check_boss_room() -> void:
	var d: WorldData = _hall()
	var boss: BossFight = BossFight.new()
	boss.room = BossRoom.Layout.new()
	boss.room.room = Rect2i(5, 5, 6, 9)
	boss.room.walk = BossRoom.walk_of(boss.room.room)
	check_eq(_burst(d, [C.feet(Vector2i(5, 9))], boss), [] as Array[Vector2i], "a boss's room keeps its walls")
	check_eq(_burst(d, [C.feet(Vector2i(24, 9))], boss), [Vector2i(25, 9)] as Array[Vector2i], "away from it they fall")


## The room in the rock opens to who digs there, not to a fight beside it.
func _check_buried() -> void:
	var d: WorldData = DungeonGen.build(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	var at: Rect2i = BuriedRoom.site(d)
	var beside: Vector2 = BuriedRoom.stand_for_test(d)
	if not check(BuriedRoom.sealed(d), "setup: a buried room"):
		return
	var fell: Array[Vector2i] = _burst(d, [beside])
	check(BuriedRoom.sealed(d) and not fell.any(func(c: Vector2i) -> bool: return BuriedRoom.touches(at, c)), "a burst beside the buried room leaves it shut (%s)" % [fell])
	EditLog.apply_to_data(d, EditLog.WorldEdit.new(WALL, QuietRooms.of(d.world_seed, d.size, d.map_id).buried_ore, 0))
	check_eq(_burst(d, [beside]).size(), 1, "once somebody has dug there, the rock round it falls like any")


func _check_full() -> void:
	var d: WorldData = _hall()
	while d.drops.size() < Config.MAX_DROPS:
		K._put_drop(d)
	check_eq(_burst(d, [C.feet(Vector2i(5, 9))]), [Vector2i(4, 9)] as Array[Vector2i], "the ground full: it falls all the same")
	check(d.drops.size() <= Config.MAX_DROPS and WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d)) != null, "and no more lies than may (%d)" % d.drops.size())


## Somebody digs at the very rock: his cracks do not save it, and if he has it down first it does not fall twice.
func _check_dug() -> void:
	for first: bool in [false, true] as Array[bool]:
		var d: WorldData = _hall()
		var rock: Vector2i = Vector2i(4, 9)
		var p: Player = _player(d, C.feet(Vector2i(5, 9)))
		d.set_value(WALL, rock, Walls.pack(Walls.KIND_ROCK, Walls.max_hits(d, rock) - (1 if first else 3)))
		var a: Arena = _bursting(d, [C.feet(Vector2i(5, 9))])
		MiningTest._apply(d, Mining.strike(d, p.sim_position, "paladin", p.inventory, rock))
		_steps(a, [] as Array[Player], Config.BURST_ROCK_TICKS + 2)
		check_eq(Walls.is_wall(d, rock), false, "down either way")
		check_eq(a.stat("rock_felled"), 0 if first else 1, "by %s" % ("him" if first else "the burst"))
		check_eq(p.inventory.count_of(Config.MINED_ROCK_ITEM) + d.drops.size(), 1, "one stone of it")
		check_eq(Mining.strike(d, p.sim_position, "paladin", p.inventory, rock).hit, [rock + Vector2i.UP] as Array[Vector2i], "his next swing is at the rock over it, whose face is there now")


## A wall between two halls comes down: after one burst the rock over the hole still has its face in it, after the next there is a way through; and the spawn
## tiles are made anew.
func _check_ways() -> void:
	var d: WorldData = MiningTest._cave(Vector2i(30, 20), [Rect2i(5, 5, 8, 9), Rect2i(14, 5, 8, 9)])
	for fell: Vector2i in [Vector2i(13, 9), Vector2i(13, 8)] as Array[Vector2i]:
		check(_way(d).is_empty(), "no way yet")
		check_eq(_burst(d, [C.feet(Vector2i(12, 9))]), [fell] as Array[Vector2i], "the wall between")
	check(_way(d).size() > 0, "then there is a way through")
	var a: Arena = _bursting(d, [C.feet(Vector2i(12, 7))])
	var were: int = a.stat("terrain_synced")
	_steps(a, [] as Array[Player], Config.BURST_ROCK_TICKS + 2)
	check(a.stat("rock_felled") == 1 and a.stat("terrain_synced") > were, "the arena goes by the new ground")


static func _way(d: WorldData) -> PackedVector2Array:
	var map: WayMap = WayMap.new(Vector2i(18, 9), Arena.dungeon_terrain_key(d), null)
	while not map.done():
		map.grow(d, 1000)
	return map.way(d, C.feet(Vector2i(8, 9)), Vector2i(18, 9))


## Under a loose roof: the rock beside it falls and the roof hangs on; shaken, it falls as ever.
func _check_roof() -> void:
	var d: WorldData = DungeonGen.build(3, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
	var a: Arena = K.kind_arena(d)
	a.roof = LooseRoof.over(d)
	if not check(a.roof != null, "setup: a loose roof"):
		return
	var site: Vector2i = a.roof.places[0]
	for c: Vector2i in [site + Vector2i(2, 0), site + Vector2i(-2, 0), site + Vector2i(0, 2)] as Array[Vector2i]:
		if not Walls.is_wall(d, c) and not Walls.is_face(d, c):
			d.set_value(WALL, c, Walls.pack(Walls.KIND_ROCK, 0))
	var p: Player = _player(d, LooseRoof.middle(site))
	var ps: Array[Player] = [p]
	a.hit_heretic(a.spawn_heretic(C.feet(site), HereticSim.BLOATED), 999)
	_steps(a, ps, 120)
	check(a.stat("rock_felled") == 1 and a.roof.age(site) < 0 and LooseRoof.bare(d, site), "the rock beside falls, the roof hangs on")
	a.shake(LooseRoof.middle(site), 8.0, p.get_instance_id())
	_steps(a, ps, Config.ROOF_WARN_TICKS + 2)
	check_eq(a.stat("roof_falls"), 1, "shaken, it falls")


func _check_session() -> void:
	var rigs: NetMapsTest = NetMapsTest.new()
	rigs.tree = tree
	rigs._owned_nodes = _owned_nodes  # freed with this file's
	var r: NetMapsTest.HostRig = rigs._host_rig()
	await await_frames(1)
	var d: WorldData = r.dungeon.data
	var theirs: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	var at: Vector2i = Vector2i(-1, -1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	var boss_room: Rect2i = BossRoom.for_seed(d.world_seed, d.size).room.grow(8)
	for c: Vector2i in Arena.arrival_distances(d):
		if Walls.kind_at(d, c + Vector2i.LEFT) == Walls.KIND_ROCK and Walls.ore_at(d, c + Vector2i.LEFT) == Walls.ORE_NONE and not boss_room.has_point(c):
			at = c
			break
	if not check(at.x > 0, "setup: a floor tile beside rock"):
		return
	rigs._member(r, 100, "miner", Config.MAP_DUNGEON, at)
	r.s.take_for(100)
	var was: PackedByteArray = _walls(d)
	a.hit_heretic(a.spawn_heretic(C.feet(at), HereticSim.BLOATED), 999)
	for i: int in 120:
		r.host._step_arenas()
	check_eq(_gone(d, was).size(), 1, "a host's arena brings one down")
	var sent: int = 0
	for message: Array in r.s.take_for(100):
		if message[1] == "edit":
			var payload: PackedByteArray = message[2]
			var got: Array = EditLog.decode_one(payload)
			var e: EditLog.WorldEdit = got[1]
			if e.kind == EditLog.Kind.CELL and e.layer == WALL:
				var stood: int = theirs.get_value(WALL, e.cell)
				check(Debris3D.kind_of(stood, e.value) == Debris3D.Kind.BREAK and not SfxEars.edit_event(theirs, e, stood).is_empty(), "it is seen and heard to break on his screen, by that edit alone")
			sent += int(EditLog.apply_to_data(theirs, e))
	check(sent >= 2 and theirs.layers == d.layers and theirs.drops_bytes() == d.drops_bytes(), "and a guest has the same ground (%d edits)" % sent)
	var wall: EditLog.WorldEdit = EditLog.WorldEdit.new(WALL, at, 0)
	var shrine: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_SHRINE_BROKEN)
	check_eq(SessionHost._shrine_edits([wall, shrine] as Array[EditLog.WorldEdit]), [shrine] as Array[EditLog.WorldEdit], "the log tells a shrine from a rock")
