extends "res://tests/test_net_shop.gd"
## The day in a session, in one process on the rig of tests/test_net_combat.gd: the host's clock passes the night's end and a day begins as it does
## alone (WorldProgress.pass_time, Morning). The day's number on both machines: tests/test_net_skills.gd (_check_day_cells).
##   - what the dawn brings goes to the guest as edits: the same world, and he reads the same news off it as the host is told
##   - the wind's sprout is among the plots of the host's farm
##   - the smith's grindstone: once a day for each, for who stands by it with something that wears; who left and came back has had his
##   - the villagers' requests: one each a day for all who play, the same on both machines; who brings it first has the silver, the farmer waters
##   - a dish: the host has it work, its eater's machine shows how long it still does and why there is no second one
##   - the pilgrim walks in at the same place for every machine, who came late too, and what he leaves lies there for all, once for the lamps he thanks for
##   - the evening's pot, the day's requests all brought by one: the crystal lies there on both, each who comes up to it has a soup, and his machine counts it down
##   - the merchant's money for the day is one purse for all who play, larger with more of them, and whole again at dawn


func run() -> Array[String]:
	await _check_mornings()
	await _check_day_money()
	await _check_grindstone()
	await _check_favours()
	await _check_tower()
	await _check_dishes()
	await _check_pilgrim()
	await _check_pot()
	return failures


func _check_pot() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	p.altar_tier = 1
	p.day_tier = 1
	for e: EditLog.WorldEdit in Village.raise_edits(d, 1):
		r.host.apply_world_edit(e, Config.MAP_SURFACE, true)
	var c: Client = _join(r, 101, "archer", Villagers.feet(EveningPot.places(d)[0] + Vector2i(0, 1)), false)
	r.s.local.player.teleport(Villagers.feet(EveningPot.places(d)[0] + Vector2i(1, 1)))
	_at(r, 9000)
	for id: StringName in [&"farmer", &"innkeeper", &"smith"] as Array[StringName]:
		p.serve(id)
	_tick(r, 2 * r.delay + 6)
	var its: WorldData = c.surface.data
	check(EveningPot.all_served(d) and EveningPot.all_served(its) and not EveningPot.hangs(its, 9000), "all served by day: known on both")
	var lay: int = its.drops.size()
	_at(r, EveningPot.FROM - 1)
	check(EveningPot.hangs(its, r.host.day.ticks) and its.drops.size() == lay + 1 and its.content_hash() == d.content_hash(), "dusk: it hangs on both, one crystal lies there")
	var me: Player = c.s.local.player
	check(r.s.local.player.meal.soup > 0 and hm(r, c).player.meal.soup > 0 and absi(me.meal.soup - hm(r, c).player.meal.soup) <= 2 * r.delay + 2,
		"a soup for each, and his machine counts his down (%d, %d)" % [hm(r, c).player.meal.soup, me.meal.soup])
	p.altar_tier = 2
	for e: EditLog.WorldEdit in Village.raise_edits(d, 2):
		r.host.apply_world_edit(e, Config.MAP_SURFACE, true)
	_tick(r, 2 * r.delay + 6)
	check(VillagerTalk.lives(its, &"miller") and EveningPot.hangs(d, r.host.day.ticks) and EveningPot.hangs(its, r.host.day.ticks), "the miller moves in that night: it hangs on, on both")
	check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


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
	# Ground taken back by a broken shrine: what comes up there, and where the guest is told it did.
	var spot: Vector3i = SurfaceGen.ash_shrine_spots(d, SurfaceGen.ash_zones_of(d))[0]  # (the rig's world has no spread, and so none of its shrines)
	var by: Vector2i = Vector2i(spot.x, spot.y)
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, by, WorldData.PLACEABLE_ASH_SHRINE_BROKEN), Config.MAP_SURFACE, true)
	for e: EditLog.WorldEdit in Purify.edits_for(d, Reclaimed.round_of(by).filter(func(x: Vector2i) -> bool: return Purify.is_corrupted(d, x))):
		r.host.apply_world_edit(e, Config.MAP_SURFACE, true)
	for x: Vector2i in Reclaimed.lying(d, by):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, x, 0), Config.MAP_SURFACE, true)
	_tick(r, 2 * r.delay + 4)
	for i: int in 2:
		c.s.client.sprung.clear()
		m = _dawn(r)
		seen = Morning.look(c.surface.data, stood, c.s.client.sprung)
		check(m.reclaimed_at.is_finite() == (i == 0) and seen.reclaimed_at == m.reclaimed_at and c.surface.data.content_hash() == d.content_hash(),
			"ground taken back, morning %d: %s, and the guest's %s" % [i, m.reclaimed_at, seen.reclaimed_at])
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
	p.tales[&"smith"] = VillageTales.gives(&"smith")
	p.serve(&"smith")
	p.tales[&"smith"] = VillageTales.gives(&"smith")
	_ask(r, m, _stone())
	check_eq(m.refused(WorldItems.WHY_REACH), 2, "the day of the favour that brings it: not yet")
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


