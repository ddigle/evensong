extends "res://tests/base_test.gd"
## The local player in the village's dance (world/dance_along.gd): who goes round with the ring hops and is counted, once a turn; not who goes the other
## way, cuts across, stands, dashes, was hit or has something else to do. In the game only his figure moves by it, and he is spoken to once a day.

const MIDDLE: Vector2 = Vector2(400, 300)


func run() -> Array[String]:
	_check_with()
	_check_without()
	_check_bounds()
	_check_fights()
	_check_cost()
	await _check_main()
	return failures


## Goes through turns `first`..`last` as `at` says (tick, feet -> feet); returns [rounds, the highest hop].
func _go(d: DanceAlong, first: int, last: int, at: Callable, free: bool = true) -> Array[float]:
	var feet: Vector2 = Feast.point(MIDDLE, 1.0)
	var most: float = 0.0
	var told: int = 0
	for t: int in range(Feast.TURNS_FROM + first * Feast.TURN_TICKS, Feast.TURNS_FROM + (last + 1) * Feast.TURN_TICKS):
		feet = at.call(t, feet)
		told += 1 if d.step(t, feet, MIDDLE, free) else 0
		most = maxf(most, d.hop)
	check_eq(told, d.rounds, "each round told of once")
	return [d.rounds, most]


## As the keys take him: eight ways, `speed` px/s.
func _walk(t: int, feet: Vector2, speed: float, back: bool = false) -> Vector2:
	var way: Vector2i = DanceAlong.steer(t + (Feast.TURN_TICKS if back else 0), feet, MIDDLE)
	return feet + Vector2(way).normalized() * speed / Config.NET_TICK_RATE


func _check_with() -> void:
	for speed: float in [Config.WALK_SPEED, Config.VILLAGER_SPEED * Feast.PACE] as Array[float]:
		var got: Array[float] = _go(DanceAlong.new(), 0, 3, func(t: int, feet: Vector2) -> Vector2: return _walk(t, feet, speed))
		check(got[0] == 4.0 and got[1] > DanceAlong.HOP.x and got[1] <= DanceAlong.HOP.y, "with them at %.0f px/s, either way round: %s" % [speed, got])
	var d: DanceAlong = DanceAlong.new()
	var feet: Vector2 = Feast.point(MIDDLE, 0.0)
	var rest: int = Feast.TURNS_FROM + Feast.round_ticks()
	for t: int in range(Feast.TURNS_FROM, rest) + ([rest + 2, rest + 1, rest + 2, rest + 3] as Array[int]):
		feet = _walk(t, feet, Config.WALK_SPEED)
		d.step(t, feet, MIDDLE, true)
	check_eq(d.rounds, 1, "a clock that leaves out the rest's first tick and goes one back: still one round")
	d = DanceAlong.new()
	for t: int in range(Feast.TURNS_FROM, Feast.TURNS_FROM + 200):
		feet = _walk(t, feet, Config.WALK_SPEED)
		d.step(t, feet, MIDDLE, true)
	check(d._much == 1.0, "in step")
	for t: int in range(Feast.TURNS_FROM + 200, Feast.TURNS_FROM + 230):
		d.step(t, feet, MIDDLE, true)
	check(d.hop == 0.0, "he stops while they go on: no more hops")
	d.rest()
	check(d.rounds == 0 and d._gone == 0.0, "the dance is over: from the start again")
	check(Feast.round_ticks() < Feast.TURN_TICKS - 60, "a rest after each round: %d ticks" % (Feast.TURN_TICKS - Feast.round_ticks()))


