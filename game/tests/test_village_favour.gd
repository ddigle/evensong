extends "res://tests/base_test.gd"
## What the villagers do in return for a request (VillageFavour, Main._favour).



class NoWater:
	extends Farm

	func water(_feet: Vector2, _c: Vector2i) -> Farm.Result:
		return Farm.Result.refused("no")


func run() -> Array[String]:
	_check_words()
	_check_plots()
	await _check_played()
	_check_river_garden()
	await _check_river_played()
	return failures


func _oak() -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	return d


func _words(id: StringName, d: WorldData, below: WorldData, day: int = 1, feet: Vector2 = Vector2.ZERO, class_id: String = "paladin", watered: int = 0) -> String:
	return VillageFavour.words(id, d, below, day, feet, class_id, watered)


func _check_words() -> void:
	var d: WorldData = _oak()
	var skies: Dictionary[int, bool] = {}
	for day: int in range(1, 40):
		var kind: int = Weather.at(d.world_seed, day + 1, Config.DAY_TICKS / 8).kind()
		skies[Weather.kind_of(d.world_seed, day + 1, 0)] = true
		check_eq(_words(&"miller", d, null, day), NamesKo.FAVOUR_WEATHER[Weather.kind_of(d.world_seed, day + 1, 0)], "tomorrow morning's weather (%d)" % kind)
	check_eq(skies.size(), Weather.Kind.size(), "each weather comes")
	check(NamesKo.FAVOUR_WEATHER[Weather.Kind.RAIN].contains("비가") and NamesKo.FAVOUR_WEATHER[Weather.Kind.FOG].contains("안개") and NamesKo.FAVOUR_WEATHER[Weather.Kind.WIND].contains("바람이"), "in the order of Weather.Kind")
	d.layers[WorldData.Layer.PLACEABLE].fill(0)
	d.layers_changed()
	check_eq(_words(&"innkeeper", d, null), NamesKo.FAVOUR_NO_SHRINE, "no shrine stands")
	var here: Vector2 = Villagers.feet(Vector2i(60, 50))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(10, 50), WorldData.PLACEABLE_ASH_SHRINE)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(80, 50), WorldData.PLACEABLE_ASH_SHRINE)
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(60, 40), WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	check(_words(&"innkeeper", d, null, 1, here).contains(" 동쪽에"), "the nearest that stands: %s" % _words(&"innkeeper", d, null, 1, here))
	var b: WorldData = WorldData.new(Vector2i(60, 60))
	b.map_id = Config.MAP_DUNGEON
	check_eq(_words(&"smith", d, null) + _words(&"smith", d, b), "", "no dungeon, no stairs: nothing of it")
	b.put_placeable(Rect2i(Vector2i(30, 30), Config.EXIT_FOOTPRINT), WorldData.PLACEABLE_EXIT)
	check_eq(_words(&"smith", d, b, 1, Vector2.ZERO, "miner"), NamesKo.FAVOUR_NO_ORE, "nothing left")
	b.set_value(WorldData.Layer.ORE, Vector2i(31, 5), Walls.ORE_COPPER)
	check(_words(&"smith", d, b, 1, Vector2.ZERO, "miner").contains(" 북쪽에 구리"), "no iron: copper for a miner too")
	b.set_value(WorldData.Layer.ORE, Vector2i(5, 32), Walls.ORE_IRON)
	check(_words(&"smith", d, b, 1, Vector2.ZERO, "miner").contains(" 서쪽에 철"), "iron for a miner: %s" % _words(&"smith", d, b, 1, Vector2.ZERO, "miner"))
	check(_words(&"smith", d, b).contains(" 북쪽에 구리"), "copper for who cannot cut iron")
	check(_words(&"farmer", d, null, 1, here, "miner", 3).contains("3칸") and _words(&"farmer", d, null) == NamesKo.FAVOUR_UNSOWN, "the farmer tells what he watered, and that nothing is sown")


