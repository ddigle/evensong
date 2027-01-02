extends "res://tests/base_test.gd"
## The ring an ambush of the second dungeon leaves (docs/design/foes.md "한 물결 더", Config.AMBUSH_MORE): who calls the next wave on it and when it comes, what that leaves, when nothing
## comes of it, and what a screen is told and shows.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const MORE: int = NetProtocol.Note.AMBUSH_MORE

var _nodes: Array[Node] = []
var _says: Array[Array] = []  # note, number


func run() -> Array[String]:
	_check_thrice()
	_check_passes()
	_check_apart()
	_check_nothing()
	_check_first_dungeon()
	_check_purified()
	_check_once_a_day()
	_check_shown()
	for n: Node in _nodes:
		n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


func _arena(map: int = Config.MAP_DUNGEON2) -> Arena:
	var d: WorldData = DungeonGen.build(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[map], map)[0]
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.ambush = Ambush.new()
	a.ambush.setup(QuietRooms.ambushes(d.world_seed, d.size, map))
	_says = []
	a.told.connect(_hears)
	return a


func _hears(note: int, _cell: Vector2i, n: int) -> void:
	_says.append([note, n])


static func _middle(a: Arena) -> Vector2:
	return Arena.spawn_feet(a.ambush.places[0].floor.get_center())


## In the room, off the ring.
static func _aside(a: Arena) -> Vector2:
	return _middle(a) + Vector2(3 * Config.TILE, 0)


static func _tick(a: Arena, ps: Array[Player], n: int) -> void:
	for i: int in n:
		for p: Player in ps:
			p.vitals.hp = Config.PLAYER_HP_MAX
		a.spawn_timer = 0  # nobody but the wave
		K.ticks(a, ps, 1)


## Everybody who comes falls as he comes, till it is over. How many ticks that took.
static func _beat(a: Arena, ps: Array[Player]) -> int:
	var was: int = a.ambush.beaten
	for t: int in 90 * 60:
		for h: HereticSim in a.ambush.came:
			if h.alive():
				a.hit_heretic(h, 9999, ps[0].get_instance_id())
		_tick(a, ps, 1)
		if a.ambush.beaten > was:
			return t
	return -1


func _silver(a: Arena) -> int:
	var n: int = 0
	for e: EditLog.WorldEdit in a.drops_due:
		if e.drop.item == &"ore_silver":
			check(Ambush._on_middle(a.ambush.places[0].middle, e.drop.pos / Config.TILE), "it lies on the ring (%s)" % e.drop.pos)
			n += e.drop.count
	return n


func _check_thrice() -> void:
	var a: Arena = _arena()
	var p: Player = _player(a.data, _middle(a))
	var ps: Array[Player] = [p]
	var first: int = a.ambush.order
	for called: int in 3:
		var where: String = "wave %d" % (called + 1)
		if called > 0:
			_says = []
			_tick(a, ps, 90)
			check(a.ambush.ring == Ambush.Ring.OPEN and a.ambush.sprung == called, "%s: he has stood on it since before it was there: nothing" % where)
			p.teleport(_aside(a))
			_tick(a, ps, 2)
			p.teleport(_middle(a))
			_tick(a, ps, 1)
			check(a.elite_rest > Config.AMBUSH_WARN_TICKS and a.ambush.ring == Ambush.Ring.PROMISED and not a.ambush.under_way(), "%s: stepped on while the elites rest: promised (%d)" % [where, a.elite_rest])
			var wait: int = a.elite_rest - Config.AMBUSH_WARN_TICKS
			_tick(a, ps, wait - 1)
			check(not a.ambush.under_way(), "%s: not before they have rested" % where)
			_tick(a, ps, 1)
			check(a.ambush.under_way() and a.ambush.ring == Ambush.Ring.NONE and a.ambush.order == posmod(first + called, 3), "%s: then it comes, in the next order (%d)" % [where, a.ambush.order])
			check_eq(_says, [[MORE, Ambush.told_of(Ambush.Ring.PROMISED, called - 1)], [MORE, Ambush.told_of(Ambush.Ring.NONE, called)], [NetProtocol.Note.AMBUSHED, a.ambush.order]] as Array[Array], "%s: and is told" % where)
		else:
			_tick(a, ps, 1)
			first = a.ambush.order
		_says = []
		a.drops_due.clear()
		var elites: int = a.stat("elite_kills") + a.stat("bearer_kills")
		check(_beat(a, ps) > 0, "%s: setup: beaten" % where)
		check_eq(a.stat("elite_kills") + a.stat("bearer_kills") - elites, 1, "%s: one who leaves something" % where)
		check_eq(_silver(a), [0, 1, 2][called], "%s: the silver on the ring" % where)  # the elite's own went with the step before
		check_eq(_says[-1], [MORE, Ambush.told_of(Ambush.Ring.OPEN, called)] if called < 2 else [NetProtocol.Note.AMBUSH_BEATEN, 0], "%s: the ring once more, but after the third" % where)
	check(a.ambush.ring == Ambush.Ring.NONE and a.ambush.places[0].rest > Config.AMBUSH_REST_TICKS - 90 * 60, "then the room rests (%d)" % a.ambush.places[0].rest)
	p.teleport(_aside(a))
	_tick(a, ps, Config.HERETIC_ELITE_REST_TICKS)
	p.teleport(_middle(a))
	_tick(a, ps, 5)
	check(a.ambush.sprung == 3 and not a.ambush.under_way(), "and whoever steps there calls nobody")
	check_eq([a.stat("ambush_more"), a.stat("ambush_more_won")], [2, 2], "counted")


