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
	_check_waited_for()
	_check_altar_moved()
	_check_which()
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
	var at: Vector2 = pr.priest.pos
	a.knock_heretic(pr.priest, Vector2.RIGHT, Vector2.RIGHT)
	check(a._push(pr.priest, Vector2.LEFT, 16.0) == 0.0 and pr.priest.pos == at, "nor does a push")
	pr.prayed = Config.PROCESSION_PRAYER_TICKS / 2
	var ring: float = pr.ring_px()
	a.stun_heretic(pr.priest, 10)
	K.ticks(a, ps, 8)
	check_eq(pr.prayed, Config.PROCESSION_PRAYER_TICKS / 2, "stunned he prays no further")
	K.ticks(a, ps, 10)
	check(pr.prayed > Config.PROCESSION_PRAYER_TICKS / 2 and pr.ring_px() < ring and ring < Config.CHAPEL_RING_PX, "then on, the ring closing on him")
	check_eq(a.elite_rest > 0, true, "no other elite meanwhile")
	pr.prayed = Config.PROCESSION_PRAYER_TICKS - 1
	var priest: HereticSim = pr.priest
	var cell: Vector2i = Vector2i((pr.place / Config.TILE).floor())
	var edits: Array[EditLog.WorldEdit] = a.step(ps)
	Spread.put(a.data, edits)
	check(pr.take_events() == ([&"done"] as Array[StringName]) and Procession.ash_taken(a.data) > 0, "done: %d tiles of ash" % Procession.ash_taken(a.data))
	check(edits.all(func(e: EditLog.WorldEdit) -> bool: return (e.cell - cell).length_squared() <= Config.PROCESSION_ASH_TILES ** 2 + 1) and Config.PROCESSION_ASH_TILES == 2,
		"two tiles round him")
	check(pr.source < 0 and not priest.praying and not priest.devout and pr.ring_px() == 0.0, "and it is over: he is an ordinary elite")
	pr.night_over()
	check(pr.take_events().is_empty(), "at daybreak nothing more is said")


func _check_stopped() -> void:
	var made: Array = _called(Village.Kind.NONE)
	var a: Arena = made[0]
	var ps: Array[Player] = made[1]
	for i: int in 600:
		K.ticks(a, ps, 1)
		if a.procession.priest != null:
			break
	check(a.procession.priest != null, "on their way")
	check(a.elite_rest >= Config.HERETIC_ELITE_REST_TICKS - 1, "the elites' rest begins with him (%d)" % a.elite_rest)
	var walks: HereticSim = a.procession.priest
	for i: int in 90:
		ps[0].sim_position = walks.pos + Vector2(24.0, 0.0)
		ps[0].vitals.hp = Config.PLAYER_HP_MAX
		K.ticks(a, ps, 1)
		if not check(not walks.has_target and not walks.telegraphing(), "somebody by him: he minds nobody"):
			break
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
	check(a.heretics.is_empty() and a.procession.source < 0 and a.procession.take_events() == ([&"stopped"] as Array[StringName]),
		"the shrine broken since dusk: nobody comes, and that is said")
	made = _called(Village.Kind.NONE)
	a = made[0]
	ps = made[1]
	a.day = K.pinned("day")
	K.ticks(a, ps, 120)
	check(a.heretics.is_empty() and a.procession.source >= 0 and a.stat("processions") == 0, "not before night")
	made = _called(Village.Kind.NONE)
	a = made[0]
	a.people = 4
	a.procession._set_out(a, [] as Array[Player])
	check_eq(a.procession.waiting.size(), Config.PROCESSION_GUARDS.size() * a.people_pct() / 100 + 1, "more guards for more people")
	check(a.procession.waiting.size() > Config.PROCESSION_GUARDS.size() + 1 and a.procession.waiting[-1] == HereticSim.PRIEST, "he is the last of them still")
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
	check(pr.source < 0 and a.heretics.is_empty() and pr.take_events().is_empty(), "the shrine walled in: nobody comes")
	pr.night_over()
	pr.night_over()
	check_eq(pr.take_events(), [&"none"] as Array[StringName], "at daybreak that is said, once")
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
	var maps: int = 0
	for i: int in (Config.PROCESSION_LOOKS + 3) * Config.PROCESSION_LOOK_TICKS:
		a.spawn_timer = 0
		K.ticks(a, ps, 1)
		maps = maxi(maps, a._way_maps.size())
	check_eq(maps, 1, "the way back from the arena's one map")
	var looked: int = pr._lost.get(h.id, 0)
	check(h.march.is_empty() and looked == Config.PROCESSION_LOOKS, "walled in on the way: it looks %d times and no more" % looked)


