extends "res://tests/base_test.gd"
## The heretic who puts out the lamps of the pilgrims' road (● R124; docs/design/foes.md "등불을 끄는 이단"): his nights, that he goes from lamp to lamp and
## what that does, what keeps him from it, that each lamp is put out once a night, and that a world opened again calls nobody anew.

const K := preload("res://tests/test_kinds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")

## So many stand on the two roads, and so many of them on his: the first one's in the village by the oak, the second one's in the one by the river.
const LAMPS: int = 6
const HIS: int = 4
const KINDS: Array[Village.Kind] = [Village.Kind.OAK, Village.Kind.RIVER]

var _nodes: Array[Node] = []


class Made:
	extends RefCounted
	var a: Arena
	var ps: Array[Player] = []
	var him: HereticSim = null


func run() -> Array[String]:
	_check_nights()
	for kind: Village.Kind in KINDS:
		for world_seed: int in [2, 3, 4]:
			_check_round(kind, world_seed)
	_check_few()
	_check_struck()
	_check_once()
	_check_comes_back()
	_check_out_of_sight()
	_check_turns()
	_check_no_way()
	_check_waits()
	_check_dawn()
	_check_felled()
	_check_shown()
	await _check_main()
	await _check_reopened()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## One night in every eight days, two after every second pilgrim's or the next, never a pilgrim's nor a procession's: of thirty nights nine are quiet.
func _check_nights() -> void:
	var kinds: Dictionary[int, bool] = {}
	for s: int in range(1, 61):
		var days: Array = range(-3, 107).filter(func(day: int) -> bool: return Snuffer.comes(s, day))
		check(days.size() == 13 and days.all(func(day: int) -> bool: return not PilgrimRoad.comes(day) and not Procession.comes(s, day)),
			"seed %d: %d nights, all his own" % [s, days.size()])
		for i: int in days.size():
			var due: int = 9 + i * 8
			var day: int = days[i]
			if not check(day == due + int(Procession.comes(s, due)), "seed %d: day %d for %d" % [s, day, due]):
				break
			kinds[posmod(hash([s, Snuffer.SALT, day]), Snuffer.KINDS.size())] = true
		check_eq(range(3, 33).filter(func(day: int) -> bool: return not (PilgrimRoad.comes(day) or Procession.comes(s, day) or Snuffer.comes(s, day))).size(), 9,
			"seed %d: quiet nights of thirty" % s)
	check(kinds.size() == Snuffer.KINDS.size() and not Snuffer.KINDS.has(HereticSim.PRIEST), "one kind or another, no priest")


## The surface with the first `lamps` of its road's lamps standing, nightfall on one of his nights, and a player by the altar.
func _called(lamps: int, world_seed: int = 1, village: Village.Kind = Village.Kind.OAK) -> Made:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = Config.ENTRANCE2_TIER
	for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d)):
		EditLog.apply_to_data(d, e)
	for i: int in lamps:
		var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
		if not left.is_empty():
			d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)
	var a: Arena = K.game_arena(d, K.pinned("night"))
	a.road_on = true
	a.snuffer = Snuffer.new()
	a.snuffer.call_up(world_seed, _night(world_seed))
	var p: Player = Player.new()
	p.setup(d, "paladin", d.altar_center_px() + Vector2(0.0, 40.0))
	_nodes.append(p)
	var out: Made = Made.new()
	out.a = a
	out.ps = [p]
	return out


static func _night(world_seed: int) -> int:
	var day: int = 1
	while not Snuffer.comes(world_seed, day):
		day += 1
	return day


## The lamps that burn, of road `road` or (-1) of both, from the altar outward.
static func _lit(d: WorldData, road: int = -1) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: PilgrimRoad.Post in PilgrimRoad.posts(d):
		if p.lamp.x >= 0 and road in [-1, p.road]:
			out.append(p.lamp)
	return out


