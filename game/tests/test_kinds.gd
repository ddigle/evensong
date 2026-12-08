extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §3.1 and §9 R70; offline first): the surface's day and night (DayClock, its light, its flags), the heretic kinds,
## the night's spawns and the elites. A session's host keeps them off (Arena.kinds_on false: test_boss_keeps' digests and the net tests
## stay as they were).


var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_clock()
	_check_flags()
	await _check_daylight()
	_check_night_rules()
	_check_mix()
	_check_dungeon_elites()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


## The offline game's arena on `d` (Main.ensure_combat: threat and kinds on, the surface's clock), spawning.
static func game_arena(d: WorldData, clock: DayClock, kinds: bool = true) -> Arena:
	var a: Arena = Arena.new()
	a.setup(d, d.world_seed)
	a.threat_on = true
	a.kinds_on = kinds
	a.day = clock
	a.spawning = true
	return a


static func pinned(hour: String) -> DayClock:
	var c: DayClock = DayClock.new()
	c.pin(hour)
	return c


# --- the clock -----------------------------------------------------------------------------------------------------

func _check_clock() -> void:
	var c: DayClock = DayClock.new()
	check_eq(c.ticks, Config.DAY_START_TICKS, "a new clock starts in the morning")
	check(not c.night() and c.phase() == DayClock.Phase.DAY and c.darkness() == 0.0, "the morning is day: %s" % c.describe())
	check_eq(DayClock.cycle(), Config.DAY_TICKS + Config.NIGHT_TICKS, "a day and a night")
	check_eq(DayClock.phase_at(Config.DAY_TICKS - Config.DUSK_TICKS), DayClock.Phase.DUSK, "the dusk is the day's end")
	check(DayClock.darkness_at(Config.DAY_TICKS - Config.DUSK_TICKS / 2) == 0.5, "half way through the dusk: darkness 0.5")
	check_eq(DayClock.phase_at(Config.DAY_TICKS), DayClock.Phase.NIGHT, "the night starts after the day")
	check_eq(DayClock.darkness_at(Config.DAY_TICKS), 1.0, "the night is dark")
	check_eq(DayClock.phase_at(DayClock.cycle() - 1), DayClock.Phase.DAWN, "the dawn is the night's end")
	check_between(DayClock.darkness_at(DayClock.cycle() - 1), 0.0, 0.01, "the dawn's last tick is almost day")
	var last: float = 0.0
	var rising: bool = true
	for t: int in range(Config.DAY_TICKS - Config.DUSK_TICKS, Config.DAY_TICKS + 1, 60):
		rising = rising and DayClock.darkness_at(t) >= last
		last = DayClock.darkness_at(t)
	check(rising, "the dusk darkens steadily")
	c.set_ticks(DayClock.cycle() - 1)
	check(c.night(), "the dawn is still the night (the gameplay night)")
	c.step()
	check(c.ticks == 0 and not c.night(), "after the dawn the morning again")
	c.set_ticks(Config.DAY_TICKS - 1)
	c.step()
	check(c.night(), "the day's last tick steps into the night")
	for name: String in DayClock.PHASE_NAMES:
		var p: DayClock = DayClock.new()
		check(p.pin(name) and p.pinned and DayClock.PHASE_NAMES[p.phase()] == name, "--time=%s pins %s" % [name, p.describe()])
		var at: int = p.ticks
		for i: int in 600:
			p.step()
		check_eq(p.ticks, at, "a pinned clock (%s) stands still" % name)
	check(not DayClock.new().pin("noon"), "another hour is none")
	check(DayClock.new().pin("dusk") and DayClock.color_at(DayClock.darkness_at(DayClock.ticks_for("dusk"))) == Config.EVENING_COLOR,
		"--time=dusk is the M1 evening")


