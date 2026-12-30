extends "res://tests/test_net_day.gd"
## The evening the village's lamps are lit by hand (LampEvening) in a session, on the rig of tests/test_net_combat.gd: the request's bytes, one set of lamps
## for all who play, two at one lamp, who comes late and who leaves, night, the next morning, and the host's file. What each machine shows and says of it is
## tests/test_lamp_evening.gd's.

var _day: int = 0  # the first such evening of the rig's world


func run() -> Array[String]:
	_check_lamp_codec()
	await _check_together()
	await _check_night()
	await _check_file()
	await _check_villagers()
	await _check_the_last_alone()
	await _check_rain()
	return failures


func _check_lamp_codec() -> void:
	check_eq([NetProtocol.Op.LAMP, NetProtocol.OP_NAMES[NetProtocol.Op.LAMP], NetProtocol.OP_SIZES[NetProtocol.Op.LAMP]], [28, "lamp", 2], "LAMP is request 28: its map, the lamp (2 B)")
	for i: int in [0, LampEvening.MOST - 1, LampEvening.MOST, 255] as Array[int]:
		var f: NetProtocol.InputFrame = _wants(i)
		f.seq = 7
		var bytes: PackedByteArray = NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame])
		var p: NetProtocol.InputPacket = NetProtocol.decode_inputs(bytes)
		check_eq([bytes.slice(bytes.size() - 3), p.ok], [PackedByteArray([28, Config.MAP_SURFACE, i]), i < LampEvening.MOST], "lamp %d: its bytes, and whether there is such a lamp" % i)
		check(not p.ok or p.frames[0].same_request(f) and not p.frames[0].same_request(_wants(i + 1)), "it round trips, and another lamp is another request")


static func _wants(i: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.LAMP, i)
	f.map = Config.MAP_SURFACE
	return f


## A session in the oak village on such an evening, a moment before it begins, its altar raised twice: nine lamps.
func _evening() -> Rig:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	var p: WorldProgress = r.host.world_progress()
	p.altar_tier = 2
	p.day_tier = 2
	_day = LampEvening.next(r.surface.data.world_seed)
	p.day = _day
	for tier: int in 3:
		for e: EditLog.WorldEdit in Village.raise_edits(r.surface.data, tier):
			r.host.apply_world_edit(e, Config.MAP_SURFACE, true)
	r.host.day.set_ticks(LampEvening.FROM - 30)
	return r


## What guest `c`'s own machine makes of the evening, as Main.step_lamps does each tick.
static func _look(r: Rig, c: Client, seen: LampEvening) -> void:
	seen.step(c.surface.data, c.s.client.progress.day, r.host.day.ticks, c.s.client.lamps_on(c.s.client.progress.day))


func _go(r: Rig, n: int, all: Dictionary) -> void:
	for i: int in n:
		_tick(r)
		for c: Client in all:
			var seen: LampEvening = all[c]
			_look(r, c, seen)


## `m` stands at lamp `i` and asks for it.
static func _asks(r: Rig, m: NetMember, i: int) -> void:
	m.player.teleport(r.s.lamps.posts[i].foot + Vector2(0, 14))
	r.host.run_frame(m, _wants(i))