static func _reversed(of: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = of.duplicate()
	out.reverse()
	return out


## `n` ticks, nobody else coming up, the edits made; whether `until` came true before they were over.
func _run(a: Arena, ps: Array[Player], n: int, until: Callable = Callable()) -> bool:
	for i: int in n:
		a.spawn_timer = 0
		for e: EditLog.WorldEdit in a.step(ps):
			EditLog.apply_to_data(a.data, e)
		if until.is_valid() and until.call():
			return true
	return false


## He comes half a minute into the night, by the way down, and puts them all out, the outermost first; then he is one like any other.
func _check_round(village: Village.Kind, world_seed: int) -> void:
	var here: String = "village %d seed %d" % [village, world_seed]
	var made: Made = _called(LAMPS, world_seed, village)
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	var s: Snuffer = a.snuffer
	var road: int = int(village == Village.Kind.RIVER)
	var lit: Array[Vector2i] = _lit(a.data, road)
	if not check(lit.size() == HIS and _lit(a.data).size() == LAMPS, "%s: setup: the lamps" % here):
		return
	_run(a, ps, Snuffer.COMES_AFTER_TICKS - 1)
	check(s.him == null and a.heretics.is_empty(), "%s: not yet" % here)
	_run(a, ps, 1)
	if not check(s.him != null and a.heretics.size() == 1, "%s: half a minute into the night he comes" % here):
		return
	var h: HereticSim = s.him
	check(h.elite and h.devout and h.kind == Snuffer.KINDS[posmod(hash([world_seed, Snuffer.SALT, _night(world_seed)]), 4)], "%s: an elite who minds nobody" % here)
	check(h.pos.distance_to(DungeonGen.arrival_below(SurfaceGen.entrance2_rect(a.data) if road == 1 else SurfaceGen.entrance_rect(a.data))) < Config.TILE and a.elite_rest > Config.HERETIC_ELITE_REST_TICKS - 5, "%s: out of the way down, the elites' rest begun" % here)
	var outer: Vector2 = Villagers.feet(lit[-1]) + Vector2(3 * Config.TILE, 0)
	check(PilgrimRoad.guards(a.data, outer), "%s: setup: the lamps keep the night off" % here)
	var at: Array[int] = []
	var order: Array[Vector2i] = _reversed(lit)
	var t: int = 0
	for c: Vector2i in order:
		var before: int = t
		while t < before + 60 * 60 and a.data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_LANTERN:
			_run(a, ps, 1)
			t += 1
		if not check_eq(a.data.get_value(WorldData.Layer.PLACEABLE, c), WorldData.PLACEABLE_LANTERN_OUT, "%s: %s out" % [here, c]):
			return
		check(h.pos.distance_to(Villagers.feet(c)) <= 2.5 * Config.TILE and t - before >= Snuffer.STANDS_TICKS, "%s: he stood by it (%.0f px, %d ticks)" % [here, h.pos.distance_to(Villagers.feet(c)), t - before])
		check_eq(_lit(a.data).size(), LAMPS - at.size() - 1, "%s: one at a time" % here)
		at.append(t)
	check(not PilgrimRoad.guards(a.data, outer), "%s: the night comes up there again" % here)
	print("SNUFFER %s: %s, out after (s) %s; the altar to the outermost %.0f s on foot" % [here, h.kind, at.map(func(n: int) -> String: return "%.1f" % (n / 60.0)),
		a.data.altar_center_px().distance_to(outer) / Config.WALK_SPEED])
	_run(a, ps, 1)
	check(s.lamps.is_empty() and not h.devout and h.alive() and a.stat("lamps_out") == HIS and _lit(a.data).size() == LAMPS - HIS, "%s: all of that road out: an ordinary elite" % here)
	_run(a, ps, Snuffer.COMES_AFTER_TICKS + 120)
	check_eq(a.stat("snuffers"), 1, "%s: no second" % here)


func _check_few() -> void:
	for lamps: int in [Snuffer.LAMPS_LEAST - 1, Snuffer.LAMPS_LEAST]:
		var made: Made = _called(lamps)
		var a: Arena = made.a
		_run(a, made.ps, Snuffer.COMES_AFTER_TICKS + 60)
		check_eq(a.stat("snuffers"), int(lamps == Snuffer.LAMPS_LEAST), "%d lamps" % lamps)
	var made: Made = _called(Snuffer.LAMPS_LEAST, 2, Village.Kind.RIVER)
	_run(made.a, made.ps, Snuffer.COMES_AFTER_TICKS + 60)
	check(_lit(made.a.data, 0).size() == 2 and made.a.snuffer.lamps == _reversed(_lit(made.a.data, 1)), "two and two: the second road's")
	made = _called(LAMPS)
	var a: Arena = made.a
	a.snuffer.call_up(1, _night(1) + 2)
	_run(a, made.ps, Snuffer.COMES_AFTER_TICKS + 120)
	check_eq(a.stat("snuffers"), 0, "another night: nobody")
	made = _called(LAMPS)
	a = made.a
	for c: Vector2i in _lit(a.data).slice(0, 3):
		a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN_OUT)
	_run(a, made.ps, Snuffer.COMES_AFTER_TICKS + 60)
	check_eq(a.stat("snuffers"), 0, "they stand, but only three burn")


