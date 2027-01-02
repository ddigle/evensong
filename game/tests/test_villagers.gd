extends "res://tests/base_test.gd"
## R92, the oak village's people (● gameplay-design §3.1 큰나무 마을, 주민, 말과 부탁): their day (world/villagers.gd: every tick of the cycle for all
## four of the layout: no step longer than a walking step while out of doors, on their ways' cells, out in the morning, by the altar and
## facing it at dusk, indoors before the dawn; the pauses not in step), the hold beside a player (it stops, turns, goes on without a
## jump), their pictures (byte copies of the art folder's, four outlines that differ, the view's cell, name and bubble), what they say (the lines'
## conditions, Korean, numbers filled in, short), the requests (one a day, the same for the same world and day, no profit against the
## merchant and the recipes for the whole table, all or nothing, the full bag), the day's number, and the save section FOLK (round trip, older formats,
## broken ones), and main.tscn in an oak world: the figures there, F and the HUD's words (FKey), a hand-over, a session's F that sends nothing.

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
const ShopTest := preload("res://tests/test_shop.gd")
const TallTest := preload("res://tests/test_tall.gd")
const LAYOUT: String = "res://art/oak_village/layout.json"
const OTHERS: Dictionary[int, String] = {Village.Kind.NEAR: "res://art/near_village/layout.json", Village.Kind.RIVER: "res://art/river_village/layout.json"}
const ART: String = "assets/concept/03-pixel/oak-folk"

var _layout: Dictionary = {}
var _kind: int = Village.Kind.OAK


func run() -> Array[String]:
	_read(Village.Kind.OAK, LAYOUT)
	_check_day()
	_check_work()
	for kind: int in OTHERS:  # R106: the same people's day there
		_read(kind, OTHERS[kind])
		_check_day()
		_check_work()
		if kind == Village.Kind.RIVER:
			_check_work_shown()
		_check_away()
		_check_rain()
		_check_welcome()
	_read(Village.Kind.OAK, LAYOUT)
	_check_away()
	_check_rain()
	_check_welcome()
	_check_rain_shown()
	_check_hold()
	_check_pictures()
	await _check_view()
	_check_eased()
	_check_lines()
	_check_true_lines()
	_check_deeds()
	_check_notices()
	_check_his()
	_check_renown()
	_check_requests()
	_check_no_profit()
	_check_hand_over()
	_check_visit()
	_check_named()
	_check_same_elite()
	_check_save()
	_check_life_cells()
	_check_life_save()
	await _check_main()
	return failures


## The layout as Village.layout has it, with everyone's work in it.
func _read(kind: int, file: String) -> void:
	_kind = kind
	_layout = JSON.parse_string(FileAccess.get_file_as_string(file))
	var entries: Array = _layout["villagers"]
	VillagerWork.fit(kind, entries)


func _altar() -> Vector2i:
	return Villagers._cell(_layout["altar"])


func _plans() -> Array[Villagers.Plan]:
	var out: Array[Villagers.Plan] = []
	for e: Variant in _layout["villagers"]:
		var entry: Dictionary = e
		out.append(Villagers.plan(entry, _altar()))
	return out


func _check_day() -> void:
	var plans: Array[Villagers.Plan] = _plans()
	var ids: Array[StringName] = []
	var outs: Dictionary[int, bool] = {}
	var middle: Vector2 = (Vector2(_altar()) + Vector2(1.5, 1.5)) * Config.TILE
	check(Config.VILLAGER_SPEED < Config.WALK_SPEED * 0.6, "a villager walks clearly slower than a player")
	for i: int in plans.size():
		var p: Villagers.Plan = plans[i]
		var entry: Dictionary = _layout["villagers"][i]
		ids.append(p.id)
		outs[p.out_at] = true
		var cells: Dictionary[Vector2i, bool] = {}
		for way: Variant in entry["day"] + [entry["evening"], entry["home"]]:
			for c: Variant in way:
				cells[Villagers._cell(c)] = true
		var step: float = Config.VILLAGER_SPEED / Config.NET_TICK_RATE + 0.001
		var longest: float = 0.0
		var off: int = 0
		var walked: int = 0
		var changes: int = 0
		var doors: int = 0
		var last: Villagers.Spot = p.at(-1)
		for t: int in DayClock.cycle():
			var s: Villagers.Spot = p.at(t)
			if s.outdoors and last.outdoors:
				longest = maxf(longest, last.pos.distance_to(s.pos))
			if s.outdoors != last.outdoors:
				doors += 1
				longest = maxf(longest, last.pos.distance_to(s.pos))  # it leaves and goes in at the door itself
			walked += 1 if s.walking else 0
			changes += 1 if s.facing != last.facing else 0
			var c: Vector2i = Vector2i((s.pos + Vector2(0, Config.ARRIVAL_FEET_INSET_PX - 0.01)) / Config.TILE)
			off += 0 if cells.has(c) else 1
			last = s
		check(longest <= step, "%s never jumps: %.3f px a tick (a step %.3f)" % [p.id, longest, step])
		check(off == 0 and doors == 2, "%s keeps to its ways (%d ticks off), once out and once in (%d)" % [p.id, off, doors])
		check(walked > Config.DAY_TICKS / 12 and walked < Config.DAY_TICKS * 2 / 3, "%s walks and rests: %d ticks walked" % [p.id, walked])
		check(changes > 30, "%s looks about (%d turns)" % [p.id, changes])
		check(not p.at(0).outdoors or p.out_at == 0, "%s sleeps at home as the day begins" % p.id)
		check(p.out_at < Config.VILLAGER_STAGGER_TICKS and p.at(p.out_at + 60).outdoors, "%s comes out in the morning" % p.id)
		check(p.in_at < DayClock.cycle() - Config.DAWN_TICKS and not p.at(DayClock.cycle() - Config.DAWN_TICKS).outdoors, "%s is in before the dawn" % p.id)
		check(p.at(p.dusk_at).pos.distance_to(Villagers.feet(Villagers._cell(entry["evening"][0]))) < step and p.dusk_at >= Config.DAY_TICKS - Config.DUSK_TICKS,
			"%s sets out for the altar at dusk from its first spot" % p.id)
		var night: Villagers.Spot = p.at(Config.DAY_TICKS + 60)
		check(night.outdoors and not night.walking and night.facing == RigData.facing_toward(night.pos, middle)
			and night.pos.distance_to(middle) < 7 * Config.TILE, "%s stands by the altar as the night begins, facing it" % p.id)
		check(is_equal_approx(p.at(p.out_at).shown, 0.0) and is_equal_approx(p.at(p.out_at + 600).shown, 1.0), "%s fades in at the door" % p.id)
	check_eq(ids, VillagerTalk.IDS, "the layout's people are the ones the game knows")
	check_eq(outs.size(), plans.size(), "each at its own time")
	# not in step: over the day's middle the four do not all walk or all stand
	var together: int = 0
	for t: int in range(3000, 30000, 100):
		var n: int = 0
		for p: Villagers.Plan in plans:
			n += 1 if p.at(t).walking else 0
		together += 1 if n == plans.size() else 0
	check(together < 60, "they do not walk in step (%d of 270 looks)" % together)
	# where they stand nothing is drawn over them (the oak's crown hid the miller all day)
	for e: Variant in _layout["villagers"]:
		var v: Dictionary = e
		var ways: Array = v["day"]
		for w: Variant in ways + [v["evening"]]:
			var cells: Array = w
			check(not Village.layout(_kind).covered.has(Villagers._cell(cells[-1])), "%s: %s is in sight" % [v["id"], cells[-1]])
	var one: Dictionary = _layout["villagers"][0]
	check(Villagers.spot_at(one, _altar(), 5000).pos == plans[0].at(5000).pos, "spot_at is the plan's")
	check(is_equal_approx(Villagers.plan(one, _altar(), 30).speed, plans[0].speed * 2.0), "half the ticks a second: twice the step")


## In the rain each runs to its door and waits there out of doors, in sight, then goes back into its day, never with a jump, on its own ways.
func _check_rain() -> void:
	var doors: Dictionary[Vector2i, bool] = {}
	var d: WorldData = _oak(2)
	var ran: Array[int] = []
	var left: Array[int] = []
	for e: Variant in _layout["villagers"]:
		var entry: Dictionary = e
		var door: Vector2i = Villagers._cell(entry["door"])
		doors[door] = true
		check(not Village.layout(_kind).covered.has(door), "%s's door is in sight" % entry["id"])
		check(Movement.can_stand(d, Villagers.feet(door) + Vector2(Village.origin_for(d.size, _kind) * Config.TILE)), "%s's door is open ground" % entry["id"])
		var ground: Dictionary[Vector2i, bool] = {}
		for way: Variant in entry["day"] + [entry["evening"], entry["home"]]:
			for c: Variant in way:
				ground[Villagers._cell(c)] = true
		for rain: Vector2i in [Vector2i(200, 6000), Vector2i(15000, 23000), Vector2i(32500, 39000), Vector2i(36500, 41000), Vector2i(41000, 48000)] as Array[Vector2i]:
			var dry: Villagers.Plan = Villagers.plan(entry, _altar())
			var p: Villagers.Plan = Villagers.plan(entry, _altar())
			Villagers.keep_dry(p, entry, [rain], doors.size())
			var on: String = "%s, rain from %d" % [p.id, rain.x]
			var most: float = 0.0
			var off: int = 0
			var wet: int = 0
			var last: Villagers.Spot = p.at(0)
			for t: int in DayClock.cycle():
				var s: Villagers.Spot = p.at(t)
				most = maxf(most, last.pos.distance_to(s.pos))
				last = s
				off += 0 if ground.has(Vector2i((s.pos + Vector2(0, Config.ARRIVAL_FEET_INSET_PX - 0.01)) / Config.TILE)) else 1
				if t >= rain.x + Villagers.LOOK_UP_TICKS + 900 and t < rain.y and s.outdoors and (s.walking or s.pos != Villagers.feet(door)):
					wet += 1
			check(most <= p.speed * Villagers.RUN_PACE + 0.001 and off == 0, "%s: no jump (%.2f px a tick), on its ways (%d off)" % [on, most, off])
			check(wet == 0 or rain.x > dry.home_at - Villagers.LOOK_UP_TICKS, "%s: at its door while it rains (%d ticks not)" % [on, wet])
			for t: int in [rain.x - 1, mini(rain.y + 3000, DayClock.cycle() - 1), DayClock.cycle() - 1] as Array[int]:
				check(p.at(t).pos == dry.at(t).pos and p.at(t).outdoors == dry.at(t).outdoors, "%s: as on a dry day at %d" % [on, t])
		# by day: it runs there within the time they look up, stands till the rain is over, and walks back
		var q: Villagers.Plan = Villagers.plan(entry, _altar())
		Villagers.keep_dry(q, entry, [Vector2i(15000, 23000)], doors.size())
		var at_door: Vector2 = Villagers.feet(door)
		var runs: int = 0
		var early: int = 0
		var fast: int = 0
		var goes: int = -1
		for t: int in range(15000, 26000):
			var s: Villagers.Spot = q.at(t)
			if s.walking and s.pace == Villagers.RUN_PACE:
				runs += 1
				if runs == 1:
					ran.append(t)
			early += 1 if t >= 17000 and t < 23000 and s.pos != at_door else 0
			fast += 1 if t >= 23000 and s.pace != 1.0 else 0
			if t >= 23000 and goes < 0 and s.pos != at_door:
				goes = t
				left.append(t)
		check(early == 0 and fast == 0, "%s: at the door to the last drop, back at a walk (%d, %d)" % [q.id, early, fast])
		check(goes < 0 or goes >= 23000 and goes <= 23001 + Villagers.LOOK_UP_TICKS, "%s: off within the time they look up: %d" % [q.id, goes])
		# somebody stands before the door: it runs in all the same
		if runs > 0:
			var hold: Villagers.Hold = Villagers.Hold.new()
			for t: int in range(14990, 17000):
				hold.step(q, t, at_door + Vector2(0, 10))
			check(q.at(17000).pos == at_door and hold.step(q, 17000, at_door + Vector2(0, 10)).pos == at_door, "%s: nobody is held up in the rain" % q.id)
		# rain as it would come out, and all day
		var m: Villagers.Plan = Villagers.plan(entry, _altar())
		Villagers.keep_dry(m, entry, [Vector2i(0, 6000)], doors.size())
		var out: int = 0
		for t: int in 6000:
			out += 1 if m.at(t).outdoors else 0
		check(out == 0 and m.at(9000).pos == Villagers.plan(entry, _altar()).at(9000).pos and m.at(9000).shown == 1.0, "%s: in till the morning's rain is over (%d ticks out)" % [m.id, out])
		var n: Villagers.Plan = Villagers.plan(entry, _altar())
		Villagers.keep_dry(n, entry, [Vector2i(0, DayClock.cycle())], doors.size())
		check(range(0, DayClock.cycle(), 50).all(func(t: int) -> bool: return not n.at(t).outdoors), "%s: rain all day: it stays in" % n.id)
	check_eq(doors.size(), 4, "each at a door of its own")
	for times: Array[int] in [ran, left] as Array[Array]:
		times.sort()
		for i: int in range(1, times.size()):
			check(times[i] - times[i - 1] >= Villagers.LOOK_UP_TICKS / 8 - 1, "one after the other, not together: %s" % [times])
	check(ran.size() >= 2 and left.size() >= 2, "some run and some go back: %s, %s" % [ran, left])


## A new world's first morning: the farmer is there as its player comes in, in his first picture, near enough for the hello and not under his feet; he goes to
## his day a while after it, or at the latest hour, without a jump and on his own ways, and is where he ever is from then on. The others are as ever.
func _check_welcome() -> void:
	var d: WorldData = _oak()
	var origin: Vector2 = Vector2(Village.origin_for(d.size, _kind) * Config.TILE)
	var player: Vector2 = d.altar_center_px() + Vector2(Village.slot_offsets(d, d.altar_rect)[0])
	var parent: Node2D = Node2D.new()
	add_node(parent)
	var folk: VillagerFolk = VillagerFolk.new()
	var people: Array = _layout["villagers"]
	folk.setup(parent, people, Vector2i(origin) / Config.TILE, _altar())
	folk.altar_at(d.altar_rect)
	var plain: Array[Villagers.Plan] = folk.plans.duplicate()
	folk.first_day(true, player)
	var on: String = "village %d" % _kind
	for i: int in range(1, folk.plans.size()):
		check(not folk.plans[i].at(0).outdoors and folk.plans[i].at(9000).pos == plain[i].at(9000).pos, "%s: %s's day is as ever" % [on, folk.plans[i].id])
	folk.step(0, [], player)
	var v: VillagerView = folk.views[0]
	var off: Vector2 = v.position - player
	check(v.visible and folk._last[0].shown == 1.0 and absf(off.x) < Config.VIEW_SIZE.x * 0.4 and absf(off.y) < Config.VIEW_SIZE.y * 0.4, "%s: in sight at once (%s)" % [on, off])
	check(off.length() > Config.VILLAGER_TALK_PX + 4.0 and folk.greeter(d, player, func(_id: StringName) -> bool: return true) == &"farmer",
		"%s: near enough for his hello, not in the way of F (%.0f px)" % [on, off.length()])
	check(Movement.can_stand(d, v.position) and not Village.layout(_kind).covered.has(Vector2i((v.position - origin) / Config.TILE)), "%s: on open ground" % on)
	var ground: Dictionary[Vector2i, bool] = Villagers._ground(folk._entries[0])
	var here: Vector2 = folk.plans[0].at(0).pos
	for met: int in [-1, 600] as Array[int]:
		if met >= 0:
			var hello: VillagerHello = VillagerHello.new()
			hello.spoken(met)
			hello.spoken(met + 900)  # he is spoken to again: that makes it no longer
			folk.first_day(true, player, hello.waits)
		var p: Villagers.Plan = folk.plans[0]
		var leaves: int = Config.VILLAGER_WELCOME_LAST if met < 0 else met + Config.VILLAGER_WELCOME_TICKS
		check(p.at(leaves - 1).pos == here and p.at(leaves + 60).walking, "%s: he waits till %d" % [on, leaves])
		var most: float = 0.0
		var astray: int = 0
		var last: Villagers.Spot = p.at(0)
		for t: int in p.in_at:
			var s: Villagers.Spot = p.at(t)
			most = maxf(most, last.pos.distance_to(s.pos))
			astray += 0 if ground.has(Vector2i((s.pos + Vector2(0, Config.ARRIVAL_FEET_INSET_PX - 0.01)) / Config.TILE)) else 1
			last = s
		check(most <= p.speed + 0.001 and astray == 0, "%s: no jump (%.2f px a tick), on his ways (%d off)" % [on, most, astray])
		for t: int in [leaves + 5000, p.dusk_at + 10, DayClock.cycle() - 1] as Array[int]:
			check(p.at(t).pos == plain[0].at(t).pos and p.at(t).outdoors == plain[0].at(t).outdoors, "%s: his day as ever at %d" % [on, t])
	folk.first_day(false, player)
	check(not folk.plans[0].at(0).outdoors, "%s: at home on the next" % on)
	folk.clear()
	parent.queue_free()