func _check_flags() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--time=night"]))
	check(o.errors.is_empty() and o.time_pin == "night" and o.time_start == -1, "--time=night pins the night")
	o = CliOptions.parse(PackedStringArray(["--time=1234"]))
	check(o.errors.is_empty() and o.time_pin.is_empty() and o.time_start == 1234, "--time=<n> starts there")
	o = CliOptions.parse(PackedStringArray(["--time=noon"]))
	check(not o.errors.is_empty(), "--time=noon is refused: %s" % " ".join(o.errors))
	o = CliOptions.parse(PackedStringArray(["--test-heretic-kind=crossbow,priest:elite"]))
	check(o.errors.is_empty() and o.test_heretic_kind(0) == [&"crossbow", false] and o.test_heretic_kind(1) == [&"priest", true]
		and o.test_heretic_kind(5) == [&"priest", true], "--test-heretic-kind in order, the last for the rest")
	check_eq(CliOptions.parse(PackedStringArray([])).test_heretic_kind(0), [HereticSim.KNIFE, false], "none: the knife")
	for bad: String in ["--test-heretic-kind=bishop", "--test-heretic-kind=knife:big", "--test-heretic-kind="]:
		check(not CliOptions.parse(PackedStringArray([bad])).errors.is_empty(), "%s is refused" % bad)


# --- the light -----------------------------------------------------------------------------------------------------

func _check_daylight() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	add_node(world)
	await await_frames(1)
	world.generate(Config.DEFAULT_SEED)
	var lighting: Lighting = world.lighting
	var altar: AltarLight = lighting.altar_light
	check_eq(lighting.evening.color, Config.EVENING_COLOR, "undriven: the M1 evening")
	var torch: PointLight2D = TorchLight.make(48, 0.9, Vector2(64, 64))
	lighting.torches.add_child(torch)
	lighting.show_daylight(0.0)
	check_eq(lighting.evening.color, Config.DAY_COLOR, "by day the painted colours")
	check(is_equal_approx(altar.ground_light.energy, Config.ALTAR_LIGHT_DAY_ENERGY) and altar.ground_light.energy > 0.0
		and altar.is_lit(), "by day the altar's light still shows the safe radius (faint)")
	check_eq(torch.energy, 0.0, "by day a torch gives no light")
	lighting.show_daylight(0.5)
	check(lighting.evening.color == Config.EVENING_COLOR and is_equal_approx(altar.ground_light.energy, Config.ALTAR_LIGHT_ENERGY)
		and is_equal_approx(torch.energy, 0.9), "half way through the dusk: the M1 evening, the torch at its own energy")
	lighting.show_daylight(1.0)
	var night: Color = lighting.evening.color
	check_eq(night, Config.NIGHT_COLOR, "at night the night's colour")
	check(night.r >= night.g and night.g >= night.b and night.get_luminance() < Config.EVENING_COLOR.get_luminance(),
		"the night is darker than the evening and warm, never blue (%s)" % night)
	check(altar.ground_light.energy >= Config.ALTAR_LIGHT_ENERGY and is_equal_approx(torch.energy, 0.9), "the lights at night")
	lighting.set_evening(false)
	check(not lighting.evening.visible and not altar.is_lit(), "F4 still turns the darkness off")
	lighting.set_evening(true)
	check(lighting.evening.visible and altar.is_lit(), "and on")



# --- the night's spawns, the mix, the elites --------------------------------------------------------------------------