## Planted, growing, dry ones of the village's garden, WATERS at the most.
func _check_plots() -> void:
	var d: WorldData = _oak()
	var kind: int = Village.kind_of(d)
	var soil: Array[Vector2i] = []
	for off: Vector2i in Village.layout(kind).soil:
		soil.append(off + Village.origin_for(d.size, kind))
	check(soil.size() > VillageFavour.WATERS + 1, "a garden larger than what he waters: %d" % soil.size())
	check(VillageFavour.dry_plots(d).is_empty(), "nothing planted")
	check_eq(_words(&"farmer", d, null), NamesKo.FAVOUR_UNSOWN, "and he says so")
	d.set_value(WorldData.Layer.VEGETATION, soil[0], Farming.Field.new(Farming.KIND_NONE, 0, true).value())
	check(Farming.field_at(d, soil[0]) != null and _words(&"farmer", d, null) == NamesKo.FAVOUR_UNSOWN, "bare soil a can has wetted: still nothing sown")
	for f: Farming.Field in [Farming.Field.new(1, 1, true), Farming.Field.new(1, Farming.RIPE_STAGE)] as Array[Farming.Field]:
		d.set_value(WorldData.Layer.VEGETATION, soil[0], f.value())
		check_eq(_words(&"farmer", d, null), NamesKo.FAVOUR_NO_DRY, "sown, nothing to water: %d" % f.value())
	d.set_value(WorldData.Layer.VEGETATION, soil[0], Farming.Field.new(1, 1, true).value())
	d.set_value(WorldData.Layer.VEGETATION, soil[1], Farming.Field.new(1, Farming.RIPE_STAGE).value())
	d.set_value(WorldData.Layer.VEGETATION, soil[2], Farming.Field.new(1, 1, false, false, true).value())
	check(VillageFavour.dry_plots(d).is_empty(), "wet, ripe, withered: not those")
	d.set_value(WorldData.Layer.VEGETATION, soil[2], Farming.Field.new(1, 1).value())
	check_eq(VillageFavour.dry_plots(d), [soil[2]] as Array[Vector2i], "the dry one, not the bare ones beside it")
	for c: Vector2i in soil:
		d.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(2, 0).value())
	check_eq(VillageFavour.dry_plots(d).size(), VillageFavour.WATERS, "no more than a few")



## In the game: one of the others tells it in its bubble as the things change hands, once more at the next talk that day, and then talks as ever.
func _check_told(main: Main, id: StringName) -> void:
	var p: WorldProgress = main.world_progress()
	var its: Array[VillagerView] = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == id and v.visible)
	var r: VillagerTalk.Request = main.visit.open_request(id, p)
	if not check(its.size() == 1 and r != null, "%s is there and asks" % id):
		return
	main.talk_to(id)
	main.player.inventory.clear()
	main.player.inventory.add(r.item, r.count)
	var below: WorldData = main.worlds[Config.MAP_DUNGEON].data
	var words: String = VillageFavour.words(id, main.world.data, below, p.day, main.player.sim_position, main.player.class_id(), 0)
	check(not words.is_empty() and (id != &"smith" or words.contains("철이" if main.player.class_id() == "miner" else "구리가")), "%s has something to tell in a new world, iron to a miner only: %s" % [id, words])
	var silver: int = main.player.inventory.count_of(ItemDB.MONEY)
	for again: String in ["handed over", "asked again"] as Array[String]:
		its[0].bubble.hush()
		main.folk._hails.clear()
		main.talk_to(id)
		check_eq(its[0].bubble.lines, SpeechBubble.lines_of(words), "%s, %s" % [id, again])
		check(its[0].bubble.visible, "%s, %s: said" % [id, again])
		var glad: Array[int] = main.folk._hails.values().filter(func(age: int) -> bool: return age < 0)
		check_eq(glad.size(), 1 if again == "handed over" else 0, "%s, %s: hops once he has it" % [id, again])
		for age: int in glad:
			check(range(age, 0).all(func(t: int) -> bool: return VillagerHello.hop(t) == 0.0), "%s: and stands till then (%d ticks)" % [id, -age])
	check_eq(main.player.inventory.count_of(ItemDB.MONEY), silver + r.reward, "%s pays once" % id)
	main.talk_to(id)
	check(its[0].bubble.lines != SpeechBubble.lines_of(words), "%s: and then as ever" % id)
	main.visit.told_favour(id, p)
	p.day += 1
	check(not main.visit.tells_again(id, p), "%s: not the next day" % id)
	p.day -= 1



