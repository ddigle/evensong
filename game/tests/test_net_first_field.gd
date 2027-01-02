extends "res://tests/test_net_day.gd"
## The farmer's three seeds (FirstField) with two who play, in one process on the rig of tests/test_net_combat.gd:
##   - who hands his request over has them, once a world; he goes with them unsown: after the night the next one is given three
##   - the farmer waters what anyone sows; that it is ripe is told to all, and to who comes late; whoever cuts the last, those who had a hand in it are told so


func run() -> Array[String]:
	await _check_together()
	return failures


func _check_together() -> void:
	Village.new_kind = Village.Kind.OAK
	var r: Rig = _rig("paladin")
	Village.new_kind = Village.Kind.NONE
	r.delay = 2
	await await_frames(1)
	var d: WorldData = r.surface.data
	var p: WorldProgress = r.host.world_progress()
	var home: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	p.day = FirstField.FROM_DAY
	var own: NetMember = r.s.local
	own.player.teleport(home)
	own.player.inventory.clear()
	var c: Client = _join(r, 101, "archer", home, false)
	var heard: Dictionary[int, Array] = {0: [], 101: [], 102: []}
	_listen(r.s, heard[0])
	_listen(c.s, heard[101])
	hm(r, c).player.inventory.clear()
	_serve(r, hm(r, c))
	var bag: Inventory = hm(r, c).player.inventory
	check_eq([FirstField.at(p), bag.count_of(FirstField.SEED), bag.count_of(Farming.SICKLE)], [FirstField.At.GIVEN, 3, 1], "who brings it has the seeds, and a sickle")
	check(inventories_agree(r), "and sees them in his bag")
	check_eq(heard[101], [[FirstField.At.GIVEN, 0]], "and is told that they are to be sown")
	r.host.on_peer_disconnected(c.peer)
	_tick(r, Main.ERRAND_LOOK_TICKS + 4)
	check_eq(FirstField.at(p), FirstField.At.GIVEN, "he goes, and has sown none: nothing of it by day")
	var other: Client = _join(r, 103, "archer", home, false)  # another one of his class, in his slot
	hm(r, other).player.inventory.clear()
	_tick(r, Main.ERRAND_LOOK_TICKS + 4)
	_dawn(r)
	_tick(r, Main.ERRAND_LOOK_TICKS + 4)
	check_eq(FirstField.at(p), FirstField.At.NONE, "after the night they are to be given again")
	_serve(r, own)
	check_eq([FirstField.at(p), own.player.inventory.count_of(FirstField.SEED)], [FirstField.At.GIVEN, 3], "to the next who brings what he asks for")
	r.host.on_peer_disconnected(other.peer)
	r.host.farm_of(Config.MAP_SURFACE).stage_ticks_base = 60
	var plots: Array[Vector2i] = VillageFavour._garden(d).filter(func(x: Vector2i) -> bool: return Farming.field_at(d, x) == null or Farming.field_at(d, x).kind == Farming.KIND_NONE)
	var wind: int = FirstField.plots(d).y
	for i: int in 3:
		own.player.teleport(Villagers.feet(plots[i] + Vector2i.DOWN))
		_tick(r, 30)
		r.host.run_frame(own, _use(Config.MAP_SURFACE, plots[i], slot_of(own.player.inventory, FirstField.SEED), 0))
	check_eq(FirstField.plots(d).y, wind + 3, "three sown (%s)" % [own.ops_refused])
	_tick(r, Main.ERRAND_LOOK_TICKS + 4)
	check(FirstField.at(p) == FirstField.At.GROWS and range(3).all(func(i: int) -> bool: return Farming.field_at(d, plots[i]).wet), "the farmer waters them")
	heard[0].clear()
	var late: Client = _join(r, 102, "archer", home, false)
	_listen(late.s, heard[102])
	_tick(r, 2 * r.delay + 4)
	r.host.day.set_ticks(9000)
	_tick(r, Farming.RIPE_STAGE * 60 + 2 * Main.ERRAND_LOOK_TICKS)
	check_eq(FirstField.at(p), FirstField.At.RIPE, "ripe (%s)" % FirstField.plots(d))
	check_eq([heard[0], heard[102].back()], [[[FirstField.At.RIPE, 0]], [FirstField.At.RIPE, 0]], "both are told (%s)" % [heard])
	var m: NetMember = hm(r, late)
	for x: Vector2i in VillageFavour._garden(d).filter(func(x: Vector2i) -> bool: return Farming.field_at(d, x) != null and Farming.field_at(d, x).ripe()):
		m.player.teleport(Villagers.feet(x + Vector2i.DOWN))
		m.player.action_cell = x
		r.host._farm_impact(m, Farming.SICKLE)
	_tick(r, Main.ERRAND_LOOK_TICKS + 2 * r.delay + 4)
	var all: int = 1 << own.slot | 1 << m.slot
	check_eq([heard[0].back(), heard[102].back()], [[FirstField.At.OVER, all], [FirstField.At.OVER, all]], "the guest cut what the host had sown: both hear it was theirs")
	check_eq(late.surface.data.content_hash(), d.content_hash(), "the same garden on both")
	# sown at last after three nights, and withered: nobody has a first harvest of it
	p.tales[FirstField.KEY] = FirstField.At.GROWS + FirstField.NIGHT
	r.host.first_field.given(d, "paladin")
	r.host.first_field.worked(d, own.slot, plots[0], false)
	_tick(r, 2 * Main.ERRAND_LOOK_TICKS)
	check_eq(heard[0].back(), [FirstField.At.OVER, 0], "sown, and nothing came of it: no word of a harvest")
	_serve(r, own, 1)
	check_eq(own.player.inventory.count_of(FirstField.SEED), 0, "once a world")
	check_eq(late.s.client.bad_tally + late.s.bad_messages + c.s.client.bad_tally + c.s.bad_messages, 0, "no message was refused")
	_free_rig(r)


static func _listen(s: NetSession, into: Array) -> void:
	s.told.connect(func(note: int, cell: Vector2i, n: int, _map: int) -> void:
		if note == NetProtocol.Note.FIRST_FIELD:
			into.append([n % FirstField.NIGHT, cell.x]))


## `m` hands the farmer what he asks for today (`later`: so many days on).
func _serve(r: Rig, m: NetMember, later: int = 0) -> void:
	var p: WorldProgress = r.host.world_progress()
	p.day += later
	p.served.clear()
	p.revision += 1
	var want: VillagerTalk.Request = VillagerTalk.request(&"farmer", r.surface.data.world_seed, p.day, p.day_tier)
	m.player.inventory.add(want.item, want.count)
	_ask(r, m, _brings(&"farmer", p.day))
	check(p.served.has(&"farmer"), "setup: served (%s)" % [m.ops_refused])
	_tick(r, Main.ERRAND_LOOK_TICKS + 2 * r.delay + 4)