func _check_without() -> void:
	var none: Array[float] = [0.0, 0.0]
	check_eq(_go(DanceAlong.new(), 0, 3, func(t: int, feet: Vector2) -> Vector2: return _walk(t, feet, Config.WALK_SPEED, true)), none, "the other way round")
	check_eq(_go(DanceAlong.new(), 0, 3, func(_t: int, feet: Vector2) -> Vector2: return feet), none, "standing there")
	for lane: float in [0.0, 20.0, 36.0, 40.0, 50.0] as Array[float]:
		check_eq(_go(DanceAlong.new(), 0, 3, func(t: int, _feet: Vector2) -> Vector2: return MIDDLE + Vector2(pingpong(t * 1.2, 180.0) - 90.0, lane)), none,
			"across and back, %.0f px off the middle" % lane)
	check_eq(_go(DanceAlong.new(), 0, 0, func(t: int, _feet: Vector2) -> Vector2: return MIDDLE + _loop((t - Feast.TURNS_FROM) * 1.2)), none, "along a bit of it and back outside, over and over")
	check_eq(_go(DanceAlong.new(), 0, 3, func(t: int, _feet: Vector2) -> Vector2: return Feast.point(MIDDLE, t * 0.02 * (1 if (t - Feast.TURNS_FROM) / Feast.TURN_TICKS % 2 == 0 else -1)) * 2.0 - MIDDLE), none,
		"round, but far outside them")
	check_eq(_go(DanceAlong.new(), 0, 3, func(t: int, _feet: Vector2) -> Vector2: return Feast.point(MIDDLE, t * 0.1 * (1 if (t - Feast.TURNS_FROM) / Feast.TURN_TICKS % 2 == 0 else -1))), none,
		"faster than one walks")
	check_eq(_go(DanceAlong.new(), 0, 3, func(t: int, feet: Vector2) -> Vector2: return _walk(t, feet, Config.WALK_SPEED), false), none, "something else has him")
	check_eq(_go(DanceAlong.new(), Feast.turns(), Feast.turns() + 1, func(t: int, feet: Vector2) -> Vector2: return _walk(t, feet, Config.WALK_SPEED)), none, "after the last turn")


## A path by angle: `gone` radians the way turn 0 goes, `off` px from the ring's line.
static func _at(gone: float, off: float = 0.0) -> Vector2:
	return MIDDLE + (Feast.point(MIDDLE, gone) - MIDDLE).normalized() * (Feast.RADIUS + off)


## How much of the ring, how near to it, and when it is told: each just short of the bound and just past it.
func _check_bounds() -> void:
	var round_t: int = Feast.round_ticks()
	var turn: Callable = func(whole: float, off: float = 0.0, ends: int = 400) -> int:
		return roundi(_go(DanceAlong.new(), 0, 0, func(t: int, _feet: Vector2) -> Vector2: return _at(whole * TAU * clampf((t - Feast.TURNS_FROM) / float(ends), 0.0, 1.0), off))[0])
	check_eq([turn.call(0.65), turn.call(0.75)], [0, 1], "0.7 of a turn is one")
	check_eq([turn.call(0.9, -15.0), turn.call(0.9, -13.0), turn.call(0.9, 13.0), turn.call(0.9, 15.0)], [0, 1, 1, 0], "14 px off the line, in or out")
	check_eq(turn.call(0.8, 0.0, roundi(round_t * 0.8 / 0.6)), 0, "what he goes on while they rest is none of it")
	# a bit of the ring over and over: back outside it (in, and out), and back in it
	for edge: float in [-13.5, 13.5] as Array[float]:
		for going: int in [12, 14, 16] as Array[int]:
			var bit: float = 1.2 / (Feast.RADIUS + edge)
			var got: Array[float] = _go(DanceAlong.new(), 0, 0, func(t: int, _feet: Vector2) -> Vector2:
				var at: int = (t - Feast.TURNS_FROM) % (2 * going)
				return _at(bit * (at if at < going else 2 * going - at), edge if at < going else edge + signf(edge) * 1.1))
			check_eq(got, [0.0, 0.0] as Array[float], "%d ticks along its edge (%.1f px) and back beyond it" % [going, edge])
	check_eq(_go(DanceAlong.new(), 0, 0, func(t: int, _feet: Vector2) -> Vector2: return _at(pingpong((t - Feast.TURNS_FROM) * 1.2, 48.0) / Feast.RADIUS)), [0.0, 0.0] as Array[float], "to and fro in it")
	check_eq(roundi(_go(DanceAlong.new(), 0, 0, func(t: int, _feet: Vector2) -> Vector2:
		return _at((t - Feast.TURNS_FROM) * 0.015, 13.5 if t % 20 < 2 else 14.5))[0]), 0, "round beyond it, with a foot in it now and then")
	# when he hops, and when it is told
	var d: DanceAlong = DanceAlong.new()
	var first: int = -1
	var whole: int = -1
	var told: int = -1
	for i: int in Feast.TURN_TICKS:
		if d.step(Feast.TURNS_FROM + i, _at(i * 0.02), MIDDLE, true):
			told = i
		first = i if first < 0 and d._much > 0.0 else first
		whole = i if whole < 0 and d._much == 1.0 else whole
	check(absi(first - 100) <= 1 and absi(whole - first - 11) <= 1, "two radians along he begins to hop, a fifth of a second later whole: %d, %d" % [first, whole])
	check_eq(told, round_t, "told as they come to rest, not before")
	# off the ring for a moment
	for away: int in [18, 24] as Array[int]:
		d = DanceAlong.new()
		for i: int in Feast.TURN_TICKS:
			var out: int = clampi(i - 200, 0, away)
			d.step(Feast.TURNS_FROM + i, _at((i - out) * 0.0125, 16.0 if out > 0 and i < 200 + away else 0.0), MIDDLE, true)
		check_eq(d.rounds, 1 if away == 18 else 0, "%d ticks off it" % away)


