extends "res://tests/base_test.gd"
## A villager says hello first (world/villager_hello.gd): once a day, to a player who comes near in its sight, turned to him and standing; not to one who
## talked to it already, not two at a time, not while he fights or carries the altar; a request nobody heard yet is told of.

const NEAR: Vector2 = Vector2(40, 0)


func run() -> Array[String]:
	_check_words()
	_check_turn()
	_check_who()
	await _check_main()
	return failures


func _check_words() -> void:
	for id: StringName in VillagerTalk.IDS:
		var said: Dictionary[String, bool] = {}
		for day: int in [-1, 0, 1, 2]:
			for asks: bool in [true, false]:
				for phase: int in [DayClock.Phase.DAY, DayClock.Phase.DUSK, DayClock.Phase.NIGHT, DayClock.Phase.DAWN]:
					for sky: int in [Weather.Kind.CLEAR, Weather.Kind.RAIN]:
						var text: String = NamesKo.villager_hello(id, asks, phase, sky, day)
						check(not text.is_empty() and SpeechBubble.lines_of(text).size() <= 2, "%s: short: %s" % [id, text])
						said[text] = true
		check_eq(said.size(), 6, "%s: three that it asks, rain, day, late" % id)
		var glads: Dictionary[String, bool] = {}
		for day: int in [1, 2, 3]:
			var glad: String = NamesKo.villager_brought(id, day)
			glads[glad] = true
			check(not glad.is_empty() and SpeechBubble.lines_of(glad).size() <= 2, "%s: glad of what he brings: %s" % [id, glad])
		check_eq(glads.size(), 3, "%s: another on each of three days" % id)
	check(NamesKo.villager_hello(&"farmer", true, DayClock.Phase.DAY, 0, 1) != NamesKo.villager_hello(&"farmer", true, DayClock.Phase.DAY, 0, 2), "another the next day")


## A village of bare floor with the river village's people in it.
func _folk(at: Node2D) -> VillagerFolk:
	var l: Village.Layout = Village.layout(Village.Kind.RIVER)
	var folk: VillagerFolk = VillagerFolk.new()
	folk.setup(at, l.villagers, Vector2i.ZERO, l.altar)
	return folk


func _bare() -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(80, 60))
	d.map_id = Config.MAP_SURFACE
	return d


## The tick at which the farmer walks his way, some way from its ends.
func _walks(p: Villagers.Plan) -> int:
	var t: int = p.out_at + 60
	while not (p.at(t).walking and p.at(t + 200).walking):
		t += 10
	return t


func _check_turn() -> void:
	var at: Node2D = Node2D.new()
	add_node(at)
	var folk: VillagerFolk = _folk(at)
	var d: WorldData = _bare()
	var alone: Array[StringName] = []
	var hello: VillagerHello = VillagerHello.new()
	var t: int = _walks(folk.plans[0])
	var v: VillagerView = folk.views[0]
	for i: int in 40:
		folk.step(t, alone)
		t += 1
	var feet: Vector2 = v.position + NEAR
	var id: StringName = &""
	var waited: int = 0
	while id.is_empty() and waited < 200:
		feet = v.position + NEAR
		folk.step(t, alone, feet)
		t += 1
		waited += 1
		id = hello.step(folk, d, feet, 1)
	check(id == &"farmer" and waited == VillagerHello.FIRST_TICKS, "the world is up a moment first: %s after %d" % [id, waited])
	check(v.walking, "he was on his way")
	folk.hail(id, "안녕하세요!")
	var stood: Vector2 = v.position
	var high: float = 0.0
	for i: int in VillagerHello.TURN_TICKS:
		folk.step(t, alone, feet)
		t += 1
		high = minf(high, v.rig.position.y)
		if not (v.position == stood and not v.walking and v.facing == RigData.Dir.EAST):
			check(false, "stands turned to him, tick %d" % i)
			break
	check(high == -VillagerHello.HOP_PX and v.rig.position.y == 0.0 and v.bubble.talking(), "one hop, and words: %.1f" % high)
	for i: int in 60:
		folk.step(t, alone, feet)
		t += 1
	check(v.walking and v.position != stood, "then on his way")
	folk.clear()


