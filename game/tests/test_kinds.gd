extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §3.1 and §9 R70; offline first): the surface's day and night (DayClock, its light, its flags), the heretic kinds,
## the night's spawns and the elites. 2-4a: a session's host has them too (tests/test_net_dusk.gd, tests/test_net_kinds.gd); here: what its arenas
## record for the clients (logging) is what happens, and recording changes nothing.


var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_clock()
	_check_flags()
	await _check_daylight()
	_check_night_rules()
	_check_mix()
	_check_dungeon_elites()
	_check_elite_rest()
	_check_crossbow()
	_check_firebomb()
	_check_firebomb_south_wall()
	_check_flagellant()
	_check_light_and_walls()
	_check_priest()
	_check_effects_on_kinds()
	_check_elites()
	_check_elite_drops_at_cap()
	_check_elite_iron()
	await _check_drop_left_behind()
	_check_logging()
	_check_view()
	_check_kind_art()
	_check_read_ahead()
	_check_kept_views()
	_check_hound_turns()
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
	# ● spine.md 7: +25% a player, up to five; at night on top of the night's own.
	var deep: Arena = game_arena(DungeonGen.generate2(Config.DEFAULT_SEED), pinned("day"))
	for row: Array in [[1, 4, 480, 8, 240, 6, 480, 8, 300], [2, 5, 384, 10, 192, 7, 384, 10, 240], [4, 7, 274, 14, 137, 10, 274, 14, 171],
			[5, 8, 240, 16, 120, 12, 240, 16, 150], [9, 8, 240, 16, 120, 12, 240, 16, 150]]:
		var got: Array[int] = []
		for one: Arena in [a, a, dungeon, deep]:
			clock.pin("day" if got.is_empty() else "night")
			one.people = row[0]
			got.append_array([one.cap(), one.spawn_interval()])
		check_eq(got, row.slice(1), "%d players: cap and interval by day, at night, in the dungeons" % row[0])
	a.people = 1
	var two: Array[Player] = [player(d, "paladin", a.safe.center), player(d, "cleric", a.safe.center)]
	a.step(two)
	check_eq(a.people, 2, "a step counts the players on its map")
	a.people = 1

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


## After an elite spawns the map has no other for HERETIC_ELITE_REST_TICKS; an empty map does not wait it out.
func _check_elite_rest() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = game_arena(d, pinned("day"))
	var c: Vector2i = a.deep_cells().keys()[0]
	var ids: Array[int] = []
	var id: int = 1
	while ids.size() < 2:
		if a.roll_elite(id, c):
			ids.append(id)
		id += 1
	check(a.take_elite(ids[0], c) and a.elite_rest == Config.HERETIC_ELITE_REST_TICKS, "an elite spawns and the rest starts")
	check(a.roll_elite(ids[1], c) and not a.take_elite(ids[1], c), "one rolled during the rest comes as an ordinary one")
	a.occupied = true
	for t: int in 10:
		a.idle_tick()
	check_eq(a.elite_rest, Config.HERETIC_ELITE_REST_TICKS, "leaving the map does not shorten the rest")
	var ps: Array[Player] = [player(d, "paladin", DungeonGen.arrival_point(d))]
	a.step(ps)
	check_eq(a.elite_rest, Config.HERETIC_ELITE_REST_TICKS - 1, "with someone there it counts down")
	a.elite_rest = 1
	check(not a.take_elite(ids[1], c), "its last tick still holds")
	a.step(ps)
	check(a.take_elite(ids[1], c), "then the next elite may come")
	_check_elite_rest_spawns()
	# somebody comes and the tries are nearer together at once: the clock jumps past the tick the deep tiles are worked out on ahead of the try
	var b: Arena = game_arena(d, pinned("day"))
	b.spawn_timer = b.spawn_interval() - Arena.SPAWN_CELLS_AHEAD_TICKS + 2
	b.step(ps)
	b.step(ps)
	check(b.stat("deep_built") == 1 and b.spawn_timer == b.spawn_interval() - 1, "past that tick they still are, before the try (%d)" % b.stat("deep_built"))
	var rec: WorldSave.ArenaRecord = WorldSave.ArenaRecord.new()
	var read: Arena = game_arena(d, pinned("day"))
	check_eq(read.elite_rest, 0, "a new world's map: an elite may come at once")
	WorldSave.apply_arena(read, rec)
	check_eq(read.elite_rest, Config.HERETIC_ELITE_REST_TICKS,
		"one read from a file that names no rest (before format 7) starts rested (leaving and coming back brings none sooner)")
	rec.elite_rest = 7
	WorldSave.apply_arena(read, rec)
	check_eq(read.elite_rest, 7, "format-29: one read from a file that names its rest goes on with it")
	rec.elite_rest = Config.HERETIC_ELITE_REST_TICKS + 9
	WorldSave.apply_arena(read, rec)
	check_eq(read.elite_rest, Config.HERETIC_ELITE_REST_TICKS, "never with more than the whole rest")


## The spawner itself keeps the rest, in both dungeons: ten minutes alone at the far end, every spawn killed as it comes.
func _check_elite_rest_spawns() -> void:
	for d: WorldData in [DungeonGen.generate(Config.DEFAULT_SEED), DungeonGen.generate2(Config.DEFAULT_SEED)] as Array[WorldData]:
		var a: Arena = game_arena(d, pinned("day"))
		var ps: Array[Player] = [player(d, "paladin", DungeonGen.arrival_point(d))]
		var came: Array[int] = []
		for t: int in 10 * 60 * Config.NET_TICK_RATE:
			a.step(ps)
			for h: HereticSim in a.heretics:
				if h.elite:
					came.append(t)
			a.heretics.clear()
		var least: int = 1 << 30
		for i: int in range(1, came.size()):
			least = mini(least, came[i] - came[i - 1])
		check(came.size() >= 2 and least >= Config.HERETIC_ELITE_REST_TICKS,
			"map %d: %d elites in ten minutes, the nearest two %d ticks apart" % [d.map_id, came.size(), least])


# --- the kinds' behaviour (an open dungeon floor: no light) ----------------------------------------------------------------

const TICK: float = 1.0 / 60.0
const C := preload("res://tests/test_combat.gd")


static func kind_arena(d: WorldData) -> Arena:
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	a.kinds_on = true
	return a


static func stat(a: Arena, key: String) -> int:
	var v: int = a.stats.get(key, 0)
	return v


## `n` ticks: the players stand (their hit invulnerability cleared, so every blow shows), the arena steps.
static func ticks(a: Arena, players: Array[Player], n: int) -> void:
	for i: int in n:
		for p: Player in players:
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(), TICK)
		a.step(players)
		for p: Player in players:
			p.vitals.invuln_ticks = 0
			p.vitals.hurt_ticks = 0