## The people of a village are told of the rain, and it is that of the sky.
func _check_rain_shown() -> void:
	var days: int = 0
	for day: int in range(1, 30):
		var rains: Array[Vector2i] = Weather.rains(3, day)
		days += 1 if not rains.is_empty() else 0
		for t: int in range(0, DayClock.cycle(), 97):
			var rain: float = Weather.at(3, day, t).rain
			var told: bool = rains.any(func(r: Vector2i) -> bool: return t >= r.x and t < r.y)
			if told != (rain >= 0.2) and absf(rain - 0.2) > 0.01:
				check(false, "day %d tick %d: rain %.2f, told %s" % [day, t, rain, told])
	check(days > 5, "it rains now and then (%d of 29 days)" % days)
	var parent: Node2D = Node2D.new()
	add_node(parent)
	var folk: VillagerFolk = VillagerFolk.new()
	var people: Array = _layout["villagers"]
	folk.setup(parent, people, Vector2i.ZERO, _altar())
	folk.rain_at([Vector2i(10000, 18000)])
	for i: int in folk.plans.size():
		var by_number: Villagers.Plan = Villagers.plan(folk._entries[i], folk._home.position)
		Villagers.keep_dry(by_number, folk._entries[i], [Vector2i(10000, 18000)], i)
		check(range(10000, 10600, 5).all(func(t: int) -> bool: return folk.plans[i].at(t).pos == by_number.at(t).pos), "%s looks up in its turn" % folk.plans[i].id)
	for i: int in folk.plans.size():
		var door: Vector2 = Villagers.feet(Villagers._cell(folk._entries[i]["door"]))
		check(folk.plans[i].at(15000).pos == door and folk.plans[i].at(15000).outdoors, "%s knows of the rain" % folk.plans[i].id)
	folk.altar_at(Rect2i())
	for i: int in folk.plans.size():
		var door: Vector2 = Villagers.feet(Villagers._cell(folk._entries[i]["door"]))
		check(folk.plans[i].at(15000).pos == door and folk.plans[i].at(17000).pos == door, "%s: with the altar carried too" % folk.plans[i].id)
	folk.rain_at([])
	check(folk.plans.any(func(p: Villagers.Plan) -> bool: return p.at(15000).pos != Villagers.feet(Villagers._cell(folk._entries[folk.plans.find(p)]["door"]))), "and that it is over")
	folk.clear()
	parent.queue_free()


func _oak(tier: int = 0) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, _kind)
	NewWorldsTest.put(d, Village.raise_edits(d, tier))
	return d


## The altar off the plaza: the same day, but home at dusk (the plaza is dark), and never through the altar wherever it may be set down.
func _check_away() -> void:
	var plans: Array[Villagers.Plan] = _plans()
	for i: int in plans.size():
		var entry: Dictionary = _layout["villagers"][i]
		var p: Villagers.Plan = Villagers.plan(Villagers.away_entry(entry, Rect2i()), _altar(), Config.NET_TICK_RATE, true)
		var same: bool = p.dusk_at == plans[i].dusk_at
		for t: int in range(0, p.dusk_at, 50):
			same = same and p.at(t).pos == plans[i].at(t).pos and p.at(t).outdoors == plans[i].at(t).outdoors
		check(same, "%s: the day is the same until the dusk" % p.id)
		check(p.in_at < Config.DAY_TICKS, "%s is in before the night (%d)" % [p.id, p.in_at])
		var longest: float = 0.0
		for t: int in range(p.dusk_at, DayClock.cycle()):
			longest = maxf(longest, p.at(t - 1).pos.distance_to(p.at(t).pos))
		check(longest <= p.speed + 0.001 and not p.at(Config.DAY_TICKS + 60).outdoors, "%s walks home, no jump (%.2f px)" % [p.id, longest])
	var d: WorldData = _oak(2)
	var o: Vector2i = Village.origin_of(d)
	NewWorldsTest.put(d, AltarMove.pickup_edits(d))
	d.refresh_altar_rect()
	var places: int = 0
	var kept: int = 0
	var through: int = 0
	var size: Vector2i = Village.rect(d).size
	for n: int in size.x * size.y:
		var at: Rect2i = Rect2i(Vector2i(n % size.x, n / size.x), Config.ALTAR_FOOTPRINT)
		if at.position == _altar() or AltarMove.place_refusal(d, Rect2i(o + at.position, at.size)) == AltarMove.WHY_NOT_OPEN:
			continue
		places += 1
		for e: Dictionary in _layout["villagers"]:
			var away: Dictionary = Villagers.away_entry(e, at)
			if away.is_empty():
				kept += 1
				continue
			var ways: Array = away["day"]
			kept += 1 if ways.size() == 2 else 0
			for way: Array in ways + [away["evening"], away["home"]]:
				for c: Variant in way:
					through += 1 if at.has_point(Villagers._cell(c)) else 0
			if ways.size() == 2:
				var stays: Villagers.Plan = Villagers.plan(away, _altar(), Config.NET_TICK_RATE, true)
				check(stays.at(20000).outdoors and not stays.at(Config.DAY_TICKS).outdoors, "%s: at the door by day, in by night" % stays.id)
	check(places > 400 and kept > 20 and through == 0, "%d places the altar covers no piece: nobody walks through it (%d; %d kept home)" % [places, through, kept])


func _check_hold() -> void:
	var p: Villagers.Plan = _plans()[0]
	var h: Villagers.Hold = Villagers.Hold.new()
	var t: int = p.out_at + 200
	check(p.at(t).walking, "it is on its way out")
	h.step(p, t - 1)
	var at: Vector2 = h.step(p, t).pos
	var beside: Vector2 = at + Vector2(-14, 0)
	var last: Vector2 = at
	var longest: float = 0.0
	for i: int in 900:
		t += 1
		var s: Villagers.Spot = h.step(p, t, beside)
		longest = maxf(longest, last.distance_to(s.pos))
		last = s.pos
		if i == 899:
			check(last.distance_to(at) < 0.01 and not s.walking and s.facing == RigData.Dir.WEST, "a player beside it: it stands and turns to them")
	check(h.lag > 890, "fifteen seconds behind (%d ticks)" % h.lag)
	var caught: int = 0
	while h.lag > 0 and caught < 4000:
		t += 1
		caught += 1
		var s2: Villagers.Spot = h.step(p, t)
		longest = maxf(longest, last.distance_to(s2.pos))
		last = s2.pos
	check(h.lag == 0 and longest <= 2.0 * p.speed + 0.001, "left alone it makes up the time on its way, with no jump: %d ticks, %.2f px" % [caught, longest])
	check(last.distance_to(p.at(t).pos) < 0.01, "and is where its day has it again")
	# it does not wait for ever
	t = p.out_at + 200
	h = Villagers.Hold.new()
	at = h.step(p, t).pos
	for i: int in Config.VILLAGER_WAIT_TICKS + 200:
		t += 1
		last = h.step(p, t, at).pos
	check(last.distance_to(at) > 8.0, "past a minute it excuses itself and walks on")
	# a clock that jumped holds nobody back, a pinned one walks nobody on the spot
	h.step(p, 30000, at)
	check(h.lag == 0, "a clock set anew: on its plan at once")
	h = Villagers.Hold.new()
	var still: Villagers.Spot = null
	for i: int in 60:
		still = h.step(p, p.out_at + 200)
	check(not still.walking and still.pos == p.at(p.out_at + 200).pos, "a pinned clock: it stands")


## Each works at the one stop of its day the table names, standing, by day, looking to where its one picture shows a face, and again after the rain; the day is
## the same as without.
func _check_work() -> void:
	var file: String = OTHERS.get(_kind, LAYOUT)
	var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var entries: Array = _layout["villagers"]
	var table: Dictionary = VillagerWork.AT.get(_kind, {})
	for n: int in entries.size():
		var entry: Dictionary = entries[n]
		var raw: Dictionary = made["villagers"][n]
		var id: StringName = StringName(str(entry["id"]))
		var p: Villagers.Plan = Villagers.plan(entry, _altar())
		var was: Villagers.Plan = Villagers.plan(raw, _altar())
		var work: Vector3i = table.get(id, Vector3i(0, 0, Villagers.IDLE))
		var works: int = 0
		var wrong: int = 0
		var other: int = 0
		for t: int in DayClock.cycle():
			var s: Villagers.Spot = p.at(t)
			var b: Villagers.Spot = was.at(t)
			other += int(s.pos != b.pos or s.facing != b.facing or s.walking != b.walking or s.outdoors != b.outdoors)
			if s.works == Villagers.IDLE:
				continue
			works += 1
			wrong += int(s.pos != Villagers.feet(Vector2i(work.x, work.y)) or s.works != work.z or s.walking or not s.outdoors or t >= p.dusk_at)
		check_eq(other, 0, "%s: its day is as the layout has it" % id)
		if not table.has(id):
			check_eq(works, 0, "%s has no work here" % id)
			continue
		check(works > 60 * Config.NET_TICK_RATE and wrong == 0, "%s works a while of the day, there and by day (%d ticks, %d wrong)" % [id, works, wrong])
		var wet: int = 0
		var idle: int = 0
		var back: int = 0  # it came right to its work from its door
		for ends: int in range(11000, 17000, 500):
			var rainy: Villagers.Plan = Villagers.plan(entry, _altar())
			Villagers.keep_dry(rainy, entry, [Vector2i(9000, ends)], n)
			var stood: bool = false
			for t: int in range(9000 + Villagers.LOOK_UP_TICKS, rainy.dusk_at, 10):
				var s: Villagers.Spot = rainy.at(t)
				var there: bool = not s.walking and s.pos == Villagers.feet(Vector2i(work.x, work.y))
				wet += int(s.works != Villagers.IDLE and t < ends)
				idle += int(there and s.works == Villagers.IDLE)
				back += int(there and not stood)
				stood = stood or t > ends + Villagers.LOOK_UP_TICKS and not s.walking
		check(wet == 0 and idle == 0 and back > 0, "%s: not in the rain, and again after it (%d, %d, %d)" % [id, wet, idle, back])
		check(work.z in [RigData.Dir.EAST, RigData.Dir.SOUTH], "%s: its face is seen at it" % id)
		# with the altar on its ways it stays at its door, and does nothing there
		var away: Dictionary = Villagers.away_entry(entry, Rect2i(Villagers._cell(entry["day"][1][-1]), Config.ALTAR_FOOTPRINT))
		var shut: Villagers.Plan = Villagers.plan(away, _altar(), Config.NET_TICK_RATE, true) if not away.is_empty() else null
		check(shut == null or range(0, DayClock.cycle(), 20).all(func(t: int) -> bool: return shut.at(t).works == Villagers.IDLE), "%s: no work at its door" % id)


## Only who has a picture of its work is seen at it: that one goes on whoever stands by, and turns to him as it is spoken to or glad. Without: as ever.
func _check_work_shown() -> void:
	var root: Node2D = Node2D.new()
	add_node(root)
	var folk: VillagerFolk = VillagerFolk.new()
	var entries: Array = _layout["villagers"]
	folk.setup(root, entries, Vector2i.ZERO, _altar())
	var none: Array[StringName] = []
	var plan: Villagers.Plan = folk.plans[0]
	var t: int = plan.out_at
	while plan.at(t).works == Villagers.IDLE and t < plan.dusk_at:
		t += 1
	if not check(t < plan.dusk_at, "the farmer works"):
		return
	var leaves: int = t
	while plan.at(leaves).works != Villagers.IDLE:
		leaves += 1
	var beside: Vector2 = plan.at(t).pos + Vector2(-12, 0)
	var farmer: VillagerView = folk.views[0]
	farmer.animate = false
	folk.step(t - 1, none)
	folk.step(t + 5, none, beside)
	check(folk._last[0].does == &"" and folk._last[0].facing == RigData.Dir.WEST, "no picture of its work: it turns to who stands by")
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = {"farmer": TallTest.sheet({"idle": [1, 24.0, 0.0], "work": [6, 8.0, 0.0]}), "innkeeper": TallTest.whole(), "farmer_a": null, "farmer_b": null,
		"innkeeper_a": null, "innkeeper_b": null}
	check(not VillagerWork.seen(farmer), "nor in a look without such figures")
	MapCam.use(MapCam.MA)
	check(VillagerWork.seen(farmer) and not VillagerWork.seen(folk.views[1]), "only who has a picture of it")
	farmer._looks.sector = Aim.Sector.SOUTH_EAST  # so he came
	folk.step(t + 6, none, beside)
	check(folk._last[0].does == VillagerWork.WORK and folk._last[0].facing == RigData.Dir.EAST, "with one: it works on, whoever stands by")
	check_eq([farmer.does, farmer._looks.sector], [VillagerWork.WORK, Aim.Sector.EAST], "and is seen to, the way its place has it")
	folk.say(&"farmer", "하나.")
	folk.step(t + 7, none, beside)
	check(folk._last[0].does == &"" and folk._last[0].facing == RigData.Dir.WEST, "spoken to it leaves off and turns to him")
	farmer.bubble.hush()
	folk.step(t + 8, none, beside)
	check(folk._last[0].does == VillagerWork.WORK, "and goes on after its word")
	folk.hop(&"farmer")
	folk.step(t + 9, none, beside)
	check(folk._last[0].does == &"" and folk._last[0].facing == RigData.Dir.WEST, "glad of what it got: it leaves off")
	for i: int in VillagerHello.TURN_TICKS + 1:
		folk.step(t + 10 + i, none, beside)
	for k: int in range(t + 10 + VillagerHello.TURN_TICKS + 1, leaves + 100):
		folk.step(k, none, beside)
	check(folk._last[0].does == VillagerWork.WORK and folk._last[0].pos == plan.at(t).pos, "while somebody stands by it does not walk off, and works")
	for k: int in range(leaves + 100, leaves + 300):
		folk.step(k, none)
	check(folk._last[0].does == &"" and folk._last[0].pos != plan.at(t).pos, "left alone it walks on, and does nothing on its way")
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	folk.clear()
	root.queue_free()


func _check_pictures() -> void:
	var repo: String = ProjectSettings.globalize_path("res://").path_join("..").path_join(ART)
	var outlines: Array[PackedByteArray] = []
	for id: StringName in VillagerTalk.IDS:
		for anim: String in ["idle", "walk"]:
			var path: String = VillagerView.DIR % [id, anim]
			check_eq(FileAccess.get_md5(path), FileAccess.get_md5(repo.path_join(path.get_file())), "%s is a byte copy" % path.get_file())
			var tex: Texture2D = load(path)
			var frames: int = VillagerView.IDLE_FRAMES if anim == "idle" else VillagerView.WALK_FRAMES
			check_eq(Vector2i(tex.get_size()), Vector2i(frames, RigData.ROWS) * Config.CHAR_FRAME, "%s: %d frames, three rows" % [path.get_file(), frames])
			var img: Image = LightGen.to_rgba8(tex.get_image())
			for row: int in RigData.ROWS:
				for f: int in frames:
					var cell: Image = img.get_region(Rect2i(Vector2i(f, row) * Config.CHAR_FRAME, Config.CHAR_FRAME))
					var used: Rect2i = cell.get_used_rect()
					check(used.end.y == Config.CHAR_FRAME.y and used.position.y - Config.CHAR_FRAME.y > VillagerView.TOP_Y,
						"%s %d,%d: feet on the last row, the head under the bubble's point" % [path.get_file(), f, row])
			if anim == "idle":
				var mask: PackedByteArray = PackedByteArray()
				for y: int in Config.CHAR_FRAME.y:
					for x: int in Config.CHAR_FRAME.x:
						mask.append(1 if img.get_pixel(x, y).a > 0.5 else 0)
				outlines.append(mask)
	for i: int in outlines.size():
		for j: int in i:
			var differ: int = 0
			for k: int in outlines[i].size():
				differ += 1 if outlines[i][k] != outlines[j][k] else 0
			check(differ >= 30, "%s and %s have other outlines (%d px)" % [VillagerTalk.IDS[i], VillagerTalk.IDS[j], differ])