## Once a day, whichever room: beaten again the same day it leaves none, the next day it does. One nobody stepped on was not called.
func _check_once_a_day() -> void:
	var a: Arena = _arena()
	a.data.progress = WorldProgress.new()
	a.data.progress.day = 3
	var ps: Array[Player] = [_player(a.data, _aside(a))]
	for row: Array in [[3, false, Ambush.Ring.OPEN], [3, true, Ambush.Ring.OPEN], [3, false, Ambush.Ring.NONE], [4, false, Ambush.Ring.OPEN]]:
		a.data.progress.day = row[0]
		a.elite_rest = 0
		a.ambush.places[0].rest = 0
		ps[0].teleport(_middle(a))
		_tick(a, ps, 1)
		check(_beat(a, ps) > 0, "day %d: setup: beaten" % row[0])
		var calls: bool = row[1]
		check_eq(a.ambush.ring, row[2], "day %d, called before on it: %s" % [row[0], a.ambush.called_day == row[0]])
		ps[0].teleport(_aside(a))
		_tick(a, ps, 1)
		if calls:
			a.elite_rest = 0
			ps[0].teleport(_middle(a))
			_tick(a, ps, 1)
			check(a.ambush.more == 1 and _beat(a, ps) > 0 and a.ambush.ring == Ambush.Ring.OPEN, "the second of the same call is not kept from him by the day")
			ps[0].teleport(_aside(a))
		_tick(a, ps, Config.AMBUSH_MORE_TICKS + 1)
		check(a.ambush.ring == Ambush.Ring.NONE, "day %d: gone by itself" % row[0])


func _won(more: Array[Vector2] = []) -> Array:
	var a: Arena = _arena()
	var ps: Array[Player] = [_player(a.data, _middle(a))]
	_tick(a, ps, 1)
	_beat(a, ps)
	ps[0].teleport(_aside(a))
	for off: Vector2 in more:
		ps.append(_player(a.data, _middle(a) + off))
	_tick(a, ps, 1)
	_says = []
	return [a, ps]


func _check_passes() -> void:
	var w: Array = _won()
	var a: Arena = w[0]
	var ps: Array[Player] = w[1]
	_tick(a, ps, a.ambush.ring_left - 1)
	check(a.ambush.ring == Ambush.Ring.OPEN and _says.is_empty(), "the ring is there to its last tick")
	_tick(a, ps, 1)
	check_eq(_says, [[MORE, Ambush.told_of(Ambush.Ring.NONE, 0)]] as Array[Array], "then it is gone, and that is told")
	ps[0].teleport(_middle(a))
	_tick(a, ps, 60)
	check(a.ambush.sprung == 1 and a.ambush.places[0].rest > 0, "the room rests as ever")


func _check_apart() -> void:
	var w: Array = _won([Vector2(-3 * Config.TILE, 0)] as Array[Vector2])
	var a: Arena = w[0]
	var ps: Array[Player] = w[1]
	var friend: Player = ps[1]
	var out: Vector2 = DungeonGen.arrival_point(a.data)
	friend.teleport(out)
	ps[0].teleport(_middle(a))
	_tick(a, ps, 30)
	check_eq(_says, [[MORE, Ambush.told_of(Ambush.Ring.APART, 0)]] as Array[Array], "one is outside: nothing, said once")
	check(a.ambush.ring == Ambush.Ring.OPEN, "the ring stays open")
	friend.teleport(_aside(a))
	_tick(a, ps, 1)
	check(a.ambush.ring == Ambush.Ring.PROMISED, "he comes in: promised")
	friend.teleport(out)
	_tick(a, ps, a.elite_rest)
	check(a.ambush.ring == Ambush.Ring.NONE and a.ambush.sprung == 1, "gone again when it was to come: nothing comes of it")
	# One who lies there does not count.
	w = _won([Vector2(-3 * Config.TILE, 0)] as Array[Vector2])
	a = w[0]
	ps = w[1]
	ps[1].teleport(out)
	ps[1].take_hit(Config.PLAYER_HP_MAX)
	ps[0].teleport(_middle(a))
	a.spawn_timer = 0
	K.ticks(a, ps, 1)
	check(not ps[1].vitals.alive() and a.ambush.ring == Ambush.Ring.PROMISED, "one who is down outside keeps nobody from it")