## Day after day the same shrine: told once, then the innkeeper gives its thanks, and tells it all the same to whoever talks to it once more. Another shrine,
## one fewer (the next on the same side) and another side are told at once.
func _check_same(main: Main, its: VillagerView) -> void:
	var d: WorldData = main.world.data
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	var p: WorldProgress = main.world_progress()
	var day: int = p.day
	main.visit._told_last.clear()
	for row: Array in [["the first day", [6], true], ["the same", [6], false], ["and the same", [6], false], ["one more on that side", [6, 9], true],
			["those two", [6, 9], false], ["the nearer one broken", [9], true], ["the other side", [-7], true], ["none", [], true], ["none still", [], false]]:
		d.layers[WorldData.Layer.PLACEABLE].fill(0)
		for x: int in row[1]:
			d.set_value(WorldData.Layer.PLACEABLE, here + Vector2i(x, 0), WorldData.PLACEABLE_ASH_SHRINE)
		p.day += 1
		p.served.clear()
		var asked: VillagerTalk.Request = main.visit.open_request(&"innkeeper", p)
		if not check(asked != null, "%s: it asks" % row[0]):
			continue
		var r: VillagerTalk.Reply = VillagerTalk.given(&"innkeeper", asked, p)
		var tip: String = main._favour_words(&"innkeeper")
		main._thanked(&"innkeeper", r, tip)
		check_eq(its.bubble.lines, SpeechBubble.lines_of(tip if row[2] else r.text), "%s: %s" % [row[0], "told" if row[2] else "its thanks"])
		main.talk_to(&"innkeeper")
		if not row[2]:
			check(its.bubble.words != tip and its.bubble.words != r.text and not its.bubble.words.is_empty(), "%s: talked to again, another word first: %s" % [row[0], its.bubble.words])
			main.talk_to(&"innkeeper")
		check_eq(its.bubble.words, tip, "%s: asked again, told in any case" % row[0])
	p.day = day


## Between the telling and the second time the shrines fall: the innkeeper says how it is then.
func _check_changed(main: Main) -> void:
	var d: WorldData = main.world.data
	var its: VillagerView = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == &"innkeeper")[0]
	var said: Array[PackedStringArray] = []
	for left: int in [2, 1, 0] as Array[int]:
		d.layers[WorldData.Layer.PLACEABLE].fill(0)
		for i: int in left:  # the nearer one, to the east, falls first
			d.set_value(WorldData.Layer.PLACEABLE, Aim.feet_cell(main.player.sim_position) + (Vector2i(-12, 0) if i == 0 else Vector2i(6, 0)), WorldData.PLACEABLE_ASH_SHRINE)
		main.visit.told_favour(&"innkeeper", main.world_progress())
		main.talk_to(&"innkeeper")
		said.append(its.bubble.lines)
	_check_same(main, its)
	check(" ".join(said[0]).contains(" 동쪽에") and " ".join(said[1]).contains(" 서쪽에") and " ".join(said[2]) == NamesKo.FAVOUR_NO_SHRINE, "as it is when he asks again: %s" % [said])


