extends "res://tests/base_test.gd"
## The request that comes at midday (VillagerTalk.late, Visit.waits): who has it on which day and for what, that nobody and nothing speaks of it before, and
## that it is asked for like any other from then on.

const SEEDS: Array[int] = [1, 3, 5, 8, 11, 20]


func run() -> Array[String]:
	_check_who()
	_check_quiet()
	await _check_game()
	return failures


## None while the farmer lives there alone; then on most days one, of things near at hand, each in turn.
func _check_who() -> void:
	for tier: int in [1, 2]:
		var had: Dictionary[StringName, int] = {}
		var none: int = 0
		for world_seed: int in SEEDS:
			for day: int in range(1, 41):
				check(VillagerTalk.late(world_seed, day, 0).is_empty(), "nobody waits while there is one")
				var id: StringName = VillagerTalk.late(world_seed, day, tier)
				if id.is_empty():
					none += 1
					continue
				had[id] = had.get(id, 0) + 1
				check(VillagerTalk.LATE_ITEMS.has(VillagerTalk.request(id, world_seed, day, tier).item), "seed %d, day %d: near at hand" % [world_seed, day])
		var days: int = SEEDS.size() * 40
		check(none < days / 6, "tier %d: on most days there is one (%d of %d without)" % [tier, none, days])
		check(had.size() == 2 + tier and had.values().all(func(n: int) -> bool: return n > days / 10), "tier %d: all of them in turn: %s" % [tier, had])


## Before midday it wants nothing and is not said to be served; the table read in the morning tells of the others only; from then on it asks as they do.
func _check_quiet() -> void:
	var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	var p: WorldProgress = d.progress
	p.altar_tier = 1
	p.day_tier = 1
	p.day = 8
	while VillagerTalk.late(3, p.day, 1).is_empty():
		p.day += 1
	var id: StringName = VillagerTalk.late(3, p.day, 1)
	check(VillagerTalk.late(3, p.day, 1, d).is_empty(), "with the houses not up the farmer is alone: he does not wait")
	for e: EditLog.WorldEdit in Village.raise_edits(d, 1):
		EditLog.apply_to_data(d, e)
	check_eq(VillagerTalk.late(3, p.day, 1, d), id, "with them up it is the same one on every machine")
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(3, true, d)
	check(v.open_request(id, p) != null, "without a clock everybody asks")
	check(not v.turns_midday(600, p) and v.waits(id, p) and v.open_request(id, p) == null, "in the morning %s wants nothing yet" % id)
	for other: StringName in [&"farmer", &"innkeeper", &"smith"] as Array[StringName]:
		check(other == id or v.open_request(other, p) != null, "%s asks from the dawn on" % other)
	for i: int in 3:
		var said: VillagerTalk.Reply = v.talk(id, p, Inventory.new(), DayClock.Phase.DAY)
		check(not said.text.is_empty() and not v.told(id, p), "spoken to it has something else to say: %s" % said.text)
	v._told[id] = p.day
	check(not v.waits(id, p) and v.open_request(id, p) != null, "what it told it does not take back")
	v._told.erase(id)
	v.read_all(p)
	check(not v.told(id, p) and v._told.size() == 2, "the table tells of the two others, not of it")
	check_eq(v.errands(p).filter(func(e: VillagerTalk.Errand) -> bool: return e.who.has(id)).size(), 0, "nothing to bring it")
	check(not v.turns_midday(VillagerTalk.LATE_AT - 1, p), "not yet")
	check(v.turns_midday(VillagerTalk.LATE_AT, p) and v.late == id, "at midday it has thought of it")
	check(not v.turns_midday(VillagerTalk.LATE_AT + 1, p) and not v.waits(id, p) and v.open_request(id, p) != null, "once, and it asks from then on")
	var asked: VillagerTalk.Reply = v.talk(id, p, Inventory.new(), DayClock.Phase.DAY)
	check(v.told(id, p) and asked.text == v.asks(id, v.open_request(id, p)), "and says so when spoken to")
	p.serve(id)
	v.ticks = 600
	check(not v.waits(id, p), "served is served")


## In the game: the row under the next step's line does not name it in the morning; at midday it does, and it calls to him again though it said hello.
func _check_game() -> void:
	var was: int = Village.new_kind
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--test-altar-tier=1", "--time=9000"])))
	await await_frames(3)
	main.set_physics_process(false)
	var p: WorldProgress = main.world_progress()
	main.raise_village(true)
	p.day_tier = 1
	p.day = 8
	while VillagerTalk.late(main.world.data.world_seed, p.day, 1, main.world.data).is_empty():
		p.day += 1
	var id: StringName = VillagerTalk.late(main.world.data.world_seed, p.day, 1, main.world.data)
	main.step_folk()
	main.hello.met(id, main.visit.today)
	for other: StringName in VillagerTalk.IDS:
		if other != id:
			main.visit._told[other] = p.day
	var there: Callable = func(_who: StringName) -> bool: return true
	check_eq(main.visit.calls(p, there, false), &"", "%s is not named in the morning" % id)
	check(main.hello._met.has(id), "setup: it said hello")
	main.day_clock.set_ticks(VillagerTalk.LATE_AT)
	main.step_folk()
	check_eq(main.visit.calls(p, there, false), id, "at midday it is")
	check(not main.hello._met.has(id), "and it will call to him")
	main.get_parent().remove_child(main)
	main.free()
	Village.new_kind = was