func _check_who() -> void:
	var at: Node2D = Node2D.new()
	add_node(at)
	var folk: VillagerFolk = _folk(at)
	var d: WorldData = _bare()
	var all: Array[StringName] = [&"inn", &"smithy", &"mill"]
	var t: int = folk.plans[0].out_at + 100
	for i: int in 40:
		folk.step(t, all)
	var v: VillagerView = folk.views[0]
	var feet: Vector2 = v.position + NEAR
	var says: Callable = func(hello: VillagerHello, to: Vector2, day: int, ticks: int) -> StringName:
		for i: int in ticks:
			folk.step(t, all, to)
			var id: StringName = hello.step(folk, d, to, day)
			if not id.is_empty():
				return id
		return &""
	var many: int = VillagerHello.GAP_TICKS + VillagerHello.FIRST_TICKS + 10
	var h: VillagerHello = VillagerHello.new()
	check_eq(says.call(h, Vector2.INF, 1, many), &"", "nobody to greet")
	check_eq(says.call(h, v.position + Vector2(VillagerHello.REACH_PX + 2.0, 0), 1, many), &"", "too far")
	check_eq(says.call(h, feet, 1, many), &"farmer", "near")
	check_eq(says.call(h, feet, 1, many * 2), &"", "once a day")
	check_eq(says.call(h, feet, 2, many), &"farmer", "and the next day")
	h.met(&"farmer", 3)
	check_eq(says.call(h, feet, 3, many), &"", "talked to already")
	# a wall between them
	var wall: Vector2i = Aim.feet_cell(v.position + Vector2(24, 0))
	for y: int in range(-4, 5):
		d.set_value(WorldData.Layer.PLACEABLE, wall + Vector2i(0, y), WorldData.PLACEABLE_TREE)
	check_eq(says.call(h, feet, 4, many), &"", "a tree between them")
	for y: int in range(-4, 5):
		d.set_value(WorldData.Layer.PLACEABLE, wall + Vector2i(0, y), 0)
	for y: int in range(-4, 5):
		d.set_value(WorldData.Layer.PLACEABLE, wall + Vector2i(0, y), WorldData.PLACEABLE_VILLAGE_WATER)
	check_eq(says.call(h, feet, 5, many), &"farmer", "over the brook he does")
	for y: int in range(-4, 5):
		d.set_value(WorldData.Layer.PLACEABLE, wall + Vector2i(0, y), 0)
	check_eq(says.call(VillagerHello.new(), feet, -1, many), &"farmer", "and under a clock that stands still")
	# another speaks
	var other: VillagerView = folk.views.filter(func(o: VillagerView) -> bool: return o != v and o.visible)[0]
	other.bubble.set_process(false)
	folk.say(other.id, "...")
	check_eq(says.call(h, feet, 4, many), &"", "not while another speaks")
	other.bubble.hush()
	var anyone: Callable = func(_who: StringName) -> bool: return true
	check_eq(folk.greeter(d, feet, anyone), &"farmer", "now he may")
	folk.holds[0].tired = true
	check_eq(folk.greeter(d, feet, anyone), &"", "not who has waited enough")
	folk.holds[0].tired = false
	folk._last[0].dances = true
	check_eq(folk.greeter(d, feet, anyone), &"", "nor who dances")
	folk._last[0].dances = false
	folk._last[0].pace = 2.0
	check_eq(folk.greeter(d, feet, anyone), &"", "nor who runs from the rain")
	folk._last[0].pace = 1.0
	folk._last[0].shown = 0.5
	check_eq(folk.greeter(d, feet, anyone), &"", "nor who is in his door yet")
	folk._last[0].shown = 1.0
	check_eq(says.call(h, feet, 4, many), &"farmer", "and then he does")
	# two of them: one after the other
	h = VillagerHello.new()
	folk.views[1].position = v.position + Vector2(-10, 0)
	folk.views[1].visible = true
	folk._last[1] = folk.plans[0].at(t)
	folk._last[1].shown = 1.0
	h._wait = 0
	var first: StringName = h.step(folk, d, feet, 1)
	var after: int = 1
	while h.step(folk, d, feet, 1).is_empty() and after < 1000:
		after += 1
	check(first == &"farmer" and after == VillagerHello.GAP_TICKS, "the nearer first, the other %d ticks on" % after)
	# one he brings what it asked for goes before a nearer one's hello, and says no hello of its own that day
	h = VillagerHello.new()
	h._wait = 0
	folk._last[0].shown = 1.0
	var far_one: StringName = &"farmer" if folk.views[0].position.distance_to(feet) > folk.views[1].position.distance_to(feet) else folk.views[1].id
	var near_one: StringName = folk.views[1].id if far_one == &"farmer" else &"farmer"
	var his: Callable = func(who: StringName) -> bool: return who == far_one and not h.is_known(who, 1)
	check(h.step(folk, d, feet, 1, his) == far_one and h.brought, "what he brings first")
	h.knows(far_one, 1)
	h._wait = 0
	check(h.step(folk, d, feet, 1, his) == near_one and not h.brought, "then the other's hello")
	h._wait = 0
	check_eq(h.step(folk, d, feet, 1, his), &"", "and no hello from the first")
	folk.clear()


