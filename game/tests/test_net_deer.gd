extends "res://tests/test_net_combat.gd"
## The deer that cross the fields together (world/deer_herd.gd) in a session, on the rig of tests/test_net_combat.gd: the host's clock brings them, those on
## the surface are told where they are as they come and the others as they come up, a guest sees them, hears them run together once, and sees them no more by
## the dusk. The herd itself is tests/test_deer_herd.gd's.

const DAY: int = DeerHerd.FROM_DAY

## Where each guest's machine was told they are (px), and the way from the altar said with it.
var _told: Dictionary[int, PackedVector2Array] = {}
var _ways: Array[int] = []


func run() -> Array[String]:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin", false, {}, true)
	Village.new_kind = Village.Kind.NONE
	r.delay = 3
	await await_frames(1)
	r.host.world_progress().altar_tier = 1
	var up: Client = _join(r, 501, "archer", null, false)
	var below: Client = _join(r, 502, "miner", null, false)
	for c: Client in [up, below] as Array[Client]:
		_listen(c)
	r.host.move_to_map(hm(r, below), Config.MAP_DUNGEON)
	r.host.world_progress().day = DAY - 1
	r.host.day.set_ticks(0)
	_tick(r, 60)
	check(_herd(r).is_empty() and _told[501].is_empty(), "none the day before")
	r.host.world_progress().day = DAY
	r.host.world_progress().revision += 1
	r.host.day.set_ticks(0)
	_tick(r, 60)
	var deer: DeerHerd = r.host.herd_on(Config.MAP_SURFACE).deer
	if check_eq(_herd(r).size(), DeerHerd.MANY, "the host's clock brings them"):
		_check_told(r, deer, up, below)
		_check_seen(r, deer, up)
		_check_gone(r, up)
	for c: Client in r.clients:
		check_eq(c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)
	return failures


func _listen(c: Client) -> void:
	_told[c.peer] = PackedVector2Array()
	c.s.told.connect(func(note: int, cell: Vector2i, n: int, _map: int) -> void:
		if note == NetProtocol.Note.DEER_PASS:
			_told[c.peer].append(WayMap.middle_of(cell))
			_ways.append(n))


static func _herd(r: Rig) -> Array[CreatureSim]:
	return DeerHerd.members(r.host.herd_on(Config.MAP_SURFACE))


func _check_told(r: Rig, deer: DeerHerd, up: Client, below: Client) -> void:
	var first: PackedVector2Array = _told[up.peer]
	var at: Vector2 = deer.at
	check(first.size() == 1 and first[0].distance_to(at) <= 2.0 * Config.TILE, "who is on the surface is told once where they are: %s, %s" % [first, at])
	check_eq(_ways, [Procession.compass(at - r.surface.data.altar_center_px())], "and which way from the altar")
	check(_told[below.peer].is_empty(), "who is below is not")
	r.host.day.set_ticks(DeerHerd.LAST_LEG / 2)
	_tick(r, 900)
	check(deer.at.distance_to(at) > 4.0 * Config.TILE, "setup: they have gone on")
	r.host.move_to_map(hm(r, below), Config.MAP_SURFACE)
	_tick(r, 40)
	var now: PackedVector2Array = _told[below.peer]
	check(now.size() == 1 and now[0].distance_to(deer.at) <= 3.0 * Config.TILE, "coming up he is, and where they are by now: %s, %s" % [now, deer.at])
	check_eq(_told[up.peer].size(), 1, "the other not again")


func _deer_of(c: Client) -> Array[NetProtocol.CreatureState]:
	return c.s.client.combat.creature_last.creatures.filter(func(e: NetProtocol.CreatureState) -> bool: return e.kind == DeerHerd.KIND)


func _check_seen(r: Rig, deer: DeerHerd, up: Client) -> void:
	var mine: Array[CreatureSim] = _herd(r)
	var combat: NetCombat = up.s.client.combat
	combat.deer_ran = Vector2.INF
	hm(r, up).player.teleport(deer.at + Vector2(0.0, 150.0))
	_tick(r, 12)
	check(_deer_of(up).size() >= DeerHerd.MANY and not combat.deer_ran.is_finite(), "he sees all of them, at rest: %d" % _deer_of(up).size())
	hm(r, up).player.teleport(mine[0].pos + Vector2(0.0, 40.0))
	_tick(r, 12)
	check(mine.all(func(c: CreatureSim) -> bool: return c.state == CreatureSim.State.FLEE), "one sees him: all of them run")
	check(combat.deer_ran.is_finite() and combat.deer_ran.distance_to(mine[0].pos) < DeerHerd.HEARS_PX + 4.0 * Config.TILE, "and he hears it: %s" % combat.deer_ran)
	combat.deer_ran = Vector2.INF
	_tick(r, 30)
	check(not combat.deer_ran.is_finite(), "once")
	var lone: CreatureSim = r.host.herd_on(Config.MAP_SURFACE).list.filter(func(c: CreatureSim) -> bool: return c.kind == DeerHerd.KIND and not c.bound)[0]
	hm(r, up).player.teleport(lone.pos + Vector2(0.0, 120.0))
	_tick(r, 12)
	combat.deer_ran = Vector2.INF
	hm(r, up).player.teleport(lone.pos + Vector2(0.0, 40.0))
	_tick(r, 12)
	check(lone.state == CreatureSim.State.FLEE and not combat.deer_ran.is_finite(), "a deer of the fields runs without it")


func _check_gone(r: Rig, up: Client) -> void:
	hm(r, up).player.teleport(r.surface.data.altar_center_px() + Vector2(0.0, 40.0))
	r.host.day.set_ticks(DeerHerd.UNTIL + 1)
	for i: int in 15:  # the clock was put on: they still have the way before them
		_tick(r, 400 if not _herd(r).is_empty() else 0)
	check(_herd(r).is_empty(), "once the dusk is there they go where nobody sees them")
	var late: Client = _join(r, 503, "cleric", null, false)
	_listen(late)
	r.host.move_to_map(hm(r, late), Config.MAP_DUNGEON)
	_tick(r, 40)
	r.host.move_to_map(hm(r, late), Config.MAP_SURFACE)
	_tick(r, 40)
	check(_told[late.peer].is_empty() and _told[up.peer].size() == 1, "who comes now is told nothing")