func _check_night_rules() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE)
	var clock: DayClock = pinned("day")
	var a: Arena = game_arena(d, clock)
	check(not a.night_now() and a.cap() == Config.HERETIC_CAP_SURFACE and a.spawn_interval() == Config.HERETIC_SPAWN_INTERVAL_TICKS,
		"by day the surface spawns as before")
	clock.pin("night")
	check(a.night_now() and a.cap() == Config.HERETIC_CAP_SURFACE * 2 and a.spawn_interval() == Config.HERETIC_SPAWN_INTERVAL_TICKS / 2,
		"at night twice as many, twice as often")
	clock.pin("dawn")
	check(a.night_now(), "the dawn is still the night")
	var host: Arena = game_arena(d, pinned("night"), false)
	check(not host.night_now() and host.cap() == Config.HERETIC_CAP_SURFACE, "kinds off (a session's host): no night")
	var dungeon: Arena = game_arena(DungeonGen.generate(Config.DEFAULT_SEED), pinned("night"))
	check(not dungeon.night_now() and dungeon.cap() == Config.HERETIC_CAP_DUNGEON, "the dungeon has no night")

	# Away from the ash zones: none left, yet the night comes (on a ring around the player, outside the light).
	var p: Player = player(d, "paladin", a.safe.center)
	clock.pin("night")
	a.spawn_cells.clear()
	var got: HereticSim = null
	for i: int in 20:
		got = a.try_spawn([p])
		if got != null:
			break
	if check(got != null, "at night a heretic comes with no ash zone left (%s)" % a.stats):
		var dist: float = got.pos.distance_to(p.sim_position)
		check(dist >= Config.HERETIC_SPAWN_MIN_PLAYER_PX - 1.0 and dist <= Config.HERETIC_NIGHT_SPAWN_MAX_PLAYER_PX + Config.TILE,
			"on the ring around the player (%.0f px)" % dist)
		check(Combat.box_outside_light(d, a.safe, got.pos), "outside the light")
	clock.pin("day")
	check(not a.spawns_now() and a.try_spawn([p]) == null, "by day no ash zone, no heretic")

	# By day the spawn stream is the one before 2-3 (kinds on or off: the same places, the same random state); kinds off: knives.
	var on: Arena = game_arena(SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE), pinned("day"))
	var off: Arena = game_arena(SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE), pinned("night"), false)
	var po: Player = player(on.data, "paladin", on.safe.center)
	var pf: Player = player(off.data, "paladin", off.safe.center)
	var same: bool = true
	var knives: bool = true
	for i: int in Config.HERETIC_CAP_SURFACE:
		var x: HereticSim = on.try_spawn([po])
		var y: HereticSim = off.try_spawn([pf])
		same = same and x != null and y != null and x.pos == y.pos
		knives = knives and y != null and y.kind == HereticSim.KNIFE and not y.elite and y.hp == Config.HERETIC_HP
	check(same and on.rng.state == off.rng.state, "by day the same spawns with kinds on as off")
	check(knives, "kinds off: every spawn the M4 knife")


func _check_mix() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE)
	var clock: DayClock = pinned("day")
	var a: Arena = game_arena(d, clock)
	var n: int = 2000
	for hour: String in ["day", "night"]:
		clock.pin(hour)
		var mix: Dictionary = Config.HERETIC_MIX[a.mix_key()]
		var total: int = 0
		for k: StringName in mix:
			var w: int = mix[k]
			total += w
		var counts: Dictionary[StringName, int] = {}
		var elites: int = 0
		for id: int in range(1, n + 1):
			var k: StringName = a.roll_kind(id)
			counts[k] = counts.get(k, 0) + 1
			if a.roll_elite(id, Vector2i(10, 10)):
				elites += 1
		for k: StringName in mix:
			var w: int = mix[k]
			var got: int = counts.get(k, 0)
			var share: float = float(got) / n
			check_between(share, float(w) / total - 0.04, float(w) / total + 0.04, "%s: %s's share by its weight" % [hour, k])
		var pct: float = float(elites) * 100.0 / n
		if hour == "day":
			check_eq(elites, 0, "no elite on the surface by day")
		else:
			check_between(pct, Config.HERETIC_ELITE_PCT_NIGHT - 4.0, Config.HERETIC_ELITE_PCT_NIGHT + 4.0, "elites at night (%.1f%%)" % pct)
	check_eq(a.roll_kind(77), a.roll_kind(77), "a heretic's kind is its id's (a loaded world rolls the same)")


func _check_dungeon_elites() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = game_arena(d, pinned("night"))
	var deep: Dictionary[Vector2i, bool] = a.deep_cells()
	var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
	var deep_spawns: int = 0
	var shallow_elites: int = 0
	var deep_elites: int = 0
	var id: int = 1
	for c: Vector2i in a.spawn_cells:
		if deep.has(c):
			deep_spawns += 1
			check(dist[c] >= Config.HERETIC_ELITE_DEEP_TILES, "a deep tile is deep")
			if a.roll_elite(id, c):
				deep_elites += 1
		elif a.roll_elite(id, c):
			shallow_elites += 1
		id += 1
	check(deep_spawns > 0 and deep_spawns < a.spawn_cells.size(), "some dungeon spawn tiles are deep (%d of %d)" % [deep_spawns,
		a.spawn_cells.size()])
	check(deep_elites > 0 and shallow_elites == 0, "elites only deep in the dungeon (%d deep)" % deep_elites)
