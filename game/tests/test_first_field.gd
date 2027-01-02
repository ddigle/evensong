extends "res://tests/base_test.gd"
## The farmer's three seeds (FirstField, Main._step_first_field): given with his thanks, sown by hand, ripe while one is below, cut with his sickle.

const PM := preload("res://tests/test_prayer_main.gd")
const FarmingTest := preload("res://tests/test_farming.gd")
const At := FirstField.At


func run() -> Array[String]:
	_check_steps()
	var kind: Village.Kind = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	await _check_played("paladin")
	Village.new_kind = Village.Kind.OAK
	await _check_played("herbalist")
	Village.new_kind = kind
	return failures


## The number alone: nothing keeps its row up for good.
func _check_steps() -> void:
	var p: WorldProgress = WorldProgress.new()
	var to: Callable = func(was: At, garden: Vector3i, seeds: int, may_tell: bool = true, nights: int = 0) -> At:
		p.tales[FirstField.KEY] = was + nights * FirstField.NIGHT
		return FirstField.step(p, garden, seeds, may_tell)
	check_eq(to.call(At.GIVEN, Vector3i(9, 1, 0), 2), At.GIVEN, "two to sow yet")
	check_eq(to.call(At.GIVEN, Vector3i(7, 3, 0), 5), At.GROWS, "three sown, whatever else he carries")
	check_eq(to.call(At.GIVEN, Vector3i(9, 1, 0), 0), At.GROWS, "the rest sold: what is sown counts")
	check_eq(to.call(At.GIVEN, Vector3i(10, 0, 0), 0), At.GIVEN, "none in a bag and none sown: the night tells")
	check_eq(to.call(At.GIVEN, Vector3i(10, 0, 0), 3, true, FirstField.SOWS_NIGHTS), At.GIVEN, "never sown: his still")
	check(not FirstField.asks_to_sow(p), "but he is no longer asked to")
	check_eq(to.call(At.GIVEN, Vector3i(9, 1, 0), 2, true, FirstField.MOST_NIGHTS), At.GROWS, "sown late: it is looked after all the same")
	check_eq(p.tale(FirstField.KEY) / FirstField.NIGHT, 0, "for as long as any other")
	var night: Callable = func(was: At, sown: bool, seeds: int, stays: bool, nights: int = 0) -> Array:
		p.tales[FirstField.KEY] = was + nights * FirstField.NIGHT
		FirstField.night_over(p, sown, seeds, stays)
		return [FirstField.at(p), p.tale(FirstField.KEY) / FirstField.NIGHT]
	check_eq(night.call(At.GIVEN, false, 0, true), [At.OVER, 0], "sold or thrown away: over")
	check_eq(night.call(At.GIVEN, false, 0, false, 2), [At.NONE, 0], "gone with him: another is given three")
	check_eq(night.call(At.GIVEN, false, 3, false), [At.GIVEN, 1], "a friend has some")
	check_eq(night.call(At.GIVEN, true, 0, false), [At.GIVEN, 1], "one is sown")
	check_eq(night.call(At.GIVEN, false, 3, true, FirstField.MOST_NIGHTS), [At.GIVEN, FirstField.MOST_NIGHTS], "the number does not grow for ever")
	check_eq(to.call(At.GIVEN, Vector3i(0, 2, 0), 1), At.GROWS, "no room in the garden for the last")
	check_eq(to.call(At.GROWS, Vector3i(7, 1, 2), 0), At.GROWS, "one grows yet")
	check_eq(to.call(At.GROWS, Vector3i(7, 0, 3), 0, false), At.GROWS, "ripe by night, or in the middle of something: not told yet")
	check_eq(to.call(At.GROWS, Vector3i(7, 0, 3), 0), At.RIPE, "told when he may be")
	check_eq(to.call(At.GROWS, Vector3i(4, 3, 3), 0), At.RIPE, "three are enough, though he has sown more")
	check_eq(to.call(At.GROWS, Vector3i(7, 0, 0), 0), At.OVER, "withered, or cut by night: over")
	check_eq(to.call(At.RIPE, Vector3i(9, 0, 1), 3), At.RIPE, "one to cut yet")
	check_eq(to.call(At.RIPE, Vector3i(8, 2, 0), 3), At.OVER, "all cut, sown anew or not")
	check_eq(to.call(At.RIPE, Vector3i(7, 0, 3), 3, true, FirstField.MOST_NIGHTS), At.OVER, "never cut: no longer asked for")
	check(not FirstField.runs(p) and FirstField.at(p) == At.OVER, "and that is for good")
	for row: String in [NamesKo.field_row(At.GIVEN, "", 2), NamesKo.field_row(At.GIVEN, "남서쪽", 2), NamesKo.field_row(At.RIPE, "", 10), NamesKo.field_row(At.RIPE, "남서쪽", 10)]:
		check(UiText.width(row) + 2 * Hud.NEXT_STEP_PAD <= Config.VIEW_SIZE.x / 2, "'%s' stays in the middle half (%d px)" % [row, UiText.width(row)])
	check_eq([Shop.pays_for(Farming.SICKLE), Shop.offer_of(Farming.SICKLE)], [0, null], "his sickle is worth no silver")