## Who waits for them by the shrine or at the place holds them up for some seconds only, and not at all from further off; the elites' rest does.
func _check_waited_for() -> void:
	for row: Array in [[Vector2(20, 0), Config.PROCESSION_HOLD_LOOKS], [Vector2(60, 0), 0]]:
		var by: Vector2 = row[0]
		var looks: int = row[1]
		var made: Array = _called(Village.Kind.NONE)
		var a: Arena = made[0]
		var ps: Array[Player] = made[1]
		a.elite_rest = 90
		ps[0].sim_position = a.spread.sources[a.procession.source].centre_px() + by
		K.ticks(a, ps, 80)
		check(a.stat("processions") == 0, "not while the elites rest")
		a.elite_rest = 0
		var waited: int = 0
		while a.stat("processions") == 0 and waited < 1200:
			K.ticks(a, ps, 1)
			a.elite_rest = 0
			waited += 1
		check(waited > (looks - 1) * Config.NET_TICK_RATE and waited <= (looks + 1) * Config.NET_TICK_RATE, "somebody %s from the shrine: they set out after %d ticks" % [by, waited])
	for v: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		var made: Array = _called(v)
		var a: Arena = made[0]
		var ps: Array[Player] = made[1]
		var way: PackedVector2Array = Procession.way_from(a.data, Arena.spawn_feet(a.spread.sources[a.procession.source].rect.position + Vector2i(0, 1)))
		ps[0].sim_position = way[-1]
		K.ticks(a, ps, (Config.PROCESSION_HOLD_LOOKS + 2) * Config.NET_TICK_RATE)
		check_eq(a.stat("processions"), 1, "village %d: somebody waiting at the place" % v)


## The altar carried off for a while: they wait for it, and the prayer goes on; set down where it lights the place, it ends that.
func _check_altar_moved() -> void:
	var made: Array = _called(Village.Kind.NONE)
	var a: Arena = made[0]
	var ps: Array[Player] = made[1]
	var pr: Procession = a.procession
	for i: int in 90 * 60:
		K.ticks(a, ps, 1)
		if pr.take_events() == ([&"prays"] as Array[StringName]):
			break
	_check_ring(a)
	var had: Rect2i = a.data.altar_rect
	var prayed: int = pr.prayed
	a.data.altar_rect = Rect2i()
	for i: int in 120:
		pr.step(a, ps)
	check(pr.priest != null and pr.prayed == prayed and pr.take_events().is_empty(), "the altar lifted: they wait")
	a.data.altar_rect = had
	pr.step(a, ps)
	check_eq(pr.prayed, prayed + 1, "set down again: he prays on")
	var light: Vector2 = a.safe.center
	a.safe.center = pr.place
	pr.step(a, ps)
	a.safe.center = light
	check(pr.priest == null and pr.take_events() == ([&"stopped"] as Array[StringName]), "set down by him: that is the end of it")
	made = _called(Village.Kind.NONE)
	a = made[0]
	ps = made[1]
	pr = a.procession
	for i: int in 90 * 60:
		K.ticks(a, ps, 1)
		if pr.prayed > 0:
			break
	pr.take_events()
	for i: int in Config.PROCESSION_ASH_MOST:
		a.data.layers[WorldData.Layer.CORRUPTION][i] = Procession.ZONE
	pr.prayed = Config.PROCESSION_PRAYER_TICKS - 1
	check(pr.step(a, ps).is_empty() and pr.source < 0 and pr.take_events() == ([&"stopped"] as Array[StringName]), "no land left to take: not said to be done")


