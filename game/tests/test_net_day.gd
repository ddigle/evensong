extends "res://tests/test_net_shop.gd"
## The day in a session, in one process on the rig of tests/test_net_combat.gd: the host's clock passes the night's end and a day begins as it does
## alone (WorldProgress.pass_time, Morning). The day's number on both machines: tests/test_net_skills.gd (_check_day_cells).
##   - what the dawn brings goes to the guest as edits: the same world, and he reads the same news off it as the host is told
##   - the wind's sprout is among the plots of the host's farm
##   - the smith's grindstone: once a day for each, for who stands by it with something that wears; who left and came back has had his
##   - the merchant's money for the day is one purse for all who play, larger with more of them, and whole again at dawn


func run() -> Array[String]:
	await _check_mornings()
	await _check_day_money()
	await _check_grindstone()
	return failures


## The clock goes past the night's end on the host; returns what that morning brought.
func _dawn(r: Rig) -> Morning:
	var got: Array[Morning] = []
	var take: Callable = func(m: Morning) -> void: got.append(m)
	r.s.day_broke.connect(take)
	r.host.day.set_ticks(DayClock.cycle() - 10)
	r.host._phase_sent = -1  # as the phase's own edge does: the guests hear of the hour
	_tick(r, 10 + 2 * r.delay + 6)
	r.s.day_broke.disconnect(take)
	check_eq(got.size(), 1, "one morning, told once (day %d)" % r.host.world_progress().day)
	return got[0] if not got.is_empty() else Morning.new()


func _check_mornings() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	var foggy: int = 3
	while Weather.kind_of(d.world_seed, foggy, 0) != Weather.Kind.FOG or Weather.kind_of(d.world_seed, foggy + 1, 0) == Weather.Kind.FOG:
		foggy += 1
	p.day = foggy - 1
	p.tales[&"farmer"] = VillageTales.GIVES
	p.serve(&"farmer")
	p.tales[&"farmer"] = VillageTales.GIVES
	var c: Client = _join(r, 101, "archer", null, false)
	_tick(r, 2 * r.delay + 4)
	var its: WorldProgress = c.s.client.progress
	if not check(c.s.active and its != null and its.day == foggy - 1 and d.content_hash() == c.surface.data.content_hash(), "setup: a guest on day %d" % (foggy - 1)):
		_free_rig(r)
		return
	c.s.client.sprung.clear()
	var stood: Array[StringName] = VillageTales.standing(its)
	check(stood.is_empty() and VillageTales.standing(p).is_empty(), "the farmer's seventh favour was today: nothing of it stands on either")
	var m: Morning = _dawn(r)
	var seen: Morning = Morning.look(c.surface.data, stood, c.s.client.sprung)
	check_eq(c.surface.data.content_hash(), d.content_hash(), "a foggy morning: both worlds the same")
	check(its.day == foggy and m.ring_at.is_finite() and seen.ring_at == m.ring_at and not m.kept_at.is_finite() and not seen.kept_at.is_finite(),
		"its ring of mushrooms, where the guest finds it too (%s, %s)" % [m.ring_at, seen.ring_at])
	check(m.tales.has(&"farmer") and seen.tales == m.tales and d.drops.values().any(func(x: WorldData.Drop) -> bool: return VillageTales.SEEDS.has(x.item))
		and c.surface.data.drops.size() == d.drops.size(), "the farmer's scarecrow and the seed by it (%s, %s)" % [m.tales, seen.tales])
	stood = VillageTales.standing(its)
	c.s.client.sprung.clear()
	m = _dawn(r)
	seen = Morning.look(c.surface.data, stood, c.s.client.sprung)
	check(m.kept_at.is_finite() and seen.kept_at == m.kept_at and seen.tales.is_empty() and m.tales.is_empty(),
		"the next: herbs in it, on both, and no news of the scarecrow (%s, %s)" % [m.kept_at, seen.kept_at])
	# Something picked all round, a few mornings on: what grows again is the same on both, and so is the word of it.
	for y: int in d.size.y:
		for x: int in d.size.x:
			if not WorldItems.gatherable_at(d, Vector2i(x, y)).is_empty() and (x + y) % 2 == 0:
				r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, Vector2i(x, y), 0), Config.MAP_SURFACE, true)
	_tick(r, 2 * r.delay + 4)
	var told: int = 0
	for i: int in 3:
		c.s.client.sprung.clear()
		m = _dawn(r)
		seen = Morning.look(c.surface.data, stood, c.s.client.sprung)
		check(m.grown == seen.grown and c.surface.data.content_hash() == d.content_hash(), "day %d: %d on both, one world" % [p.day, m.grown])
		told += int(m.grown != NamesKo.Grown.NONE)
	check(told > 0, "something grew again")
	# The wind's sprout.
	var blown: int = p.day + 2
	while not WildGrowth.blew_on(d.world_seed, blown - 1):
		blown += 1
	for soil: Vector2i in WildGrowth._cells_of(d, Terrain.SOIL):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, soil, 0), Config.MAP_SURFACE, true)
	var farm: Farm = r.host.farm_of(Config.MAP_SURFACE)
	farm.plots.clear()
	p.day = blown - 1
	p.revision += 1
	_dawn(r)
	var sprouts: Array[Vector2i] = WildGrowth._cells_of(d, Terrain.SOIL).filter(func(x: Vector2i) -> bool: return d.get_value(WorldData.Layer.VEGETATION, x) != 0)
	check(sprouts.size() == 1 and farm.plots.has(d.index_of(sprouts[0])) and c.surface.data.content_hash() == d.content_hash(),
		"the morning after a wind: one sprout, among the farm's plots, on both (%s)" % [sprouts])
	check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