## What he gathers of a told request is counted in one note, wherever he is; the farmer has told the day's.
func _check_errands(main: Main, spend: Callable) -> void:
	var p: WorldProgress = main.world_progress()
	var bag: Inventory = main.player.inventory
	p.day += 1
	while main.visit.open_request(&"farmer", p).count < 3:
		p.day += 1
	var r: VillagerTalk.Request = main.visit.open_request(&"farmer", p)
	var notes: Callable = func() -> Array[String]:
		main._note_errands()
		var out: Array[String] = []
		for text: String in main.hud._note_texts:
			if text.begins_with(NamesKo.errand_of([&"farmer"] as Array[StringName])):
				out.append(text)
		return out
	var one: Callable = func(have: int) -> Array[String]:
		return [NamesKo.errand([&"farmer"] as Array[StringName], r.item, have, r.count)] as Array[String]
	spend.call(r)
	bag.add(r.item, 1)
	check_eq(notes.call(), [] as Array[String], "not told yet: nothing")
	main.visit._told[&"farmer"] = p.day
	check_eq(notes.call(), [] as Array[String], "what he had as he was told is no news")
	bag.add(r.item, 1)
	for i: int in Main.ERRAND_TICKS:
		main._physics_process(1.0 / 60.0)
	check(VillagerTalk.held(bag, r.item) == 2 and main.hud._note_texts.has(NamesKo.errand([&"farmer"] as Array[StringName], r.item, 2, r.count)), "one more: the note, by itself")
	main.hud.note("...")
	bag.add(r.item, r.count - 3)
	check_eq(notes.call(), one.call(r.count - 1) if r.count > 3 else one.call(2), "the same note counts on")
	bag.add(r.item, 1)
	check_eq(notes.call(), one.call(r.count), "all of it: said once more, one note")
	check(main.hud._note_texts[0] == NamesKo.errand([&"farmer"] as Array[StringName], r.item, r.count, r.count) and main.hud._note_texts[0].ends_with(NamesKo.ERRAND_WHOLE), "as the newest")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	bag.add(r.item, 1)
	check_eq(notes.call(), [] as Array[String], "more than that is no news")
	spend.call(r)
	check_eq(notes.call(), [] as Array[String], "nor what is spent")
	bag.add(r.item, 1)
	check_eq(notes.call(), one.call(1), "and from there it counts again")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	spend.call(r)
	check_eq(notes.call(), [] as Array[String], "put away short of it: nothing")
	p.serve(&"farmer")
	bag.add(r.item, 1)
	check_eq(notes.call(), [] as Array[String], "served: nothing")
	p.served.clear()
	spend.call(r)
	_check_same_errand(main, spend)
	_check_notes_make_room(main.hud)


## A fifth note: a count under way makes room, then the one with the least time left; a goal's note and a whole count stay.
func _check_notes_make_room(hud: Hud) -> void:
	var clear: Callable = func() -> void:
		hud._note_texts.clear()
		hud._note_until.clear()
	clear.call()
	hud.note("goal", Config.NOTE_GOAL_MS)
	for i: int in Config.NOTES_SHOWN:
		hud.recount("c%d" % i, "c%d 1" % i)
	check_eq(hud._note_texts, PackedStringArray(["c3 1", "c2 1", "c1 1", "goal"]), "the oldest count went, not the goal's note under it")
	hud._note_until[2] += 1000  # counted on since
	hud.note("news")
	check_eq(hud._note_texts, PackedStringArray(["news", "c3 1", "c1 1", "goal"]), "the count that stood still the longest")
	hud.recount("c2", "c2 2")
	check_eq(hud._note_texts, PackedStringArray(["c2 2", "news", "c1 1", "goal"]), "one that went is there again at its next")
	clear.call()
	hud.recount("log", "log 1")
	hud.recount("stone", "stone 1")
	hud.recount("log", "log 2")
	check_eq(hud._note_texts, PackedStringArray(["stone 1", "log 2"]), "two things: each its own note")
	hud.recount("log", "log 3", true)
	check_eq(hud._note_texts, PackedStringArray(["log 3", "stone 1"]), "and all of the one leaves the other's there")
	clear.call()
	hud.recount("whole", "whole 1")
	hud.recount("whole", "whole 2", true)
	hud.recount("count", "count 1")
	hud.note("a")
	hud.note("b")
	hud.note("c")
	check_eq(hud._note_texts, PackedStringArray(["c", "b", "a", "whole 2"]), "all of it is no count: the newer one under way went before it")
	hud.note("d")
	check_eq(hud._note_texts, PackedStringArray(["d", "c", "b", "a"]), "no count, all as long: the oldest")
	clear.call()
	hud.note("goal", Config.NOTE_GOAL_MS)
	for text: String in ["a", "b", "c"] as Array[String]:
		hud.note(text)
	hud._note_until[3] -= 1000  # said a second ago, the others nearly two
	for i: int in 3:
		hud._note_until[i] -= 1900 + i
	hud.note("d")
	check_eq(hud._note_texts, PackedStringArray(["d", "c", "b", "goal"]), "no count: the one most read, not the oldest")
	hud._note_until[3] = Time.get_ticks_msec() + 4500  # more left than any short one has, but read for longer
	hud._note_until[2] = Time.get_ticks_msec() + 3000
	hud._note_until[1] = Time.get_ticks_msec() + 3000
	hud.note("e")
	check_eq(hud._note_texts, PackedStringArray(["e", "d", "c", "b"]), "a short one just said is not thrown away for a goal's read long since")
	clear.call()


