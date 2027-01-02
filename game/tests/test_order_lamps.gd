extends "res://tests/base_test.gd"
## The altar's nine lamps and the pilgrim in the village's words (● 01-02): when the farmer says whose they are, what follows it, and that he says it by himself
## only once it is still.


func run() -> Array[String]:
	_check_words()
	_check_pilgrim()
	await _check_game()
	return failures


func _visit() -> VillagerTalk.Visit:
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(1)
	v.own_class = "miner"
	return v


func _on(day: int) -> WorldProgress:
	var p: WorldProgress = WorldProgress.new()
	p.day = day
	p.served.assign(VillagerTalk.IDS)  # nobody asks for anything
	return p


func _check_words() -> void:
	var whose: String = NamesKo.villager_line(NamesKo.ORDER_LAMP, "miner")
	check(whose.contains(NamesKo.class_name_of("miner")), "one of the nine is the hearer's own: %s" % whose)
	var v: VillagerTalk.Visit = _visit()
	var p: WorldProgress = _on(1)
	check(not v.order_due(p, DayClock.Phase.DAY, Weather.Kind.CLEAR), "not by day")
	check(not v.order_due(p, DayClock.Phase.DUSK, Weather.Kind.RAIN), "nor in the rain: they stand at their doors")
	check(not v.order_due(_on(VillagerTalk.ORDER_DAYS + 1), DayClock.Phase.DUSK, Weather.Kind.CLEAR), "nor weeks later")
	check(v.order_due(p, DayClock.Phase.DUSK, Weather.Kind.CLEAR), "on a first evening")
	check_eq(v.tells_of_order(&"smith", p, DayClock.Phase.DUSK, Weather.Kind.CLEAR), "", "it is the farmer's")
	check_eq(v.talk(&"farmer", p, null, DayClock.Phase.DUSK).text, whose, "spoken to, he says whose they are")
	check(not v.order_due(p, DayClock.Phase.DUSK, Weather.Kind.CLEAR), "once")
	check(v.talk(&"farmer", p, null, DayClock.Phase.DAY).text != NamesKo.ORDER_KEPT, "the rest only in the evening")
	v.by_altar = false
	check(v.talk(&"farmer", p, null, DayClock.Phase.NIGHT).text != NamesKo.ORDER_KEPT, "and by the altar")
	v.by_altar = true
	check_eq(v.talk(&"farmer", p, null, DayClock.Phase.NIGHT).text, NamesKo.ORDER_KEPT, "asked on: who keeps the others'")
	check(v.talk(&"farmer", p, null, DayClock.Phase.NIGHT).text != NamesKo.ORDER_KEPT, "once too")
	var far: VillagerTalk.Visit = _visit()
	far.by_altar = false
	check(not far.order_due(p, DayClock.Phase.DUSK, Weather.Kind.CLEAR), "not in his garden")
	for i: int in 12:
		check(far.talk(&"farmer", _on(VillagerTalk.ORDER_DAYS + 5), null, DayClock.Phase.NIGHT).text != whose, "nor as a remark there")
	# later it is a remark like the others, and who asks on hears the rest again
	var late: VillagerTalk.Visit = _visit()
	var q: WorldProgress = _on(VillagerTalk.ORDER_DAYS + 5)
	var said: Array[String] = []
	for i: int in 12:
		said.append(late.talk(&"farmer", q, null, DayClock.Phase.NIGHT).text)
	check(said.has(whose) and said.find(NamesKo.ORDER_KEPT) == said.find(whose) + 1, "among his remarks, the answer after it")


func _check_pilgrim() -> void:
	var v: VillagerTalk.Visit = _visit()
	var p: WorldProgress = _on(PilgrimRoad.FIRST_DAY)
	check_eq(v.tells_of_pilgrim(&"farmer", p), "", "nobody is due")
	v.pilgrim_tonight = true
	check_eq(v.tells_of_pilgrim(&"innkeeper", p), "", "it is the farmer's")
	check_eq(v.talk(&"farmer", p, null, DayClock.Phase.DAY).text, NamesKo.PILGRIM_TONIGHT, "he says who passes by tonight")
	check_eq(v.tells_of_pilgrim(&"farmer", p), "", "once a day")
	for visit: int in 2:
		check(NamesKo.pilgrim_line(visit, 0).contains("아홉"), "his first two nights begin with the nine lamps")