## On his way, with the player `off` him.
func _on_his_way(off: Vector2) -> Made:
	var made: Made = _called(LAMPS)
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	check(_run(a, ps, Snuffer.COMES_AFTER_TICKS + 600, func() -> bool: return a.snuffer.stood > 60), "setup: he stands by the first lamp")
	ps[0].sim_position = a.snuffer.him.pos + off
	made.him = a.snuffer.him
	return made


## Somebody beside him: he goes on. A blow: he leaves the lamp and fights; left alone he goes back to it and begins anew.
func _check_struck() -> void:
	var made: Made = _on_his_way(Vector2(24, 0))
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	var h: HereticSim = made.him
	var s: Snuffer = a.snuffer
	var first: Vector2i = s.lamps[0]
	_run(a, ps, 60)
	check(s.stood > 110 and not h.has_target and h.devout, "somebody beside him: he minds nobody")
	a.stun_heretic(h, 20)
	var was: int = s.stood
	_run(a, ps, 10)
	check(s.stood <= was + 1, "stunned he gets no further")
	_run(a, ps, 20)
	a.hit_heretic(h, 1, ps[0].get_instance_id())
	_run(a, ps, 1)
	check(s.stood == 0 and not h.devout and s.ring_px() == 0.0, "a blow breaks it off")
	check(_run(a, ps, 180, func() -> bool: return h.has_target), "he goes for who struck him")
	for i: int in 10 * 60:
		ps[0].vitals.hp = Config.PLAYER_HP_MAX
		h.cooldown = 1000 if i > 4 * 60 else h.cooldown  # no blow of his own for a while either: he has him in sight
		_run(a, ps, 1)
	check(not h.devout and a.data.get_value(WorldData.Layer.PLACEABLE, first) == WorldData.PLACEABLE_LANTERN, "as long as he is there")
	ps[0].sim_position = a.data.altar_center_px()
	_run(a, ps, 60 * 60, func() -> bool: return not h.has_target)
	check(not _run(a, ps, Snuffer.QUIET_TICKS - 5, func() -> bool: return h.devout), "not at once")
	check(_run(a, ps, 60 * 60, func() -> bool: return h.devout), "left alone")
	check(s.stood == 0 and s.lamps[0] == first, "he goes on, the lamp from its beginning")
	check(_run(a, ps, 30 * 60, func() -> bool: return a.data.get_value(WorldData.Layer.PLACEABLE, first) == WorldData.PLACEABLE_LANTERN_OUT), "and puts it out")