func _check_played(who: String) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn(who)
	main.set_physics_process(false)
	main.player.local_input = false
	for id: int in main.arenas:
		main.arenas[id].spawning = false
	var hud: Hud = main.hud
	var p: WorldProgress = main.world_progress()
	var d: WorldData = main.world.data
	var inv: Inventory = main.player.inventory
	var farmer: Callable = func() -> String:
		var its: Array = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == &"farmer")
		var v: VillagerView = its[0]
		return " ".join(v.bubble.lines)
	var serve: Callable = func(day: int, spare: int = 0) -> void:
		p.day = day
		p.served.clear()
		main.day_clock.set_ticks(9000)
		main.step_folk()
		var r: VillagerTalk.Request = main.visit.open_request(&"farmer", p)
		inv.add(r.item, r.count + spare)
		main.talk_to(&"farmer")
		main.talk_to(&"farmer")
	serve.call(1)
	check(FirstField.at(p) == At.NONE and inv.count_of(FirstField.SEED) == 0, "%s: the first day has enough to learn" % who)
	for i: int in inv.size():
		if inv.stack_at(i) == null:
			inv.slots[i] = ItemStack.new(&"rare_essence", 1, ItemDB.Grade.NONE)
	inv.slots[inv.size() - 1] = null
	serve.call(2, 1)  # one of them is left, so its slot stays taken
	check(FirstField.at(p) == At.NONE and inv.count_of(FirstField.SEED) == 0 and p.served.has(&"farmer"), "%s: no room in the bag: his plain thanks, and another day" % who)
	inv.clear()
	_check_gifts(main)
	inv.clear()
	main.give_start_weapon(main.player, true)
	serve.call(3)
	var had: bool = who == Farming.HERB_CLASS
	check_eq([FirstField.at(p), inv.count_of(FirstField.SEED), inv.count_of(Farming.SICKLE)], [At.GIVEN, 3, 1], "%s: three seeds, and a sickle to cut them with" % who)
	check_eq(farmer.call(), " ".join(SpeechBubble.lines_of(NamesKo.FIELD_GIVEN if had else NamesKo.FIELD_SICKLE)), "%s: his words" % who)
	serve.call(3)
	check_eq(inv.count_of(FirstField.SEED), 3, "%s: once a world" % who)
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	check(main._field_row.contains("0/3"), "%s: the row: %s" % [who, main._field_row])
	var e: Main.Errand = main._errand()
	e.ask(&"potion_healing", true)
	var feet: Vector2 = main.player.sim_position
	check_eq(main._row_under(e), main._field_row, "%s: before the advice of the potions" % who)
	main.player.teleport(Vector2(SurfaceGen.entrance_rect(d).get_center() * Config.TILE) + Vector2(0, 3 * Config.TILE))
	e = main._errand()
	e.ask(&"potion_healing", true)
	check(not main._row_under(e).is_empty() and main._row_under(e) != main._field_row, "%s: but by the way down they come first" % who)
	main.player.teleport(feet)
	var garden: Array[Vector2i] = VillageFavour._garden(d)
	_use(main, FirstField.SEED, garden[0])
	_use(main, FirstField.SEED, garden[1])
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	check(main._field_row.contains("2/3") and Farming.field_at(d, garden[0]).wet, "%s: two sown, and watered: %s" % [who, main._field_row])
	_use(main, FirstField.SEED, garden[2])
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	check_eq([FirstField.at(p), main._field_row], [At.GROWS, ""], "%s: all sown: nothing more to do here" % who)
	var kept: WorldSave.Saved = WorldSave.read(main.capture_world())
	var again: WorldData = kept.maps[Config.MAP_SURFACE]
	check(FirstField.at(again.progress) == At.GROWS and FirstField.plots(again) == FirstField.plots(d), "%s: the world's file has it" % who)
	# Below meanwhile.
	main.travel(Config.MAP_DUNGEON)
	for id: int in main.arenas:
		main.arenas[id].spawning = false
	var from: int = main.day_clock.ticks
	hud._kept_back.clear()
	var waits: Callable = func() -> bool: return FirstField.at(p) == At.RIPE
	check(PM.step_until(main, waits, Farming.RIPE_STAGE * Config.CROP_STAGE_TICKS + 120), "%s: ripe with nobody by: %s" % [who, FirstField.plots(d)])
	print("  %s: ripe after %.1f min" % [who, (main.day_clock.ticks - from) / 3600.0])
	var told: Callable = func(text: String) -> int: return Array(hud._note_texts).count(text) + hud._kept_back.map(hud._words_of).count(text)
	check_eq(told.call(NamesKo.FIELD_RIPE), 1, "%s: told once down there: %s" % [who, hud._note_texts])
	main.travel(Config.MAP_SURFACE)
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	check(main._field_row.contains("3칸"), "%s: up again, the row: %s" % [who, main._field_row])
	var herbs: int = inv.count_of(&"wild_healing")
	for i: int in 3:
		_use(main, Farming.SICKLE, garden[i])
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	check_eq([inv.count_of(&"wild_healing") - herbs, FirstField.at(p), main._field_row], [3 * Config.CROP_HARVEST_HERBS, At.OVER, ""], "%s: six herbs, and it is over" % who)
	var table: bool = inv.has_seen(&"alchemy_table") or main._next_met.has(Crafting.ALCHEMY)
	check_eq([told.call(NamesKo.field_done(true)), told.call(NamesKo.field_done(false))], [1 if table else 0, 0 if table else 1], "%s: what they are good for, a table %s" % [who, table])
	check_eq(NamesKo.field_done(true), "첫 수확 · 한 칸에 씨앗 하나와 약초 둘 · 조제대에서 물약이 됩니다", "what a tile gives is told")
	check(Crafting.recipe(&"potion_healing_common").classes.is_empty() and 3 * Config.POTION_HERBS == 3 * Config.CROP_HARVEST_HERBS, "anyone brews three potions of them")
	p.tales.erase(FirstField.KEY)
	check(FirstField.gifts(d, inv).is_empty(), "%s: who has reaped here needs none" % who)
	# His praise: only of one he sees.
	for by: bool in [true, false]:
		var his: VillagerView = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == &"farmer")[0]
		his.bubble.hush()
		main.player.teleport(his.position + Vector2(20, 0) if by else Vector2(SurfaceGen.entrance_rect(d).get_center() * Config.TILE) + Vector2(0, 3 * Config.TILE))
		p.tales[FirstField.KEY] = At.RIPE
		var said: Callable = func() -> bool:
			his.bubble._process(1.0 / 60.0)
			return his.bubble.visible and his.bubble.words == NamesKo.FIELD_PRAISE
		check_eq([PM.step_until(main, said, Main.PRAISE_LOOKS * Main.ERRAND_LOOK_TICKS), FirstField.at(p)], [by, At.OVER], "%s: his praise, by him, after his hello: %s" % [who, by])
	# He sells them, or throws them away: with nobody to have handed them to, it is over there and then, and not to be had again for that.
	p.tales[FirstField.KEY] = At.GIVEN
	main._field.given(d, who)
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == FirstField.SEED:
			inv.slots[i] = null
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	check_eq(FirstField.at(p), At.OVER, "%s: all sold: over" % who)
	p.tales.erase(FirstField.KEY)
	main.put_test_seeds(true)
	PM.step_main(main, Main.ERRAND_LOOK_TICKS)
	main._update_next_step()
	check_eq(main.hud.next_hint, NamesKo.field_row(At.RIPE, "", 3), "%s: --test-seeds=ripe: by them, and the screen says so" % who)
	_check_told(main, who)
	main.queue_free()
	await await_frames(2)