func _check_crossbow() -> void:
	var k: StringName = HereticSim.CROSSBOW
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	check_eq(h.hp, roundi(HereticSim.kind_num(k, "hp")), "a crossbow's HP is its kind's")
	var p: Player = player(d, "paladin", h.pos + Vector2(96, 0))
	var players: Array[Player] = [p]
	var tel: int = h.telegraph()
	ticks(a, players, tel)
	check(h.state == HereticSim.State.ATTACK and h.telegraphing() and h.attack_dir.x > 0.99 and stat(a, "bolts") == 0
		and p.vitals.hp == Config.PLAYER_HP_MAX, "the crossbow aims first (its aim line), no bolt yet")
	ticks(a, players, 60)
	check(stat(a, "bolts") == 1 and stat(a, "bolt_player") == 1, "then one bolt flies and hits (%s)" % a.stats)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX - roundi(HereticSim.kind_num(k, "damage")), "the bolt's damage")
	# A wall put between while it aims stops the bolt.
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = kind_arena(d2)
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p2: Player = player(d2, "paladin", h2.pos + Vector2(96, 0))
	var two: Array[Player] = [p2]
	ticks(a2, two, 5)
	var start: Vector2 = Combat.body_point(h2.pos)
	check_eq(HereticKindsView.reach(a2, start, h2.attack_dir, h2.num("bolt_range_px"), false), h2.num("bolt_range_px"),
		"playtest night-9: its aim line runs the bolt's whole range")
	for y: int in range(7, 14):
		C.wall(d2, Vector2i(13, y))
	var to_wall: float = HereticKindsView.reach(a2, start, h2.attack_dir, h2.num("bolt_range_px"), false)
	for t: int in 40:
		var now: PackedFloat64Array = HereticKindsView.aim_dots(100.0, t)
		var then: PackedFloat64Array = HereticKindsView.aim_dots(100.0, t + 1)
		check(now.size() >= 6 and now[0] >= HereticKindsView.AIM_START_PX and now[-1] <= 100.0, "tick %d: the line's dots are on it (%s)" % [t, now])
		check(is_equal_approx(then[0], now[0] + HereticKindsView.AIM_RUN_PX) or is_equal_approx(then[1], now[0] + HereticKindsView.AIM_RUN_PX), "tick %d: and run away from who shoots" % t)
	check(to_wall < 13 * Config.TILE - start.x and to_wall >= 13 * Config.TILE - start.x - HereticKindsView.REACH_STEP_PX,
		"and stops at the wall the bolt will stop at (%.0f px)" % to_wall)
	ticks(a2, two, 60)
	check(stat(a2, "bolt_wall") == 1 and p2.vitals.hp == Config.PLAYER_HP_MAX, "a wall stops the bolt (%s)" % a2.stats)
	# Walked up to, it backs off.
	var d3: WorldData = C.open_world(Vector2i(40, 20))
	var a3: Arena = kind_arena(d3)
	var h3: HereticSim = a3.spawn_heretic(C.feet(Vector2i(20, 10)), k)
	var p3: Player = player(d3, "paladin", h3.pos + Vector2(30, 0))
	var three: Array[Player] = [p3]
	ticks(a3, three, 40)
	check(h3.pos.distance_to(p3.sim_position) > 40.0, "approached, the crossbow backs off (%.0f px)" % h3.pos.distance_to(p3.sim_position))
	# 2-3 review: the target steps just inside the light while it aims; the bolt, still outside the light, never hurts them there.
	var d4: WorldData = C.open_world(Vector2i(40, 20))
	var a4: Arena = kind_arena(d4)
	var h4: HereticSim = a4.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p4: Player = player(d4, "paladin", h4.pos + Vector2(96, 0))
	var four: Array[Player] = [p4]
	ticks(a4, four, h4.telegraph() - 2)
	a4.safe = SafeZone.new(p4.sim_position + Vector2(40, 0), 44.0)  # the player 4 px inside its edge, the bolt's hit reach outside
	check(a4.in_light(p4.sim_position) and not a4.in_light(p4.sim_position - Vector2(8, 0)), "the light's edge lies just west of the player")
	ticks(a4, four, 60)
	check(p4.vitals.hp == Config.PLAYER_HP_MAX and stat(a4, "bolt_player") == 0,
		"a player inside the light is not hit by a bolt from outside it (%s)" % a4.stats)


func _check_firebomb() -> void:
	var k: StringName = HereticSim.FIREBOMB
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p: Player = player(d, "paladin", h.pos + Vector2(72, 0))
	var other: HereticSim = a.spawn_heretic(p.sim_position + Vector2(0, 6))
	a.stun_heretic(other, 100000)  # a heretic standing in the fire
	var players: Array[Player] = [p]
	ticks(a, players, 2)
	check(h.state == HereticSim.State.ATTACK and h.attack_at.distance_to(p.sim_position) < 1.0, "the firebomb marks where it will land")
	var landed: int = -1
	for t: int in 120:
		ticks(a, players, 1)
		if landed < 0 and not a.fires.is_empty():
			landed = t
	check(landed >= h.telegraph() - 3 and stat(a, "bombs") == 1 and stat(a, "fires") == 1, "the flask lands after its wind-up and burns")
	check(stat(a, "fire_hits") >= 2 and p.vitals.hp < Config.PLAYER_HP_MAX, "the burning ground hurts the player in it (%s)" % a.stats)
	check_eq(other.hp, Config.HERETIC_HP, "never a heretic")
	ticks(a, players, roundi(HereticSim.kind_num(k, "fire_ticks")) + 10)
	var none_old: bool = true
	for f: Arena.Fire in a.fires:
		none_old = none_old and f.age < f.ticks
	check(none_old, "the fire goes out after its time")


## Audit 1211 #3, #23: the firebomb's target walked flush against blocking tiles to his south (his feet on their tile line): the flask lands at his
## feet, so the fire's middle lies on that line too. It burns him and a friend standing in it on open floor, never one just past the row.
func _check_firebomb_south_wall() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	C.block_row(d, 12, 4, 36)
	var a: Arena = kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.FIREBOMB)
	var p: Player = player(d, "paladin", C.walk_south(d, h.pos + Vector2(72, 0)))
	check(p.sim_position.y == 12.0 * Config.TILE, "setup: the target flush on the row (%s)" % p.sim_position)
	var players: Array[Player] = [p]
	for t: int in 150:
		ticks(a, players, 1)
		if not a.fires.is_empty():
			break
	check(a.fires.size() == 1 and a.fires[0].pos.distance_to(p.sim_position) < 1.0, "setup: the fire's middle at his feet (%s)" % a.stats)
	a.stun_heretic(h, 100000)  # no second flask
	var fire: Arena.Fire = a.fires[0]
	var friend: Player = player(d, "paladin", fire.pos + Vector2(0, -14))
	var past: Player = player(d, "paladin", Vector2(fire.pos.x, 13 * Config.TILE + Config.FEET_HEIGHT))  # the first spot past the row
	check(past.sim_position.distance_to(fire.pos) <= fire.radius, "setup: the one past the row in the fire's circle (%s)" % past.sim_position)
	players.append_array([friend, past] as Array[Player])
	ticks(a, players, 120)
	check(p.vitals.hp < Config.PLAYER_HP_MAX and friend.vitals.hp < Config.PLAYER_HP_MAX,
		"it burns the target and the friend in it on open floor (%d, %d; %s)" % [p.vitals.hp, friend.vitals.hp, a.stats])
	check_eq(past.vitals.hp, Config.PLAYER_HP_MAX, "never one past the row, though in its circle")


func _check_flagellant() -> void:
	var k: StringName = HereticSim.FLAGELLANT
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p: Player = player(d, "paladin", h.pos + Vector2(80, 0))
	var players: Array[Player] = [p]
	ticks(a, players, 1)
	var at: Vector2 = h.pos
	ticks(a, players, h.telegraph() - 1)
	check(h.state == HereticSim.State.ATTACK and h.pos == at and h.telegraphing(), "the flagellant crouches in place first")
	ticks(a, players, 40)
	check(stat(a, "charge_hits") == 1 and p.vitals.hp == Config.PLAYER_HP_MAX - roundi(HereticSim.kind_num(k, "damage")),
		"then charges straight and hits (%s)" % a.stats)
	# The direction is locked when it crouches: the player steps aside, the charge runs on into a wall and stuns it.
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = kind_arena(d2)
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p2: Player = player(d2, "paladin", h2.pos + Vector2(80, 0))
	var two: Array[Player] = [p2]
	ticks(a2, two, 5)
	p2.teleport(h2.pos + Vector2(70, -48))
	for y: int in range(4, 16):
		C.wall(d2, Vector2i(17, y))
	ticks(a2, two, h2.telegraph() + 60)
	check(stat(a2, "charge_walls") == 1 and h2.stunned() and p2.vitals.hp == Config.PLAYER_HP_MAX,
		"into a wall: stunned, the player untouched (%s; %s)" % [a2.stats, h2.describe()])
	# While its charge rests it comes up as near as the knife and stands there; from his very place it steps back; cornered it stays.
	for off: Vector2 in [Vector2(-70, 6), Vector2(-6, 0), Vector2.ZERO] as Array[Vector2]:
		var a3: Arena = kind_arena(d)
		var still: Array[Player] = [player(d, "paladin", C.feet(Vector2i(20, 10)))]
		var h3: HereticSim = a3.spawn_heretic(still[0].sim_position + off, k)
		h3.cooldown = 1000
		ticks(a3, still, 160)
		var by: float = h3.pos.distance_to(still[0].sim_position)
		var was: Vector2 = h3.pos
		ticks(a3, still, 20)
		check(by >= Config.HERETIC_REST_NEAR_PX and by <= Config.HERETIC_ATTACK_RANGE_PX and h3.pos == was, "resting it stands beside him, from %s: %.1f px" % [off, by])
		h3.cooldown = 0
		ticks(a3, still, 1)
		check(h3.telegraphing(), "and crouches from there")
	# So a whole fight against one who stands still: hardly ever on his very place between two charges.
	var a5: Arena = kind_arena(d)
	var stands: Array[Player] = [player(d, "paladin", C.feet(Vector2i(20, 10)))]
	var h5: HereticSim = a5.spawn_heretic(stands[0].sim_position + Vector2(-90, 10), k)
	var rests: int = 0
	var over: int = 0
	for t: int in 1200:
		stands[0].vitals.hp = Config.PLAYER_HP_MAX
		ticks(a5, stands, 1)
		if h5.cooldown > 0:
			rests += 1
			over += int(h5.pos.distance_to(stands[0].sim_position) < 4.0)
	check(stat(a5, "charge_hits") >= 5 and rests > 400 and over * 100 <= rests, "resting it is off his place (%d of %d ticks nearer than 4 px, %s)" % [over, rests, a5.stats])
	# On his very place with a wall behind it, whichever way it looks: along the wall, out from under him.
	for facing: int in RigData.Dir.values():
		var a4: Arena = kind_arena(d)
		var by_wall: Array[Player] = [player(d, "paladin", C.feet(Vector2i(20, 10)))]
		var h4: HereticSim = a4.spawn_heretic(by_wall[0].sim_position, k)
		h4.facing = facing
		h4.cooldown = 1000
		var back: Vector2i = -PlayerSim.facing_vector(facing)
		var walled: WorldData = C.open_world(Vector2i(40, 20))
		for i: int in range(-3, 4):
			C.wall(walled, Vector2i(20, 10) + back * (2 if back.y < 0 else 1) + Vector2i(back.y, back.x) * i)  # a wall's face takes the tile south of it
		a4.data = walled
		ticks(a4, by_wall, 160)
		check(h4.pos.distance_to(by_wall[0].sim_position) >= Config.HERETIC_REST_NEAR_PX, "a wall behind it (%s): %.1f px" % [back, h4.pos.distance_to(by_wall[0].sim_position)])


