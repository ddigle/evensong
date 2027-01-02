extends "res://tests/base_test.gd"
## The pilgrims' road (world/pilgrim_road.gd) and who comes in by it (world/pilgrim.gd).


const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]


func run() -> Array[String]:
	_check_places()
	_check_lamps()
	_check_one_each()
	_check_guards()
	_check_put_out()
	_check_stretches()
	await _check_night()
	_check_thanks()
	_check_told()
	_check_late()
	_check_barred()
	_check_short()
	await _check_main()
	return failures


func _world(world_seed: int, tier: int = 0, kind: int = Village.Kind.OAK) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d, [])):
		d.set_value(e.layer, e.cell, e.value)
	return d


## Lanterns on the first `n` places wanted.
func _light(d: WorldData, n: int) -> void:
	for i: int in n:
		var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
		if left.is_empty():
			return
		d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, left[0]), WorldData.PLACEABLE_LANTERN)


## In each village, at each tier: places outside the altar's light that all take a lantern, and a way along all of them to the altar.
func _check_places() -> void:
	check_eq(range(1, 13).filter(func(day: int) -> bool: return PilgrimRoad.comes(day)), [3, 7, 11], "every fourth day")
	for kind: int in KINDS:
		for world_seed: int in [1, 2, 3, 4]:
			for tier: int in [0, 1, 2]:
				var d: WorldData = _world(world_seed, tier, kind)
				var here: String = "village %d seed %d tier %d" % [kind, world_seed, tier]
				var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
				var second: int = all.filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 1).size()
				check(all.size() - second >= 2 and all.size() <= 14 and (second > 0) == (tier >= Config.ENTRANCE2_TIER), "a road that ends: %d places, %d on the second, %s" % [
					all.size(), second, here])
				for p: PilgrimRoad.Post in all:
					var c: Vector2i = PilgrimRoad.spot(d, p)
					check(c.x >= 0 and p.lamp.x < 0, "a lantern can be built by %s, %s" % [p.at, here])
					check(Villagers.feet(p.at).distance_to(d.altar_center_px()) > WorldProgress.radius_px(d), "%s lies outside the light, %s" % [p.at, here])
				var asked: int = PilgrimRoad.wanted(all).size()
				check(asked >= 1 and asked <= PilgrimRoad.STRETCH, "a stretch at once: %d" % asked)
				_light(d, 20)
				all = PilgrimRoad.posts(d)
				check(PilgrimRoad.wanted(all).is_empty(), "each lamp built where one is wanted lights its place, %s" % here)
				for road: int in ([0, 1] if second > 0 else [0]) as Array[int]:
					var lamps: Array[PilgrimRoad.Post] = PilgrimRoad.lit(all, road)
					var way: PackedVector2Array = PilgrimRoad.way(d, lamps)
					check(way.size() > 1 and way[-1].distance_to(d.altar_center_px()) < Config.PRAYER_CIRCLE_RADIUS_PX + 3.0 * Config.TILE, "a way to the altar, road %d, %s" % [road, here])
					for p: PilgrimRoad.Post in lamps:
						var least: float = INF
						for at: Vector2 in way:
							least = minf(least, at.distance_to(Villagers.feet(p.lamp)))
						check(least <= (PilgrimRoad.NEAR + 1.0) * Config.TILE, "it leads by the lamp of %s, %s" % [p.at, here])
	check(PilgrimRoad.posts(null).is_empty(), "no world: no road")
	check(PilgrimRoad.posts(SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.NONE)).is_empty(), "no village: none either")


func _check_lamps() -> void:
	var d: WorldData = _world(1, 1)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).is_empty(), "dark: nobody comes")
	_light(d, 1)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).is_empty(), "one lamp of a stretch is not yet a way")
	_light(d, 2)
	check_eq(PilgrimRoad.followed(PilgrimRoad.posts(d), 3).size(), 3, "a stretch lit whole: he follows it")
	_light(d, 20)
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	check(PilgrimRoad.wanted(all).is_empty(), "all lit: nothing wanted")
	check(PilgrimRoad.followed(all, 3)[0].road == 0 and PilgrimRoad.followed(all, 7)[0].road == 1, "by the two roads in turn")
	d.set_value(WorldData.Layer.PLACEABLE, all[0].lamp, WorldData.PLACEABLE_NONE)
	check(PilgrimRoad.followed(PilgrimRoad.posts(d), 3)[0].road == 1, "one taken away: that road is dark, he takes the other")


## A lantern lights one place only, the nearest: half way between two it is not both's.
func _check_one_each() -> void:
	var d: WorldData = _world(1)
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	for i: int in range(1, all.size()):
		var c: Vector2i = (all[i - 1].at + all[i].at) / 2
		var was: int = d.get_value(WorldData.Layer.PLACEABLE, c)
		d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN)
		check(PilgrimRoad.posts(d).filter(func(p: PilgrimRoad.Post) -> bool: return p.lamp.x >= 0).size() <= 1, "one lantern, one place: %s" % c)
		d.set_value(WorldData.Layer.PLACEABLE, c, was)