## A guest's machine: it goes by the host's word (Main._field_heard), and what it shows is for who has seeds, or a sickle.
func _check_told(main: Main, who: String) -> void:
	var p: WorldProgress = main.world_progress()
	var inv: Inventory = main.player.inventory
	var look: Callable = func() -> String:
		main._ticks_run = 0
		main._step_first_field()
		return main._field_row
	var told: Callable = func(text: String) -> int: return Array(main.hud._note_texts).count(text) + main.hud._kept_back.map(main.hud._words_of).count(text)
	main.net.role = NetSession.Role.CLIENT
	main._field_knows = 0
	inv.clear()
	inv.add(Farming.SICKLE, 1)
	var before: int = told.call(NamesKo.FIELD_RIPE)
	main._field_heard(At.RIPE, false)
	check_eq([look.call(), told.call(NamesKo.FIELD_RIPE)], [NamesKo.field_row(At.RIPE, "", 3), before + 1], "%s, a guest: told that it is ripe" % who)
	main._field_heard(At.RIPE, false)
	look.call()
	check_eq(told.call(NamesKo.FIELD_RIPE), before + 1, "%s, a guest: once, though he is told again as he comes up" % who)
	main._field_heard(At.RIPE + FirstField.NIGHT, false)
	look.call()
	check_eq(told.call(NamesKo.FIELD_RIPE), before + 1, "%s, a guest: nor again after a night" % who)
	main._field_heard(At.GIVEN, false)
	check_eq(look.call(), "", "%s, a guest: a friend has the seeds" % who)
	inv.add(FirstField.SEED, 1)
	look.call()
	check(not main._field_row.is_empty(), "%s, a guest: so has he" % who)
	inv.clear()
	main._field_heard(At.RIPE, false)
	check_eq(look.call(), "", "%s, a guest: no sickle, no row" % who)
	for his: bool in [false, true]:
		main._field_heard(At.RIPE, false)
		main._field_praise = 0
		main._field_heard(At.OVER, his)
		check_eq([main._field_praise > 0, FirstField.at(p), look.call()], [his, At.OVER, ""], "%s, a guest: cut, by him %s" % [who, his])
	main.net.role = NetSession.Role.OFFLINE