## Two ask for the same thing: one note, all of it only when there is enough for both, and what is left after one has his.
func _check_same_errand(main: Main, spend: Callable) -> void:
	var p: WorldProgress = main.world_progress()
	var bag: Inventory = main.player.inventory
	var a: VillagerTalk.Request = null
	var b: VillagerTalk.Request = null
	var its_seed: int = main.visit.world_seed
	for i: int in 400:
		p.day += 1
		main.visit.world_seed = its_seed + i / 40
		a = main.visit.open_request(&"farmer", p)
		b = main.visit.open_request(&"miller", p)
		if a.item == b.item and a.count > 1 and b.count > a.count:
			break
	check(a.item == b.item and b.count > a.count, "a day two want the same, the miller more of it: %d, %d" % [a.count, b.count])
	spend.call(a)
	var both: Array[StringName] = [&"farmer", &"miller"]
	var last: Callable = func() -> String:
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._note_errands()
		return " / ".join(main.hud._note_texts)
	main.visit._told[&"farmer"] = p.day
	last.call()
	bag.add(a.item, a.count)
	check_eq(last.call(), NamesKo.errand([&"farmer"] as Array[StringName], a.item, a.count, a.count), "the farmer's alone: all of it")
	main.visit._told[&"miller"] = p.day
	check_eq(last.call(), "", "the miller wants it too: no news by itself")
	bag.add(a.item, 1)
	check_eq(last.call(), NamesKo.errand(both, a.item, a.count + 1, a.count + b.count), "one more: one note for both, not all of it yet")
	bag.add(a.item, b.count - 1)
	check_eq(last.call(), NamesKo.errand(both, a.item, a.count + b.count, a.count + b.count), "enough for both")
	check(main.visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).gave != null, "the farmer has his")
	check_eq(last.call(), "", "no news")
	check(main.visit.brings(&"miller", p, bag), "and the miller's is there still")
	check_eq(main.visit.prompt(&"miller", p, bag).contains("%d/%d" % [b.count, b.count]), true, "F says so")
	bag.add(a.item, 3)
	check(main.visit.prompt(&"miller", p, bag).contains("%d/%d" % [b.count, b.count]), "and no more than he wants")
	check(main.visit.talk(&"miller", p, bag, DayClock.Phase.DAY).gave != null, "he has his")
	spend.call(b)
	p.served.clear()
	_check_one_after_another(main, a, b, spend)
	main.visit.world_seed = its_seed


## The same two on the same day, `a` the farmer's and `b` the miller's: the one hears nothing of what was gathered after the other was served; and as who
## waits for it changes, the one note changes where it is.
func _check_one_after_another(main: Main, a: VillagerTalk.Request, b: VillagerTalk.Request, spend: Callable) -> void:
	var p: WorldProgress = main.world_progress()
	var bag: Inventory = main.player.inventory
	var hud: Hud = main.hud
	var thing: String = NamesKo.wanted(a.item)
	var clear: Callable = func() -> void:
		main.visit._told.clear()
		main._note_errands()
		hud._note_texts.clear()
		hud._note_until.clear()
	clear.call()
	main.visit._told[&"farmer"] = p.day
	main._note_errands()
	bag.add(a.item, a.count)
	main._note_errands()
	check_eq(hud._note_texts, PackedStringArray(["농부의 부탁 · %s %d/%d · 다 모았습니다" % [thing, a.count, a.count]]), "all of the farmer's")
	check(main.visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).gave != null, "he has his")
	main._note_errands()
	bag.add(a.item, b.count)
	main._note_errands()
	hud._note_texts.clear()
	hud._note_until.clear()
	main.visit._told[&"miller"] = p.day
	main._note_errands()
	check_eq(hud._note_texts, PackedStringArray(), "the miller asks for what is in the bag by then: no news")
	spend.call(b)
	p.served.clear()
	clear.call()
	main.visit._told[&"farmer"] = p.day
	main._note_errands()
	bag.add(a.item, a.count - 1)
	main._note_errands()
	check_eq(hud._note_texts, PackedStringArray(["농부의 부탁 · %s %d/%d" % [thing, a.count - 1, a.count]]), "one short: not all of it")
	main.visit._told[&"miller"] = p.day
	main._note_errands()
	bag.add(a.item, 1)
	main._note_errands()
	check_eq(hud._note_texts, PackedStringArray(["농부와 방앗간 주인의 부탁 · %s %d/%d" % [thing, a.count, a.count + b.count]]), "two want it now: the same note")
	check(main.visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).gave != null, "the farmer has his")
	main._note_errands()
	bag.add(a.item, b.count + 2)
	main._note_errands()
	check_eq(hud._note_texts, PackedStringArray(["방앗간 주인의 부탁 · %s %d/%d · 다 모았습니다" % [thing, b.count, b.count]]), "the miller alone: that note still, no more than he wants")
	spend.call(b)
	p.served.clear()
	clear.call()


