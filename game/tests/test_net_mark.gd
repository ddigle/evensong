extends "res://tests/test_net_march.gd"
## The elite of the day in a session (docs/design/foes.md, 발굴 "오늘의 표적"; tests/test_day_mark.gd alone), in one process: the host puts it down on the day
## somebody asks for a crystal, a guest's machine works out the same place, kind and trick by itself, everyone on every map hears of its fall, who comes
## later is told without a word, and it is one a day for all together.

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")


func run() -> Array[String]:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	rig_dungeon2 = true
	var r: Rig = _rig("paladin", true)
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	_check_unasked(r, a)
	NewWorldsTest.put(r.surface.data, Village.raise_edits(r.surface.data, 1))  # the smith and the innkeeper live there
	if check(a.mark != null and VillagerTalk.lives(r.surface.data, &"smith"), "the host's first dungeon has it, and a village asks"):
		_check_stands(r, a)
		_check_falls(r, a)
		_check_dawn(r, a)
		_check_opened(r, a)
		_check_below(r, a)
	_free_rig(r)
	return failures


## The next day somebody asks for a crystal and it is dungeon `map`'s turn, by the host's clock: its dawn.
func _next_asked(r: Rig, map: int = Config.MAP_DUNGEON) -> WorldProgress:
	var p: WorldProgress = r.host.world_progress()
	p.altar_tier = 1
	var next: WorldProgress = WorldProgress.new()
	next.day_tier = 1
	next.day = p.day + 1
	while not VillagerTalk.wants_crystal(r.surface.data, next) or DayMark.map_of(r.surface.data.world_seed, next) != map:
		next.day += 1
	p.day = next.day - 1
	r.host.day.set_ticks(DayClock.cycle() - 1)
	r.host._step_day()
	return p


## A day on which somebody would ask for a crystal, whose house does not stand yet.
func _check_unasked(r: Rig, a: Arena) -> void:
	var p: WorldProgress = r.host.world_progress()
	var began: int = p.day
	var s: int = r.surface.data.world_seed
	while VillagerTalk.crystals_asked(s, p.day) == VillagerTalk.crystals_asked(s, p.day - 1):
		p.day += 1
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(a.mark.spot == null and a.mark.foe == null, "nobody lives there who asks for one: none stands")
	p.day = began


## It falls, and the day breaks before anybody is told: the word is of the day it stood on, and the new day's is to be found.
func _check_dawn(r: Rig, a: Arena) -> void:
	if not check(a.mark.foe != null, "setup: one stands"):
		return
	_told[453].clear()
	var stood: int = a.mark.foe_day
	a.hit_heretic(a.mark.foe, 100000)
	_next_asked(r)
	_tick(r, 8)
	var days: Array = _told[453].map(func(word: Array) -> int: return word[2])
	check(r.host.world_progress().day != stood and days == [DayMark.day_byte(stood)], "fallen at dawn: told of yesterday's (%s)" % [_told[453]])
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe != null, "and today's stands")


func _check_stands(r: Rig, a: Arena) -> void:
	QuietRooms._known.clear()
	_listen(_join(r, 451, "archer"))
	check(not QuietRooms._known.is_empty(), "a guest has the places worked out as he comes in, not at the first look")
	var below: Client = _join(r, 452, "cleric")
	_listen(below)
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON)
	_tick(r, 8)
	var p: WorldProgress = _next_asked(r)
	a.spawn_timer = -60 * 60 * 60
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	var spot: DayMark.Spot = a.mark.spot
	if not check(spot != null and spot.day == p.day and a.mark.foe != null, "the morning somebody asks for one: it stands"):
		return
	for c: Client in r.clients:
		var theirs: DayMark.Spot = DayMark.asked(c.surface.data, c.s.client.progress)
		check(theirs != null and theirs.day == spot.day and theirs.cell == spot.cell and theirs.kind == spot.kind and theirs.trick == spot.trick and theirs.way == spot.way, "peer %d works out the same" % c.peer)
	var seen: HereticSim = null
	for h: HereticSim in _mirror(r, below).heretics:
		seen = h if h.id == a.mark.foe.id else seen
	check(seen != null and seen.elite and seen.trick == spot.trick and seen.kind == spot.kind, "who is down there has it on its machine, its trick as it was told")