## What he gives to whom (FirstField.gifts), on a day he gives.
func _check_gifts(main: Main) -> void:
	var d: WorldData = main.world.data
	var seeds: Array = [FirstField.SEED, FirstField.SEEDS]
	var sickle: Array = [Farming.SICKLE, 1]
	var its: Callable = func(tool: StringName, broken: bool = false) -> Array:
		var inv: Inventory = Inventory.new()
		if not tool.is_empty():
			inv.add(tool, 1)
			if broken:
				inv.stack_at(0).durability = 0
		return FirstField.gifts(d, inv)
	check_eq(its.call(&""), [seeds, sickle], "no sickle: his")
	check_eq(its.call(&"sickle_t1"), [seeds], "one of iron is a sickle")
	check_eq(its.call(&"sickle_t1", true), [seeds, sickle], "a broken one is none")
	var garden: Array[Vector2i] = VillageFavour._garden(d)
	var was: PackedInt32Array = []
	for i: int in garden.size() - FirstField.SEEDS + 1:
		was.append(d.get_value(WorldData.Layer.VEGETATION, garden[i]))
		d.set_value(WorldData.Layer.VEGETATION, garden[i], Farming.Field.new(1, 0).value())
	check_eq(its.call(&""), [], "no room in the garden: another day")
	for i: int in was.size():
		d.set_value(WorldData.Layer.VEGETATION, garden[i], was[i])
	check(SpeechBubble.lines_of(NamesKo.FIELD_SICKLE).size() <= 4 and SpeechBubble.lines_of(NamesKo.FIELD_GIVEN).size() <= 4, "his words fit in four lines")


## `item` in hand, one click on tile `c`, played to its end.
func _use(main: Main, item: StringName, c: Vector2i) -> void:
	var p: Player = main.player
	var slot: int = range(p.inventory.hotbar_size).filter(func(i: int) -> bool: return p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == item).front()
	p.inventory.select(slot)
	p.teleport(FarmingTest.feet_for(c))
	for i: int in 48:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, Vector2(c * Config.TILE) + Vector2(8, 8), true, i == 0, false, 1.0 / 60.0)
		main.step_farms()