func _check_main() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	main.day_clock.set_ticks(9000)
	var p: WorldProgress = main.world_progress()
	var step: Callable = func(n: int) -> String:
		var v: VillagerView = main.folk.views[0]
		v.bubble.hush()
		for i: int in n:
			main.step_folk()
			if v.bubble.talking():
				return "".join(v.bubble.lines).replace(" ", "")
		return ""
	var many: int = VillagerHello.GAP_TICKS + VillagerHello.FIRST_TICKS + 60
	main.put_test_hello(&"farmer")
	check(main.player.sim_position.distance_to(main.folk.views[0].position) > Config.VILLAGER_TALK_PX, "beyond F's reach")
	main.player.carrying_altar = true
	check_eq(step.call(many), "", "not to one with the altar on his back")
	main.player.carrying_altar = false
	main.player.vitals.hurt_ticks = 5
	check_eq(step.call(many), "", "nor to one being hit")
	main.player.vitals.hurt_ticks = 0
	var phase: int = main.day_clock.phase()
	check_eq(step.call(many), NamesKo.villager_hello(&"farmer", true, phase, 0, main.visit.today).replace(" ", ""), "there is a request")
	check(not main.visit.told(&"farmer", p) and main.visit.open_request(&"farmer", p) != null, "which F still tells")
	# the same call another time: a remark in its place by day while the row under the next step's line names him; F tells the request at once either way
	var his: SpeechBubble = main.folk.views[0].bubble
	var call: String = NamesKo.villager_hello(&"farmer", true, phase, 0, main.visit.today)
	for row: Array in [["the row names another", &"smith", 9000, true], ["no row", &"", 9000, true], ["it names him", &"farmer", 9000, false], ["at dusk", &"farmer", Config.DAY_TICKS - 100, true]]:
		var who: StringName = row[1]
		var at: int = row[2]
		var called: bool = row[3]
		main.day_clock.set_ticks(at)
		main.hello._met.clear()
		main.visit._told.clear()
		main.hud.show_next_step("" if who.is_empty() else "다음 할 일", "", Main.asks_row(who))
		main.put_test_hello(&"farmer")
		his.words = ""
		step.call(many)
		check(not his.words.is_empty() and (his.words == call) == called, "%s: %s" % [row[0], his.words])
		main.talk_to(&"farmer")
		check(main.visit.told(&"farmer", p) and his.words == main.visit.asks(&"farmer", main.visit.open_request(&"farmer", p)), "%s: then what he asks for, at one press" % row[0])
	main.day_clock.set_ticks(9000)
	# a name won since (Renown): the first thing he says to him; F tells the request then
	main.hello._met.clear()
	main.visit._told.clear()
	main.player.inventory.slots[7] = ItemStack.new(Vow.iron(main.player.class_id()), 1, 0)
	main.vow.done_first(&"first_leader")
	main._feast_wait = 0
	main.put_test_hello(&"farmer")
	check(str(step.call(many)).contains(NamesKo.VOWS[&"first_leader"].replace(" ", "")), "the farmer has heard of it: %s" % his.words)
	main.talk_to(&"farmer")
	check_eq(his.words, main.visit.asks(&"farmer", main.visit.open_request(&"farmer", p)), "and then what he asks for")
	main.player.inventory.slots[7] = null
	p.day += 1
	main._feast_wait = 0
	main.step_folk()
	main.talk_to(&"farmer")
	check_eq(step.call(many), "", "talked to first: none that day")
	p.day += 1
	p.road = 1  # a pilgrim is due that night, and none is a stranger any more
	p.served.append(&"farmer")
	main._feast_wait = 0
	step.call(2 * Config.VILLAGER_FADE_TICKS + 2)  # it rains that morning: he fades over to his door
	main.put_test_hello(&"farmer")
	check_eq(step.call(many), NamesKo.villager_hello(&"farmer", false, phase, main.weather().kind(), p.day).replace(" ", ""), "nothing to ask: a plain hello")
	# what he brings
	p.served.clear()
	p.day += 1
	main._feast_wait = 0
	var bag: Inventory = main.player.inventory
	var full: Callable = func() -> VillagerTalk.Request:
		var r: VillagerTalk.Request = main.visit.open_request(&"farmer", p)
		bag.add(r.item, r.count - VillagerTalk.held(bag, r.item))
		return r
	var spend: Callable = func(r: VillagerTalk.Request) -> void:
		for slot: int in bag.size():
			if bag.stack_at(slot) != null and VillagerTalk.answers(r.item).has(bag.stack_at(slot).id):
				bag.remove(slot, bag.stack_at(slot).count)
	var glad: Callable = func() -> String: return NamesKo.villager_brought(&"farmer", p.day).replace(" ", "")
	spend.call(main.visit.open_request(&"farmer", p))
	main.put_test_hello(&"farmer")
	main.talk_to(&"farmer")
	check(main.visit.told(&"farmer", p), "he has told what he wants")
	check_eq(step.call(many), "", "short of it: nothing")
	var r: VillagerTalk.Request = full.call()
	spend.call(r)
	check_eq(step.call(many), "", "had it and spent it before he came: nothing")
	full.call()
	check_eq(step.call(many), glad.call(), "brings it all")
	check_eq(step.call(many), "", "once")
	spend.call(r)
	step.call(10)
	full.call()
	check_eq(step.call(many), "", "spent and got again: he knows")
	main.talk_to(&"farmer")
	check(p.served.has(&"farmer") and VillagerTalk.held(bag, r.item) == 0, "F hands it over")
	bag.add(r.item, r.count)
	check_eq(step.call(many), "", "served: nothing more")
	# the next day's: he has it all as he hears of it
	p.served.clear()
	p.day += 1
	main._feast_wait = 0
	full.call()
	main.put_test_hello(&"farmer")
	main.talk_to(&"farmer")
	check_eq(step.call(many), "", "he had it as it was asked for: nothing, F does it")
	p.day += 1
	main._feast_wait = 0
	spend.call(main.visit.open_request(&"farmer", p))
	main.put_test_hello(&"farmer")
	main.talk_to(&"farmer")
	step.call(2 * Config.VILLAGER_FADE_TICKS + 2)  # it rains that morning too
	main.put_test_hello(&"farmer")
	full.call()
	check_eq(step.call(many), glad.call(), "another day's: again")
	main.visit.alone = false
	main.hello = VillagerHello.new()
	main.hello.met(&"farmer", main.visit.today)
	check_eq(step.call(many), glad.call(), "in a session as well")
	main.visit.alone = true
	_check_errands(main, spend)
	_check_one_name(main)
	_check_row(main)
	_check_told_below(main)
	Village.new_kind = Village.Kind.NONE