## Only a stretch lit whole keeps the night off, and what is kept of it is looked up anew as lanterns come and go.
func _check_guards() -> void:
	var d: WorldData = _world(1, 1)
	var first: Vector2i = PilgrimRoad.spot(d, PilgrimRoad.posts(d)[0])
	var feet: Vector2 = Villagers.feet(first) + Vector2(20, 0)
	check(not PilgrimRoad.guards(d, feet), "dark: none")
	_light(d, 1)
	check(not PilgrimRoad.guards(d, feet), "one lamp of three: not yet")
	_light(d, 2)
	check(PilgrimRoad.guards(d, feet) and not PilgrimRoad.guards(d, feet + Vector2(0, (PilgrimRoad.GUARD + 2.0) * Config.TILE)), "the stretch whole: round its lamps")
	var off: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in [Vector2i(20, 85), Vector2i(100, 85), Vector2i(64, 88)] as Array[Vector2i]:
		if d.get_value(WorldData.Layer.PLACEABLE, c) == 0:
			off = c
	d.set_value(WorldData.Layer.PLACEABLE, off, WorldData.PLACEABLE_LANTERN)
	check(not PilgrimRoad.guards(d, Villagers.feet(off)), "a lantern off the road keeps nothing away")
	check(not PilgrimRoad.guards(_world(2, 1), feet), "another world's lamps are not this one's")
	d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.posts(d)[1].lamp, WorldData.PLACEABLE_NONE)
	check(not PilgrimRoad.guards(d, feet), "one taken away: no more")


## A light grown larger, or the altar moved, takes places in, but the others stay in the stretch they were: what was lit whole stays so.
func _check_put_out() -> void:
	var d: WorldData = _world(1)
	_light(d, 3)
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	var at: Vector2i = all[1].lamp
	var feet: Vector2 = Villagers.feet(all[0].lamp + Vector2i(0, 1))
	check(PilgrimRoad.guards(d, feet), "setup: a stretch lit whole keeps the night off")
	EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_LANTERN_OUT))
	all = PilgrimRoad.posts(d)
	check(all[1].lamp.x < 0 and all[1].out == at and all[0].out.x < 0, "put out: its place is dark, and knows by which lantern")
	check(not PilgrimRoad.guards(d, feet) and PilgrimRoad.lit(all, 0).is_empty(), "the stretch is not whole: foes come up there, the pilgrim does not")
	check(PilgrimRoad.wanted(all).all(func(p: PilgrimRoad.Post) -> bool: return p.at != all[1].at), "nobody is asked for a lantern where one stands")
	check(Movement.is_blocked(d, at), "it blocks as it did")
	var by: Vector2 = Villagers.feet(at + Vector2i(0, 1))
	check(not Building.toggle_door(d, by + Vector2(0, 6 * Config.TILE), at).ok(), "from afar nobody lights it")
	var lit: WorldItems.Outcome = Building.toggle_door(d, by, at)
	check(lit.ok() and lit.edits.size() == 1 and lit.edits[0].value == WorldData.PLACEABLE_LANTERN, "beside it one does, for nothing")
	check_eq(Building.built_at(d, at), [Building.LANTERN, at], "and may take it down like any other")
	var back: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	check(back != null and back.get_value(WorldData.Layer.PLACEABLE, at) == WorldData.PLACEABLE_LANTERN_OUT, "a file and a guest have it as it is")
	d.progress = WorldProgress.new()
	d.progress.day = 5
	Morning.break_on(d, [] as Array[StringName], [] as Array[Vector2], func(e: EditLog.WorldEdit) -> void: EditLog.apply_to_data(d, e))
	check(PilgrimRoad.posts(d)[1].lamp == at and PilgrimRoad.guards(d, feet), "by the dawn it burns again")


func _check_stretches() -> void:
	var taken: int = 0
	for kind: int in KINDS:
		for world_seed: int in range(1, 9):
			var d: WorldData = _world(world_seed, 1, kind)
			var here: String = "village %d seed %d" % [kind, world_seed]
			var was: Dictionary[Vector2i, int] = {}
			for p: PilgrimRoad.Post in PilgrimRoad.posts(d):
				was[p.at] = p.road * 10 + p.stretch
			_light(d, 20)
			var second: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d).filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 1)
			for p: PilgrimRoad.Post in second:
				if p.stretch > 0:
					d.set_value(WorldData.Layer.PLACEABLE, p.lamp, WorldData.PLACEABLE_NONE)
			var lit: Array[Vector2i] = []
			for p: PilgrimRoad.Post in PilgrimRoad.lit(PilgrimRoad.posts(d), 1):
				lit.append(p.at)
			d.progress.altar_tier = 2
			var now: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
			taken += was.size() - now.size()
			for p: PilgrimRoad.Post in now:
				check(was.has(p.at) and was[p.at] == p.road * 10 + p.stretch, "%s: %s stays in its stretch" % [here, p.at])
			for p: PilgrimRoad.Post in PilgrimRoad.lit(now, 1):
				lit.erase(p.at)
			for at: Vector2i in lit:
				check(Vector2(at).distance_to(Vector2(d.altar_rect.get_center())) * Config.TILE <= WorldProgress.radius_px(d) + PilgrimRoad.FROM_LIGHT * Config.TILE,
					"%s: %s was lit and is so, or lies in the light" % [here, at])
	check(taken > 0, "some are taken in: %d" % taken)
	var m: WorldData = _world(1, 1)
	var end: PilgrimRoad.Post = PilgrimRoad.posts(m).filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 0)[-1]
	check(end.stretch == 1, "the first road ends in a stretch of its own")
	m.set_value(WorldData.Layer.PLACEABLE, end.at, WorldData.PLACEABLE_LANTERN)
	check(not PilgrimRoad.guards(m, Villagers.feet(end.at)), "its lamp alone, the road before it dark: it keeps nothing away")
	_light(m, 20)
	check(PilgrimRoad.guards(m, Villagers.feet(end.at)), "the road lit up to it: it does")
	m = _world(1, 1)
	var n: int = PilgrimRoad.posts(m).size()
	m.altar_rect = Rect2i(PilgrimRoad.posts(m)[1].at, Config.ALTAR_FOOTPRINT)
	for p: PilgrimRoad.Post in PilgrimRoad.posts(m):
		check(Villagers.feet(p.at).distance_to(m.altar_center_px()) > WorldProgress.radius_px(m), "the altar moved onto the road: %s lies out of its light" % p.at)
	check(PilgrimRoad.posts(m).size() < n, "those by it are asked for no more")