## The light and a wall keep a player from every kind's blow, not only the knife's and the bolt's: stepped just inside the light's edge, still
## in reach, neither the burning ground nor the charge hurts them; a flask landing in the light goes out, no pool lies in it; a wall stops a burst.
func _check_light_and_walls() -> void:
	var fb: StringName = HereticSim.FIREBOMB
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), fb)
	var p: Player = player(d, "paladin", h.pos + Vector2(72, 0))
	a.safe = SafeZone.new(p.sim_position + Vector2(66, 0), 60.0)  # its edge 6 px east of the player
	var players: Array[Player] = [p]
	ticks(a, players, 2)
	p.teleport(h.attack_at + Vector2(12, 0))
	check(h.state == HereticSim.State.ATTACK and a.in_light(p.sim_position) and not a.in_light(h.attack_at), "the flask's mark outside the light, the player in it")
	ticks(a, players, 150)
	check(stat(a, "fires") == 1 and p.sim_position.distance_to(h.attack_at) < HereticSim.kind_num(fb, "fire_radius_px"), "the ground burns, its circle over the player")
	check(stat(a, "fire_hits") == 0 and p.vitals.hp == Config.PLAYER_HP_MAX, "burning ground hurts nobody inside the light (%s)" % a.stats)
	# The light comes over the mark during the wind-up (an altar raised or put down).
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = kind_arena(d2)
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), fb)
	var p2: Player = player(d2, "paladin", h2.pos + Vector2(72, 0))
	var two: Array[Player] = [p2]
	ticks(a2, two, 2)
	a2.safe = SafeZone.new(p2.sim_position, 30.0)
	ticks(a2, two, 100)
	check(stat(a2, "bombs") == 1 and stat(a2, "bombs_fizzled") == 1 and stat(a2, "fires") == 0, "a flask landing in the light goes out (%s)" % a2.stats)
	check(not a2.add_pool(p2.sim_position, 22.0, 360, 30, 4) and a2.pools.is_empty(), "no pool lies in the light")
	# The charge, locked on a player who then stands 2 px inside the edge: it stops at the light within its hit reach.
	var d3: WorldData = C.open_world(Vector2i(40, 20))
	var a3: Arena = kind_arena(d3)
	var h3: HereticSim = a3.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.FLAGELLANT)
	var p3: Player = player(d3, "paladin", h3.pos + Vector2(80, 0))
	var three: Array[Player] = [p3]
	ticks(a3, three, 5)
	a3.safe = SafeZone.new(p3.sim_position + Vector2(58, 0), 60.0)
	var from: Vector2 = h3.pos
	var warned: float = HereticKindsView.reach(a3, from, h3.attack_dir, h3.num("charge_px"), true)
	var near: float = INF
	var farthest: float = 0.0
	for t: int in h3.telegraph() + 40:
		ticks(a3, three, 1)
		near = minf(near, h3.pos.distance_to(p3.sim_position))
		farthest = maxf(farthest, h3.pos.distance_to(from) if h3.state == HereticSim.State.ATTACK else 0.0)
	check(absf(warned - farthest) <= HereticKindsView.REACH_STEP_PX + 1.0 and warned < h3.num("charge_px") - 8.0, "its marks end where it does (%.1f, %.1f px)" % [warned, farthest])
	check(stat(a3, "charge_lit") == 1 and near <= h3.num("hit_radius_px"), "the charge stops at the light, the player in its reach (%.1f px)" % near)
	check(stat(a3, "charge_hits") == 0 and p3.vitals.hp == Config.PLAYER_HP_MAX, "and hurts nobody inside it (%s)" % a3.stats)
	# A wall between a swelling body and the player.
	var d4: WorldData = C.open_world(Vector2i(40, 20))
	var a4: Arena = kind_arena(d4)
	var h4: HereticSim = a4.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.BLOATED)
	var p4: Player = player(d4, "paladin", h4.pos + Vector2(20, 0))
	var four: Array[Player] = [p4]
	ticks(a4, four, 2)
	check_eq(h4.state, HereticSim.State.ATTACK, "the bloated one swells")
	p4.teleport(h4.pos + Vector2(30, 0))
	for y: int in range(7, 14):
		C.wall(d4, Vector2i(11, y))
	ticks(a4, four, h4.telegraph() + 5)
	check(stat(a4, "bodies_burst") == 1 and p4.sim_position.distance_to(h4.pos) < h4.num("burst_radius_px"), "it bursts, the player in its circle")
	check(stat(a4, "burst_hits") == 0 and p4.vitals.hp == Config.PLAYER_HP_MAX, "a wall stops the burst (%s)" % a4.stats)


func _check_priest() -> void:
	var k: StringName = HereticSim.PRIEST
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var knife: HereticSim = a.spawn_heretic(C.feet(Vector2i(13, 10)))
	knife.hp = 10
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p: Player = player(d, "paladin", h.pos + Vector2(90, 0))
	var players: Array[Player] = [p]
	ticks(a, players, h.telegraph() + 1)
	check(stat(a, "heals") == 1 and knife.hp == 10 + roundi(HereticSim.kind_num(k, "heal_hp")), "the priest heals the wounded one (%s)" %
		a.stats)
	# None wounded: a shield, which takes the damage first.
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = kind_arena(d2)
	var knife2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(13, 10)))
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p2: Player = player(d2, "paladin", h2.pos + Vector2(90, 0))
	var two: Array[Player] = [p2]
	ticks(a2, two, h2.telegraph() + 1)
	var sh: int = roundi(HereticSim.kind_num(k, "shield_hp"))
	check(stat(a2, "shields") == 1 and knife2.shield == sh and knife2.shielded(), "the priest shields an engaged one")
	a2.hit_heretic(knife2, sh - 6)
	check(knife2.hp == Config.HERETIC_HP and knife2.shield == 6, "the shield takes the blow")
	a2.hit_heretic(knife2, 10)
	check(knife2.hp == Config.HERETIC_HP - 4 and knife2.shield == 0, "and breaks; the rest goes through")
	# Walked up to, it flees.
	var d3: WorldData = C.open_world(Vector2i(40, 20))
	var a3: Arena = kind_arena(d3)
	var h3: HereticSim = a3.spawn_heretic(C.feet(Vector2i(20, 10)), k)
	var p3: Player = player(d3, "paladin", h3.pos + Vector2(30, 0))
	var three: Array[Player] = [p3]
	ticks(a3, three, 40)
	check(h3.pos.distance_to(p3.sim_position) > 40.0, "approached, the priest flees")


## Threat, stun, slow and the basic attack's push work on every kind.
func _check_effects_on_kinds() -> void:
	for k: StringName in Config.HERETIC_KINDS:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 10)), k)
		a.add_threat(h, 7, 5)
		var at: Vector2 = h.pos
		a.knock_heretic(h, Vector2.RIGHT, Vector2.RIGHT)
		var pushed: bool = h.pos.x > at.x or h.rooted() and h.pos == at  # R75: nothing moves a root
		var slowed: bool = a.slow_heretic(h, 50, 60) and (Arena.heretic_speed(h) < h.base_speed() or h.rooted())
		check(h.threat_of(7) == 5 and pushed and slowed and a.stun_heretic(h, 30) and h.stunned(), "%s: threat, push, slow, stun" % k)


