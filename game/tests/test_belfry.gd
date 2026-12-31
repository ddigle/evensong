extends "res://tests/base_test.gd"
## The village's bell tower (Belfry): when it begins, the four shares of a stage, the dawn that builds, where it stands, what the villagers say, and the bell.

const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.RIVER]
## They are all about at this hour.
const NOON: int = 18000


func run() -> Array[String]:
	_check_shares()
	_check_begins()
	for kind: int in KINDS:
		_check_site(kind)
	_check_refit()
	_check_talk()
	for kind: int in KINDS:
		await _check_played(kind)
	return failures


## A village of `kind` with the altar at `tier` and every house of that tier up.
func _village(kind: int, tier: int = 2) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	_raise(d)
	return d


func _raise(d: WorldData) -> void:
	for e: EditLog.WorldEdit in Village.raise_edits(d, d.progress.altar_tier, [] as Array[Vector2], WorldItems.reserved_feet(d)):
		EditLog.apply_to_data(d, e)


func _bag(rows: Dictionary[StringName, int]) -> Inventory:
	var inv: Inventory = Inventory.new()
	for item: StringName in rows:
		check_eq(inv.add(item, rows[item]), 0, "room for %s" % item)
	return inv


func _give_all(p: WorldProgress) -> void:
	for id: StringName in VillagerTalk.IDS:
		var r: VillagerTalk.Request = Belfry.share(p, id)
		check_eq(Belfry.give(p, id, _bag({r.item: r.count})), "", "%s gives" % id)


func _check_shares() -> void:
	var p: WorldProgress = WorldProgress.new()
	check(Belfry.left(p).is_empty() and Belfry.share(p, &"farmer") == null and Belfry.stage(null) == 0, "not begun: no shares")
	p.tales[Belfry.KEY] = Belfry.SIXTEEN
	var r: VillagerTalk.Request = Belfry.share(p, &"farmer")
	check_eq([r.item, r.count], [&"log", 20], "the first stage's logs")
	p.people = 4
	check_eq([Belfry.share(p, &"farmer").count, Belfry.share(p, &"smith").count], [35, 6], "four players: 1.75 times, a part counts as one")
	p.people = 1
	var short: Inventory = _bag({&"log": 19})
	check(Belfry.give(p, &"farmer", short) == VillagerTalk.WHY_SHORT and short.count_of(&"log") == 19 and not Belfry.given(p, &"farmer"), "one short: nothing leaves the bag")
	var bag: Inventory = _bag({&"log": 50})
	var was: int = p.revision
	check(Belfry.give(p, &"farmer", bag).is_empty() and bag.count_of(&"log") == 30 and p.revision > was, "his twenty leave it")
	check(Belfry.give(p, &"farmer", bag) == Belfry.WHY_NONE and bag.count_of(&"log") == 30, "not twice in a stage")
	check_eq([Belfry.left(p), Belfry.given_by(p)], [[&"innkeeper", &"smith", &"miller"] as Array[StringName], [&"farmer"] as Array[StringName]], "three are left")
	var d: WorldData = _village(Village.Kind.OAK)
	d.progress.tales[Belfry.KEY] = p.tale(Belfry.KEY)
	check(not Belfry.dawn(d) and Belfry.stage(d.progress) == 1, "a dawn with shares open: it waits")
	var all: Dictionary[StringName, int] = {}
	d.progress.tales[Belfry.KEY] = Belfry.SIXTEEN
	for stage: int in range(1, Belfry.STAGES + 1):
		check(Belfry.stage(d.progress) == stage and Belfry.left(d.progress).size() == 4 and not Belfry.stands(d.progress), "stage %d: four shares" % stage)
		for id: StringName in VillagerTalk.IDS:
			var its: VillagerTalk.Request = Belfry.share(d.progress, id)
			all[its.item] = all.get(its.item, 0) + its.count
		_give_all(d.progress)
		check(Belfry.stage(d.progress) == stage and Belfry.left(d.progress).is_empty(), "stage %d: given, and not built before the dawn" % stage)
		check(Belfry.dawn(d), "stage %d: the dawn builds" % stage)
	check(Belfry.stands(d.progress) and Belfry.left(d.progress).is_empty() and not Belfry.dawn(d), "it stands, and asks for nothing more")
	check_eq(all, {&"log": 120, ItemDB.MONEY: 700, &"ingot_copper": 18, &"planks": 120} as Dictionary[StringName, int], "all of it together")
	check(d.progress.tale(Belfry.KEY) <= WorldProgress.TALE_MAX, "its number fits the file's cell")