func _check_together() -> void:
	var r: Rig = _evening()
	await await_frames(1)
	var a: Client = _join(r, 101, "archer", null, false)
	var b: Client = _join(r, 102, "miner", null, false)
	var on_a: LampEvening = LampEvening.new()
	var on_b: LampEvening = LampEvening.new()
	var all: Dictionary = {a: on_a, b: on_b}
	var its: LampEvening = r.s.lamps
	_go(r, 10, all)
	check(on_a.posts.is_empty() and its.word() == 0, "before the evening: nothing")
	_go(r, 30, all)
	check(its.total == 9 and its.out.size() == 9, "nine lamps are out")
	check(on_a.out == its.out and on_a.total == 9 and on_b.out == its.out and on_a.fresh.is_empty(), "on the guests' too: %s" % [on_a.out])
	check(LampEvening.awaits(a.surface.data, _day), "and the farmer has a word for it there")
	var days: Array[Array] = []
	for d: WorldData in [r.surface.data, a.surface.data] as Array[WorldData]:
		days.append(range(1, 60).filter(func(day: int) -> bool: return LampEvening.due(d.world_seed, day)))
	check(days[0] == days[1] and days[0].size() >= 7, "and the same days, those put off for a procession too: %s" % [days[1]])

	# through the whole line: he presses F, his picture waits for the host
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	for p: Player in [ma.player, a.s.local.player] as Array[Player]:
		p.teleport(its.posts[0].foot + Vector2(0, 14))
	a.s.queue_op(Main.request(NetProtocol.Op.LAMP, 0))
	_go(r, 2, all)
	check(on_a.out.has(0), "asked: not yet")
	_go(r, 2 * r.delay + 8, all)
	check(not its.out.has(0) and not on_a.out.has(0) and not on_b.out.has(0), "it burns on all three")
	check(on_a.fresh == [0] and on_b.fresh == [0] and on_b.waves == [its.posts[0].foot], "and each is told: who lit it and who did not")
	on_a.seen()
	on_b.seen()

	# two at one lamp in one tick
	_asks(r, ma, 1)
	_asks(r, mb, 1)
	check_eq([its.lit(), ma.ops_refused, mb.ops_refused], [2, {}, {}], "two at one lamp: it is lit once, and neither is refused")
	_go(r, 2 * r.delay + 8, all)
	check(on_a.fresh == [1] and on_b.fresh == [1], "and told of once")
	on_a.seen()
	on_b.seen()

	# who may not
	_tick(r, 40)
	ma.player.teleport(its.posts[2].foot + Vector2(0, 5 * Config.TILE))
	r.host.run_frame(ma, _wants(2))
	check_eq([its.lit(), ma.ops_refused], [2, {WorldItems.WHY_REACH: 1}], "not from afar")
	_tick(r, 40)
	var below: NetProtocol.InputFrame = _wants(2)
	below.map = Config.MAP_DUNGEON
	r.host.run_frame(ma, below)
	check_eq([its.lit(), ma.ops_refused.get(WorldItems.WHY_WRONG_MAP, 0)], [2, 1], "nor from below")

	# he leaves: what he lit burns on, and who comes now sees which are out, with no news of the others
	_tick(r, 40)
	_asks(r, mb, 2)
	_go(r, 2 * r.delay + 8, all)
	all.erase(b)
	r.host.on_peer_disconnected(b.peer)
	b.ticking = false
	b.s.active = false
	_go(r, 30, all)
	check(its.lit() == 3 and not on_a.out.has(2) and r.s.members.size() == 2, "he left: the lamp he lit burns")
	var late: Client = _join(r, 103, "cleric", null, false)
	var on_late: LampEvening = LampEvening.new()
	all[late] = on_late
	_go(r, 2 * r.delay + 8, all)
	check(on_late.out == its.out and on_late.lit() == 3 and on_late.total == 9, "who comes now knows which: %s" % [on_late.out])
	check(on_late.fresh.is_empty() and on_late.waves.is_empty() and on_late.bright()[0] == 1.0, "those that burn are no news to him")

	# the rest, the last by the host's own player
	for i: int in range(3, 9):
		_go(r, 20, all)
		_asks(r, ma if i < 8 else r.s.local, i)
	var p: WorldProgress = r.host.world_progress()
	check(its.waiting.is_empty() and p.marked(WorldProgress.MARK_LAMPS), "all lit: the day has its mark")
	var refused: Dictionary = ma.ops_refused.duplicate()
	_tick(r, 30)
	_asks(r, ma, 8)
	_asks(r, hm(r, late), 4)
	check(ma.ops_refused == refused and hm(r, late).ops_refused.is_empty() and its.lit() == 9, "a request that comes after the last: nothing, and no refusal")
	_go(r, 2 * r.delay + 8, all)
	for c: Client in all:
		var seen: LampEvening = all[c]
		check(seen.waiting.is_empty() and seen.fresh.has(8) and not LampEvening.awaits(c.surface.data, _day), "the guest knows it was the last")
		c.s.client.sprung.clear()

	# the morning
	for c: Vector2i in _wild(r.surface.data):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0), Config.MAP_SURFACE, true)
	_go(r, 2 * r.delay + 8, all)
	for c: Client in all:
		c.s.client.sprung.clear()
	var m: Morning = _dawn(r)
	check_eq(m.grown, NamesKo.Grown.AFTER_LAMPS, "the host's morning speaks of the lamps")
	for c: Client in all:
		check_eq(Morning.look(c.surface.data, [], c.s.client.sprung).grown, NamesKo.Grown.AFTER_LAMPS, "and each guest's")
		check(c.surface.data.content_hash() == r.surface.data.content_hash() and c.s.client.bad_tally + c.s.bad_messages == 0, "one world, no message refused")
	_go(r, 5, all)
	check(its.word() == 0 and on_a.posts.is_empty() and on_late.posts.is_empty(), "the evening is over on all")
	_free_rig(r)


