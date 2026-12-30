extends "res://tests/base_test.gd"
## The ash owl of the village, stroked at dusk or by night, sits at the light's edge looking to where the night's star comes down (world/owl_watch.gd,
## VillageBeasts._watch): where it sits, how long it stays, and when it does not.

const DUSK: int = VillageBeasts.WATCH_FROM + 300

var _t: int = 0
var _day: int = 0
var _parent: Node2D


func run() -> Array[String]:
	_check_seats()
	for kind: Village.Kind in [Village.Kind.OAK, Village.Kind.RIVER] as Array[Village.Kind]:
		for tier: int in [0, 1, Config.ALTAR_TIER_MAX]:
			_check_night(_world(1 + tier, kind, tier), "village %d tier %d" % [kind, tier])
	_check_others()
	_check_many()
	await _check_main()
	return failures


func _world(world_seed: int, village: Village.Kind = Village.Kind.OAK, tier: int = 0) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, tier):
		d.set_value(e.layer, e.cell, e.value)
	d.collection = Collection.new()
	d.collection.note_capture(&"ash_owl")
	return d


## The owl of `d` at `from` on day `day`, shown, before anyone strokes it.
func _all(d: WorldData, day: int, from: int) -> VillageBeasts:
	var all: VillageBeasts = VillageBeasts.new()
	_parent = add_node(Node2D.new()) as Node2D
	all.sky.star = FallingStar.new()
	all.sky.shower = StarShower.new()
	_day = day
	_t = from
	_step(all, d, Vector2.INF, 25)
	return all


## As Main has it: the stars first, what they leave, then the creatures.
func _step(all: VillageBeasts, d: WorldData, feet: Vector2, n: int = 1, alone: bool = true) -> void:
	for i: int in n:
		var many: bool = StarShower.night_of(d.world_seed) == _day
		all.sky.star.follow(d, -1 if many else _day, _t)
		all.sky.shower.follow(d, _day, _t)
		for e: EditLog.WorldEdit in all.sky.star.landing(d, _t) + all.sky.shower.landing(d, _t):
			EditLog.apply_to_data(d, e)
		all.lead_day = _day if alone else -1
		all.step(_parent, d, _day, _t, feet)
		_t += 1


## A clear night on which a star falls, not the one of many.
func _star_night(d: WorldData, from: int = 1) -> int:
	for day: int in range(from, from + 60):
		if FallingStar.tick_of(d.world_seed, day) >= 0 and StarShower.night_of(d.world_seed) != day and FallingStar.spot(d, day).x >= 0:
			return day
	return -1


## Towards all sides of both villages at each of the altar's steps: in the light, on free ground, near its edge, nothing before it that hides it.
func _check_seats() -> void:
	for n: int in 18:
		var kind: Village.Kind = Village.Kind.OAK if n % 2 == 0 else Village.Kind.RIVER
		var tier: int = n / 2 % 3
		var d: WorldData = _world(3 + n / 6, kind, tier)
		var zone: SafeZone = SafeZone.for_world(d)
		var all: VillageBeasts = _all(d, 1, 100)
		var owl: VillageBeasts.Beast = all.beasts[0]
		var bad: int = 0
		var hidden: int = 0
		var wide: float = 0.0
		for i: int in 24:
			var at: Vector2 = zone.center + Vector2.from_angle(i * TAU / 24.0) * (zone.radius + 12.0 * Config.TILE)
			var way: PackedVector2Array = all._way_towards(owl, d, zone, owl.sim.pos, at, false)
			if way.is_empty():
				bad += 1
				continue
			var c: Vector2i = Aim.feet_cell(way[way.size() - 1])
			bad += 0 if VillageBeasts.is_free(d, zone, c) and zone.is_in_safe_zone(Villagers.feet(c)) else 1
			hidden += 1 if VillageBeasts.is_hidden(d, c) else 0
			wide = maxf(wide, absf((Villagers.feet(c) - zone.center).angle_to(at - zone.center)))
		var here: String = "seed %d village %d tier %d" % [3 + n / 6, kind, tier]
		check(bad == 0, "%s: it has a seat towards every side, in the light, on free ground, behind no house (%d)" % [here, bad])
		check(hidden == 0, "%s: no tree or wall before it (%d of 24)" % [here, hidden])
		check(wide < PI / 3.0, "%s: on the side it looks to (%.0f degrees off at the most)" % [here, rad_to_deg(wide)])
		all.clear()


