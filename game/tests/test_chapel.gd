extends "res://tests/base_test.gd"
## The chapel (docs/design/foes.md, 발굴 4): where it is, that those at prayer see nobody and do not count toward the map's cap, what wakes
## them, the prayer broken off and done, its rest, no elite near the arrival, and what the solo game says.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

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
	_check_read_rest(deep)
	_check_read_rest(shallow)
	_check_floor(deep)
	_check_rests(deep)
	_check_awake()
	_check_walled()
	_check_far()
	_check_rings()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


const SEEN: int = NetProtocol.Note.CHAPEL_SEEN
const BROKEN: int = NetProtocol.Note.CHAPEL_BROKEN
const DONE: int = NetProtocol.Note.CHAPEL_DONE
## What each arena (its instance id) has said since it was last asked (_words).
var _said: Dictionary[int, Array] = {}


func _words(a: Arena) -> Array[int]:
	var out: Array[int] = []
	out.assign(_said[a.get_instance_id()])
	_said[a.get_instance_id()].clear()
	return out


func _listen(a: Arena) -> void:
	var key: int = a.get_instance_id()
	_said[key] = []
	a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: _said[key].append(note))


func _arena(d: WorldData) -> Arena:
	var a: Arena = K.game_arena(d, K.pinned("day"))
	_listen(a)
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
	var none: int = 0
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		for s: int in range(1, 13):
			var size: Vector2i = by.sizes[Config.MAP_DUNGEON]
			var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON)
			var d: WorldData = built[0]
			var gen: DungeonGen.Layout = built[1]
			var c: Rect2i = QuietRooms.chapel(s, size, Config.MAP_DUNGEON)
			if not c.has_area():
				none += 1
				continue
			var ok: bool = not c.intersects(BossRoom.for_seed(s, size).room) and not c.intersects(gen.rooms[gen.arrival_room])
			for r: Rect2i in QuietRooms.ambushes(s, size, Config.MAP_DUNGEON):
				ok = ok and not r.intersects(c)
			check(ok and not Arena.terrain_blocked(d, c.get_center()), "seed %d %s: its chapel %s, no other's room" % [s, size, c])
	check_eq(none, 0, "every one of them has one (of the worlds that have none: tests/test_quiet_rooms.gd)")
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
	check_eq(a.elite_rest, 0, "the elites do not rest for their coming: an ambush waits for nobody")
	K.ticks(a, ps, 60)
	check_eq(a.chapel.prayed, 0, "unseen: the prayer waits")
	check(_stand_off(a, p, 4), "a place to watch from")
	var at: Array[Vector2] = []
	for h: HereticSim in a.heretics:
		at.append(h.pos)
	K.ticks(a, ps, 120)
	check(a.chapel.prayed > 100 and _words(a) == ([SEEN] as Array[int]), "seen: it runs, said once")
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
	check_eq(_words(a), [SEEN, BROKEN] as Array[int], "the priest dead first: broken off")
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
	var dead: HereticSim = a.chapel.flock[0]
	a.hit_heretic(dead, 100000)
	a.chapel.prayed = Config.CHAPEL_PRAYER_TICKS - 1
	K.ticks(a, ps, 1)
	check_eq(_words(a), [SEEN, DONE] as Array[int], "done")
	check(dead.shield == 0 and not dead.alive(), "one who fell before that has none")
	for h: HereticSim in a.chapel._all():
		if h == dead:
			continue
		check(h.shield == priest_num("shield_hp") and h.shield_ticks == priest_num("shield_ticks") and not h.praying, "every one of them awake, with a shield")
	check_eq(a.chapel.fill(), 0.0, "no ring any more")