func _check_nothing() -> void:
	var w: Array = _won()
	var a: Arena = w[0]
	var ps: Array[Player] = w[1]
	ps[0].teleport(_middle(a))
	_tick(a, ps, 1)
	var room: Rect2i = a.ambush.places[0].floor.grow(1)
	for i: int in room.get_area():
		var c: Vector2i = room.position + Vector2i(i % room.size.x, i / room.size.x)
		if not a.ambush.places[0].floor.has_point(c):
			C.wall(a.data, c)
	_tick(a, ps, a.elite_rest)
	check(a.ambush.ring == Ambush.Ring.NONE and a.ambush.sprung == 1 and a.ambush.places[0].rest > 60 * 60, "walled in by then: nothing, and the room rests on (%d)" % a.ambush.places[0].rest)
	w = _won()
	a = w[0]
	a.ambush.emptied()
	check_eq(a.ambush.ring, Ambush.Ring.NONE, "everybody left the map: gone")


func _check_first_dungeon() -> void:
	var a: Arena = _arena(Config.MAP_DUNGEON)
	var ps: Array[Player] = [_player(a.data, _middle(a))]
	_tick(a, ps, 1)
	_beat(a, ps)
	check(a.ambush.beaten == 1 and a.ambush.ring == Ambush.Ring.NONE and not _says.any(func(s: Array) -> bool: return s[0] == MORE), "the first dungeon's leaves none")


## On purified ground no root has a place to begin: that order is passed over, and the last one comes all the same.
func _check_purified() -> void:
	var w: Array = _won()
	var a: Arena = w[0]
	var ps: Array[Player] = w[1]
	var room: Rect2i = a.ambush.places[0].floor
	for i: int in room.get_area():
		a.data.set_value(WorldData.Layer.CORRUPTION, room.position + Vector2i(i % room.size.x, i / room.size.x), 0)
	ps[0].teleport(_middle(a))
	_tick(a, ps, a.elite_rest)
	check_eq(a.ambush.order, 2, "the order of roots is passed over")


## AmbushRing, what every screen keeps of it, and the words.
func _check_shown() -> void:
	var r: AmbushRing = AmbushRing.new()
	var two: int = Config.MAP_DUNGEON2
	check_eq(r.shown(two, 5), Ambush.Ring.NONE, "none was heard of")
	r.hear(Ambush.told_of(Ambush.Ring.OPEN, 1), Vector2i(7, 8), two, 100)
	check(r.shown(two, 100) == Ambush.Ring.OPEN and r.at == Vector2i(7, 8) and r.left(100) == 1.0, "heard: there, whole")
	check(is_equal_approx(r.left(100 + Config.AMBUSH_MORE_TICKS / 2), 0.5), "half its time on: half of it")
	r.hear(Ambush.told_of(Ambush.Ring.APART, 1), Vector2i(7, 8), two, 300)
	check(r.shown(two, 300) == Ambush.Ring.OPEN and r.since == 100, "somebody is outside: it goes on as it was")
	check_eq(r.shown(two, 101 + Config.AMBUSH_MORE_TICKS + AmbushRing.LATE_TICKS), Ambush.Ring.NONE, "its end never heard: gone by itself")
	r.hear(Ambush.told_of(Ambush.Ring.PROMISED, 1), Vector2i(7, 8), two, 400)
	check_eq(r.shown(two, 400 + Config.AMBUSH_MORE_TICKS * 2), Ambush.Ring.PROMISED, "promised it waits")
	check(r.shown(Config.MAP_SURFACE, 401) == Ambush.Ring.NONE and r.shown(two, 402) == Ambush.Ring.NONE, "left behind: not there when he is back")
	for called: int in 2:
		check(NamesKo.told(MORE, Ambush.told_of(Ambush.Ring.OPEN, called), two).contains("은광석 %d개" % (called + 1)), "what it would leave is said (%d)" % called)
	check(NamesKo.told(MORE, Ambush.told_of(Ambush.Ring.NONE, 1), two).is_empty(), "its end is not")