## The ring round him at prayer, drawn on the ground.
func _check_ring(a: Arena) -> void:
	var ground: Node2D = Node2D.new()
	var figures: Node2D = Node2D.new()
	add_node(ground)
	add_node(figures)
	var flat: HereticKindsView = HereticKindsView.new()
	flat.setup(a, figures, ground)
	check(flat.prayer_ring() > 0.0 and flat.prayer_ring() == a.procession.ring_px(), "a ring of %.1f px is drawn round him" % flat.prayer_ring())
	flat.clear()
	_check_halo(a, figures)


## The halo over him fills as he prays; a blow shows at once, more than the second it takes, and the gold left is the truth.
func _check_halo(a: Arena, figures: Node2D) -> void:
	var pr: Procession = a.procession
	var had: int = pr.prayed
	var px: Array[Vector2i] = PrayerHalo.ring()
	check(px[0] == Vector2i(0, -PrayerHalo.RY) and px[px.size() / 4].x > 0 and px[px.size() * 3 / 4].x < 0, "it fills clockwise from its back")
	for c: Vector2i in px:
		check(px.has(Vector2i(-c.x, c.y)) and px.has(Vector2i(c.x, -c.y)) and absi(c.x) <= PrayerHalo.RX and absi(c.y) <= PrayerHalo.RY and c != Vector2i.ZERO, "%s: round and hollow" % c)
	check(PrayerHalo.lit_for(0.0) == 1 and PrayerHalo.lit_for(0.9999) == px.size() - 1 and PrayerHalo.lit_for(1.0) == px.size(), "full when it is done and not before")
	check(Cards3D.WORDS.has(PrayerHalo.NAME), "the 3D picture writes it over the grass")
	var view: CombatView = CombatView.new()
	add_node(view)
	view.setup(a, figures)
	pr.prayed = Config.PROCESSION_PRAYER_TICKS / 2
	view.sync([], true)
	var halo: PrayerHalo = view.heretics[pr.priest.id].halo
	check(halo != null and halo.visible and halo.lit == px.size() / 2 and halo.piece == 0, "half the prayer: half of it gold")
	for h: HereticSim in a.heretics:
		check(h == pr.priest or view.heretics[h.id].halo == null, "nobody else has one")
	pr.prayed -= Config.PROCESSION_BLOW_TICKS
	view.sync([], true)
	var left: int = halo.lit
	check(left == PrayerHalo.lit_for(pr.fill()) and left < px.size() / 2 and halo.piece > 0, "a blow: %d of %d px left" % [left, px.size()])
	check(halo.colour_of(left - 1) in HpBar.GOLD and halo.colour_of(left) == HpBar.NOTCH and halo.colour_of(left + PrayerHalo.PIECE_PX - 1) == HpBar.NOTCH
		and halo.colour_of(left + PrayerHalo.PIECE_PX) == HpBar.LOST, "and a piece of %d px knocked off" % PrayerHalo.PIECE_PX)
	for i: int in PrayerHalo.PIECE_TICKS:
		check(halo.piece > 0, "seen for a moment")
		view.sync([], true)
	check(halo.piece == 0 and halo.lit == left and halo.colour_of(left) == HpBar.LOST, "then gone, what is left the same")
	pr.priest.praying = false
	view.sync([], true)
	check(not halo.visible, "he prays no more: none")
	pr.priest.praying = true
	pr.prayed = had
	view.clear()


