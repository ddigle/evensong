extends "res://tests/test_net_day.gd"
## The night many stars fall (StarShower), the herbs by the first dungeon's entrance (WildGrowth.by_entrance), what the village's fox and owl lead to
## (FoxWay, OwlWatch) and the hare that lives there (LostHare) in a session, on the rig of
## tests/test_net_combat.gd: nothing is sent of either but the edits, and each guest reads the rest off his own copy of the world. What a machine shows and
## says of the night is tests/test_star_shower.gd's.


func run() -> Array[String]:
	await _check_shower()
	await _check_entrance()
	await _check_guides()
	await _check_noon()
	return failures


## What guest `c`'s own machine makes of the night, as Main._note_star does each tick.
static func _look(r: Rig, c: Client, seen: StarShower) -> void:
	seen.follow(c.surface.data, c.s.client.progress.day, r.host.day.ticks)


static func _where(s: StarShower) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for o: FallingStar in s.stars:
		out.append(o.at)
	return out


func _go(r: Rig, n: int, all: Dictionary) -> void:
	for i: int in n:
		_tick(r)
		for c: Client in all:
			var seen: StarShower = all[c]
			_look(r, c, seen)


## `m` stands below tile `c` and picks up what lies there.
func _takes(r: Rig, m: NetMember, c: Vector2i) -> void:
	_tick(r, 30)
	m.player.teleport(Villagers.feet(c + Vector2i(0, 1)))
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.PICKUP)
	f.map = Config.MAP_SURFACE
	f.cell = c
	r.host.run_frame(m, f)


func _check_shower() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	var night: int = StarShower.night_of(d.world_seed)
	r.host.world_progress().day = night
	r.host.world_progress().revision += 1
	var a: Client = _join(r, 101, "archer", null, false)
	var b: Client = _join(r, 102, "miner", null, false)
	var on_a: StarShower = StarShower.new()
	var on_b: StarShower = StarShower.new()
	var all: Dictionary = {a: on_a, b: on_b}
	_at(r, StarShower.tick_of(0) - FallingStar.FALL_TICKS - 40)
	# b's world is behind: where the third is to fall something stands on his copy that was taken down since
	var real: Array[Vector2i] = StarShower.spots(d)
	b.surface.data.put_placeable(Rect2i(real[2], Vector2i.ONE), WorldData.PLACEABLE_LANTERN)
	_go(r, 60, all)
	var its: StarShower = r.host.shower
	check(its.stars.size() == StarShower.MANY and _where(its) == real and r.host.star.tick < 0, "the night: five on the host, and no other star")
	check_eq(_where(on_a), real, "the guest looks for them at the same places")
	check(on_b.stars[2].at != real[2], "setup: he whose world is behind takes another place for the third (%s, %s)" % [on_b.stars[2].at, real[2]])
	b.surface.data.put_placeable(Rect2i(real[2], Vector2i.ONE), WorldData.PLACEABLE_NONE)
	var lay: int = d.drops.size()
	for n: int in StarShower.MANY:
		_at(r, StarShower.tick_of(n) - 5)
		_go(r, 2 * r.delay + 6, all)
		check(d.drops.size() == lay + n + 1 and its.left(d, r.host.day.ticks).size() == n + 1, "star %d leaves its crystal" % n)
		check_eq(on_a.left(a.surface.data, r.host.day.ticks), its.left(d, r.host.day.ticks), "and the guest sees it lie there")
	check(a.surface.data.content_hash() == d.content_hash() and b.surface.data.content_hash() == d.content_hash(), "one world on all")

	# who takes one has its deed, he too who did not know it for a star
	var now: int = r.host.day.ticks
	check(on_b.on(b.surface.data, real[2], now) == null and on_b.left(b.surface.data, now).size() == StarShower.MANY - 1, "the one he had wrong: no beam over it")
	check(not r.host.collection().has(&"star_found"), "nobody has found one")
	_takes(r, hm(r, b), real[2])
	check(slot_of(hm(r, b).player.inventory, StarShower.crystal(d.world_seed, 2)) >= 0 and r.host.collection().has(&"star_found"), "it is his all the same, and a star's for the collection: %s" % [hm(r, b).ops_refused])
	_takes(r, r.s.local, real[0])
	_takes(r, hm(r, a), real[0])
	check_eq(hm(r, a).ops_refused.get(WorldItems.WHY_NOTHING, 0), 1, "two run for one: it is the first one's")
	_go(r, 2 * r.delay + 8, all)
	var late: Client = _join(r, 103, "cleric", null, false)
	var on_late: StarShower = StarShower.new()
	all[late] = on_late
	_go(r, 2 * r.delay + 8, all)
	now = r.host.day.ticks
	var left: Array[Vector2i] = its.left(d, now)
	check(left.size() == StarShower.MANY - 2 and on_a.left(a.surface.data, now) == left and on_late.left(late.surface.data, now) == left, "who comes now sees those that are left: %s" % [on_late.left(late.surface.data, now)])
	on_a.forget()  # he was below meanwhile
	_go(r, 1, all)
	check_eq(on_a.left(a.surface.data, now), left, "and so does who comes up")
	for c: Client in all:
		check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


