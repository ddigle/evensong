extends "res://tests/base_test.gd"
## The deer that cross the fields together (world/deer_herd.gd): on which days and from where, that they get over and are gone by the dusk, that one frightened
## takes the others along, that who is shut in breaks out, that a world saved with them has them again, and what is told of them.

var _nodes: Array[Player] = []


func run() -> Array[String]:
	_check_days()
	_check_sides()
	_check_crossing(Village.Kind.OAK, 3, 14)
	_check_crossing(Village.Kind.RIVER, 5, 21)
	_check_leaving(Village.Kind.OAK, 3)
	_check_leaving(Village.Kind.RIVER, 8)
	_check_fright()
	_check_shut_in()
	_check_kill()
	_check_saved()
	_check_nobody_tells()
	_check_word()
	await _check_main()
	for p: Player in _nodes:
		p.free()
	return failures


func _check_days() -> void:
	check_eq(range(1, 36).filter(func(d: int) -> bool: return DeerHerd.comes_on(d)), [14, 21, 28, 35], "every seventh day from the fourteenth on")
	for s: int in range(1, 41):
		for d: int in [14, 21, 28, 35]:
			check(DeerHerd.side_of(s, d) != DeerHerd.side_of(s, d + 7), "seed %d day %d: another side than the last time" % [s, d])
	check(DeerHerd.leg_at(0) == 0 and DeerHerd.leg_at(DeerHerd.LAST_LEG - 1) == DeerHerd.GROUNDS and DeerHerd.leg_at(DeerHerd.UNTIL) == DeerHerd.GROUNDS + 1,
		"from where they came in, by so many places, to where they leave")


## From the altar of the new map one sees as far as its north edge, but for its ends: they come by each side in turn all the same.
func _check_sides() -> void:
	for s: int in [1, 2] as Array[int]:  # one goes round the sides the one way, one the other
		var last: int = -1
		for day: int in [14, 21, 28, 35] as Array[int]:
			var h: Creatures = _world(Village.Kind.RIVER, s)
			_pass(h, day, 0, 60, [_player(h, h.data.altar_center_px() + Vector2(0.0, 40.0))])
			var c: Vector2i = Aim.feet_cell(h.deer.at)
			var far: Array[int] = [h.data.size.y - c.y, h.data.size.x - c.x, c.y, c.x]  # RigData.Dir's order
			var side: int = far.find(far.min())
			check(side == DeerHerd.side_of(s, day) or not [last, DeerHerd.side_of(s, day + 7)].has(side), "seed %d day %d: the day's own side, or one that is not the last time's or the next's: %s" % [s, day, c])
			last = side


func _world(kind: Village.Kind, s: int) -> Creatures:
	var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 1
	var h: Creatures = Creatures.new()
	h.setup(d, s)
	return h


