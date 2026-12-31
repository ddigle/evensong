extends "res://tests/base_test.gd"
## A world's first visit to the first dungeon (docs/design/foes.md "첫 방문"; FirstVisit): of the hauler, the rooms with steps in them and those at prayer one
## begins at a time, the others wait till it is over and a while more, and none is left out; seen, nobody is taken away; once all are up again it is as ever.

const K := preload("res://tests/test_kinds.gd")
const RUNS: int = NetProtocol.Note.HAULER_RUNS
const GONE: int = NetProtocol.Note.HAULER_GONE
const STEPS: int = NetProtocol.Note.AMBUSHED
const PRAYS: int = NetProtocol.Note.CHAPEL_SEEN

var _nodes: Array[Node] = []
var _a: Arena
var _p: Player
var _ps: Array[Player] = []
var _w: WorldProgress
## What the arena said, with the tick it said it at.
var _heard: Array[Vector2i] = []
var _t: int = 0


func run() -> Array[String]:
	for s: int in [3, 4, 9]:
		_check_hauler_first(s)
	_check_chapel_first(3)
	_check_steps(3)
	_check_seen(3)
	_check_over(3)
	_check_at_most()
	_check_without()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## The first dungeon of world `s` under a new map, somebody just come down.
func _down(s: int, first: bool = true) -> void:
	var d: WorldData = DungeonGen.generate(s, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON])
	_a = Arena.new()
	_a.setup(d, d.world_seed)
	WorldRules.setup_arena(_a, K.pinned("day"), null, CliOptions.new())
	_w = WorldProgress.new()
	_a.hauler.give(_w)
	if first:
		_a.first_visit.give(_w)
	_heard.clear()
	_t = 0
	_a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: _heard.append(Vector2i(note, _t)))
	_p = Player.new()
	_p.setup(d, "paladin", DungeonGen.arrival_point(d))
	_nodes.append(_p)
	_ps = [_p]


## `n` ticks with nobody else coming up and nobody hurt, or till `until`.
func _go(n: int, until: Callable = Callable()) -> bool:
	for i: int in n:
		_a.spawn_timer = _t % Config.NET_TICK_RATE  # what looks once a second still does
		_t += 1
		_p.vitals.hp = Config.PLAYER_HP_MAX
		K.ticks(_a, _ps, 1)
		if until.is_valid() and until.call():
			return true
	return false


func _said(note: int) -> int:
	for v: Vector2i in _heard:
		if v.x == note:
			return v.y
	return -1


func _home() -> void:
	_p.sim_position = DungeonGen.arrival_point(_a.data)


## Beside `him`, `tiles` off, in his sight and out of `not_seen`'s.
func _before(him: HereticSim, tiles: int, not_seen: Array[HereticSim] = []) -> bool:
	for turn: int in 32:
		var feet: Vector2 = him.pos + Vector2(tiles * Config.TILE, 0.0).rotated(TAU * turn / 32.0)
		if Movement.can_stand(_a.data, feet) and Combat.line_clear(_a.data, Combat.body_point(feet), Combat.body_point(him.pos)) \
				and not not_seen.any(func(h: HereticSim) -> bool: return Combat.line_clear(_a.data, Combat.body_point(feet), Combat.body_point(h.pos))):
			_p.sim_position = feet
			return true
	return false


func _runs() -> bool:
	return _a.hauler.him != null and _a.hauler.does != Hauler.Does.WAITS


## Both stand there as somebody comes in; he is found, the flock is gone and comes back once he has been gone a while.
func _check_hauler_first(s: int) -> void:
	_down(s)
	_go(120)
	if not check(_a.hauler.him != null and _a.chapel.gathered(), "world %d: setup: both are there" % s):
		return
	var flock: Array[HereticSim] = _a.chapel._all()
	if not check(_before(_a.hauler.him, 6, flock), "world %d: setup: somebody finds him" % s):
		return
	_go(3)
	check(_said(RUNS) >= 0 and _runs(), "world %d: he runs" % s)
	check(not _a.chapel.gathered() and not flock.any(func(h: HereticSim) -> bool: return _a.heretics.has(h)), "world %d: nobody is at prayer meanwhile" % s)
	_home()
	check(_go(120 * 60, func() -> bool: return _a.hauler.him == null), "world %d: setup: he is gone" % s)
	var over: int = _t
	check(not _go(FirstVisit.HOLDS_TICKS - 5, func() -> bool: return _a.chapel.gathered()), "world %d: a while more" % s)
	check(_go(10 * 60, func() -> bool: return _a.chapel.gathered()), "world %d: then they are at prayer again (%d ticks)" % [s, _t - over])
	check(_said(PRAYS) < 0 and _w.tale(FirstVisit.KEY) == 0, "world %d: and nothing was said of them; the visit is not over" % s)


## They are found first: he waits, his load is still to come, and he comes.
func _check_chapel_first(s: int) -> void:
	_down(s)
	_go(120)
	var him: HereticSim = _a.hauler.him
	check(_before(_a.chapel.priest, 7, [him] as Array[HereticSim]), "setup: somebody sees them")
	_go(3)
	check(_said(PRAYS) >= 0 and _a.hauler.him == null and not _a.heretics.has(him) and not _w.marked(WorldProgress.MARK_LADEN), "he is not there meanwhile, his load still to come")
	check(_a.chapel.gathered() and _a.chapel.prayed > 0, "they pray on")
	_home()
	check(not _go(Config.CHAPEL_PRAYER_TICKS + FirstVisit.HOLDS_TICKS - 60, func() -> bool: return _a.hauler.him != null), "nor till a while after")
	check(_go(20 * 60, func() -> bool: return _a.hauler.him != null) and _said(GONE) < 0, "then he comes")