func _check_begins() -> void:
	for kind: int in [Village.Kind.OAK, Village.Kind.RIVER, Village.Kind.NEAR, Village.Kind.FRONT] as Array[int]:
		for tier: int in [1, 2] as Array[int]:
			var d: WorldData = _village(kind, tier)
			var due: bool = tier == 2 and Belfry.AT.has(kind)
			check_eq(Belfry.dawn(d), due, "%s, tier %d: whether it begins" % [Village.Kind.keys()[kind], tier])
			check_eq(Belfry.stage(d.progress), 1 if due else 0, "%s, tier %d: its stage" % [Village.Kind.keys()[kind], tier])
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.OAK)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 2
	check(not Belfry.dawn(d), "the houses are not up: the four do not live here yet")
	d = _village(Village.Kind.OAK)
	var put: Callable = func(e: EditLog.WorldEdit) -> void: EditLog.apply_to_data(d, e)
	check(Morning.break_on(d, [], [], put).tower == 0 and Belfry.stage(d.progress) == 0, "a session's morning does not begin it")
	check(Morning.break_on(d, [], [], put, false, true).tower == 1 and Belfry.stage(d.progress) == 1, "one alone does")


## Its site is taken by nothing else, waits till it has begun, and shuts nobody out of anything.
func _check_site(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	var d: WorldData = _village(kind)
	var l: Village.Layout = Village.layout(kind)
	for c: Vector2i in Belfry.cells(kind):
		check(l.under.has(c) and not l.ways.has(c) and not l.solid_at.has(c), "%s: %s is village floor and nobody's way" % [name, c])
		check(not Feast.tiles(d).has(Village.origin_of(d) + c), "%s: %s is not danced on" % [name, c])
	check(not Village.raised(d, Belfry.PLOT) and Village.waiting_plots(d, 2).is_empty(), "%s: nothing is due before it begins" % name)
	var lamps: Array[int] = _by_lamps(d)
	for e: EditLog.WorldEdit in Merchant.settle_edits(d, WorldItems.reserved_feet(d)):
		EditLog.apply_to_data(d, e)
	check(Belfry.dawn(d) and Village.waiting_plots(d, 2) == ([Belfry.PLOT] as Array[StringName]), "%s: begun, it is due" % name)
	_raise(d)
	check(Village.raised(d, Belfry.PLOT), "%s: it stands, the merchant and the altar's places where they are" % name)
	check(Merchant.reachable(d, Merchant.tile_of(d)), "%s: he is reached" % name)
	if kind == Village.Kind.OAK:
		check(_wide_way(d, Vector2i(26, 22), Vector2i(42, 22)), "OAK: three abreast from the altar past it to the road east")
	check(lamps.all(func(n: int) -> bool: return n > 0) and _by_lamps(d).all(func(n: int) -> bool: return n > 0), "%s: every lamp too (%s, %s)" % [name, lamps, _by_lamps(d)])


## Whether a square of three by three open tiles gets from about `from` to about `to`, both in the village's tiles.
func _wide_way(d: WorldData, from: Vector2i, to: Vector2i) -> bool:
	var grid: PackedByteArray = d.blocked_grid()
	var o: Vector2i = Village.origin_of(d)
	var open: Callable = func(c: Vector2i) -> bool:
		for i: int in 9:
			var t: Vector2i = c + o + Vector2i(i % 3 - 1, i / 3 - 1)
			if not d.in_bounds(t) or grid[t.y * d.size.x + t.x] != 0:
				return false
		return true
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var next: Array[Vector2i] = [from]
	while not next.is_empty():
		var c: Vector2i = next.pop_back()
		if c == to:
			return true
		for s: Vector2i in DungeonGen.STEPS:
			if Rect2i(Vector2i.ZERO, Village.layout_of(d).size).has_point(c + s) and not seen.has(c + s) and open.call(c + s) == true:
				seen[c + s] = true
				next.append(c + s)
	return false


## How many tiles one walks to from the altar's first place each of the village's lamps is lit from.
func _by_lamps(d: WorldData) -> Array[int]:
	var grid: PackedByteArray = d.blocked_grid()
	var first: Vector2i = Aim.feet_cell(WorldItems.reserved_feet(d)[1])
	var seen: Dictionary[Vector2i, bool] = {first: true}
	var next: Array[Vector2i] = [first]
	while not next.is_empty():
		var c: Vector2i = next.pop_back()
		for s: Vector2i in DungeonGen.STEPS:
			var t: Vector2i = c + s
			if Village.near(d, t, 6) and not seen.has(t) and grid[t.y * d.size.x + t.x] == 0:
				seen[t] = true
				next.append(t)
	var out: Array[int] = []
	for post: LampEvening.Post in LampEvening.posts_of(d):
		out.append(seen.keys().filter(func(c: Vector2i) -> bool: return Villagers.feet(c).distance_to(post.foot) <= LampEvening.REACH).size())
	return out


## The river village is laid out anew when a world is opened that has it as an earlier plan did (Village.refit): the tower's cells are no such thing.
func _check_refit() -> void:
	var d: WorldData = _village(Village.Kind.RIVER)
	Belfry.dawn(d)
	_raise(d)
	check(not Village._is_stale(d) and not Village.refit(d) and Village.raised(d, Belfry.PLOT), "a world opened again: it stands")
	var well: Vector2i = Village.origin_of(d) + Village.layout_of(d).solid[0]
	d.set_value(WorldData.Layer.PLACEABLE, well, WorldData.PLACEABLE_NONE)
	check(Village.refit(d) and Village.raised(d, Belfry.PLOT), "and through a new plan")


func _say(v: VillagerTalk.Visit, id: StringName, p: WorldProgress, bag: Inventory) -> VillagerTalk.Reply:
	return v.talk(id, p, bag, DayClock.Phase.DAY)


func _check_talk() -> void:
	var d: WorldData = _village(Village.Kind.OAK)
	var p: WorldProgress = d.progress
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5, true, d)
	var bag: Inventory = _bag({&"log": 70, &"planks": 70})
	Belfry.dawn(d)
	var words: Array[String] = []
	for id: StringName in VillagerTalk.IDS:
		check(v.open_share(id, p) == null and v.open_request(id, p) != null, "%s: his request of the day goes first" % id)
		p.serve(id)
	var first: VillagerTalk.Reply = _say(v, &"miller", p, bag)
	check_eq(first.text, NamesKo.TOWER_BEGINS, "the miller begins")
	check(v.prompt(&"farmer", p, bag) == NamesKo.TALK, "the farmer's share is not known yet")
	check_eq(v.share_held(p, bag, func(_id: StringName) -> bool: return true), &"farmer", "but it is in the bag")
	check_eq(v.share_held(p, bag, func(id: StringName) -> bool: return id != &"farmer"), &"miller", "he is indoors: the next")
	var asks: VillagerTalk.Reply = _say(v, &"farmer", p, bag)
	check(asks.share == null and asks.text == NamesKo.tower_ask(&"farmer", Belfry.share(p, &"farmer")) and bag.count_of(&"log") == 70, "he asks first: %s" % asks.text)
	check_eq(v.prompt(&"farmer", p, bag), "건네기 · 통나무 20 · 종루", "then F hands it over, and says what")
	var gave: VillagerTalk.Reply = _say(v, &"farmer", p, bag)
	check(gave.share != null and gave.text == NamesKo.TOWER_THANKS and bag.count_of(&"log") == 50 and Belfry.given(p, &"farmer"), "twenty of them")
	check_eq(NamesKo.tower_gave(gave.share, Belfry.left(p).size()), "종루에 통나무 20개를 보탰습니다 · 남은 몫 셋", "the note")
	check(v.prompt(&"farmer", p, bag) == NamesKo.TALK, "no more from him")
	_say(v, &"innkeeper", p, bag)
	check_eq(v.prompt(&"innkeeper", p, bag), "말 걸기 · 종루 · 은화 0/100", "what is short")
	for i: int in 8:
		words.append(_say(v, &"innkeeper", p, bag).text)
	check_eq(words.count(NamesKo.tower_ask(&"innkeeper", Belfry.share(p, &"innkeeper"))), 4, "she asks every other time")
	p.tales[Belfry.KEY] = 2 * Belfry.SIXTEEN
	check_eq(_say(v, &"farmer", p, bag).text, NamesKo.tower_ask(&"farmer", Belfry.share(p, &"farmer")), "the next stage: he asks anew before he takes it")
	p.tales[Belfry.KEY] = (Belfry.STAGES + 1) * Belfry.SIXTEEN
	check(_say(v, &"miller", p, bag).text != NamesKo.TOWER_STANDS, "it has stood for days")
	v.tower_on = p.day
	check_eq(_say(v, &"miller", p, bag).text, NamesKo.TOWER_STANDS, "the day it stands")
	check(_say(v, &"miller", p, bag).text != NamesKo.TOWER_STANDS, "once")
	var session: VillagerTalk.Visit = VillagerTalk.Visit.new(5, false, d)
	p.tales[Belfry.KEY] = Belfry.SIXTEEN
	for i: int in 6:
		for id: StringName in VillagerTalk.IDS:
			var r: VillagerTalk.Reply = session.talk(id, p, bag, DayClock.Phase.DAY)
			check(r.share == null and r.text != NamesKo.TOWER_BEGINS and not r.text.contains("종루"), "a session: %s says nothing of it (%s)" % [id, r.text])
	check(bag.count_of(&"log") == 50 and session.prompt(&"farmer", p, bag) == NamesKo.TALK, "a session: nothing is handed over")