func _check_view() -> void:
	var root: Node2D = Node2D.new()
	add_node(root)
	var folk: VillagerFolk = VillagerFolk.new()
	var at: Vector2i = Vector2i(20, 10)
	var entries: Array = _layout["villagers"]
	folk.setup(root, entries, at, _altar())
	var none: Array[StringName] = []
	check_eq(folk.views.size(), 4, "four figures")
	folk.step(9000, none)
	var farmer: VillagerView = folk.views[0]
	farmer.animate = false
	check(farmer.visible and not folk.views[1].visible and not folk.views[3].visible, "before any building only the farmer is here")
	check_eq(farmer.position, (Vector2(at * Config.TILE) + folk.plans[0].at(9000).pos).round(), "at its place on the map")
	check(farmer.light_mask == Config.LIGHT_LAYER_ACTORS and farmer.body.light_mask == Config.LIGHT_LAYER_ACTORS, "lit like the players")
	var raised: Array[StringName] = [&"inn", &"smithy", &"mill"]
	folk.step(9001, raised, farmer.position + Vector2(10, 0))
	check(folk.views.all(func(v: VillagerView) -> bool: return v.visible), "with the buildings all four")
	check(farmer.tag.visible and farmer.tag.text == "농부" and farmer.facing == RigData.Dir.EAST, "near it: its name, and it turns")
	var over: float = farmer.tag.position.y
	farmer.show_name(true, farmer.position + Vector2(4, -20))
	check(farmer.tag.visible and farmer.tag.position.y + HeadName.TOP_Y > 0.0, "a player behind it: the name goes under its feet, not over the player")
	farmer.show_name(true, farmer.position + Vector2(4, 12))
	check_eq(farmer.tag.position.y, over, "a player before it: over its head")
	check_eq(folk.near(farmer.position + Vector2(20, 0)), &"farmer", "in F's reach")
	check_eq(folk.near(farmer.position + Vector2(Config.VILLAGER_TALK_PX + 1.0, 0)), &"", "out of it")
	folk.say(&"farmer", "안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요.")
	folk.step(9002, raised, farmer.position + Vector2(10, 0))
	check(farmer.bubble.visible and farmer.bubble.lines.size() >= 2 and not farmer.tag.visible, "it speaks over its head, the name away")
	await tree.process_frame
	farmer.bubble._process(SpeechBubble.seconds_for("안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요."))
	check(not farmer.bubble.visible and farmer.bubble.told, "the bubble goes by itself, all of it told")
	folk.say(&"farmer", "하나.")
	check(not farmer.bubble.told, "a new line is not, yet")
	folk.say(&"miller", "둘.")
	check(folk.views[3].bubble.talking() and not farmer.bubble.talking(), "another speaks: the one before is silent at once")
	folk.views[3].bubble.hush()
	check(not SpeechBubble.anyone(farmer.get_parent()), "nobody speaks")
	folk.say(&"farmer", "셋.")
	folk.say(&"farmer", "넷.")
	check(farmer.bubble.talking() and SpeechBubble.anyone(farmer.get_parent()) and not SpeechBubble.anyone(self.tree.root), "twice the same one: it speaks on")
	var elsewhere: Node2D = add_node(Node2D.new()) as Node2D
	var other: VillagerView = VillagerView.new()
	elsewhere.add_child(other)
	other.say("다섯.")
	check(farmer.bubble.talking() and other.bubble.talking(), "in another place another may speak")
	folk.say(&"farmer", "여섯.")
	check(farmer.bubble.talking() and other.bubble.talking(), "and he here: that one speaks on")
	elsewhere.queue_free()
	farmer.bubble.hush()
	# of all the names one
	var tags: Array[HeadName] = []
	for i: int in 3:
		var bearer: Node2D = add_node(Node2D.new()) as Node2D
		bearer.position = Vector2(20 * i, 0)
		tags.append(HeadName.new())
		bearer.add_child(tags[i])
	var one: Callable = func(x: float, was: HeadName) -> int:
		for t: HeadName in tags:
			t.show_name("...", t != tags[2])
		var it: int = tags.find(HeadName.only_nearest(tags, Vector2(x, 0), was, 6.0))
		check(tags.all(func(t: HeadName) -> bool: return t.visible == (t == tags[it])), "one name")
		return it
	check_eq(one.call(4.0, null), 0, "the nearest's")
	check_eq([one.call(11.0, tags[0]), one.call(11.0, null)], [0, 1], "the one that shows keeps it a little")
	check_eq(one.call(14.0, tags[0]), 1, "then the other")
	check_eq(one.call(40.0, null), 1, "one that does not show counts for nothing")
	farmer.frame = 2
	farmer.facing = RigData.Dir.WEST
	farmer.walking = true
	farmer._draw_frame()
	check(farmer.body.hframes == 6 and farmer.body.frame == 6 + 2 and farmer.rig.scale.x == -1.0, "walking west: the east row's cell mirrored")
	folk.step(DayClock.cycle() - 100, raised)
	check(folk.views.all(func(v: VillagerView) -> bool: return not v.visible) and folk.near(farmer.position).is_empty(), "indoors at the dawn: nobody shown, nobody to talk to")
	folk.clear()
	check(folk.views.is_empty(), "cleared")
	# the bubble keeps inside the screen
	var screen: Rect2i = Rect2i(100, 50, 480, 270)
	for head: Vector2i in [Vector2i(340, 200), Vector2i(102, 200), Vector2i(578, 200), Vector2i(340, 55), Vector2i(101, 51), Vector2i(340, 400)]:
		for feet: int in [0, 27] as Array[int]:
			var b: Rect2i = SpeechBubble.box(Vector2i(148, 44), head, screen, feet)
			check(screen.grow(-Config.BUBBLE_MARGIN_PX).encloses(b), "a bubble for a head at %s stays inside: %s" % [head, b])
	check_eq(SpeechBubble.box(Vector2i(148, 44), Vector2i(340, 200), screen).position, Vector2i(340 - 74, 200 - 44 - SpeechBubble.POINT), "centred over the head")
	var top: int = screen.position.y + Config.BUBBLE_MARGIN_PX + 44 + SpeechBubble.POINT
	check(not SpeechBubble.no_room(Vector2i(148, 44), Vector2i(340, top - SpeechBubble.SLIP), screen) and SpeechBubble.no_room(Vector2i(148, 44), Vector2i(340, top - SpeechBubble.SLIP - 1), screen),
		"over the head, as long as the top pushes it down over the hat only")
	check_eq(SpeechBubble.box(Vector2i(148, 44), Vector2i(340, top - 20), screen, 27).position, Vector2i(340 - 74, top - 20 + 27 + SpeechBubble.POINT), "else under the feet")
	# beside a panel the notes go under what is said, those of them that lie on it or not
	var rows: PackedStringArray = ["새 제작법 · 널빤지", "은화 12닢을 받았습니다", "해가 집니다"]
	for low: Array in [[Rect2i(200, 40, 148, 44), 40], [Rect2i(60, 40, 148, 44), 87], [Rect2i(30, 70, 148, 44), 117], [Rect2i(60, 90, 148, 44), 40], [Rect2i(60, 2, 148, 34), 40]]:
		var speech: Rect2i = low[0]
		check_eq(Hud.clear_of(Vector2i(4, 40), rows, speech), low[1], "notes beside a bubble at %s" % speech)
	# beside the local player's figure: the shorter way, the other at the screen's edge, and no change of sides for a step past the middle
	var said_at: Rect2i = Rect2i(266, 152, 148, 44)
	var him: Rect2i = Rect2i(330, 160, 30, 40)
	check_eq(SpeechBubble.aside(said_at, screen, him), 330 - 414, "to the west, the shorter way")
	check_eq(SpeechBubble.aside(said_at, screen, him, 1), 360 - 266, "but not from the east, where it stands")
	check_eq(SpeechBubble.aside(said_at, screen, Rect2i(390, 160, 30, 40), 1), 390 - 414, "unless that is much the longer")
	check_eq(SpeechBubble.aside(said_at, Rect2i(200, 0, 500, 400), him), 360 - 266, "to the side with room")
	check_eq(SpeechBubble.aside(said_at, Rect2i(230, 0, 250, 400), him), 474 - 414, "with room on neither side as far as it goes, to the wider")
	check_eq(SpeechBubble.aside(said_at, screen, Rect2i(330, 210, 30, 40)), 0, "someone it does not cover: where it was")
	check_eq(SpeechBubble.point_of(Rect2i(-74, -48, 148, 44)), Vector2i.ZERO, "over the speaker: the point straight down")
	check(SpeechBubble.point_of(Rect2i(34, -48, 148, 44)) == Vector2i(40, 28) and SpeechBubble.point_of(Rect2i(-4, -48, 148, 44)) == Vector2i(2, 0), "beside him: it leans to him, not past")
	check(SpeechBubble.seconds_for("네.") < SpeechBubble.seconds_for("먼 길 가시기 전에 고기라도 챙기세요."), "a longer line stays longer")


## Steps `folk` once and returns the most a figure seen before and after moved (px).
func _hop(folk: VillagerFolk, ticks: int, raised: Array[StringName]) -> float:
	var was: Array[Vector2] = []
	for v: VillagerView in folk.views:
		was.append(v.position if v.visible else Vector2.INF)
	folk.step(ticks, raised)
	var most: float = 0.0
	for i: int in was.size():
		if was[i].is_finite() and folk.views[i].visible and folk.views[i].modulate.a > 1.5 / Config.VILLAGER_FADE_TICKS:
			most = maxf(most, was[i].distance_to(folk.views[i].position))
	return most


## Nobody pops up: a risen house's owner fades in, and those by the altar fade out when it is lifted and in again when it is back.
func _check_eased() -> void:
	var root: Node2D = Node2D.new()
	add_node(root)
	var folk: VillagerFolk = VillagerFolk.new()
	var at: Vector2i = Vector2i(20, 10)
	var entries: Array = _layout["villagers"]
	folk.setup(root, entries, at, _altar())
	var none: Array[StringName] = []
	var inn: Array[StringName] = [&"inn"]
	folk.step(20000, none)
	check(folk.views[0].modulate.a == 1.0 and not folk.views[1].visible, "a world opened: who is there is there, no fade")
	folk.step(20001, inn)
	check(folk.views[1].visible and folk.views[1].modulate.a < 0.1, "the inn stands: its keeper only begins to show (%.2f)" % folk.views[1].modulate.a)
	for t: int in Config.VILLAGER_FADE_TICKS:
		folk.step(20002 + t, inn)
	check(folk.views[1].modulate.a == 1.0, "and is there soon after")
	var night: int = Config.DAY_TICKS + 60
	folk.step(night, inn)
	var stood: Vector2 = folk.views[0].position
	var hop: float = 0.0
	for t: int in range(1, 60):
		folk.altar_at(Rect2i())
		hop = maxf(hop, _hop(folk, night + t, inn))
		if t == 5:
			check(folk.views[0].visible and folk.views[0].position == stood and folk.views[0].modulate.a < 1.0, "the altar lifted at night: he fades where he stood")
	check(not folk.views[0].visible and not folk.views[1].visible, "and is home: nobody by the dark plaza")
	var home: Rect2i = Rect2i(at + _altar(), Config.ALTAR_FOOTPRINT)
	for t: int in range(60, 120):
		folk.altar_at(home)
		hop = maxf(hop, _hop(folk, night + t, inn))
	check(folk.views[0].visible and folk.views[0].position == stood and folk.views[0].modulate.a == 1.0 and hop <= 1.0, "set back: there again (%.1f px)" % hop)
	var door: Vector2i = Villagers._cell(_layout["villagers"][0]["door"])
	for t: int in 40:
		folk.altar_at(Rect2i(at + door, Config.ALTAR_FOOTPRINT))
		folk.step(20000 + t, inn)
	check(not folk.views[0].visible and folk.views[1].visible, "the altar on his very door: he stays in, the others go about")
	folk.clear()


## What a line says stands or shines does: the altar moved, or a house whose ground is not clear, takes its lines away.
func _check_true_lines() -> void:
	check(Config.START_FIELD_ALWAYS_LIT and str(NamesKo.VILLAGER_LINES[&"farmer"][0][0]).contains("텃밭은 빛이 없어도"), "the village's garden needs no light (Farming.crop_light)")
	var d: WorldData = _oak(1)
	var inn_line: String = NamesKo.VILLAGER_LINES[&"farmer"][6][0]
	check(inn_line.contains("여관") and VillagerTalk.lines_for(&"farmer", DayClock.Phase.DAY, _progress(1), d).has(inn_line), "the inn stands: he speaks of it")
	check(not VillagerTalk.lines_for(&"farmer", DayClock.Phase.DAY, _progress(1), _oak()).has(inn_line), "it waits at tier 1: he does not")
	for text: String in VillagerTalk.lines_for(&"innkeeper", DayClock.Phase.DAY, _progress(2), d):
		check(not text.contains("풍차가"), "nor she of a mill that waits")
	var by_altar: Dictionary[StringName, String] = {&"farmer": "제단 곁", &"innkeeper": "제단 불빛", &"miller": "빛을 쬐"}
	for moved: bool in [false, true]:
		if moved:
			NewWorldsTest.put(d, AltarMove.pickup_edits(d))
			d.refresh_altar_rect()
		for id: StringName in by_altar:
			var said: bool = false
			for text: String in VillagerTalk.lines_for(id, DayClock.Phase.DUSK, _progress(1), d):
				said = said or text.contains(by_altar[id])
			check(said != moved, "%s speaks of the altar's light at dusk only while it is there (moved: %s)" % [id, moved])
		check(VillagerTalk.lines_for(&"farmer", DayClock.Phase.DUSK, _progress(1), d).size() >= 4, "and always has something to say")


## What the people can see of the players' deeds, each by itself, and gone again.
func _check_deeds() -> void:
	var d: WorldData = _oak(1)
	d.progress = _progress(1)
	d.collection = Collection.new()
	check(VillageDeeds.seen(d).is_empty(), "a new world: nothing yet: %s" % [VillageDeeds.seen(d)])
	d.collection.register(&"take_ash_owl")
	check_eq(VillageDeeds.seen(d), [&"ash_owl"] as Array[StringName], "a creature lives here")
	d.collection = Collection.new()
	for i: int in 3:
		d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, PilgrimRoad.wanted(PilgrimRoad.posts(d))[0]), WorldData.PLACEABLE_LANTERN)
		check_eq(VillageDeeds.seen(d).has(VillageDeeds.ROAD), i == 2, "%d lamps of a stretch" % (i + 1))
	d = _oak(0)
	d.progress = _progress()
	var at: Vector2i = Vector2i((SafeZone.for_world(d).center + Vector2(SafeZone.for_world(d).radius, 0.0)) / Config.TILE) + Vector2i(10, 0)
	for y: int in range(-1, 4):
		for x: int in range(-1, 5):
			var c: Vector2i = at + Vector2i(x, y)
			d.set_value(WorldData.Layer.VEGETATION, c, 0)
			d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN if c == at else WorldData.PLACEABLE_NONE)
			if x < 0 or y < 0 or x == 4 or y == 3:
				d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))
	check(VillageDeeds.seen(d).is_empty(), "no door: a pocket")
	d.set_value(WorldData.Layer.WALL, at + Vector2i(2, 3), Walls.pack(Walls.KIND_DOOR, 0))
	check(Shelter.holds(d, at + Vector2i(2, 1)) and VillageDeeds.seen(d) == ([VillageDeeds.SHELTER] as Array[StringName]), "a closed, lit room out there: %s" % [VillageDeeds.seen(d)])
	var altar: Rect2i = d.altar_rect
	d.altar_rect = Rect2i(at + Vector2i(6, 0), altar.size)
	check(not VillageDeeds.has_shelter(d), "in the altar's light it is nothing to speak of")
	d.altar_rect = altar
	d.set_value(WorldData.Layer.WALL, at + Vector2i(1, -1), 0)
	check(VillageDeeds.seen(d).is_empty(), "a gap in its wall: none")
	var value: int = WorldItems.value_of(WildGrowth.RING_OF[1])
	for off: Vector2i in WildGrowth.RING:
		check(not VillageDeeds.has_ring(d), "not yet a ring")
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(20, 80) + off, value)
	check(VillageDeeds.has_ring(d), "a ring of mushrooms")
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(20, 80) + WildGrowth.RING[3], 0)
	check(not VillageDeeds.has_ring(d), "one picked: no more")
	for i: int in 4:
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(30 + i, 80), Farming.Field.new(1, Farming.RIPE_STAGE, i == 1, false, i == 0).value())
	check(VillageDeeds.ripe(d) == 3 and VillageDeeds.seen(d).has(VillageDeeds.RIPE), "three ripe plots; the withered one does not count: %d" % VillageDeeds.ripe(d))
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(33, 80), 0)
	check(not VillageDeeds.seen(d).has(VillageDeeds.RIPE), "two are not worth a word")
	# kept till something changes, and only so many doors looked at, the near ones
	d = _oak(0)
	d.progress = _progress()
	d.collection = Collection.new()
	var eyes: VillageDeeds = VillageDeeds.new()
	var mid: Vector2i = Vector2i(SafeZone.for_world(d).center) / Config.TILE
	var r: int = int(SafeZone.for_world(d).radius) / Config.TILE
	eyes.mind(d)
	check(eyes.knows(d) and eyes.look(d).is_empty(), "nothing")
	_room(d, mid + Vector2i(r + 6, 0))
	for i: int in 3:
		d.set_value(WorldData.Layer.WALL, mid + Vector2i(-6 + i * 3, r + 1), Walls.pack(Walls.KIND_DOOR, 0))
	check(not eyes.knows(d) and eyes.look(d).is_empty() and not eyes.knows(d), "a room built since: not known of, and asking does not go round")
	eyes.mind(d)
	check_eq(eyes._doors.size(), 4, "four doors to try")
	for i: int in 3:
		eyes.step(d)
		eyes.mind(d)  # nothing changed: it goes on where it was
		check(not eyes.knows(d) and eyes.look(d).is_empty(), "a door a tick: %d" % i)
	eyes.step(d)
	check(eyes.knows(d) and eyes.look(d) == ([VillageDeeds.SHELTER] as Array[StringName]), "the fourth leads into it")
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(3, 3), 1 - mini(d.get_value(WorldData.Layer.VEGETATION, Vector2i(3, 3)), 1))
	eyes.mind(d)
	check(eyes.knows(d), "a plant more: the rooms are as they were")
	d.collection.register(&"take_ash_owl")
	check_eq(eyes.look(d), [&"ash_owl", VillageDeeds.SHELTER] as Array[StringName], "a creature more: seen at once")
	d.altar_rect.position.x += 1
	check(not eyes.knows(d) and not eyes.look(d).has(VillageDeeds.SHELTER), "the altar moved: not known")
	eyes.mind(d)
	check(not eyes._doors.is_empty(), "all are tried anew")
	_try_all(eyes, d)
	check(eyes.look(d).has(VillageDeeds.SHELTER), "and it is found again")
	d.set_value(WorldData.Layer.PLACEABLE, mid + Vector2i(r + 6, 0), WorldData.PLACEABLE_NONE)
	eyes.mind(d)
	_try_all(eyes, d)
	check(eyes.knows(d) and not eyes.look(d).has(VillageDeeds.SHELTER), "its lamp taken: no more")
	d.set_value(WorldData.Layer.PLACEABLE, mid + Vector2i(r + 6, 0), WorldData.PLACEABLE_LANTERN)
	for i: int in 24:
		d.set_value(WorldData.Layer.WALL, mid + Vector2i(-6 + i % 12, r + 1 + i / 12), Walls.pack(Walls.KIND_DOOR, 0))
	eyes.mind(d)
	check(eyes._doors.size() >= 20 and VillageDeeds.has_shelter(d), "%d doors nearer by: the room beyond them is seen all the same" % (eyes._doors.size() - 1))
	_try_all(eyes, d)
	check(eyes.look(d).has(VillageDeeds.SHELTER), "gone round to as well")
	_check_changed_meanwhile()
	d = _oak(0)
	d.progress = _progress()
	_room(d, mid - Vector2i(r + VillageDeeds.NEAR_TILES + 6, 0))
	check(not VillageDeeds.has_shelter(d), "far out nobody comes by")


## What was so only for the tick a door is tried in is no answer.
func _check_changed_meanwhile() -> void:
	var d: WorldData = _oak(0)
	d.progress = _progress()
	var at: Vector2i = Vector2i(SafeZone.for_world(d).center) / Config.TILE + Vector2i(int(SafeZone.for_world(d).radius) / Config.TILE + 6, 0)
	_room(d, at)
	var door: Vector2i = at + Vector2i(2, 3)
	var shut: int = d.get_value(WorldData.Layer.WALL, door)
	var eyes: VillageDeeds = VillageDeeds.new()
	eyes.mind(d)
	d.set_value(WorldData.Layer.WALL, door, 0)
	eyes.step(d)
	d.set_value(WorldData.Layer.WALL, door, shut)
	eyes.mind(d)
	_try_all(eyes, d)
	check(eyes.look(d).has(VillageDeeds.SHELTER), "its door away in that tick: found all the same")
	d.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_NONE)
	eyes = VillageDeeds.new()
	eyes.mind(d)
	d.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_LANTERN)
	eyes.step(d)
	d.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_NONE)
	eyes.mind(d)
	_try_all(eyes, d)
	check(eyes.knows(d) and not eyes.look(d).has(VillageDeeds.SHELTER), "lit in that tick only: no shelter")