func _check_night() -> void:
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = _world(world_seed)
		var parent: Node2D = add_node(Node2D.new()) as Node2D
		var one: Pilgrim = Pilgrim.new()
		one.step(parent, d, 3, Pilgrim.SETS_OUT)
		check(one.way.is_empty() and one.view == null, "a dark road: nobody")
		one.clear()
		_light(d, 20)
		one.step(parent, d, 4, Pilgrim.SETS_OUT)
		check(one.view == null, "nor on another day")
		one.step(parent, d, 3, Pilgrim.SETS_OUT - 1)
		check(one.view == null, "nor before the night")
		var blocked: int = 0
		var leaps: int = 0
		var gifts: int = 0
		var prayed: int = 0
		var astray: int = 0
		var was: Vector2 = Vector2.INF
		var t: int = Pilgrim.SETS_OUT
		while t < DayClock.cycle():
			one.step(parent, d, 3, t, d.altar_center_px())
			if one.view != null and one.view.visible:
				var s: Villagers.Spot = one.spot(d, t)
				var at: Vector2 = s.pos
				prayed += int(s.does == VillagerWork.PRAY)
				astray += int((s.does == VillagerWork.PRAY) != (at == one.way[-1] and not s.walking))
				leaps += 1 if was.is_finite() and at.distance_to(was) > 2.0 else 0
				blocked += 0 if Movement.can_stand(d, at) else 1
				was = at
			gifts += one.gift(d, t).size()
			if t == Pilgrim.LEAVES - 1:
				var far: float = was.distance_to(d.altar_center_px())
				check(not one.view.walking and far > Config.PRAYER_CIRCLE_RADIUS_PX and far < Config.PRAYER_CIRCLE_RADIUS_PX + 3.0 * Config.TILE,
					"he stands by the altar, out of the prayer's circle: %.0f px (seed %d)" % [far, world_seed])
			t += 1
		var faces: Array[StringName] = []
		for night: int in [3, 7, 11] as Array[int]:
			one.step(parent, d, night, Pilgrim.SETS_OUT)
			faces.append(one.view.face)
		check(faces[0] != faces[1] and faces[0] == faces[2] and faces[0] == Villagers.face_of(world_seed, &"pilgrim"), "two of them by turns (seed %d: %s)" % [world_seed, faces])
		check(leaps == 0 and gifts == 1, "no leap, one gift (seed %d: %d, %d)" % [world_seed, leaps, gifts])
		check_eq(blocked, 0, "his feet keep to open ground (seed %d)" % world_seed)
		check(prayed > 120 * Config.NET_TICK_RATE and astray == 0, "he prays all the while before the altar, and nowhere else (seed %d: %d, %d)" % [world_seed, prayed, astray])
		check(one.view == null or not one.view.visible, "gone by the morning (seed %d)" % world_seed)
		one.step(parent, d, 4, 0)
		await await_frames(1)
		check_eq(parent.get_child_count(), 0, "and his picture with him")


## A crystal for each stretch lit whole that he never thanked for (PilgrimRoad.thank); the world keeps how far that is.
func _check_thanks() -> void:
	var d: WorldData = _world(1, Config.ENTRANCE2_TIER)
	var p: WorldProgress = d.progress
	var inner: Array[PilgrimRoad.Post] = _stretch(d, 0)
	var outer: Array[PilgrimRoad.Post] = _stretch(d, 1)
	if not check(not inner.is_empty() and not outer.is_empty(), "setup: a second road of two stretches"):
		return
	_set_lamps(d, inner, true)
	var place: int = PilgrimRoad.place_of(PilgrimRoad.posts(d), inner[-1])
	check(_left(d, 3) == 1 and p.road_place(1) == place and p.road_place(0) == -1, "a stretch lit: one, and that road's place is kept (%d)" % p.road_place(1))
	check(_left(d, 7) == 0 and p.road_place(1) == place, "the next time by the same lamps: he comes, and leaves silver")
	_set_lamps(d, outer, true)
	check(_left(d, 11) == 1 and p.road_place(1) < place, "a stretch more: one more")
	p.set_road_place(1, -1)
	check_eq(_left(d, 15), 2, "two lit at once: two")
	p.set_road_place(1, -1)
	_set_lamps(d, outer, false)
	var came: Pilgrim = Pilgrim.new()
	came.follow(d, 3, Pilgrim.SETS_OUT)
	_set_lamps(d, outer, true)
	check(came.gift(d, Pilgrim.LEAVES)[0].drop.count == 1 and p.road_place(1) == place, "lit behind him while he stood at the altar: next time")


