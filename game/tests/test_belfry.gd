extends "res://tests/base_test.gd"
## The village's bell tower (Belfry): when it begins, the four shares of a stage, the dawn that builds, where it stands, what the villagers say, and the bell.

const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.RIVER]
## They are all about at this hour.
const NOON: int = 18000


func run() -> Array[String]:
	_check_shares()
	_check_begins()
	_check_number()
	for kind: int in KINDS:
		_check_site(kind)
	_check_refit()
	_check_talk()
	_check_count()
	await _check_asked()
	await _check_row()
	await _check_name_row()
	await _check_name_row(true)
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
	# The silver axe's card at the anvil says what it is good for while wood is asked for, from the second stage on, and it fits; the sword's never does.
	var metal: Inventory = _bag({&"ingot_silver": 4, &"planks": 1})
	var now: int = Belfry.SIXTEEN
	for row: Array in [[0, false], [1, false], [2, true], [4, true], [5, false]] as Array[Array]:
		var at: int = row[0]
		var wants: bool = row[1]
		p.tales[Belfry.KEY] = now * at
		check(_says_wood(&"axe_t2", metal, p) == wants and not _says_wood(&"sword_t2", metal, p), "stage %d" % at)
	p.tales[Belfry.KEY] = now * 2 + Belfry._bit(&"farmer")
	check(_says_wood(&"axe_t2", metal, p), "the planks still")
	p.tales[Belfry.KEY] = now * 2 + Belfry._bit(&"farmer") + Belfry._bit(&"miller")
	check(not _says_wood(&"axe_t2", metal, p), "both given: nothing more to fell for")
	p.tales[Belfry.KEY] = now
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


func _says_wood(id: StringName, inv: Inventory, p: WorldProgress) -> bool:
	var c: InfoCard.Content = InfoCard.of_recipe(Crafting.recipe(id), "paladin", inv, p)
	check(InfoCard.height_of(c, InfoCard.rows_of(c).size()) <= InfoCard.BESIDE_MAX_H, "%s: the card fits" % id)
	return c.blocks.any(func(b: Array) -> bool: return b[0][0] == NamesKo.TOWER_AXE)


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
	check(Morning.break_on(d, [], [], put).tower == 1 and Belfry.stage(d.progress) == 1, "its morning begins it")
	check_eq([Morning.look(d, [], {}, 0).tower, Morning.look(d, [], {}, 1).tower, Morning.look(d, [], {}).tower], [1, 0, 0], "a guest who saw none before hears of it, one who did does not")


## Its number as the guests of a session have it.
func _check_number() -> void:
	var p: WorldProgress = WorldProgress.new()
	var its: WorldProgress = WorldProgress.new()
	for row: Array in [[0, 0], [16, 16], [31, 31], [16 * 4 + 5, 69], [80, 80], [7, 0], [83, 80], [255, 80]]:
		var had: int = row[0]
		var goes: int = row[1]
		p.tales[Belfry.KEY] = had
		check(Belfry.number(p) == goes and Belfry.is_number(Belfry.number(p)), "%d goes out as %d" % [had, Belfry.number(p)])
		Belfry.follow(its, Belfry.number(p))
		check(Belfry.stage(its) == Belfry.stage(p) and Belfry.given_by(its) == Belfry.given_by(p) and its.tales.has(Belfry.KEY) == (Belfry.stage(p) > 0), "%d: the guest has the same" % had)
	check([1, 15, 81, 255].all(func(n: int) -> bool: return not Belfry.is_number(n)), "what is none")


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
			words.append(r.text)
			check(r.share == null and (r.asked_share != null) == (i > 0 and VillagerTalk.held(bag, Belfry.ASKS[id]) >= Belfry.share(p, id).count and (id != &"miller" or i > 1)),
				"a session: %s asks, then the host is to be asked (%d)" % [id, i])
	check(words.count(NamesKo.TOWER_BEGINS) == 1 and bag.count_of(&"log") == 50 and Belfry.given_by(p).is_empty(), "a session: the miller begins there too, and nothing is taken here")
	check_eq(session.prompt(&"farmer", p, bag), "건네기 · 통나무 20 · 종루", "a session: F says the same")


## `n` logs out of `bag`.
func _out(bag: Inventory, n: int) -> void:
	VillagerTalk.take(bag, _share(&"log", n))