func _check_night(d: WorldData, here: String) -> void:
	var day: int = _star_night(d)
	var lands: int = FallingStar.tick_of(d.world_seed, day)
	var zone: SafeZone = SafeZone.for_world(d)
	var all: VillageBeasts = _all(d, day, DUSK)
	var owl: VillageBeasts.Beast = all.beasts[0]
	var home: Vector2 = Villagers.feet(owl.seat)
	var feet: Vector2 = owl.sim.pos + Vector2(14, 0)
	var spot: Vector2 = Villagers.feet(FallingStar.spot(d, day))
	all.stroke(owl)
	_step(all, d, feet, VillageBeasts.STROKE_TICKS)
	check(owl.sim.pos.distance_to(feet) < 15.0 and owl.sees == spot, "%s: first it minds him, and knows where" % here)
	var bad: int = 0
	var flown: int = 0
	while owl.greets_at != owl.run[owl.run.size() - 1] and flown < 3000:
		var was: Vector2 = owl.sim.pos
		_step(all, d, feet)
		flown += 1
		if owl.sim.pos.distance_to(was) > VillageBeasts.RUN_SPEED / Config.NET_TICK_RATE + 0.01 or not zone.is_in_safe_zone(owl.sim.pos) or owl.shown < 1.0 \
				or not VillageBeasts._open(d, Vector2i((owl.sim.pos / Config.TILE).floor())):
			bad += 1
	check(bad == 0 and flown < 900, "%s: it flies there, no jump, in the light, on open ground (%d wrong of %d)" % [here, bad, flown])
	check(lands - _t >= 40 * Config.NET_TICK_RATE, "%s: long before the star comes down (%d s)" % [here, (lands - _t) / Config.NET_TICK_RATE])
	_step(all, d, feet)
	var seat: Vector2 = owl.sim.pos
	check(all.near(seat + Vector2(10, 0)) == owl, "%s: F strokes it there" % here)
	# whatever he does: he goes far off, fights, is below for a while
	var strays: int = 0
	while _t < lands - FallingStar.FALL_TICKS - 10:
		if _t % 700 == 0:
			all.let_go()
		if _t % 1100 == 0:
			all.rest()
			_t += 60
		_step(all, d, Vector2.INF if _t % 2000 < 1000 else feet + Vector2(400, 0))
		strays += 0 if owl.sim.pos == seat and not owl.sim.walking and owl.shown == 1.0 and owl.sim.facing == RigData.facing_toward(seat, spot) else 1
	check_eq(strays, 0, "%s: it sits there looking that way all the while" % here)
	check(all.sky.star.at.x < 0, "%s: the star has not chosen its tile for that" % here)
	check_eq(all.sky.searches, 1, "%s: the map was searched once" % here)
	all.stroke(owl)
	_step(all, d, seat + Vector2(10, 0), 1)
	check(owl.follows == 0 and not owl.looks_round, "%s: stroked again it stays" % here)
	_step(all, d, feet, lands - _t + 200)
	var lies: Vector2i = all.sky.star.lies(d, _t)
	if not check(lies.x >= 0, "%s: the star came down" % here):
		return
	check(Villagers.feet(lies) == owl.sees and owl.sim.pos == seat, "%s: it looks at what lies there (%s, %s)" % [here, owl.sees, lies])
	_step(all, d, feet, 1500)
	check(owl.sim.pos == seat, "%s: still" % here)
	d.drops.clear()
	_step(all, d, feet, VillageBeasts.SIGHT_TICKS + 1)
	check(not owl.sees.is_finite() and owl.homeward, "%s: that is taken: it goes home" % here)
	_step(all, d, feet, 1500)
	check(owl.run.is_empty() and owl.sim.pos.distance_to(home) < 6.0 * Config.TILE and owl.shown == 1.0, "%s: and is there" % here)
	all.clear()