func _check_wakes(s: int) -> void:
	for how: String in ["hit", "near", "stunned"]:
		var made: Array = _gathered(s)
		var a: Arena = made[0]
		var ps: Array[Player] = made[2]
		var h: HereticSim = a.chapel.flock[0]
		_stand_off(a, ps[0], 4)
		K.ticks(a, ps, 2)
		if how == "hit":
			h.hp -= 1
		elif how == "stunned":
			a.stun_heretic(h, 30)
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
	# the farthest he sees it from: the distance any spawn keeps (stands_ok) is not what holds them back
	var min_ok: bool = a.stands_ok(middle, ps)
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
	# a wall where one of them would stand
	var spot: Vector2i = Aim.feet_cell(a.chapel.flock[1].pos)
	a.heretics.clear()
	a.chapel._over()
	C.wall(a.data, spot)
	for t: int in 3 * Config.NET_TICK_RATE:
		a.chapel.rest = 0
		a.elite_rest = 0
		K.ticks(a, ps, 1)
	check(not a.chapel.gathered(), "a place built over: they do not")
	# one more for every two players after the first
	a.data.set_value(WorldData.Layer.WALL, spot, 0)
	for n: int in [1, 2, 3, 5, 9] as Array[int]:
		a.heretics.clear()
		a.chapel._over()
		a.people = n
		a.chapel._gather(a, ps)
		check_eq(a.chapel.flock.size(), Config.CHAPEL_FLOCK.size() + (mini(n, Config.HERETIC_PLAYERS_MAX) - 1) / 2, "%d players: so many with him" % n)
	a.people = 1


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


static func priest_num(key: String) -> int:
	return roundi(HereticSim.kind_num(HereticSim.PRIEST, key))


## Nobody else comes up on its floor, by whichever way they come: in a world read back they had filled it before the elites had rested.
func _check_floor(s: int) -> void:
	var d: WorldData = DungeonGen.generate(s)
	var a: Arena = _arena(d)
	var none: Array[Player] = []
	var floor: Array[Vector2i] = []
	for y: int in range(a.chapel.floor.position.y, a.chapel.floor.end.y):
		for x: int in range(a.chapel.floor.position.x, a.chapel.floor.end.x):
			floor.append(Vector2i(x, y))
	floor.sort()
	a.spawn_cells = floor
	var c: Chapel = a.chapel
	for with: bool in [false, true]:
		a.chapel = c if with else null
		var came: int = 0
		for i: int in 40:
			came += int(a.try_spawn(none) != null)
			a.heretics.clear()
		var may: int = floor.filter(func(at: Vector2i) -> bool: return a.spawn_ok(Arena.spawn_feet(at), none)).size()
		check(came == 0 and may == 0 if with else came > 0 and may > 0, "the chapel's floor (kept: %s): %d of 40 came up, %d tiles free to an ambush or a pack" % [with, came, may])
	var lead: HereticSim = a.spawn_heretic(Arena.spawn_feet(c.floor.get_center()), HereticSim.HOUND)
	check_eq(a.spawn_pack(lead, none), 0, "nor the rest of a pack")


## They gather only once the elites have rested; those rest again from the elite priest's death on, once, and not from their coming.
## Saved while they are there and opened with no rest left in the file (format 7 keeps it): the priest dead, however late, the elites rest as ever.
func _check_read_rest(s: int) -> void:
	var g: Array = _gathered(s)
	var was: Arena = g[0]
	var ps: Array[Player] = g[2]
	var rec: WorldSave.ArenaRecord = WorldSave.ArenaRecord.new()
	rec.next_id = was.next_id
	for h: HereticSim in was.heretics:
		var r: WorldSave.HereticRecord = WorldSave.HereticRecord.new()
		r.id = h.id
		r.pos = h.pos
		r.home = h.home
		r.hp = h.hp
		r.kind = h.kind
		r.elite = h.elite
		rec.heretics.append(r)
	var a: Arena = _arena(was.data)
	WorldSave.apply_arena(a, rec)
	a.elite_rest = 0
	for i: int in a.heretics.size():
		a.heretics[i].bearer = was.heretics[i].bearer
	K.ticks(a, ps, 40 * Config.NET_TICK_RATE)
	check(not a.chapel.gathered() and a.heretics.size() >= was.heretics.size(), "seed %d, read back: they stand there" % s)
	a.elite_rest = 0
	for h: HereticSim in a.heretics.duplicate():
		a.hit_heretic(h, 100000)
	K.ticks(a, ps, 1)
	check_between(a.elite_rest, Config.HERETIC_ELITE_REST_TICKS - 1, Config.HERETIC_ELITE_REST_TICKS, "seed %d, read back: their priest dead, the elites rest" % s)
	var early: int = 0
	for t: int in Config.HERETIC_ELITE_REST_TICKS - 5:
		K.ticks(a, ps, 1)
		early += int(a.chapel.gathered())
	check_eq(early, 0, "seed %d: and nobody gathers meanwhile" % s)
	a.heretics.clear()
	K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
	check(a.chapel.gathered(), "seed %d: then they do" % s)