func _try_all(eyes: VillageDeeds, d: WorldData) -> void:
	for i: int in 200:
		eyes.step(d)
	check(eyes._doors.is_empty(), "all doors tried")


## What Main does over the ticks: `v`'s people have gone round all there is.
func _go_round(v: VillagerTalk.Visit, p: WorldProgress) -> void:
	v.mind(p)
	_try_all(v._eyes, v.data)
	v.mind(p)


## A closed, lit room of 4 x 3 tiles, its upper left floor tile `at`.
func _room(d: WorldData, at: Vector2i) -> void:
	for y: int in range(-1, 4):
		for x: int in range(-1, 5):
			var c: Vector2i = at + Vector2i(x, y)
			d.set_value(WorldData.Layer.VEGETATION, c, 0)
			d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN if c == at else WorldData.PLACEABLE_NONE)
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0) if x < 0 or y < 0 or x == 4 or y == 3 else 0)
	d.set_value(WorldData.Layer.WALL, at + Vector2i(2, 3), Walls.pack(Walls.KIND_DOOR, 0))


## They speak of the new at once, of the old once a day, never the same twice a day; requests and remarks go on as they were.
func _check_notices() -> void:
	var deeds: Array[StringName] = VillageBeasts.KINDS + ([VillageDeeds.ROAD, VillageDeeds.SHELTER, VillageDeeds.RING, VillageDeeds.RIPE,
		VillageDeeds.HARE, VillageDeeds.HARE_GONE] as Array[StringName])
	var spoken: Dictionary[StringName, bool] = {}
	var texts: Dictionary[String, StringName] = {}
	for id: StringName in VillagerTalk.IDS:
		for row: Array in NamesKo.VILLAGER_NOTICES[id]:
			var text: String = row[0]
			var deed: StringName = row[1]
			_finished(text, String(id))
			check(deeds.has(deed) and not texts.has(text), "a deed there is, a line of its own: %s" % text)
			texts[text] = deed
			spoken[deed] = true
	check_eq(spoken.size(), deeds.size(), "somebody speaks of each")
	var d: WorldData = _oak(1)
	d.progress = _progress(1)
	d.collection = Collection.new()
	d.collection.register(&"take_lamp_fox")
	d.collection.register(&"take_silver_stag")
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(1, false, d)
	var p: WorldProgress = d.progress
	p.served.assign(VillagerTalk.IDS)  # nobody asks for anything: only what they speak of
	var talks: Callable = func(n: int) -> Array[StringName]:
		var out: Array[StringName] = []
		for i: int in n:
			var text: String = v.talk(&"farmer", p, null, DayClock.Phase.DAY).text
			check(not text.is_empty(), "he says something")
			if texts.has(text):
				out.append(texts[text])
		return out
	var first: Array[StringName] = talks.call(12)
	check(first.is_empty(), "what was there before is no news: %s" % [first])
	p.day = 3
	first = talks.call(12)
	check(first.size() == 1, "of what was there before, one: %s" % [first])
	p.day = 4
	check_eq(talks.call(12), [] as Array[StringName], "and no more of it on the next day")
	p.day = 6
	var second: Array[StringName] = talks.call(12)
	check(second.size() == 1 and second != first, "the other, three days on: %s" % [second])
	p.day = 9
	check_eq(talks.call(12), first, "and the first again")
	d.collection.register(&"take_ash_owl")
	for off: Vector2i in WildGrowth.RING:
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(20, 80) + off, WorldItems.value_of(WildGrowth.RING_OF[0]))
	check_eq(talks.call(1), [VillageDeeds.RING] as Array[StringName], "news at once")
	check_eq(talks.call(12), [] as Array[StringName], "and once")
	var one: Vector2i = Vector2i(20, 80) + WildGrowth.RING[0]
	var grew: int = d.get_value(WorldData.Layer.VEGETATION, one)
	d.set_value(WorldData.Layer.VEGETATION, one, 0)
	talks.call(1)
	d.set_value(WorldData.Layer.VEGETATION, one, grew)
	check_eq(talks.call(12), [] as Array[StringName], "gone and there again on the same day: not the same words")
	var hers: String = v.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text
	check(not texts.has(hers), "the owl was taken only today: %s" % hers)
	p.day = 10
	hers = v.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text
	check(texts.has(hers) and texts[hers] == &"ash_owl", "the day after each tells of the news it has a word for")
	check_eq(talks.call(12), [VillageDeeds.RING] as Array[StringName], "the ring that came again is news of its own")
	p.day = 11
	check_eq(talks.call(12), [] as Array[StringName], "news no longer")
	# four rings one after the other, and nobody asked: one word, on one day; who has none for it keeps none
	for i: int in 4:
		d.set_value(WorldData.Layer.VEGETATION, one, 0)
		v.talk(&"smith", p, null, DayClock.Phase.DAY)
		d.set_value(WorldData.Layer.VEGETATION, one, grew)
		v.talk(&"smith", p, null, DayClock.Phase.DAY)
	p.day = 13
	check_eq(talks.call(12), [VillageDeeds.RING] as Array[StringName], "of all four once")
	p.day = 14
	check_eq(talks.call(12), [] as Array[StringName], "and not again the next day")
	var kept: Array = v._news.get(&"smith", [])
	check(not kept.has(VillageDeeds.RING), "the smith has no word for a ring: %s" % [kept])
	# carried: no word of what lives by its light; set down again: no news
	var stood: Rect2i = d.altar_rect
	p.day = 15
	d.altar_rect = Rect2i()
	check_eq(talks.call(12), [] as Array[StringName], "the altar carried: nothing")
	check(VillageDeeds.seen(d).is_empty(), "nor is there anything to see")
	d.altar_rect = stood
	p.day = 16
	check_eq(talks.call(12), [] as Array[StringName], "set down again: all as it was")
	# a room of theirs goes into the altar's light and out of it: news once
	var rooms: Array[StringName] = []
	var out_at: Vector2i = Vector2i((SafeZone.for_world(d).center + Vector2(SafeZone.for_world(d).radius, 0.0)) / Config.TILE) + Vector2i(8, 0)
	for i: int in 2:
		if i == 0:
			_room(d, out_at)
			check_ne(texts.get(v.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text, &""), VillageDeeds.SHELTER, "nobody went round yet")
		else:
			d.altar_rect = stood
		_go_round(v, p)
		var says: String = v.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text
		rooms.append(texts.get(says, &""))
		d.altar_rect = Rect2i(out_at + Vector2i(6, 0), stood.size)
		check(not VillageDeeds.seen(d).has(VillageDeeds.SHELTER), "in the light")
		v.talk(&"innkeeper", p, null, DayClock.Phase.DAY)
		p.day = 19
	check(rooms[0] == VillageDeeds.SHELTER and rooms[1] != VillageDeeds.SHELTER, "a room is news once: %s" % [rooms])
	# a world opened with the altar carried: what is there as it is set down is no news
	d.altar_rect = Rect2i()
	var opened: VillagerTalk.Visit = VillagerTalk.Visit.new(1, false, d)
	d.altar_rect = stood
	p.day = 18  # no day of hers for the old
	check(not texts.has(opened.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text), "opened while it was carried: no news either")
	_go_round(opened, p)
	check(opened._eyes._shelter and not texts.has(opened.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text), "nor the room, once gone round")
	opened = VillagerTalk.Visit.new(1, false, d)
	_go_round(opened, p)
	check(opened._eyes._shelter and not texts.has(opened.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text), "opened with the room there: no news")
	# what is built after the first look round, before anybody was asked, is news
	d.set_value(WorldData.Layer.VEGETATION, one, 0)
	opened = VillagerTalk.Visit.new(1, false, d)
	check(not opened._looked and not opened._eyes._doors.is_empty(), "a world opened: its doors are left to the ticks")
	_go_round(opened, p)
	d.set_value(WorldData.Layer.VEGETATION, one, grew)
	check_eq(texts.get(opened.talk(&"farmer", p, null, DayClock.Phase.DAY).text, &""), VillageDeeds.RING, "a ring since: news at the first talk")
	# a creature that came before they had gone round all doors: news the day after, as any
	d.collection = Collection.new()
	opened = VillagerTalk.Visit.new(1, false, d)
	d.collection.register(&"take_ash_owl")
	_go_round(opened, p)
	check(opened._looked and not opened._seen.has(&"ash_owl"), "the first look is had on a day: who came today is not seen yet")
	p.day = 19
	check_eq(texts.get(opened.talk(&"innkeeper", p, null, DayClock.Phase.DAY).text, &""), &"ash_owl", "and is news tomorrow")
	p.day = 18
	# in a session the progress's day stands still: the sky's counts
	v.today = 18
	var his: Array[StringName] = talks.call(12)
	check_eq(his.size(), 1, "the sky's day")
	v.today = 21
	his = talks.call(12)
	check_eq(his.size(), 1, "and the next that is his")
	v.today = -1
	p.day = 24
	v.feast = true
	check_eq(talks.call(6), [] as Array[StringName], "an evening to dance: of that")
	v.feast = false
	p.day = 27
	p.served.clear()
	# beside a request: asked first, then the notice, then a remark, then the request again
	var solo: VillagerTalk.Visit = VillagerTalk.Visit.new(1, true, d)
	_go_round(solo, p)
	var said: PackedStringArray = []
	for i: int in 4:
		said.append(solo.talk(&"farmer", p, Inventory.new(), DayClock.Phase.DAY).text)
	check(said[0] == said[3] and texts.has(said[1]) and not texts.has(said[2]) and said[2] != said[0], "asked, noticed, remarked, asked: %s" % [said])
	# the rain's own line still comes first of the remarks
	check_eq(solo.talk(&"smith", null, null, DayClock.Phase.DAY, Weather.Kind.RAIN).text.is_empty(), false, "without progress too")


func _progress(tier: int = 0, leader: bool = false, saint: bool = false, day: int = 1) -> WorldProgress:
	var p: WorldProgress = WorldProgress.new()
	p.altar_tier = tier
	p.day_tier = tier
	p.boss_defeated = leader
	p.boss2_defeated = saint
	p.day = day
	return p


func _finished(text: String, what: String) -> void:
	check(not text.is_empty() and not text.contains("{") and not text.contains("!") and text.right(1) in [".", "?"], "%s is a finished line: '%s'" % [what, text])
	var lines: PackedStringArray = SpeechBubble.lines_of(text)
	check(lines.size() <= 4 and " ".join(lines) == text and SpeechBubble.size_of(lines).x <= Config.BUBBLE_TEXT_W + 2 * SpeechBubble.PAD.x, "%s fits four short lines (%d): '%s'" % [what, lines.size(), text])


## In a session what speaks of the hearer's own doing is only for who did it, as far as this machine knows.
func _check_his() -> void:
	var d: WorldData = _oak(1)
	d.progress = _progress(1)
	d.collection = Collection.new()
	var p: WorldProgress = d.progress
	p.tales[&"smith"] = VillageTales.ENDS
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(1, false, d)
	v.mind(p)  # his first look round: the road is news after that
	var at: Vector2i = Vector2i.ZERO
	for i: int in 3:
		at = PilgrimRoad.spot(d, PilgrimRoad.wanted(PilgrimRoad.posts(d))[0])
		d.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_LANTERN)
	var heard: Callable = func() -> Array:
		var out: Dictionary[String, bool] = {}
		for day: int in 12:
			p.day += 1
			p.serve(&"smith")
			for i: int in 8:
				out[v.talk(&"smith", p, null, DayClock.Phase.DAY).text] = true
			p.served.clear()
		return [out.has(NamesKo.ROAD_BY_HIM), out.has(NamesKo.POSTS_BY_HIM)]
	v.among_others = true
	check_eq(heard.call(), [false, false], "a session: others set the lamps up and did his last favour")
	v.lamps_put.append(Vector2i(1, 1))
	check_eq(heard.call(), [false, false], "a lamp of his own, but not on the road")
	v.lamps_put.append(at)
	check_eq(heard.call(), [true, false], "one of them is his")
	v.ended[&"smith"] = true
	check_eq(heard.call(), [true, true], "and the lamp posts were given to him")
	v.among_others = false
	v.lamps_put.clear()
	v.ended.clear()
	check_eq(heard.call(), [true, true], "alone: who else")
	# they will come too: said where he stood as the last was lit, and not again; else as he comes up
	var w: VillagerTalk.Visit = VillagerTalk.Visit.new(1, false, d)
	w.among_others = true
	p.tales[LampHelp.KEY] = LampHelp.AFTER - 1
	w.hears_of_lamps(p)
	p.tales[LampHelp.KEY] = LampHelp.AFTER
	w.hears_of_lamps(p)
	check_eq([w.tells_of_promise(), w.tells_of_promise()], [NamesKo.LAMPS_PROMISE_ALL, ""], "a host who was below: once")
	w._lamps_go = 0
	w.promise()
	w.tells_of_promise()
	w.hears_of_lamps(p)
	check_eq(w.tells_of_promise(), "", "who was told on the spot is not told again")


## What he carries (Renown): a name is told of once by each who has a word for its kind, while his weapon goes by it and he has it with him; a gleam is no deed.
func _check_renown() -> void:
	var texts: Dictionary[String, bool] = {}
	var kinds: Dictionary[StringName, bool] = {}
	for id: StringName in NamesKo.VILLAGER_RENOWN:
		check(VillagerTalk.IDS.has(id), "%s lives here" % id)
		for kind: StringName in NamesKo.VILLAGER_RENOWN[id]:
			var raw: String = NamesKo.VILLAGER_RENOWN[id][kind]
			check(not texts.has(raw), "a line of its own: %s" % raw)
			texts[raw] = true
			kinds[kind] = true
			for name: StringName in NamesKo.VOWS:
				for class_id: String in Config.CLASSES:
					if Renown.kind_of(name) == kind or not raw.contains("{weapon}"):
						_finished(raw.format({"weapon": NamesKo.item_of_deed(Vow.silver(class_id), 0, name, class_id)}), String(id))
	check_eq(kinds.size(), 7, "somebody has a word for each kind: %s" % [kinds.keys()])
	var d: WorldData = _oak(1)
	d.progress = _progress(2)
	var p: WorldProgress = d.progress
	p.served.assign(VillagerTalk.IDS)
	var inv: Inventory = Inventory.new()
	inv.slots[0] = ItemStack.new(&"sword_t1", 1, 0)
	var vow: Vow = Vow.new()
	vow.names.append(&"first_ambush")
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(1, true, d)
	v.renown.mind(vow, "paladin", null)
	var says: Callable = func(id: StringName) -> String:
		v.renown.mind(vow, "paladin", inv)
		return v.tells_of_arms(id, p, inv)
	check_eq([says.call(&"farmer"), says.call(&"smith")], ["", ""], "what he came with is no news")
	vow.done_first(&"first_leader")
	var name: String = NamesKo.item_of_deed(&"sword_t1", 0, &"first_leader", "paladin")
	check(name != NamesKo.item(&"sword_t1") and v.talk(&"farmer", p, inv, DayClock.Phase.DAY).text != "", "he says something")
	v.renown.mind(vow, "paladin", inv)
	check(v.talk(&"smith", p, inv, DayClock.Phase.DAY).text.contains(name), "a name won in iron, at the first talk after it")
	check_eq(says.call(&"smith"), "", "and once")
	p.day += 1
	inv.slots[5] = ItemStack.new(&"sword_t2", 1, 0)
	check_eq(says.call(&"smith"), NamesKo.VILLAGER_RENOWN[&"smith"][Renown.SILVER], "the first silver weapon")
	vow.put_gleam(&"sword_t2", "paladin")
	check_eq(says.call(&"smith"), "", "one such word a day")
	p.day += 1
	check_eq(says.call(&"smith"), NamesKo.VILLAGER_RENOWN[&"smith"][Renown.GLEAM], "what was paid for: what it does, no praise")
	p.day += 1
	vow.take(&"short_night", "w")
	vow.keep()
	var silver: ItemStack = inv.slots[5]
	inv.slots[5] = null
	check_eq([says.call(&"smith"), says.call(&"innkeeper")], ["", ""], "a vow's name is the silver one's: not with that given away")
	inv.slots[5] = silver
	vow.turn(&"sword_t2", "paladin")
	check_eq(says.call(&"innkeeper"), "", "nor while it goes by another")
	while vow.goes_by(&"sword_t2", "paladin") != &"short_night":
		vow.turn(&"sword_t2", "paladin")
	name = NamesKo.item_of_deed(&"sword_t2", 0, &"short_night", "paladin")
	check(str(says.call(&"smith")).contains(name) and str(says.call(&"innkeeper")).contains(name) and str(says.call(&"miller")).is_empty(), "then those who have a word for a vow")
	inv.slots[6] = ItemStack.new(&"armor_rare", 1, 0)
	p.day += 1
	check_eq(says.call(&"innkeeper"), "", "the rare armour in the bag")
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_rare", 1, 0))
	check_eq(says.call(&"innkeeper"), NamesKo.VILLAGER_RENOWN[&"innkeeper"][Renown.RARE], "and on him")
	# opened anew: a name of before is spoken of now and then, in the old things' turn
	v = VillagerTalk.Visit.new(1, true, d)
	v.renown.mind(vow, "paladin", inv)
	var told: int = 0
	for i: int in 2 * VillagerTalk.OLD_DAYS:
		p.day += 1
		var today: int = 0
		for n: int in 12:
			today += int(v.talk(&"innkeeper", p, inv, DayClock.Phase.DAY).text.contains(name))
		check(today <= 1, "no more than once a day")
		told += today
	check_eq(told, 2, "every %d days" % VillagerTalk.OLD_DAYS)


