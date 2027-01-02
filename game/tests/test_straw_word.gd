extends "res://tests/base_test.gd"
## What the farmer says to who tries a weapon on his scarecrow (world/straw_word.gd): which word and when, and in the game that he is asked at the blow and
## says it only from near, when nobody speaks.

const Word: Dictionary = StrawWord.Word


func run() -> Array[String]:
	_check_words()
	await _check_game()
	return failures


## The first of a day, and of two of one kind which is better, once a day.
func _check_words() -> void:
	var w: StrawWord = StrawWord.new()
	check_eq(w.struck(3, &"sword", 14), Word.FIRST, "the day's first blow")
	check_eq(w.struck(3, &"sword", 14), Word.FIRST, "not said yet: at the next")
	w.tells(StrawWord.Word.FIRST)
	check_eq(w.struck(3, &"sword", 14), Word.NONE, "said: no more of it")
	check_eq(w.struck(3, &"bow_t1", 18), Word.NONE, "a bow by a sword: nothing")
	check_eq(w.struck(3, &"sword_t1", 21), Word.NONE, "nor a sword by a bow")
	check_eq(w.struck(3, &"sword_t2", 28), Word.BETTER, "the better sword")
	check_eq(w.struck(3, &"sword_t2", 28), Word.BETTER, "not said yet: at the next")
	check_eq(w.struck(3, &"sword_t1", 21), Word.WORSE, "back to the other")
	w.tells(StrawWord.Word.WORSE)
	check_eq(w.struck(3, &"sword_t2", 28), Word.NONE, "one of the two a day")
	check_eq(w.struck(4, &"sword_t1", 21), Word.FIRST, "another day: anew")
	w.tells(StrawWord.Word.FIRST)
	check_eq(w.struck(4, &"sword_t1", 21), Word.NONE, "yesterday's is none he has just tried")
	check_eq(w.struck(4, &"sword", 28), Word.NONE, "a prayer's zeal on the worse one: no advice")
	check_eq(w.struck(4, &"sword_t2", 14), Word.NONE, "the better one broken: no advice")
	check_eq(w.struck(4, &"sword_t2_fire" if ItemDB.get_def(&"sword_t2_fire") != null else &"sword_t2", 28), Word.NONE, "its like with an element: the same")


func _check_game() -> void:
	var was: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--time=9000"])))
	await await_frames(3)
	var farmer: VillagerView = null
	for v: VillagerView in main.folk.views:
		if v.id == &"farmer":
			farmer = v
	main.set_physics_process(false)
	var strike: Callable = func(item: StringName, amount: int, off: float) -> void:
		main.player.sim_position = farmer.position + Vector2(off, 0.0)
		var straw: Straw = main.combat_view_here().straw  # his own screen's
		straw.shown += 1
		straw.shown_item = item
		straw.shown_amount = amount
		main._step_straw(true)
	_hush(main)
	strike.call(&"sword_t1", 21, StrawWord.SEES_PX + 8.0)
	check_eq(_said(farmer), "", "too far off")
	strike.call(&"sword_t1", 21, StrawWord.SEES_PX - 8.0)
	check_eq(_said(farmer), NamesKo.STRAW_FIRST[0], "near enough: said at the blow")
	strike.call(&"sword_t2", 28, 80.0)
	check_eq(_said(farmer), NamesKo.STRAW_FIRST[0], "he is speaking: not over it")
	_hush(main)
	main._step_straw(true)
	check_eq(_said(farmer), "", "nothing without a blow")
	strike.call(&"sword_t2", 28, 80.0)
	check_eq(_said(farmer), NamesKo.STRAW_BETTER, "at the next one")
	_hush(main)
	main.visit.today += 1
	strike.call(&"sword_t2", 28, 80.0)
	check_eq(_said(farmer), NamesKo.STRAW_FIRST[1], "the next day another first word")
	# with friends: each of them strikes the scarecrow of his own screen (Main.combat_view_here)
	var role: NetSession.Role = main.net.role
	var his: CombatView = main.combat_views[Config.MAP_SURFACE]
	main.combat_views.clear()  # a session's Main has none
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	main.net.client._combat_on(Config.MAP_SURFACE, main.worlds[Config.MAP_SURFACE])
	_hush(main)
	main.visit.today += 1
	strike.call(&"sword_t2", 28, 80.0)
	check(not _said(farmer).is_empty(), "a guest's blow has his word too")
	main.net.client.drop_combat()
	main.net.client = null
	main.net.role = NetSession.Role.HOST
	main.net.options = CliOptions.current()
	main.net.host = SessionHost.new(main.net)
	main.net.host.views[Config.MAP_SURFACE] = his
	_hush(main)
	main.visit.today += 1
	strike.call(&"sword_t2", 28, 80.0)
	check(not _said(farmer).is_empty(), "and the host's")
	main.net.host = null
	main.net.role = role
	main.combat_views[Config.MAP_SURFACE] = his
	main.get_parent().remove_child(main)
	main.free()
	Village.new_kind = was


func _hush(main: Main) -> void:
	for v: VillagerView in main.folk.views:
		v.bubble.hush()


func _said(v: VillagerView) -> String:
	return " ".join(v.bubble.lines) if v.bubble.talking() else ""