func _check_rests(s: int) -> void:
	var made: Array = _gathered(s)
	var a: Arena = made[0]
	var ps: Array[Player] = made[2]
	a.heretics.clear()
	K.ticks(a, ps, 1)
	a.chapel.rest = 0
	a.elite_rest = 5 * Config.NET_TICK_RATE
	K.ticks(a, ps, 4 * Config.NET_TICK_RATE)
	check(not a.chapel.gathered(), "while the elites rest they do not gather")
	K.ticks(a, ps, 3 * Config.NET_TICK_RATE)
	check(a.chapel.gathered() and a.elite_rest == 0, "then they do")
	a.hit_heretic(a.chapel.priest, 100000)
	K.ticks(a, ps, 1)
	check_eq(a.elite_rest, Config.HERETIC_ELITE_REST_TICKS, "the priest dead: the elites rest")
	check(a.chapel.prayed == -1 and not a.chapel._praying() and a.chapel.flock.all(func(h: HereticSim) -> bool: return not h.stunned()), "dead before anybody saw them pray: the others wake, not stunned, no prayer")
	check(_words(a).is_empty(), "and nothing is said of it")
	K.ticks(a, ps, 100)
	check_eq(a.elite_rest, Config.HERETIC_ELITE_REST_TICKS - 100, "from his death on, once")
	# and so with the next flock's
	a.heretics.clear()
	K.ticks(a, ps, 1)
	a.chapel.rest = 0
	a.elite_rest = 0
	K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
	check(a.chapel.gathered() and a.elite_rest == 0, "another flock")
	a.hit_heretic(a.chapel.priest, 100000)
	K.ticks(a, ps, 1)
	check_eq(a.elite_rest, Config.HERETIC_ELITE_REST_TICKS, "its priest dead: the elites rest again")


## An open dungeon with a chapel round tile (20, 12), gathered, its door to the south; the player far off.
func _open(walls: Array[Vector2i] = []) -> Array:
	var d: WorldData = C.open_world(Vector2i(60, 24))
	for c: Vector2i in walls:
		C.wall(d, c)
	var a: Arena = K.kind_arena(d)
	_listen(a)
	a.chapel = Chapel.new()
	a.chapel.floor = Rect2i(17, 9, 7, 7)
	a.chapel._gather(a, [] as Array[Player])
	var p: Player = Player.new()
	p.setup(d, "paladin", C.feet(Vector2i(55, 12)))
	_nodes.append(p)
	return [a, p, [p] as Array[Player]]


## Awake they pray on: the ring closes, and the prayer is done as if nobody had come.
func _check_awake() -> void:
	var made: Array = _open()
	var a: Arena = made[0]
	var ps: Array[Player] = made[2]
	ps[0].sim_position = C.feet(Vector2i(20, 18))
	K.ticks(a, ps, 1)
	a.chapel.flock[0].hp -= 1
	K.ticks(a, ps, 1)
	check(not a.chapel._praying() and a.chapel.prayed == 2, "awake after two ticks (%d)" % a.chapel.prayed)
	ps[0].sim_position = C.feet(Vector2i(55, 12))
	var ring: float = a.chapel.ring_px()
	K.ticks(a, ps, 100)
	check(a.chapel.prayed == 102 and a.chapel.ring_px() < ring, "the prayer goes on (%d), seen or not" % a.chapel.prayed)
	K.ticks(a, ps, Config.CHAPEL_PRAYER_TICKS - 102)
	check_eq(_words(a), [SEEN, DONE] as Array[int], "to its end")


## Close by behind a wall wakes nobody.
func _check_walled() -> void:
	for walled: bool in [false, true]:
		var walls: Array[Vector2i] = []
		for x: int in (range(10, 31) if walled else []):
			walls.append(Vector2i(x, 14))
		var made: Array = _open(walls)
		var a: Arena = made[0]
		var ps: Array[Player] = made[2]
		ps[0].sim_position = C.feet(Vector2i(20, 15))
		var near: float = INF
		for h: HereticSim in a.chapel._all():
			near = minf(near, h.pos.distance_to(ps[0].sim_position))
		K.ticks(a, ps, 5)
		check(near <= Config.CHAPEL_WAKE_PX and a.chapel._praying() == walled, "%.0f px away, a wall between: %s" % [near, walled])


