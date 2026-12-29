extends "res://tests/base_test.gd"
## The corrupted hounds of the surface's night (● gameplay-design §9 R116; Arena.hounds_by_night, Config.NIGHT_PACK_ONE_IN): from when to when they come,
## that a night has no more of them for it, that none is an elite, and that they are gone by day.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const NoSpawnTest := preload("res://tests/test_no_spawn.gd")

const TRIES: int = 2600

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_when()
	_check_share()
	_check_room()
	_check_day()
	_check_kept()
	for n: Node in _nodes:
		n.free()
	return failures


## The surface of a new world with its altar at `tier`, at `hour`; `ash`: the ash zones' spawn tiles too.
func _arena(tier: int, hour: String, ash: bool = true) -> Arena:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	var a: Arena = K.game_arena(d, K.pinned(hour))
	if not ash:
		a.spawn_cells.clear()
	return a


func _player(a: Arena) -> Array[Player]:
	var p: Player = Player.new()
	p.setup(a.data, "paladin", a.safe.center)
	_nodes.append(p)
	return [p]


## [tries, all that came, packs' hounds, elites among those, hounds alone] of `n` spawn tries with nobody left from the one before.
func _tries(a: Arena, n: int) -> PackedInt32Array:
	var ps: Array[Player] = _player(a)
	var out: PackedInt32Array = [n, 0, 0, 0, 0]
	for i: int in n:
		a.heretics.clear()
		a.elite_rest = 0
		a.try_spawn(ps)
		var hounds: int = 0
		for h: HereticSim in a.heretics:
			hounds += int(h.kind == HereticSim.HOUND)
			out[3] += int(h.kind == HereticSim.HOUND and h.elite)
		out[1] += a.heretics.size()
		out[2] += hounds
		out[4] += int(hounds == 1)
	return out


func _check_when() -> void:
	for row: Array in [[0, false, "night", false, "the second entrance sealed"], [1, false, "night", true, "open"], [2, false, "night", true, "the altar's second tier"],
			[1, true, "night", false, "the saint dead"], [1, false, "day", false, "by day"]]:
		var tier: int = row[0]
		var hour: String = row[2]
		var a: Arena = _arena(tier, hour)
		a.data.progress.boss2_defeated = row[1]
		var got: PackedInt32Array = _tries(a, 200)
		var they: bool = row[3]
		check(a.hounds_by_night() == they and (got[2] > 0) == they and got[1] > 100, "%s: hounds %s (%s)" % [row[4], they, got])
	var dungeon: Arena = K.game_arena(DungeonGen.generate(Config.DEFAULT_SEED), K.pinned("night"))
	dungeon.data.progress = WorldProgress.new()
	dungeon.data.progress.altar_tier = 1
	check(not dungeon.hounds_by_night(), "not in the dungeon")


## A pack is one spawn in NIGHT_PACK_ONE_IN, and as many tries pass after it as it had more than one: as many come in a night as without them.
func _check_share() -> void:
	for ash: bool in [true, false]:
		var with: PackedInt32Array = _tries(_arena(1, "night", ash), TRIES)
		var without: PackedInt32Array = _tries(_arena(0, "night", ash), TRIES)
		var what: String = "near the ash and away from it" if ash else "no ash left"
		check(absf(float(with[1]) / without[1] - 1.0) < 0.03, "%s: %d came in %d tries, without the packs %d" % [what, with[1], TRIES, without[1]])
		var share: float = float(with[2]) / with[1]
		check(share > 0.17 and share < 0.30, "%s: %.2f of them hounds (three in thirteen)" % [what, share])
		check(with[3] == 0 and with[4] <= with[2] / 30, "%s: none an elite, hardly one alone (%s)" % [what, with])


## Only with room for all three under the cap; the pack stands together.
func _check_room() -> void:
	var a: Arena = _arena(1, "night")
	var ps: Array[Player] = _player(a)
	while posmod(hash([a.kind_seed, a.next_id, 5]), Config.NIGHT_PACK_ONE_IN) != 0:
		a.next_id += 1
	var pack: int = a.next_id
	for left: int in [2, 3]:
		a.heretics.clear()
		a._pack_tries = 0
		a.next_id = 100000
		for i: int in a.cap() - left:
			a.spawn_heretic(Vector2(100, 100))
		a.next_id = pack
		a.elite_rest = 1000
		var first: HereticSim = a.try_spawn(ps)
		check(first != null and (first.kind == HereticSim.HOUND) == (left == 3) and a.alive_heretics() == (a.cap() if left == 3 else a.cap() - 1), "%d places left: %s, %d of %d" % [left, first.kind if first != null else &"", a.alive_heretics(), a.cap()])
		if left == 3 and first != null:
			var far: float = 0.0
			for h: HereticSim in a.heretics:
				if h.kind == HereticSim.HOUND:
					far = maxf(far, h.pos.distance_to(first.pos))
			check(far <= 3.0 * Config.TILE * sqrt(2.0) + 1.0, "together (%.0f px)" % far)
			check_eq(a.elite_rest, 1000, "the elites' rest is not theirs")
			a.heretics.clear()
			check(a.try_spawn(ps) == null and a.try_spawn(ps) == null and a.try_spawn(ps) != null, "the two tries after it stay out, the third does not")


