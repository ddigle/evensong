extends "res://tests/base_test.gd"
## The second dungeon's sealed tomb (docs/design/foes.md, 발굴 5): where it lies, the two presses, who comes up and where, the packs, its end and
## reward, what becomes of it when its players leave, and the solo game's: put into a new and an old world, saved and opened in each of its states.

const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const TICK: float = 1.0 / 60.0

class Made:
	extends RefCounted
	var a: Arena
	var p: Player
	var ps: Array[Player]
	var heard: Array[int] = []

	## What its arena said since the last look (Arena.told).
	func heard_now() -> Array[int]:
		var out: Array[int] = heard.duplicate()
		heard.clear()
		return out

var _nodes: Array[Node] = []
var _dir: String = ""


## From the first of a pack to its last.
const LATE: int = Config.TOMB_STAGGER_TICKS * ((Config.TOMB_PACK - 1) / Config.TOMB_ABREAST)
## Tiles round the tomb where what it gave lies.
const TOMB_NEAR: int = 4


func run() -> Array[String]:
	_check_rooms()
	_check_spot()
	for s: int in [1, 2, 3, 4]:
		_check_opened(s)
	_check_packs()
	_check_apart()
	_check_round()
	_check_won()
	_check_full_ground()
	_check_left()
	_check_quiet()
	_check_party()
	_check_record()
	_check_holes()
	_check_built_over()
	_check_bytes()
	_dir = OS.get_temp_dir().path_join("evensong_test_tomb_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	await _check_main()
	await _check_saved()
	SaveWorldTest._remove_dir(_dir)
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## World `s`'s second dungeon with its tomb, its arena, and a player before the tomb.
func _made(s: int) -> Made:
	var d: WorldData = DungeonGen.build(s, DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	var rooms: Array[Rect2i] = QuietRooms.tombs(s, d.size, d.map_id)
	var at: Rect2i = Tomb.spot(d, rooms, [])
	_apply(d, Tomb.edits(at, WorldData.PLACEABLE_TOMB_SEALED))
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.tricks_on = true
	a.tomb = Tomb.new()
	a.tomb.setup(at, rooms)
	var p: Player = Player.new()
	p.setup(d, "paladin", _before(at))
	_nodes.append(p)
	var out: Made = Made.new()
	out.a = a
	out.p = p
	out.ps = [p]
	a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: out.heard.append(note))
	return out


static func _before(at: Rect2i) -> Vector2:
	return Arena.spawn_feet(Vector2i(at.position.x + 1, at.end.y))


static func _apply(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(d, e)


static func _value(d: WorldData, at: Rect2i) -> int:
	return d.get_value(WorldData.Layer.PLACEABLE, at.position)


## `n` ticks nobody is hurt in, the edits applied.
static func _run(a: Arena, players: Array[Player], n: int) -> void:
	for i: int in n:
		_apply(a.data, a.step(players))
		for p: Player in players:
			p.vitals.hp = Config.PLAYER_HP_MAX


static func _open(a: Arena, players: Array[Player]) -> void:
	_apply(a.data, a.tomb.press(a, players[0]))
	_run(a, players, Tomb.SURE_FROM_TICKS + 1)
	_apply(a.data, a.tomb.press(a, players[0]))


## Opened, and its first pack up.
func _up(s: int) -> Made:
	var made: Made = _made(s)
	_open(made.a, made.ps)
	_run(made.a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	check(_living(made.a, HereticSim.HOUND) == Config.TOMB_PACK and made.a.tomb.root == null, "seed %d: the first pack is up" % s)
	return made


## The first pack dead, the root up with the last.
func _rooted(s: int) -> Made:
	var made: Made = _up(s)
	while made.a.tomb.root == null and made.a.tomb._packs > 0:
		_kill(made.a, made.a.tomb.pack)
		_run(made.a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	check(made.a.tomb.root != null and made.a.tomb.root.alive() and _living(made.a, HereticSim.HOUND) == Config.TOMB_PACK, "seed %d: the root is up with the last pack" % s)
	return made


static func _living(a: Arena, kind: StringName) -> int:
	return a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.kind == kind).size()


## Roots it has sent up.
static func _tombs(a: Arena) -> int:
	return a.stats.get("tomb_roots", 0)


static func _kill(a: Arena, who: Array[HereticSim]) -> void:
	for h: HereticSim in who:
		if h.alive():
			a.hit_heretic(h, 9999)


func _check_rooms() -> void:
	var ends: int = 0
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		var size: Vector2i = by.sizes[Config.MAP_DUNGEON2]
		for s: int in range(1, 13):
			var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON2)
			var d: WorldData = built[0]
			var gen: DungeonGen.Layout = built[1]
			var rooms: Array[Rect2i] = QuietRooms.tombs(s, size, Config.MAP_DUNGEON2)
			if not check(not rooms.is_empty(), "seed %d %s: a room for it" % [s, size]):
				continue
			var taken: Array[Rect2i] = QuietRooms.ambushes(s, size, Config.MAP_DUNGEON2)
			taken.append(gen.rooms[gen.boss_room] if gen.boss_room >= 0 else BossRoom.choose(d, gen, s).room)
			taken.append(gen.rooms[gen.arrival_room])
			if gen.shrine_room >= 0:
				taken.append(gen.rooms[gen.shrine_room])
			var deep: Dictionary[Vector2i, bool] = K.game_arena(d, K.pinned("day")).deep_cells()
			for r: Rect2i in rooms:
				check(not taken.any(func(o: Rect2i) -> bool: return o.intersects(r)) and deep.has(r.get_center()), "seed %d %s: %s is nobody else's and deep in" % [s, size, r])
			var at: Rect2i = Tomb.spot(d, rooms, [])
			check(rooms[0].grow(-2).encloses(at) or rooms[0].size.x < Config.TOMB_ROOM_MIN.x or rooms[0].size.y < Config.TOMB_ROOM_MIN.y, "seed %d: two tiles round it (%s in %s)" % [s, at, rooms[0]])
			ends += int(QuietRooms._is_dead_end(d, gen, _index(gen, rooms[0]), Aim.feet_cell(DungeonGen.arrival_point(d))))
			var before: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
			_apply(d, Tomb.edits(at, WorldData.PLACEABLE_TOMB_SEALED))
			check_eq(Arena.arrival_distances(d).size(), before.size() - at.get_area(), "seed %d %s: every other tile is reached as before" % [s, size])
			check_eq(Tomb.on(d), at, "seed %d %s: found on the map" % [s, size])
	check(ends >= 12, "dead ends for the most part (%d of 24)" % ends)
	check(QuietRooms.tombs(1, DungeonSet.OLD.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON).is_empty(), "none in the first dungeon")


static func _index(gen: DungeonGen.Layout, floor: Rect2i) -> int:
	for i: int in gen.rooms.size():
		if gen.rooms[i].encloses(floor):
			return i
	return -1


func _check_spot() -> void:
	var size: Vector2i = DungeonSet.OLD.sizes[Config.MAP_DUNGEON2]
	var rooms: Array[Rect2i] = QuietRooms.tombs(2, size, Config.MAP_DUNGEON2)
	var first: Rect2i = Tomb.rect_in(rooms[0])
	var next: Rect2i = Tomb.rect_in(rooms[1])
	for what: String in ["torch beside it", "wall beside it", "somebody there", "a drop there", "a floor laid there"]:
		var d: WorldData = DungeonGen.build(2, size, Config.MAP_DUNGEON2)[0]
		check_eq(Tomb.spot(d, rooms, []), first, "in the first room")
		var bodies: Array[Vector2] = []
		match what:
			"torch beside it":
				d.set_value(WorldData.Layer.PLACEABLE, first.position - Vector2i.ONE, WorldData.PLACEABLE_TORCH)
			"wall beside it":
				d.set_value(WorldData.Layer.WALL, first.end, Walls.KIND_ROCK)
			"somebody there":
				bodies.append(Arena.spawn_feet(first.position))
			"a drop there":
				EditLog.apply_to_data(d, EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), &"log", 1, 0, (first.end - Vector2i.ONE) * Config.TILE + Vector2i(8, 8))))
			"a floor laid there":
				d.set_value(WorldData.Layer.FLOOR_PIECE, first.position + Vector2i.ONE, WorldData.FLOOR_PIECE_STONE)
		check_eq(Tomb.spot(d, rooms, bodies), next, "%s: in the next" % what)
		check(not Tomb.spot(d, rooms.slice(0, 1), bodies).has_area(), "%s: no room left, none" % what)