## How far he is with a share: told as more is gathered, once it was told of, and not as the same things are moved about.
func _check_count() -> void:
	var d: WorldData = _village(Village.Kind.OAK)
	var p: WorldProgress = d.progress
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5, true, d)
	var bag: Inventory = _bag({&"log": 4})
	Belfry.dawn(d)
	var says: Callable = func(moved: bool = false) -> Array:
		return v.gathered_shares(p, bag, moved).map(func(e: VillagerTalk.Errand) -> String: return NamesKo.tower_count(e))
	says.call()
	bag.add(&"log", 1)
	check_eq([says.call(), v.nearest_share(p, bag)], [[], null], "nobody told of his share yet")
	v._shares[&"farmer"] = 1
	check_eq(says.call(), [], "what he had as it was told is no news")
	bag.add(&"log", 2)
	check_eq(says.call(), ["종루에 보탤 통나무 7/20"], "two more")
	check_eq(says.call(), [], "once")
	_out(bag, 5)
	says.call(true)
	bag.add(&"log", 5)
	check_eq(says.call(), [], "laid down and taken up again, however late")
	bag.add(&"log", 3)
	check_eq(says.call(true), [], "out of a chest")
	bag.add(&"log", 1)
	check_eq(says.call(), ["종루에 보탤 통나무 11/20"], "the next one felled")
	_out(bag, 4)
	says.call()
	bag.add(&"log", 1)
	check_eq(says.call(), ["종루에 보탤 통나무 8/20"], "used up, and gathered anew")
	bag.add(&"log", 15)
	check_eq(says.call(), ["종루에 보탤 통나무 20/20 · 다 모았습니다"], "all of it")
	bag.add(&"log", 5)
	check_eq(says.call(), [], "more than that is no news")
	v._shares[&"innkeeper"] = 1
	says.call()
	bag.add(&"money", 30)
	check_eq(says.call(), [], "the silver comes in with everything")
	# the row: of the shares not done, what he is the furthest with, told of or not
	bag = _bag({&"log": 9, &"money": 40, &"planks": 9})
	check_eq(NamesKo.tower_count_row(v.nearest_share(p, bag)), "종루에 보탤 통나무 9/20 · 농부", "the furthest")
	bag.add(&"money", 20)
	check_eq(NamesKo.tower_count_row(v.nearest_share(p, bag)), "종루에 보탤 은화 60/100닢 · 여관 주인", "now the silver")
	bag.add(&"money", 40)
	check_eq(v.nearest_share(p, bag).who, [&"farmer"] as Array[StringName], "that is whole: the next")
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"farmer")
	check_eq(NamesKo.tower_count_row(v.nearest_share(p, bag)), "종루에 보탤 널빤지 9/20 · 방앗간 주인", "a friend gave the farmer's: the next")
	# one thing wanted for today and for the tower: today's goes first
	var both: int = 0
	for day: int in range(1, 60):
		p.day = day
		for id: StringName in VillagerTalk.IDS:
			var today: VillagerTalk.Request = VillagerTalk.request(id, 5, day, p.day_tier)
			if today == null or today.item != &"log" and today.item != &"planks" or both > 0:
				continue
			both += 1
			p.tales[Belfry.KEY] = Belfry.SIXTEEN
			p.served.clear()
			var w: VillagerTalk.Visit = VillagerTalk.Visit.new(5, true, d)
			w.ticks = NOON
			for who: StringName in Belfry.ASKS:
				w._shares[who] = 1
			bag = Inventory.new()
			w.gathered_shares(p, bag)
			w._told[id] = day
			bag.add(today.item, 1)
			check(w.gathered_shares(p, bag).is_empty() and w.nearest_share(p, bag).item != today.item, "%s wants %s today: that count alone" % [id, today.item])
			p.serve(id)
			bag.add(today.item, 1)
			check_eq(w.gathered_shares(p, bag).size(), 1, "served: the tower's again")
	check(both > 0, "setup: a day on which somebody wants wood")
	p.tales[Belfry.KEY] = (Belfry.STAGES + 1) * Belfry.SIXTEEN
	check(v.nearest_share(p, bag) == null and v.gathered_shares(p, bag).is_empty(), "it stands: no more of it")