func _check_day_money() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 2
	await await_frames(1)
	r.s.local.player.teleport(feet_in(EAST))
	var a: Client = _join(r, 101, "miner", feet_in(WEST), false)
	var ma: NetMember = hm(r, a)
	var p: WorldProgress = r.host.world_progress()
	var each: int = Shop.pays_for(&"log")
	var purse: int = Config.SHOP_DAY_BUYS[0] * 125 / 100
	var most: int = ceili(purse / float(each))
	stock_up(ma, 0, [[&"log", most - 5], [&"stone_a", 3]])
	stock_up(r.s.local, 0, [[&"log", 20]])
	_tick(r, 12)
	var its: Inventory = a.s.local.player.inventory
	press(r, null, a, sell_click(slot_of(its, &"log"), true, its))
	_tick(r, 12)
	check(money_of(ma) == (most - 5) * each and p.bought[&"wood"] == (most - 5) * each and a.s.client.progress.bought == p.bought,
		"a guest's logs: paid, and both know what is spent (%s, %s)" % [p.bought, a.s.client.progress.bought])
	var own: Inventory = r.s.local.player.inventory
	press(r, sell_click(slot_of(own, &"log"), true, own), null)
	_tick(r, 12)
	check(own.count_of(&"log") == 15 and money_of(r.s.local) == 5 * each and p.bought[&"wood"] == most * each, "the host's: only what that day's money for two still buys (%d left)" % own.count_of(&"log"))
	check_eq(Shop.still_buys(&"log", a.s.client.progress), 0, "the guest sees there is none left")
	stock_up(ma, 0, [[&"log", 5], [&"stone_a", 3]])
	_tick(r, 12)
	press(r, null, a, sell_click(slot_of(its, &"log"), false, its))
	_tick(r, 12)
	check(ma.refused(Shop.WHY_DAY) == 1 and ma.player.inventory.count_of(&"log") == 5, "his next log is refused: %s" % Shop.WHY_DAY)
	press(r, null, a, sell_click(slot_of(its, &"stone_a"), true, its))
	_tick(r, 12)
	check(money_of(ma) == 3 * Shop.pays_for(&"stone_a"), "another lane has its own")
	_dawn(r)
	check(p.bought.is_empty() and a.s.client.progress.bought.is_empty(), "dawn: whole again on both")
	press(r, null, a, sell_click(slot_of(its, &"log"), false, its))
	_tick(r, 12)
	check(p.bought == ({&"wood": each} as Dictionary[StringName, int]) and inventories_agree(r), "and he buys")
	a.s.client.progress.begin_day(p.day + 1)  # his own clock is over the night's end first, and one more word of the day before comes in
	a.s.client._day_from = null
	a.s.client._run_day()
	check(a.s.client.progress.bought.is_empty(), "a new day here: nothing of what yesterday's money went on")
	_free_rig(r)