func _player(h: Creatures, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(h.data, "paladin", at)
	_nodes.append(p)
	return p


## Ticks `from` to `to` of the day `day`; how many of the herd stood where they may not, or on one spot.
func _pass(h: Creatures, day: int, from: int, to: int, players: Array[Player]) -> int:
	var bad: int = 0
	for t: int in range(from, to):
		h.deer.tell(day, t)
		h.step(players)
		if t % 60 == 0:
			for c: CreatureSim in DeerHerd.members(h):
				bad += 0 if Movement.can_stand(h.data, c.pos) and h.can_walk(c.pos) else 1
	return bad


## With somebody by the altar all day long.
func _check_crossing(kind: Village.Kind, s: int, day: int) -> void:
	var what: String = "%s seed %d day %d" % [Village.Kind.keys()[kind], s, day]
	var h: Creatures = _world(kind, s)
	var me: Player = _player(h, h.data.altar_center_px() + Vector2(0.0, 40.0))
	var bad: int = _pass(h, day - 1, 0, 600, [me])
	check(DeerHerd.members(h).is_empty(), "%s: none the day before" % what)
	bad += _pass(h, day, 0, 60, [me])
	var mine: Array[CreatureSim] = DeerHerd.members(h)
	if not check_eq(mine.size(), DeerHerd.MANY, "%s: they are there at dawn" % what):
		return
	check(mine.all(func(c: CreatureSim) -> bool: return not DeerHerd._seen(c.pos, [me], h.data, 0.0)), "%s: where nobody saw them come" % what)
	check_eq(h.alive_count(&"deer"), Creatures.cap_of(&"deer"), "%s: the fields have their own besides" % what)
	var from: Vector2 = h.deer.at
	bad += _pass(h, day, 60, DeerHerd.UNTIL - 60, [me])
	mine = DeerHerd.members(h)
	check(mine.size() == DeerHerd.MANY and mine.all(func(c: CreatureSim) -> bool: return c.pos.distance_to(h.deer.at) <= DeerHerd.LAG_PX + Config.TILE),
		"%s: all of them together at the end of the day" % what)
	check(from.distance_to(h.deer.at) > 40.0 * Config.TILE, "%s: over the map: %s to %s" % [what, from, h.deer.at])
	bad += _pass(h, day, DeerHerd.UNTIL - 60, DeerHerd.UNTIL + 1200, [me])
	check(DeerHerd.members(h).is_empty(), "%s: gone by the dusk" % what)
	check_eq(bad, 0, "%s: never in the light, in a wall or on corrupted ground" % what)
	check(h.waiting.is_empty(), "%s: nobody is to come in their place" % what)


## With somebody after them as the dusk comes, one of them far behind: nobody is gone from before his eyes, and all of them are once he lets them be.
func _check_leaving(kind: Village.Kind, s: int) -> void:
	var what: String = "%s seed %d" % [Village.Kind.keys()[kind], s]
	var h: Creatures = _world(kind, s)
	var me: Player = _player(h, h.data.altar_center_px() + Vector2(0.0, 40.0))
	_pass(h, 14, 0, DeerHerd.UNTIL - 300, [me])
	var last: CreatureSim = DeerHerd.members(h)[-1]
	last.pos = h.deer._trail[0] if not h.deer._trail.is_empty() else last.pos
	var there: Array[CreatureSim] = DeerHerd.members(h)
	var before: int = there.size()
	var seen: int = 0
	var vanished: int = 0
	for t: int in range(DeerHerd.UNTIL - 300, DeerHerd.UNTIL + 1500):
		if not there.is_empty():
			var near: CreatureSim = there[0]
			for c: CreatureSim in there:
				if c.pos.distance_to(me.sim_position) < near.pos.distance_to(me.sim_position):
					near = c
			var way: Vector2 = near.pos - me.sim_position
			me.sim_position += way.limit_length(1.2 if t > DeerHerd.UNTIL - 299 else INF)
		h.deer.tell(14, t)
		h.step([me])
		var now: Array[CreatureSim] = DeerHerd.members(h)
		for c: CreatureSim in there:
			if DeerHerd._seen(c.pos, [me], h.data, 0.0):
				seen += 1
				vanished += 0 if now.has(c) else 1
		there = now
	check(before == DeerHerd.MANY and seen > 1500, "%s: he has them before him: %d" % [what, seen])
	check_eq(vanished, 0, "%s: none is gone from before his eyes" % what)
	me.sim_position = h.data.altar_center_px() + Vector2(0.0, 40.0)
	_pass(h, 14, DeerHerd.UNTIL + 1500, DeerHerd.UNTIL + 3000, [me])
	check(DeerHerd.members(h).is_empty(), "%s: gone once he lets them be" % what)


## A herd about its first meadow, everybody far off.
func _there(s: int) -> Creatures:
	var h: Creatures = _world(Village.Kind.OAK, s)
	h.list.clear()
	_pass(h, 14, 0, 60, [_player(h, h.data.altar_center_px())])
	return h


static func _where(mine: Array[CreatureSim]) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for c: CreatureSim in mine:
		out.append(c.pos)
	return out


func _check_fright() -> void:
	var h: Creatures = _there(3)
	var mine: Array[CreatureSim] = DeerHerd.members(h)
	var first: CreatureSim = mine[0]
	var was: PackedVector2Array = _where(mine)
	var from: Vector2 = first.pos - (h.data.altar_center_px() - first.pos).normalized() * 50.0
	var me: Player = _player(h, from)
	h.deer.tell(14, 60)
	h.step([me])
	check(mine.all(func(c: CreatureSim) -> bool: return c.state == CreatureSim.State.FLEE), "one sees him: all of them run")
	check(h.deer.ran.is_finite(), "to be heard once")
	h.deer.ran = Vector2.INF
	_pass(h, 14, 61, 110, [me])
	var one: Vector2 = first.pos - was[0]
	for i: int in mine.size():
		check((mine[i].pos - was[i]).normalized().dot(one.normalized()) > 0.5, "the same way: %s and %s" % [mine[i].pos - was[i], one])
	check(not h.deer.ran.is_finite(), "and not again for each of them")
	me.sim_position = h.data.altar_center_px()
	_pass(h, 14, 110, 1200, [me])
	check(mine.all(func(c: CreatureSim) -> bool: return c.pos.distance_to(h.deer.at) <= DeerHerd.ROAM_PX + 2.0 * Config.TILE), "left alone they are together again")
	var out: CreatureSim = mine[0]
	h.rest(out)
	me.sim_position = out.pos + Vector2(DeerHerd.WARY_PX - 4.0, 0.0)
	_pass(h, 14, 1200, 1201, [me])
	check_eq(out.state, CreatureSim.State.FLEE, "out of breath one still does not let him come near")


## In a cell with one side open, and him in that: it stands a while, then goes by him.
func _check_shut_in() -> void:
	var h: Creatures = _there(3)
	var c: CreatureSim = DeerHerd.members(h)[0]
	h.list = [c]
	var cell: Vector2i = Aim.feet_cell(c.pos)
	for x: int in range(-1, 5):
		for y: int in [-1, 1] as Array[int]:
			h.data.set_value(WorldData.Layer.PLACEABLE, cell + Vector2i(x, y), WorldData.PLACEABLE_TREE)
	h.data.set_value(WorldData.Layer.PLACEABLE, cell + Vector2i(-1, 0), WorldData.PLACEABLE_TREE)
	c.pos = Villagers.feet(cell)
	var me: Player = _player(h, c.pos + Vector2(30.0, 0.0))
	h.bolt(c, me.sim_position)
	var stood: int = 0
	while c.pos.distance_to(Villagers.feet(cell)) < 16.0 and stood < 400:
		stood += 1
		h.deer.flee(h, c, me)
	check_between(stood, DeerHerd.SHUT_TICKS, DeerHerd.SHUT_TICKS + 40, "driven into a corner it stands so long")
	check(c.pos.x > Villagers.feet(cell).x + 10.0, "and then goes by him: %s from %s" % [c.pos, Villagers.feet(cell)])


func _check_kill() -> void:
	var h: Creatures = _there(5)
	var mine: Array[CreatureSim] = DeerHerd.members(h)
	var me: Player = _player(h, mine[0].pos + Vector2(20.0, 0.0))
	check(h.hit(mine[0], 999, me.get_instance_id()), "one is killed")
	check_eq(h.edits.size(), Creatures.drops_for(&"deer", "paladin").size(), "it leaves what a deer leaves")
	check(h.waiting.is_empty(), "nobody comes in its place")
	check(mine.slice(1).all(func(c: CreatureSim) -> bool: return c.state == CreatureSim.State.FLEE), "the others run")
	for c: CreatureSim in mine.slice(1):
		h.hit(c, 999, me.get_instance_id())
	_pass(h, 14, 60, 600, [me])
	check(DeerHerd.members(h).is_empty(), "with the last of them they are gone for the day")


func _check_saved() -> void:
	var h: Creatures = _there(3)
	var me: Player = _player(h, h.data.altar_center_px())
	_pass(h, 14, 60, 9000, [me])
	var s: WorldSave.Saved = WorldSave.Saved.new()
	s.maps[Config.MAP_SURFACE] = h.data
	check_eq(WorldSave._read_herd(WorldSave._herd_bytes(h), s), "", "the file takes them as it takes the others")
	var again: Creatures = Creatures.new()
	again.setup(h.data, 3)
	WorldSave.apply_herd(again, s.herd)
	check_eq(DeerHerd.members(again).size(), DeerHerd.MANY, "loaded: they are there")
	_pass(again, 14, 9000, 9001, [me])
	check(again.deer.at.distance_to(h.deer.at) < 1.0, "about the same place")
	_pass(again, 14, 9001, DeerHerd.UNTIL + 600, [me])
	check(DeerHerd.members(again).is_empty(), "and they go on their way and leave")


## With nobody to tell the day (a clock that stands still) none come, and those of the world he loaded go once nobody sees them.
func _check_nobody_tells() -> void:
	var h: Creatures = _there(3)
	var mine: Array[CreatureSim] = DeerHerd.members(h)
	h.deer = DeerHerd.new()
	var by: Player = _player(h, mine[0].pos)
	by.vitals.hp = 0
	h.step([by])
	check_eq(DeerHerd.members(h).size(), DeerHerd.MANY, "not before his eyes")
	by.sim_position = h.data.altar_center_px()
	h.step([by])
	check(DeerHerd.members(h).is_empty(), "but once he is elsewhere")
	for i: int in 200:
		h.step([by])
	check(DeerHerd.members(h).is_empty(), "and none come")


## The day before: once, from her who lives here by then, else from the farmer.
func _check_word() -> void:
	var p: WorldProgress = WorldProgress.new()
	p.day = 13
	var bag: Inventory = Inventory.new()
	for tier: int in [0, 1] as Array[int]:
		var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, Village.Kind.OAK)
		d.progress = p
		p.altar_tier = tier
		Village.raise_edits(d, tier).map(func(e: EditLog.WorldEdit) -> void: EditLog.apply_to_data(d, e))
		var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(3, true, d)
		var who: StringName = &"innkeeper" if tier == 1 else &"farmer"
		var other: StringName = &"farmer" if tier == 1 else &"innkeeper"
		check_eq(visit.tells_of_deer(who, p), "", "tier %d: nothing on another day" % tier)
		visit.deer_tomorrow = RigData.Dir.NORTH
		check_eq(visit.tells_of_deer(other, p), "", "tier %d: not the %s's to say" % [tier, other])
		check(visit.talk(who, p, bag, DayClock.Phase.DAY).text != NamesKo.deer_tomorrow(RigData.Dir.NORTH), "first what is asked for")
		var says: String = visit.talk(who, p, bag, DayClock.Phase.DAY).text
		check(says == NamesKo.deer_tomorrow(RigData.Dir.NORTH) and says.contains("북쪽"), "tier %d: then this: %s" % [tier, says])
		check_eq(visit.tells_of_deer(who, p), "", "once")
		check(SpeechBubble.lines_of(says).size() <= 4, "in four short lines")


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.ensure_combat(Config.MAP_SURFACE)
	var h: Creatures = main.arenas[Config.MAP_SURFACE].herd
	h.spawning = true
	main.day_clock.pinned = false
	for day: int in [12, 13, 14] as Array[int]:
		main.world_progress().day = day
		main._feast_wait = 0
		main.step_folk()
		check_eq(main.visit.deer_tomorrow, DeerHerd.side_of(main.world.data.world_seed, 14) if day == 13 else -1, "day %d: whether they come tomorrow" % day)
	main.world_progress().day = 14
	main.day_clock.set_ticks(10)
	for i: int in 60:
		main.step_creatures()
	check_eq(DeerHerd.members(h).size(), DeerHerd.MANY, "played alone they come")
	check_eq(_told(main), [NamesKo.deer_pass(h.deer.at - main.player.sim_position)], "he is told once, and where")
	main.player.teleport(h.deer.at)
	check(_told(main).is_empty(), "not once he has them before him")
	_check_guest(main)