## Silver is told of too, once: alone, and to a guest, who hears from the host that he came and that no lamp was thanked for.
func _check_silver_note(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	var silver: Array = [NamesKo.road_gift(&"", Pilgrim.SILVER)]
	main.hud._note_texts.clear()
	main.pilgrim.gift(main.world.data, Pilgrim.LEAVES)
	main._note_thanks()
	main._note_thanks()
	check_eq(Array(main.hud._note_texts), silver, "silver: told of, once")
	var was: int = main.net.role
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	main.net.client.hour = NetProtocol.WorldState.new()
	main.net.client.hour.day = p.day
	# [when he set out, when by the guest's clock the road's new place comes (0: it does not), whether the guest was here before he went, what it is told]
	for night: Array in [[Pilgrim.SETS_OUT, 0, true, silver], [0, 0, true, []], [Pilgrim.SETS_OUT, Pilgrim.LEAVES + 2, true, []],
			[Pilgrim.SETS_OUT, Pilgrim.LEAVES - 40, true, []], [Pilgrim.SETS_OUT, 0, false, []]]:
		main.net.client.hour.set_out = night[0]
		main._guest_night = 0
		main._paid_seen = 0
		main.pilgrim.paid = 0
		main.hud._note_texts.clear()
		for t: int in [Pilgrim.LEAVES - 45, Pilgrim.LEAVES - 40, Pilgrim.LEAVES - 5, Pilgrim.LEAVES + 2, Pilgrim.LEAVES + Main.THANKS_LATE_TICKS,
				Pilgrim.LEAVES + Main.THANKS_LATE_TICKS + 1, Pilgrim.LEAVES + 2 * Main.THANKS_LATE_TICKS] as Array[int]:
			if t < Pilgrim.LEAVES and not night[2]:
				continue
			main.day_clock.set_ticks(t)
			p.road += 1 if t == night[1] else 0
			main._note_thanks()
		var told: Array = Array(main.hud._note_texts).filter(func(x: String) -> bool: return x == silver[0])
		check_eq(told, night[3], "a guest: came %s, a lamp thanked for at %d, here before he went %s" % [night[0] > 0, night[1], night[2]])
	main.net.client = null
	main.net.role = was


## The places of stretch `n` of the second road.
static func _stretch(d: WorldData, n: int) -> Array[PilgrimRoad.Post]:
	return PilgrimRoad.posts(d).filter(func(o: PilgrimRoad.Post) -> bool: return o.road == 1 and o.stretch == n)


## A lantern by each of `places`, or none.
static func _set_lamps(d: WorldData, places: Array[PilgrimRoad.Post], lit: bool) -> void:
	for o: PilgrimRoad.Post in places:
		for now: PilgrimRoad.Post in PilgrimRoad.posts(d):
			if now.at == o.at and (now.lamp.x < 0) == lit:
				d.set_value(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, now) if lit else now.lamp, WorldData.PLACEABLE_LANTERN if lit else WorldData.PLACEABLE_NONE)


## How many crystals the pilgrim of day `day` leaves (0: silver, -1: he does not come and leaves nothing, -2: anything else).
static func _left(d: WorldData, day: int) -> int:
	var one: Pilgrim = Pilgrim.new()
	one.follow(d, day, Pilgrim.SETS_OUT)
	var edits: Array[EditLog.WorldEdit] = one.gift(d, Pilgrim.LEAVES)
	if one.way.is_empty() and edits.is_empty():
		return -1
	if edits.size() != 1 or one.way.is_empty() or (edits[0].drop.item == ItemDB.MONEY) != (one.paid == day):
		return -2
	if one.paid == day:
		return 0 if edits[0].drop.count == Pilgrim.SILVER else -2
	return edits[0].drop.count if Element.CRYSTALS.has(edits[0].drop.item) else -2


