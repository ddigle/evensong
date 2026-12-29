extends "res://tests/test_net_shop.gd"
## The day in a session, in one process on the rig of tests/test_net_combat.gd: the host's clock passes the night's end and a day begins as it does
## alone (WorldProgress.pass_time, Morning). The day's number on both machines: tests/test_net_skills.gd (_check_day_cells).
##   - what the dawn brings goes to the guest as edits: the same world, and he reads the same news off it as the host is told
##   - the wind's sprout is among the plots of the host's farm
##   - the merchant's money for the day is one purse for all who play, larger with more of them, and whole again at dawn


func run() -> Array[String]:
	await _check_mornings()
	await _check_day_money()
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
	_free_rig(r)