func _check_opened(s: int) -> void:
	var made: Made = _made(s)
	var a: Arena = made.a
	var p: Player = made.p
	var ps: Array[Player] = made.ps
	var t: Tomb = a.tomb
	a.spawning = false
	_run(a, ps, 30)
	check(t.press(a, p).is_empty() and made.heard_now() == [NetProtocol.Note.TOMB_WARNED], "the first press warns")
	_run(a, ps, Tomb.SURE_FROM_TICKS - 1)
	check(t.press(a, p).is_empty() and made.heard_now().is_empty(), "a second at once is the same press")
	_run(a, ps, Config.TOMB_SURE_TICKS)
	check(t.press(a, p).is_empty() and made.heard_now() == [NetProtocol.Note.TOMB_WARNED], "too late: it warns again")
	_run(a, ps, Tomb.SURE_FROM_TICKS + 1)
	var edits: Array[EditLog.WorldEdit] = t.press(a, p)
	check_eq(edits.size(), t.rect.get_area(), "the second opens it")
	check(made.heard_now() == [NetProtocol.Note.TOMB_OPENED] and a.heretics.is_empty(), "said, and nobody is up yet")
	_apply(a.data, edits)
	check_eq(a.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TOMB_OPEN), t.rect.get_area(), "open, all of it")
	_run(a, ps, Config.TOMB_RISE_TICKS - 1)
	check(a.heretics.is_empty(), "not before their time")
	_run(a, ps, 1)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_ABREAST, "the first of them")
	_run(a, ps, LATE - 1)
	check(_living(a, HereticSim.HOUND) < Config.TOMB_PACK, "one after the other")
	_run(a, ps, 1)
	check(_living(a, HereticSim.HOUND) == Config.TOMB_PACK and a.heretics.size() == Config.TOMB_PACK and a.elite_rest == 0, "seed %d: a pack" % s)
	while t._packs > 1:
		_kill(a, t.pack)
		_run(a, ps, Config.TOMB_RISE_TICKS + LATE)
	_kill(a, t.pack)
	while a.trick_of(a.next_id) != (s % 2 == 0):
		a.next_id += 1  # both ways the roll may fall
	_run(a, ps, Config.TOMB_RISE_TICKS + LATE)
	check(t.root != null and t.root.elite and t.root.kind == HereticSim.ROOT and not t.root.trick and not a.has_trick(t.root), "seed %d: an elite root, the one that spits" % s)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_PACK, "with the last pack")
	check(a.elite_rest > Config.HERETIC_ELITE_REST_TICKS - 2, "the elites rest from now on")
	_check_place(made, s, t.root)
	check(t.rect.grow(2).has_point(Aim.feet_cell(t.root.pos)) and Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(t.root.pos)), "seed %d: the root by the tomb, in his sight" % s)
	var hp: int = p.vitals.hp
	K.ticks(a, ps, 10 * 60)
	check(p.vitals.hp < hp, "seed %d: they fight" % s)


## `h` on the tick it came up.
func _check_place(made: Made, s: int, h: HereticSim) -> void:
	check(made.a.tomb.floor.has_point(Aim.feet_cell(h.home)) and h.home.distance_to(made.p.sim_position) >= Config.TOMB_CLEAR_PX and h.home == Arena.spawn_feet(Aim.feet_cell(h.home)),
		"seed %d: %s comes up in the room, not on him" % [s, h.kind])


func _check_packs() -> void:
	var made: Made = _up(1)
	var a: Arena = made.a
	var t: Tomb = a.tomb
	for n: int in range(2, Config.TOMB_PACKS + 1):
		_run(a, made.ps, Config.TOMB_PACK_TICKS - LATE - 1)
		check(_living(a, HereticSim.HOUND) == (n - 1) * Config.TOMB_PACK and t.root == null, "pack %d waits its time" % n)
		_run(a, made.ps, 1)
		check_eq(_living(a, HereticSim.HOUND), (n - 1) * Config.TOMB_PACK + Config.TOMB_ABREAST, "then it comes, dead or not the one before")
		_run(a, made.ps, LATE)
		check_eq(_living(a, HereticSim.HOUND), n * Config.TOMB_PACK, "all of it")
	check(t.root != null, "the root with the last")
	_run(a, made.ps, 2 * Config.TOMB_PACK_TICKS)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_PACKS * Config.TOMB_PACK, "and no more")
	made = _up(1)
	a = made.a
	_kill(a, a.tomb.pack.slice(1))
	_run(a, made.ps, 2 * Config.TOMB_RISE_TICKS)
	check_eq(_living(a, HereticSim.HOUND), 1, "one of the first still up: the next waits its time")
	_kill(a, a.tomb.pack)
	_run(a, made.ps, Config.TOMB_RISE_TICKS - 1)
	check_eq(_living(a, HereticSim.HOUND), 0, "the first dead: a breath")
	_run(a, made.ps, 1)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_ABREAST, "and the second comes early")
	_kill(a, a.tomb.pack)
	var left: int = a.tomb._packs
	_run(a, made.ps, LATE)
	check(a.tomb.pack.size() == Config.TOMB_PACK and a.tomb._packs == left, "the first of them dead before the others are up: they come, not the next pack")
	_run(a, made.ps, 2 * Config.TOMB_RISE_TICKS)
	check_eq(a.tomb._packs, left, "and that one waits for them")