## They come from a shrine far off before a near one, of near ones from the farthest; and not while the prayers hold all the land they may.
func _check_which() -> void:
	for v: int in VILLAGES:
		for s: int in 6:
			var sp: CorruptionSpread = Spread.spread_on(s, v)
			var pr: Procession = Procession.new()
			var tiles: Dictionary[int, float] = {}
			for i: int in sp.standing_shrines():
				tiles[i] = Procession._tiles_off(sp.data, sp.sources[i].centre_px())
			var most: float = tiles.values().max()
			for day: int in range(3, 40):
				if pr.call_up(sp, s, day) == Vector2.ZERO:
					continue
				check(tiles[pr.source] >= minf(Config.PROCESSION_FAR_TILES, most), "village %d seed %d: from %.0f tiles off (the farthest %.0f)" % [v, s, tiles[pr.source], most])
				if tiles[pr.source] >= Config.PROCESSION_FAR_TILES:
					var way: PackedVector2Array = Procession.way_from(sp.data, Arena.spawn_feet(sp.sources[pr.source].rect.position + Vector2i(0, 1)))
					check(way.is_empty() or way.size() >= int(Config.PROCESSION_FAR_TILES) - 1, "village %d seed %d: a way of %d tiles" % [v, s, way.size()])
				break
	var sp: CorruptionSpread = Spread.spread_on(1, Village.Kind.NONE)
	var pr: Procession = Procession.new()
	for i: int in Config.PROCESSION_ASH_MOST:
		sp.data.layers[WorldData.Layer.CORRUPTION][i] = Procession.ZONE
	check_eq(pr.call_up(sp, 1, _night(1)), Vector2.ZERO, "all the land they may take is taken: they do not come")
	sp.data.layers[WorldData.Layer.CORRUPTION][0] = 0
	check(pr.call_up(sp, 1, _night(1)) != Vector2.ZERO, "one tile purified: they do")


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
	a.procession.take_events()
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
	check(sp.sources.all(func(s: CorruptionSpread.Source) -> bool: return s.zone != Procession.ZONE) and Procession.ZONE != CorruptionSpread.ENTRANCE2_ZONE,
		"no source's own land counts as theirs")