## The same in the game: the row counts when it has nothing else to say, and the note only what the row does not.
func _check_row() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var p: WorldProgress = main.world_progress()
	p.altar_tier = 2
	main.raise_village()
	for id: StringName in VillagerTalk.IDS:
		p.serve(id)
	p.tales[Belfry.KEY] = Belfry.SIXTEEN
	main.day_clock.set_ticks(NOON)
	_look(main)
	_look(main)
	main._next_done = true
	main._village_calls = &""
	main._field_row = ""
	main.visit._shares[&"farmer"] = 1
	var inv: Inventory = main.player.inventory
	var row: Callable = func(ticks: int, aside: String = "") -> String:
		for i: int in ticks:
			main._aside_said = aside
			main._aside_looked = main._ticks_run
			main._update_next_step()
		return main.hud.next_step[1] if main.hud.next_step.size() == 2 else ""
	inv.add(&"log", 3)
	check_eq(row.call(Main.TOWER_ROW_AFTER), "", "nothing to say: not at once")
	check_eq(row.call(1), "종루에 보탤 통나무 3/20 · 농부", "then how far he is")
	main._note_errands()
	_reset(main)
	inv.add(&"log", 1)
	main._note_errands()
	check_eq([_told(main), row.call(1)], [PackedStringArray(), "종루에 보탤 통나무 4/20 · 농부"], "the row counts it: no note besides")
	check_eq(row.call(1, "다른 말"), "다른 말", "anything else goes first, at once")
	inv.add(&"log", 1)
	main._note_errands()
	check_eq(_told(main), PackedStringArray(["종루에 보탤 통나무 5/20"]), "then the note does")
	check_eq(row.call(1), "", "and the row waits anew")
	_reset(main)
	main.drop_selected()
	_out(inv, inv.count_of(&"log"))
	main._note_errands()
	main._ticks_run += Main.BAG_MOVED_TICKS + 1
	inv.add(&"log", 5)
	main._note_errands()
	check(_told(main).is_empty(), "laid down and taken up (%s)" % _told(main))
	row.call(Main.TOWER_ROW_AFTER + 1)
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"farmer")
	var after: String = row.call(1)
	check(after.begins_with("종루에 보탤 ") and not after.contains("통나무"), "a friend gave it: the next share (%s)" % after)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## The tower done, nothing else to say, and one name by a vow: the row's last word is the next name, for NAME_ROW_TICKS of a day as he sees it, and again the
## next day (test_vow has the rest of its rules).
## `third`: under the line of the third way down, which stands all the time (Main._update_next_step).
func _check_name_row(third: bool = false) -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	if third:
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--third-dungeon"]))
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var p: WorldProgress = main.world_progress()
	p.altar_tier = 2
	p.defeat_boss()
	main.arenas[Config.MAP_DUNGEON].boss.sim.state = BossSim.State.DEAD
	main.raise_village()
	for id: StringName in VillagerTalk.IDS:
		p.serve(id)
	p.tales[Belfry.KEY] = Belfry.SIXTEEN * (Belfry.STAGES + 1)
	check(Belfry.stands(p) and Belfry.left(p).is_empty(), "the tower is done")
	main.day_clock.set_ticks(NOON)
	_look(main)
	_look(main)
	main._next_done = not third
	main._village_calls = &""
	main._field_row = ""
	main._relic_stands = true
	var inv: Inventory = main.player.inventory
	for id: StringName in [&"sword_t2", &"armor_t2", &"hat_t2"] as Array[StringName]:
		inv.add(id, 1)
	inv.add(ItemDB.MONEY, 50)
	main.talents.felled.clear()
	main.vow.names.assign([&"few_wounds"])
	var row: Callable = func(ticks: int) -> String:
		for i: int in ticks:
			main._aside_said = ""
			main._aside_looked = main._ticks_run
			main._update_next_step()
		if third:
			return main.hud.next_hint
		return main.hud.next_step[1] if main.hud.next_step.size() == 2 else ""
	var name_row: String = NamesKo.hint_name(NamesKo.item(&"sword_t2"), Main.call_price(main._next_silver()), 50, true)
	check_eq([row.call(Main.TOWER_ROW_AFTER), main._name_told], ["", 0], "nothing to say: not at once, and that is no time it was told")
	check(not third or main.hud.next_step == PackedStringArray(["", NamesKo.next_enter(Config.MAP_DUNGEON3, main._way_down_to(Config.MAP_DUNGEON3))]), "third %s: under its line" % third)
	check_eq([row.call(1), main._name_told], [name_row, 1], "then the next name, where the tower's shares were counted")
	main.hud.set_open(true)
	check_eq([row.call(600), main._name_told], [name_row, 1], "under the open bag he does not see it: not told")
	main.hud.set_open(false)
	check_eq(row.call(Main.NAME_ROW_TICKS - 1), name_row, "a minute and a half as he sees it")
	check_eq(row.call(1), "", "then it rests")
	check_eq(row.call(3600), "", "all that day")
	main._name_day = main._vow_day() + " before"
	check_eq([row.call(1), main._name_told], [name_row, 1], "another day: again, from the start")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