## Where they come up: apart from one another in every world, as long as nobody fills the room.
func _check_apart() -> void:
	for s: int in range(1, 13):
		var made: Made = _made(s)
		var a: Arena = made.a
		_open(a, made.ps)
		var at: Array[Vector2i] = []
		for i: int in Config.TOMB_RISE_TICKS + LATE:
			var seen: int = a.heretics.size()
			_run(a, made.ps, 1)
			for h: HereticSim in a.heretics.slice(seen):
				at.append(Aim.feet_cell(h.pos))
				_check_place(made, s, h)
				for o: HereticSim in a.heretics:
					var d: Vector2i = (Aim.feet_cell(o.pos) - Aim.feet_cell(h.pos)).abs()
					check(o == h or d.x >= Config.TOMB_APART.x or d.y >= Config.TOMB_APART.y, "seed %d: %s comes up beside %s" % [s, Aim.feet_cell(h.pos), Aim.feet_cell(o.pos)])
		check_eq(at.size(), Config.TOMB_PACK, "seed %d: all of them" % s)


static func floor_has(made: Made, h: HereticSim) -> bool:
	return made.a.tomb.floor.has_point(Aim.feet_cell(h.home))


## The tomb between a hound and him: it walks round.
func _check_round() -> void:
	var made: Made = _made(1)
	var a: Arena = made.a
	_open(a, made.ps)
	a.tomb._packs = 0
	var at: Rect2i = a.tomb.rect
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(at.position.x + 1, at.position.y - 1)), HereticSim.HOUND)
	check(not Combat.ground_clear(a.data, h.pos, made.p.sim_position), "it sees nobody")
	var hp: int = made.p.vitals.hp
	var n: int = 0
	while not h.has_target and n < 5 * 60:
		_run(a, made.ps, 1)
		n += 1
	check(h.has_target and h.march.size() <= 5, "round the tomb it sees him (%d ticks)" % n)
	K.ticks(a, made.ps, 5 * 60)
	check(made.p.vitals.hp < hp, "and bites him")
	check(h.home == h.pos and h.march.is_empty(), "at home wherever it is in the room")
	# he goes behind the tomb: after him again
	made.p.sim_position = Arena.spawn_feet(Vector2i(at.position.x + 1, at.position.y - 1))
	h.pos = _before(at)
	n = 0
	while h.has_target and n < 60:
		_run(a, made.ps, 1)
		n += 1
	check(not h.has_target, "lost")
	n = 0
	while not h.has_target and n < 5 * 60:
		_run(a, made.ps, 1)
		n += 1
	check(h.has_target and floor_has(made, h), "and round it again (%d ticks)" % n)
	# out of the room it is a hound like any other
	made = _made(1)
	h = made.a.spawn_heretic(Arena.spawn_feet(Vector2i(at.position.x + 1, at.position.y - 1)), HereticSim.HOUND)
	_run(made.a, made.ps, 5 * 60)
	check(not h.has_target and h.march.is_empty(), "the tomb shut: it stays where it is")
	# two that came up together do not look for their way in one tick
	made = _made(1)
	_open(made.a, made.ps)
	made.a.tomb._packs = 0
	var two: Array[HereticSim] = []
	for x: int in [0, 2]:
		two.append(made.a.spawn_heretic(Arena.spawn_feet(Vector2i(at.position.x + x, at.position.y - 1)), HereticSim.HOUND))
	n = 0
	while n < 60 and two[0].march.is_empty() and two[1].march.is_empty():
		_run(made.a, made.ps, 1)
		n += 1
	check(two[0].march.is_empty() != two[1].march.is_empty(), "one after the other")


func _check_won() -> void:
	var made: Made = _rooted(1)
	var a: Arena = made.a
	var t: Tomb = a.tomb
	made.heard_now()
	var hounds: int = _living(a, HereticSim.HOUND)
	var before: int = a.data.drops.size()
	_kill(a, [t.root] as Array[HereticSim])
	var edits: Array[EditLog.WorldEdit] = a.step(made.ps)
	check_eq(edits.filter(func(e: EditLog.WorldEdit) -> bool: return e.kind != EditLog.Kind.DROP_PUT and e.kind != EditLog.Kind.DROP_REMOVE).size(), t.rect.get_area(), "empty and the reward in one go")
	_apply(a.data, edits)
	check(_value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY and made.heard_now() == [NetProtocol.Note.TOMB_WON], "the root dead: empty, and said")
	check_eq(_living(a, HereticSim.HOUND), hounds, "the hounds stay, ordinary ones")
	var ore: int = 0
	var crystals: int = 0
	for id: int in a.data.drops:
		var drop: WorldData.Drop = a.data.drops[id]
		if (drop.pos / Config.TILE).y == t.rect.end.y and drop.pos.x / Config.TILE >= t.rect.position.x and drop.pos.x / Config.TILE < t.rect.end.x:
			ore += drop.count if drop.item == &"ore_silver" else 0
			crystals += drop.count if Element.CRYSTALS.has(drop.item) else 0
	check(ore >= 4 and crystals >= 2, "the reward before it (%d silver ore, %d crystals)" % [ore, crystals])
	check_eq(a.data.drops.size(), before + Config.TOMB_REWARD.size() + Config.CORRUPTED_ELITE_DROPS.size(), "with the elite's own, once")
	_run(a, made.ps, 3 * Config.TOMB_PACK_TICKS)
	check(_value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY and t.root == null and _tombs(a) == 1, "and that was all")