func _check_falls(r: Rig, a: Arena) -> void:
	if a.mark.foe == null:
		return
	_told[451].clear()
	_told[452].clear()
	var at: Vector2i = Aim.feet_cell(a.mark.foe.pos)
	var day: int = r.host.world_progress().day
	a.hit_heretic(a.mark.foe, 100000)
	_tick(r, 8)
	var word: Array = [NetProtocol.Note.DAY_MARK_FELL, at, DayMark.day_byte(day), Config.MAP_DUNGEON]
	check(_told[451] == [word] and _told[452] == [word], "it falls: told above and below (%s)" % [_told])
	var late: Client = _join(r, 453, "miner")
	_listen(late)
	r.host.send_combat_snapshot(453, Config.MAP_SURFACE)
	_tick(r, 8)
	var silent: Array = [NetProtocol.Note.DAY_MARK_FELL, Walls.NO_CELL, DayMark.day_byte(day), Config.MAP_DUNGEON]
	check(_told[453].has(silent) and not _told[453].has(word), "who comes later that day knows it too, without a tile (%s)" % [_told[453]])
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe == null and a.mark.spot != null, "one a day for all")
	_told[453].clear()
	_next_asked(r)
	a.elite_rest = 10 * Config.NET_TICK_RATE
	_tick(r, 2 * Config.NET_TICK_RATE)
	r.host.send_combat_snapshot(453, Config.MAP_SURFACE)
	_tick(r, 8)
	check(a.mark.foe == null and a.mark.to_be_found() and _told[453].is_empty(), "the next one's day, the elites resting still: to come, so nobody is told it is no more (%s)" % [_told[453]])
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	r.host.send_combat_snapshot(453, Config.MAP_SURFACE)
	_tick(r, 8)
	check(a.mark.foe != null and _told[453].is_empty(), "the next one stands, and nobody is told otherwise (%s)" % [_told[453]])


## The host's world opened again on a day whose elite fell: none, though the elites have rested, and whoever comes is told. While it stands nobody is.
func _check_opened(r: Rig, a: Arena) -> void:
	var p: WorldProgress = r.host.world_progress()
	check(a.mark.foe != null and p.marked(WorldProgress.MARK_ELITE), "setup: today's stands, and the world's file will say it did")
	a.mark = DayMark.new()
	_told[453].clear()
	_tick(r, Main.DAY_MARK_LOOK_TICKS + 1)
	r.host.send_combat_snapshot(453, Config.MAP_SURFACE)
	_tick(r, 8)
	check(a.mark.foe != null and _told[453].is_empty(), "opened again while it stands: the same one, and nobody is told otherwise (%s)" % [_told[453]])
	a.heretics.clear()
	a.mark = DayMark.new()
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe == null and a.mark.gone(), "opened again after it fell: none today")
	r.host.send_combat_snapshot(453, Config.MAP_SURFACE)
	_tick(r, 8)
	check_eq(_told[453], [[NetProtocol.Note.DAY_MARK_FELL, Walls.NO_CELL, DayMark.day_byte(p.day), Config.MAP_DUNGEON]], "and who comes is told, without a tile")
	_next_asked(r)
	a.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(a.mark.foe != null, "the next one stands")


## The second dungeon's turn: it stands there alone, every guest's machine works out the same, and its fall is told with that dungeon's tile.
func _check_below(r: Rig, first: Arena) -> void:
	var second: Arena = r.host.arenas.get(Config.MAP_DUNGEON2, null)
	if not check(second != null and second.mark != null, "setup: the host's second dungeon"):
		return
	var below: Client = r.clients.filter(func(c: Client) -> bool: return c.peer == 452)[0]
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON2)
	_tick(r, 8)
	var p: WorldProgress = _next_asked(r, Config.MAP_DUNGEON2)
	first.spawn_timer = -60 * 60 * 60
	second.spawn_timer = first.spawn_timer
	first.elite_rest = 0
	second.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	var spot: DayMark.Spot = second.mark.spot
	if not check(spot != null and spot.day == p.day and second.mark.foe != null and first.mark.spot == null, "it stands in the second dungeon, and none in the first"):
		return
	for c: Client in r.clients:
		var theirs: DayMark.Spot = DayMark.asked(c.surface.data, c.s.client.progress)
		check(theirs != null and theirs.map == Config.MAP_DUNGEON2 and theirs.cell == spot.cell and theirs.kind == spot.kind and theirs.trick == spot.trick, "peer %d works out the same" % c.peer)
	_told[453].clear()
	var at: Vector2i = Aim.feet_cell(second.mark.foe.pos)
	second.hit_heretic(second.mark.foe, 100000)
	_tick(r, 8)
	check_eq(_told[453], [[NetProtocol.Note.DAY_MARK_FELL, at, DayMark.day_byte(p.day), Config.MAP_DUNGEON2]], "it falls: told above")
	_told[453].clear()
	r.host.send_combat_snapshot(453, Config.MAP_SURFACE)
	_tick(r, 8)
	check_eq(_told[453], [[NetProtocol.Note.DAY_MARK_FELL, Walls.NO_CELL, DayMark.day_byte(p.day), Config.MAP_DUNGEON2]], "and who comes later, without a tile")
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON)
	first.elite_rest = 0
	_tick(r, 2 * Config.NET_TICK_RATE)
	check(first.mark.foe == null, "the first's of the day before, which waited while nobody was there, is no mark any more, and no other comes")