func _check_lines() -> void:
	check_eq(Config.ENTRANCE2_TIER, 1, "the lines say the second dungeon opens at tier 1")
	var split: WorldData = WorldData.new(Vector2i(8, 8))
	split.progress = _progress(Config.ENTRANCE3_TIER, true, true)
	split.put_placeable(Rect2i(2, 2, 2, 2), WorldData.PLACEABLE_ENTRANCE3)
	for id: StringName in VillagerTalk.IDS:
		var rows: Array = NamesKo.VILLAGER_LINES[id]
		check(rows.size() >= 6 and not NamesKo.villager(id).is_empty(), "%s has its name and %d lines" % [id, rows.size()])
		var seen: Dictionary[String, bool] = {}
		for row: Array in rows:
			var raw: String = row[0]
			_finished(NamesKo.villager_line(raw), String(id))
			check(not seen.has(raw), "said once in its list")
			seen[raw] = true
		var heard: Dictionary[String, bool] = {}
		for phase: int in DayClock.Phase.values():
			for tier: int in Config.ALTAR_TIER_MAX + 1:
				for bosses: int in 3:
					var p: WorldProgress = _progress(tier, bosses > 0, bosses > 1)
					p.tales[id] = VillageTales.ENDS
					for sky: int in Weather.Kind.values():
						var fits: PackedStringArray = VillagerTalk.lines_for(id, phase, p, null, sky)
						check(fits.size() >= 4, "%s always has something to say (%d)" % [id, fits.size()])
						for text: String in fits + VillagerTalk.lines_for(id, phase, p, null, sky, true):
							heard[text] = true
						if sky != Weather.Kind.CLEAR:
							check(not VillagerTalk.lines_for(id, phase, p).has(fits[0]), "%s speaks of the %s first: %s" % [id, Weather.NAMES[sky], fits[0]])
		for down: bool in [false, true]:
			split.progress.boss3_defeated = down
			for text: String in VillagerTalk.lines_for(id, DayClock.Phase.DAY, split.progress, split):  # of the third way down, where there is one
				heard[text] = true
		check_eq(heard.size(), rows.size(), "%s: every line comes up some time" % id)
		var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(1, false)
		for talks: int in 3:
			visit.talk(id, null, null, DayClock.Phase.DAY)
		check_eq(visit.talk(id, null, null, DayClock.Phase.DAY, Weather.Kind.RAIN).text, NamesKo.villager_line(VillagerTalk.lines_for(id, DayClock.Phase.DAY, null, null, Weather.Kind.RAIN)[0]),
			"%s speaks of the rain as it comes, however many talks before" % id)
		# every one that is true now before any is made again, day after day, and then the one heard longest ago; a request in between takes no turn
		var bag: Inventory = Inventory.new()
		var p2: WorldProgress = _progress(1)
		var home: VillagerTalk.Visit = VillagerTalk.Visit.new(1)
		var all: PackedStringArray = VillagerTalk.lines_for(id, DayClock.Phase.DAY, p2)
		var said: PackedStringArray = []
		while said.size() < all.size() * 2:
			p2.day += 1
			for talks: int in 4:
				var r: VillagerTalk.Request = home.open_request(id, p2)
				var text: String = home.talk(id, p2, bag, DayClock.Phase.DAY).text
				if r == null or text != home.asks(id, r):
					said.append(text)
		var once: PackedStringArray = said.slice(0, all.size())
		check(Array(all).all(func(line: String) -> bool: return once.has(NamesKo.villager_line(line))), "%s: each of its %d remarks before one comes again" % [id, all.size()])
		check_eq(said.slice(all.size(), all.size() * 2), once, "%s: then they come in the same order" % id)
	# the farmer's two hints of what a morning brings: each under its own sky, in a session too
	for hint: Array in [["하루 그냥 둬 보세요", Weather.Kind.FOG], ["심지도 않은 싹", Weather.Kind.WIND]] as Array[Array]:
		var part: String = hint[0]
		var of_it: Callable = func(text: String) -> bool: return text.contains(part)
		for sky: int in Weather.Kind.values():
			var alone: int = Array(VillagerTalk.lines_for(&"farmer", DayClock.Phase.DAY, null, null, sky)).filter(of_it).size()
			check_eq(alone, 1 if sky == hint[1] else 0, "'%s' under a sky of %s" % [part, Weather.NAMES[sky]])
			for solo: bool in [true, false] as Array[bool]:
				var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(1, solo)
				var said: Array[String] = []
				for talks: int in 20:
					said.append(visit.talk(&"farmer", null, null, DayClock.Phase.DAY, sky).text.replace("\n", " "))
				check_eq(said.any(of_it), sky == hint[1], "'%s' said, %s, %s" % [part, Weather.NAMES[sky], "alone" if solo else "in a session"])
	var late: PackedStringArray = VillagerTalk.lines_for(&"farmer", DayClock.Phase.NIGHT, _progress())
	check(late[0].contains("밤") or late[0].contains("해가 지면") or late[0].contains("아직은"), "what fits the hour comes first: %s" % late[0])
	var by_altar: int = 0
	for id: StringName in VillagerTalk.IDS:
		for row: Array in NamesKo.VILLAGER_LINES[id]:
			var when: Dictionary = row[1]
			if when.has("home"):
				var text: String = row[0]
				by_altar += 1 if VillagerTalk.lines_for(id, DayClock.Phase.NIGHT, _progress(3)).has(text) else 0
				check(not VillagerTalk.lines_for(id, DayClock.Phase.NIGHT, _progress(3), null, Weather.Kind.RAIN).has(text), "%s: at its door in the rain, no word of the altar's light" % id)
	check(by_altar > 0, "under a clear sky it has one")
	for text: String in VillagerTalk.lines_for(&"smith", DayClock.Phase.DAY, _progress(1)):
		check(not text.contains("해 지면") and not text.contains("쓰러뜨린"), "by day, the saint alive: no line of the night or its fall")


func _check_requests() -> void:
	for id: StringName in VillagerTalk.IDS:
		for tier: int in Config.ALTAR_TIER_MAX + 1:
			var kinds: Dictionary[StringName, bool] = {}
			var last: StringName = &""
			for day: int in range(1, 41):
				var r: VillagerTalk.Request = VillagerTalk.request(id, 77, day, tier)
				var again: VillagerTalk.Request = VillagerTalk.request(id, 77, day, tier)
				if not check(r != null and r.count > 0 and r.reward > 0 and r.item != last, "%s day %d: a request, another than yesterday's" % [id, day]):
					break
				check(again.item == r.item and again.count == r.count and again.reward == r.reward, "the same however often it is worked out")
				kinds[r.item] = true
				last = r.item
				_finished(NamesKo.villager_ask(id, r.item, r.count, r.reward), "%s asking for %s" % [id, r.item])
			var turns: int = Config.VILLAGER_REQUESTS_BY_TURNS[id].size() if tier >= 3 else 0
			check(kinds.size() == VillagerTalk.rows_at(id, tier).size() + turns and kinds.size() >= 4, "%s at tier %d asks for each of its %d things" % [id, tier, kinds.size()])
			# the altar goes up during the day: the next one's is another thing still
			var same: int = 0
			for seed: int in 40:
				for day: int in range(1, 21):
					var now: VillagerTalk.Request = VillagerTalk.request(id, seed, day, tier)
					same += 1 if tier < Config.ALTAR_TIER_MAX and now.item == VillagerTalk.request(id, seed, day + 1, tier + 1).item else 0
			check_eq(same, 0, "%s: tier %d and the day after %d: never the same thing" % [id, tier, tier + 1])
		for way: int in NamesKo.COMPASS.size():  # a crystal, with where the elite of the day stands
			for kind: StringName in (Config.HERETIC_MIX["dungeon"] as Dictionary).keys() + (Config.HERETIC_MIX["dungeon2"] as Dictionary).keys():
				for trick: bool in [false, true] as Array[bool]:
					var mark: DayMark.Spot = DayMark.Spot.new()
					mark.way = way
					mark.kind = kind
					mark.map = Config.MAP_DUNGEON2 if (Config.HERETIC_MIX["dungeon2"] as Dictionary).has(kind) else Config.MAP_DUNGEON
					mark.trick = trick
					if VillagerTalk.rows_at(id, 1).any(func(row: Array) -> bool: return row[0] == &"crystal_fire"):
						_finished(NamesKo.villager_ask(id, &"crystal_fire", 1, 18, mark), "%s asking for a crystal" % id)
						_finished(NamesKo.villager_ask(id, &"crystal_fire", 1, 18, mark, true), "%s asking for a crystal, the second" % id)
						check(NamesKo.villager_ask(id, &"crystal_fire", 1, 18, mark).contains("타락한 던전") == (mark.map == Config.MAP_DUNGEON2)
							and NamesKo.villager_ask(id, &"crystal_fire", 1, 18, mark).contains("던전"), "%s says where" % id)
		var all: Array = NamesKo.VILLAGER_THANKS[id]
		var glad: VillagerTalk.Visit = VillagerTalk.Visit.new(1)
		var said: Array = []
		for i: int in all.size() * 2:
			said.append(glad.thanks(id))
		check(all.size() == 4 and said == all + all, "%s thanks him in four ways, each before one comes again: %s" % [id, said])
		for text: String in all:
			_finished(text, "thanks")
	for text: String in NamesKo.STRAW_FIRST + ([NamesKo.STRAW_BETTER, NamesKo.STRAW_WORSE] as Array[String]):
		_finished(text, "the scarecrow")
	_finished(NamesKo.VILLAGER_BAG_FULL, "a full bag")
	_finished(NamesKo.VILLAGER_BAG_FULL_GIFT, "a full bag, with a gift")
	for id: StringName in NamesKo.VILLAGER_TALES:
		for at: int in NamesKo.VILLAGER_TALES[id]:
			_finished(NamesKo.villager_tale(id, at), "%s's tale at %d" % [id, at])
	var favours: Array[String] = [NamesKo.FAVOUR_WATERED.format({"n": VillageFavour.WATERS}), NamesKo.FAVOUR_NO_DRY, NamesKo.FAVOUR_UNSOWN, NamesKo.FAVOUR_NO_SHRINE,
		NamesKo.FAVOUR_NO_ORE]
	favours.append_array(NamesKo.FAVOUR_WEATHER + NamesKo.FAVOUR_WEATHER_AFTER)
	for i: int in 8:
		for text: String in [NamesKo.FAVOUR_SHRINE, NamesKo.FAVOUR_IRON, NamesKo.FAVOUR_COPPER] as Array[String]:
			favours.append(NamesKo.favour_side(text, Vector2.RIGHT.rotated(i * PI / 4.0)))
	for text: String in favours:
		_finished(text, "a favour")
		check(not text.contains("—") and not text.contains("–") and not text.contains(" - "), "no dash: %s" % text)
	var counts: Dictionary[int, bool] = {}
	var firsts: Dictionary[StringName, bool] = {}
	for seed: int in 40:
		check_eq(VillagerTalk.request(&"farmer", seed, 1, 0).item, &"log", "a new world's first day: what its player fells just then")
		check(VillagerTalk.request(&"farmer", seed, 1, 2).item != VillagerTalk.request(&"farmer", seed, 2, 2).item, "one from before the days were counted: two things in two days")
		var r: VillagerTalk.Request = VillagerTalk.request(&"farmer", seed, 3, 0)
		firsts[r.item] = true
		counts[r.count] = true
	check(firsts.size() >= 3 and counts.size() >= 3, "another world, another request")


## The least one of `item` costs with silver alone: bought from him or made from what he sells (every recipe walked until nothing gets cheaper).
func _costs() -> Dictionary[StringName, float]:
	var cost: Dictionary[StringName, float] = {}
	for o: Shop.Offer in Shop.offers():
		cost[o.item] = o.price
	var better: bool = true
	while better:
		better = false
		for r: Crafting.Recipe in Crafting.recipes():
			if not ItemDB.has(r.output) or r.out_count <= 0:
				continue
			var sum: float = 0.0
			for ing: Crafting.Ingredient in r.inputs:
				var least: float = ShopTest.least_cost(ing, cost)
				if least < 0.0:
					sum = -1.0
					break
				sum += least * ing.count
			if sum >= 0.0 and (not cost.has(r.output) or sum / r.out_count < cost[r.output] - 0.001):
				cost[r.output] = sum / r.out_count
				better = true
	return cost


func _check_no_profit() -> void:
	var cost: Dictionary[StringName, float] = _costs()
	check(cost.has(&"ingot_copper") and is_equal_approx(cost[&"ingot_copper"], 8.0), "an ingot costs its ore")
	for id: StringName in Config.VILLAGER_REQUESTS:
		for row: Array in VillagerTalk.every_row(id):
			var item: StringName = row[0]
			var least: int = row[2]
			var most: int = row[3]
			var each: int = row[4]
			var asks: Dictionary = NamesKo.VILLAGER_ASKS[id]
			check(ItemDB.has(item) and asks.has(item) and least >= 1 and most >= least and most <= ItemDB.get_def(item).stack_max,
				"%s: %s is a thing, with its words and a number that fits a stack" % [id, item])
			check_eq(ItemDB.get_def(item).durability, 0, "%s: nothing that wears" % item)
			for a: StringName in VillagerTalk.answers(item):
				check(each > Shop.pays_for(a), "%s for %s: %d, more than the merchant's %d" % [id, a, each, Shop.pays_for(a)])
				check(Shop.price_of(a) < 0 or each <= Shop.price_of(a), "%s for %s: %d, not past the merchant's price %d" % [id, a, each, Shop.price_of(a)])
				check(not cost.has(a) or each <= cost[a] + 0.001, "%s for %s: %d, not past what it costs in silver alone (%.1f)" % [id, a, each, cost.get(a, 0.0)])


func _check_hand_over() -> void:
	var r: VillagerTalk.Request = VillagerTalk.Request.new()
	r.item = &"wild_healing"
	r.count = 5
	r.reward = 20
	var p: WorldProgress = _progress()
	var inv: Inventory = Inventory.new()
	inv.add(&"wild_healing", 3, ItemDB.Grade.FINE)
	inv.add(&"wild_healing", 1)
	var before: String = inv.describe()
	check_eq(VillagerTalk.hand_over(&"farmer", r, inv, p), VillagerTalk.WHY_SHORT, "four of five: refused")
	check(inv.describe() == before and p.served.is_empty(), "nothing taken, nobody served")
	inv.add(&"wild_healing", 3)
	check_eq(VillagerTalk.hand_over(&"farmer", r, inv, p), "", "seven of any grade: done")
	check(inv.count_of(&"wild_healing", ItemDB.Grade.COMMON) == 0 and inv.count_of(&"wild_healing", ItemDB.Grade.FINE) == 2 and Shop.money_in(inv) == 20,
		"the plain ones first, the silver in: %s" % inv.describe())
	check_eq(p.served, [&"farmer"] as Array[StringName], "served for today")
	inv.add(&"wild_healing", 9)
	check_eq(VillagerTalk.hand_over(&"farmer", r, inv, p), VillagerTalk.WHY_SERVED, "once a day")
	# any stone
	var stone: VillagerTalk.Request = VillagerTalk.Request.new()
	stone.item = &"stone_a"
	stone.count = 4
	stone.reward = 8
	var bag: Inventory = Inventory.new()
	bag.add(&"stone_b", 2)
	bag.add(&"stone_mossy", 3)
	check(VillagerTalk.held(bag, &"stone_a") == 5 and VillagerTalk.hand_over(&"smith", stone, bag, p).is_empty() and VillagerTalk.held(bag, &"stone_a") == 1,
		"any stone answers a request for stone")
	# a full bag: nothing moves; the slot the things leave counts as room
	var full: Inventory = Inventory.new()
	for i: int in full.size():
		full.add(&"log", 99)
	full.remove(0, 99)
	full.add(&"wild_healing", 6)
	before = full.describe()
	p.served.clear()
	check_eq(VillagerTalk.hand_over(&"farmer", r, full, p), VillagerTalk.WHY_FULL, "no room for the silver: refused")
	check(full.describe() == before and p.served.is_empty(), "all or nothing")
	full.remove(0, 1)
	check(VillagerTalk.hand_over(&"farmer", r, full, p).is_empty() and Shop.money_in(full) == 20, "the emptied slot takes the silver")
	check(NamesKo.knows_refusal(VillagerTalk.WHY_FULL) and NamesKo.knows_refusal(VillagerTalk.WHY_SHORT), "the refusals have words")


## Who was named under the next step's line stays so while the others come out of their doors after him, till he has asked or is in again.
func _check_named() -> void:
	var p: WorldProgress = _progress(1)
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5)
	var late: StringName = VillagerTalk.late(5, p.day, p.day_tier, null)
	var ids: Array[StringName] = VillagerTalk.IDS.filter(func(id: StringName) -> bool: return id != late and v.open_request(id, p) != null)
	check(ids.size() >= 2, "setup: %s ask today" % [ids])
	var last: StringName = ids[-1]
	var out: Array[StringName] = [last]
	var outside: Callable = func(id: StringName) -> bool: return out.has(id)
	check_eq(v.calls(p, outside, false), last, "the first who is out is named")
	out.append(ids[0])
	check_eq(v.calls(p, outside, false), last, "still, with another one out")
	out.erase(last)
	check_eq(v.calls(p, outside, false), ids[0], "in again: whoever is out")
	out.append(last)
	v._told[ids[0]] = p.day
	check_eq(v.calls(p, outside, false), last, "he has asked: the next one")