func _check_full_ground() -> void:
	var made: Made = _rooted(1)
	var a: Arena = made.a
	for i: int in Config.MAX_DROPS - a.data.drops.size():  # relics: nothing sweeps them away
		EditLog.apply_to_data(a.data, EditLog.WorldEdit.drop_put(WorldData.Drop.new(a.data.new_drop_id(), Config.SAINT_RELIC, 1, 0, Vector2i(40, 40))))
	_kill(a, [a.tomb.root] as Array[HereticSim])
	_run(a, made.ps, 30)
	check(_value(a.data, a.tomb.rect) == WorldData.PLACEABLE_TOMB_OPEN and a.data.drops.size() <= Config.MAX_DROPS, "no room on the ground: it waits")
	for id: int in a.data.drops.keys().slice(0, 20):
		EditLog.apply_to_data(a.data, EditLog.WorldEdit.drop_remove(id))
	_run(a, made.ps, 1)
	check_eq(_value(a.data, a.tomb.rect), WorldData.PLACEABLE_TOMB_EMPTY, "some room: it is over")


## Its players gone from the map (fallen, or up the stairs), and back.
func _check_left() -> void:
	var made: Made = _rooted(1)
	var a: Arena = made.a
	var t: Tomb = a.tomb
	var root: HereticSim = t.root
	a.hit_heretic(root, 20)
	var hp: int = root.hp
	_kill(a, t.pack)
	a.idle_tick()
	check(t.root == null and _value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_OPEN, "left: it stays open")
	_run(a, made.ps, 1)
	check(t.root == root and root.hp == hp and _living(a, HereticSim.ROOT) == 1, "back: the same root, as hurt as it was")
	_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_PACK, "and one pack more")
	_kill(a, t.pack)
	_run(a, made.ps, 2 * Config.TOMB_PACK_TICKS)
	check_eq(_living(a, HereticSim.HOUND), 0, "one")
	_kill(a, [root] as Array[HereticSim])
	a.idle_tick()
	_run(a, made.ps, 1)
	check(_value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY and _tombs(a) == 1, "its last blow and the way out in one tick: won")
	# before the root: the hounds still there are the first pack
	made = _up(3)
	a = made.a
	_kill(a, a.tomb.pack.slice(1))
	a.idle_tick()
	_run(a, made.ps, 2 * Config.TOMB_RISE_TICKS)
	check(_living(a, HereticSim.HOUND) == 1 and a.tomb.root == null, "back to the hound that was left: nobody new yet")
	_kill(a, a.tomb.pack)
	_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	check(a.tomb.root != null and _living(a, HereticSim.HOUND) == Config.TOMB_PACK, "it dead: the root with the last pack")
	# with the pack half up: the others of it do not come any more, one pack does
	made = _made(4)
	a = made.a
	_open(a, made.ps)
	_run(a, made.ps, Config.TOMB_RISE_TICKS)
	a.idle_tick()
	_run(a, made.ps, 2 * LATE)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_ABREAST, "left with a few of the first pack up: those")
	_kill(a, a.tomb.pack)
	_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	check(a.tomb.root != null and _living(a, HereticSim.HOUND) == Config.TOMB_PACK, "then the last pack and the root")
	# before anyone was up
	made = _made(2)
	a = made.a
	var p: Player = made.p
	_open(a, made.ps)
	_run(a, made.ps, Config.TOMB_RISE_TICKS / 2)
	a.idle_tick()
	_run(a, made.ps, Config.TOMB_RISE_TICKS - 1)
	check(a.heretics.is_empty(), "left before they came: all of it anew")
	p.sim_position = Arena.spawn_feet(Aim.feet_cell(DungeonGen.arrival_point(a.data)))
	a.spawning = false
	_run(a, made.ps, 10 * 60)
	check(a.heretics.is_empty(), "nobody in the room: nobody comes")
	p.sim_position = _before(a.tomb.rect)
	_run(a, made.ps, 1)
	check(not a.tomb.pack.is_empty(), "he is back: they come")


func _check_quiet() -> void:
	var made: Made = _made(1)
	var a: Arena = made.a
	var t: Tomb = a.tomb
	var corner: Vector2 = Arena.spawn_feet(t.floor.position)
	check(a.kept_quiet(corner) and not a.kept_quiet(DungeonGen.arrival_point(a.data)), "shut: nobody else comes up in its room")
	_open(a, made.ps)
	check(a.kept_quiet(corner) and t.fought(a, made.ps), "open: nor then")
	a.spawn_timer = 0
	_run(a, made.ps, 30)
	check_eq(a.spawn_timer, 0, "and nowhere on the map while somebody is in there")
	while t.root == null:
		_kill(a, t.pack)
		_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	_kill(a, [t.root] as Array[HereticSim])
	_run(a, made.ps, 2)
	check(not a.kept_quiet(corner) and not t.fought(a, made.ps) and a.spawn_timer > 0, "empty: a room as any other")


func _check_party() -> void:
	var made: Made = _party(4)
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	_open(a, ps)
	_run(a, ps, Config.TOMB_RISE_TICKS + Config.TOMB_STAGGER_TICKS * 10)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_PACK * 4, "four: four times the pack")
	while a.tomb.root == null:
		_kill(a, a.tomb.pack)
		_run(a, ps, Config.TOMB_RISE_TICKS + LATE)
	check(_living(a, HereticSim.HOUND) > Config.TOMB_PACK and _living(a, HereticSim.ROOT) == 1, "one root")
	made = _party(6)
	a = made.a
	_open(a, made.ps)
	_run(a, made.ps, 2 * Config.TOMB_PACK_TICKS)
	check_eq([_living(a, HereticSim.HOUND), a.tomb._packs], [Config.TOMB_PACK * Config.TOMB_PLAYERS_MAX, 2], "six: no more than for four; nobody kills any: the next pack waits past its time")
	_kill(a, a.tomb.pack.slice(0, -Config.TOMB_CROWD - 1))
	_run(a, made.ps, 2)
	check_eq([_living(a, HereticSim.HOUND), a.tomb._packs], [Config.TOMB_CROWD + 1, 2], "eleven of them left: it waits still")
	_kill(a, [a.tomb.pack[-1]] as Array[HereticSim])
	_run(a, made.ps, 1)
	check_eq(a.tomb._packs, 1, "ten left: now it comes")
	_run(a, made.ps, Config.TOMB_PACK_TICKS)
	_kill(a, a.tomb.pack.slice(0, -5))
	_run(a, made.ps, 2)
	check_eq([_living(a, HereticSim.HOUND), a.tomb._packs, a.tomb.root], [Config.TOMB_CROWD + 5, 1, null], "five of that one and the ten before it: the last waits for those too")
	check(Config.TOMB_CROWD + Config.TOMB_PACK * Config.TOMB_PLAYERS_MAX + 1 + 18 < NetProtocol.ENEMY_BATCH_MAX, "the most of them at once, and the map's own, go into one batch")