## A villager's request handed over (SessionHost._hand).
func _check_favours() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 2
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	var home: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var c: Client = _join(r, 101, "archer", home, false)
	var m: NetMember = hm(r, c)
	var own: NetMember = r.s.local
	own.player.teleport(home)
	for who: NetMember in [m, own] as Array[NetMember]:
		who.player.inventory.clear()
	_tick(r, 2 * r.delay + 4)
	var its: WorldProgress = c.s.client.progress
	var want: VillagerTalk.Request = VillagerTalk.request(&"farmer", d.world_seed, p.day, p.day_tier)
	for who: NetMember in [m, own] as Array[NetMember]:
		who.player.inventory.add(want.item, want.count + 1)
	var soils: Array[Vector2i] = VillageFavour._garden(d)
	for soil: Vector2i in soils:
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, soil, Farming.Field.new(1, 1).value()), Config.MAP_SURFACE, true)
	var dry: int = VillageFavour.dry_plots(d).size()
	_ask(r, m, _brings(&"farmer", p.day + 1))
	check_eq(m.refused(VillagerTalk.WHY_OTHER_DAY), 1, "asked on another day")
	_ask(r, m, _brings(&"smith", p.day))
	check_eq(m.refused(WorldItems.WHY_REACH), 1, "the smith has no house yet: nobody to give it to")
	m.player.set_carrying_altar(true)
	_ask(r, m, _brings(&"farmer", p.day))
	m.player.set_carrying_altar(false)
	check_eq(m.refused(AltarMove.WHY_CARRYING), 1, "the altar in his arms")
	m.player.teleport(Vector2(3, 3) * Config.TILE)
	_ask(r, m, _brings(&"farmer", p.day))
	check_eq(m.refused(WorldItems.WHY_REACH), 2, "out in the field")
	m.player.teleport(home)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	_ask(r, m, _brings(&"farmer", p.day))
	var below: NetProtocol.InputFrame = _brings(&"farmer", p.day)
	below.map = Config.MAP_DUNGEON
	_ask(r, m, below)
	check(m.map_id == Config.MAP_DUNGEON and m.refused(WorldItems.WHY_REACH) == 3 and m.refused("wrong map") == 1, "from the dungeon, whichever map it names (%s)" % [m.ops_refused])
	r.host.move_to_map(m, Config.MAP_SURFACE)
	m.player.teleport(home)
	_tick(r, 2 * r.delay + 4)
	var tries: int = 0
	while m.refused("rate") == 0 and tries < 60:
		r.host.run_frame(m, _brings(&"farmer", p.day + 1))
		tries += 1
	r.host.run_frame(m, _brings(&"farmer", p.day))
	check(m.refused("rate") == 2, "asked on and on: no more for a while (%s)" % [m.ops_refused])
	own.player.vitals.hp = 0
	own.player.vitals.life = Vitals.Life.DOWN
	_ask(r, own, _brings(&"farmer", p.day))
	own.player.vitals.life = Vitals.Life.ALIVE
	own.player.vitals.hp = Config.PLAYER_HP_MAX
	check_eq(own.refused(SessionHost.WHY_DOWN), 1, "down (%s)" % [own.ops_refused])
	check(p.served.is_empty() and money_of(m) == 0 and m.player.inventory.count_of(want.item) == want.count + 1, "nothing was taken")
	_tick(r, 30)
	c.action = NetBot.Action.new()
	c.action.op = _brings(&"farmer", its.day)
	_tick(r, 2 * r.delay + 6)
	check(p.served == ([&"farmer"] as Array[StringName]) and its.served == p.served and its.tale(&"farmer") == 1 and money_of(m) == want.reward
		and m.player.inventory.count_of(want.item) == 1 and inventories_agree(r), "the guest's: taken, his the silver, and both know (%s)" % [m.ops_refused])
	check(dry > 0 and VillageFavour.dry_plots(d).size() < soils.size() and soils.filter(func(x: Vector2i) -> bool: return Farming.field_at(d, x).wet).size() == dry
		and c.surface.data.content_hash() == d.content_hash(), "the farmer watered %d in return, on both" % dry)
	_ask(r, own, _brings(&"farmer", p.day))
	check(own.refused(VillagerTalk.WHY_SERVED) == 1 and own.player.inventory.count_of(want.item) == want.count + 1 and money_of(own) == 0, "the host is second: he keeps his")
	# A tier more at noon changes nothing of the day's; the next morning both ask for the same again, and the day's low byte is enough.
	p.altar_tier = Config.ALTAR_TIER_MAX
	p.day = 300
	p.revision += 1
	_tick(r, Config.NET_TICK_RATE + 2)
	_dawn(r)
	var mine: VillagerTalk.Visit = VillagerTalk.Visit.new(d.world_seed, false)
	for id: StringName in VillagerTalk.IDS:
		var here: VillagerTalk.Request = mine.open_request(id, p)
		var there: VillagerTalk.Request = mine.open_request(id, its)
		check(there != null and here.item == there.item and here.count == there.count and here.reward == there.reward, "day %d: %s wants the same on both" % [its.day, id])
	want = mine.open_request(&"smith", p)
	own.player.teleport(home)
	own.player.inventory.clear()
	own.player.inventory.add(want.item, want.count)
	m.player.teleport(home)
	m.player.inventory.clear()
	m.player.inventory.add(want.item, want.count)
	var paid: int = own.refused(VillagerTalk.WHY_SERVED)
	_ask(r, own, _brings(&"smith", p.day & 0xFF))
	r.host.run_frame(m, _brings(&"smith", p.day & 0xFF))  # both in one tick
	_tick(r, 2 * r.delay + 4)
	check(p.served == ([&"smith"] as Array[StringName]) and its.served == p.served and money_of(own) == want.reward and own.refused(VillagerTalk.WHY_SERVED) == paid,
		"the host's own, to the smith (%s)" % [own.ops_refused])
	check(m.refused(VillagerTalk.WHY_SERVED) == 1 and money_of(m) == 0 and m.player.inventory.count_of(want.item) == want.count, "the guest in the same tick: one is paid, the other keeps his (%s)" % [
		m.ops_refused])
	check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