## A session's guest is told when he set out (Pilgrim.set_out): where he is follows from that, for who comes in late too.
func _check_told() -> void:
	var d: WorldData = _world(1)
	var host: Pilgrim = Pilgrim.new()
	var guest: Pilgrim = Pilgrim.new()
	host.follow(d, 3, Pilgrim.SETS_OUT)
	guest.follow(d, 3, Pilgrim.SETS_OUT, host.set_out())
	check(host.set_out() == 0 and guest.night == Pilgrim.Night.DARK, "a dark road: both know why nobody comes")
	_light(d, 20)
	var late: int = Pilgrim.SETS_OUT + 10 * Pilgrim.LOOK_TICKS
	guest.follow(d, 3, late, 0)
	check(guest.way.is_empty() and guest.night == Pilgrim.Night.NONE, "lit, and the host's word is on its way: not yet")
	host.follow(d, 3, late)
	check_eq(host.set_out(), late, "he set out at that tick")
	guest.follow(d, 3, late + 7, host.set_out())
	var joined: Pilgrim = Pilgrim.new()
	joined.follow(d, 3, late + 500, host.set_out())
	for t: int in [late + 500, late + 900, Pilgrim.LEAVES - 1, Pilgrim.LEAVES + 200] as Array[int]:
		var at: Vector2 = host.spot(d, t).pos
		check(guest.spot(d, t).pos == at and joined.spot(d, t).pos == at and guest.night == Pilgrim.Night.COMES, "tick %d: in one place on all three (%s)" % [t, at])
	var odd: Pilgrim = Pilgrim.new()
	odd.follow(d, 3, late, 65535)
	check(odd.spot(d, late).pos == host.spot(d, Pilgrim.LEAVES - 1).pos and odd.spot(d, late).shown == 1.0, "a tick no day has: he is there already")
	for p: PilgrimRoad.Post in PilgrimRoad.posts(d):
		d.set_value(WorldData.Layer.PLACEABLE, p.lamp, WorldData.PLACEABLE_NONE)
	var after: Pilgrim = Pilgrim.new()
	after.follow(d, 3, late + 600, host.set_out())
	check(after.way.is_empty() and after.night == Pilgrim.Night.NONE, "come in after the lamps were taken: not told that he stays away")
	host.follow(d, 4, 0)
	check_eq(host.set_out(), 0, "a new day: nobody is on the road")


## A lamp set up late, one taken away before he leaves, a lamp shut in, and the picture put away.
func _check_late() -> void:
	var d: WorldData = _world(1)
	var one: Pilgrim = Pilgrim.new()
	one.follow(d, 3, Pilgrim.SETS_OUT)
	check(one.way.is_empty(), "dark at nightfall")
	_light(d, 20)
	var late: int = Pilgrim.SETS_OUT + 10 * Pilgrim.LOOK_TICKS
	one.follow(d, 3, late)
	check(one.way.size() > 1 and one.since == late and one.spot(d, late).pos == one.way[0], "lit later that night: he sets out then, from the last lamp")
	one.hide()
	one.follow(d, 3, late + 1)
	check(one.way.size() > 1 and one.gift(d, Pilgrim.LEAVES).size() == 1, "not shown (he is in a dungeon): his night goes on, and he leaves his gift")
	for p: PilgrimRoad.Post in PilgrimRoad.posts(d):
		d.set_value(WorldData.Layer.PLACEABLE, p.lamp, WorldData.PLACEABLE_NONE)
	check(one.gift(d, Pilgrim.LEAVES)[0].drop.item == ItemDB.MONEY, "the lamps taken away behind him: silver, he came")
	check_eq(_left(d, 7), -1, "a dark road: he does not come, and leaves nothing")
	one.clear()
	one.follow(d, 3, Pilgrim.SETS_OUT)
	_light(d, 20)
	one.follow(d, 3, (Pilgrim.LEAVES - 600) / Pilgrim.LOOK_TICKS * Pilgrim.LOOK_TICKS)
	check(one.night == Pilgrim.Night.LATE, "and that is why")
	check(one.way.is_empty(), "lit as it nearly dawns: too late for tonight")
	# a lamp in a closed room: the way goes by it
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(d)
	for y: int in range(-2, 3):
		for x: int in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				d.set_value(WorldData.Layer.WALL, all[1].lamp + Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	check(PilgrimRoad.way(d, PilgrimRoad.lit(all, 0)).size() > 1, "a lamp walled in: he comes all the same")


func _check_barred() -> void:
	var d: WorldData = _world(1)
	_light(d, 20)
	d.altar_rect = Rect2i()
	check(PilgrimRoad.way(d, PilgrimRoad.followed(PilgrimRoad.posts(d), 3)).is_empty(), "the altar carried: no way to it")
	check(NamesKo.road_wants(Vector2(50, -50), 3, false).contains("북동쪽 길에 등불 기둥 3개"), "the morning's word")
	check_eq(NamesKo.road_wants(Vector2.ZERO, 0, true), NamesKo.ROAD_WHOLE, "nothing wanted")
	check_eq(NamesKo.road_wants(Vector2(50, -50), 3, true), NamesKo.ROAD_WHOLE, "a stretch is lit: no more is asked for")
	var one: Pilgrim = Pilgrim.new()
	one.follow(d, 3, Pilgrim.SETS_OUT)
	check(one.way.is_empty() and one.night == Pilgrim.Night.NONE, "carried at nightfall: nothing is settled")
	d.altar_rect = Village.altar_home(d)
	one.follow(d, 3, Pilgrim.SETS_OUT + Pilgrim.LOOK_TICKS)
	check(one.night == Pilgrim.Night.COMES, "set down again: he comes")
	one.clear()
	var ring: Rect2i = d.altar_rect.grow(3)
	var walls: Array[Vector2i] = []
	for y: int in range(ring.position.y, ring.end.y):
		for x: int in range(ring.position.x, ring.end.x):
			var c: Vector2i = Vector2i(x, y)
			if not ring.grow(-1).has_point(c) and d.get_value(WorldData.Layer.WALL, c) == 0:
				walls.append(c)
				d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))
	one.follow(d, 3, Pilgrim.SETS_OUT)
	check(one.night == Pilgrim.Night.BARRED and one.gift(d, Pilgrim.LEAVES).is_empty(), "the altar walled in: barred")
	var t: int = Pilgrim.SETS_OUT + 1
	var looks: int = 0
	var mark: Array[Vector2i] = [Vector2i(-9, -9)]  # a look puts the lamps it tried there
	while t <= Pilgrim.LEAVES:
		one.follow(d, 3, t)
		if t % Pilgrim.BARRED_TICKS == 0:
			one._tried = mark
			one.follow(d, 3, t)
			looks += 1 if one._tried != mark else 0
			one._tried = []
		t += 1
	check_eq(looks, 0, "twice asked in one tick, looked once")
	check(one.night == Pilgrim.Night.BARRED, "barred all night: never told that it was lit too late")
	one.clear()
	one.follow(d, 3, Pilgrim.SETS_OUT)
	for c: Vector2i in walls:
		d.set_value(WorldData.Layer.WALL, c, 0)
	t = Pilgrim.SETS_OUT + 1
	while t < Pilgrim.SETS_OUT + 2 * Pilgrim.BARRED_TICKS:
		one.follow(d, 3, t)
		t += 1
	check(one.night == Pilgrim.Night.COMES, "the wall gone: he comes after all")
	check_ne(NamesKo.pilgrim_line(0, 0), NamesKo.pilgrim_line(1, 0), "another tale on another visit")