## What each did since it was opened: off its own alone, whoever they are chased by; what they lack of half a part of it all; and nothing before the opening.
func _check_record() -> void:
	var made: Made = _party(3)
	var a: Arena = made.a
	var t: Tomb = a.tomb
	var ids: Array[int] = []
	for p: Player in made.ps:
		ids.append(p.get_instance_id())
	made.ps[0].blows_taken = 7
	_run(a, made.ps, 2)
	check(t.record == null, "shut: none")
	_open(a, made.ps)
	_run(a, made.ps, Config.TOMB_RISE_TICKS)
	check(t.record != null and t.record.people == 3 and t.record.of(ids[0], FightRecord.Did.BLOWS) == 0, "opened: it is counted, none of what went before")
	var stranger: HereticSim = a.spawn_heretic(Arena.spawn_feet(t.floor.position - Vector2i(9, 9)), HereticSim.HOUND)
	a.hit_heretic(stranger, 5, ids[0])
	var h: HereticSim = t.pack[0]
	a.hit_heretic(h, 3, ids[0])
	var left: int = t.pack[1].hp
	a.hit_heretic(t.pack[1], 9999, ids[0])
	check_eq(t.record.of(ids[0], FightRecord.Did.DAMAGE), 3 + left, "what they lost, no more; nobody else's")
	a.poison_heretic(h, 2, Config.POISON_INTERVAL_TICKS, ids[1])
	made.ps[1].blows_taken += 2
	_run(a, made.ps, Config.POISON_INTERVAL_TICKS + 1)
	check_eq([t.record.of(ids[1], FightRecord.Did.DAMAGE), t.record.of(ids[1], FightRecord.Did.BLOWS)], [2, 2], "poison is the thrower's; his blows")
	a.heal_threat(ids[2], made.ps[0], 11, made.ps)
	check_eq(t.record.of(ids[2], FightRecord.Did.HEALED), 11, "healed in the room")
	# One leaves for a while: what he does out there is none of it, but what he takes off its own.
	var was: Vector2 = made.ps[2].sim_position
	made.ps[2].teleport(Arena.spawn_feet(t.floor.position - Vector2i(9, 9)))
	_run(a, made.ps, 1)
	made.ps[2].blows_taken += 5
	a.heal_threat(ids[2], made.ps[0], 50, made.ps)
	_run(a, made.ps, 1)
	check(t.has_in(made.ps[0]) and not t.has_in(made.ps[2]) and t.record.of(ids[2], FightRecord.Did.HEALED) == 11 and t.record.of(ids[2], FightRecord.Did.BLOWS) == 0, "out of the room")
	made.ps[2].teleport(was)
	while t.root == null:
		_kill(a, t.pack)
		_run(a, made.ps, Config.TOMB_RISE_TICKS + LATE)
	a.logging = true
	a.shot_events.clear()
	a.hit_heretic(t.root, 9999, ids[0])
	made.ps[0].blows_taken += 1
	_run(a, made.ps, 1)
	var all: int = t.record.given(ids[0]) + 2 + 11
	check_eq([made.ps[0].blows_taken - t.record.of(ids[0], FightRecord.Did.BLOWS), t.record.of(ids[1], FightRecord.PART), t.record.of(ids[2], FightRecord.PART)], [7, all / 6, all / 6], "won: the last tick's blow, and half a part of it all by three")
	check(_value(a.data, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY, "setup: won")
	check_eq([Vow.missed(&"unburied", t.record, ids[0], "paladin"), Vow.missed(&"unburied", t.record, ids[2], "archer")], ["", "share"], "who did it, and who stood by")
	check(NamesKo.vow_broken(&"unburied", "share", t.record, ids[2], "archer").contains("11/%d" % (all / 6)), "said in numbers")
	# One hides in the room while the other does it all from outside: it was done by two.
	made = _party(2)
	a = made.a
	_open(a, made.ps)
	made.ps[1].teleport(Arena.spawn_feet(a.tomb.floor.position - Vector2i(9, 9)))
	_run(a, made.ps, Config.TOMB_RISE_TICKS)
	a.tomb.record.people = 1  # as if he had never been in
	a.tomb.root = a.spawn_heretic(Arena.spawn_feet(a.tomb.floor.position), HereticSim.ROOT, true)
	var hp: int = a.tomb.root.hp
	a.hit_heretic(a.tomb.root, 9999, made.ps[1].get_instance_id())
	_run(a, made.ps, 1)
	check_eq([a.tomb.record.people, a.tomb.record.of(made.p.get_instance_id(), FightRecord.PART)], [2, hp / 4 if hp > 0 else -1], "a helper outside counts among them")
	# Alone: no part of it is asked.
	made = _up(1)
	_kill(made.a, made.a.tomb.pack)
	made.a.tomb.root = made.a.spawn_heretic(Arena.spawn_feet(made.a.tomb.floor.position), HereticSim.ROOT, true)
	made.a.hit_heretic(made.a.tomb.root, 9999)
	_run(made.a, made.ps, 1)
	check(made.a.tomb.record.people == 1 and Vow.missed(&"unburied", made.a.tomb.record, made.p.get_instance_id(), "paladin").is_empty(), "alone")


## Four, one on each side of it: in a small room hardly a tile is Config.TOMB_CLEAR_PX off them all, and still a pack does not come out of one hole, nor
## right beside anybody.
func _check_holes() -> void:
	for s: int in [1, 5, 7, 9]:
		var made: Made = _party(4, s)
		var a: Arena = made.a
		var at: Rect2i = a.tomb.rect
		var sides: Array[Vector2i] = [Vector2i(1, at.size.y), Vector2i(-1, 0), Vector2i(at.size.x, 0), Vector2i(at.size.x, at.size.y)]
		for i: int in 4:
			made.ps[i].teleport(Arena.spawn_feet(at.position + sides[i]))
		_open(a, made.ps)
		var holes: Dictionary[Vector2i, int] = {}
		var beside: int = 0
		for i: int in Config.TOMB_RISE_TICKS + Config.TOMB_STAGGER_TICKS * 10:
			var seen: int = a.heretics.size()
			_run(a, made.ps, 1)
			for h: HereticSim in a.heretics.slice(seen):
				holes[Aim.feet_cell(h.home)] = holes.get(Aim.feet_cell(h.home), 0) + 1
				for p: Player in made.ps:
					beside += int(h.home.distance_to(p.sim_position) < Config.TOMB_CLEAR_PX / 2.0)
		note("four round the tomb of seed %d, a room of %s: %d hounds out of %d holes" % [s, a.tomb.floor.size, a.heretics.size(), holes.size()])
		check(a.heretics.size() == Config.TOMB_PACK * 4 and holes.size() >= a.heretics.size() - 2 and beside == 0,
			"seed %d: a pack of %d comes out of %d holes, %d right beside somebody" % [s, a.heretics.size(), holes.size(), beside])
		_kill(a, a.tomb.pack)
		_run(a, made.ps, Config.TOMB_RISE_TICKS + 1)
		check_eq(a.tomb._holes.size(), Config.TOMB_ABREAST, "seed %d: every hole is as good as new to the next" % s)


## The tomb of seed `s` shut, `n` players before it.
func _party(n: int, s: int = 1) -> Made:
	var made: Made = _made(s)
	for i: int in n - 1:
		var q: Player = Player.new()
		q.setup(made.a.data, "archer", made.p.sim_position)
		_nodes.append(q)
		made.ps.append(q)
	return made


## Its room filled with walls: they come up where one can stand, and with no such place they wait.
func _check_built_over() -> void:
	var made: Made = _made(1)
	var a: Arena = made.a
	var p: Player = made.p
	var t: Tomb = a.tomb
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	for y: int in range(t.floor.position.y, t.floor.end.y):
		for x: int in range(t.floor.position.x, t.floor.end.x):
			var c: Vector2i = Vector2i(x, y)
			if c != feet and not t.rect.has_point(c):
				a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_CHEST)
	_open(a, made.ps)
	p.sim_position = Arena.spawn_feet(feet)
	a.spawn_heretic(p.sim_position, HereticSim.KNIFE)
	_run(a, made.ps, 3 * Config.TOMB_RISE_TICKS)
	check(t.pack.is_empty() and t._packs == Config.TOMB_PACKS, "no free tile: they wait")
	a.data.set_value(WorldData.Layer.PLACEABLE, t.floor.position, WorldData.PLACEABLE_NONE)
	_run(a, made.ps, Config.TOMB_RISE_TICKS)
	check_eq(_living(a, HereticSim.HOUND), 1, "one place: one of them")