static func _gives(id: StringName, day: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.HAND, NetProtocol.hand_slot(id, true), day & 0xFF)
	f.map = Config.MAP_SURFACE
	return f


## The village's bell tower in a session (Belfry): it begins at the host's dawn, the host takes the shares, and every machine has the same tower.
func _check_tower() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 2
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	var home: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	p.altar_tier = 2
	r.host.raise_village(false)
	check(VillagerTalk.IDS.all(func(id: StringName) -> bool: return VillagerTalk.lives(d, id)), "setup: all four live there")
	var c: Client = _join(r, 101, "archer", home, false)
	var m: NetMember = hm(r, c)
	var own: NetMember = r.s.local
	own.player.teleport(home)
	for who: NetMember in [m, own] as Array[NetMember]:
		who.player.inventory.clear()
	_tick(r, 2 * r.delay + 4)
	var its: WorldProgress = c.s.client.progress
	check(Belfry.stage(p) == 0 and not its.tales.has(Belfry.KEY), "setup: not begun")
	var morning: Morning = _dawn(r)
	check(morning.tower == 1 and Belfry.stage(p) == 1 and Belfry.stage(its) == 1, "a dawn: begun, on both (%d, %d)" % [Belfry.stage(p), Belfry.stage(its)])
	check_eq(Morning.look(c.surface.data, VillageTales.standing(its), {}, 0).tower, 1, "and the guest finds it out")
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(Village.raised(d, Belfry.PLOT) and Village.raised(c.surface.data, Belfry.PLOT) and c.surface.data.content_hash() == d.content_hash(), "staked out, on both")
	# two play: a quarter more
	m.player.inventory.add(&"log", 24)
	_ask(r, m, _gives(&"farmer", p.day))
	check_eq(m.refused(Belfry.WHY_NONE), 1, "his request of the day goes first (%s)" % [m.ops_refused])
	for id: StringName in VillagerTalk.IDS:
		p.serve(id)
	_ask(r, m, _gives(&"farmer", p.day))
	check_eq(m.refused(VillagerTalk.WHY_SHORT), 1, "24 logs of 25")
	m.player.inventory.add(&"log", 2)
	_ask(r, m, _gives(&"farmer", p.day - 1))
	check_eq(m.refused(VillagerTalk.WHY_OTHER_DAY), 1, "asked yesterday")
	m.player.teleport(Vector2(3, 3) * Config.TILE)
	_ask(r, m, _gives(&"farmer", p.day))
	check_eq(m.refused(WorldItems.WHY_REACH), 1, "out in the field")
	m.player.teleport(home)
	check(Belfry.given_by(p).is_empty() and m.player.inventory.count_of(&"log") == 26, "nothing was taken")
	for soil: Vector2i in VillageFavour._garden(d):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, soil, Farming.Field.new(1, 1).value()), Config.MAP_SURFACE, true)
	_ask(r, m, _gives(&"farmer", p.day))
	_tick(r, 2 * r.delay + 4)
	check(not VillageFavour.dry_plots(d).is_empty() and VillageFavour._garden(d).all(func(x: Vector2i) -> bool: return not Farming.field_at(d, x).wet), "the farmer waters nothing for that")
	check(Belfry.given_by(p) == ([&"farmer"] as Array[StringName]) and Belfry.given_by(its) == Belfry.given_by(p) and m.player.inventory.count_of(&"log") == 1
		and inventories_agree(r) and money_of(m) == 0, "the guest's: taken, and both know (%s)" % [m.ops_refused])
	# both in one tick
	for who: NetMember in [m, own] as Array[NetMember]:
		who.player.inventory.add(&"ingot_copper", 4)
		who.inventory_dirty = true
	_ask(r, own, _gives(&"smith", p.day))
	r.host.run_frame(m, _gives(&"smith", p.day))
	_tick(r, 2 * r.delay + 4)
	check(own.player.inventory.count_of(&"ingot_copper") == 0 and m.player.inventory.count_of(&"ingot_copper") == 4 and m.refused(Belfry.WHY_NONE) == 2 and inventories_agree(r),
		"both at once: one gives, the other keeps his (%s)" % [m.ops_refused])
	# another comes: the more of them, the more of it, and he is told what was given
	var late: Client = _join(r, 102, "cleric", home, false)
	_tick(r, 2 * r.delay + 4)
	var third: WorldProgress = late.s.client.progress
	check(third.tale(Belfry.KEY) == p.tale(Belfry.KEY) and Belfry.share(third, &"innkeeper").count == 150 and Belfry.share(its, &"innkeeper").count == 150 and Belfry.share(p, &"innkeeper").count == 150,
		"three play: half as much again, on all of them")
	own.player.inventory.add(ItemDB.MONEY, 150)
	own.player.inventory.add(&"planks", 30)
	_ask(r, own, _gives(&"innkeeper", p.day))
	_ask(r, own, _gives(&"miller", p.day))
	check(Belfry.left(p).is_empty() and Belfry.stage(p) == 1 and own.player.inventory.count_of(&"planks") == 0, "all four given (%s)" % [own.ops_refused])
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	morning = _dawn(r)
	check(morning.tower == 2 and [p, its, third].all(func(x: WorldProgress) -> bool: return Belfry.stage(x) == 2 and Belfry.given_by(x).is_empty()), "the next dawn: a stage further, for one below too")
	p.tales[Belfry.KEY] = 200  # what no build writes
	p.revision += 1
	_tick(r, Config.NET_TICK_RATE + 2)
	check(Belfry.stands(its) and Belfry.stands(third), "a number past its end is the tower that stands")
	check_eq(c.s.client.bad_tally + c.s.bad_messages + late.s.client.bad_tally + late.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


## What a guest eats (SessionHost._food_changes, Meal.told).
func _check_dishes() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var c: Client = _join(r, 101, "archer", feet_in(WEST), false)
	var m: NetMember = hm(r, c)
	var me: Player = c.s.local.player
	var near: Player = r.s.local.player
	near.teleport(feet_in(WEST))
	stock_up(m, 0, [[Meal.STEW, 2], [Meal.ROAST, 1]])
	_tick(r, 2 * r.delay + 4)
	var taken: int = c.s.client.prayer_net.taken
	_eats(r, c, Meal.STEW)
	check(m.player.meal.soup > 0 and absi(me.meal.soup - m.player.meal.soup) <= 2 * r.delay + 2 and near.meal.soup > 0 and m.player.inventory.count_of(Meal.STEW) == 1,
		"a stew: his machine counts it down too (%d, %d), and the host beside him is fed" % [m.player.meal.soup, me.meal.soup])
	_tick(r, 120)
	check(c.s.client.prayer_net.taken == taken + 1 and absi(me.meal.soup - m.player.meal.soup) <= 2 * r.delay + 2, "told of it once; two seconds on they still agree")
	check(Potions.drink_refusal(Meal.STEW, 0, me.vitals, me.meal) == Meal.WHY_FED and NamesKo.fed(me.meal.soup) == NamesKo.fed(m.player.meal.soup), "no second one yet, and he can tell why")
	var again: NetProtocol.InputFrame = Main.request(NetProtocol.Op.USE, slot_of(m.player.inventory, Meal.STEW))
	again.map = m.map_id
	again.cell = Aim.feet_cell(m.player.sim_position) + Vector2i.DOWN
	r.host.run_frame(m, again)
	check_eq(m.refused(Meal.WHY_FED), 1, "nor does the host let him begin it")
	m.player.vitals.hp = 40
	m.player.meal._hp = 40
	_tick(r, 2 * r.delay + 4)
	check(me.vitals.hp >= 40 and me.vitals.hp < 45, "setup: hurt (%d)" % me.vitals.hp)
	me.meal.wait = 0
	_eats(r, c, Meal.ROAST)
	check(m.player.meal.roast > 0 and absi(me.meal.roast - m.player.meal.roast) <= 2 * r.delay + 2 and me.meal.soup > 0, "a roast beside it (%d, %d; %s)" % [m.player.meal.roast,
		me.meal.roast, m.ops_refused])
	m.player.teleport(Arena.spawn_feet(south_of_altar(r, 24)))
	var h: HereticSim = r.host.arenas[Config.MAP_SURFACE].spawn_heretic(m.player.sim_position + Vector2(5 * Config.TILE, 0), HereticSim.KNIFE, true)
	h.state = HereticSim.State.CHASE
	h.has_target = true
	h.target_id = m.player.get_instance_id()
	h.stun_ticks = 900
	_tick(r, 2 * r.delay + 30)
	c.s.client.combat.sample(r.s.tick - r.delay, 2.0)  # as each frame it draws does
	_tick(r, Meal.LOOK_TICKS + 1)
	check(m.player.meal.foes and not me.meal.foes and not near.meal.foes, "a foe after him: the host knows, his machine sees one that runs (%s, %s)" % [m.player.meal.foes, me.meal.foes])
	var says: Array[Vector2i] = []
	var hears: Callable = func(note: int, cell: Vector2i, n: int, _map: int) -> void:
		if note == NetProtocol.Note.MEAL_REFUSED:
			says.append(Vector2i(cell.x, n))
	c.s.told.connect(hears)
	_tick(r, 30)
	stock_up(m, 0, [[Meal.ROAST, 1]])
	var roast: NetProtocol.InputFrame = Main.request(NetProtocol.Op.USE, slot_of(m.player.inventory, Meal.ROAST))
	roast.map = m.map_id
	roast.cell = Aim.feet_cell(m.player.sim_position) + Vector2i.DOWN
	r.host.run_frame(m, roast)
	_tick(r, 2 * r.delay + 4)
	check_eq(says, [Vector2i(Meal.WHYS.find(Meal.WHY_FOES), m.slot)] as Array[Vector2i], "he tries to eat: the host tells him why not, once")
	c.s.told.disconnect(hears)
	_check_late(r, c, m)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 2 * r.delay + 6)
	check(m.player.meal.soup == 0 and me.meal.soup == 0 and me.meal.roast == 0, "down: over, on his machine too")
	check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