## One that somebody takes away before him he passes by.
func _check_once() -> void:
	var made: Made = _on_his_way(Vector2(0, 400))
	var a: Arena = made.a
	var s: Snuffer = a.snuffer
	var all: Array[Vector2i] = s.lamps.duplicate()
	a.data.set_value(WorldData.Layer.PLACEABLE, all[3], WorldData.PLACEABLE_NONE)
	_run(a, made.ps, 120 * 60, func() -> bool: return s.lamps.is_empty())
	check(s.lamps.is_empty() and a.stat("lamps_out") == HIS - 1 and a.data.get_value(WorldData.Layer.PLACEABLE, all[3]) == WorldData.PLACEABLE_NONE, "the one that is gone he passes by (%d out)" % a.stat("lamps_out"))


## Lit again a good way behind him: he does with the lamp he is at, walks back, puts it out once more and goes on where he was; lit a third time it burns on.
func _check_comes_back() -> void:
	var made: Made = _on_his_way(Vector2(0, 400))
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	var h: HereticSim = made.him
	var s: Snuffer = a.snuffer
	var all: Array[Vector2i] = s.lamps.duplicate()
	ps[0].sim_position = a.data.altar_center_px()
	_run(a, ps, 60 * 60, func() -> bool: return s.lamps[0] == all[2] and s.stood > 0)
	_light(a, all[0])
	_run(a, ps, 2)
	check(h.devout and h.startled == 0 and s.stood > 0 and s.lamps == ([all[2], all[0], all[3]] as Array[Vector2i]), "first the one he is at, then the one lit again (%s)" % [s.lamps])
	check(_run(a, ps, 60 * 60, func() -> bool: return s.lamps[0] == all[0]) and _out(a, all[2]) and not h.devout, "that one out he sets off, with an eye on whoever is about")
	var from: Vector2 = h.pos
	_run(a, ps, 60)
	check(h.pos.distance_to(from) > 20.0 and h.pos.distance_to(from) <= h.num("speed") + 1.0, "walking (%.0f px in a second)" % h.pos.distance_to(from))
	check(_run(a, ps, 60 * 60, func() -> bool: return _out(a, all[0])) and h.devout, "nobody there: out once more")
	_light(a, all[0])
	check(_run(a, ps, 60 * 60, func() -> bool: return _out(a, all[3])), "and on to the one he had not come to")
	check(not _out(a, all[0]) and s.lamps.is_empty() and s.him == h and not h.devout, "the third time it burns on; he has done with them")
	_run(a, ps, 120)
	_light(a, all[2])
	check(_run(a, ps, 60 * 60, func() -> bool: return _out(a, all[2])), "done with them, he comes back all the same for one lit again")
	_light(a, all[2])
	_run(a, ps, 60 * 60)
	check(not _out(a, all[2]) and a.stat("lamps_out") == HIS + 2, "that one twice as well, and no more (%d)" % a.stat("lamps_out"))


static func _out(a: Arena, c: Vector2i) -> bool:
	return a.data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_LANTERN_OUT


static func _light(a: Arena, c: Vector2i) -> void:
	a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN)


## Something stands between him and who lit it: he comes round it, and goes for them once he sees them.
func _check_out_of_sight() -> void:
	var made: Made = _on_his_way(Vector2(0, 400))
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	var h: HereticSim = made.him
	var s: Snuffer = a.snuffer
	var all: Array[Vector2i] = s.lamps.duplicate()
	ps[0].sim_position = a.data.altar_center_px()
	_run(a, ps, 60 * 60, func() -> bool: return s.lamps[0] == all[1] and s.stood > 60)
	var mid: Vector2i = (all[0] + all[1]) / 2
	for off: int in range(-3, 4):
		var c: Vector2i = mid + (Vector2i(0, off) if absi(all[0].x - all[1].x) > absi(all[0].y - all[1].y) else Vector2i(off, 0))
		a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_VILLAGE)
	ps[0].sim_position = Villagers.feet(all[0]) + Vector2(0, 14)
	check(not Combat.line_clear(a.data, Combat.body_point(h.pos), Combat.body_point(ps[0].sim_position)), "setup: they do not see each other")
	_light(a, all[0])
	_run(a, ps, 1)
	check(h.startled > 0 and not h.devout and s.stood == 0 and s.lamps[0] == all[0] and not h.march.is_empty(), "he turns round and sets off for it at once")
	_run(a, ps, 30)
	check(not h.has_target, "setup: still out of sight")
	check(_run(a, ps, 20 * 60, func() -> bool: return h.has_target and h.target_id == ps[0].get_instance_id()), "round it he goes for who lit it")