## Two ask for a crystal on one day, while the elite of the day is to be found: the second does not tell the way to it over again.
func _check_same_elite() -> void:
	var p: WorldProgress = _progress(1)
	var inv: Inventory = Inventory.new()
	var wants: Callable = func(id: StringName, day: int) -> bool: return Element.CRYSTALS.has(VillagerTalk.request(id, 5, day, 1).item)
	while not (wants.call(&"smith", p.day) and wants.call(&"innkeeper", p.day)) and p.day < 400:
		p.day += 1
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5)
	v.mark = DayMark.Spot.new()
	v.mark.kind = HereticSim.KNIFE
	var heard: Array[String] = []
	for id: StringName in [&"innkeeper", &"smith"] as Array[StringName]:
		heard.append(v.talk(id, p, inv, DayClock.Phase.DAY).text)
		check_eq(v.asks(id, v.open_request(id, p)), heard[-1], "%s: the same words again" % id)
	check(heard[0].contains("층계에서") and not heard[1].contains("층계에서") and heard[1].contains("그자"), "day %d: %s" % [p.day, heard])
	check_eq(v.asks(&"innkeeper", v.open_request(&"innkeeper", p)), heard[0], "who told it first tells it as before")
	var mark: DayMark.Spot = v.mark
	v.mark = null
	check(not v.asks(&"smith", v.open_request(&"smith", p)).contains("그자"), "nobody is to be found: no word of him")
	for id: StringName in NamesKo.VILLAGER_MARKS_TOO:
		_finished(NamesKo.villager_ask(id, &"crystal_fire", 1, 18, mark, true), "%s, the second" % id)


func _check_visit() -> void:
	var p: WorldProgress = _progress()
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5)
	var inv: Inventory = Inventory.new()
	var r: VillagerTalk.Request = v.open_request(&"farmer", p)
	inv.add(r.item, r.count)
	check_eq(v.prompt(&"farmer", p, inv), "말 걸기", "before it asked: talk")
	var first: VillagerTalk.Reply = v.talk(&"farmer", p, inv, DayClock.Phase.DAY)
	check(first.gave == null and first.text == NamesKo.villager_ask(&"farmer", r.item, r.count, r.reward), "the first talk tells the request: %s" % first.text)
	check_eq(v.prompt(&"farmer", p, inv), "건네기 · %s %d/%d" % [NamesKo.wanted(r.item), r.count, r.count], "then with enough: hand over")
	inv.remove(0, 1)
	check_eq(v.prompt(&"farmer", p, inv), "말 걸기 · %s %d/%d" % [NamesKo.wanted(r.item), r.count - 1, r.count], "short of it: talk, and how many")
	var second: VillagerTalk.Reply = v.talk(&"farmer", p, inv, DayClock.Phase.DAY)
	check(second.text != first.text and second.gave == null, "a remark in between")
	check_eq(v.talk(&"farmer", p, inv, DayClock.Phase.DAY).text, first.text, "then the request again")
	inv.add(r.item, 1)
	var done: VillagerTalk.Reply = v.talk(&"farmer", p, inv, DayClock.Phase.DAY)
	check(done.gave != null and done.gave.reward == r.reward and Shop.money_in(inv) == r.reward and p.served.has(&"farmer"), "handed over: %s" % done.text)
	check(v.prompt(&"farmer", p, inv) == "말 걸기" and v.talk(&"farmer", p, inv, DayClock.Phase.DAY).gave == null, "only words for the rest of the day")
	# the next day
	check(not p.pass_time(100, 101) and p.pass_time(DayClock.cycle() - 1, 0) and p.day == 2 and p.served.is_empty(), "past the clock's end a new day")
	check(v.open_request(&"farmer", p) != null and not v.told(&"farmer", p) and v.prompt(&"farmer", p, inv) == "말 걸기", "with a new request, not told yet")
	# a tier gained during the day changes no request of that day
	var was: VillagerTalk.Request = v.open_request(&"farmer", p)
	p.raise_altar()
	var now: VillagerTalk.Request = v.open_request(&"farmer", p)
	check(was.item == now.item and was.count == now.count and p.day_tier == 0, "the altar raised at noon: the same request")
	p.pass_time(5, 0)
	check_eq(p.day_tier, 1, "from the next morning the new tier's")
	# a session: the same requests, but the bag and who is served are the host's to change
	var guest: VillagerTalk.Visit = VillagerTalk.Visit.new(5, false)
	var wants: VillagerTalk.Request = guest.open_request(&"smith", p)
	var tells: String = guest.talk(&"smith", p, inv, DayClock.Phase.DAY).text
	inv.add(wants.item, wants.count)
	var before: int = p.revision
	var asks: VillagerTalk.Reply = guest.talk(&"smith", p, inv, DayClock.Phase.DAY)
	check(not tells.is_empty() and asks.asked != null and asks.gave == null and asks.text.is_empty() and p.revision == before
		and VillagerTalk.held(inv, wants.item) >= wants.count, "in a session it is asked for, not done (%s)" % tells)
	check(guest.prompt(&"farmer", p, inv) == "말 걸기" and not v.talk(&"miller", null, inv, DayClock.Phase.NIGHT).text.is_empty(), "words all the same")


func _check_save() -> void:
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.fresh(9)
	var p: WorldProgress = rig.maps[Config.MAP_SURFACE].progress
	p.day = 12
	p.altar_tier = 2
	p.day_tier = 1
	p.serve(&"smith")
	p.serve(&"farmer")
	var bytes: PackedByteArray = rig.capture()
	var s: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok() and s.fitted.is_empty(), "the world reads: %s" % s.error):
		return
	var q: WorldProgress = s.maps[Config.MAP_SURFACE].progress
	check(q.day == 12 and q.day_tier == 1 and q.served == p.served, "the day and who was served come back")
	check(SaveWorldTest.differing(bytes, SaveWorldTest.Rig.loaded(s).capture()).is_empty(), "saved again the same")
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(bytes, order)
	var old: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(SaveWorldTest.as_old(sections, 5), WorldSave.TAGS_V5, 5))  # format-29: this build's sections in format 5's shape
	var o: WorldProgress = old.maps[Config.MAP_SURFACE].progress if old.ok() else null
	check(o != null and o.day == 1 and o.day_tier == 2 and o.served.is_empty(), "a format 5 file: the first day, its altar's tier, nobody served: %s" % old.error)
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([2]), PackedByteArray([0, 1]), PackedByteArray([1, 0, 0, 0, 0, 0, 0]),
			PackedByteArray([1, 1, 0, 0, 0, 0, 1]), PackedByteArray([1, 1, 0, 0, 0, 0, 0, 9])]:
		sections["FOLK"] = bad
		check(not WorldSave.read(SaveWorldTest.rebuild(sections, order)).ok(), "a broken section is refused: %s" % str(bad))
	var w: WorldSave.Writer = WorldSave.Writer.new()
	w.u8(1)
	w.u32(3)
	w.u8(9)
	w.u8(2)
	w.text("farmer")
	w.text("baker")
	sections["FOLK"] = w.bytes
	var fitted: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(sections, order))
	var f: WorldProgress = fitted.maps[Config.MAP_SURFACE].progress if fitted.ok() else null
	check(f != null and f.served == ([&"farmer"] as Array[StringName]) and f.day_tier == Config.ALTAR_TIER_MAX
		and fitted.fitted == PackedStringArray(["FOLK: the day's altar tier 9 cut to %d" % Config.ALTAR_TIER_MAX]),
		"a tier this game has not is fitted, with its note alone: %s" % " ".join(fitted.fitted))
	check(f != null and f.served_unknown == ([&"baker"] as Array[StringName]), "format-29: and the villager this game has not is kept, with no note")
	_check_folk_strangers(sections)


## A FOLK section of day 3 (the altar at tier 1 that morning) with `names` served on it.
static func _folk_of(names: PackedStringArray) -> PackedByteArray:
	var w: WorldSave.Writer = WorldSave.Writer.new()
	w.u8(1)
	w.u32(3)
	w.u8(1)
	w.u8(names.size())
	for id: String in names:
		w.text(id)
	return w.bytes


## format-29 (review 6): FOLK names a villager this build does not know (a later build's): the name is kept without a note, apart from the
## served this build knows, written back after them, and gone at the same dawn. Nothing that asks who was served sees it.
func _check_folk_strangers(sections: Dictionary[String, PackedByteArray]) -> void:
	var mixed: PackedByteArray = _folk_of(PackedStringArray(["baker", "farmer", "", "cook", "smith"]))
	var s: WorldSave.Saved = WorldSave.read(SaveWorldTest.with_section(sections, "FOLK", mixed))
	if not check(s.ok() and s.fitted.is_empty(), "a day with three villagers this game has not opens with nothing fitted: %s %s" % [s.error, "; ".join(s.fitted)]):
		return
	var p: WorldProgress = s.maps[Config.MAP_SURFACE].progress
	check_eq([p.served, p.served_unknown], [[&"farmer", &"smith"] as Array[StringName], [&"baker", &"", &"cook"] as Array[StringName]],
		"the ones it knows and the ones it only keeps, each in the file's order (a name of no letters is a name it does not know)")
	# Who was served, for every rule that asks: the known alone.
	var plain: WorldProgress = WorldProgress.new()
	plain.day = 3
	plain.day_tier = 1
	plain.serve(&"farmer")
	plain.serve(&"smith")
	plain.altar_tier = p.altar_tier
	plain.tales = p.tales.duplicate()
	var clock: DayClock = DayClock.new()
	check_eq(NetProtocol.encode_world(p, 7, clock, 0), NetProtocol.encode_world(plain, 7, clock, 0), "the world message is the one without them")
	check(not p.served.has(&"baker") and not p.serve(&"farmer") and p.serve(&"miller") and p.served_unknown.size() == 3,
		"asked, the baker was not served; the farmer was; the miller is now, and the kept names stay")
	# Written back: the known first, then the kept, and that file is stable.
	var again: PackedByteArray = SaveWorldTest.Rig.loaded(s).capture()
	check_eq(SaveWorldTest.sections_of(again)["FOLK"], _folk_of(PackedStringArray(["farmer", "smith", "miller", "baker", "", "cook"])),
		"written: the served it knows, then the names it keeps")
	var back: WorldSave.Saved = WorldSave.read(again)
	var first: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(again)
	var second: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(SaveWorldTest.Rig.loaded(back).capture()) if back.ok() else {} as Dictionary[String, PackedByteArray]
	for m: Dictionary[String, PackedByteArray] in [first, second] as Array[Dictionary]:
		if m.has("META"):
			m["META"] = m["META"].slice(0, 8) + m["META"].slice(16)  # but for the second it was written in, which may pass between the two
	check(back.ok() and back.fitted.is_empty() and second == first and SaveWorldTest.summary(back).contains("baker"),
		"that file reads with nothing fitted and is written again as it is (the save's guard lets it through)")
	# A format 6 file of this world never had them: a build of then left such a name out with a note.
	var old6: Dictionary[String, PackedByteArray] = SaveWorldTest.as_old(SaveWorldTest.sections_of(again), 6)
	check_eq(old6.get("FOLK"), _folk_of(PackedStringArray(["farmer", "smith", "miller"])), "as a format 6 file: the villagers of then alone")
	# The same name twice is no FOLK, whoever it is.
	for twice: PackedStringArray in [PackedStringArray(["baker", "baker"]), PackedStringArray(["baker", "farmer", "baker"]), PackedStringArray(["farmer", "farmer"]),
			PackedStringArray(["", ""])]:
		var bad: WorldSave.Saved = WorldSave.read(SaveWorldTest.with_section(sections, "FOLK", _folk_of(twice)))
		check(not bad.ok() and bad.error.contains("FOLK is not one"), "a name twice is refused (%s): %s" % [twice, bad.error])
	# The dawn takes them with the day's served.
	check(p.pass_time(DayClock.cycle() - 1, 0) and p.served.is_empty() and p.served_unknown.is_empty(), "a new day: nobody served, known or not")
	# The count is a byte: the known and then as many of the kept as it has room for.
	var crowd: SaveWorldTest.Rig = SaveWorldTest.Rig.loaded(s)
	var cp: WorldProgress = crowd.maps[Config.MAP_SURFACE].progress
	cp.served = [&"farmer", &"smith"] as Array[StringName]
	cp.served_unknown.clear()
	for i: int in WorldSave.NAMED_MAX:
		cp.served_unknown.append(StringName("guest%d" % i))
	var full: WorldSave.Saved = WorldSave.read(crowd.capture())
	var fp: WorldProgress = full.maps[Config.MAP_SURFACE].progress if full.ok() else null
	check(fp != null and full.fitted.is_empty() and fp.served == cp.served and fp.served_unknown.size() == WorldSave.NAMED_MAX - 2
		and fp.served_unknown[0] == &"guest0" and fp.served_unknown[-1] == StringName("guest%d" % (WorldSave.NAMED_MAX - 3)),
		"two known and %d kept: written as %d names, the known all, and read as that: %s" % [WorldSave.NAMED_MAX, WorldSave.NAMED_MAX, full.error])


## format-29 (docs/design/format.md): the cells of a day and of the village that the progress keeps: the favours each villager has had,
## the money bought today, the day's marks, the pilgrim road; what a dawn does to each.
func _check_life_cells() -> void:
	# A villager is its number on the wire (the served bits and the favours' list of the world message, a HAND request): the names in
	# their order, a new one at the end only.
	check_eq(VillagerTalk.IDS, [&"farmer", &"innkeeper", &"smith", &"miller"] as Array[StringName],
		"format-29: the villagers in the order of their numbers (the farmer 0, the innkeeper 1, the smith 2, the miller 3)")
	var p: WorldProgress = WorldProgress.new()
	check(p.tales.is_empty() and p.bought.is_empty() and p.marks == 0 and p.marks_yesterday == 0 and p.road == 0 and p.tale(&"farmer") == 0,
		"a new world: no favours, nothing bought, no marks, no road")
	# A favour more each time a villager is served, once a day, and no more past 255.
	check(p.serve(&"farmer") and p.tale(&"farmer") == 1 and p.tale(&"smith") == 0, "served: one favour the farmer has had, the smith none")
	check(not p.serve(&"farmer") and p.tale(&"farmer") == 1, "served already today: no favour more")
	check(p.pass_time(1, 0) and p.tale(&"farmer") == 1 and p.serve(&"farmer") and p.tale(&"farmer") == 2, "the next day: kept over the dawn, and one more")
	check(p.serve(&"smith") and p.tales == ({&"farmer": 2, &"smith": 1} as Dictionary[StringName, int]), "each villager its own, in the order they came")
	p.tales[&"farmer"] = WorldProgress.TALE_MAX - 1
	check(p.pass_time(1, 0) and p.serve(&"farmer") and p.tale(&"farmer") == 255, "the 255th favour")
	check(p.pass_time(1, 0) and p.serve(&"farmer") and p.tale(&"farmer") == 255 and p.served.has(&"farmer"), "served once more: it stays at 255")
	# The day's marks: set until dawn, no client is told; cleared wholly at dawn, what they were kept until the next.
	var revision: int = p.revision
	p.mark(WorldProgress.MARK_LED | 0x40)
	check(p.marks == 0x41 and p.marked(WorldProgress.MARK_LED) and not p.marked(WorldProgress.MARK_LAMPS)
		and not p.marked(WorldProgress.MARK_LED | WorldProgress.MARK_LAMPS) and not p.marked(0) and p.revision == revision,
		"marked: the leader's prayer and a bit without a meaning; no revision (the host's alone)")
	check(not p.marked_yesterday(WorldProgress.MARK_LED) and p.marks_yesterday == 0, "nothing of yesterday yet")
	p.bought[&"stone"] = 120
	p.bought[&"herb"] = 7
	check(p.set_road_place(0, 3), "setup: the first road repaid to its place 3")
	var tales: Dictionary[StringName, int] = p.tales.duplicate()
	var road: int = p.road
	check(not p.pass_time(100, 101) and p.marks == 0x41 and p.marks_yesterday == 0 and p.bought.size() == 2, "an hour gone by is no dawn: all as it was")
	check(p.pass_time(DayClock.cycle() - 1, 0), "past the clock's end: the dawn")
	check_eq([p.marks, p.marks_yesterday], [0, 0x41], "the day's marks are cleared, all of them, and yesterday's are what they were")
	check(p.marked_yesterday(WorldProgress.MARK_LED) and not p.marked_yesterday(WorldProgress.MARK_LAMPS) and not p.marked(WorldProgress.MARK_LED),
		"yesterday the leader's prayer was counted, today not yet")
	check(p.bought.is_empty(), "the merchant has bought nothing yet today")
	check(p.tales == tales and p.road == road and p.road_place(0) == 3, "the favours and the pilgrim road stay")
	p.mark(WorldProgress.MARK_LAMPS)
	check(p.pass_time(1, 0) and p.marks == 0 and p.marks_yesterday == WorldProgress.MARK_LAMPS and p.marked_yesterday(WorldProgress.MARK_LAMPS)
		and not p.marked_yesterday(WorldProgress.MARK_LED), "the next dawn: yesterday's are that day's, not the one before's")
	check(p.pass_time(1, 0) and p.marks_yesterday == 0, "and after a day with none, none")
	p.mark(0x1FF)
	check_eq(p.marks, 0xFF, "a mark is one of the byte's eight")
	# review 5 (N1): a mark is put beside those the day has, not in their place.
	var both: WorldProgress = WorldProgress.new()
	both.mark(WorldProgress.MARK_LED)
	both.mark(WorldProgress.MARK_LAMPS)
	check(both.marks == 3 and both.marked(WorldProgress.MARK_LED) and both.marked(WorldProgress.MARK_LAMPS) and both.marked(WorldProgress.MARK_LED | WorldProgress.MARK_LAMPS),
		"the leader's prayer counted, then the lamps lit: both marks, 3 (%d)" % both.marks)
	# review 5 (N4): the day's number stops at the last one a file and a message can name; its dawn is a dawn all the same.
	check_eq([WorldProgress.DAY_MAX, NetProtocol.WORLD_DAY_MAX], [0x7FFFFFFF, 0x7FFFFFFF], "the last day there is, the file's and the wire's the same")
	var late: WorldProgress = WorldProgress.new()
	late.day = WorldProgress.DAY_MAX - 1
	check(late.pass_time(1, 0) and late.day == WorldProgress.DAY_MAX, "the day before the last: the dawn brings the last (%d)" % late.day)
	late.raise_altar()
	late.serve(&"smith")
	late.mark(WorldProgress.MARK_LAMPS)
	late.bought[&"stone"] = 5
	var late_revision: int = late.revision
	check(late.pass_time(1, 0) and late.day == WorldProgress.DAY_MAX, "a dawn on the last day: its number stays (%d)" % late.day)
	check(late.served.is_empty() and late.day_tier == late.altar_tier and late.marks == 0 and late.marks_yesterday == WorldProgress.MARK_LAMPS
		and late.bought.is_empty() and late.revision == late_revision + 1 and late.tale(&"smith") == 1,
		"and it is a dawn all the same: nobody served yet, the day's tier the altar's, the marks yesterday's, nothing bought, the clients told")
	check(late.pass_time(1, 0) and late.pass_time(1, 0) and late.day == WorldProgress.DAY_MAX, "and so every dawn after it")
	var late_said: NetProtocol.WorldState = NetProtocol.decode_world(NetProtocol.encode_world(late, 0, DayClock.new(), 0))
	check(late_said.ok and late_said.day == WorldProgress.DAY_MAX, "the world message of that day is one a client takes")
	# The pilgrim road: four roads, four bits each; a place counted from the dungeon's entrance, 0 first, kept as 15 less it; 0 = none yet.
	var q: WorldProgress = WorldProgress.new()
	check_eq([q.road_place(0), q.road_place(1), q.road_place(2), q.road_place(3), q.road_place(4), q.road_place(-1)], [-1, -1, -1, -1, -1, -1],
		"a new world: no road repaid anywhere")
	check_eq([WorldProgress.ROADS, WorldProgress.ROAD_PLACE_MAX, WorldProgress.ROAD_NONE_AFTER], [4, 14, 15], "four roads, places 0 to 14")
	for row: Array in [[0, 0xF], [1, 0xE], [7, 0x8], [13, 0x2], [14, 0x1], [15, 0x1], [16, 0x1], [1000, 0x1]]:
		var place: int = row[0]
		var cell: int = row[1]
		for which: int in WorldProgress.ROADS:
			var one: WorldProgress = WorldProgress.new()
			var others: Array[int] = []
			check(one.set_road_place(which, place) and one.road == cell << (4 * which) and one.road_place(which) == mini(place, 14) and one.revision == 1,
				"road %d's place %d: its cell %d in its four bits, read as %d (a place past 14 counts as 14: 15 would be none)" % [which, place, cell, mini(place, 14)])
			for o: int in WorldProgress.ROADS:
				if o != which:
					others.append(one.road_place(o))
			check_eq(others, [-1, -1, -1] as Array[int], "road %d's place %d: the other three have none" % [which, place])
	check(q.set_road_place(0, 14) and q.set_road_place(1, 0) and q.set_road_place(2, 9) and q.set_road_place(3, 3) and q.road == 0xC6F1,
		"the first to its place 14, the second to the entrance, the third to its place 9, the fourth to its place 3: 0xC6F1 (%x)" % q.road)
	check_eq([q.road_place(0), q.road_place(1), q.road_place(2), q.road_place(3)], [14, 0, 9, 3], "each read back")
	var moved: int = q.revision
	check(not q.set_road_place(0, 14) and not q.set_road_place(0, 99) and q.revision == moved and q.road == 0xC6F1, "the same place again (or one past it) changes nothing")
	check(not q.set_road_place(4, 3) and not q.set_road_place(16, 3) and not q.set_road_place(-1, 3) and q.road == 0xC6F1 and q.revision == moved
		and q.road_place(4) == -1, "a fifth road is none")
	check(q.set_road_place(0, -1) and q.road == 0xC6F0 and q.road_place(0) == -1 and q.road_place(1) == 0 and q.revision == moved + 1,
		"none yet again on the first: its cell 0, the others as they were")
	check(q.set_road_place(1, -5) and q.road == 0xC600, "and on the second")
	check(q.set_road_place(3, -1) and q.road == 0x0600 and q.set_road_place(2, -1) and q.road == 0, "and on the fourth and the third")