## What a guest began and what did nothing where it was to work (SessionHost._say_late): his machine is told why, and of which skill.
func _check_late(r: Rig, c: Client, m: NetMember) -> void:
	var p: Player = m.player
	var says: Array[Array] = []
	var hears: Callable = func(note: int, cell: Vector2i, n: int, _map: int) -> void:
		if note == NetProtocol.Note.CAME_TO_NOTHING:
			says.append([SessionHost.LATE_WHYS[cell.x] if cell.x < SessionHost.LATE_WHYS.size() else "", cell.y - 1, n])
	c.s.told.connect(hears)
	_tick(r, 60)
	p.inventory.clear()
	p.inventory.add(&"potion_healing", 1, ItemDB.Grade.COMMON)
	p.vitals.hp = 40
	var drink: NetProtocol.InputFrame = Main.request(NetProtocol.Op.USE, slot_of(p.inventory, &"potion_healing"))
	drink.map = m.map_id
	drink.cell = Aim.feet_cell(p.sim_position) + Vector2i.DOWN
	r.host.run_frame(m, drink)
	check(p.action_anim == Config.DRINK_ANIM, "setup: he drinks (%s)" % m.ops_refused)
	p.vitals.hp = Config.PLAYER_HP_MAX  # another healed him meanwhile
	_tick(r, 60 + 2 * r.delay)
	check(says == [[Potions.WHY_FULL_HP, -1, m.slot]] and p.inventory.count_of(&"potion_healing") == 1, "a drink no longer needed: told why, the bottle kept (%s)" % [says])
	says.clear()
	p.action_cell = Aim.feet_cell(p.sim_position) + Vector2i.DOWN
	r.host._pour(m)
	p.action_item = Dust.ICE
	r.host._dust(m)
	p.action_item = Skills.ARROW_RAIN
	p.skills.resource = 0
	r.host._skill_impact(m)
	_tick(r, 2 * r.delay + 4)
	check_eq(says, [[Purify.WHY_NOTHING, -1, m.slot], [Dust.WHY_NO_WATER, -1, m.slot], [Skills.WHY_RESOURCE, Skills.Slot.SIGNATURE, m.slot]],
		"the holy water where another was first, a dust, a skill whose meter fell short")
	# A skill that did not even begin: on his screen the meter was enough, on the way here it faded.
	_tick(r, 60)
	says.clear()
	var asks: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	asks.op = NetProtocol.Op.SKILL
	asks.map = m.map_id
	asks.skill_slot = Skills.Slot.SIGNATURE
	asks.cell = Aim.feet_cell(p.sim_position) + Vector2i.DOWN
	asks.cursor = p.sim_position + Vector2(0, 16)
	p.skills.start_cooldown(Skills.Slot.SIGNATURE, 0)
	p.skills.resource = Config.SKILL_SIGNATURE_COST["archer"] - 1
	for i: int in 2:
		r.host._skill(m, asks)
	_tick(r, 2 * r.delay + 4)
	check_eq(says, [[Skills.WHY_RESOURCE, Skills.Slot.SIGNATURE, m.slot]], "a signature a point short here: told once (%s)" % [m.ops_refused])
	says.clear()
	p.skills.resource = Config.SKILL_SIGNATURE_COST["archer"]
	p.skills.start_cooldown(Skills.Slot.SIGNATURE, 60)
	r.host._skill(m, asks)
	_tick(r, 2 * r.delay + 4)
	check_eq(says, [], "one that rests: his own screen says so")
	p.vitals.hp = 40
	c.s.told.disconnect(hears)