## Lit again right behind him: he turns on who did it, with a "!" over him; once that one is gone he puts out the one lit, then goes on to the next.
func _check_turns() -> void:
	var made: Made = _on_his_way(Vector2(0, 24))
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	var h: HereticSim = made.him
	var s: Snuffer = a.snuffer
	var all: Array[Vector2i] = s.lamps.duplicate()
	_run(a, ps, 60 * 60, func() -> bool: return s.lamps[0] == all[1] and s.stood > 60)
	var far: Player = Player.new()
	far.setup(a.data, "archer", a.data.altar_center_px())
	_nodes.append(far)
	ps.push_front(far)
	ps[1].sim_position = Villagers.feet(all[0]) + Vector2(0, 14)
	_run(a, ps, 60)
	check(h.devout and not h.has_target, "setup: he stands by the second")
	a.data.set_value(WorldData.Layer.PLACEABLE, all[0], WorldData.PLACEABLE_LANTERN)
	_run(a, ps, 1)
	check(not h.devout and s.stood == 0 and h.alert_by == ps[1].get_instance_id() and h.startled > 0, "he turns on who lit it")
	check(NetProtocol.enemy_of(h, 500).taunted and not h.taunted(), "the mark over him goes to the others too")
	check(_run(a, ps, 180, func() -> bool: return h.has_target and h.target_id == ps[1].get_instance_id()), "and goes for them")
	_run(a, ps, Snuffer.STARTLED_TICKS)
	check(h.startled == 0, "the mark is gone again")
	ps[1].sim_position = a.data.altar_center_px()
	check(_run(a, ps, 60 * 60, func() -> bool: return _out(a, all[0])), "they ran: he puts it out again")
	check(s.lamps[0] == all[1] and h.devout, "and on to the next")
	_run(a, ps, 60 * 60, func() -> bool: return s.stood > 0)
	_light(a, all[0])
	_run(a, ps, 1)
	check(h.startled > 0 and not h.devout and s.stood == 0 and s.lamps[0] == all[1], "a third time he looks round, and lets that one burn")
	check(_run(a, ps, 60 * 60, func() -> bool: return _out(a, all[1])), "that one too")


## Walled in, a lamp is safe: he looks some times and goes on to the next.
func _check_no_way() -> void:
	var made: Made = _on_his_way(Vector2(0, 400))
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	var s: Snuffer = a.snuffer
	var all: Array[Vector2i] = s.lamps.duplicate()
	var ring: Rect2i = Rect2i(all[1], Vector2i.ONE).grow(2)
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			if not ring.grow(-1).has_point(Vector2i(x, y)):
				a.data.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	_run(a, ps, 200 * 60, func() -> bool: return s.him == null)
	check(_lit(a.data, 0) == ([all[1]] as Array[Vector2i]) and a.stat("lamps_out") == HIS - 1, "walled in it burns on, the others are out (%s)" % [_lit(a.data)])