## The farmer and two creatures by him: one name of the three.
## The row under the next step's line says whose request he has not heard today, where it has nothing else he can act on.
func _check_row(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	var hour: int = main.day_clock.ticks
	var farmer: String = NamesKo.villager(&"farmer")
	var row: Callable = func(wants: StringName = &"", money: int = 0) -> String:
		main._feast_wait = 0
		for i: int in 2 * Config.VILLAGER_FADE_TICKS + 2:  # rain on another day, or the other hour: he fades over
			main.step_folk()
		main._feast_wait = 0
		main.step_folk()
		var e: Main.Errand = main._errand()
		e.ask(wants, true)
		var bag: Inventory = main.player.inventory
		bag.clear()
		if money > 0:
			bag.add(ItemDB.MONEY, money)
		return main._row_under(e)
	p.served.clear()
	p.day += 1
	p.tales[FirstField.KEY] = FirstField.At.OVER  # his seeds have a row of their own (tests/test_first_field.gd)
	main._field_row = ""
	var asks: String = NamesKo.HINT_ASKS.format({"who": farmer})
	check_eq(row.call(), asks, "nothing under the line: the farmer's request")
	main._update_next_step()
	check_eq(main.hud.next_hint, asks, "and the screen has it")
	check_eq(row.call(&"potion_healing", 50), asks, "before the advice of the potions")
	check_eq(row.call(&"ore_iron", 50), NamesKo.HINT_BUY.format({"price": Shop.price_of(&"ore_iron"), "money": 50}), "not before the price of what he needs")
	var stood: Vector2 = main.player.sim_position
	main.player.teleport(Vector2(SurfaceGen.entrance_rect(main.world.data).get_center() * Config.TILE) + Vector2(0, 3 * Config.TILE))
	check_eq(row.call(&"potion_healing", 50), NamesKo.HINT_POTIONS.format({"how": NamesKo.HOW_PRICE.format({"price": Shop.price_of(&"potion_healing")})}), \
		"by the way down the potions come first")
	check_eq(row.call(), asks, "with nothing to say of what he takes down, still the farmer's")
	main.player.teleport(stood)
	var a: Arena = main.arena_here()
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(40, 0), HereticSim.KNIFE)
	h.state = HereticSim.State.CHASE
	check_eq(row.call(), "", "not with a foe after him")
	h.state = HereticSim.State.IDLE
	check_eq(row.call(), asks, "it is gone")
	main.day_clock.set_ticks(Config.DAY_TICKS + Config.VILLAGER_HOME_TICKS * 3)
	check_eq(row.call(), "", "nor while the farmer is at home")
	main.day_clock.set_ticks(hour)
	check_eq(row.call(), asks, "he is out again")
	main.visit._told[&"farmer"] = p.day
	check_eq(row.call(), "", "heard: no more that day")
	check_eq(row.call(&"potion_healing"), NamesKo.HINT_POTIONS.format({"how": NamesKo.HOW_WITHOUT}), "and the potions' advice is back")
	# The day he asks for a potion: how it is brewed, by turns with the row's own, till it is in the bag.
	var bag: Inventory = main.player.inventory
	var today: int = p.day
	p.day_tier = 1  # he asks for none before
	for i: int in 40:
		p.day += 0 if Crafting.HERB_OF.has(main.visit.open_request(&"farmer", p).item) else 1
	var potion: StringName = main.visit.open_request(&"farmer", p).item
	var ran: int = main._ticks_run
	main._ticks_run = 0
	check_eq(row.call(), asks, "a day he wants a potion (%s), not told of it yet" % potion)
	main.visit._told[&"farmer"] = p.day
	check_eq(row.call(), Main.brew_row(potion, main._standing.has(Crafting.ALCHEMY), false), "told: how it is brewed")
	check_eq(row.call(&"ore_iron", 50), NamesKo.HINT_BUY.format({"price": Shop.price_of(&"ore_iron"), "money": 50}), "not before the price of what he needs")
	main._ticks_run = Main.HINT_TURN_TICKS
	check_eq(row.call(&"potion_healing"), NamesKo.HINT_POTIONS.format({"how": NamesKo.HOW_WITHOUT}), "by turns with the potions' advice")
	main._ticks_run = ran
	var from: Vector2 = main.player.sim_position
	var told: Array[bool] = []
	for c: Vector2i in [Village.rect(main.world.data).get_center(), Village.rect(main.world.data).end + Vector2i(3, 3)] as Array[Vector2i]:
		main.player.sim_position = Arena.spawn_feet(c)
		told.append(main._may_say_table())
	check_eq(told, [true, false] as Array[bool], "not asked: told of the table in the village alone")
	main.player.sim_position = from
	bag.clear()
	bag.add(potion, main.visit.open_request(&"farmer", p).count)
	check_eq(main.visit.potion_asked(p, bag), &"", "in the bag: no more of it")
	bag.clear()
	check_eq(main.visit.potion_asked(p, bag), potion, "drunk: again")
	p.served.append(&"farmer")
	check_eq(main.visit.potion_asked(p, bag), &"", "handed over: nobody asks")
	p.served.clear()
	p.day_tier = 0
	p.day = today + 1
	check_eq(row.call(), asks, "the next day's")
	p.served.append(&"farmer")
	check_eq(row.call(), "", "served")
	p.served.clear()
	var day: int = p.day
	p.day = 1
	check_eq(row.call(), "", "a new world's first day has enough to say")
	p.day = day
	for words: String in [NamesKo.HINT_LAMPS] + VillagerTalk.IDS.map(func(id: StringName) -> String: return NamesKo.HINT_ASKS.format({"who": NamesKo.villager(id)})):
		check(UiText.width(words) + 2 * Hud.NEXT_STEP_PAD <= Config.VIEW_SIZE.x / 2, "'%s' stays in the middle half (%d px)" % [words, UiText.width(words)])