func _check_others() -> void:
	var d: WorldData = _world(1)
	var day: int = _star_night(d)
	# not by day, not where nobody hears who was stroked
	for from: int in [100, DUSK]:
		var other: VillageBeasts = _all(d, day, from)
		other.lead_day = -1
		other.stroke(other.beasts[0])
		_step(other, d, other.beasts[0].sim.pos + Vector2(14, 0), 160, from == 100)
		check(other.beasts[0].asked < 0 and other.beasts[0].run.is_empty() and not other.beasts[0].looks_round, "at %d it does not watch" % from)
		other.clear()
	# what was left there till the morning: a new day, and it goes home awake
	var all: VillageBeasts = _all(d, day, DUSK)
	var owl: VillageBeasts.Beast = all.beasts[0]
	all.stroke(owl)
	_step(all, d, owl.sim.pos + Vector2(14, 0), 900)
	check(owl.sees.is_finite(), "setup: it watches")
	_day = day + 1
	_t = 600
	_step(all, d, Vector2.INF, 2)
	check(not owl.sees.is_finite() and owl.asked < 0 and (owl.run.is_empty() or owl.view.glow.visible), "with the morning it is over")
	all.clear()
	# it finds another way when something is built where it sits
	d = _world(1)
	all = _all(d, day, DUSK)
	owl = all.beasts[0]
	all.stroke(owl)
	_step(all, d, owl.sim.pos + Vector2(14, 0), 900)
	var c: Vector2i = Aim.feet_cell(owl.sim.pos)
	d.set_value(WorldData.Layer.WALL, c, Walls.KIND_STONE)
	_step(all, d, Vector2.INF, 200)
	check(owl.sees.is_finite() and Aim.feet_cell(owl.sim.pos) != c and not owl.sim.walking, "built on, it sits beside it")
	all.clear()
	# and turns to where the star will come down when its tile is built on
	d = _world(1)
	all = _all(d, day, DUSK)
	owl = all.beasts[0]
	all.stroke(owl)
	_step(all, d, owl.sim.pos + Vector2(14, 0), 900)
	c = FallingStar.spot(d, day)
	d.set_value(WorldData.Layer.WALL, c, Walls.KIND_STONE)
	_step(all, d, Vector2.INF, OwlWatch.GUESS_TICKS + 900)
	check(FallingStar.spot(d, day) != c and owl.sees == Villagers.feet(FallingStar.spot(d, day)) and all.sky.searches == 2, "its tile built on: it knows the next")
	all.clear()
	# a night without one: it looks round, and goes after him as ever
	d = _world(1)
	day = 1
	while FallingStar.tick_of(1, day) >= 0 or StarShower.night_of(1) == day:
		day += 1
	all = _all(d, day, DUSK)
	owl = all.beasts[0]
	var feet: Vector2 = owl.sim.pos + Vector2(0, 14)
	all.stroke(owl)
	var looks: Array[int] = []
	var round_ticks: int = 0
	for i: int in 200:
		_step(all, d, feet)
		round_ticks += 1 if owl.sim.facing != RigData.Dir.SOUTH else 0
		if looks.is_empty() or looks[-1] != owl.sim.facing:
			looks.append(owl.sim.facing)
	check_eq(looks, [RigData.Dir.SOUTH, RigData.Dir.WEST, RigData.Dir.NORTH, RigData.Dir.EAST, RigData.Dir.SOUTH] as Array[int], "no star: it minds him, looks round once and turns to him again")
	check(round_ticks == 3 * VillageBeasts.LOOK_ROUND_TICKS and owl.run.is_empty(), "within a second (%d ticks), and stays" % round_ticks)
	all.stroke(owl)
	var far: Vector2i = Aim.feet_cell(owl.sim.pos)
	var ways: Dictionary[Vector2i, Vector2i] = VillageBeasts.reach(d, SafeZone.for_world(d), owl.sim.pos)
	for c2: Vector2i in ways:
		if VillageBeasts._is_leg(d, owl.sim.pos, Villagers.feet(c2)) and c2.distance_squared_to(Aim.feet_cell(owl.sim.pos)) > far.distance_squared_to(Aim.feet_cell(owl.sim.pos)):
			far = c2
	for i: int in 200:
		_step(all, d, feet)
		feet = feet.move_toward(Villagers.feet(far), 1.0)
	check(owl.led and owl.follows > 0, "and it goes after him")
	all.clear()