## `gone` px along a flat loop: with the ring under the altar, back beyond it.
static func _loop(gone: float) -> Vector2:
	var at: float = fposmod(gone, 250.0)
	if at < 100.0:
		return Vector2(50.0 - at, 45.0)
	if at < 125.0:
		return Vector2(-50.0, 45.0 + at - 100.0)
	return Vector2(at - 175.0, 70.0) if at < 225.0 else Vector2(50.0, 70.0 - (at - 225.0))


## A blow, or a swing of his own, takes him out of it for a while.
func _check_fights() -> void:
	var d: DanceAlong = DanceAlong.new()
	var feet: Vector2 = Feast.point(MIDDLE, 0.0)
	var hit: int = Feast.TURNS_FROM + 120
	var hops: float = 0.0
	for t: int in range(Feast.TURNS_FROM, Feast.TURNS_FROM + 2 * Feast.TURN_TICKS):
		feet = _walk(t, feet, Config.WALK_SPEED)
		d.step(t, feet, MIDDLE, true, t == hit)
		if t >= hit and t < hit + DanceAlong.LET_BE:
			hops = maxf(hops, d.hop)
		if t == Feast.TURNS_FROM + Feast.TURN_TICKS:
			check_eq(d.rounds, 0, "hit in it: that turn is not one")
	check(hops == 0.0 and d.rounds == 1, "no hop for five seconds, the next turn is one again (%.2f, %d)" % [hops, d.rounds])


