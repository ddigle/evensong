extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §3.1 and §9 R70; offline first): the surface's day and night (DayClock, its light, its flags), the heretic kinds,
## the night's spawns and the elites. A session's host keeps them off (Arena.kinds_on false: test_boss_keeps' digests and the net tests
## stay as they were).


func run() -> Array[String]:
	_check_clock()
	_check_flags()
	await _check_daylight()
	return failures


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