## The world written and opened again in the middle of the night: before they set out, on the way (some still at the shrine), and at the prayer.
func _check_saved(main: Main) -> void:
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	var ps: Array[Player] = main.players_on(Config.MAP_SURFACE)
	var night: DayClock = K.pinned("night")
	var day: DayClock = a.day
	a.day = night
	for when: String in ["called", "two gone", "all gone", "at prayer"]:
		a.heretics.clear()
		a.elite_rest = 0
		var pr: Procession = Procession.new()
		a.procession = pr
		pr.call_up(a.spread, main.world_seed(), _night(main.world_seed()))
		for t: int in 90 * 60:
			var there: bool = when == "called" or when == "two gone" and pr.guards.size() == 2 or when == "all gone" and pr.priest != null \
				or when == "at prayer" and pr.prayed == 300
			if there:
				break
			a.spawn_timer = 0
			K.ticks(a, ps, 1)
			ps[0].vitals.hp = Config.PLAYER_HP_MAX
		var guards: int = pr.guards.size()
		var saved: WorldSave.Saved = WorldSave.read(main.capture_world())
		if not check(saved.ok() and saved.fitted.is_empty() and saved.procession != null, "%s: written (%s %s)" % [when, saved.error, saved.fitted]):
			continue
		check_eq([saved.procession.shrine, saved.procession.left, saved.procession.prayed, saved.procession.priest != 0],
			[pr.source, guards, pr.prayed, when in ["all gone", "at prayer"]], "%s: as it was" % when)
		WorldSave.apply_arena(a, saved.arenas[Config.MAP_SURFACE])
		var old: HereticSim = a.spawn_heretic(Arena.spawn_feet(a.spread.sources[pr.source].rect.position + Vector2i(1, 0)), HereticSim.KNIFE)
		old.torch = true
		a.heretics.erase(old)
		a.heretics.push_front(old)
		var shut: Dictionary[Vector2i, int] = {}
		if when == "at prayer":  # nor does he who is there need the way
			var shrine: Rect2i = a.spread.sources[pr.source].rect.grow(2)
			for y: int in range(shrine.position.y, shrine.end.y):
				for x: int in range(shrine.position.x, shrine.end.x):
					shut[Vector2i(x, y)] = a.data.get_value(WorldData.Layer.WALL, Vector2i(x, y))
			_wall_round(a.data, a.spread.sources[pr.source].rect.grow(1))
		var on: Procession = Procession.new()
		a.procession = on
		on.from_file(saved.procession)
		check_eq(WorldSave.read(main.capture_world()).procession.left, guards, "%s: written again before a tick, the same" % when)
		if when == "called":
			a.elite_rest = 0
		K.ticks(a, ps, 1)
		check(on.source == pr.source and on.guards.size() >= guards and on.prayed >= pr.prayed and on.take_events().is_empty(), "%s: opened, it goes on" % when)
		check(old.march.is_empty() and not on.guards.has(old), "%s: a torch bearer of an earlier night is none of them" % when)
		a.heretics.erase(old)
		check(on.priest == null or on.priest.devout, "%s: he minds nobody still" % when)
		for c: Vector2i in shut:
			a.data.set_value(WorldData.Layer.WALL, c, shut[c])
		var said: Array[StringName] = []
		var t: int = 0
		while t < 90 * 60 and not said.has(&"done"):
			a.spawn_timer = 0
			K.ticks(a, ps, 1)
			ps[0].vitals.hp = Config.PLAYER_HP_MAX
			on.prayed = maxi(on.prayed, Config.PROCESSION_PRAYER_TICKS - 60) if on.priest != null and on.priest.praying and t > 60 else on.prayed
			said.append_array(on.take_events())
			t += 1
		check_eq(said, ([&"done"] if when == "at prayer" else [&"prays", &"done"]) as Array[StringName], "%s: to its end (%d ticks)" % [when, t])
		check_eq(a.heretics.size(), Config.PROCESSION_GUARDS.size() + 1, "%s: five of them in all" % when)
	var way: PackedVector2Array = Procession.way_from(a.data, Arena.spawn_feet(a.spread.sources[a.spread.standing_shrines()[0]].rect.position + Vector2i(0, 1)))
	Spread.put(a.data, Procession.ash_edits(a.data, Vector2i((way[-1] / Config.TILE).floor())))
	var ash: int = Procession.ash_taken(a.data)
	var saved: WorldSave.Saved = WorldSave.read(main.capture_world())
	if check(ash > 0 and saved.ok() and saved.fitted.is_empty(), "their ash (%d tiles) is written and read as it is (%s %s)" % [ash, saved.error, saved.fitted]):
		var again: WorldData = saved.maps[Config.MAP_SURFACE]
		var from: CorruptionSpread = CorruptionSpread.new()
		from.setup(again, null, again.world_seed, SurfaceGen.ash_zones_of(again))
		var told: Callable = func(s: CorruptionSpread.Source) -> Array: return [s.kind, s.zone, s.rect]
		check(from.sources.map(told) == a.spread.sources.map(told) and Procession.ash_taken(again) == ash, "and opened again it has the same shrines in the same order")
	a.heretics.clear()
	var late: Procession = Procession.new()
	var rec: WorldSave.ProcessionRecord = WorldSave.ProcessionRecord.new()
	rec.shrine = a.spread.standing_shrines()[0]
	for left: int in [0, 2]:
		rec.left = left
		late.from_file(rec)
		late.night_over()
		check(late.record() == null and late.take_events() == ([&"stopped" if left > 0 else &"none"] as Array[StringName]), "over while he is below ground, %d gone" % left)
	a.procession = late
	a.day = day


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
	main.net.role = NetSession.Role.HOST
	main.net.world = main.world
	main.net.day = DayClock.new()
	for i: int in 12:
		main.world_progress().day = i + 1
		if Procession.comes(main.world_seed(), main.sky_day()):
			break
	check(Procession.comes(main.world_seed(), main.sky_day()), "setup: a night of theirs (day %d)" % main.sky_day())
	main._call_procession()
	check(a.procession.source < 0, "and none is called")
	main.net.role = NetSession.Role.OFFLINE
	main.net.world = null
	main.net.day = null
	a.procession.take_events()
	a.heretics.clear()
	_check_saved(main)
	a.heretics.clear()
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=procession"])))
	var priest: HereticSim = a.procession.priest
	priest.pos = main.player.sim_position + Vector2(20.0, 0.0)
	main._update_trick_names()
	check(main._named_elite != priest.id, "no trick is told of him")
	priest.devout = false  # their night over (Procession._over)
	main._update_trick_names()
	check(priest.torch and main._named_elite == priest.id, "left over, he is an elite like the others, torch and all")
	priest.devout = true
	check(priest != null and a.procession.guards.size() == Config.PROCESSION_GUARDS.size() and not priest.march.is_empty()
		and main.player.sim_position.distance_to(a.procession.place) < 9.0 * Config.TILE, "--test-room=procession: they come by")
	main.get_parent().remove_child(main)
	main.free()