## The elite: twice the HP, one more trick per kind, money when killed (an ordinary heretic: nothing).
func _check_elites() -> void:
	var counts: Dictionary[StringName, String] = {&"knife": "knife_swings", &"crossbow": "bolts", &"firebomb": "bombs"}
	var want: Dictionary[StringName, int] = {&"knife": 2, &"crossbow": roundi(HereticSim.kind_num(&"crossbow", "elite_shots")),
		&"firebomb": 2}
	var gaps: Dictionary[StringName, float] = {&"knife": 14.0, &"crossbow": 96.0, &"firebomb": 72.0}
	for k: StringName in counts:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k, true)
		check_eq(h.hp, roundi(HereticSim.kind_num(k, "hp")) * Config.HERETIC_ELITE_HP_PCT / 100, "an elite %s's HP" % k)
		var p: Player = player(d, "paladin", h.pos + Vector2(gaps[k], 0))
		var players: Array[Player] = [p]
		ticks(a, players, h.attack_len() + 2)
		check_eq(stat(a, counts[k]), want[k], "an elite %s's attack (%s)" % [k, a.stats])
	# The flagellant charges twice.
	var d2: WorldData = C.open_world(Vector2i(60, 20))
	var a2: Arena = kind_arena(d2)
	var fl: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.FLAGELLANT, true)
	var p2: Player = player(d2, "paladin", fl.pos + Vector2(80, 0))
	var two: Array[Player] = [p2]
	ticks(a2, two, 150)
	check(stat(a2, "charges_again") == 1 and stat(a2, "charge_hits") == 2, "an elite flagellant charges twice (%s)" % a2.stats)
	# The priest shields up to three.
	var d3: WorldData = C.open_world(Vector2i(40, 20))
	var a3: Arena = kind_arena(d3)
	var allies: Array[HereticSim] = []
	for y: int in [8, 10, 12, 9]:
		allies.append(a3.spawn_heretic(C.feet(Vector2i(13, y))))
	var pr: HereticSim = a3.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.PRIEST, true)
	var p3: Player = player(d3, "paladin", pr.pos + Vector2(90, 0))
	var three: Array[Player] = [p3]
	ticks(a3, three, pr.telegraph() + 1)
	var shielded: int = 0
	for o: HereticSim in allies:
		if o.shielded():
			shielded += 1
	check_eq(shielded, roundi(HereticSim.kind_num(HereticSim.PRIEST, "elite_shields")), "an elite priest shields three at once")
	# Money for an elite, nothing for an ordinary one.
	var d4: WorldData = C.open_world(Vector2i(40, 20))
	var a4: Arena = kind_arena(d4)
	var none: Array[Player] = []
	var plain: HereticSim = a4.spawn_heretic(C.feet(Vector2i(5, 5)), HereticSim.CROSSBOW)
	a4.hit_heretic(plain, 999)
	check(a4.step(none).is_empty(), "an ordinary heretic drops nothing")
	var rich: HereticSim = a4.spawn_heretic(C.feet(Vector2i(12, 5)), HereticSim.PRIEST, true)
	a4.hit_heretic(rich, 999)
	var edits: Array[EditLog.WorldEdit] = a4.step(none)
	var row: Array = Config.HERETIC_ELITE_DROPS[0]
	var item: StringName = row[0]
	var how_many: int = row[1]
	var dropped: bool = edits.size() == Config.HERETIC_ELITE_DROPS.size() and edits[0].kind == EditLog.Kind.DROP_PUT
	check(dropped and edits[0].drop.item == item and edits[0].drop.count == how_many
		and Aim.feet_cell(Vector2(edits[0].drop.pos)) == Aim.feet_cell(rich.pos), "an elite drops its money where it fell")
	check(edits.size() == 2 and Element.CRYSTALS.has(edits[1].drop.item) and edits[1].drop.count == 1, "R89: and an element crystal")


## Audit 1211 #19: an elite's drops wait for the next step (drops_due) while other writers put theirs down at once (a pickaxe's rocks in
## the same blow, a tree's logs): handed over, they never take the map past Config.MAX_DROPS (the snapshot's cap: a world past it is
## refused by every save and by a joiner). What does not fit is lost and counted, by step() and by take_drops_due (the idle hand-over).
func _check_elite_drops_at_cap() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var none: Array[Player] = []
	while d.drops.size() < Config.MAX_DROPS - 1:
		_put_drop(d)
	var rich: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 5)), HereticSim.PRIEST, true)
	a.hit_heretic(rich, 999)
	var left: int = Config.HERETIC_ELITE_DROPS.size()  # R89: the money and a crystal
	check_eq(a.drops_due.size(), 1, "cap: an elite killed with one place left: its drops wait")
	_put_drop(d)  # another writer's drop, put down at once (Mining.strike in the same blow)
	for e: EditLog.WorldEdit in a.step(none):
		EditLog.apply_to_data(d, e)
	check_eq(d.drops.size(), Config.DROPS_SWEEP_AT, "cap: handed over by step() never past the most, then swept back (R81)")
	check_eq(stat(a, "drops_lost"), left, "cap: the elite's drops that no longer fit are lost, counted")
	check(WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d)) != null, "cap: the map's snapshot still decodes")
	while d.drops.size() < Config.MAX_DROPS - 1:  # R81: full again after the sweep, one place left
		_put_drop(d)
	var second: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 5)), HereticSim.PRIEST, true)
	a.hit_heretic(second, 999)
	_put_drop(d)
	for e2: EditLog.WorldEdit in a.take_drops_due():
		EditLog.apply_to_data(d, e2)
	check(d.drops.size() == Config.MAX_DROPS and stat(a, "drops_lost") == left * 2,
		"cap: the idle hand-over (take_drops_due) keeps it too (%d drops, %d lost)" % [d.drops.size(), stat(a, "drops_lost")])


## One in ELITE_IRON_ONE_IN of the first dungeon's elites leaves an iron ore beside its money and crystal; none above ground, none of the second
## dungeon's (they have silver), and no ordinary one with a crystal on it.
func _check_elite_iron() -> void:
	var none: Array[Player] = []
	for map: int in [Config.MAP_DUNGEON, Config.MAP_SURFACE, Config.MAP_DUNGEON2] as Array[int]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		d.map_id = map
		var a: Arena = kind_arena(d)
		var iron: int = 0
		var with_it: Dictionary[StringName, int] = {}
		var rows: int = 0
		const KILLS: int = 400
		for i: int in KILLS:
			var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 5)), HereticSim.HOUND if map == Config.MAP_DUNGEON2 else HereticSim.PRIEST, true)
			a.hit_heretic(h, 999)
			var left: Array[EditLog.WorldEdit] = a.step(none)
			rows = maxi(rows, left.size())
			var has: bool = left.any(func(e: EditLog.WorldEdit) -> bool: return e.drop.item == &"ore_iron" and e.drop.count == 1)
			iron += int(has)
			for e: EditLog.WorldEdit in left:
				check(absi(e.drop.pos.x / Config.TILE - 12) <= 1, "within reach of where it fell")
				if has and Element.CRYSTALS.has(e.drop.item):
					with_it[e.drop.item] = with_it.get(e.drop.item, 0) + 1
			a.heretics.clear()
		check_eq(iron, a.stat("elite_iron"), "counted")
		if map == Config.MAP_DUNGEON:
			check(absi(iron - KILLS / Config.ELITE_IRON_ONE_IN) <= 24 and with_it.size() == 3 and rows == 3, "one in %d: %d of %d, with every element %s" % [Config.ELITE_IRON_ONE_IN, iron, KILLS, with_it])
			var bearer: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 5)), HereticSim.KNIFE)
			bearer.bearer = true
			for i: int in 40:
				a._drop_elite_reward(bearer)
			check(a.drops_due.size() == 40 and a.stat("elite_iron") == iron, "an ordinary one with a crystal: that alone")
			a.drops_due.clear()
		else:
			check_eq(iron, 0, "map %d: none" % map)


## One stone lying on the map (another writer's drop), at the next free tile.
static func _put_drop(d: WorldData) -> void:
	var n: int = d.drops.size()
	var c: Vector2i = Vector2i(1 + n % (d.size.x - 2), 1 + (n / (d.size.x - 2)) % (d.size.y - 2))
	EditLog.apply_to_data(d, EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), &"stone_a", 1, ItemDB.normalize_grade(&"stone_a"),
		c * Config.TILE + Vector2i(8, 8))))