## Seen from CHAPEL_SEEN_PX, no farther.
func _check_far() -> void:
	for more: float in [2.0, -2.0]:
		var made: Array = _open()
		var a: Arena = made[0]
		var ps: Array[Player] = made[2]
		ps[0].sim_position = a.chapel.priest.pos + Vector2(Config.CHAPEL_SEEN_PX + more, 0)
		K.ticks(a, ps, 5)
		check_eq(a.chapel.prayed > 0, more < 0.0, "%.0f px away" % (Config.CHAPEL_SEEN_PX + more))


## The gold ring is drawn by one of the two pictures and never by both, closes tick by tick, and is gone with the prayer.
func _check_rings() -> void:
	var was: bool = DeepWarn.tells
	for deep: bool in [false, true]:
		for end: String in ["done", "broken"]:
			DeepWarn.tells = deep
			var made: Array = _open()
			var a: Arena = made[0]
			var ps: Array[Player] = made[2]
			var ground: Node2D = Node2D.new()
			var figures: Node2D = Node2D.new()
			add_node(ground)
			add_node(figures)
			var flat: HereticKindsView = HereticKindsView.new()
			flat.setup(a, figures, ground)
			var wide: DeepWarn = DeepWarn.new()
			add_node(wide)
			_shows(a, flat, wide, deep, 0.0, "not seen yet")
			ps[0].sim_position = C.feet(Vector2i(20, 18))
			K.ticks(a, ps, 1)
			var last: float = INF
			for i: int in 3:
				var ring: float = a.chapel.ring_px()
				check(ring < last and ring > 0.0, "it closes")
				_shows(a, flat, wide, deep, ring, "at prayer")
				last = ring
				K.ticks(a, ps, 1)
			if end == "done":
				a.chapel.prayed = Config.CHAPEL_PRAYER_TICKS - 1
			else:
				a.hit_heretic(a.chapel.priest, 100000)
			K.ticks(a, ps, 1)
			check_eq(a.chapel.prayed, -1, end)
			_shows(a, flat, wide, deep, 0.0, end)
			flat.clear()
	DeepWarn.tells = was


func _shows(a: Arena, flat: HereticKindsView, wide: DeepWarn, deep: bool, ring: float, what: String) -> void:
	flat._drawn_any = ring <= 0.0
	flat.sync()
	check(flat.prayer_ring() == (0.0 if deep else ring) and flat._drawn_any == (ring > 0.0 and not deep), "%s: the flat picture draws %.1f px, anew each tick (deep: %s)" % [what, flat.prayer_ring(), deep])
	if not deep:
		return
	wide.follow(a, Vector2.INF)
	var gold: Array[DeepSign] = DeepWarn.signs(a).filter(func(g: DeepSign) -> bool: return g.shape == DeepSign.Shape.RING)
	check(gold.size() == int(ring > 0.0) and wide.multimesh.visible_instance_count >= gold.size(), "%s: %d gold rings in the deep picture" % [what, gold.size()])
	if ring > 0.0:
		check(gold[0].at == a.chapel.priest.pos and is_equal_approx(gold[0].wide, ring) and wide.multimesh.visible_instance_count == 1, "%s: round the priest" % what)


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
	check_eq(a.chapel.door, QuietRooms.chapel_door(a.data.world_seed, a.data.size, Config.MAP_DUNGEON), "and knows its door")
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	var far: Vector2i = here + Vector2i(ceili(Config.RUNNER_HEARD_PX / Config.TILE) + 1, 0)
	main.hud._note_texts.clear()
	a.told.emit(SEEN, far, 0)
	a.told.emit(BROKEN, far, 0)
	check(main.hud._note_texts.is_empty(), "far off: nothing is said of it")
	a.told.emit(DONE, here, 0)
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.CHAPEL_DONE]), "come near since: how it ends is said")
	main.hud._note_texts.clear()
	a.told.emit(SEEN, here, 0)
	a.told.emit(BROKEN, far, 0)
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.CHAPEL_BROKEN]), "seen from near: that is said, and its end in its place, wherever the priest got to")
	main.hud._note_texts.clear()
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
	_check_halo(main, a)
	_check_named(main, a)
	_check_shrine_name(main, a)
	# held still by --test-no-spawns they pray on all the same; and a world without a chapel says so
	a.spawning = false
	var so_far: int = a.chapel.prayed
	main._physics_process(1.0 / 60.0)
	check_eq(a.chapel.prayed, so_far + 1, "with --test-no-spawns too")
	a.chapel = null
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=chapel"])))
	main.get_parent().remove_child(main)
	main.free()