## A room walked into meanwhile is quiet, and stays so for whoever stands in it; left and walked into again there are steps.
func _check_steps(s: int) -> void:
	_down(s)
	_go(120)
	var room: Rect2i = _a.ambush.places[0].floor
	var middle: Vector2 = Arena.spawn_feet(room.get_center())
	_a.first_visit.begun(FirstVisit.HAULER)
	_p.sim_position = middle
	_a.heretics.clear()
	_go(FirstVisit.HOLDS_TICKS + 20 * 60)
	check(not _a.first_visit.holds(FirstVisit.AMBUSH) and _said(STEPS) < 0, "nobody's steps are heard by who stands there, however long")
	_a.elite_rest = 0
	_p.sim_position = Arena.spawn_feet(Vector2i(room.position.x, room.get_center().y))
	_go(5)
	_p.sim_position = middle
	_go(5)
	check(_said(STEPS) < 0, "nor by who goes round in it")
	_home()
	_go(5)
	_p.sim_position = middle
	_go(5)
	check(_said(STEPS) >= 0 and _a.first_visit.last == FirstVisit.AMBUSH, "left, and walked into again")
	check(_a.first_visit.holds(FirstVisit.HAULER) and _a.first_visit.holds(FirstVisit.CHAPEL) and not _a.first_visit.holds(FirstVisit.AMBUSH), "now the others wait")


## In sight nobody vanishes; found so, he runs all the same.
func _check_seen(s: int) -> void:
	_down(s)
	_go(120)
	var him: HereticSim = _a.hauler.him
	check(_before(him, 11) or _before(him, 12) or _before(him, 10), "setup: in sight, too far for him")
	_a.first_visit._look_in = 8  # come into sight only just now
	_a.first_visit.begun(FirstVisit.CHAPEL)
	_go(60)
	check(_a.hauler.him == him and _a.heretics.has(him) and not _runs(), "he stands there still")
	var priest: HereticSim = _a.chapel.priest
	check(priest != null, "setup: they too")
	_a.chapel.prayed = 0
	_down(s)
	_go(120)
	priest = _a.chapel.priest
	check(_before(priest, 13) or _before(priest, 14), "setup: in sight, too far for the prayer to begin")
	_a.first_visit.begun(FirstVisit.HAULER)
	_go(60)
	check(_a.chapel.priest == priest and _a.heretics.has(priest) and _a.chapel.prayed == 0, "nor do they vanish")
	_home()
	_go(60)
	check(_a.chapel.priest == priest and _a.heretics.has(priest), "nor later, out of sight: somebody has seen them")
	him = _a.hauler.him
	_a.first_visit.begun(FirstVisit.CHAPEL)
	_go(60)
	check(_a.hauler.him == null and not _a.heretics.has(him), "whom nobody saw is taken off")


## Everybody up again: if something began it was the first visit, and from now on nobody waits; if nothing did it is still to come.
func _check_over(s: int) -> void:
	_down(s)
	_go(120)
	_a.on_emptied()
	check_eq(_w.tale(FirstVisit.KEY), 0, "in and out again: it counts for nothing")
	_go(120)
	_a.first_visit.begun(FirstVisit.HAULER)
	_a.on_emptied()
	check_eq([_w.tale(FirstVisit.KEY), _a.first_visit.last], [1, &""], "something began: that was it")
	_go(120)
	_a.first_visit.begun(FirstVisit.HAULER)
	check(not _a.first_visit.holds(FirstVisit.CHAPEL) and _a.chapel.gathered() and _a.hauler.him != null, "the next time nobody waits")
	_go(60)
	check(_a.chapel.gathered(), "and nobody is taken away")


## One that never ends (who was left standing) keeps the others only so long.
func _check_at_most() -> void:
	_down(3)
	_a.first_visit.begun(FirstVisit.AMBUSH)
	var h: HereticSim = _a.spawn_heretic(_p.sim_position + Vector2(200, 0), HereticSim.KNIFE)
	_a.ambush.came = [h]
	h.has_target = true
	for i: int in FirstVisit.MOST_TICKS - 1:
		_a.first_visit.step(_a, _ps)
	check(_a.ambush.fought() and _a.first_visit.holds(FirstVisit.CHAPEL) and _a.first_visit._rest == FirstVisit.HOLDS_TICKS, "as long as it is fought the others wait")
	for i: int in FirstVisit.HOLDS_TICKS + 1:
		_a.first_visit.step(_a, _ps)
	check(_a.ambush.fought() and not _a.first_visit.holds(FirstVisit.CHAPEL), "but not for good")


## Nobody gave it a world: as ever.
func _check_without() -> void:
	_down(3, false)
	_go(120)
	_a.first_visit.begun(FirstVisit.HAULER)
	_go(60)
	check(not _a.first_visit.holds(FirstVisit.CHAPEL) and _a.chapel.gathered(), "without a world nobody waits")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_first_visit")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main.travel(Config.MAP_DUNGEON)
	main._physics_process(1.0 / 60.0)
	main._mark_the_day()
	var f: FirstVisit = main.arenas[Config.MAP_DUNGEON].first_visit
	check(f != null and f.progress == main.world_progress() and f.on(), "alone it has the world")
	check(main.arenas[Config.MAP_SURFACE].first_visit == null, "the first dungeon's alone")
	f.begun(FirstVisit.CHAPEL)
	main.travel(Config.MAP_SURFACE)
	main._physics_process(1.0 / 60.0)
	check_eq(main.world_progress().tale(FirstVisit.KEY), 1, "up again: the first visit is over")
	main.net.role = NetSession.Role.CLIENT
	main._mark_the_day()
	check(f.progress == null, "a guest's machine holds nobody: the host does")
	main.net.role = NetSession.Role.OFFLINE
