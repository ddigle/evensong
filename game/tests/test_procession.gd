extends "res://tests/base_test.gd"
## The procession (docs/design/foes.md, 발굴 3): its nights, where it comes from and where to in every kind of village, that it walks there and
## prays, what stops it, the ash (never where the spread may not go, up to its most, purified away), and what the solo game says.

const K := preload("res://tests/test_kinds.gd")
const Spread := preload("res://tests/test_spread.gd")

const VILLAGES: Array[int] = [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_nights()
	for v: int in VILLAGES:
		_check_ways(v)
	_check_walk(Village.Kind.NONE)
	_check_walk(Village.Kind.OAK)
	_check_stopped()
	_check_no_way()
	_check_drawn_off()
	_check_ash()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _check_nights() -> void:
	for s: int in 5:
		var days: Array[int] = []
		for day: int in range(-1, 12 * 4 + Config.PROCESSION_FROM_DAY):
			if Procession.comes(s, day):
				days.append(day)
				check(not PilgrimRoad.comes(day), "seed %d: day %d is not the pilgrims' too" % [s, day])
		var apart: Array[int] = []
		for i: int in range(1, days.size()):
			apart.append(absi(days[i] - days[i - 1] - Config.PROCESSION_EVERY_DAYS))
		check(absi(days.size() - 12 * 4 / Config.PROCESSION_EVERY_DAYS) <= 1 and days[0] >= Config.PROCESSION_FROM_DAY
			and apart.all(func(n: int) -> bool: return n <= 1) and apart.has(0), "seed %d: its nights %s, none of them lost" % [s, days])


## From every shrine there is a way, whose end is open land by the light or the village, and none of it goes through either.
func _check_ways(village: int) -> void:
	for s: int in [1, 2, 5]:
		var sp: CorruptionSpread = Spread.spread_on(s, village)
		var zone: SafeZone = CorruptionSpread.guard_zone(sp.data)
		for i: int in sp.standing_shrines():
			var way: PackedVector2Array = []
			for c: Vector2i in CorruptionSpread.STEPS:
				var feet: Vector2 = Arena.spawn_feet(sp.sources[i].rect.position + c)
				if way.is_empty() and Movement.can_stand(sp.data, feet):
					way = Procession.way_from(sp.data, feet)
			var ok: bool = not way.is_empty()
			for at: Vector2 in way:
				ok = ok and at.distance_to(zone.center) > zone.radius and not Village.rect(sp.data).has_point(Vector2i((at / Config.TILE).floor()))
			check(ok, "village %d seed %d shrine %d: a way of %d tiles" % [village, s, i, way.size()])
			if ok:
				var edits: Array[EditLog.WorldEdit] = Procession.ash_edits(sp.data, Vector2i((way[-1] / Config.TILE).floor()))
				check(edits.size() >= 2, "village %d seed %d shrine %d: land to take there (%d)" % [village, s, i, edits.size() / 2])


## The surface of seed 1 at night with a procession called, and a player far from it all.
func _called(village: int) -> Array:
	var sp: CorruptionSpread = Spread.spread_on(1, village)
	var a: Arena = K.game_arena(sp.data, K.pinned("night"))
	a.spread = sp
	a.procession = Procession.new()
	var day: int = Config.PROCESSION_FROM_DAY
	while not Procession.comes(1, day):
		day += 1
	var from: Vector2 = a.procession.call_up(sp, 1, day)
	check(from != Vector2.ZERO, "called at dusk")
	var p: Player = Player.new()
	p.setup(sp.data, "paladin", sp.data.altar_center_px() + Vector2(0.0, 40.0))
	_nodes.append(p)
	return [a, [p] as Array[Player]]


func _check_walk(village: int) -> void:
	var made: Array = _called(village)
	var a: Arena = made[0]
	var ps: Array[Player] = made[1]
	var pr: Procession = a.procession
	var n: int = 0
	while n < 90 * 60 and pr._events.is_empty():
		K.ticks(a, ps, 1)
		n += 1
	check_eq(pr.take_events(), [&"prays"] as Array[StringName], "village %d: they get there and he prays (%d s)" % [village, n / 60])
	if pr.priest == null:
		return
	check(pr.priest.elite and pr.priest.torch and pr.guards.size() == Config.PROCESSION_GUARDS.size(), "an elite priest, his guards for one player")
	check(pr.priest.pos.distance_to(pr.place) <= Config.PROCESSION_THERE_PX, "at the place")
	for h: HereticSim in pr.guards:
		check(h.pos.distance_to(pr.place) < 6 * Config.TILE, "a guard by him (%.0f px)" % h.pos.distance_to(pr.place))
	check(a.alive_heretics() == a.heretics.size(), "he counts toward the night's cap")
	pr.prayed = Config.PROCESSION_PRAYER_TICKS / 2
	pr.priest.hp -= 1
	K.ticks(a, ps, 1)
	check_eq(pr.prayed, Config.PROCESSION_PRAYER_TICKS / 2 - Config.PROCESSION_BLOW_TICKS + 1, "a blow sets his prayer back")
	pr.priest.state = HereticSim.State.HURT
	pr.priest.state_ticks = 0
	K.ticks(a, ps, HereticSim.hurt_ticks() + 2)
	check(pr.priest.praying and pr.priest.state != HereticSim.State.HURT and pr.priest.pos.distance_to(pr.place) <= Config.PROCESSION_THERE_PX, "but does not move him")
	pr.prayed = Config.PROCESSION_PRAYER_TICKS - 1
	var edits: Array[EditLog.WorldEdit] = a.step(ps)
	Spread.put(a.data, edits)
	check(pr.take_events() == ([&"done"] as Array[StringName]) and Procession.ash_taken(a.data) > 0, "done: %d tiles of ash" % Procession.ash_taken(a.data))
	check(pr.source < 0 and not a.heretics[0].praying, "and it is over")


func _check_stopped() -> void:
	var made: Array = _called(Village.Kind.NONE)
	var a: Arena = made[0]
	var ps: Array[Player] = made[1]
	for i: int in 600:
		K.ticks(a, ps, 1)
		if a.procession.priest != null:
			break
	check(a.procession.priest != null, "on their way")
	a.procession.priest.hp = 0
	a.procession.priest.state = HereticSim.State.DEAD
	K.ticks(a, ps, 1)
	check(a.procession.take_events() == ([&"stopped"] as Array[StringName]) and a.procession.source < 0, "the priest dead: stopped")
	made = _called(Village.Kind.NONE)
	a = made[0]
	ps = made[1]
	var src: CorruptionSpread.Source = a.spread.sources[a.procession.source]
	src.hp = 0
	K.ticks(a, ps, 120)
	check(a.heretics.is_empty() and a.procession.source < 0, "the shrine broken since dusk: nobody comes")
	made = _called(Village.Kind.NONE)
	a = made[0]
	ps = made[1]
	a.day = K.pinned("day")
	K.ticks(a, ps, 120)
	check(a.heretics.is_empty(), "not before night")
	for s: CorruptionSpread.Source in a.spread.sources:
		s.hp = 0
	check_eq(a.procession.call_up(a.spread, 1, _night(1)), Vector2.ZERO, "no shrine left: never again")


## Walled in, the shrine sends nobody that night, and looks for a way no more; and one of them walled in on the way gives up looking.
func _check_no_way() -> void:
	_check_torches_left()
	var made: Array = _called(Village.Kind.NONE)
	var a: Arena = made[0]
	var ps: Array[Player] = made[1]
	var pr: Procession = a.procession
	_wall_round(a.data, a.spread.sources[pr.source].rect.grow(1))
	for i: int in 5 * Config.NET_TICK_RATE:
		a.spawn_timer = 0
		K.ticks(a, ps, 1)
	check(pr.source < 0 and a.heretics.is_empty() and pr.take_events().is_empty(), "the shrine walled in: nobody comes, nothing is said")
	made = _called(Village.Kind.NONE)
	a = made[0]
	ps = made[1]
	pr = a.procession
	while pr.guards.is_empty():
		K.ticks(a, ps, 1)
	var h: HereticSim = pr.guards[0]
	h.march.clear()
	_wall_round(a.data, Rect2i(Aim.feet_cell(h.pos), Vector2i.ONE).grow(1))
	pr.waiting.clear()
	for i: int in (Config.PROCESSION_LOOKS + 3) * Config.PROCESSION_LOOK_TICKS:
		a.spawn_timer = 0
		pr._keep_going(a, h)
		h.clock += 1
	var looked: int = pr._lost.get(h.id, 0)
	check(h.march.is_empty() and looked == Config.PROCESSION_LOOKS, "walled in on the way: it looks %d times and no more" % looked)


## A guard drawn off to the edge of the altar's light goes back to the nearest place of the way, not through the light, and on to its end.
func _check_drawn_off() -> void:
	var a: Arena = _called(Village.Kind.NONE)[0]
	var ps: Array[Player] = []
	var zone: SafeZone = a.safe
	var turns: Array[Vector2] = []
	for i: int in 64:
		var at: Vector2 = zone.center + Vector2(zone.radius + 24.0, 0).rotated(TAU * i / 64.0)
		if Movement.can_stand(a.data, at) and Combat.box_outside_light(a.data, zone, at):
			turns.append(at)
	var tried: int = 0
	for i: int in turns.size() / 2:
		var over: Vector2 = turns[i + turns.size() / 2]  # across the light from it
		var h: HereticSim = a.spawn_heretic(turns[i], &"knife")
		var beyond: PackedVector2Array = Movement.way_to(a.data, over, func(feet: Vector2) -> bool: return feet.distance_to(zone.center) > zone.radius + 72.0, 400,
			func(feet: Vector2) -> bool: return feet.distance_to(zone.center) > zone.radius + 16.0)
		if beyond.is_empty():
			continue
		tried += 1
		h.march = beyond.duplicate()
		h.look_now = false
		a._march_on(h)
		var lit: bool = false
		for t: int in 60 * 60:
			a._step_heretic(h, ps)
			a._grow_way_maps()
			lit = lit or not Combat.box_outside_light(a.data, zone, h.pos)
			if h.march.is_empty():
				break
		check(not lit and h.pos.distance_to(beyond[-1]) < Config.TILE, "from %s round the light to %s (%s)" % [turns[i], beyond[-1], h.pos])
		if tried == 6:
			break
	check(tried >= 4, "setup: places on two sides of the light (%d)" % tried)


func _wall_round(d: WorldData, room: Rect2i) -> void:
	var ring: Rect2i = room.grow(1)
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			if not room.has_point(Vector2i(x, y)) and not Movement.is_blocked(d, Vector2i(x, y)):
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))