## In the game: the farmer's request handed over, his plots are wet and stay so; the next talk that day waters no more.
func _check_played() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var kind: int = Village.kind_of(d)
	for off: Vector2i in Village.layout(kind).soil:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, off + Village.origin_for(d.size, kind), Farming.Field.new(1, 0).value()))
	var farm: Farm = main.farms[Config.MAP_SURFACE]
	farm.setup(d)
	var r: VillagerTalk.Request = main.visit.open_request(&"farmer", main.world_progress())
	check(r != null, "he asks for something")
	main.player.inventory.clear()
	main.player.inventory.add(r.item, r.count)
	main.talk_to(&"farmer")
	var wet: Callable = func() -> int:
		return Village.layout(kind).soil.filter(func(off: Vector2i) -> bool: return Farming.field_at(d, off + Village.origin_for(d.size, kind)).wet).size()
	check_eq(wet.call(), 0, "told of it: nothing yet")
	main.talk_to(&"farmer")
	check_eq(wet.call(), VillageFavour.WATERS, "handed over: he waters")
	for i: int in 60:
		for e: EditLog.WorldEdit in farm.step():
			main.world.apply_edit(e)
	check_eq(wet.call(), VillageFavour.WATERS, "and they stay wet a while, as if a can had done it")
	main.talk_to(&"farmer")
	check_eq(wet.call(), VillageFavour.WATERS, "once a request")
	# a farm that refuses: nothing is watered and nothing told of
	for off: Vector2i in Village.layout(kind).soil:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, off + Village.origin_for(d.size, kind), Farming.Field.new(1, 0).value()))
	main.farms[Config.MAP_SURFACE] = NoWater.new(d)
	check_eq(main._favour(&"farmer"), NamesKo.FAVOUR_NO_DRY, "refused: not told as done")
	main.farms.erase(Config.MAP_SURFACE)
	check(main._favour(&"farmer").contains("%d칸" % VillageFavour.WATERS) and main.farms.has(Config.MAP_SURFACE), "no farm yet: made")
	main.world_progress().altar_tier = Config.ALTAR_TIER_MAX
	main.raise_village(true)
	main.day_clock.set_ticks(20000)
	main.step_folk()
	var was: String = main.player.class_id()
	for class_id: String in ["paladin", "miner"] as Array[String]:
		main.player.character.class_id = class_id
		main.world_progress().served.clear()
		main.visit._told_last.clear()  # another player's game
		for id: StringName in [&"smith", &"innkeeper", &"miller"] as Array[StringName]:
			_check_told(main, id)
	main.player.character.class_id = was
	_check_changed(main)
	# --test-favour: the same for a picture, each where the clock has it
	main.world_progress().altar_tier = Config.ALTAR_TIER_MAX
	main.day_clock.set_ticks(20000)
	for id: StringName in VillagerTalk.IDS:
		if main.world_progress().served.has(id):
			main.world_progress().served.erase(id)
		main.player.inventory.clear()
		main.put_test_favour(id)
		var its: Array[VillagerView] = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == id)
		check(main.world_progress().served.has(id) and its[0].position.distance_to(main.player.sim_position) <= 24.0, "--test-favour=%s: beside it, handed over" % id)
	check_eq(wet.call(), VillageFavour.WATERS, "sown anew, and his four are wet")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## The river village (--map=new): every plot of its garden is sown, watered, grown and reaped from a tile that can be walked to, by the hand of one who is no herbalist.