## At prayer he is "the priest" first, in the colours of the warning that speaks of him, however far off he is seen; his flock goes unnamed meanwhile.
func _check_named(main: Main, a: Arena) -> void:
	var priest: HereticSim = a.chapel.priest
	var heretics: Dictionary = main._combat_view_of(main.current_map).heretics
	var node: Heretic = heretics[priest.id]
	var stood: Vector2 = main.player.sim_position
	for way: float in [2.0 * Config.TILE, Config.RUNNER_HEARD_PX - 1.0]:
		main.player.sim_position = priest.pos + Vector2(way, 0.0)
		main._update_trick_names()
		check(node.trick_name.visible and node.trick_name.text.begins_with(NamesKo.PRIEST) and node.trick_name._ink == Hud.WARN_INK, "%.0f px off: %s" % [way, node.trick_name.text])
	check_eq(node.trick_name.text, NamesKo.at_prayer(NamesKo.trick(priest) if priest.elite and a.tricks_on else ""), "his trick after it, if he has one")
	for h: HereticSim in a.chapel.flock:
		var other: Heretic = heretics[h.id]
		check(other.trick_name == null or not other.trick_name.visible, "nobody else's name")
	var had: int = a.chapel.prayed
	a.chapel.prayed = -1
	main._update_trick_names()
	check(not node.trick_name.visible or node.trick_name.text == NamesKo.trick(priest) and node.trick_name._ink == UiText.INK, "the prayer over: his trick alone, if near")
	a.chapel.prayed = had
	main.player.sim_position = stood