## Who stands on the step of the way down keeps him in for some looks only; the elites' rest and the day do.
func _check_waits() -> void:
	var made: Made = _called(LAMPS)
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	a.elite_rest = Snuffer.COMES_AFTER_TICKS + 600
	_run(a, ps, Snuffer.COMES_AFTER_TICKS + 590)
	check(a.stat("snuffers") == 0, "not while the elites rest")
	ps[0].sim_position = DungeonGen.arrival_below(SurfaceGen.entrance_rect(a.data)) + Vector2(10, 10)
	_run(a, ps, Config.PROCESSION_HOLD_LOOKS * 60)
	check(a.stat("snuffers") == 0, "nor on top of somebody")
	_run(a, ps, 130)
	check(a.stat("snuffers") == 1, "but he does not wait for ever")
	made = _called(LAMPS)
	a = made.a
	a.day = K.pinned("day")
	_run(a, made.ps, Snuffer.COMES_AFTER_TICKS + 120)
	check(a.stat("snuffers") == 0 and a.snuffer._day > 0, "not by day; the evening he was called on he is still to come")


func _check_dawn() -> void:
	var made: Made = _on_his_way(Vector2(0, 400))
	var a: Arena = made.a
	var h: HereticSim = made.him
	check(h.prayer > 0, "setup: a guest is told how long he has stood there")
	a.snuffer._times[a.snuffer.lamps[0]] = 1
	a.day = K.pinned("day")
	_run(a, made.ps, 2)
	check(a.snuffer._times.is_empty(), "what he did is not counted on another night")
	check(a.snuffer.him == null and not h.devout and h.prayer == 0 and a.stat("lamps_out") == 0, "the night over he lets it be, and there is no ring any more")
	a.day = K.pinned("night")
	_run(a, made.ps, Snuffer.COMES_AFTER_TICKS + 120)
	check(a.snuffer.him == null and a.stat("snuffers") == 1, "and the next night is not his unless he is called")


func _check_felled() -> void:
	var made: Made = _on_his_way(Vector2(24, 0))
	var a: Arena = made.a
	var ps: Array[Player] = made.ps
	a.hit_heretic(made.him, 100000, ps[0].get_instance_id())
	_run(a, ps, Snuffer.COMES_AFTER_TICKS + 120)
	check(a.stat("snuffers_felled") == 1 and a.stat("snuffers") == 1 and _lit(a.data).size() == LAMPS, "felled in time: every lamp burns, and nobody else comes")


## Beside the lamp: the ring closing on him and the halo, as of one at prayer.
func _check_shown() -> void:
	var made: Made = _on_his_way(Vector2(24, 0))
	var a: Arena = made.a
	var s: Snuffer = a.snuffer
	var ground: Node2D = Node2D.new()
	var figures: Node2D = Node2D.new()
	add_node(ground)
	add_node(figures)
	var flat: HereticKindsView = HereticKindsView.new()
	flat.setup(a, figures, ground)
	var ring: float = flat.prayer_ring()
	check(ring == s.ring_px() and ring > 0.0 and ring < Config.CHAPEL_RING_PX and HereticKindsView.at_prayer(a) == s.him and HereticKindsView.prayer(a) == s.fill(), "his ring (%.1f px)" % ring)
	_run(a, made.ps, 120)
	check(flat.prayer_ring() < ring and s.fill() > 0.3, "closing on him")
	s.stood = 0
	check(flat.prayer_ring() == 0.0 and HereticKindsView.at_prayer(a) == null, "on the way he has none")
	flat.clear()