## format-29: the world file's SOLD, TALE and LIFE (WorldSave's class comment): written, read back, written again the same; what a file
## before them gets; what refuses one.
func _check_life_save() -> void:
	check(WorldSave.TAGS.slice(0, WorldSave.TAGS_V6.size()) == WorldSave.TAGS_V6
		and WorldSave.TAGS.slice(WorldSave.TAGS_V6.size(), WorldSave.TAGS_V6.size() + 3) == PackedStringArray(["SOLD", "TALE", "LIFE"])
		and WorldSave.FORMAT_LIFE == 7, "format 7's sections: 6's, then SOLD, TALE, LIFE (the foes' after them: tests/test_save_world.gd)")
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.fresh(9)
	var plain_order: PackedStringArray = []
	var plain: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(rig.capture(), plain_order)
	check_eq([plain.get("SOLD"), plain.get("TALE"), plain.get("LIFE")], [PackedByteArray([1, 0]), PackedByteArray([1, 0]), PackedByteArray([1, 0, 0, 0])],
		"a new world's: nothing bought, no favours, no marks and no road (LIFE: 1, u8 the marks, u16 the roads)")
	var p: WorldProgress = rig.maps[Config.MAP_SURFACE].progress
	p.day = 12
	p.serve(&"smith")
	p.tales[&"farmer"] = 255
	p.tales[&"baker"] = 3  # nobody this build knows
	p.bought[&"stone"] = 300  # no lane has a name in this build
	p.bought[&"herb"] = 7
	p.mark(WorldProgress.MARK_LED | 0xC0)  # and two bits without a meaning
	check(p.set_road_place(0, 14) and p.set_road_place(1, 0) and p.set_road_place(2, 9) and p.set_road_place(3, 3), "setup: all four roads repaid")
	var bytes: PackedByteArray = rig.capture()
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(bytes, order)
	check_eq(order, WorldSave.TAGS, "the file's sections in their order")
	check_eq(sections["SOLD"], PackedByteArray([1, 2, 5, 0x73, 0x74, 0x6F, 0x6E, 0x65, 0x2C, 0x01, 4, 0x68, 0x65, 0x72, 0x62, 7, 0]),
		"SOLD: 1, two lanes, 'stone' 300, 'herb' 7")
	check_eq(sections["TALE"], PackedByteArray([1, 3, 5, 0x73, 0x6D, 0x69, 0x74, 0x68, 1, 6, 0x66, 0x61, 0x72, 0x6D, 0x65, 0x72, 255, 5, 0x62, 0x61, 0x6B, 0x65, 0x72, 3]),
		"TALE: 1, three villagers, 'smith' 1, 'farmer' 255, 'baker' 3")
	check_eq(sections["LIFE"], PackedByteArray([1, 0xC1, 0xF1, 0xC6]), "LIFE: 1, the marks 0xC1, the roads 0xC6F1 (the first two in the low byte)")
	var s: WorldSave.Saved = WorldSave.read(bytes)
	if not check(s.ok() and s.fitted.is_empty(), "the world reads with nothing fitted: %s %s" % [s.error, " ".join(s.fitted)]):
		return
	var q: WorldProgress = s.maps[Config.MAP_SURFACE].progress
	check(q != p and q.bought == ({&"stone": 300, &"herb": 7} as Dictionary[StringName, int]) and q.bought.keys() == [&"stone", &"herb"],
		"the money bought today comes back, two lanes by their names, in their order (%s)" % [q.bought])
	check(q.tales == ({&"smith": 1, &"farmer": 255, &"baker": 3} as Dictionary[StringName, int]) and q.tales.keys() == [&"smith", &"farmer", &"baker"]
		and q.tale(&"baker") == 3, "the favours come back: 255 kept, and those of a villager this build does not know (%s)" % [q.tales])
	check(q.marks == 0xC1 and q.marked(WorldProgress.MARK_LED) and q.marks_yesterday == 0, "the day's marks come back, the bits without a meaning too; yesterday's are not kept")
	check(q.road == 0xC6F1 and q.road_place(0) == 14 and q.road_place(1) == 0 and q.road_place(2) == 9 and q.road_place(3) == 3, "all four roads come back (%x)" % q.road)
	check(q.day == 12 and q.served == ([&"smith"] as Array[StringName]), "(with the day and who was served)")
	check(SaveWorldTest.differing(bytes, SaveWorldTest.Rig.loaded(s).capture()).is_empty(), "saved again the same")
	# A file from before them: no such sections, and what it had (a favour done on its day) opens with no favours counted.
	var old6: Dictionary[String, PackedByteArray] = SaveWorldTest.as_old(sections, 6)
	var keys: PackedStringArray = PackedStringArray(old6.keys())
	check(keys == WorldSave.TAGS_V6 and not old6.has("SOLD") and not old6.has("TALE") and not old6.has("LIFE") and old6["FOLK"] == sections["FOLK"],
		"as a format 6 file it has format 6's sections and no more (%s)" % [keys])
	check(PackedStringArray(SaveWorldTest.as_old(sections, 5).keys()) == WorldSave.TAGS_V5 and PackedStringArray(SaveWorldTest.as_old(sections, 7).keys()) == WorldSave.TAGS,
		"as a format 5 file format 5's, as a format 7 file all of them")
	var old: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(old6, WorldSave.TAGS_V6, 6))
	var o: WorldProgress = old.maps[Config.MAP_SURFACE].progress if old.ok() else null
	check(o != null and old.fitted.is_empty() and o.day == 12 and o.served == ([&"smith"] as Array[StringName]),
		"a format 6 world with the smith served on its day 12 opens: %s" % old.error)
	check(o != null and o.tales.is_empty() and o.tale(&"smith") == 0 and o.bought.is_empty() and o.marks == 0 and o.road == 0,
		"with no favours counted (that one was before the count), nothing bought, no marks, no road")
	if o != null:
		var again: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(SaveWorldTest.Rig.loaded(old).capture())
		check_eq([again.get("SOLD"), again.get("TALE"), again.get("LIFE")], [PackedByteArray([1, 0]), PackedByteArray([1, 0]), PackedByteArray([1, 0, 0, 0])],
			"and is written again as format 7 with the three sections of nothing")
	var kept: WorldSave.Saved = WorldSave.load_from(SaveWorldTest.FIXTURES.path_join("r114_world.evw"))
	var k: WorldProgress = kept.maps[Config.MAP_SURFACE].progress if kept.ok() else null
	check(k != null and k.served == ([&"miller", &"farmer"] as Array[StringName]) and k.tales.is_empty() and k.bought.is_empty() and k.marks == 0 and k.road == 0,
		"the kept format 6 world (r114: the miller and the farmer served on its day 3) opens with no favours counted: %s" % kept.error)
	check(not WorldSave.read(SaveWorldTest.rebuild(sections, WorldSave.TAGS, 6)).ok() and not WorldSave.read(SaveWorldTest.rebuild(sections, WorldSave.TAGS_V6, 7)).ok(),
		"a format 6 file with the three sections and a format 7 file without them are refused")
	# What refuses a section: a first byte other than 1, a name twice, no name, a name that is no text, cut short, bytes after it.
	var a: int = 0x61
	var broken: Dictionary[String, Array] = {
		"SOLD": [PackedByteArray(), PackedByteArray([1]), PackedByteArray([0, 0]), PackedByteArray([2, 0]), PackedByteArray([1, 1]), PackedByteArray([1, 1, 1, a]),
			PackedByteArray([1, 1, 1, a, 5]), PackedByteArray([1, 0, 0]), PackedByteArray([1, 1, 1, a, 5, 0, 0]), PackedByteArray([1, 2, 1, a, 1, 0, 1, a, 2, 0]),
			PackedByteArray([1, 1, 0, 1, 0]), PackedByteArray([1, 1, 1, 7, 1, 0]), PackedByteArray([1, 2, 1, a, 1, 0])],
		"TALE": [PackedByteArray(), PackedByteArray([1]), PackedByteArray([0, 0]), PackedByteArray([2, 0]), PackedByteArray([1, 1]), PackedByteArray([1, 1, 1, a]),
			PackedByteArray([1, 0, 0]), PackedByteArray([1, 1, 1, a, 5, 0]), PackedByteArray([1, 2, 1, a, 1, 1, a, 2]), PackedByteArray([1, 1, 0, 1]),
			PackedByteArray([1, 1, 1, 7, 1]), PackedByteArray([1, 2, 1, a, 1])],
		"LIFE": [PackedByteArray(), PackedByteArray([1]), PackedByteArray([1, 0]), PackedByteArray([1, 0, 0]), PackedByteArray([1, 0xC1, 0xF1]),
			PackedByteArray([0, 0, 0, 0]), PackedByteArray([2, 0, 0, 0]), PackedByteArray([0, 0xC1, 0xF1, 0xC6]), PackedByteArray([1, 0, 0, 0, 0])]}
	for tag: String in broken:
		for bad: PackedByteArray in broken[tag]:
			var spoiled: Dictionary[String, PackedByteArray] = sections.duplicate()
			spoiled[tag] = bad
			var got: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(spoiled, order))
			check(not got.ok() and got.error == "%s is not one" % tag, "a broken %s is refused: %s (%s)" % [tag, str(bad), got.error])
	# What does not: a number of 0 beside a name, every bit of the marks and of the roads. Each is read as it is and written back the same.
	var odd: Dictionary[String, PackedByteArray] = sections.duplicate()
	odd["SOLD"] = PackedByteArray([1, 2, 1, a, 0, 0, 1, 0x62, 0xFF, 0xFF])
	odd["TALE"] = PackedByteArray([1, 2, 1, a, 0, 1, 0x62, 9])
	odd["LIFE"] = PackedByteArray([1, 0xFF, 0xFF, 0xFF])
	var odd_bytes: PackedByteArray = SaveWorldTest.rebuild(odd, order)
	var read: WorldSave.Saved = WorldSave.read(odd_bytes)
	var w: WorldProgress = read.maps[Config.MAP_SURFACE].progress if read.ok() else null
	check(w != null and read.fitted.is_empty() and w.bought == ({&"a": 0, &"b": 65535} as Dictionary[StringName, int])
		and w.tales == ({&"a": 0, &"b": 9} as Dictionary[StringName, int]) and w.marks == 0xFF and w.road == 0xFFFF and w.road_place(0) == 0 and w.road_place(1) == 0
		and w.road_place(2) == 0 and w.road_place(3) == 0,
		"0 and 65535 of money, 0 favours, every mark, all four roads at the entrance: read as they are, nothing fitted: %s" % read.error)
	if w != null:
		var back: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(SaveWorldTest.Rig.loaded(read).capture())
		check_eq([back.get("SOLD"), back.get("TALE"), back.get("LIFE")], [odd["SOLD"], odd["TALE"], odd["LIFE"]], "and written back as they are")
	# review 5 (M1): a LIFE with one of its two cells only (the marks and no road; a road and no marks, in its low byte, in its high one):
	# each is read as it is, into a progress, and written back the same.
	for row: Array in [[PackedByteArray([1, 0x02, 0, 0]), 0x02, 0, "the lamps' mark and no road"], [PackedByteArray([1, 0x80, 0, 0]), 0x80, 0, "a mark without a meaning and no road"],
			[PackedByteArray([1, 0, 0x30, 0]), 0, 0x0030, "the second road and no mark"], [PackedByteArray([1, 0, 0, 0x40]), 0, 0x4000, "the fourth road and no mark"]]:
		var life: PackedByteArray = row[0]
		var life_marks: int = row[1]
		var life_road: int = row[2]
		var what: String = row[3]
		var half: Dictionary[String, PackedByteArray] = plain.duplicate()
		half["LIFE"] = life
		var half_read: WorldSave.Saved = WorldSave.read(SaveWorldTest.rebuild(half, plain_order))
		var hp: WorldProgress = half_read.maps[Config.MAP_SURFACE].progress if half_read.ok() else null
		check(hp != null and half_read.fitted.is_empty() and hp.marks == life_marks and hp.road == life_road,
			"a LIFE of %s reads as that (%s: marks %d, road %d)" % [what, half_read.error, hp.marks if hp != null else -1, hp.road if hp != null else -1])
		if hp != null:
			check_eq(SaveWorldTest.sections_of(SaveWorldTest.Rig.loaded(half_read).capture()).get("LIFE"), life, "a LIFE of %s is written back as it is" % what)
	# review 5 (N4): a world on its last day, after a dawn there, is a file this build reads (a day past it would be refused: FOLK).
	var last: SaveWorldTest.Rig = SaveWorldTest.Rig.fresh(9)
	var lp: WorldProgress = last.maps[Config.MAP_SURFACE].progress
	lp.day = WorldProgress.DAY_MAX
	check(lp.pass_time(1, 0), "setup: a dawn on the last day")
	var last_read: WorldSave.Saved = WorldSave.read(last.capture())
	check(last_read.ok() and last_read.fitted.is_empty() and last_read.maps[Config.MAP_SURFACE].progress.day == WorldProgress.DAY_MAX,
		"the world on its last day, a dawn later, saves and reads: %s" % last_read.error)
	lp.day = WorldProgress.DAY_MAX + 1
	check(not WorldSave.read(last.capture()).ok() and WorldSave.read(last.capture()).error == "FOLK is not one", "(a day past the last would be a file refused)")
	# A world without progress writes the three sections of nothing and stays without when it is read.
	var bare: SaveWorldTest.Rig = SaveWorldTest.Rig.fresh(9)
	bare.maps[Config.MAP_SURFACE].progress = null
	var bare_file: PackedByteArray = bare.capture()
	var bare_sections: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(bare_file)
	var bare_read: WorldSave.Saved = WorldSave.read(bare_file)
	check_eq([bare_sections.get("SOLD"), bare_sections.get("TALE"), bare_sections.get("LIFE")], [PackedByteArray([1, 0]), PackedByteArray([1, 0]), PackedByteArray([1, 0, 0, 0])],
		"a world without progress: the three sections of nothing")
	check(bare_read.ok() and bare_read.maps[Config.MAP_SURFACE].progress == null, "and it reads, still without one: %s" % bare_read.error)


# --- main.tscn --------------------------------------------------------------------------------------------------------------------------