## By day those out of sight leave, however few there are; one near a player or after him stays till then.
func _check_day() -> void:
	var a: Arena = _arena(1, "day")
	var ps: Array[Player] = _player(a)
	ps[0].sim_position = Vector2(300, 300)
	var near: HereticSim = a.spawn_heretic(Vector2(360, 300), HereticSim.HOUND)
	var far: HereticSim = a.spawn_heretic(Vector2(1200, 900), HereticSim.HOUND)
	var after: HereticSim = a.spawn_heretic(Vector2(1240, 900), HereticSim.HOUND)
	after.has_target = true
	var knife: HereticSim = a.spawn_heretic(Vector2(1200, 940))
	check_eq(a.leave_by_day(ps), 1, "by day one hound goes")
	check(a.heretics.has(near) and a.heretics.has(after) and a.heretics.has(knife) and not a.heretics.has(far), "the one nobody sees; under the cap no other")
	for i: int in a.cap():
		a.spawn_heretic(Vector2(1200 + 8 * i, 1000))
	a.spawn_heretic(Vector2(1100, 900), HereticSim.HOUND)
	a.leave_by_day(ps)
	check_eq(a.alive_heretics(), a.cap(), "with too many the others go down to the cap, no farther")


## The rest of a pack, which on the surface takes any free ground, stays out of the altar's light, a shelter and the lit stretch of the pilgrims' road,
## though its first one stands right beside.
func _check_kept() -> void:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.OAK)  # the road is a village's
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 1
	var a: Arena = K.game_arena(d, K.pinned("night"))
	a.road_on = true
	NoSpawnTest.light(d, PilgrimRoad.STRETCH)
	var lamp: Vector2i = PilgrimRoad.posts(d)[0].lamp
	var by_light: Array[Vector2i] = []
	var by_road: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			var feet: Vector2 = Arena.spawn_feet(c)
			if not a.spawn_ok(feet, [] as Array[Player]) or not Arena.terrain_can_stand(d, feet):
				continue
			if feet.distance_to(a.safe.center) < a.safe.radius + 2.0 * Config.TILE:
				by_light.append(c)
			if Vector2(c - lamp).length() < 9.0:
				by_road.append(c)
	_packs(a, by_light, "by the altar's light", func(feet: Vector2) -> bool: return not Combat.box_outside_light(d, a.safe, feet))
	_packs(a, by_road, "by the lit road", func(feet: Vector2) -> bool: return PilgrimRoad.guards(d, feet))
	# a shelter with an open door is none: its door shut, a first one inside gets nobody beside it
	for lit: bool in [false, true]:
		var room: WorldData = C.open_world(Vector2i(60, 40))
		room.map_id = Config.MAP_SURFACE
		var b: Arena = K.kind_arena(room)
		for y: int in range(10, 15):
			for x: int in range(9, 16):
				if not Rect2i(10, 11, 5, 3).has_point(Vector2i(x, y)):
					room.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
		room.set_value(WorldData.Layer.WALL, Vector2i(12, 14), Walls.pack(Walls.KIND_DOOR, 0))
		if lit:
			room.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 13), WorldData.PLACEABLE_LANTERN)
		var first: HereticSim = b.spawn_heretic(Arena.spawn_feet(Vector2i(13, 13)), HereticSim.HOUND)
		check_eq(b.spawn_pack(first, [] as Array[Player]), 0 if lit else 2, "in a closed room, lit: %s" % lit)


func _packs(a: Arena, from: Array[Vector2i], what: String, kept: Callable) -> void:
	var came: int = 0
	var beside: int = 0
	var wrong: int = 0
	for c: Vector2i in from:
		a.heretics.clear()
		came += a.spawn_pack(a.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND), [] as Array[Player])
		for r: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var near: bool = kept.call(Arena.spawn_feet(c + r))
			beside += int(near)
		for h: HereticSim in a.heretics:
			var inside: bool = kept.call(h.pos)
			wrong += int(inside)
	a.heretics.clear()
	check(beside > 0 and came > from.size() and wrong == 0, "%s: %d packs, %d came, %d places beside kept, %d in it" % [what, from.size(), came, beside, wrong])