func _check_game() -> void:
	var was: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--time=%d" % (Config.DAY_TICKS + 1200)])))
	await await_frames(3)
	main.set_physics_process(false)
	main.hud.set_process(false)
	var farmer: VillagerView = null
	for v: VillagerView in main.folk.views:
		if v.id == &"farmer":
			farmer = v
	main.visit.today = 1
	check_eq(main.visit.own_class, main.player.class_id(), "his own class is told")
	_check_where(main, farmer)
	check(main.visit.order_due(main.world_progress(), main.day_clock.phase(), main.weather().kind()), "the first evening, by the altar")
	main.player.sim_position = farmer.position + Vector2(40, 0)
	_still(main)
	main.hud.note("해가 집니다")
	for i: int in 2 * Main.ORDER_STILL_TICKS:
		main._step_order(true)
	check_eq(_said(farmer), "", "a note stands: not now")
	_still(main)
	main.hud.fighting = true
	for i: int in 2 * Main.ORDER_STILL_TICKS:
		main._step_order(true)
	check_eq(_said(farmer), "", "nor while a foe is after him")
	main.hud.fighting = false
	main.pilgrim.view = PilgrimView.new()
	main.pilgrim.view.position = main.player.sim_position + Vector2(Main.ORDER_PILGRIM_PX - 8.0, 0)
	for i: int in 2 * Main.ORDER_STILL_TICKS:
		main._step_order(true)
	check_eq(_said(farmer), "", "nor as the pilgrim comes: he speaks for himself")
	main.pilgrim.view.free()
	main.pilgrim.view = null
	for i: int in Main.ORDER_STILL_TICKS - 1:
		main._step_order(true)
	check_eq(_said(farmer), "", "nor the moment it is gone")
	main.player.sim_position = farmer.position + Vector2(Main.ORDER_SEES_PX - 8.0, 0)
	main.hello.forget(&"farmer")
	main._step_order(true)
	check_eq(_said(farmer), "", "nor from so far before he said hello")
	main.hello.met(&"farmer", main.visit.today)
	main.player.sim_position = farmer.position + Vector2(Main.ORDER_SEES_PX + 16.0, 0)
	main._step_order(true)
	check_eq(_said(farmer), "", "nor from far off")
	main.player.sim_position = farmer.position + Vector2(Main.ORDER_SEES_PX - 8.0, 0)
	main._step_order(true)
	check_eq(_said(farmer).replace(" ", ""), NamesKo.villager_line(NamesKo.ORDER_LAMP, main.player.class_id()).replace(" ", ""), "still, and near: he says it by himself")
	_still(main)
	for i: int in 2 * Main.ORDER_STILL_TICKS:
		main._step_order(true)
	check_eq(_said(farmer), "", "once")
	main.get_parent().remove_child(main)
	main.free()
	Village.new_kind = was


## What the game tells the visit of: where he stands, and whether a pilgrim is due whom nobody here has met.
func _check_where(main: Main, farmer: VillagerView) -> void:
	var v: VillagerTalk.Visit = main.visit
	var d: WorldData = main.world.data
	var due: Callable = func() -> bool: return v.order_due(main.world_progress(), DayClock.Phase.DUSK, Weather.Kind.CLEAR)
	var look: Callable = func() -> void:
		for i: int in 90:  # the clock was set: each goes, and is there at his new place
			main.step_folk()
	var there: int = main.day_clock.ticks
	look.call()
	check_eq([v.by_altar, due.call()], [true, true], "by night he stands by the altar")
	v.feast = true
	check_eq(due.call(), false, "not at the dance")
	v.feast = false
	var altar: Rect2i = d.altar_rect
	d.altar_rect = Rect2i()
	check_eq(due.call(), false, "nor while it is carried")
	d.altar_rect = altar
	main.day_clock.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS + 420)
	look.call()
	check_eq([farmer.visible, v.by_altar, due.call()], [true, false, false], "a while into the dusk he is in his garden yet (%.0f px)" % farmer.position.distance_to(d.altar_center_px()))
	var p: WorldProgress = main.world_progress()
	var was: int = p.day
	main.day_clock.set_ticks(9000)
	main.day_clock.pinned = false
	var tonight: Callable = func(day: int, road: int) -> bool:
		p.day = day
		p.road = road
		look.call()
		return v.pilgrim_tonight
	check_eq([tonight.call(PilgrimRoad.FIRST_DAY, 0), tonight.call(PilgrimRoad.FIRST_DAY + 1, 0)], [true, false], "a pilgrim is due on his day")
	check_eq(tonight.call(PilgrimRoad.FIRST_DAY, 1), false, "and is no stranger once one was here")
	d.altar_rect.position = SurfaceGen.entrance_rect(d).position
	check_eq([PilgrimRoad.posts(d).is_empty(), tonight.call(PilgrimRoad.FIRST_DAY, 0)], [true, false], "nor due with no road left to come by")
	d.altar_rect = altar
	p.day = was
	p.road = 0
	main.day_clock.pinned = true
	main.day_clock.set_ticks(there)
	look.call()


func _still(main: Main) -> void:
	for v: VillagerView in main.folk.views:
		v.bubble.hush()
	main.hud._note_texts.clear()
	main.hud._note_until.clear()


func _said(v: VillagerView) -> String:
	return " ".join(v.bubble.lines) if v.bubble.talking() else ""