## 2-4a: an elite killed on the tick the player leaves its map (the blow, then the stairs, before the arena steps again) still drops there.
func _check_drop_left_behind() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if not check(main.player != null and main.travel(Config.MAP_DUNGEON), "the offline game goes down"):
		return
	main.player.local_input = false
	main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	var rich: HereticSim = a.spawn_heretic(main.player.sim_position, HereticSim.PRIEST, true)
	var before: int = a.data.drops.size()
	a.hit_heretic(rich, 999)
	var left: int = Config.HERETIC_ELITE_DROPS.size()
	check(a.take_drops_due().size() == left + a.stat("elite_iron") and a.take_drops_due().is_empty(), "take_drops_due hands a kill's drops over once")
	var second: HereticSim = a.spawn_heretic(main.player.sim_position, HereticSim.PRIEST, true)
	var irons: int = a.stat("elite_iron")
	a.hit_heretic(second, 999)
	left += a.stat("elite_iron") - irons
	main.travel(Config.MAP_SURFACE)
	main._physics_process(1.0 / 60.0)
	check(not a.occupied and a.data.drops.size() == before + left, "an elite killed as the player left still drops (%d)" % (a.data.drops.size() - before))
	main._physics_process(1.0 / 60.0)
	check_eq(a.data.drops.size(), before + left, "once")
	main.get_parent().remove_child(main)
	main.free()


## 2-4a (logging on, a session's host): one fight of every kind (elites too), once recording and once not: the same fight to the last position,
## id and random state. From the recorded events alone (a thing is there from its start's tick on, gone by its end event or, the ground, after
## its time) the bolts, spits, bottles, fires and pools are the arena's after every tick; every event passes the decoder; what a late client
## would be told is what is there.
func _check_logging() -> void:
	var quiet: Array = _fight(false)
	var told: Array = _fight(true)
	check_eq(str(told[0]), str(quiet[0]), "an arena that records fights the same fight")
	var a: Arena = told[1]
	var made: int = stat(a, "bolts") + stat(a, "spits") + stat(a, "bombs") + stat(a, "fires") + stat(a, "pools")
	check(stat(a, "bolts") > 2 and stat(a, "spits") > 3 and stat(a, "bombs") > 1 and stat(a, "fires") > 1 and stat(a, "pools") > 0
		and stat(a, "fires_doused") > 0 and stat(a, "pools_cleansed") > 0 and stat(a, "charge_hits") + stat(a, "charge_walls") > 0,
		"the fight had every one of them (%s)" % a.stats)
	check_eq(told[2], [], "after every tick the events say what lies and flies (%d things)" % made)
	check_eq(told[3], [], "every event passes the decoder, on its own tick")
	var charge_ends: int = told[4]
	check(charge_ends > 0, "a charge's end counts as urgent (attacks_started: the host's batch goes at once)")


## The fight of _check_logging: [its end state, the arena, the ticks on which the events' picture differed, the events refused or off their tick,
## the ticks on which a charge ended without an attack starting and attacks_started said so].
func _fight(logs: bool) -> Array:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	for y: int in range(4, 36):
		C.wall(d, Vector2i(44, y))
	var a: Arena = kind_arena(d)
	a.logging = logs
	var p: Player = player(d, "paladin", C.feet(Vector2i(30, 20)))
	var players: Array[Player] = [p]
	var kinds: Array[StringName] = HereticSim.KINDS
	for i: int in kinds.size() * 2:
		a.spawn_heretic(p.sim_position + Vector2(84.0, 0.0).rotated(TAU * i / (kinds.size() * 2.0)), kinds[i % kinds.size()], i >= kinds.size())
	var there: Dictionary[String, int] = {}  # what the events say is there: name and id -> the last tick of it (-1: until its end event)
	var wrong: Array[int] = []
	var refused: Array[String] = []
	var charge_ends: int = 0
	for t: int in range(1000, 1700):
		a.now = t
		p.vitals.hp = Config.PLAYER_HP_MAX
		if t % 150 == 0:
			a.douse_fires(p.sim_position, 60.0)
			a.cleanse_pools(p.sim_position, 60.0)
		if t == 1400:
			for h: HereticSim in a.heretics:
				if h.kind == HereticSim.BLOATED and h.alive():
					a.hit_heretic(h, 999)
		if t % 200 == 0:
			a.spawn_heretic(p.sim_position + Vector2(-70.0, 0.0), HereticSim.BLOATED)
		var running: int = a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.charging()).size()
		ticks(a, players, 1)
		var started: int = a.heretics.filter(func(h: HereticSim) -> bool:
			return h.state == HereticSim.State.ATTACK and h.state_ticks == 0).size()
		if a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.charging()).size() < running and started == 0:
			charge_ends += 1 if a.attacks_started > 0 else 0
		if not logs:
			continue
		var bytes: PackedByteArray = NetProtocol.encode_shots(d.map_id, a.shot_events)
		if not a.shot_events.is_empty() and not NetProtocol.decode_shots(bytes).ok:
			refused.append("tick %d" % t)
		for e: NetProtocol.ShotEvent in a.shot_events:
			if not NetProtocol.is_foe_event(e.kind):
				continue
			if e.tick != t:
				refused.append("%s at %d says %d" % [e.foe_name(), t, e.tick])
			_note_foe_event(there, e)
		a.shot_events.clear()
		for key: String in there.keys():
			if there[key] >= 0 and t > there[key]:
				there.erase(key)
		if not _same_things(there, a):
			wrong.append(t)
		if t % 50 == 0:
			var late: Dictionary[String, int] = {}
			for e: NetProtocol.ShotEvent in a.foe_snapshot_events(t):
				_note_foe_event(late, e)
			if not _same_things(late, a):
				wrong.append(-t)  # what a late client is told
	var state: Array = [a.rng.state, a.next_id, a._fx_id, p.sim_position]
	for h: HereticSim in a.heretics:
		state.append("%d %s %s %d" % [h.id, h.describe(), h.pos, h.hp])
	return [state, a, wrong, refused, charge_ends]


static func _note_foe_event(there: Dictionary[String, int], e: NetProtocol.ShotEvent) -> void:
	match e.kind:
		NetProtocol.ShotEvent.Kind.FOE_BOLT:
			there["%s%d" % ["spit" if e.sub == NetProtocol.FoeShot.SPIT else "bolt", e.id]] = -1
		NetProtocol.ShotEvent.Kind.FOE_BOLT_END:
			there.erase("spit%d" % e.id)
			there.erase("bolt%d" % e.id)
		NetProtocol.ShotEvent.Kind.FOE_BOMB:
			there["bomb%d" % e.id] = -1
		NetProtocol.ShotEvent.Kind.FOE_BOMB_END:
			there.erase("bomb%d" % e.id)
		NetProtocol.ShotEvent.Kind.GROUND:
			there["%s%d" % ["pool" if e.sub == NetProtocol.Ground.POOL else "fire", e.id]] = e.tick + e.ticks - 2
		NetProtocol.ShotEvent.Kind.GROUND_END:
			there.erase("pool%d" % e.id)
			there.erase("fire%d" % e.id)


static func _same_things(there: Dictionary[String, int], a: Arena) -> bool:
	var n: int = a.bolts.size() + a.spits.size() + a.bombs.size() + a.fires.size() + a.pools.size()
	if there.size() != n:
		return false
	var ok: bool = true
	for b: BossFight.Bolt in a.bolts:
		ok = ok and there.has("bolt%d" % b.id)
	for b: BossFight.Bolt in a.spits:
		ok = ok and there.has("spit%d" % b.id)
	for f: Arena.Flask in a.bombs:
		ok = ok and there.has("bomb%d" % f.id)
	for g: Arena.Fire in a.fires:
		ok = ok and there.has("fire%d" % g.id)
	for g: Arena.Fire in a.pools:
		ok = ok and there.has("pool%d" % g.id)
	return ok