## Every tile of `d` where a herb or a mushroom grows.
static func _wild(d: WorldData) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			if WildGrowth.family(WorldItems.gatherable_at(d, Vector2i(x, y))) in [&"wild", &"mushroom"]:
				found.append(Vector2i(x, y))
	return found


## Night begins with some of them out: they come on by themselves in the same order on every machine, one asked for in that moment too, and there is no mark.
func _check_night() -> void:
	var r: Rig = _evening()
	await await_frames(1)
	var a: Client = _join(r, 101, "archer", null, false)
	var on_a: LampEvening = LampEvening.new()
	var all: Dictionary = {a: on_a}
	var its: LampEvening = r.s.lamps
	_at(r, LampEvening.FROM)
	_go(r, 2, all)
	var ma: NetMember = hm(r, a)
	_asks(r, ma, 4)
	_at(r, LampEvening.UNTIL - 9 - 2 * r.delay - 6)
	_go(r, 1, all)
	check(on_a.out == its.out and its.out.size() == 8 and r.host.day.ticks == LampEvening.UNTIL - 8, "eight are out as night comes")
	_asks(r, ma, 7)  # the guests hear of it when night has begun
	_go(r, 8, all)
	check(r.host.day.ticks == LampEvening.UNTIL and its.lit() == 2, "just in time")
	_asks(r, ma, 8)
	check(its.lit() == 2 and ma.ops_refused.is_empty(), "too late: not lit by hand, and no refusal")
	_go(r, 2 * r.delay + 4, all)
	check(on_a.lit() == 2, "the guest was told of the one in time")
	var same: int = 0
	for i: int in LampEvening.SELF_GAP * 7:
		_go(r, 1, all)
		same += int(on_a.out == its.out)
	check(same == LampEvening.SELF_GAP * 7 and its.out.is_empty(), "the others come on by themselves, on both in one order (%d of %d ticks)" % [same, LampEvening.SELF_GAP * 7])
	var late: Client = _join(r, 102, "miner", null, false)
	var on_late: LampEvening = LampEvening.new()
	all[late] = on_late
	_go(r, 2 * r.delay + 8, all)
	check(on_late.out.is_empty() and on_late.fresh.is_empty() and on_late.bright().is_empty(), "who comes by night finds them burning")
	check(not r.host.world_progress().marked(WorldProgress.MARK_LAMPS) and not a.s.client.progress.marked(WorldProgress.MARK_LAMPS), "and nobody has a mark for it")
	_free_rig(r)