## The night many fall: towards the first; as they come down it only turns; then to what lies nearest to the altar, till all of it is taken.
func _check_many() -> void:
	var d: WorldData = _world(8)
	var day: int = StarShower.night_of(8)
	var all: VillageBeasts = _all(d, day, DUSK)
	var owl: VillageBeasts.Beast = all.beasts[0]
	all.stroke(owl)
	_step(all, d, owl.sim.pos + Vector2(14, 0), 900)
	var seat: Vector2 = owl.sim.pos
	var at: Array[Vector2i] = StarShower.spots(d)
	check(owl.sees == Villagers.feet(at[0]) and not owl.sim.walking, "many: it sits towards the first")
	_step(all, d, Vector2.INF, StarShower.tick_of(0) - _t + 2)
	var moved: int = 0
	var seen: Dictionary[Vector2, bool] = {}
	while _t < StarShower.tick_of(StarShower.MANY - 1):
		_step(all, d, Vector2.INF)
		moved += 0 if owl.sim.pos == seat else 1
		seen[owl.sees] = true
	check(moved == 0 and seen.size() >= StarShower.MANY - 1, "many: it only turns to each (%d, %d)" % [moved, seen.size()])
	var left: Array[Vector2i] = []
	for n: int in StarShower.MANY:
		_step(all, d, Vector2.INF, 700)
		left = all.sky.shower.left(d, _t)
		check(left.size() == StarShower.MANY - n and not owl.sim.walking and left.has(Aim.feet_cell(owl.sees)), "many: %d lie there, it looks at one of them" % left.size())
		var zone: SafeZone = SafeZone.for_world(d)
		check(absf((owl.sim.pos - zone.center).angle_to(owl.sees - zone.center)) < PI / 3.0, "many: from its side")
		for id: int in d.drops.keys():
			if d.drops[id].cell() == Aim.feet_cell(owl.sees):
				d.drops.erase(id)
	_step(all, d, Vector2.INF, 1500)
	check(not owl.sees.is_finite() and owl.run.is_empty(), "many: all taken, it is home")
	all.clear()


## In the game: F at dusk, down into the dungeon and up again, and it still sits there; it looks at the star as it begins to fall and as it lies there.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	Village.new_kind = Village.Kind.NONE
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	var d: WorldData = main.world.data
	d.collection.note_capture(&"ash_owl")
	var day: int = _star_night(d)
	main.world_progress().day = day
	main.day_clock.set_ticks(DUSK)
	var go: Callable = func(n: int) -> void:
		for i: int in n:
			main.step_day()
			main.step_beasts()
	go.call(30)
	var owl: VillageBeasts.Beast = main.beasts.beasts[0]
	main.player.teleport(owl.sim.pos + Vector2(0, 14))
	main.player.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(0, -1))
	if not check(main.pick_up() and owl.stroked > 0, "main: F strokes it"):
		return
	go.call(900)
	var spot: Vector2 = Villagers.feet(FallingStar.spot(d, day))
	check(owl.sees == spot and not owl.sim.walking and not owl.run.is_empty(), "main: it sits and looks there")
	var seat: Vector2 = owl.sim.pos
	main.travel(Config.MAP_DUNGEON)
	go.call(400)
	main.travel(Config.MAP_SURFACE)
	check(main.world.data == d, "main: up again, the same world")
	go.call(40)
	owl = main.beasts.beasts[0]
	check(owl.asked == day and owl.sees == spot and owl.sim.pos == seat and not owl.sim.walking, "main: and it sits there still (%s, %s)" % [owl.sim.pos, seat])
	var lands: int = FallingStar.tick_of(d.world_seed, day)
	main.day_clock.set_ticks(lands - FallingStar.FALL_TICKS - 5)
	var lost: int = 0
	while main.day_clock.ticks < lands + 100:
		go.call(1)
		lost += 0 if owl.sees == spot and owl.sim.pos == seat else 1
	check(lost == 0 and main.star.lies(d, main.day_clock.ticks).x >= 0, "main: as it falls and as it lies there (%d)" % lost)