func _reset(main: Main) -> void:
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()


## In a session (role set by hand: no peers needed for what is queued): F asks the host for it, he thanks once the host has it, and of what others give all hear.
func _check_asked() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var p: WorldProgress = main.world_progress()
	p.altar_tier = 2
	main.raise_village()
	for id: StringName in VillagerTalk.IDS:
		p.serve(id)
	p.tales[Belfry.KEY] = Belfry.SIXTEEN + 8  # the miller's was given before he came in
	main.net.role = NetSession.Role.HOST
	main._folk_data = null
	main.day_clock.set_ticks(NOON)
	_look(main)
	_look(main)
	var inv: Inventory = main.player.inventory
	inv.add(&"log", 45)
	_reset(main)
	main._note_shares()
	check(_told(main).is_empty(), "what was given before is no news")
	main.talk_to(&"farmer")
	main.talk_to(&"farmer")
	main.talk_to(&"farmer")
	var ops: Array[NetProtocol.InputFrame] = main.net.local_ops
	check(ops.size() == 1 and NetProtocol.hand_is_share(ops[0]) and NetProtocol.hand_to(ops[0]) == &"farmer" and not ops[0].thing and ops[0].count == p.day & 0xFF and inv.count_of(&"log") == 45,
		"F: one request to the host, and nothing done here (%d)" % ops.size())
	var step: Callable = func(n: int) -> void:
		for i: int in n:
			main._ticks_run += 1
			main._await_hand()
			main._note_shares()
	step.call(3)
	check(main._asked != null and _told(main).is_empty(), "no answer yet")
	VillagerTalk.take(inv, _share(&"log", 20))
	step.call(2)
	check(main._asked != null and _told(main).is_empty(), "the bag is here before the word of it: not yet")
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"farmer")
	step.call(2)
	check(main._asked == null and _told(main) == PackedStringArray([NamesKo.tower_gave(_share(&"log", 20), 2)]) and main._favour_unsaved, "thanked, once (%s)" % _told(main))
	check(main.folk.views.any(func(v: VillagerView) -> bool: return v.bubble.words == NamesKo.TOWER_THANKS), "in his own words")
	# the word of it before the bag
	inv.add(&"planks", 20)
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) & ~Belfry._bit(&"miller")
	main._shares_told.erase(&"miller")
	for i: int in 3:
		main.talk_to(&"miller")
	check(main._asked != null and main._asked.id == &"miller", "asked for the miller's")
	_reset(main)
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"miller")
	step.call(3)
	check(main._asked != null and _told(main).is_empty(), "given, and the bag as it was: whose it is is not known yet (%s)" % _told(main))
	inv.clear()
	inv.add(&"log", 25)
	step.call(2)
	check(main._asked == null and _told(main) == PackedStringArray([NamesKo.tower_gave(_share(&"planks", 20), 2)]), "his own after all (%s)" % _told(main))
	# another is first: the bag is as it was
	main.talk_to(&"smith")
	inv.add(&"ingot_copper", 3)
	main.talk_to(&"smith")
	check(main._asked != null and main._asked.id == &"smith", "asked for the smith's")
	_reset(main)
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"smith")
	step.call(Main.SILVER_LATE_TICKS + 3)
	check(main._asked == null and _told(main) == PackedStringArray(["다른 이가 종루에 구리 주괴 몫을 보탰습니다 · 남은 몫 하나"]) and inv.count_of(&"ingot_copper") == 3, "another was first, told of once (%s)" % _told(main))
	# the last of a stage, and the dawn that comes before the word of it
	main.talk_to(&"innkeeper")
	inv.add(ItemDB.MONEY, 100)
	main.talk_to(&"innkeeper")
	check(main._asked != null and main._asked.id == &"innkeeper", "asked for the innkeeper's")
	_reset(main)
	check_eq(Belfry.give(p, &"innkeeper", inv), "", "the host takes that")
	p.tales[Belfry.KEY] = 2 * Belfry.SIXTEEN
	step.call(2)
	check(main._asked == null and _told(main) == PackedStringArray([NamesKo.TOWER_FULL]), "his was the last of them (%s)" % _told(main))
	# the same villager's of the next stage, from another
	_reset(main)
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"smith")
	step.call(1)
	check(_told(main) == PackedStringArray(["다른 이가 종루에 구리 주괴 몫을 보탰습니다 · 남은 몫 셋"]), "a new stage: told of anew (%s)" % _told(main))
	p.tales[Belfry.KEY] = 2 * Belfry.SIXTEEN
	# the host takes none of it
	main.talk_to(&"farmer")
	main.talk_to(&"farmer")
	inv.add(&"log", 10)
	main.talk_to(&"farmer")
	_reset(main)
	check(main._asked != null, "asked for the farmer's next")
	step.call(Main.BLOW_WAIT_TICKS + 2)
	check(main._asked == null and Belfry.given_by(p).is_empty() and inv.count_of(&"log") == 35, "no answer: F asks again")
	# a guest gives: the host's machine writes that down too
	main.world_name = "belfry"
	main._save_task = 0  # one is under way: it waits, and nothing is written here
	main._progress_seen = -1
	main._tick_progress_saves()
	main._favour_unsaved = false
	main._tick_progress_saves()
	check(not main._favour_unsaved, "nothing new: nothing to save")
	p.tales[Belfry.KEY] = p.tale(Belfry.KEY) | Belfry._bit(&"miller")
	main._tick_progress_saves()
	check(main._favour_unsaved, "a guest's share: to be saved")
	main._favour_unsaved = false
	main._tick_progress_saves()
	check(not main._favour_unsaved, "once")
	# a guest who was below as it was finished, and comes up a day later: it rang last evening
	var m: Morning = Morning.new()
	m.tower = Belfry.STAGES + 1
	main.take_morning(m)
	check_eq(main.visit.tower_on, p.day, "heard of on the morning it stands")
	main.visit.tower_on = p.day - 1
	main.take_morning(m)
	check_eq(main.visit.tower_on, p.day - 1, "heard of later: it stood already")
	main._save_task = -1
	main.world_name = ""
	_check_guest_mornings(main, p)
	main.net.client = null
	main.net.role = NetSession.Role.OFFLINE
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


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