## `p`, in silver, stands in a pool on the map shown, and one pulse has hurt him, while no camera was on him. Its sound and two bits at the first he
## is seen to take, once for as long as he stands in them; on a guest's machine too, where the pulse looks like a poison's tick.
func _check_stood(feel: Feel, p: Player) -> void:
	var none: int = feel.played.get(&"stood", 0)
	check_eq(none, 0, "another's silver armour: nothing said")
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	var bits: Callable = func() -> int: return feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Shard).size()
	var pulse: Callable = func(poison: bool) -> Array[int]:
		var were: int = bits.call()
		feel._frame = -1
		p.vitals.hp -= 1
		Feel.player_hp(p, p.vitals.hp + 1, poison, false)
		var now: int = bits.call()
		return [feel.played.get(&"stood", 0), now - were] as Array[int]
	for guest: bool in [false, true] as Array[bool]:
		var who: String = "a guest" if guest else "alone"
		Arena.ground_frame = Engine.get_physics_frames() - (100 if guest else 0)
		Arena.pulsing = not guest
		feel.played.erase(&"stood")
		feel._stood_frame = -Feel.STOOD_FRAMES
		check_eq(pulse.call(true), [1, 2] as Array[int], "%s: it shows that he stands it" % who)
		check_eq(pulse.call(true), [1, 0] as Array[int], "%s: not at every pulse" % who)
		feel._stood_frame -= Feel.STOOD_FRAMES
		check_eq(pulse.call(true), [2, 2] as Array[int], "%s: the next time he is in one" % who)
		feel._stood_frame -= Feel.STOOD_FRAMES
		p.inventory.armor.durability = 0
		check_eq(pulse.call(not guest), [2, 0] as Array[int], "%s: a broken one does nothing" % who)
		p.inventory.armor.durability = Gear.max_durability(&"armor_t2")
		if guest:
			p.vitals.poison_ticks = 60
			check_eq(pulse.call(true), [2, 0] as Array[int], "poison on him: its tick, in a pool or not")
			p.vitals.poison_ticks = 0
	# Through fire: in the third dungeon's coat as he walks, not while he does something (that is his hat's word), nor in silver.
	var a: Arena = HereticKindsView.shown_arena()
	var pools: Array[Arena.Fire] = a.pools
	var fires: Array[Arena.Fire] = a.fires
	var silver: ItemStack = p.inventory.armor
	a.pools = [] as Array[Arena.Fire]
	a._lay_fire(p.sim_position, 4)
	for coat: StringName in [&"armor_t2", &"armor_t3"] as Array[StringName]:
		p.inventory.armor = ItemStack.new(coat, 1, 0)
		for does: bool in [false, true] as Array[bool]:
			p.action_anim = RigData.Anim.BOW if does else -1
			feel.played.erase(&"stood")
			feel._stood_frame = -Feel.STOOD_FRAMES
			check_eq(pulse.call(false), [1, 2] as Array[int] if coat == &"armor_t3" and not does else [0, 0] as Array[int], "%s in a fire, %s" % [coat, "doing something" if does else "walking"])
	p.action_anim = -1
	p.inventory.armor = silver
	a.pools = pools
	a.fires = fires
	Arena.pulsing = false
	cam.target = null
	feel.played.erase(&"player_burn")
	feel.played[&"player_burn"] = 2
	feel.played[&"player_hurt"] = 1


## The pictures: a kind from its own sheet, not tinted, no sign; an elite from its _elite sheet at the same size (R84); the bolts drawn while
## they fly.
func _check_view() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var knife: HereticSim = a.spawn_heretic(C.feet(Vector2i(5, 5)))
	var elite: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 5)), HereticSim.CROSSBOW, true)
	var hk: Heretic = Heretic.new()
	var he: Heretic = Heretic.new()
	_nodes.append(hk)
	_nodes.append(he)
	hk.show_sim(knife)
	he.show_sim(elite)
	check(hk.body.modulate == Color.WHITE and hk.rig.scale.y == 1.0 and not hk.kind_sign.visible, "the knife: not tinted, no sign")
	check(he.body.texture == HereticArt.texture("heretic_crossbow_f01_idle_elite.png") and he.body.modulate == Color.WHITE
		and he.rig.scale.y == 1.0 and not he.kind_sign.visible, "an elite crossbow: its elite sheet (R84: its size the others')")
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, entities)
	var p: Player = player(d, "paladin", elite.pos + Vector2(96, 0))
	var players: Array[Player] = [p]
	ticks(a, players, elite.telegraph() + 2)
	view.sync(players)
	check(view.kinds_view != null and view.kinds_view.bolts.size() == 1, "a bolt in flight is drawn")
	ticks(a, players, 120)
	view.sync(players)
	check(view.kinds_view.bolts.size() == a.bolts.size(), "and gone with it")
	# Playtest night-5: hurt by the fire, a small flicker at the feet in place of the hurt mark over the body. Quality 12-11: told by what hurt
	# him (the arena's own pulse), not where he stands: a blow taken standing in the fire is the hurt mark, and a pool's pulse on the silver
	# armour (no flinch: no hurt ticks) is the flicker with a hurt number, not a poison tick's.
	var feel: Feel = Feel.new()
	root.add_child(feel)
	entities.add_child(p)
	a.heretics.clear()
	a.bolts.clear()
	var fire: Arena.Fire = Arena.Fire.new()
	fire.pos = p.sim_position + Vector2(4, 0)
	fire.radius = HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px")
	fire.ticks = 600
	fire.interval = 30
	fire.damage = 4
	a.fires.append(fire)
	view.sync(players)
	var burning: bool = HereticKindsView.burning_at(p.sim_position)
	check(burning and not HereticKindsView.burning_at(p.sim_position + Vector2(60, 0)), "the view knows the player stands in the fire")
	var hp: int = p.vitals.hp
	ticks(a, players, 1)
	var burns: int = feel.played.get(&"player_burn", 0)
	var hurts: int = feel.played.get(&"player_hurt", 0)
	check(p.vitals.hp < hp and burns == 1 and hurts == 0, "its pulse: the burn flicker (%s)" % feel.played)
	p.teleport(p.sim_position)  # a view sync: it sees the hurt ticks the helper cleared
	p.take_hit(5, true)
	burns = feel.played.get(&"player_burn", 0)
	hurts = feel.played.get(&"player_hurt", 0)
	check(burns == 1 and hurts == 1, "a blow standing in it: the hurt mark (%s)" % feel.played)
	a.fires.clear()
	var pool: Arena.Fire = Arena.Fire.new()
	pool.pos = fire.pos
	pool.radius = fire.radius
	pool.ticks = 600
	pool.interval = 30
	pool.damage = 4
	a.pools.append(pool)
	p.gear_on = true
	p.inventory.wear(ItemStack.new(&"armor_t2", 1, ItemDB.Grade.NONE))
	p.vitals.hurt_ticks = 0
	p.vitals.invuln_ticks = 0
	hp = p.vitals.hp
	ticks(a, players, 1)
	var said: Feel.Number = null
	for n: Node in feel.get_children():
		if n is Feel.Number:
			said = n as Feel.Number
	burns = feel.played.get(&"player_burn", 0)
	hurts = feel.played.get(&"player_hurt", 0)
	check(p.vitals.hp < hp and burns == 2 and hurts == 1, "a pool's pulse on the "
		+ "silver armour: the flicker (%s)" % feel.played)
	check(said != null and said.tone == Feel.Tone.HURT, "and a hurt number, not the poison's")
	_check_stood(feel, p)
	# A client's arenas are mirrors that never pulse: there the feet still tell it, as before. In silver a pool's comes as a poison's tick does (no flinch).
	Arena.ground_frame = Engine.get_physics_frames() - 100
	p.vitals.hp -= 1
	Feel.player_hp(p, p.vitals.hp + 1, false, false)
	burns = feel.played.get(&"player_burn", 0)
	check(burns == 3, "a client: hurt standing in a pool, the flicker")
	p.teleport(p.sim_position + Vector2(60, 0))
	p.vitals.hp -= 1
	Feel.player_hp(p, p.vitals.hp + 1, false, false)
	hurts = feel.played.get(&"player_hurt", 0)
	check(hurts == 2, "hurt elsewhere: the hurt mark as before")
	feel._frame = -1
	Feel.near_miss(p)
	var word: Feel.Number = feel.get_child(-1) as Feel.Number
	var passed: int = feel.played.get(&"near_miss", 0)
	check(passed == 1 and word != null and word.text == NamesKo.NEAR_MISS, "a blow dashed through: a spark and a word")
	# Nothing says who struck: the whole star over the middle, the same every time (it chose a side by lot).
	feel._frame = -1  # as on a new frame (the effects this one started would leave no room)
	p.vitals.hp -= 1
	Feel.player_hp(p, p.vitals.hp + 1, false, false)
	var mark: Feel.Struck = feel.get_child(-1) as Feel.Struck
	check(mark != null and mark.side == Vector2i.ZERO and not mark.oath and mark.start == (p.sim_position - Vector2(0, Feel.BODY_UP)).round()
		and mark.region_rect.size == Feel.STAR.get_size() / Vector2(Feel.SPARK_GRID), "from no side: the whole star over the middle")
	view.clear()
	check(view.kinds_view == null, "cleared")


## A heretic of `k` (an elite with `is_elite`) in state `st`, `t` ticks into it.
static func posed(k: StringName, is_elite: bool, st: int, t: int) -> HereticSim:
	var h: HereticSim = HereticSim.new()
	h.make(k, is_elite)
	h.state = st
	h.state_ticks = t
	return h


## The sheets of those who live in a dungeon are read as its view is made, not as the first of them is drawn.
func _check_read_ahead() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var d: WorldData = C.open_world()
		d.map_id = map
		var a: Arena = kind_arena(d)
		var on: Node2D = Node2D.new()
		add_node(on)
		var view: CombatView = CombatView.new()
		on.add_child(view)
		HereticArt._textures.clear()
		HereticArt._glows.clear()
		view.setup(a, on)
		var sheets: int = HereticArt._textures.size()
		var glows: int = HereticArt._glows.size()
		check(sheets >= 30, "map %d: %d sheets read ahead" % [map, sheets])
		for i: int in 60:
			var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(5 + i % 20, 5)), a.roll_kind(i), i % 2 == 0)
			for anim: String in ["idle", "walk", "hurt", "death", HereticArt.ATTACK_ANIM[h.kind]]:
				var row: Dictionary = HereticArt.anim_row(h.kind, anim)
				HereticArt.texture(HereticArt.file_of(row, h.elite))
				HereticArt.glow(HereticArt.file_of(row, h.elite), HereticArt.text(row, "emissive"))
		check_eq([HereticArt._textures.size(), HereticArt._glows.size()], [sheets, glows], "map %d: none is left to read when they come" % map)