## The guest `c` eats dish `id` of his bag, to its end.
func _eats(r: Rig, c: Client, id: StringName) -> void:
	var me: Player = c.s.local.player
	var slot: int = slot_of(me.inventory, id)
	hm(r, c).player.inventory.select(slot)
	me.inventory.select(slot)
	var click: NetBot.Action = NetBot.Action.new()
	click.mouse = me.sim_position + Vector2(0, 16)
	click.aiming = true
	click.use_pressed = true
	press(r, null, c, click)
	_tick(r, 2 * r.delay + 90)


static func _brings(id: StringName, day: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.HAND, VillagerTalk.IDS.find(id), day & 0xFF)
	f.map = Config.MAP_SURFACE
	return f


## One request on the host, once the budget of the ones before is back.
func _ask(r: Rig, m: NetMember, f: NetProtocol.InputFrame) -> void:
	_tick(r, 30)
	r.host.run_frame(m, f)


static func _stone() -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.HAND, VillagerTalk.IDS.find(&"smith"), 1)
	f.map = Config.MAP_SURFACE
	f.thing = true
	return f


## The clock at `ticks` on the host, and the guests told of it.
func _at(r: Rig, ticks: int) -> void:
	r.host.day.set_ticks(ticks)
	r.host._phase_sent = -1
	_tick(r, 2 * r.delay + 6)