## The bytes a guest and a file get carry the three values; the generated dungeon has none.
func _check_bytes() -> void:
	var made: Made = _made(1)
	var a: Arena = made.a
	for v: int in Tomb.VALUES:
		_apply(a.data, Tomb.edits(a.tomb.rect, v))
		var sent: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(a.data))
		check(sent != null and Tomb.on(sent) == a.tomb.rect and _value(sent, a.tomb.rect) == v and sent.content_hash() == a.data.content_hash(), "%s goes over as it is" % WorldData.PLACEABLE_NAMES[v])
		check(WorldData.placeable_blocks(v) and Arena.terrain_blocked(a.data, a.tomb.rect.position), "%s blocks, like the map's own" % WorldData.PLACEABLE_NAMES[v])
	var bare: WorldData = DungeonGen.build(1, DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	check(not Tomb.on(bare).has_area(), "never in the generated dungeon")


# --- the solo game -------------------------------------------------------------------------------------------------------

func _main(args: Array) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for v: Variant in args:
		all.append(str(v))
	main.save_flags = CliOptions.parse(all)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	return main


static func _step(main: Main, n: int) -> void:
	for i: int in n:
		main._physics_process(TICK)
		main.player.vitals.hp = Config.PLAYER_HP_MAX


static func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


## Down in the second dungeon, before the tomb, looking at it.
static func _stand_at(main: Main) -> Tomb:
	if main.current_map != Config.MAP_DUNGEON2:
		main.travel(Config.MAP_DUNGEON2)
	var t: Tomb = main.arenas[Config.MAP_DUNGEON2].tomb
	main.player.teleport(_before(t.rect))
	main.player.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(0, -1))
	return t