## Below as the day breaks, or as the game opens there: the same words as a note, once, after the fight, and not by his bag nor the leader's room.
func _check_told_below(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	var asks: String = Main.asks_row(&"farmer")
	var look: Callable = func() -> String:  # with nothing else to read
		main._ticks_run = 0
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._tell_what_waits()
		main.hud.say_kept_back()
		return " / ".join(main.hud._note_texts)
	var dawn: Callable = func() -> void:
		p.day += 1
		p.served.clear()
		main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
		main.hud._kept_back.clear()  # the pilgrim's night
	dawn.call()
	check_eq(look.call(), "", "up in the village the row says it, no note")
	main.travel(Config.MAP_DUNGEON)
	var stood: Vector2 = main.player.sim_position
	var d: WorldData = main.player.data
	dawn.call()
	main.hud.fighting = true
	check_eq(look.call(), "", "not in a fight")
	main.hud.fighting = false
	check_eq([look.call(), look.call()], [asks, ""], "after it, once")
	dawn.call()
	var had: Inventory = Inventory.new()
	had.add(&"log", 4)
	var fell: WorldItems.Outcome = WorldItems.death_drop(d, stood, had)  # as a death leaves it (_on_died)
	main._world_of(main.player).apply_edits(fell.edits)
	check_eq([fell.ok(), look.call()], [true, ""], "a bag of his lies there: not called away")
	main._world_of(main.player).apply_edits(WorldItems.open_bag(d, had, fell.edits[0].cell).edits)
	main.player.sim_position = main.boss_fight().room.home_feet() + Vector2(0, (Main.WAITS_LEADER_TILES - 1.0) * Config.TILE)
	check_eq(look.call(), "", "nor from before the leader's room")
	main.player.sim_position = stood
	check_eq(look.call(), asks, "then he is told")
	dawn.call()
	p.served.append(&"farmer")
	check_eq(look.call(), "", "served: nothing")
	dawn.call()
	main.hud.fighting = true
	look.call()
	main.hud.fighting = false
	main.travel(Config.MAP_SURFACE)
	check_eq(look.call(), "", "he went up before it was said")
	main.travel(Config.MAP_DUNGEON)
	var day: int = p.day
	p.day = 0
	dawn.call()
	check_eq(look.call(), "", "the first day has enough to say")
	p.day = day
	while not LampEvening.awaits(main.world.data, main.sky_day()):
		p.day += 1
		if p.day > day + 40:
			break
	p.day -= 1
	dawn.call()
	check_eq(look.call(), NamesKo.HINT_LAMPS, "the lamps' evening comes first")
	main.travel(Config.MAP_SURFACE)


func _check_one_name(main: Main) -> void:
	main.world.data.collection.note_capture(&"lamp_fox")
	main.world.data.collection.note_capture(&"silver_stag")
	main.put_test_hello(&"farmer")
	SpeechBubble._last.hush()
	main.hello.met(&"farmer", main.visit.today)
	var feet: Vector2 = main.player.sim_position
	for i: int in 40:
		main._physics_process(1.0 / 60.0)
	check_eq(main.beasts.beasts.size(), 2, "two creatures live here")
	for i: int in 2:
		var b: VillageBeasts.Beast = main.beasts.beasts[i]
		b.greets_at = feet + Vector2(10 + 10 * i, 8)
		b.trail = [b.greets_at]
		b.led = true
		b.follows = 100
	for i: int in 60:  # they fade in where they are put
		main._physics_process(1.0 / 60.0)
	var tags: Array[HeadName] = main.folk.tags() + main.beasts.tags()
	var on: Array[String] = []
	for t: HeadName in tags:
		if t.visible:
			on.append(t.text)
	check_eq(on, [NamesKo.beast(&"lamp_fox")] as Array[String], "the nearest's name alone")
	# whom F is for
	var farmer: VillagerView = main.folk.views[0]
	var fox: VillageBeasts.Beast = main.beasts.beasts[0]
	var sector: int = main.player.aim_sector
	var shown: Callable = func(speaks: bool = false) -> String:
		farmer.bubble.visible = speaks
		farmer.show_name(true, feet)
		fox.tag.show_name(NamesKo.beast(fox.kind), true)
		main._name_one()
		return " ".join(tags.filter(func(t: HeadName) -> bool: return t.visible).map(func(t: HeadName) -> String: return t.text))
	var toward: Callable = func(at: Vector2) -> void:
		main.player.aim_sector = Aim.sector(at - main.player.sim_position)
	fox.greets_at = feet + Vector2(0, 14)
	farmer.position = feet + Vector2(0, -20)
	fox.sim.pos = feet + Vector2(0, 14)
	fox.view.position = fox.sim.pos
	toward.call(farmer.position)
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "F would speak to the farmer: his, the fox nearer or not")
	toward.call(fox.sim.pos)
	check_eq(shown.call(), NamesKo.beast(&"lamp_fox"), "F would stroke the fox: its own")
	farmer.position = feet + Vector2(0, 10)
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "both there: the villager first, as F has it")
	SpeechBubble._last = farmer.bubble
	check_eq(shown.call(true), "", "he speaks: none, not the fox's")
	# he looks away from both, who are as near as before
	toward.call(feet + Vector2(0, -20))
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "a moment longer the one F was for")
	for i: int in Main.F_NAME_TICKS:
		shown.call(true)
	check_eq(shown.call(true), NamesKo.beast(&"lamp_fox"), "F for neither: the nearest that shows")
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "and when he has spoken his again: the nearer")
	# F for the fox no more, the farmer nearer
	farmer.position = feet + Vector2(0, -8)
	toward.call(fox.sim.pos)
	check_eq(shown.call(), NamesKo.beast(&"lamp_fox"), "the fox's again")
	var at: Vector2 = fox.sim.pos
	main.beasts.beasts[1].sim.pos = feet + Vector2(200, 0)
	fox.sim.pos += Vector2(0, 200)
	var kept: int = 0
	while kept < 100 and shown.call() == NamesKo.beast(&"lamp_fox"):
		kept += 1
	check_eq(kept, Main.F_NAME_TICKS - 1, "F is for nobody: its name stays some ticks")
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "then it is the nearest's")
	fox.sim.pos = at
	check_eq(shown.call(), NamesKo.beast(&"lamp_fox"), "F is for the fox")
	main.player.vitals.life = Vitals.Life.DOWN
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "he lies there: F is for nobody, at once")
	main.player.vitals.life = Vitals.Life.ALIVE
	shown.call()
	var friend: Player = Player.new()
	friend.setup(main.world.data, "cleric", main.player.sim_position + Vector2(6, 0))
	friend.vitals.life = Vitals.Life.DOWN
	main.allies.append(friend)
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "one lies beside him: F is the revive's, and the nearest's name shows")
	main.allies.erase(friend)
	friend.free()
	farmer.position = feet + Vector2(0, 10)
	check_eq(shown.call(), NamesKo.villager(&"farmer"), "F is for the farmer")
	main.folk._last[0].dances = true
	check_eq(shown.call(), "", "in the ring he has no name, and no other's shows for his")
	main.folk._last[0].dances = false
	main.player.aim_sector = sector