## All lit, the host saves and closes, and opens the world again: the guests hear of the mark, and the next morning brings what it brings one who plays alone.
func _check_file() -> void:
	var r: Rig = _evening()
	await await_frames(1)
	_at(r, LampEvening.FROM)
	for i: int in 9:
		_tick(r, 20)
		r.host._changed = false
		_asks(r, r.s.local, i)
	check(r.host._changed, "the last one: the world is to be saved")
	for c: Vector2i in _wild(r.surface.data):
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0), Config.MAP_SURFACE, true)
	var file: PackedByteArray = WorldSave.capture(r.host.live_world("rig", 100))
	_free_rig(r)

	var alone: WorldSave.Saved = WorldSave.read(file)
	var d: WorldData = alone.maps[Config.MAP_SURFACE]
	check(alone.ok() and d.progress.marked(WorldProgress.MARK_LAMPS), "the file has the mark")

	var saved: WorldSave.Saved = WorldSave.read(file)
	Village.new_kind = Village.Kind.OAK
	r = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	r.surface.load_data(saved.maps[Config.MAP_SURFACE])
	r.dungeon.load_data(saved.maps[Config.MAP_DUNGEON])
	r.host.day.set_ticks(LampEvening.FROM + 600)
	var g: Client = _join(r, 101, "archer", null, false)
	var on_g: LampEvening = LampEvening.new()
	_go(r, 2 * r.delay + 8, {g: on_g})
	check(r.s.lamps.out.is_empty() and on_g.posts.is_empty(), "open again that evening: they burn")
	check(not LampEvening.awaits(g.surface.data, _day), "and the guest knows they were all lit")
	var m: Morning = _dawn(r)
	var stand: Array[Vector2] = []  # nothing grows before anybody's eyes, so he who is alone is given the same
	for p: Player in r.host.players_on(Config.MAP_SURFACE):
		stand.append(p.sim_position)
	d.progress.pass_time(DayClock.cycle() - 1, 0)
	var one: Morning = Morning.break_on(d, [], stand, func(e: EditLog.WorldEdit) -> void: EditLog.apply_to_data(d, e))
	check_eq([m.grown, m.grown], [one.grown, NamesKo.Grown.AFTER_LAMPS], "the morning says the same as alone")
	var now: WorldData = r.surface.data
	check(_wild(now).size() > 0 and _wild(now) == _wild(d), "and brings the same: %d, alone %d" % [_wild(now).size(), _wild(d).size()])
	check_eq(_wild(g.surface.data), _wild(now), "to the guest too")
	_free_rig(r)


static func _who(e: LampEvening) -> Array:
	return e.errands.map(func(x: LampHelp.Errand) -> Array: return [x.id, x.lamp, x.from, x.at, x.until, x.cells])


## Such an evening without rain, `done` of them behind the village.
func _dry_evening(done: int) -> Rig:
	var r: Rig = _evening()
	var world_seed: int = r.surface.data.world_seed
	while not Weather.rains(world_seed, _day).is_empty():
		_day = LampEvening.next(world_seed, _day + 1)
	r.host.world_progress().day = _day
	r.host.world_progress().tales[LampHelp.KEY] = done
	return r


## The villagers go out too (LampHelp): each machine has the same ones on the same ways, who comes late too; theirs burn for all, and the last may be one of theirs.
func _check_villagers() -> void:
	var r: Rig = _dry_evening(LampHelp.AFTER)
	await await_frames(1)
	var p: WorldProgress = r.host.world_progress()
	var its: LampEvening = r.s.lamps
	var a: Client = _join(r, 101, "archer", null, false)
	var on_a: LampEvening = LampEvening.new()
	var all: Dictionary = {a: on_a}
	_go(r, 10, all)
	check(on_a.posts.is_empty() and LampHelp.comes(a.surface.data, _day), "before it begins the guest knows that they come")
	_go(r, 50, all)
	if not check(its.errands.size() >= 4 and _who(on_a) == _who(its), "who goes where is the same there: %s, %s" % [_who(its), _who(on_a)]):
		return
	var ats: Array = its.errands.map(func(x: LampHelp.Errand) -> int: return x.at)
	var first: LampHelp.Errand = its.errands[ats.find(ats.min())]
	_go(r, first.at - r.host.day.ticks - 2, all)
	check(its.out.has(first.lamp) and on_a.out.has(first.lamp), "it is not there yet")
	_go(r, 2 * r.delay + 10, all)
	check(its.by == {first.lamp: first.id} and on_a.by == its.by and on_a.fresh == [first.lamp], "its lamp burns on both, and is known to be its: %s, %s" % [its.by, on_a.by])

	var b: Client = _join(r, 102, "miner", null, false)
	var on_b: LampEvening = LampEvening.new()
	all[b] = on_b
	_go(r, 2 * r.delay + 8, all)
	check(_who(on_b) == _who(its) and on_b.out == its.out and on_b.fresh.is_empty(), "who comes late has them on the same ways, and no news of what burns: %s" % [_who(on_b)])

	# a player is at the lamp of one of them first, and lights all that are nobody's: the last is a villager's
	var ma: NetMember = hm(r, a)
	var last_at: int = ats.max()
	var taken: LampHelp.Errand = its.errands[ats.find(last_at)]
	var free: Array = its.waiting.filter(func(i: int) -> bool: return not its.errands.any(func(x: LampHelp.Errand) -> bool: return x.lamp == i))
	for i: int in [taken.lamp] + free:
		_asks(r, ma, i)
		_go(r, 20, all)
	check(ma.ops_refused.is_empty() and free.size() >= LampHelp.LEFT and not its.waiting.is_empty(), "setup: some of theirs are still to come: %s" % [its.waiting])
	_go(r, last_at - r.host.day.ticks + 2 * r.delay + 10, all)
	check(p.marked(WorldProgress.MARK_LAMPS) and p.tale(LampHelp.KEY) == LampHelp.AFTER + 1, "the last was one of theirs: all are lit, and it counts")
	check(not its.by.has(taken.lamp) and its.by.size() == its.errands.size() - 1 and on_a.by == its.by, "the one he took is his: %s, %s" % [its.by, on_a.by])
	for c: Client in all:
		var seen: LampEvening = all[c]
		check(seen.waiting.is_empty() and not LampEvening.awaits(c.surface.data, _day) and c.s.client.bad_tally + c.s.bad_messages == 0, "each guest knows it")
	_free_rig(r)