## Stands the player of `main` `off` px from villager `id` looking to `sector`, and steps the villagers there.
## In a session: F beside one who told what it wants asks the host for the hand-over; it thanks him once the host has it, and not when another was first.
func _check_handed(main: Main, progress: WorldProgress) -> void:
	var inv: Inventory = main.player.inventory
	main._note_served()
	var r: VillagerTalk.Request = main.visit.open_request(&"farmer", progress)
	while not main.visit.told(&"farmer", progress):
		_tap(main)
	inv.add(r.item, r.count)
	_tap(main)
	_tap(main)
	var ops: Array[NetProtocol.InputFrame] = main.net.local_ops
	check(ops.size() == 1 and ops[0].op == NetProtocol.Op.HAND and not ops[0].thing and VillagerTalk.IDS[ops[0].slot] == &"farmer" and ops[0].count == progress.day
		and progress.served.is_empty() and VillagerTalk.held(inv, r.item) >= r.count, "F twice: one request to the host, and nothing done here (%d)" % ops.size())
	main._await_hand()
	check(main._asked != null, "no answer yet")
	check_eq(VillagerTalk.hand_over(&"farmer", r, inv, progress), "", "the host takes it")
	main.hud._note_texts.clear()
	main._await_hand()
	main._note_served()
	var notes: String = "\n".join(main.hud._note_texts)
	check(main._asked == null and notes.contains(NamesKo.VILLAGER_PAID.format({"money": r.reward})) and not notes.contains("다른 이"), "thanked, once: %s" % notes)
	# another is first
	var id: StringName = &"innkeeper"
	r = main.visit.open_request(id, progress)
	main.visit._told[id] = progress.day
	inv.add(r.item, r.count)
	main.talk_to(id)
	check(main._asked != null and main._asked.id == id, "asked for the innkeeper's")
	progress.serve(id)
	main.hud._note_texts.clear()
	for i: int in Main.SILVER_LATE_TICKS + 2:
		main._await_hand()
		main._note_served()
	notes = "\n".join(main.hud._note_texts)
	check(main._asked == null and notes == NamesKo.ERRAND_BY_OTHER.format({"who": NamesKo.villager(id)}), "another was first, told of once: %s" % notes)
	progress.serve(&"smith")
	main.hud._note_texts.clear()
	main._note_served()
	check(main.hud._note_texts.is_empty(), "one who had not told him anything: no word of it")
	# the night ends while the answer is on its way
	progress.served.clear()
	var day: int = progress.day
	r = main.visit.open_request(&"farmer", progress)
	main.visit._told[&"farmer"] = day
	inv.add(r.item, r.count)
	main.talk_to(&"farmer")
	VillagerTalk.hand_over(&"farmer", r, inv, progress)
	progress.begin_day(day + 1)
	main._served_seen.clear()
	main._await_hand()
	check(main._asked == null and main.hud._note_texts.has(NamesKo.VILLAGER_PAID.format({"money": r.reward})) and not main._served_seen.has(&"farmer"),
		"paid for on the evening before: thanked in the morning (%s)" % [main.hud._note_texts])
	progress.day = day
	progress.served.clear()
	# another brings it while he still says what he wants
	r = main.visit.open_request(&"farmer", progress)
	var farmer: VillagerView = _view(main, &"farmer")
	for text: String in [NamesKo.villager_ask(&"farmer", r.item, r.count, r.reward), "..."] as Array[String]:
		farmer.say(text)
		progress.serve(&"farmer")
		main._served_seen.clear()
		main._note_served()
		check_eq(farmer.bubble.talking(), text == "...", "served by another: he asks no more, anything else he says to its end")
		progress.served.clear()
	main.net.local_ops.clear()


func _stand_by(main: Main, id: StringName, off: Vector2, sector: int) -> void:
	for v: VillagerView in main.folk.views:
		if v.id == id:
			main.player.teleport(v.position + off)
	main.player.aim_sector = sector
	main.step_folk()


## F pressed and let go, as the key does it (offline: the prayer's tap reads the player's held key).
func _tap(main: Main) -> void:
	main._f_press()
	main.player.interact_held = false
	main._track_f_tap()


func _view(main: Main, id: StringName) -> VillagerView:
	for v: VillagerView in main.folk.views:
		if v.id == id:
			return v
	return null


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)  # every tick below is this test's
	var p: Player = main.player
	p.local_input = false
	var data: WorldData = main.world.data
	check(Village.kind_of(data) == Village.Kind.OAK and main.folk != null and main.folk.views.size() == 4, "a new world: its people are there")
	check(main.dummies.is_empty(), "R92: nobody else stands at the start")
	# its first morning: he waits by the altar; a world of an older file, whose days begin with its altar raised, has no such morning
	main.step_folk()
	var home: Vector2 = Villagers.feet(Villagers._cell(main.folk._entries[0]["door"]))
	check(main.folk._first and main.folk.plans[0].at(0).outdoors and main.folk.plans[0].at(0).pos != home, "a new world's first morning: the farmer is out before his player")
	main.world_progress().day_tier = 2
	main.step_folk()
	check(not main.folk._first and not main.folk.plans[0].at(0).outdoors, "day 1 of a world raised long ago (a file from before the days were counted): at home, as ever")
	main.world_progress().day_tier = 0
	p.teleport(main.world.spawn_point(0))
	for i: int in VillagerHello.FIRST_TICKS + 2:
		main.step_folk()
	check(_view(main, &"farmer").bubble.talking() and main.hello.waits == Config.VILLAGER_WELCOME_LAST, "he says hello by himself and goes on waiting for a word")
	main.talk_to(&"farmer")
	main._folk_data = null  # as back from the dungeon: the people are put up anew
	main.step_folk()
	check(main.folk._first and main.folk._waits == main.day_clock.ticks + Config.VILLAGER_WELCOME_TICKS, "spoken to, he does not wait till the latest hour, whatever he does meanwhile")
	main.world_progress().day = 2
	main.step_folk()
	check(not main.folk._first and not main.folk.plans[0].at(0).outdoors, "the second morning: at home")
	main.visit = VillagerTalk.Visit.new(data.world_seed, true, data)
	main.day_clock.set_ticks(9000)
	main.step_folk()
	check(_view(main, &"farmer").visible and not _view(main, &"smith").visible, "tier 0: the farmer alone")
	CliOptions.current().weather = Weather.Kind.RAIN
	main._feast_wait = 0
	main.step_folk()
	check(main.folk.plans[0].at(9000).pos == Villagers.feet(Villagers._cell(main.folk._entries[0]["door"])) and main.folk.plans[0].at(9000).outdoors, "in the rain he is at his door, in sight")
	CliOptions.current().weather = -1
	# the world's own rain
	var was_day: int = main.world_progress().day
	var wet: Vector2i = Vector2i.ZERO
	while wet == Vector2i.ZERO and main.world_progress().day < 200:
		main.world_progress().day += 1
		for rain: Vector2i in Weather.rains(data.world_seed, main.world_progress().day):
			wet = rain if rain.x > 6000 and rain.y < 30000 and rain.y - rain.x > 2000 else wet
	main._feast_wait = 0
	main.step_folk()
	check(wet != Vector2i.ZERO and main.folk.plans[0].at(wet.y - 1).pos == Villagers.feet(Villagers._cell(main.folk._entries[0]["door"])), "a day it rains by itself: at his door then")
	main.world_progress().day = was_day
	while not Weather.rains(data.world_seed, main.world_progress().day).is_empty():
		main.world_progress().day += 1
	main._feast_wait = 0
	main.step_folk()
	check(main.folk.plans[0].at(9000).pos == Villagers.plan(main.folk._entries[0], main.folk._home.position).at(9000).pos, "and about his day under a clear sky")
	main.day_clock.set_ticks(8000)
	main.step_folk()  # a jump of the clock: nobody is halfway faded over
	main.day_clock.set_ticks(9000)
	main.step_folk()
	var east: int = Aim.Sector.EAST
	var west: int = Aim.Sector.WEST
	_stand_by(main, &"farmer", Vector2(-20, 0), east)
	var c: Vector2i = Aim.target_cell(p.sim_position, east)
	check_eq(FKey.press(p, c, main.folk), FKey.Does.VILLAGER, "beside him, looking his way: F speaks")
	check_eq(FKey.press(p, c), FKey.Does.NOTHING, "no people on this machine: nothing there")
	check_eq(main.prompt_for(p)[1], NamesKo.TALK, "the HUD says so")
	p.aim_sector = Aim.Sector.NORTH_EAST
	check_eq(FKey.villager(p, c, main.folk), &"farmer", "roughly toward him is enough")
	p.aim_sector = west
	check(FKey.villager(p, Aim.target_cell(p.sim_position, west), main.folk).is_empty() and (main.prompt_for(p).is_empty() or main.prompt_for(p)[1] != NamesKo.TALK),
		"his back to him: not")
	p.aim_sector = east
	check(FKey.villager(p, data.altar_rect.position, main.folk).is_empty(), "aimed at the altar: that F is the altar's")
	p.prayer_role = Prayer.Role.MEDITATING
	check_eq(FKey.press(p, c, main.folk), FKey.Does.NOTHING, "meditating: F ends that first")
	p.prayer_role = Prayer.Role.NONE
	# loot on the tile looked at comes first
	var under: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_BAG)
	check_eq(FKey.press(p, c, main.folk), FKey.Does.PICK_UP, "something to pick up on that tile: that first")
	data.set_value(WorldData.Layer.PLACEABLE, c, under)
	# the day's request: told, then handed over
	var progress: WorldProgress = main.world_progress()
	var r: VillagerTalk.Request = main.visit.open_request(&"farmer", progress)
	for i: int in p.inventory.size():
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null:
			p.inventory.remove(i, s.count)
	p.inventory.add(r.item, r.count)
	_tap(main)
	var said: VillagerView = _view(main, &"farmer")
	check(said.bubble.visible and VillagerTalk.held(p.inventory, r.item) == r.count and main._f_consumed, "the first F tells the request, nothing taken, no prayer tap")
	check_eq(main.prompt_for(p)[1], NamesKo.HAND_OVER.format({"item": NamesKo.wanted(r.item), "have": r.count, "need": r.count}), "the HUD: hand over")
	_tap(main)
	check(VillagerTalk.held(p.inventory, r.item) == 0 and Shop.money_in(p.inventory) == r.reward and progress.served == ([&"farmer"] as Array[StringName]),
		"the next hands it over for %d silver" % r.reward)
	check(main.hud._note_texts.has(NamesKo.paid(r.reward, [[&"seed_healing", 3], [Farming.SICKLE, 1]])), "and one note says what it paid, with the farmer's seeds (%s)" % main.hud._note_texts)
	check_eq(main.prompt_for(p)[1], NamesKo.TALK, "served: only talk")
	# a downed ally beside him: F is the revive's
	var ally: Player = main.add_ally("cleric", true)
	ally.teleport(p.sim_position + Vector2(-6, 0))
	check(main.revive_wins(p, FKey.Does.VILLAGER) and main.prompt_for(p)[1] == "소생", "beside a downed player F revives")
	check(main.revive_wins(p, FKey.Does.BEAST), "beside a beast too")
	main.allies.erase(ally)
	ally.get_parent().remove_child(ally)
	ally.free()
	# a creature taken: F on him speaks of it, from the next day on
	var word: String = NamesKo.villager_line(NamesKo.VILLAGER_NOTICES[&"farmer"][1][0])
	data.collection.register(VillageBeasts.ENTRIES[&"silver_stag"])
	main._feast_wait = 0
	main.step_folk()
	progress.day = 2
	main._feast_wait = 0
	main.step_folk()
	_tap(main)
	check_eq(said.bubble.lines, SpeechBubble.lines_of(word), "the day after F has him speak of the stag, though nobody was asked on the day itself")
	progress.day = 1
	data.collection = Collection.new()
	# a door set up out there: gone round to by the ticks, not by F
	var out_there: Vector2i = Vector2i((SafeZone.for_world(data).center + Vector2(0.0, SafeZone.for_world(data).radius)) / Config.TILE) + Vector2i(0, 4)
	var walls: Array[int] = []
	for i: int in 5:
		walls.append(data.get_value(WorldData.Layer.WALL, out_there + Vector2i(i, 0)))
		data.set_value(WorldData.Layer.WALL, out_there + Vector2i(i, 0), Walls.pack(Walls.KIND_DOOR, 0))
	_tap(main)
	check(not main.visit._eyes.knows(data), "F does not go round")
	main._feast_wait = 0
	for i: int in 5:
		check(not main.visit._eyes.knows(data), "not all at once")
		main.step_folk()
	check(main.visit._eyes.knows(data), "five doors, five ticks: they have been round")
	check(main.sky_day() >= 0 and main.visit.today == main.sky_day(), "the day they go by is the sky's: %d, %d" % [main.visit.today, main.sky_day()])
	for i: int in 5:
		data.set_value(WorldData.Layer.WALL, out_there + Vector2i(i, 0), walls[i])
	# a day goes by only as the clock runs over its end
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	check(progress.day == 1, "a set clock is no day gone by")
	main._show_daylight()  # the dawn was seen
	for wild: Vector2i in WorldItems.gatherable_cells(data):
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, wild, 0))
	main.step_day()
	check(progress.day == 2 and progress.served.is_empty(), "the next morning a new day: asked again")
	# WildGrowth: and what was picked grows again, a part of it, and the morning's note says so
	var ring: int = WildGrowth.RING.size() if main.hud._kept_back.any(func(kept: Array) -> bool: return main.hud._words_of(kept).contains("둥글게")) else 0
	check_eq(ring > 0, Weather.kind_of(data.world_seed, 2, 0) == Weather.Kind.FOG, "a morning in fog: a ring of mushrooms, and a note of it")
	check_between(WorldItems.gatherable_cells(data).size() - ring, 15, 25, "the morning's herbs, mushrooms and stones")
	check("\n".join(main.hud._note_texts).contains(NamesKo.DAWN + " · "), "told of: %s" % [main.hud._note_texts])
	# the houses' people come with the houses
	progress.altar_tier = 2
	main.raise_village(true)
	main.day_clock.set_ticks(9000)
	main.step_folk()
	check(main.folk.views.all(func(v: VillagerView) -> bool: return v.visible), "tier 2: all four")
	# the altar carried off its plaza: the evening is spent at home, and the talk knows it
	main.day_clock.set_ticks(Config.DAY_TICKS + 60)
	main.step_folk()
	check(_view(main, &"farmer").visible and main.visit.data == data, "at night he stands by the altar")
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(data):
		main.world.apply_edit(e)
	for i: int in 40:
		main.step_folk()
	check(main.folk.views.all(func(v: VillagerView) -> bool: return not v.visible), "carried off: nobody gathers in the dark")
	for e: EditLog.WorldEdit in AltarMove.place_edits(Village.altar_home(data)):
		main.world.apply_edit(e)
	main.day_clock.set_ticks(9000)
	main.step_folk()
	p.teleport(main.world.spawn_point(0))
	# a session (role set by hand: no peers needed for what is queued)
	main.net.role = NetSession.Role.HOST
	main._folk_data = null
	main.step_folk()
	check(main.folk.views.size() == 4 and not main.visit.alone, "a session: the same people")
	main.visit = null
	main._folk_data = null
	main.step_folk()
	check(main.visit != null and not main.visit.alone, "as for one who meets them in the session first")
	_stand_by(main, &"farmer", Vector2(-20, 0), east)
	check_eq(main.prompt_for(p)[1], NamesKo.TALK, "the HUD: talk")
	main.net.local_ops.clear()
	_tap(main)
	check(main.net.local_ops.is_empty() and _view(main, &"farmer").bubble.visible and main._f_consumed, "F there: it speaks, no request to the host, no prayer tap")
	_check_handed(main, progress)
	p.aim_sector = west
	_tap(main)
	check(main.net.local_ops.size() == 1 and main.net.local_ops[0].op == NetProtocol.Op.PICKUP, "looking away the same F is a pick up request")
	main.net.local_ops.clear()
	# a client before the host's hour: nobody is moved by its own clock
	main.net.role = NetSession.Role.CLIENT
	var stood: Vector2 = _view(main, &"farmer").position
	main.day_clock.set_ticks(20000)
	main.step_folk()
	check_eq(_view(main, &"farmer").position, stood, "a client waits for the host's hour")
	main.net.role = NetSession.Role.OFFLINE
	for pair: Array in [[p.died, main._on_died], [p.respawn_due, main._on_respawn_due], [p.hurt, main._on_hurt]]:
		var sig: Signal = pair[0]
		var to: Callable = pair[1]
		sig.disconnect(to.bind(p))  # a client's are not connected; _go_offline_combat connects them
	# He was down as the host went (what he had on is not known from a mirror's copies): dying of it wears it.
	var bag: Array[ItemStack] = p.inventory.slots.duplicate()
	p.inventory.slots[0] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	p.inventory.select(0)
	p.down_gear = []
	p.vitals.life = Vitals.Life.DOWN
	main._go_offline_combat()  # the host went and he plays on alone
	check_eq(p.down_gear, [p.inventory.stack_at(0)] as Array[ItemStack], "down as the host went: the sword in hand is what a death wears")
	p.vitals.life = Vitals.Life.ALIVE
	p.inventory.slots.assign(bag)
	check(main.visit.alone and main._asked == null, "alone again: what is handed over is taken here")
	# The same surface received anew (a guest comes up from a dungeon): what was told stays told, the talk goes on.
	var talk: VillagerTalk.Visit = main.visit
	main._plots_told = [&"inn"] as Array[StringName]
	main._plots_day = main.world_progress().day
	main.world.load_data(WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(main.world.data)))
	main.step_folk()
	check(main.visit == talk and main.visit.data == main.world.data and main._plots_told.has(&"inn") and main.folk != null,
		"the same world again: nothing is told twice")
	# another world without them
	main.world.load_data(SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.FRONT))
	main.step_folk()
	check(main.folk == null and main.world.entities.get_children().all(func(n: Node) -> bool: return not n is VillagerView or n.is_queued_for_deletion()),
		"the front village has none")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