func _night(world_seed: int) -> int:
	var day: int = Config.PROCESSION_FROM_DAY
	while not Procession.comes(world_seed, day):
		day += 1
	return day


## Torch bearers with no procession (read from a file whose night is over, or the priest dead before them): ordinary heretics, who fight, fall and
## start nothing.
func _check_torches_left() -> void:
	var made: Array = _called(Village.Kind.NONE)
	var a: Arena = made[0]
	var ps: Array[Player] = made[1]
	a.procession.night_over()
	a.elite_rest = 0
	var way: Vector2 = Arena.spawn_feet(a.spread.sources[a.spread.standing_shrines()[0]].rect.position + Vector2i(0, 1))
	var left: Array[HereticSim] = [a.spawn_heretic(way, HereticSim.KNIFE), a.spawn_heretic(way, HereticSim.PRIEST, true)]
	for h: HereticSim in left:
		h.torch = true
	K.ticks(a, ps, 120)
	check(a.procession.source < 0 and a.procession.priest == null and a.procession.guards.is_empty(), "torches alone make no procession")
	check(left.all(func(h: HereticSim) -> bool: return h.torch and h.march.is_empty() and not h.devout and not h.praying), "they go nowhere and pray for nothing")
	ps[0].sim_position = left[0].pos + Vector2(40.0, 0.0)
	for t: int in 60:
		K.ticks(a, ps, 1)
		ps[0].vitals.hp = Config.PLAYER_HP_MAX
	check(left[0].has_target, "one who comes near is fought")
	for h: HereticSim in left:
		a.hit_heretic(h, 9999)
	K.ticks(a, ps, 60)
	check(a.procession.take_events().is_empty() and a.procession.source < 0, "and their fall is no procession's end")