## The altar set down nearer and nearer to the way down: a road keeps two places at the least or is none, and that is told.
func _check_short() -> void:
	for kind: int in KINDS:
		var d: WorldData = _world(1, 0, kind)
		check(not PilgrimRoad.too_short(d), "village %d: at home there is a road" % kind)
		var from: Vector2 = Vector2(d.altar_rect.position)
		var to: Vector2 = Vector2(SurfaceGen.entrance_rect(d).position)
		var none: int = 0
		for i: int in 21:
			d.altar_rect.position = Vector2i(from.lerp(to, i / 20.0))
			var n: int = PilgrimRoad.posts(d).size()
			check(n != 1 and (n == 0) == PilgrimRoad.too_short(d), "village %d, %d of 20 of the way: %d places" % [kind, i, n])
			none += 1 if n == 0 else 0
		check(none > 0, "village %d: by the way down no road is left" % kind)
		d.altar_rect = Rect2i()
		check(not PilgrimRoad.too_short(d), "carried: nothing to tell")


## Someone goes round the altar all night, by him every eight seconds: his tale and three lines, a minute apart at the least, and none over another's words.
func _check_lines(main: Main) -> void:
	var p: Pilgrim = main.pilgrim
	var parent: Node2D = main.world.entities
	var d: WorldData = main.world.data
	p.clear()
	p.step(parent, d, main.world_progress().day, Pilgrim.SETS_OUT)
	var at: PackedInt32Array = []
	var from: int = Pilgrim.LEAVES - 7 * Pilgrim.SAYS_AGAIN / 2
	for t: int in range(from, Pilgrim.LEAVES, 30):
		p.step(parent, d, p.day, t)
		var by: bool = (t - from) % 480 < 60
		var was: int = p._said
		p.step(parent, d, p.day, t, p.view.position + Vector2(0, 30 if by else 110))
		if p._said > was:
			at.append(t)
			p.view.bubble._process(100.0)
	check(at.size() == Pilgrim.SAYS_MOST, "%d lines in a night: at %s" % [Pilgrim.SAYS_MOST, at])
	for i: int in range(1, at.size()):
		check(at[i] - at[i - 1] >= Pilgrim.SAYS_AGAIN, "a minute between two: %s" % at)
	p._said_at = 0
	p._spoke = false
	p.step(parent, d, p.day, Pilgrim.LEAVES - 1, p.view.position + Vector2(0, 30))
	check(not p.view.bubble.talking(), "and no more that night, however long")
	p.clear()
	p.step(parent, d, main.world_progress().day, Pilgrim.LEAVES - 100)
	var other: VillagerView = VillagerView.new()
	other.id = &"farmer"
	parent.add_child(other)
	other.say("...")
	var near: Vector2 = p.view.position + Vector2(0, 30)
	p.step(parent, d, p.day, Pilgrim.LEAVES - 99, near)
	check(other.bubble.talking() and not p.view.bubble.talking(), "he waits while another speaks")
	other.bubble.hush()
	p.step(parent, d, p.day, Pilgrim.LEAVES - 98, near)
	check(p.view.bubble.talking(), "then he does")
	other.say("...")
	check(other.bubble.talking() and not p.view.bubble.talking(), "who is spoken to speaks at once, and he is silent")
	# the tale was cut: from its beginning at the next coming, as often as it takes; the other lines are had once
	var off: Vector2 = near + Vector2(0, 90)
	var tale: PackedStringArray = p.view.bubble.lines
	p.step(parent, d, p.day, Pilgrim.LEAVES - 97, near)
	check(not p.view.bubble.talking(), "not to one who only stays there")
	other.bubble.hush()
	p.step(parent, d, p.day, Pilgrim.LEAVES - 96, off)
	p.step(parent, d, p.day, Pilgrim.LEAVES - 95, near)
	check(p.view.bubble.talking() and p.view.bubble.lines == tale and p._said == 1, "cut short: the whole tale again")
	p.hide()
	p.step(parent, d, p.day, Pilgrim.LEAVES - 94, off)
	p.step(parent, d, p.day, Pilgrim.LEAVES - 93, near)
	check(p.view.bubble.talking() and p.view.bubble.lines == tale, "gone below in the middle of it: again")
	p.view.bubble._process(100.0)
	p.step(parent, d, p.day, Pilgrim.LEAVES - 92, off)
	p.step(parent, d, p.day, Pilgrim.LEAVES - 91, near)
	check(not p.view.bubble.talking() and p._said == 1, "heard to its end: not again")
	p._said_at -= Pilgrim.SAYS_AGAIN
	p.step(parent, d, p.day, Pilgrim.LEAVES - 90, near)
	check(p.view.bubble.talking() and p.view.bubble.lines != tale and p._said == 2, "a minute after it a short line")
	other.say("...")
	p.step(parent, d, p.day, Pilgrim.LEAVES - 89, near)
	check_eq(p._said, 2, "that one cut short is said all the same")
	other.free()
	# the first who ever comes tells what they look for, however late in the world's life he does
	var road: int = d.progress.road
	for walked: int in [0, 1]:
		d.progress.road = walked
		p.clear()
		var late: int = PilgrimRoad.FIRST_DAY + 2 * PilgrimRoad.COMES_EVERY
		p.step(parent, d, late, Pilgrim.LEAVES - 80)
		p.step(parent, d, late, Pilgrim.LEAVES - 79, p.view.position + Vector2(0, 30))
		var first: String = NamesKo.pilgrim_line(0 if walked == 0 else 2, 0)
		check_eq("".join(p.view.bubble.lines).replace(" ", ""), first.replace(" ", ""), "his first words with %d walked before him" % walked)
	d.progress.road = road
	p.clear()
	p.step(parent, d, main.world_progress().day, Pilgrim.LEAVES - 78)