## The knife heretic's eye colour in its f01 sheets (RGB): two px from the south, one from the east, none from the north.
const KNIFE_EYE: int = 0x8a5fb0


## 2-3: each kind is drawn from its f01 sheets (HereticArt, heretics_f01.json) with the sim's phases on the sheet's columns.
func _check_kind_art() -> void:
	var kinds: Dictionary = HereticArt.manifest().get("kinds", {})
	check_eq(kinds.size(), 8, "the manifests have the five kinds (R75: and the corrupted)")
	for k: StringName in Config.HERETIC_KINDS:
		var anims: Dictionary = HereticArt.anim_row(k, "idle" if k == HereticSim.ROOT else "walk")  # R75: a root never walks
		check(not anims.is_empty() and not HereticArt.anim_row(k, HereticArt.ATTACK_ANIM[k]).is_empty(), "%s: its walk and attack" % k)
		var entry: Dictionary = kinds.get(String(k), {})
		var all: Dictionary = entry.get("anims", {})
		for an: String in all:
			var r: Dictionary = all[an]
			var cell: int = HereticArt.num(r, "cell")
			for e: bool in [false, true]:
				var tex: Texture2D = HereticArt.texture(HereticArt.file_of(r, e))
				check(tex != null and Vector2i(tex.get_size()) == Vector2i(cell * HereticArt.num(r, "columns"), cell * 3),
					"%s %s%s: the sheet loads at its layout" % [k, an, " elite" if e else ""])
	for fx: String in ["bolt", "flask", "burn", "heal", "shield", "pool", "pool_big", "spit", "spit_hit"]:
		check(HereticArt.texture(HereticArt.text(HereticArt.fx_row(fx), "file")) != null, "fx %s loads" % fx)
	var at: int = Config.HERETIC_ATTACK_FRAME_TICKS
	# The attacks: the telegraph before the key (a hold looping while it aims), the key on the sim's act tick, then on.
	var tel: int = HereticSim.kind_num(HereticSim.KNIFE, "telegraph")
	check_eq(HereticArt.pose(posed(HereticSim.KNIFE, false, HereticSim.State.ATTACK, 0)), ["attack", 1], "knife: the swing starts")
	check_eq(HereticArt.pose(posed(HereticSim.KNIFE, false, HereticSim.State.ATTACK, tel - 1)), ["attack", 3], "knife: the wind-up held")
	check_eq(HereticArt.pose(posed(HereticSim.KNIFE, false, HereticSim.State.ATTACK, tel)), ["attack", 4], "knife: the hit column on the hit")
	check_eq(HereticArt.pose(posed(HereticSim.KNIFE, false, HereticSim.State.ATTACK, tel + at * 20)), ["attack", 8], "knife: to the last")
	tel = HereticSim.kind_num(HereticSim.CROSSBOW, "telegraph")
	var aim: Array = HereticArt.pose(posed(HereticSim.CROSSBOW, false, HereticSim.State.ATTACK, tel - 1))
	var aim_col: int = aim[1]
	var aim_name: String = aim[0]
	check(aim_name == "attack" and (aim_col == 3 or aim_col == 4), "crossbow: the aim holds columns 3-4 (%s)" % [aim])
	check_eq(HereticArt.pose(posed(HereticSim.CROSSBOW, false, HereticSim.State.ATTACK, tel)), ["attack", 5], "crossbow: release on the shot")
	var gap: int = HereticSim.kind_num(HereticSim.CROSSBOW, "elite_gap")
	check_eq(HereticArt.pose(posed(HereticSim.CROSSBOW, true, HereticSim.State.ATTACK, tel + gap)), ["attack", 5],
		"an elite crossbow's next bolt: the release again")
	tel = HereticSim.kind_num(HereticSim.FIREBOMB, "telegraph")
	check_eq(HereticArt.pose(posed(HereticSim.FIREBOMB, false, HereticSim.State.ATTACK, tel - 1)), ["throw", 3], "firebomb: the wind-up")
	check_eq(HereticArt.pose(posed(HereticSim.FIREBOMB, false, HereticSim.State.ATTACK, tel)), ["throw", 4], "firebomb: release on the throw")
	tel = HereticSim.kind_num(HereticSim.FLAGELLANT, "telegraph")
	check_eq(HereticArt.pose(posed(HereticSim.FLAGELLANT, false, HereticSim.State.ATTACK, tel - 1)), ["windup", 5], "flagellant: crouched")
	check_eq(HereticArt.pose(posed(HereticSim.FLAGELLANT, false, HereticSim.State.ATTACK, tel)), ["windup", 5], "flagellant: the dash")
	var run: Array = HereticArt.pose(posed(HereticSim.FLAGELLANT, false, HereticSim.State.ATTACK, tel + 7))
	var run_col: int = run[1]
	var run_name: String = run[0]
	check(run_name == "charge" and run_col >= 1 and run_col <= 6, "flagellant: the charge loop (%s)" % [run])
	var dazed: HereticSim = posed(HereticSim.FLAGELLANT, false, HereticSim.State.CHASE, 0)
	dazed.stun_ticks = 20
	var stun: Array = HereticArt.pose(dazed)
	var stun_col: int = stun[1]
	var stun_name: String = stun[0]
	check(stun_name == "stun" and stun_col >= 0 and stun_col <= 3, "flagellant: stunned, the stun loop (%s)" % [stun])
	dazed.kind = HereticSim.PRIEST
	check_eq(HereticArt.pose(dazed), ["hurt", Config.SKILL_STUN_FRAME], "another kind stunned: the hurt pose held")
	tel = HereticSim.kind_num(HereticSim.PRIEST, "telegraph")
	check_eq(HereticArt.pose(posed(HereticSim.PRIEST, false, HereticSim.State.ATTACK, tel)), ["cast", 4], "priest: the cast on the cast")
	check_eq(HereticArt.pose(posed(HereticSim.PRIEST, false, HereticSim.State.DEAD, 0))[0], "death", "dead: the death")
	# The view: the kind's sheet (an elite's _elite one, no tint), the firebomb's glow, the shield and heal pictures.
	var fb: Heretic = Heretic.new()
	_nodes.append(fb)
	var bomber: HereticSim = posed(HereticSim.FIREBOMB, true, HereticSim.State.IDLE, 0)
	fb.show_sim(bomber)
	var idle: Dictionary = HereticArt.anim_row(HereticSim.FIREBOMB, "idle")
	check(fb.body.texture == HereticArt.texture(HereticArt.text(idle, "elite")) and fb.body.modulate == Color.WHITE
		and is_equal_approx(fb.rig.scale.y, Heretic.ELITE_SCALE) and not fb.kind_sign.visible, "an elite firebomb from its _elite sheet")
	check(fb.glow.visible and fb.glow.region_rect == fb.body.region_rect, "its flask's glow drawn unshaded over it")
	var pr: Heretic = Heretic.new()
	_nodes.append(pr)
	var priest: HereticSim = posed(HereticSim.PRIEST, false, HereticSim.State.IDLE, 0)
	priest.shield = 5
	priest.shield_ticks = 30
	priest.heal_ticks = 10
	pr.show_sim(priest)
	check(pr.body.texture == HereticArt.texture("heretic_priest_f01_idle.png") and not pr.glow.visible, "a priest's own sheet")
	check(pr.shield_fx.visible and pr.heal_fx.visible, "its shield and heal pictures")
	priest.shield = 0
	priest.heal_ticks = 0
	pr.show_sim(priest)
	check(not pr.shield_fx.visible and not pr.heal_fx.visible, "gone when they end")
	# Playtest night-3: through the telegraph (R70 night) the knife's raised blade and the priest's raised staff glow unshaded like the flask,
	# an elite's too (one mask for both sheets); at rest nothing of them glows.
	for k: StringName in [HereticSim.KNIFE, HereticSim.PRIEST]:
		for is_elite: bool in [false, true]:
			var hv: Heretic = Heretic.new()
			_nodes.append(hv)
			var sim: HereticSim = posed(k, is_elite, HereticSim.State.ATTACK, 0)
			sim.state_ticks = sim.telegraph() - 1
			hv.show_sim(sim)
			var lit: int = 0
			if hv.glow.visible and hv.glow.texture != null:
				var img: Image = hv.glow.texture.get_image()
				var r: Rect2i = Rect2i(hv.glow.region_rect)
				for y: int in range(r.position.y, r.end.y):
					for x: int in range(r.position.x, r.end.x):
						if img.get_pixel(x, y).a > 0.5:
							lit += 1
			check(hv.glow.visible and hv.glow.region_rect == hv.body.region_rect and lit >= 4,
				"night-3: a %s%s's wind-up glows (%d px)" % [k, " elite" if is_elite else "", lit])
			sim.state = HereticSim.State.IDLE
			sim.state_ticks = 0
			hv.show_sim(sim)
			check(not hv.glow.visible, "night-3: and nothing of it glows at rest (%s)" % k)
	# Art pass 12-11: the knife's wind-up (columns 1-2 = the held column with its arm and blade lowered) moves only the arm and blade:
	# every column keeps the eyes of its walk frame (column 0), plain and elite (moving the hood too covered the south eyes).
	var knife: Dictionary = HereticArt.anim_row(HereticSim.KNIFE, "attack")
	var kc: int = HereticArt.num(knife, "cell")
	for is_elite: bool in [false, true]:
		var sheet: Image = HereticArt.texture(HereticArt.file_of(knife, is_elite)).get_image()
		for row: int in 3:
			var eyes: Array[int] = []
			for col: int in HereticArt.num(knife, "columns"):
				var n: int = 0
				for y: int in range(row * kc, row * kc + kc):
					for x: int in range(col * kc, col * kc + kc):
						var c: Color = sheet.get_pixel(x, y)
						if c.a > 0.5 and c.to_rgba32() >> 8 == KNIFE_EYE:
							n += 1
				eyes.append(n)
			check(eyes.count(eyes[0]) == eyes.size(), "knife attack%s row %d: every column has the walk frame's eyes %s" % [" elite" if is_elite else "", row, eyes])
	# A crossbow's bolts in flight are the fx_bolt picture.
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = kind_arena(d)
	var p: Player = player(d, "paladin", C.feet(Vector2i(20, 10)))
	var players: Array[Player] = [p]
	var i: int = 0
	for k: StringName in Config.HERETIC_KINDS:
		a.spawn_heretic(C.feet(Vector2i(14 + i * 3, 6)), k, i % 2 == 1)
		i += 1
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, entities)
	var bolts_seen: int = 0
	var bolts_fx: int = 0
	for t: int in 240:
		ticks(a, players, 1)
		view.sync(players)
		for n: Node2D in view.kinds_view.bolts.values():
			bolts_seen += 1
			if (n.get_node(^"Sprite") as Sprite2D).texture == HereticArt.texture("fx_bolt_f01.png"):
				bolts_fx += 1
	check(bolts_seen > 0 and bolts_fx == bolts_seen, "a bolt is the fx_bolt picture (%d/%d)" % [bolts_fx, bolts_seen])
	view.clear()