func _check_main() -> void:
	var main: Main = await _main([])
	var d: WorldData = main.worlds[Config.MAP_DUNGEON2].data
	check(Tomb.on(d).has_area() and main.arenas[Config.MAP_DUNGEON].tomb == null and main.arenas[Config.MAP_SURFACE].tomb == null, "the solo game's second dungeon has it")
	var t: Tomb = _stand_at(main)
	var fixtures: FixtureView = main.worlds[Config.MAP_DUNGEON2].fixtures
	check(fixtures.nodes[t.rect.position].name == &"TombSealed" and fixtures.light_nodes.has(t.rect.position) and fixtures.verify()["mismatches"] == 0, "drawn shut, its candles lit")
	check(Cards3D.bodies().has(FixtureView.TOMB_SEALED) and Cards3D.bodies().has(FixtureView.TOMB_OPEN), "and has its bodies in the 3D picture")
	check_eq(FKey.press(main.player, Aim.target_cell(main.player.sim_position, main.player.aim_sector)), FKey.Does.TOMB, "F is the tomb's")
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB[0], "the words before")
	main.net.role = NetSession.Role.CLIENT
	main.hud.clear_refusal()
	check(main.pick_up() and _value(d, t.rect) == WorldData.PLACEABLE_TOMB_SEALED and t.sure == 0 and main.net.local_ops.size() == 1
		and main.net.local_ops[0].op == NetProtocol.Op.PICKUP, "in a session the host is asked")
	var asked: NetProtocol.InputFrame = Main.request(NetProtocol.Op.PICKUP)
	asked.cell = Vector2i(t.rect.position.x + 1, t.rect.end.y - 1)
	check_eq(RequestHint.refused(main.player, asked, RequestHint.Around.new())[0], "", "and this machine does not say there is nothing")
	main.net.local_ops.clear()
	var friend: NetMember = NetMember.new()
	friend.class_id = "archer"
	main.net.members[3] = friend
	main._on_told(NetProtocol.Note.TOMB_WARNED, t.rect.position, 3, Config.MAP_DUNGEON2)
	check(main.hud._note_texts.has(NamesKo.told(NetProtocol.Note.TOMB_WARNED, 3, Config.MAP_DUNGEON2, NamesKo.friend_name("", "archer"))) and not main.hud._note_texts.has(NamesKo.TOMB_WARNED), "a friend's press: who it was")
	main.net.members.erase(3)
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB[1], "the next F would open it")
	main.net.role = NetSession.Role.OFFLINE
	_step(main, Config.TOMB_SURE_TICKS + 1)
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB[0], "for so long")
	main.net.role = NetSession.Role.OFFLINE
	check(main.pick_up() and _value(d, t.rect) == WorldData.PLACEABLE_TOMB_SEALED, "one press: shut")
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	check(main.hud._note_texts.has(NamesKo.TOMB_WARNED), "warned")
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB[1], "the words after")
	check(main.pick_up() and d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TOMB_OPEN) == t.rect.get_area(), "two: open")
	_step(main, 1)
	check(main.hud._note_texts.has(NamesKo.TOMB_OPENED), "said")
	check(fixtures.nodes[t.rect.position].name == &"TombOpen" and not fixtures.light_nodes.has(t.rect.position) and fixtures.verify()["mismatches"] == 0, "drawn open, its candles out")
	check_eq(Main.nothing_here(main.player, Vector2i(t.rect.position.x + 1, t.rect.end.y - 1)), NamesKo.TOMB_OPEN, "F on it now")
	_step(main, Config.TOMB_RISE_TICKS + LATE)
	while t.root == null and not t.pack.is_empty():
		_kill(main.arenas[Config.MAP_DUNGEON2], t.pack)
		_step(main, Config.TOMB_RISE_TICKS + LATE)
	check(t.root != null, "the root is up")
	_kill(main.arenas[Config.MAP_DUNGEON2], [t.root] as Array[HereticSim])
	_step(main, 2)
	check(main.hud._note_texts.has(NamesKo.TOMB_WON) and _value(d, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY, "won, and said")
	_check_again(main, t)
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=tomb"])))
	check(main.player.sim_position == _before(t.rect), "--test-room=tomb")
	_quit(main)


## The empty one: too few crystals, the question and which go, then it is shut as it was found, opened and won once more for the same.
func _check_again(main: Main, t: Tomb) -> void:
	var d: WorldData = main.worlds[Config.MAP_DUNGEON2].data
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var inv: Inventory = main.player.inventory
	var hud: Hud = main.hud
	var forget: Callable = func() -> void:
		hud._note_texts.clear()
		hud._note_until.clear()
	a.spawning = false
	a.heretics.clear()
	main.player.teleport(_before(t.rect))
	main.player.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(0, -1))
	inv.clear()
	forget.call()
	_step(main, 1)
	while FKey.press(main.player, Aim.target_cell(main.player.sim_position, main.player.aim_sector)) == FKey.Does.PICK_UP:
		main.pick_up()  # what it left at his feet comes first
	inv.clear()
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB_EMPTY[0], "empty: the words")
	var log: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), &"log", 1, 0, Vector2i(main.player.sim_position))
	d.drops[log.id] = log
	inv.add(&"crystal_ice", 5)
	check(main.pick_up() and inv.count_of(&"log") == 1 and main._tomb_offer == 0, "what lies at his feet first")
	inv.clear()
	inv.add(&"crystal_fire", 1)
	inv.add(&"crystal_earth", 3)
	check(main.pick_up() and hud.refused_now().contains("4/5"), "four: too few (%s)" % hud.refused_now())
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	main.pick_up()
	check(inv.count_of(&"crystal_earth") == 3 and _value(d, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY, "however often he asks")
	inv.add(&"crystal_fire", 1)
	inv.add(&"crystal_earth", 2)
	hud.clear_refusal()
	check(main.pick_up() and inv.count_of(&"crystal_earth") == 5 and _value(d, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY, "seven: the first F asks")
	check(hud._note_texts.has("결정 5개를 묻으면 마른 뿌리가 되살아납니다 · 불 1 · 땅 4"), "and says which go: %s" % str(hud._note_texts))
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB_EMPTY[1], "what the next does")
	main.pick_up()
	check(_value(d, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY, "the same press again: not yet")
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	inv.add(&"crystal_ice", 9)
	main.pick_up()
	check(_value(d, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY and hud._note_texts.has("결정 5개를 묻으면 마른 뿌리가 되살아납니다 · 얼음 5"), "others would go now: asked anew")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"crystal_ice"), 9)
	_step(main, Config.TOMB_SURE_TICKS + 1)
	check_eq(main.prompt_for(main.player)[1], NamesKo.PROMPT_TOMB_EMPTY[0], "left alone: asked anew")
	main.pick_up()
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	forget.call()
	check(main.pick_up() and d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TOMB_SEALED) == t.rect.get_area(), "the second: shut again")
	check_eq([inv.count_of(&"crystal_fire"), inv.count_of(&"crystal_earth"), a.stat("tombs_renewed")], [1, 1, 1], "five gone, those it said")
	inv.add(&"crystal_ice", 5)
	check(t.renew(a, main.player).is_empty() and inv.count_of(&"crystal_ice") == 5, "shut: it takes none")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"crystal_ice"), 5)
	_step(main, 1)
	check(hud._note_texts.has(NamesKo.TOMB_RENEWED) and not hud._note_texts.has(NamesKo.TOMB_WARNED), "said, and nothing opened by it")
	var fixtures: FixtureView = main.worlds[Config.MAP_DUNGEON2].fixtures
	check(fixtures.nodes[t.rect.position].name == &"TombSealed" and fixtures.light_nodes.has(t.rect.position) and fixtures.verify()["mismatches"] == 0, "drawn shut, its candles lit again")
	main.pick_up()
	check(_value(d, t.rect) == WorldData.PLACEABLE_TOMB_SEALED and main.prompt_for(main.player)[1] == NamesKo.PROMPT_TOMB[1], "F warns as the first time")
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	main.pick_up()
	check(t.is_open(a), "and opens it")
	var packs: int = 0
	_step(main, Config.TOMB_RISE_TICKS + LATE)
	while t.root == null and not t.pack.is_empty():
		packs += 1
		_kill(a, t.pack)
		_step(main, Config.TOMB_RISE_TICKS + LATE)
	check(t.root != null and packs == Config.TOMB_PACKS - 1, "the same packs, the root with the last (%d)" % packs)
	var held: int = _lying(d, &"ore_silver")
	_kill(a, [t.root] as Array[HereticSim])
	_step(main, 2)
	check(_value(d, t.rect) == WorldData.PLACEABLE_TOMB_EMPTY and _lying(d, &"ore_silver") - held == 5, "won again: its four and the root's one (%d)" % (_lying(d, &"ore_silver") - held))
	# In a session the first F is his own machine's to ask; the host is asked with the second.
	inv.clear()
	for id: StringName in Element.CRYSTALS:
		inv.add(id, 2)
	while FKey.press(main.player, Aim.target_cell(main.player.sim_position, main.player.aim_sector)) == FKey.Does.PICK_UP:
		main.pick_up()
	inv.clear()
	for id: StringName in Element.CRYSTALS:
		inv.add(id, 2)
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	main.pick_up()
	check(main.net.local_ops.is_empty() and main._tomb_offer > 0, "a guest's first F: asked here")
	main._tomb_offer -= Tomb.SURE_FROM_TICKS + 1
	main.pick_up()
	check(main.net.local_ops.size() == 1 and main.net.local_ops[0].op == NetProtocol.Op.PICKUP and inv.count_of(&"crystal_ice") == 2, "the second: the host's, who takes them")
	var asked: NetProtocol.InputFrame = Main.request(NetProtocol.Op.PICKUP)
	asked.cell = Vector2i(t.rect.position.x + 1, t.rect.end.y - 1)
	check_eq(RequestHint.refused(main.player, asked, RequestHint.Around.new())[0], "", "and this machine does not say there is nothing")
	main.net.local_ops.clear()
	main.net.role = NetSession.Role.OFFLINE
	# Out of what he has most of, the first of as many.
	check_eq(Element.spare(inv, 5), {&"crystal_fire": 2, &"crystal_ice": 2, &"crystal_earth": 1} as Dictionary[StringName, int], "even piles go down evenly")
	check(Element.spare(inv, 7).is_empty() and not Element.spend(inv, 7) and inv.count_of(&"crystal_fire") == 2, "not so many: none taken")