## What comes up at midday (NoonFlock) does on every machine, and each finds the flock's place by itself, who comes in later too.
func _check_noon() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	for c: Vector2i in WorldItems.gatherable_cells(d):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0), Config.MAP_SURFACE, true)
	r.host.world_progress().day = NoonFlock.FROM_DAY
	r.host.world_progress().revision += 1
	var g: Client = _join(r, 101, "archer", null, false)
	_at(r, NoonFlock.AT - 60)
	_tick(r, 2 * r.delay + 8)
	check(NoonFlock.there(d, NoonFlock.FROM_DAY).is_empty(), "not before midday")
	_tick(r, 80)
	var cells: Array[Vector2i] = NoonFlock.there(d, NoonFlock.FROM_DAY)
	check_eq(cells.size(), 4, "the host puts it down")
	check_eq(NoonFlock.there(g.surface.data, g.s.client.progress.day), cells, "the guest finds it there")
	var late: Client = _join(r, 102, "miner", null, false)
	_tick(r, 2 * r.delay + 8)
	check_eq(NoonFlock.there(late.surface.data, late.s.client.progress.day), cells, "and so does who comes later")
	_free_rig(r)


## The shrine of the first dungeon broken: herbs by its entrance each dawn, and the guest is told of them as the host is, the first time.
func _check_entrance() -> void:
	rig_spread = true
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	rig_spread = false
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	for c: Vector2i in WildGrowth.entrance_herbs(d):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0), Config.MAP_SURFACE, true)
	var g: Client = _join(r, 101, "archer", null, false)
	_tick(r, 2 * r.delay + 8)
	g.s.client.sprung.clear()
	check(r.host.spread != null and r.host.spread.entrance_open(), "setup: the shrine stands")
	var m: Morning = _dawn(r)
	check(not m.herbs_at.is_finite() and not Morning.look(g.surface.data, [], g.s.client.sprung).herbs_at.is_finite(), "none while it does")
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, Vector2i(3, 3), 0), Config.MAP_SURFACE, true)
	r.dungeon.data.put_placeable(DungeonGen.shrine_rect(r.dungeon.data), WorldData.PLACEABLE_SHRINE_BROKEN)
	g.s.client.sprung.clear()
	m = _dawn(r)
	var seen: Morning = Morning.look(g.surface.data, [], g.s.client.sprung)
	check_eq(WildGrowth.entrance_herbs(d).size(), WildGrowth.ENTRANCE_HERBS, "the morning after it broke: three")
	check_eq(WildGrowth.entrance_herbs(g.surface.data), WildGrowth.entrance_herbs(d), "on the guest's too")
	check(m.herbs_at.is_finite() and seen.herbs_at == m.herbs_at and seen.grown == m.grown, "both are told where, and of the fields the same (%s, %s)" % [seen.herbs_at, seen.grown])
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, WildGrowth.entrance_herbs(d)[0], 0), Config.MAP_SURFACE, true)
	_tick(r, 2 * r.delay + 4)
	g.s.client.sprung.clear()
	m = _dawn(r)
	seen = Morning.look(g.surface.data, [], g.s.client.sprung)
	check(WildGrowth.entrance_herbs(d).size() == WildGrowth.ENTRANCE_HERBS and seen.grown == m.grown and not seen.herbs_at.is_finite(), "one picked comes back: no word of it to him")
	check(g.surface.data.content_hash() == d.content_hash() and g.s.client.bad_tally + g.s.bad_messages == 0, "one world, no message refused")
	_free_rig(r)