func _check_river_garden() -> void:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.RIVER)
	d.progress = WorldProgress.new()
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	var plots: Array[Vector2i] = VillageFavour._garden(d)
	check_eq(plots.size(), 10, "ten plots")
	var farm: Farm = Farm.new(d)
	farm.stage_ticks_base = 60
	var bag: Inventory = Inventory.new()
	bag.add(&"seed_healing", plots.size())
	var by: Dictionary[Vector2i, Vector2] = {}
	for c: Vector2i in plots:
		for s: Vector2i in DungeonGen.STEPS:
			if walk.has(c + s) and (not by.has(c) or not plots.has(c + s)):  # off the plots, if there is a way; one walks over them too
				by[c] = Villagers.feet(c + s)
		if not check(by.has(c), "%s: a place to stand beside it" % c):
			return
		_do(d, farm.plant(by[c], "paladin", bag, 0, c), "%s: sown" % c)
		check(not Farming.field_at(d, c).wet, "%s: dry" % c)
	for i: int in 100:
		_put(d, farm.step())
	check(plots.all(func(c: Vector2i) -> bool: return Farming.field_at(d, c).stage == 0), "without water nothing grows")
	for c: Vector2i in plots:
		_do(d, farm.water(by[c], c), "%s: watered" % c)
	for i: int in 60 * Farming.RIPE_STAGE + 10:
		_put(d, farm.step())
	bag.clear()
	for c: Vector2i in plots:
		var f: Farming.Field = Farming.field_at(d, c)
		check(f.ripe() and not f.withered, "%s: ripe, not withered" % c)
		_do(d, farm.harvest(by[c], "paladin", bag, c), "%s: reaped" % c)
	check_eq(bag.count_of(Farming.HERBS[Farming.KIND_HEALING]), plots.size() * Config.CROP_HARVEST_HERBS, "all of it in the bag")


func _put(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(d, e)


func _do(d: WorldData, r: Farm.Result, what: String) -> void:
	check(r.ok(), "%s: %s" % [what, r.why])
	_put(d, r.edits)


## There too the farmer waters in return: four of the dry plots, then the ones that are left, and says how many; with none dry he says that.
func _check_river_played() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	check_eq(main._favour(&"farmer"), NamesKo.FAVOUR_UNSOWN, "river: nothing sown")
	for c: Vector2i in VillageFavour._garden(d):
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, Farming.Field.new(1, 0).value()))
	main.farms[Config.MAP_SURFACE].setup(d)
	main.day_clock.set_ticks(9000)
	main.step_folk()
	var r: VillagerTalk.Request = main.visit.open_request(&"farmer", main.world_progress())
	main.player.inventory.clear()
	main.player.inventory.add(r.item, r.count)
	main.talk_to(&"farmer")
	main.talk_to(&"farmer")
	var his: VillagerView = main.folk.views.filter(func(v: VillagerView) -> bool: return v.id == &"farmer")[0]
	check_eq(his.bubble.lines, SpeechBubble.lines_of(NamesKo.FAVOUR_WATERED.format({"n": VillageFavour.WATERS})), "river: handed over, he says what he watered")
	var dry: int = 10 - VillageFavour.WATERS
	while dry > 0:
		var n: int = mini(dry, VillageFavour.WATERS)
		check_eq(main._favour(&"farmer"), NamesKo.FAVOUR_WATERED.format({"n": n}), "river: %d more" % n)
		dry -= n
	check_eq(main._favour(&"farmer"), NamesKo.FAVOUR_NO_DRY, "river: none dry")
	# With nothing to water day after day he says so once, then gives his thanks; when he has watered again, once more.
	var v: VillagerTalk.Visit = main.visit
	check_eq([NamesKo.FAVOUR_UNSOWN, NamesKo.FAVOUR_UNSOWN, NamesKo.FAVOUR_NO_DRY, NamesKo.FAVOUR_NO_DRY, "watered", NamesKo.FAVOUR_NO_DRY].map(
			func(w: String) -> bool: return v.same_again(&"farmer", VillageFavour.lasting(&"farmer", w, main.world.data))),
		[false, true, false, true, false, false], "the same again: not said")
	for again: bool in [false, true]:
		main.world_progress().served.clear()
		var asked: VillagerTalk.Request = main.visit.open_request(&"farmer", main.world_progress())
		var got: VillagerTalk.Reply = VillagerTalk.given(&"farmer", asked, main.world_progress())
		if not again:
			v._told_last.clear()
		main._thanked(&"farmer", got, NamesKo.FAVOUR_NO_DRY)
		check_eq(his.bubble.lines, SpeechBubble.lines_of(got.text if again else NamesKo.FAVOUR_NO_DRY), "again %s: %s" % [again, his.bubble.lines])
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
