extends "res://tests/base_test.gd"
## The evening after the last raise (world/last_evening.gd): which evening it is, over a save and when it has been; the pot with and without the crystal; in the
## game alone the dance, the two notes, and none in a world that may go higher.

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")


func run() -> Array[String]:
	_check_day()
	_check_pot()
	await _check_main()
	return failures


func _world(day: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 2
	d.progress.day_tier = 2
	d.progress.day = day
	NewWorldsTest.put(d, Village.raise_edits(d, 2))
	return d


func _check_day() -> void:
	var wet: int = 0
	var d: WorldData = _world(1)
	for day: int in [1, 7, 30, 249, 250, 251, 499, 700] + range(40, 70):
		for ticks: int in [9000, Feast.TOLD_AT] as Array[int]:
			d.progress = WorldProgress.new()
			d.progress.day = day
			check(LastEvening.day(d) == -1 and not LastEvening.on(d), "no raise, no such evening")
			LastEvening.begin(d, ticks)
			var want: int = day if ticks < Feast.TOLD_AT else day + 1
			while not Feast.clear(d.world_seed, want):
				want += 1
				wet += 1
			check_eq(LastEvening.day(d), want, "raised on day %d at %d: the first clear evening" % [day, ticks])
			check(d.progress.tale(LastEvening.KEY) in range(1, 256), "a byte in the file")
			while d.progress.day < want:
				check(not LastEvening.on(d), "not before it")
				d.progress.pass_time(DayClock.cycle() - 1, 0)
				LastEvening.forget(d)
			check(LastEvening.on(d), "day %d: it is today" % want)
			d.progress.pass_time(DayClock.cycle() - 1, 0)
			check(not LastEvening.on(d), "and has been")
			LastEvening.forget(d)
			check(not d.progress.tales.has(LastEvening.KEY), "forgotten")
	check(wet > 0, "setup: some had to wait for the weather")


	var bare: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.NONE)
	bare.progress = WorldProgress.new()
	LastEvening.begin(bare, 9000)
	check(LastEvening.day(bare) == -1 and bare.progress.tales.is_empty(), "where nobody lives nobody comes")


func _check_pot() -> void:
	var day: int = 1
	while not Feast.clear(5, day):
		day += 1
	var d: WorldData = _world(day)
	check(not EveningPot.hangs(d, EveningPot.FROM), "setup: nobody served, no pot")
	LastEvening.begin(d, 9000)
	check(EveningPot.hangs(d, EveningPot.FROM) and not EveningPot.hangs(d, EveningPot.FROM - 1), "it hangs that dusk")
	check(EveningPot.gift(d, EveningPot.FROM).is_empty() and not d.progress.marked(WorldProgress.MARK_POT), "no crystal by it")
	for id: StringName in VillagerTalk.IDS:
		d.progress.serve(id)
	check_eq(EveningPot.gift(d, EveningPot.FROM + 9).size(), 1, "but for who served them all, were it after the dusk began")


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	main.day_clock.pinned = false
	main.day_clock.set_ticks(9000)
	p.altar_tier = 2
	p.day_tier = 2
	main.raise_village(true)
	var day: int = 1
	while not Feast.clear(d.world_seed, day) or Feast.on(d.world_seed, day):  # no dance that evening but for this
		day += 1
	p.day = day
	main._on_altar_raised(1, 0)
	check_eq(LastEvening.day(d), -1, "a raise to a tier below the last: none")
	main._on_altar_raised(2, 0)
	check_eq(LastEvening.day(d), day, "this world's last tier: today")
	main._feast_wait = 0
	main.step_folk()
	check(main.feast, "they will dance")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.day_clock.set_ticks(Feast.TOLD_AT)
	main._feast_wait = 0
	main.step_folk()
	check(main.hud._note_texts.has(NamesKo.LAST_EVENING) and not main.hud._note_texts.has(NamesKo.FEAST_TONIGHT), "at dusk its own words: %s" % [main.hud._note_texts])
	main._look_for_pot()
	check(main.evening_pot.view != null and main._pot_words(day) == NamesKo.POT_HANGS_BARE, "and the pot, with no word of a crystal")
	p.day = day + 1
	main._feast_wait = 0
	main.step_folk()
	check(main.feast == Feast.on(d.world_seed, day + 1), "the next evening is as any other")
	main.world.visible = false
	main.queue_free()