func _check_ash() -> void:
	var sp: CorruptionSpread = Spread.spread_on(1, Village.Kind.NONE)
	var d: WorldData = sp.data
	var zone: SafeZone = CorruptionSpread.guard_zone(d)
	for i: int in sp.standing_shrines():
		var way: PackedVector2Array = Procession.way_from(d, Arena.spawn_feet(sp.sources[i].rect.position + Vector2i(0, 1)))
		if way.is_empty():
			continue
		var edits: Array[EditLog.WorldEdit] = Procession.ash_edits(d, Vector2i((way[-1] / Config.TILE).floor()))
		for e: EditLog.WorldEdit in edits:
			check(not CorruptionSpread.guarded(d, e.cell, zone), "never where a lit crop would wither")
		Spread.put(d, edits)
	check(Procession.ash_taken(d) > 0 and Procession.ash_taken(d) <= Config.PROCESSION_ASH_MOST, "no more than its most (%d)" % Procession.ash_taken(d))
	var cells: Array[Vector2i] = []
	for i: int in d.layers[WorldData.Layer.CORRUPTION].size():
		if d.layers[WorldData.Layer.CORRUPTION][i] == Procession.ZONE:
			cells.append(Vector2i(i % d.size.x, i / d.size.x))
	Spread.put(d, Purify.edits_for(d, cells))
	check_eq(Procession.ash_taken(d), 0, "purified away")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_procession")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	check(a.procession != null, "the solo game's surface has it")
	main.world.data.progress.day = _night(main.world_seed())
	main.hud._note_texts.clear()
	main._note_daylight(DayClock.Phase.DAY, DayClock.Phase.DUSK)
	check(a.procession.source >= 0 and Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains("행렬")), "said at dusk: %s" % main.hud._note_texts)
	main._note_daylight(DayClock.Phase.DUSK, DayClock.Phase.NIGHT)
	main._note_daylight(DayClock.Phase.NIGHT, DayClock.Phase.DAWN)
	check(a.procession.source >= 0, "still to come till the dawn is over")
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	check(a.procession.source < 0, "then no more, whoever was where")
	a.procession.place = main.world.data.altar_center_px() + Vector2(0.0, 200.0)
	a.procession._events.append(&"prays")
	main._note_procession()
	check(Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains("남쪽에서 기도")), "and where he prays: %s" % main.hud._note_texts)
	main.hud._note_texts.clear()
	main.net.role = NetSession.Role.CLIENT
	a.procession._events.append(&"done")
	main._note_procession()
	check(main.hud._note_texts.is_empty(), "in a session nothing is said of it")
	main.net.role = NetSession.Role.OFFLINE
	a.procession.take_events()
	a.heretics.clear()
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=procession"])))
	var priest: HereticSim = a.procession.priest
	check(priest != null and a.procession.guards.size() == Config.PROCESSION_GUARDS.size() and not priest.march.is_empty()
		and main.player.sim_position.distance_to(a.procession.place) < 9.0 * Config.TILE, "--test-room=procession: they come by")
	main.get_parent().remove_child(main)
	main.free()