## A guest finds out what the dawn built by the number his host sent (Main._look_for_morning): also when that comes a moment before his own clock turns over, and
## when he comes up on a later day.
func _check_guest_mornings(main: Main, p: WorldProgress) -> void:
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	var hour: NetProtocol.WorldState = NetProtocol.WorldState.new()
	hour.day = p.day
	main.net.client.hour = hour
	main._day_seen = 0
	var dawn: Callable = func(stage: int, early: bool) -> void:
		if early:
			hour.day = p.day + 1
			Belfry.follow(p, stage * Belfry.SIXTEEN)
			main._look_for_morning()
		p.begin_day(p.day + 1)
		main._look_for_morning()
		Belfry.follow(p, stage * Belfry.SIXTEEN)
		hour.day = p.day
		for i: int in Main.MORNING_WAIT_TICKS + 2:
			main._look_for_morning()
	var way: Vector2 = Belfry.foot(main.world.data) - main.player.sim_position
	Belfry.follow(p, 2 * Belfry.SIXTEEN)
	_reset(main)
	for i: int in Main.MORNING_WAIT_TICKS + 2:
		main._look_for_morning()
	check(not _told(main).has(NamesKo.tower_dawn(2, way)), "the day he came in on: what stood then is no news (%s)" % _told(main))
	dawn.call(3, false)
	check(_told(main).has(NamesKo.tower_dawn(3, way)), "the next: a stage further (%s)" % _told(main))
	_reset(main)
	dawn.call(3, false)
	check(not _told(main).has(NamesKo.tower_dawn(3, way)), "a dawn that built nothing (%s)" % _told(main))
	_reset(main)
	dawn.call(4, true)
	check(_told(main).has(NamesKo.tower_dawn(4, way)), "the host's word a moment before his own clock (%s)" % _told(main))
	_reset(main)
	main.visit.tower_on = -1
	main.current_map = Config.MAP_DUNGEON
	dawn.call(5, false)
	var stood: int = p.day
	check(not _told(main).has(NamesKo.tower_dawn(5, way)), "below: he has yet to hear of it")
	dawn.call(5, false)
	main.current_map = Config.MAP_SURFACE
	main._look_for_morning()
	check(_told(main).has(NamesKo.tower_dawn(5, way)) and main.visit.tower_on == stood and p.day == stood + 1, "up a day later: told, and it rang last evening already (%s)" % _told(main))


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
	check_eq(main._village_says()[0], NamesKo.tower_hint(&"farmer"), "%s: the row says whose is in the bag" % name)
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