static func _lying(d: WorldData, item: StringName) -> int:
	var n: int = 0
	for id: int in d.drops:
		n += d.drops[id].count if d.drops[id].item == item else 0
	return n


func _check_saved() -> void:
	var flags: Array = ["--world=t", "--character=t", "--class=paladin", "--seed=7"]
	# an old file, somebody standing where it would lie: opened, it gets one
	var main: Main = await _main(flags)
	var d: WorldData = main.worlds[Config.MAP_DUNGEON2].data
	var at: Rect2i = Tomb.on(d)
	for e: EditLog.WorldEdit in Tomb.edits(at, WorldData.PLACEABLE_NONE):
		main.worlds[Config.MAP_DUNGEON2].apply_edit(e)
	main.arenas[Config.MAP_DUNGEON2].tomb = null
	var other: HereticSim = main.arenas[Config.MAP_DUNGEON2].spawn_heretic(Arena.spawn_feet(at.position), HereticSim.HOUND)
	var stood: Vector2 = other.pos
	_quit(main)
	main = await _main(flags)
	d = main.worlds[Config.MAP_DUNGEON2].data
	var moved: Rect2i = Tomb.on(d)
	check(moved.has_area() and not moved.has_point(Aim.feet_cell(stood)) and main.arenas[Config.MAP_DUNGEON2].tomb != null, "a file from before it gets one, off whoever stood there")
	check_eq(main.arenas[Config.MAP_DUNGEON2].heretics[0].pos, stood, "who stands where he stood")
	main.arenas[Config.MAP_DUNGEON2].heretics.clear()
	_quit(main)
	# shut
	main = await _main(flags)
	d = main.worlds[Config.MAP_DUNGEON2].data
	check(Tomb.on(d) == moved and _value(d, moved) == WorldData.PLACEABLE_TOMB_SEALED and d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TOMB_SEALED) == moved.get_area(), "opened again: the same one, shut")
	# open, nobody up yet
	var t: Tomb = _stand_at(main)
	main.arenas[Config.MAP_DUNGEON2].spawning = false
	main.pick_up()
	_step(main, Tomb.SURE_FROM_TICKS + 1)
	main.pick_up()
	_step(main, 5)
	_quit(main)
	main = await _main(flags)
	d = main.worlds[Config.MAP_DUNGEON2].data
	check(_value(d, moved) == WorldData.PLACEABLE_TOMB_OPEN and main.worlds[Config.MAP_DUNGEON2].fixtures.nodes[moved.position].name == &"TombOpen", "opened again: open")
	t = _stand_at(main)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	a.spawning = false
	while not a.trick_of(a.next_id):
		a.next_id += 1
	_step(main, Config.TOMB_RISE_TICKS + LATE + 1)
	check(t.root == null and _living(a, HereticSim.HOUND) == Config.TOMB_PACK, "and they come")
	while t.root == null and not t.pack.is_empty():
		_kill(a, t.pack)
		_step(main, Config.TOMB_RISE_TICKS + LATE)
	# in the fight
	a.hit_heretic(t.root, 10)
	var hp: int = t.root.hp
	var id: int = t.root.id
	_kill(a, t.pack)
	_step(main, 1)
	_quit(main)
	main = await _main(flags)
	d = main.worlds[Config.MAP_DUNGEON2].data
	a = main.arenas[Config.MAP_DUNGEON2]
	a.spawning = false
	t = _stand_at(main)
	_step(main, 1)
	check(t.root != null and t.root.id == id and t.root.hp == hp and not t.root.trick and _living(a, HereticSim.ROOT) == 1, "opened again in the fight: the same root, it still spits")
	_step(main, Config.TOMB_RISE_TICKS + LATE)
	check_eq(_living(a, HereticSim.HOUND), Config.TOMB_PACK, "one pack more")
	# killed, and written before the tomb knew
	_kill(a, t.pack)
	_kill(a, [t.root] as Array[HereticSim])
	check(_value(d, moved) == WorldData.PLACEABLE_TOMB_OPEN, "the blow has landed, no tick since")
	_quit(main)
	main = await _main(flags)
	d = main.worlds[Config.MAP_DUNGEON2].data
	a = main.arenas[Config.MAP_DUNGEON2]
	a.spawning = false
	t = _stand_at(main)
	_step(main, 1)
	check(_value(d, moved) == WorldData.PLACEABLE_TOMB_EMPTY and _tombs(a) == 0, "opened again: won, no second root")
	var ore: int = _on_ground(d, &"ore_silver", moved)
	check(ore >= 4, "the reward lies there (%d)" % ore)
	_quit(main)
	# empty
	main = await _main(flags)
	d = main.worlds[Config.MAP_DUNGEON2].data
	a = main.arenas[Config.MAP_DUNGEON2]
	t = _stand_at(main)
	_step(main, 2 * Config.TOMB_RISE_TICKS + LATE)
	check(Tomb.on(d) == moved and _value(d, moved) == WorldData.PLACEABLE_TOMB_EMPTY and _tombs(a) == 0 and _on_ground(d, &"ore_silver", moved) == ore, "opened again: empty for good, the reward once")
	check_eq(d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TOMB_SEALED), 0, "and no other in another room")
	_quit(main)


## How many of `item` lie on the map, or only within TOMB_NEAR tiles of `tomb` (the day's silver may lie in another room: DayFind).
static func _on_ground(d: WorldData, item: StringName, tomb: Rect2i = Rect2i()) -> int:
	var n: int = 0
	for id: int in d.drops:
		if d.drops[id].item == item and (not tomb.has_area() or tomb.grow(TOMB_NEAR).has_point(Aim.feet_cell(d.drops[id].pos))):
			n += d.drops[id].count
	return n