## The smith's grindstone (SessionHost._hone).
func _check_grindstone() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 2
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	p.altar_tier = Config.ALTAR_TIER_MAX
	p.revision += 1
	_tick(r, Config.NET_TICK_RATE + 2)
	var its: Array[Vector2i] = VillageTales.tiles(d, &"smith")
	if not check(not its.is_empty(), "setup: the smithy stands"):
		_free_rig(r)
		return
	var before: Vector2 = feet_in(its[0] + Vector2i.DOWN)
	var c: Client = _join(r, 101, "archer", before, false)
	var m: NetMember = hm(r, c)
	r.s.local.player.teleport(before)
	for who: NetMember in [m, r.s.local] as Array[NetMember]:
		var bag: Inventory = who.player.inventory
		bag.clear()
		bag.add(&"sword_t1", 1)
		bag.add(&"pickaxe_t1", 1)
		bag.add(&"log", 1)
		bag.select(0)
	_tick(r, 2 * r.delay + 4)
	_ask(r, m, _stone())
	check(m.refused(WorldItems.WHY_REACH) == 1 and m.player.inventory.stack_at(0).tempered == 0, "no favour done: no new grindstone")
	p.tales[&"smith"] = VillageTales.GIVES
	p.serve(&"smith")
	p.tales[&"smith"] = VillageTales.GIVES
	_ask(r, m, _stone())
	check_eq(m.refused(WorldItems.WHY_REACH), 2, "the day of the seventh: not yet")
	p.served.clear()
	m.player.teleport(before + Vector2(0, 5 * Config.TILE))
	_ask(r, m, _stone())
	check_eq(m.refused(WorldItems.WHY_REACH), 3, "five tiles off")
	m.player.teleport(before)
	var other: NetProtocol.InputFrame = _stone()
	other.slot = VillagerTalk.IDS.find(&"miller")
	_ask(r, m, other)
	check_eq(m.refused(WorldItems.WHY_REACH), 4, "the miller's: nothing the host does")
	m.player.set_carrying_altar(true)
	_ask(r, m, _stone())
	m.player.set_carrying_altar(false)
	check_eq(m.refused(AltarMove.WHY_CARRYING), 1, "the altar in his arms")
	m.player.inventory.select(2)
	_ask(r, m, _stone())
	check_eq(m.refused(VillageTales.WHY_HAND), 1, "a log in hand")
	m.player.inventory.select(0)
	c.action = NetBot.Action.new()
	c.action.op = _stone()
	_tick(r, 2 * r.delay + 6)
	check(m.player.inventory.stack_at(0).tempered == Config.HAMMER_KEEPS and c.s.local.player.inventory.stack_at(0) != null
		and c.s.local.player.inventory.stack_at(0).tempered == Config.HAMMER_KEEPS and p.marks == 0, "the guest's sword: his bag has it, the host's own turn is still to come (%s)" % [m.ops_refused])
	m.player.inventory.select(1)
	_ask(r, m, _stone())
	check(m.refused(VillageTales.WHY_DONE) == 1 and m.player.inventory.stack_at(1).tempered == 0, "once a day")
	_ask(r, r.s.local, _stone())
	check(r.s.local.player.inventory.stack_at(0).tempered == Config.HAMMER_KEEPS and p.marked(WorldProgress.MARK_HONED), "the host has his own, and his world's file will say so")
	_ask(r, r.s.local, _stone())
	check_eq(r.s.local.refused(VillageTales.WHY_DONE), 1, "once too")
	r.host.on_peer_disconnected(c.peer)
	r.clients.erase(c)
	var again: Client = _join(r, 102, "archer", before, false)
	m = hm(r, again)
	m.player.inventory.clear()
	m.player.inventory.add(&"sword_t1", 1)
	m.player.inventory.select(0)
	_ask(r, m, _stone())
	check_eq(m.refused(VillageTales.WHY_DONE), 1, "the archer left and is back: he had his today")
	_dawn(r)
	m.player.teleport(before)
	r.s.local.player.inventory.select(1)
	_ask(r, r.s.local, _stone())
	_ask(r, m, _stone())  # the host's turn is not his
	check(m.player.inventory.stack_at(0).tempered == Config.HAMMER_KEEPS and r.s.local.player.inventory.stack_at(1).tempered == Config.HAMMER_KEEPS, "a new day: both again")
	_free_rig(r)


## One request on the host, once the budget of the ones before is back.
func _ask(r: Rig, m: NetMember, f: NetProtocol.InputFrame) -> void:
	_tick(r, 30)
	r.host.run_frame(m, f)


static func _stone() -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.HAND, VillagerTalk.IDS.find(&"smith"), 1)
	f.map = Config.MAP_SURFACE
	f.thing = true
	return f