static func _dir() -> String:
	var dir: String = OS.get_temp_dir().path_join("evensong_test_snuffer_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


func _open(dir: String, more: Array[String] = []) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=lamps", "--character=hero"] + more))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
		main.ensure_combat(Config.MAP_SURFACE)
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var dir: String = _dir()
	var main: Main = await _open(dir, ["--class=paladin"])
	main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	main.world_progress().day = _night(main.world_seed())
	main._note_daylight(DayClock.Phase.DAY, DayClock.Phase.DUSK)
	check(a.snuffer != null and a.snuffer._day == main.world_progress().day, "alone he is called at dusk")
	a.snuffer.call_up(1, -1)
	main.net.role = NetSession.Role.HOST
	main.net.world = main.world
	main.net.day = DayClock.new()
	main._call_snuffer()
	check(a.snuffer._day == 0, "in a session the host's own clock calls him")
	main.net.role = NetSession.Role.OFFLINE
	main.net.world = null
	main.net.day = null
	CliOptions.current().test_snuffer = LAMPS
	main.day_clock.pin("night")
	main.put_test_snuffer(LAMPS)
	var h: HereticSim = a.snuffer.him
	if check(h != null and main.player.sim_position.distance_to(Villagers.feet(a.snuffer.lamps[0])) < 5.0 * Config.TILE, "--test-snuffer: he is on his way, the player by the outermost lamp"):
		var c: Vector2i = a.snuffer.lamps[0]
		h.pos = main.player.sim_position + Vector2(20, 0)
		main._ticks_run = 0
		main.step_road()
		a.snuffer.stood = 100
		main.combat_views[Config.MAP_SURFACE].sync([], true)
		main._update_trick_names()
		var node: Heretic = main.combat_views[Config.MAP_SURFACE].heretics[h.id]
		check(node.trick_name != null and node.trick_name.visible and node.trick_name.text == NamesKo.SNUFFER, "what he does is over his head")
		check(node.halo != null and node.halo.visible, "and the halo")
		for his: Array in [["on his way", true, false], ["in a fight", false, false], ["done with the lamps", false, true]]:
			a.snuffer.stood = 0
			h.devout = his[1]
			if his[2]:
				a.snuffer._over()
			node.show_trick("-", true)
			main._update_trick_names()
			check(node.trick_name.visible and node.trick_name.text == NamesKo.SNUFFER, "%s he keeps his name (%s)" % [his[0], node.trick_name.text])
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN_OUT))
		main.step_road()
		check(main.hud._note_texts.has(NamesKo.road_out(Morning.middle_px(c) - main.player.sim_position)), "a lamp out is told: %s" % [main.hud._note_texts])
	CliOptions.current().test_snuffer = 0
	check(CliOptions.parse(PackedStringArray(["--test-snuffer=6"])).test_snuffer == 6 and not CliOptions.parse(PackedStringArray(["--test-snuffer=3"])).errors.is_empty(), "--test-snuffer")
	_quit(main)
	SaveWorldTest._remove_dir(dir)


## A world closed on his night and opened again, in the dusk he was called in or later: nobody is called anew.
func _check_reopened() -> void:
	Village.new_kind = Village.Kind.OAK
	for hour: int in [Config.DAY_TICKS - Config.DUSK_TICKS / 2, Config.DAY_TICKS + 60]:
		var dir: String = _dir()
		var main: Main = await _open(dir, ["--class=paladin"])
		main.put_test_road(LAMPS)
		main.world_progress().day = _night(main.world_seed())
		main.day_clock.set_ticks(hour)
		main._call_snuffer()
		var day: int = main.world_progress().day
		check(main.arenas[Config.MAP_SURFACE].snuffer._day == day, "setup: called")
		_quit(main)
		main = await _open(dir)
		var a: Arena = main.arenas[Config.MAP_SURFACE]
		check(main.loaded != null and main.world_progress().day == day and main.day_clock.phase() != DayClock.Phase.DAY and _lit(main.world.data).size() == HIS,
			"opened again on that night (%s)" % main.day_clock.describe())
		for i: int in 5:
			main._physics_process(1.0 / 60.0)
		a.day = K.pinned("night")
		a.elite_rest = 0
		_run(a, [main.player] as Array[Player], Snuffer.COMES_AFTER_TICKS + 120)
		check(a.snuffer._day == 0 and a.stat("snuffers") == 0, "nobody comes a second time")
		_quit(main)
		SaveWorldTest._remove_dir(dir)