func _check_pilgrim() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	p.day = PilgrimRoad.FIRST_DAY
	var early: Client = _join(r, 101, "archer", null, false)
	_at(r, Pilgrim.SETS_OUT - 60)
	_tick(r, 70)
	check(r.host.arenas[Config.MAP_SURFACE].road_on, "a lit road is safe in a session too")
	check(r.s.pilgrim.night == Pilgrim.Night.DARK and early.s.client.hour.day == p.day and early.s.client.pilgrim_from(p.day) == 0, "a dark road: nobody sets out")
	for post: PilgrimRoad.Post in PilgrimRoad.wanted(PilgrimRoad.posts(d)):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, post), WorldData.PLACEABLE_LANTERN), Config.MAP_SURFACE)
	_tick(r, Pilgrim.LOOK_TICKS + 2 * r.delay + 6)
	var from: int = r.s.pilgrim.set_out()
	check(from > Pilgrim.SETS_OUT and early.s.client.pilgrim_from(p.day) == from, "lit that night: he sets out, and the guest is told when (%d, %d)" % [from, early.s.client.pilgrim_from(p.day)])
	var late: Client = _join(r, 102, "miner", null, false)
	_tick(r, 2 * r.delay + 6)
	check_eq(late.s.client.pilgrim_from(p.day), from, "who comes in later is told too")
	check(early.s.client.pilgrim_from(p.day + 1) == 0, "of that night's only")
	var where: Villagers.Spot = r.s.pilgrim.spot(d, r.host.day.ticks)
	for c: Client in [early, late] as Array[Client]:
		var his: Pilgrim = Pilgrim.new()
		his.follow(c.surface.data, p.day, r.host.day.ticks, c.s.client.pilgrim_from(p.day))
		check(his.way.size() > 1 and his.spot(c.surface.data, r.host.day.ticks).pos == where.pos, "in one place on every machine (%s)" % where.pos)
	var lay: int = d.drops.size()
	_at(r, Pilgrim.LEAVES - 3)
	check(d.drops.size() == lay + 1 and p.road_place(r.s.pilgrim.road) >= 0, "what he leaves lies there, and the world remembers for which lamps")
	for c: Client in [early, late] as Array[Client]:
		check(c.surface.data.drops.size() == lay + 1 and c.s.client.progress.road == p.road and c.surface.data.content_hash() == d.content_hash(), "and so on the guests'")
		check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	p.day = PilgrimRoad.FIRST_DAY + PilgrimRoad.COMES_EVERY
	p.revision += 1
	r.s.pilgrim.clear()
	_at(r, Pilgrim.SETS_OUT)
	check(early.s.client.pilgrim_from(p.day) == Pilgrim.SETS_OUT, "his next night, by the same lamps: he comes")
	_at(r, Pilgrim.LEAVES - 3)
	var silver: Array[WorldData.Drop] = early.surface.data.drops.values().filter(func(x: WorldData.Drop) -> bool: return x.item == ItemDB.MONEY)
	check(d.drops.size() == lay + 2 and silver.size() == 1 and silver[0].count == Pilgrim.SILVER and early.surface.data.content_hash() == d.content_hash(),
		"and leaves silver, on the guest's ground too: he thanked for them")
	_free_rig(r)