## The same machine as a session's guest: the host's word may be here while its own clock is still in the night before (the host tells it as the day begins):
## it is kept, and said once, after the one word that it is morning. What is left of it by that day's dusk is not said any more.
func _check_guest(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	main.net.client.combat = NetCombat.new()
	main.net.client.hour = NetProtocol.WorldState.new()
	main.net.world = main.world
	main.net.day = main.day_clock
	var tick: Callable = func(day: int, t: int) -> void:
		if day > p.day:
			p.begin_day(day)
		main.net.client.hour.day = day
		main.day_clock.set_ticks(t)
		main._look_for_morning()
		main._look_for_deer()
	var dawns: Callable = func() -> int: return main.hud._note_texts.count(NamesKo.dawn(NamesKo.Grown.NONE)) + main.hud._note_texts.count(NamesKo.dawn(NamesKo.Grown.SOME))
	main.hud._kept_back.clear()
	main.hud._note_texts.clear()
	main.player.teleport(main.world.data.altar_center_px() + Vector2(0, 60))
	var at: Vector2i = Vector2i(20, 20)
	p.begin_day(20)
	tick.call(20, DayClock.cycle() - 100)
	main._on_told(NetProtocol.Note.DEER_PASS, at, 0, Config.MAP_SURFACE)
	for t: int in range(DayClock.cycle() - 99, DayClock.cycle()):
		tick.call(20, t)
	check(_told(main).is_empty(), "his own night is not over: nothing yet")
	tick.call(21, 0)
	check(_told(main).is_empty(), "nor before the word that it is morning")
	for t: int in range(1, Main.MORNING_WAIT_TICKS + 5):
		tick.call(21, t)
	check_eq(_told(main), [NamesKo.deer_pass(WayMap.middle_of(at) - main.player.sim_position)], "then he hears it, once")
	check_eq(dawns.call(), 1, "and once that it is morning: %s" % [main.hud._note_texts])
	main.hud._kept_back.clear()
	main.current_map = Config.MAP_DUNGEON
	main._on_told(NetProtocol.Note.DEER_PASS, at, 0, Config.MAP_SURFACE)
	tick.call(21, DeerHerd.LAST_LEG)
	check(not main._deer_at.is_finite(), "by the dusk it is old")
	main.current_map = Config.MAP_SURFACE


## What waits to be said of them (Hud.note_while), as it is now.
static func _told(main: Main) -> Array:
	return main.hud._kept_back.map(main.hud._words_of).filter(func(t: String) -> bool: return t.contains("사슴 떼"))
