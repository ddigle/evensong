class_name Runner
extends RefCounted
## The last one of a fight runs for help (docs/design/foes.md, 발굴; Config.RUNNER_*; the first dungeon): two of the heretics
## near each other fell within a short while and only a plain knife is left awake, so he leaves the players alone, shouts and runs to the nearest heretic
## who has seen nobody; those near that one then come to where he set out, he with them. Killed on the way he calls nobody; held up, or too long
## under way, he comes back and fights. Once a fight, and nobody who was called runs himself. Nobody new comes up for it. Nothing is saved.

var him: HereticSim = null
## Where he set out, and whom he runs to.
var origin: Vector2i = Vector2i(-1, -1)
var friend: HereticSim = null
var ticks: int = 0
var _way: PackedVector2Array = []
var _now: int = 0
var _fallen: Dictionary[int, Array] = {}  # id: [tick, feet]
var _seeker: HereticSim = null
var _map: WayMap = null


func step(a: Arena) -> void:
	_now += 1
	if him != null:
		_step_run(a)
		return
	for h: HereticSim in a.heretics:
		if not h.alive() and not _fallen.has(h.id):
			_fallen[h.id] = [_now, h.pos]
	for id: int in _fallen.keys():
		var at: int = _fallen[id][0]
		if _now - at > Config.RUNNER_FELL_TICKS and not a.heretics.any(func(h: HereticSim) -> bool: return h.id == id):
			_fallen.erase(id)
	if _seeker != null:
		_look(a)
		return
	var left: HereticSim = _left(a)
	if left != null:
		_seeker = left
		_map = WayMap.new(Aim.feet_cell(left.pos), 0)


## The plain knife that is the only one awake of a fight two others fell in (null: none).
func _left(a: Arena) -> HereticSim:
	if _fallen.size() < 2:
		return null
	for h: HereticSim in a.heretics:
		if not h.alive() or not h.has_target or h.kind != HereticSim.KNIFE or h.elite or h.bearer or h.keeper or h.called or h.post.x >= 0 or not h.march.is_empty():
			continue
		var fell: int = 0
		for row: Array in _fallen.values():
			var at: int = row[0]
			var feet: Vector2 = row[1]
			fell += int(_now - at <= Config.RUNNER_FELL_TICKS and feet.distance_to(h.pos) <= Config.RUNNER_NEAR_PX)
		if fell >= 2 and not a.heretics.any(func(o: HereticSim) -> bool:
				return o != h and o.alive() and o.has_target and o.pos.distance_to(h.pos) <= Config.RUNNER_NEAR_PX):
			return h
	return null


static func _can_be_called(h: HereticSim) -> bool:
	return h.alive() and not h.has_target and not h.praying and not h.keeper and not h.called and h.post.x < 0 and h.march.is_empty()


## The nearest one to run to, on a map that grows some tiles a tick; he fights on meanwhile. None near enough: this fight has no runner.
func _look(a: Arena) -> void:
	if not _seeker.alive() or not _seeker.has_target or not a.heretics.has(_seeker):
		_seeker = null
		_map = null
		return
	_map.grow(a.data, Config.RUNNER_LOOK_STEP)
	var best: PackedVector2Array = []
	var to: HereticSim = null
	for h: HereticSim in a.heretics:
		if h == _seeker or not _can_be_called(h):
			continue
		var way: PackedVector2Array = _map.way(a.data, h.pos, _map.root)
		if not way.is_empty() and way.size() <= Config.RUNNER_WAY_TILES and (to == null or way.size() < best.size()):
			best = way
			to = h
	if to != null:
		best.reverse()
		_set_out(a, _seeker, to, best)
	elif _map.done() or _map.looked() >= Config.RUNNER_LOOK_TILES:
		_forget()


func _set_out(a: Arena, h: HereticSim, to: HereticSim, way: PackedVector2Array) -> void:
	him = h
	friend = to
	origin = _map.root
	ticks = 0
	h.errand = true
	h.called = true
	h.march.clear()
	_way = way
	h.stuck = 0
	a.told.emit(NetProtocol.Note.RUNNER_RUNS, origin, 0)
	a.count("runners")
	_forget()


func _forget() -> void:
	_seeker = null
	_map = null
	for id: int in _fallen:
		_fallen[id][0] = -Config.RUNNER_FELL_TICKS  # counted, for no fight


func _step_run(a: Arena) -> void:
	ticks += 1
	if not him.alive() or not a.heretics.has(him):
		if a.heretics.has(him):
			a.told.emit(NetProtocol.Note.RUNNER_CAUGHT, origin, 0)
			a.count("runners_caught")
		_over()
	elif him.taunted():
		_turn(a)
	elif ticks < Config.RUNNER_SHOUT_TICKS:
		return  # also with his friend beside him: there is always the time to go for him
	elif friend.alive() and a.heretics.has(friend) and him.pos.distance_to(friend.pos) <= Config.RUNNER_THERE_PX:
		_call(a)  # though the friend has seen a player meanwhile: the others round him have not
	elif ticks == Config.RUNNER_SHOUT_TICKS:
		him.march = _way
	elif him.march.is_empty() or ticks >= Config.RUNNER_TICKS:
		_turn(a)


## Back to where he set out, to fight.
func _turn(a: Arena) -> void:
	_send(him)
	a.count("runners_turned")
	_over()


## Those near who have seen nobody go to where he set out (Arena._way_back finds the way: one map for them all), he with them.
func _call(a: Arena) -> void:
	var n: int = 0
	for h: HereticSim in a.heretics:
		if h == him or _can_be_called(h) and h.pos.distance_to(him.pos) <= Config.RUNNER_NEAR_PX:
			_send(h)
			n += 1
	a.told.emit(NetProtocol.Note.RUNNER_CAME, origin, 0)
	a.count("runners_came")
	a.count("runners_called", n - 1)
	_over()


func _send(h: HereticSim) -> void:
	h.called = true
	h.march = PackedVector2Array([WayMap.middle_of(origin)])
	h.march_by = origin
	h.astray = true
	h.look_now = true


func _over() -> void:
	him.errand = false
	him = null
	friend = null


## --test-room=runner: the dungeon filled as it fills by itself, two just fallen beside a plain knife. Returns where to stand
## to be the one he fought (ZERO: nobody came).
func end_of_fight_for_test(a: Arena) -> Vector2:
	a.heretics.clear()
	for i: int in 40:
		if a.alive_heretics() < a.cap() - 2:
			a.try_spawn([] as Array[Player])
	if a.heretics.is_empty():
		return Vector2.ZERO
	var h: HereticSim = a.heretics[0]
	for o: HereticSim in a.heretics:
		if o.kind == HereticSim.KNIFE and not o.elite:
			h = o
			break
	h.kind = HereticSim.KNIFE
	h.elite = false
	h.hp = h.max_hp()
	a.heretics.assign(a.heretics.filter(func(o: HereticSim) -> bool: return o == h or o.pos.distance_to(h.pos) > Config.RUNNER_NEAR_PX))  # nobody to join his fight
	_fallen = {-1: [_now, h.pos], -2: [_now, h.pos]}
	for i: int in 16:
		var at: Vector2 = h.pos + Vector2(2.0 * Config.TILE, 0.0).rotated(TAU * i / 16.0)
		if Movement.can_stand(a.data, at) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(h.pos)):
			return at
	return h.pos