## The hare lives in the host's village: in each guest's too, whatever the evening's lamps say in the same word. Where a guest's fox leads and his owl looks is
## worked out by his own machine, and it is where the host's would.
func _check_guides() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	p.altar_tier = 1
	p.day_tier = 1
	p.day = LampEvening.next(d.world_seed)
	r.host.day.set_ticks(LampEvening.FROM + 10)
	var a: Client = _join(r, 101, "archer", null, false)
	_tick(r, 2 * r.delay + 8)
	var its: WorldProgress = a.s.client.progress
	var word: int = r.s.lamps.word()
	check(word != 0 and a.s.client.lamps_on(p.day) == word and not LostHare.lives(its), "setup: an evening of lamps, no hare (%d)" % word)
	LostHare.settle(p)
	_tick(r, 2 * r.delay + 8)
	check(LostHare.lives(its) and a.s.client.lamps_on(p.day) == word, "it lives there for him too, and the lamps are what they were (%d)" % a.s.client.lamps_on(p.day))
	var b: Client = _join(r, 102, "miner", null, false)
	_tick(r, 2 * r.delay + 8)
	check(LostHare.lives(b.s.client.progress) and its.tales == p.tales, "and for who comes now: %s" % [its.tales])

	# the owl, before the night's star sets out, as it lies there and when it is taken
	var night: int = p.day + 1
	while FallingStar.tick_of(d.world_seed, night) < 0 or StarShower.night_of(d.world_seed) == night:
		night += 1
	p.day = night
	p.revision += 1
	var lands: int = FallingStar.tick_of(d.world_seed, night)
	_at(r, lands - FallingStar.FALL_TICKS - 60)
	_tick(r, 2 * r.delay + 8)
	var eyes: Array[OwlWatch] = []
	for of_host: bool in [true, false] as Array[bool]:
		var o: OwlWatch = OwlWatch.new()
		o.star = r.host.star if of_host else FallingStar.new()
		o.shower = StarShower.new()
		eyes.append(o)
	var sights: PackedVector2Array = []
	var lands_of: Array[WorldData] = [d, a.surface.data]
	for left: int in [30, -20, -60] as Array[int]:
		while r.host.day.ticks < lands - left:
			_tick(r)
			eyes[1].star.follow(a.surface.data, StarShower.other_day(d.world_seed, its.day), r.host.day.ticks)
			for i: int in 2:
				eyes[i].sight(lands_of[i], night, r.host.day.ticks)
		if left == -60:
			_takes(r, r.s.local, r.host.star.at)
			_tick(r, 2 * r.delay + 8)
		var on_host: Vector2 = eyes[0].sight(d, night, r.host.day.ticks)
		check(on_host.is_finite() == (left != -60) and eyes[1].sight(a.surface.data, night, r.host.day.ticks) == on_host, "his owl looks where the host's does, %d before it lands: %s" % [left, on_host])
		sights.append(on_host)
	check(sights[0] == sights[1], "one star: %s" % [sights])

	# the fox, on a morning with a ring of mushrooms
	var foggy: int = night + 1
	while Weather.kind_of(d.world_seed, foggy, 0) != Weather.Kind.FOG:
		foggy += 1
	p.day = foggy - 1
	p.revision += 1
	_tick(r, 2 * r.delay + 8)
	_dawn(r)
	_tick(r, 2 * r.delay + 8)
	var goal: FoxWay.Goal = FoxWay.pick(d, foggy, r.host.day.ticks)
	var his: FoxWay.Goal = FoxWay.pick(a.surface.data, its.day, r.host.day.ticks)
	check(goal != null and his != null and goal.kind == FoxWay.Kind.RING and his.kind == goal.kind and his.at == goal.at, "his fox leads where the host's does")

	# the rare kinds the altar's tier brought: the farmer's word and the tracks are his own machine's, from the host's tier
	var far: WorldData = a.surface.data
	check(VillagerTalk.Visit.new(d.world_seed, true, far).tells_of_new_rare(&"farmer", its) == NamesKo.new_rare([&"silver_stag", &"ash_owl"]), "the farmer tells him too")
	for day: int in 3:
		check_eq(RareTracks.kind_of(far, day), RareTracks.kind_of(d, day), "and the tracks of day %d are the host's" % day)
	check(range(3).any(func(day: int) -> bool: return RareTracks.kind_of(far, day) == &"silver_stag"), "the stag's among them")
	for c: Client in [a, b] as Array[Client]:
		check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)