## The heretics' shrine says what it is to whoever is near while it stands and the corruption spreads.
func _check_shrine_name(main: Main, a: Arena) -> void:
	var stood: Vector2 = main.player.sim_position
	var shrine: Rect2i = a.shrine_rect()
	var tag: PlaceName = main.hud.shrine_name
	var was: Callable = tag.eye
	tag.eye = func(p: Vector2) -> Vector2: return p
	main._ticks_run -= main._ticks_run % Main.SHRINE_LOOK_TICKS
	check_eq(Main.shrine_near(a.data, shrine.end, 3), shrine, "found from its corner")
	check(not Main.shrine_near(a.data, shrine.end + Vector2i(9, 9), 3).has_area(), "not from far off")
	main.player.sim_position = Vector2(shrine.end + Vector2i(1, 1)) * Config.TILE
	main._name_shrine()
	check(tag.visible == main._spread_runs() and (not tag.visible or tag.text == NamesKo.SHRINE_NAMES[WorldData.PLACEABLE_SHRINE]), "near: its name")
	check(main._spread_runs(), "setup: the corruption spreads")
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:  # over it: so many px of the picture, or over its top as that is seen
		MapCam.now = look
		tag.eye = func(p: Vector2, up: float = 0.0) -> Vector2: return p - Vector2(0.0, up * 3.0)
		tag._process(0.0)
		var top: Vector2 = Vector2(shrine.position) * Config.TILE + Vector2(shrine.size) * Config.TILE * Vector2(0.5, 1.0) - Vector2(0.0, 62.0) if look == MapCam.OLD \
			else (Vector2(shrine.position) + Vector2(shrine.size) / 2.0) * Config.TILE - Vector2(0.0, 54.0 * 3.0)
		check((tag.position + Vector2(0.0, HeadName.TOP_Y + UiText.LINE)).distance_to(top) < 1.0, "over its top (%s, %s)" % [tag.position, top])
	for foot: float in [100.0, -5.0] as Array[float]:  # its top is over the picture's edge: the name stays in it, as long as its foot does
		tag.eye = func(_p: Vector2, up: float = 0.0) -> Vector2: return Vector2(200.0, foot - up * 3.0)
		tag._process(0.0)
		var plate: float = tag.position.y + HeadName.TOP_Y
		check((plate >= float(main.hud.step_end()) and plate < 60.0) == (foot > 0.0), "its foot at %.0f: the name at %.0f, under the lines that end at %d" % [foot, plate, main.hud.step_end()])
	tag.eye = func(p: Vector2, up: float = 0.0) -> Vector2: return p + Vector2(0.0, 100.0 - up * 3.0)
	var behind: Array[Vector2] = [tag.middle - Vector2(0.0, 100.0), tag.middle + Vector2(200.0, 0.0)]
	tag.him = func() -> Vector2: return behind[0]
	tag.show_name("", false)
	main._name_shrine()
	tag._process(HeadName.READ_S * 0.9)
	check_eq(tag.modulate.a, 1.0, "over his face, but not read yet: it stays")
	for i: int in 30:
		tag._process(1.0 / 60.0)
	check_eq(tag.modulate.a, 0.0, "read, and over his face: it is gone")
	tag.him = func() -> Vector2: return behind[1]
	for i: int in 60:
		tag._process(1.0 / 60.0)
	check_eq(tag.modulate.a, 1.0, "he stepped aside: it is back")
	var number: Array[Rect2] = [Rect2(tag.place().get_center() - Vector2(0.0, 40.0), Vector2(8.0, 8.0))]
	tag.numbers = func() -> Array[Rect2]: return number
	tag._process(1.0 / 60.0)
	check_eq(tag.modulate.a, 1.0, "a number over it: it stays")
	tag._told = 0.0
	number[0].position = tag.place().get_center()
	tag._process(1.0 / 60.0)
	check_eq(tag.modulate.a, 0.0, "a number behind it: that is seen from its first frame, read or not")
	number.clear()
	for i: int in 20:
		tag._process(1.0 / 60.0)
	check_eq(tag.modulate.a, 0.0, "between two blows it stays away")
	for i: int in 40:
		tag._process(1.0 / 60.0)
	check_eq(tag.modulate.a, 1.0, "the blows over: it is back")
	tag.numbers = Callable()
	tag.him = Callable()
	MapCam.now = MapCam.OLD
	a.data.put_placeable(shrine, WorldData.PLACEABLE_SHRINE_BROKEN)
	main._name_shrine()
	check(not tag.visible, "broken: none")
	a.data.put_placeable(shrine, WorldData.PLACEABLE_SHRINE)
	main._name_shrine()
	main.player.sim_position = Vector2(shrine.end + Vector2i(20, 0)) * Config.TILE
	main._name_shrine()
	check(not tag.visible, "gone from it: none")
	tag.eye = was
	main.player.sim_position = stood


## The halo over the priest at prayer, the bar under it and his marks and his trick's name over it, on a wide dungeon too; the prayer done, all of them go down.
func _check_halo(main: Main, a: Arena) -> void:
	var priest: HereticSim = a.chapel.priest
	var node: Heretic = main._combat_view_of(main.current_map).heretics[priest.id]
	check(node.halo != null and node.halo.visible and node.halo.lit == PrayerHalo.lit_for(a.chapel.fill()), "a halo as full as the prayer has come")
	for h: HereticSim in a.chapel.flock:
		check(main._combat_view_of(main.current_map).heretics[h.id].halo == null, "none over the flock")
	var was: bool = DeepWarn.tells
	DeepWarn.tells = true
	priest.poison_damage = 1
	priest.poison_ticks = 600
	priest.poison_timer = 60
	main._physics_process(1.0 / 60.0)
	node.show_trick("x", true)
	DeepWarn.tells = was
	var top: float = node.halo.position.y - PrayerHalo.RY - 1
	var marks: float = node.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE
	check(node.halo.visible and node.halo.position.y + PrayerHalo.RY + 1 < node.bar.position.y - 1 and marks <= top, "the bar, the halo, the marks (%.0f, %.0f, %.0f)" % [node.bar.position.y, top, marks])
	check(node.trick_name.position.y + HeadName.TOP_Y + UiText.LINE <= marks - EffectMarks.FABLE_SIZE, "and the name")
	var had: int = a.chapel.prayed
	a.chapel.prayed = -1
	main._combat_view_of(main.current_map).sync([main.player], true)
	check(not node.halo.visible and node.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE > marks, "the prayer over: no halo, the marks back on the bar")
	a.chapel.prayed = had
	priest.poison_ticks = 0
