extends "res://tests/base_test.gd"
## The surface's weather (world/weather.gd): the same for the same seed, day and hour, of every kind over the days, never a jump, the first morning
## clear; in a session host and guest work out the same one from the hour the host told; rain waters the crops and nothing else (Farm.rain).

const DAYS: int = 60


func run() -> Array[String]:
	_check_days()
	_check_smooth()
	_check_session()
	_check_farm()
	_check_options()
	return failures


func _check_days() -> void:
	var seen: Dictionary[int, int] = {}
	var unlike: int = 0
	for day: int in range(1, DAYS + 1):
		for slot: int in Weather.SLOTS:
			var k: int = Weather.kind_of(1, day, slot)
			seen[k] = seen.get(k, 0) + 1
			unlike += 1 if k != Weather.kind_of(2, day, slot) else 0
	for k: int in Weather.Kind.values():
		var times: int = seen.get(k, 0)
		check(times >= DAYS * Weather.SLOTS / 20, "%s comes now and then in %d days: %s" % [Weather.NAMES[k], DAYS, seen])
	check(seen[Weather.Kind.CLEAR] > DAYS * Weather.SLOTS / 4, "and it is often clear: %s" % seen)
	check(unlike > DAYS, "another world has other weather (%d spells unlike)" % unlike)
	for s: int in 40:
		check_eq(Weather.kind_of(s, 1, 0), Weather.Kind.CLEAR, "the first morning of world %d is clear" % s)


## No machine sees it jump: from tick to tick it changes by no more than a step of its ramp, over the days' ends too.
func _check_smooth() -> void:
	var was: Weather = Weather.at(5, 1, 0)
	var most: float = 0.0
	var stride: int = 30
	var top: float = 0.0
	for day: int in range(1, 7):
		for t: int in range(0, DayClock.cycle(), stride):
			var w: Weather = Weather.at(5, day, t)
			most = maxf(most, maxf(absf(w.rain - was.rain), maxf(absf(w.fog - was.fog), maxf(absf(w.wind - was.wind), absf(w.damp - was.damp)))))
			top = maxf(top, maxf(w.rain, maxf(w.fog, w.wind)))
			check(w.damp >= w.rain, "wet while it rains (day %d tick %d)" % [day, t])
			was = w
	check(most <= stride / float(Weather.RAMP_TICKS) + 0.001, "it comes and goes slowly (a step of %.3f)" % most)
	check_eq(top, 1.0, "and is there in full for a while")


## The host asks with its own clock and tick, a guest with the hour it was told at some tick before: the same day, however the session began.
## A guest's day (SessionClient.day_at) is the host's (WorldProgress.pass_time) at every tick, however old the hour he goes by; and so its sky is.
func _check_session() -> void:
	var cycle: int = DayClock.cycle()
	for began: int in [0, 1, 20000, cycle - 1]:
		var host: WorldProgress = WorldProgress.new()
		host.day = 7
		var clock: int = began
		var told: Array[NetProtocol.WorldState] = []
		var wrong: int = 0
		for now: int in cycle * 2 + 2:
			if now % 9000 == 0:
				var w: NetProtocol.WorldState = NetProtocol.WorldState.new()
				w.day = host.day
				w.clock = clock
				w.tick = now
				told.append(w)
			for w: NetProtocol.WorldState in told.slice(-3):
				wrong += int(SessionClient.day_at(w, now) != host.day)
			var next: int = (clock + 1) % cycle
			host.pass_time(clock, next)
			clock = next
		check(wrong == 0 and host.day >= 9, "the guest's day is the host's, from an hour told up to two messages ago (began at %d: %d wrong, day %d)" % [began, wrong, host.day])
	var still: NetProtocol.WorldState = NetProtocol.WorldState.new()
	still.day = 3
	still.clock = cycle - 1
	still.pinned = true
	check_eq(SessionClient.day_at(still, cycle * 4), 3, "a clock that stands still brings no day")
	still.pinned = false
	still.day = WorldProgress.DAY_MAX
	check_eq(SessionClient.day_at(still, cycle * 4), WorldProgress.DAY_MAX, "nor is there one after the last")


func _check_farm() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var zone: SafeZone = SafeZone.for_world(d)
	var cells: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if cells.size() < 3 and Farming.till_refusal(d, Vector2(c * Config.TILE) + Vector2(8, 24), c).is_empty() and Farming.withers_at(d, c, zone).is_empty():
				cells.append(c)
	if not check(cells.size() == 3, "three places for a field"):
		return
	for c: Vector2i in cells:
		d.set_value(WorldData.Layer.FLOOR, c, Terrain.SOIL)
	d.set_value(WorldData.Layer.VEGETATION, cells[0], Farming.Field.new(1, 0).value())
	d.set_value(WorldData.Layer.VEGETATION, cells[1], Farming.Field.new(1, 0, true).value())
	var farm: Farm = Farm.new(d)
	farm.plots[d.index_of(cells[1])].water_left = 5
	farm.rain = true
	var edits: Array[EditLog.WorldEdit] = farm.step()
	check_eq(edits.size(), 1, "the dry crop got wet, the wet one stayed, the bare soil has nothing to water")
	for e: EditLog.WorldEdit in edits:
		d.set_value(WorldData.Layer.VEGETATION, e.cell, e.value)
	check(Farming.field_at(d, cells[0]).wet, "it is wet in the world")
	check_eq(farm.stat("rained"), 1, "counted")
	for i: int in 200:
		check(farm.step().is_empty(), "in the rain nothing dries")
	check(farm.plots[d.index_of(cells[0])].progress > 190, "and it grows")
	farm.rain = false
	var dried: int = 0
	for i: int in Config.WATER_TICKS + 2:
		for e: EditLog.WorldEdit in farm.step():
			d.set_value(WorldData.Layer.VEGETATION, e.cell, e.value)
			dried += 1 if not Farming.Field.of(e.value).wet else 0
	check_eq(dried, 2, "after the rain both dry as from the can")


func _check_options() -> void:
	check_eq(CliOptions.parse(PackedStringArray(["--weather=rain"])).weather, int(Weather.Kind.RAIN), "--weather=rain")
	check_eq(CliOptions.parse(PackedStringArray([])).weather, -1, "without it the world's own")
	check(not CliOptions.parse(PackedStringArray(["--weather=snow"])).errors.is_empty(), "no such weather")
	for k: int in Weather.Kind.values():
		check_eq(Weather.of(k).kind(), k, "--weather=%s is that" % Weather.NAMES[k])
	check(Weather.of(Weather.Kind.RAIN).waters() and not Weather.of(Weather.Kind.FOG).waters(), "only rain waters")