## The evening that was the last they had to be shown: nobody is out on it, for who comes late either, and from the next day on each guest knows that they come.
func _check_the_last_alone() -> void:
	var r: Rig = _dry_evening(LampHelp.AFTER - 1)
	await await_frames(1)
	var p: WorldProgress = r.host.world_progress()
	var a: Client = _join(r, 101, "archer", null, false)
	var on_a: LampEvening = LampEvening.new()
	var all: Dictionary = {a: on_a}
	_go(r, 60, all)
	check(r.s.lamps.errands.is_empty() and on_a.errands.is_empty(), "they do not come yet")
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new()
	visit.among_others = true
	visit.hears_of_lamps(a.s.client.progress)
	for i: int in 9:
		_asks(r, hm(r, a), i)
		_go(r, 20, all)
	var b: Client = _join(r, 102, "miner", null, false)
	var on_b: LampEvening = LampEvening.new()
	all[b] = on_b
	_go(r, 2 * r.delay + 8, all)
	check(p.tale(LampHelp.KEY) == LampHelp.AFTER and p.marked(WorldProgress.MARK_LAMPS), "setup: the last it took")
	check(on_b.total == 9 and on_b.errands.is_empty() and a.s.client.progress.tale(LampHelp.KEY) == 0, "who comes now sees none of them out")
	visit.hears_of_lamps(a.s.client.progress)
	check_eq(visit.tells_of_promise(), "", "no word of it yet")
	_dawn(r)
	_go(r, 2 * r.delay + 8, all)
	check(all.keys().all(func(c: Client) -> bool: return c.s.client.progress.tale(LampHelp.KEY) == LampHelp.AFTER), "the next day each guest knows")
	visit.hears_of_lamps(a.s.client.progress)
	check_eq([visit.tells_of_promise(), visit.tells_of_promise()], [NamesKo.LAMPS_PROMISE_ALL, ""], "whoever he meets first says so, once")
	var late: VillagerTalk.Visit = VillagerTalk.Visit.new()
	late.hears_of_lamps(b.s.client.progress)
	check_eq(late.tells_of_promise(), "", "who came when it was so already hears nothing of it")
	_free_rig(r)


## An evening it rains on: nobody goes out, on the host's, on a guest's and on that of one who comes late, though all of them know that they do by now.
func _check_rain() -> void:
	var r: Rig = _evening()
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	p.tales[LampHelp.KEY] = LampHelp.AFTER
	while LampHelp.comes(d, _day):
		_day = LampEvening.next(d.world_seed, _day + 1)
	p.day = _day
	check(not Weather.rains(d.world_seed, _day).is_empty() and LampHelp.at_home(d), "setup: it rains")
	var a: Client = _join(r, 101, "archer", null, false)
	var on_a: LampEvening = LampEvening.new()
	var all: Dictionary = {a: on_a}
	_go(r, 60, all)
	var b: Client = _join(r, 102, "miner", null, false)
	var on_b: LampEvening = LampEvening.new()
	all[b] = on_b
	_go(r, 2 * r.delay + 8, all)
	check(b.s.client.progress.tale(LampHelp.KEY) == LampHelp.AFTER and on_a.total == 9 and on_b.total == 9, "the evening is there for each, and they know")
	check(r.s.lamps.errands.is_empty() and on_a.errands.is_empty() and on_b.errands.is_empty(), "nobody is out")
	_free_rig(r)