func _look(main: Main) -> void:
	main._feast_wait = 0
	main.step_folk()


## The next dawn, and what is told of that morning.
func _dawn(main: Main) -> PackedStringArray:
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.step_day()
	main.raise_village()
	_look(main)
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	return _told(main)


## In the game: from the dawn that stakes the site out to the evening the bell rings, below too.
func _check_played(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	Village.new_kind = kind
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	var yard: VillageView = main.world.village
	p.altar_tier = 2
	main.raise_village()
	_look(main)
	check(yard._tower == 0 and yard._tower_seen.is_empty(), "%s: nothing there" % name)
	var way: Vector2 = Belfry.foot(d) - main.player.sim_position
	check(_dawn(main).has(NamesKo.tower_dawn(1, way)), "%s: the morning tells of the site (%s)" % [name, _told(main)])
	check(yard._tower == 1 and Village.raised(d, Belfry.PLOT), "%s: staked out" % name)
	for id: StringName in VillagerTalk.IDS:
		p.serve(id)
	main.player.inventory.add(&"log", 25)
	main.day_clock.set_ticks(NOON)
	_look(main)
	_look(main)  # who is out is known a step later
	check_eq(main._village_says(), NamesKo.tower_hint(&"farmer"), "%s: the row says whose is in the bag" % name)
	main.talk_to(&"farmer")
	main.talk_to(&"farmer")
	_look(main)
	check(Belfry.given(p, &"farmer") and yard._tower_piles.size() == 1 and _told(main).has(NamesKo.tower_gave(_share(&"log", 20), 3)), "%s: his share lies there" % name)
	check(main._favour_unsaved, "%s: and is written down" % name)
	check(not _dawn(main).has(NamesKo.tower_dawn(2, way)) and yard._tower == 1, "%s: a dawn with three open: no further" % name)
	var saved: WorldSave.Saved = WorldSave.read(main.capture_world())
	var again: WorldData = saved.maps[Config.MAP_SURFACE]
	check(saved.ok() and not Village.refit(again) and Village.raised(again, Belfry.PLOT) and again.progress.tale(Belfry.KEY) == p.tale(Belfry.KEY),
		"%s: saved and read: the site and his share are there (%d, %d)" % [name, again.progress.tale(Belfry.KEY), p.tale(Belfry.KEY)])
	p.tales.erase(Belfry.KEY)
	_look(main)
	check(yard._tower == 1, "%s: a guest, who is not told its stage, sees at least the stakes" % name)
	p.tales[Belfry.KEY] = again.progress.tale(Belfry.KEY)
	for stage: int in range(1, Belfry.STAGES + 1):
		for id: StringName in Belfry.left(p):
			var r: VillagerTalk.Request = Belfry.share(p, id)
			Belfry.give(p, id, _bag({r.item: r.count}))
		_look(main)
		check_eq(yard._tower_piles.size(), 4, "%s: four shares lie there" % name)
		check(_dawn(main).has(NamesKo.tower_dawn(stage + 1, way)), "%s: the morning tells of stage %d (%s)" % [name, stage + 1, _told(main)])
		check(yard._tower == stage + 1 and yard._tower_piles.is_empty() and not yard._tower_seen.is_empty(), "%s: and it is seen" % name)
		check(yard._tower_seen[0].spec.key == Solids3D.TOWERS[stage] and yard._tower_seen.size() == (2 if stage == Belfry.STAGES else 1), "%s: as far as it is built (%s)" % [name, yard._tower_seen[0].spec.key])
		check(yard._tower_seen.all(func(e: SolidStage.Seen) -> bool: return e.spec != null and Solids3D.mesh(e.spec.key) != null), "%s: with models that are there" % name)
	main.day_clock.set_ticks(NOON)
	_look(main)
	main.talk_to(&"miller")
	check(main.folk.views.any(func(v: VillagerView) -> bool: return v.bubble.words == NamesKo.TOWER_STANDS), "%s: the miller says it rings tonight" % name)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON] as Array[int]:
		if map != Config.MAP_SURFACE:
			main.travel(map)
		var ev: StringName = &"belfry" if map == Config.MAP_SURFACE else &"belfry_below"
		main.hud._note_texts.clear()
		main.hud._kept_back.clear()
		var clock: int = Sfx._live.clock_ms
		Sfx._live.clock_ms = 1000
		var rang: int = Sfx._live.played.get(ev, 0)
		main._first_dusk_said = true
		main._note_daylight(DayClock.Phase.DAY, DayClock.Phase.DUSK)
		var swings: int = 0
		for i: int in Belfry.FIRST_TOLL + Belfry.TOLLS * Belfry.TOLL_TICKS:
			Sfx._live.clock_ms += 17
			main._ring_bell()
			swings += int(not yard._stage.struck.is_empty())
			yard._stage.struck.clear()
		check_eq(swings, Belfry.TOLLS if map == Config.MAP_SURFACE else 0, "%s: and swings as often, seen from map %d" % [name, map])
		check_eq(Sfx._live.played.get(ev, 0) - rang, Belfry.TOLLS, "%s: it rings three times on map %d" % [name, map])
		Sfx._live.clock_ms = clock
		check(_told(main).has(NamesKo.DUSK if map == Config.MAP_SURFACE else NamesKo.TOWER_BELL), "%s: and the evening is told on map %d (%s)" % [name, map, _told(main)])
	p.tales[Belfry.KEY] = Belfry.STAGES * Belfry.SIXTEEN
	main._note_daylight(DayClock.Phase.DAY, DayClock.Phase.DUSK)
	check(main._tolls == 0 and _told(main).has(NamesKo.DUSK), "%s: before it stands no bell" % name)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


func _share(item: StringName, n: int) -> VillagerTalk.Request:
	var r: VillagerTalk.Request = VillagerTalk.Request.new()
	r.item = item
	r.count = n
	return r


static func _told(main: Main) -> PackedStringArray:
	return PackedStringArray(Array(main.hud._note_texts) + main.hud._kept_back.map(main.hud._words_of).filter(func(t: String) -> bool: return not t.is_empty()))