## A hound's pictures of coming down and going up look to the right: turned round while it heads or bites to the left (Heretic.SIDELONG).
func _check_hound_turns() -> void:
	var h: HereticSim = HereticSim.new()
	while Heretic.waits_left(h):
		h.id += 1
	h.make(HereticSim.HOUND, false)
	h.facing = RigData.Dir.SOUTH
	h.state = HereticSim.State.CHASE
	var view: Heretic = Heretic.new()
	_nodes.append(view)
	check(not _looks_left(view, h, Vector2.ZERO), "a hound comes looking right, as it is drawn")
	check(not _looks_left(view, h, Vector2(-Heretic.TURN_PX + 1.0, 4.0)), "a step aside turns nobody")
	check(_looks_left(view, h, Vector2(-1.0, 4.0)), "heading left and down it looks left")
	check(_looks_left(view, h, Vector2(0.0, 9.0)), "and still straight down")
	check(not _looks_left(view, h, Vector2(Heretic.TURN_PX, 0.0)), "back to the right it turns again")
	h.state = HereticSim.State.ATTACK
	h.attack_dir = Vector2(-0.5, 0.86)
	check(_looks_left(view, h, Vector2.ZERO), "it bites the way it looks")
	h.state = HereticSim.State.HURT
	check(_looks_left(view, h, Vector2(20.0, 0.0)), "thrown back it does not turn")
	h.state = HereticSim.State.CHASE
	h.stun_ticks = 30
	check(_looks_left(view, h, Vector2(20.0, 0.0)), "nor stunned")
	h.stun_ticks = 0
	h.lunged = true
	h.cooldown = h.cooldown_ticks()
	check(h.rest_left() > 0 and _looks_left(view, h, Vector2(20.0, 0.0)), "nor while it rests from its leap")
	h.lunged = false
	check(Embers3D.place(view) == Vector2(-Embers3D.HEAD.x, -Embers3D.HEAD.y), "the red of a coal is on its head: %s" % Embers3D.place(view))
	h.facing = RigData.Dir.EAST
	check(not _looks_left(view, h, Vector2.ZERO), "facing east: as drawn")
	h.facing = RigData.Dir.NORTH
	check(not _looks_left(view, h, Vector2.ZERO), "and up from there")
	h.facing = RigData.Dir.SOUTH
	for apart: int in [1, 2] as Array[int]:
		var left: int = 0
		for i: int in 20:
			h.id = 100 + i * apart
			left += int(_looks_left(view, h, Vector2.ZERO))
		check(left >= 5 and left <= 15, "ids %d apart: %d of 20 wait looking left" % [apart, left])
	var knife: HereticSim = HereticSim.new()
	knife.id = 5
	var plain: Heretic = Heretic.new()
	_nodes.append(plain)
	plain.show_sim(knife)
	check(plain.rig.scale.x > 0.0, "one drawn from the front is never turned")


static func _looks_left(view: Heretic, h: HereticSim, by: Vector2) -> bool:
	h.pos += by
	view.show_sim(h)
	return view.rig.scale.x < 0.0


## perf [5]: a heretic's view that skips a show when nothing it draws changed looks, tick for tick of a fight of every kind (elites, shields,
## heals, stuns, poison, bursting bodies), like one that sets everything every tick (its kept state forgotten before each show).
func _check_kept_views() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var a: Arena = kind_arena(d)
	var p: Player = player(d, "paladin", C.feet(Vector2i(30, 20)))
	var players: Array[Player] = [p]
	var kinds: Array[StringName] = HereticSim.KINDS
	for i: int in kinds.size() * 2:
		a.spawn_heretic(p.sim_position + Vector2(84.0, 0.0).rotated(TAU * i / (kinds.size() * 2.0)), kinds[i % kinds.size()], i >= kinds.size())
	var kept: Dictionary[int, Heretic] = {}
	var full: Dictionary[int, Heretic] = {}
	var skipped: int = 0
	var shows: int = 0
	var wrong: int = 0
	for t: int in range(1000, 1500):
		a.now = t
		p.vitals.hp = Config.PLAYER_HP_MAX
		if t % 40 == 0:
			for h: HereticSim in a.heretics:
				if h.alive():
					h.poison_ticks = 30 if t % 80 == 0 else 0
					h.stun_ticks = 20 if t % 120 == 0 else h.stun_ticks
					h.flash_ticks = 3
					a.hit_heretic(h, 2)
					break
		ticks(a, players, 1)
		for h: HereticSim in a.heretics:
			if not kept.has(h.id):
				kept[h.id] = Heretic.new()
				full[h.id] = Heretic.new()
			var k: Heretic = kept[h.id]
			var f: Heretic = full[h.id]
			var before: Vector2 = k.position
			var key_was: int = k._shown_key
			k.show_sim(h)
			f._shown_key = -1
			f.show_sim(h)
			shows += 1
			if k._shown_key == key_was and k.position == before:
				skipped += 1
			if _picture(k) != _picture(f) and wrong < 3:
				wrong += 1
				fail("perf [5] tick %d heretic %d (%s): kept %s, full %s" % [t, h.id, h.kind, _picture(k),
					_picture(f)])
	check(skipped > 0 and skipped < shows, "perf [5] some shows skipped (%d of %d), not all" % [skipped, shows])
	for n: Heretic in kept.values() + full.values():
		n.free()


static func _picture(n: Heretic) -> Array:
	return [n.position, n.body.texture, n.body.region_rect, n.body.position, n.body.modulate, n.rig.scale, n.glow.visible, n.glow.texture,
		n.glow.region_rect, n.bar.visible, n.hp_ratio, n.marks.shown, n.marks.position, n.kind_sign.visible, n.shield_fx.visible,
		n.heal_fx.visible, n.stun_stars.visible, n.stun_stars.region_rect, n.anim, n.fable_anim, n.fable_column, n.kind, n.elite]