## The whole game, played alone: the morning's word, a lamp built, the night and what lies there in the morning.
static func _towards(p: Player, c: Vector2i) -> int:
	for s: int in 8:
		if Aim.target_cell(p.sim_position, s) == c:
			return s
	return 0


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	main.day_clock.pinned = false
	main.world_progress().day = 2
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main._show_daylight()
	main.step_day()
	var waits: Array = main.hud._kept_back.map(main.hud._words_of)
	check(str(waits[-2]).contains("등불 기둥 3개를 세워"), "the third morning: he is due: %s" % [waits])
	check_eq(waits[-1], NamesKo.LANTERN_HOW, "and after it, to who never had one, how a lamp is made")
	var made: Crafting.Recipe = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return r.output == &"lantern")[0]
	check(made.station == Crafting.WORKBENCH and made.inputs.size() == 2 and made.inputs[0].item == &"planks" and made.inputs[1].items().has(Config.MINED_ROCK_ITEM), "and so it is made")
	main.player.inventory.seen[&"lantern"] = true
	check_eq(main.hud._words_of(main.hud._kept_back[-1]), "", "who had one is not told")
	var opened: Callable = func(phase: DayClock.Phase) -> bool:
		main.hud._kept_back.clear()
		main._note_daylight(-1, phase)
		return main.hud._kept_back.map(main.hud._words_of).any(func(said: String) -> bool: return said.contains("등불 기둥 3개를 세워"))
	check_eq(opened.call(DayClock.Phase.DAY), false, "a new world says nothing of him as it opens")
	main.loaded = WorldSave.Saved.new()
	check_eq([opened.call(DayClock.Phase.DAY), opened.call(DayClock.Phase.NIGHT)], [true, false], "one opened again by day, the day he is due: told again")
	main.loaded = null
	main.hud._kept_back.clear()
	main._ticks_run = 0
	main.step_road()
	check_eq(main.road_wanted.size(), 3, "three beams stand")
	for i: int in 3:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, main.road_wanted[0], WorldData.PLACEABLE_LANTERN))
		main.step_road()
		check_eq(main.hud._note_texts[0], NamesKo.ROAD_LAMP.format({"n": 2 - i}) if i < 2 else NamesKo.ROAD_STRETCH, "lamp %d is told of" % i)
	check_eq(main.hud._note_texts.count(NamesKo.ROAD_STRETCH), 1, "the stretch once")
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.posts(d)[0].lamp, WorldData.PLACEABLE_NONE))
	main.step_road()
	if PilgrimRoad.posts(d).size() > 3:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, PilgrimRoad.posts(d)[3]), WorldData.PLACEABLE_LANTERN))
		main.step_road()
		var more: int = PilgrimRoad.posts(d).filter(func(p: PilgrimRoad.Post) -> bool: return p.road == 0 and p.stretch == 1).size() - 1
		check_eq(main.hud._note_texts[0], NamesKo.ROAD_LAMP.format({"n": more}) if more > 0 else NamesKo.ROAD_STRETCH, "a lamp of the second stretch counts for that one")
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, PilgrimRoad.spot(d, PilgrimRoad.posts(d)[0]), WorldData.PLACEABLE_LANTERN))
	main.step_road()
	main._note_road_morning()
	check(main.hud._kept_back.map(main.hud._words_of) == [NamesKo.ROAD_WHOLE] and PilgrimRoad.guards(d, Villagers.feet(PilgrimRoad.posts(d)[0].lamp)),
		"a morning with a stretch lit: it says that no foe comes up there, and so it is")
	# R124: somebody puts one out by night.
	main.day_clock.set_ticks(Config.DAY_TICKS + 60)
	var lamp: Vector2i = PilgrimRoad.posts(d)[0].lamp
	var told: int = main.hud._note_texts.count(NamesKo.ROAD_STRETCH)
	main.player.teleport(Arena.spawn_feet(lamp + Vector2i(0, 1)))
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lamp, WorldData.PLACEABLE_LANTERN_OUT))
	main.step_road()
	check_eq(main.hud._note_texts[0], NamesKo.road_out(Vector2.UP), "put out: which way, and what to do")
	check(main.road_wanted.is_empty() and main._pressed(main.player, lamp) == FKey.Does.LANTERN, "no new lamp is asked for, F is for the old one")
	main.player.aim_sector = _towards(main.player, lamp)
	check(main.pick_up() and d.get_value(WorldData.Layer.PLACEABLE, lamp) == WorldData.PLACEABLE_LANTERN, "F lights it")
	main.step_road()
	check(main.hud._note_texts[0] == NamesKo.ROAD_RELIT and main.hud._note_texts.count(NamesKo.ROAD_STRETCH) <= told, "told of, and not as a lamp the more")
	check(not main.hud._note_texts.has(NamesKo.road_out(Vector2.UP)), "and that it went out is no longer said")
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lamp, WorldData.PLACEABLE_LANTERN_OUT))
	main.step_road()
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.day_clock.set_ticks(0)
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lamp, WorldData.PLACEABLE_LANTERN))
	main.step_road()
	check(not main.hud._note_texts.has(NamesKo.ROAD_RELIT) and not main.hud._note_texts.has(NamesKo.ROAD_STRETCH), "lit by the dawn: nothing is said")
	main.day_clock.set_ticks(Pilgrim.SETS_OUT - 1)
	main.step_day()
	main.step_road()
	check(main.hud._note_texts[0] == NamesKo.ROAD_COMES and main.pilgrim.view != null and main.road_wanted.is_empty(), "the night: he comes, no beams: %s" % [main.hud._note_texts])
	main.day_clock.set_ticks(Pilgrim.LEAVES - 1)
	main.step_road()
	main.player.teleport(main.pilgrim.view.position + Vector2(0, 20))
	main.step_road()
	check(main.pilgrim.view.bubble.talking(), "he tells who comes near")
	var his: HeadName = main.pilgrim.view.tag
	var farmer: VillagerView = main.folk.views[0]
	var stood: Vector2 = farmer.position
	for by: float in [200.0, 5.0]:
		farmer.position = main.player.sim_position + Vector2(by, 0)
		his.show_name(NamesKo.PILGRIM, true)
		farmer.tag.show_name("...", true)
		main._name_one()
		check(his.visible == (by > 100.0) and farmer.tag.visible != his.visible, "one name, his among them (%d)" % by)
	farmer.position = stood
	_check_lines(main)
	var before: int = d.drops.size()
	var stretches: Dictionary[int, bool] = {}
	for p: PilgrimRoad.Post in PilgrimRoad.lit(PilgrimRoad.posts(d), main.pilgrim.road):
		stretches[p.stretch] = true
	main.world.visible = false
	main.step_road()
	check(main.pilgrim.view == null, "down in a dungeon: no picture")
	main._note_thanks()
	main.step_day()
	main._note_thanks()
	check(main.hud._note_texts[0].begins_with("순례자가 제단 곁에"), "told of, wherever he is: %s" % [main.hud._note_texts])
	main.hud._note_texts.clear()
	main._note_thanks()
	check(main.hud._note_texts.is_empty(), "once")
	check_eq(d.drops.size(), before + 1, "a crystal lies there at dawn all the same")
	main.world.visible = true
	var last: WorldData.Drop = d.drops[d.drops.keys().max()]
	check(Element.CRYSTALS.has(last.item) and last.count == stretches.size(), "a crystal for each of the %d stretches lit" % stretches.size())
	_check_silver_note(main)
	var o: CliOptions = CliOptions.current()
	var kept: Array = [o.screenshot, o.test_road]
	o.screenshot = "a.png"
	check(main.sky_day() == -1 and main._road_day() == -1, "a screenshot: no day")
	o.test_road = 0
	check_eq(main._road_day(), main.world_progress().day, "but with --test-road the road has one")
	o.screenshot = kept[0]
	o.test_road = kept[1]
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