func _check_cost() -> void:
	var d: DanceAlong = DanceAlong.new()
	var from: int = Time.get_ticks_usec()
	var feet: Vector2 = Feast.point(MIDDLE, 0.0)
	for t: int in 6000:
		feet = _walk(Feast.TURNS_FROM + t, feet, Config.WALK_SPEED)
		d.step(Feast.TURNS_FROM + t, feet, MIDDLE, true)
	var each: float = (Time.get_ticks_usec() - from) / 6000.0
	print("EVENSONG_DANCE_COST %.2f us a tick" % each)
	check(each < 200.0, "next to nothing a tick: %.2f us" % each)


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var p: Player = main.player
	p.local_input = false
	main.world_progress().altar_tier = 2
	main.raise_village(true)
	var day: int = 1
	while not Feast.on(main.world.data.world_seed, day) or not Feast.on(main.world.data.world_seed, day + 1):
		day += 1
	var middle: Vector2 = main.world.data.altar_center_px()
	var said: Array[int] = []
	var shifted: float = 0.0
	for k: int in 3:
		main.world_progress().day = day + k / 2  # two turns on the first evening, one on the next
		main._feast_wait = 0
		p.teleport(Feast.point(middle, 0.4))
		for v: VillagerView in main.folk.views:
			v.bubble.hush()
		var heard: Dictionary[String, bool] = {}
		for t: int in range(Feast.TURNS_FROM + k * Feast.TURN_TICKS, Feast.TURNS_FROM + (k + 1) * Feast.TURN_TICKS):
			main.day_clock.set_ticks(t)
			main.step_folk()
			var was: Vector2 = p.sim_position
			var drawn: Vector2 = p.position
			main.step_dance()
			if p.sim_position != was or p.position != drawn or p.character.position != Vector2.ZERO or p.vitals.hp != Config.PLAYER_HP_MAX:
				check(false, "where he is is not the dance's (%d)" % t)
			shifted = minf(shifted, p.character.rig.position.y)
			for v: VillagerView in main.folk.views:
				if v.bubble.talking():
					heard[String(v.id)] = true
			p.tick_controls(DanceAlong.steer(t, p.sim_position, middle), p.sim_position, false, false, false, 1.0 / Config.NET_TICK_RATE)
		said.append(heard.size())
	var rest: int = Feast.TURNS_FROM + Feast.round_ticks()
	for i: int in main.folk.plans.size():
		if main.folk.plans[i].at(rest - 60).dances:
			check(main.folk.plans[i].at(rest - 4).walking and not main.folk.plans[i].at(rest + 4).walking, "%s's round ends when it is reckoned to" % main.folk.plans[i].id)
	check(main.along.rounds >= 2, "he goes round with his own legs: %d" % main.along.rounds)
	check_eq(said, [1, 0, 1] as Array[int], "one of them speaks of it, once a day")
	check(shifted <= -DanceAlong.HOP.x, "his figure hops: %.0f px" % shifted)
	# what stops it
	var t: int = Feast.TURNS_FROM + 3 * Feast.TURN_TICKS + 200
	for why: String in ["panel", "carries", "prays", "hurt", "flash", "swings", "dashes", "down", "collection"]:
		main.along._much = 1.0
		main.along._let_be = 0
		main.along._turn = 3
		main.along._gone = 2.0
		main.day_clock.set_ticks(t)
		p.ui_locked = why == "panel"
		p.carrying_altar = why == "carries"
		p.prayer_role = Prayer.Role.PRAYING if why == "prays" else Prayer.Role.NONE
		p.vitals.hurt_ticks = 5 if why == "hurt" else 0
		p.vitals.flash_ticks = 5 if why == "flash" else 0
		p.action_anim = RigData.Anim.HURT if why == "swings" else -1
		p.vitals.dash_ticks = 3 if why == "dashes" else 0
		p.vitals.life = Vitals.Life.DOWN if why == "down" else Vitals.Life.ALIVE
		if why == "collection":  # the key itself: every panel holds him the same way (Player.ui_locked)
			main.toggle_collection()
			check(main.collection_open(), "the panel is up")
		main.step_dance()
		check(main.along._gone == 0.0 and main.along.hop == 0.0, "%s: he is out of it" % why)
	main.close_collection()
	p.vitals.dash_ticks = 0
	# the word comes from the nearest, however far, at the game's own tick
	var end: int = Feast.TURNS_FROM + 3 * Feast.TURN_TICKS + Feast.round_ticks()
	main.day_clock.set_ticks(end)
	main.step_folk()
	var far: Vector2 = middle
	var least: float = 0.0
	for i: int in 360:
		var at: Vector2 = middle + Vector2.from_angle(i * TAU / 360.0) * (Feast.RADIUS + 13.0)
		var near: float = INF
		for v: VillagerView in main.folk.views:
			near = minf(near, v.position.distance_to(at))
		if near > least:
			least = near
			far = at
	check(least > Config.VILLAGER_TALK_PX, "%.0f px from the nearest" % least)
	_in_step(main, far, TAU)
	main._along_said = -1
	for v: VillagerView in main.folk.views:
		v.bubble.hush()
	main.folk.views[0].visible = true
	main.folk.views[0].say("...")
	main.step_dance()
	check(main._along_said == -1 and main.folk.views[0].bubble.lines == PackedStringArray(["..."]), "somebody speaks: no word now")
	main.folk.views[0].bubble.hush()
	main.day_clock.set_ticks(end)
	_in_step(main, far, TAU)
	main._physics_process(1.0 / Config.NET_TICK_RATE)
	check(main.folk.views.any(func(v: VillagerView) -> bool: return v.bubble.talking()), "the nearest speaks, from out of talking distance too")
	main.day_clock.set_ticks(t + 6)
	_in_step(main, Feast.point(middle, 0.0), 3.0)
	main._physics_process(1.0 / Config.NET_TICK_RATE)
	check(p.character.rig.position.y == -2.0, "the game's own tick steps him: %.0f" % p.character.rig.position.y)
	var surface: WorldData = p.data
	for why: String in ["no dance", "the surface away", "he is on another map"]:
		main.along.rounds = 1
		main.feast = why != "no dance"
		main.world.visible = why != "the surface away"
		p.data = null if why == "he is on another map" else surface
		main.step_dance()
		check(p.character.rig.position.y == 0.0 and main.along.rounds == 0, "%s: he stands as he is" % why)
	p.data = surface
	for id: StringName in VillagerTalk.IDS:
		check(NamesKo.FEAST_ALONG.has(id) and SpeechBubble.lines_of(NamesKo.FEAST_ALONG[id]).size() <= 4, "%s has a word, and it fits" % id)
	main.queue_free()
	Village.new_kind = Village.Kind.NONE
	await await_frames(1)


## He is at `feet`, `gone` radians along in turn 3, hopping.
func _in_step(main: Main, feet: Vector2, gone: float) -> void:
	main.player.teleport(feet)
	main.along._turn = 3
	main.along._told = false
	main.along._let_be = 0
	main.along._feet = main.player.sim_position
	main.along._gone = gone
	main.along._still = 0
	main.along._much = 1.0
