extends "res://tests/base_test.gd"
## The captured creatures that live in the altar's light (world/village_beasts.gd): who, where, when, and that nothing in the world meets them.

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")


func run() -> Array[String]:
	_check_living()
	for world_seed: int in [1, 2, 3]:
		for tier: int in [0, 2]:
			_check_day(world_seed, tier)
	_check_seats()
	_check_seen()
	_check_habits()
	_check_built()
	_check_stroked()
	_check_f_order()
	_check_follows()
	_check_greets()
	_check_greets_not()
	_check_walks_in()
	_check_no_way()
	_check_meets()
	_check_carried()
	_check_pinned()
	await _check_shown()
	await _check_told()
	await _check_flag()
	return failures


func _world(world_seed: int, tier: int = 0, village: int = Village.Kind.OAK) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	d.collection = Collection.new()
	return d


func _check_living() -> void:
	var c: Collection = Collection.new()
	check(VillageBeasts.living(null).is_empty() and VillageBeasts.living(c).is_empty(), "nobody before a capture")
	c.note_kill(&"lamp_fox")
	check(VillageBeasts.living(c).is_empty(), "a kill brings nobody")
	c.note_capture(&"ash_owl")
	c.note_capture(&"lamp_fox")
	check_eq(VillageBeasts.living(c), [&"lamp_fox", &"ash_owl"] as Array[StringName], "the captured ones")
	for k: StringName in VillageBeasts.KINDS:
		check(not Collection.row_of(VillageBeasts.ENTRIES[k]).is_empty() and not NamesKo.beast(k).is_empty(), "%s has its entry and its name" % k)


## A whole day of each: always in the light on open ground, no jumps.
func _check_day(world_seed: int, tier: int) -> void:
	var d: WorldData = _world(world_seed, tier)
	var zone: SafeZone = SafeZone.for_world(d)
	for k: StringName in VillageBeasts.KINDS:
		var b: VillageBeasts.Beast = VillageBeasts.Beast.new()
		b.kind = k
		var was: Vector2 = Vector2.INF
		var strolls: int = 0
		var bad: int = 0
		var places: Array[Vector2i] = VillageBeasts.seats(d, zone)
		for t: int in range(0, DayClock.cycle(), 10):
			if VillageBeasts._is_stale(b, d, zone, 3, t):
				VillageBeasts._plan(b, d, zone, 3, t, places)
			if b.seat.x < 0:
				bad += 1
				break
			var p: VillageBeasts.Pose = VillageBeasts.pose(k, b.seat, b.stroll, t)
			if not zone.is_in_safe_zone(p.pos) or not VillageBeasts._open(d, Vector2i((p.pos / Config.TILE).floor())):
				bad += 1
			if was.is_finite() and was.distance_to(p.pos) > VillageBeasts._speed(k) * 10.0 + 1.0:
				bad += 1
			if p.walking and t % VillageBeasts.ROUND_TICKS < 10 or p.walking and p.asleep:
				bad += 1
			strolls += 1 if p.walking else 0
			was = p.pos
		check(bad == 0 and strolls > 20, "seed %d tier %d: the %s's day (%d wrong, %d walking)" % [world_seed, tier, k, bad, strolls])


func _check_habits() -> void:
	var d: WorldData = _world(1)
	var zone: SafeZone = SafeZone.for_world(d)
	var noon: int = Config.DAY_TICKS / 2
	var midnight: int = Config.DAY_TICKS + Config.NIGHT_TICKS / 2
	var fox: Vector2i = VillageBeasts.seats(d, zone)[0]
	check(VillageBeasts.pose(&"lamp_fox", fox, null, midnight).shine > VillageBeasts.pose(&"lamp_fox", fox, null, noon).shine, "the fox's lamp is up at night")
	check(Villagers.feet(fox).distance_to(zone.center) < 6.5 * Config.TILE and not Prayer.in_circle(d, Villagers.feet(fox)), "by the altar, out of the prayer's circle")
	check(VillageBeasts.pose(&"ash_owl", fox, null, noon).asleep and not VillageBeasts.pose(&"ash_owl", fox, null, midnight).asleep, "the owl sleeps by day only")
	check(not VillageBeasts.roams(&"silver_stag", 0) and VillageBeasts.roams(&"silver_stag", 4) and VillageBeasts.roams(&"lamp_fox", 0), "the stag stands in the morning")
	var feet: Vector2 = Villagers.feet(fox)
	check_eq(VillageBeasts.pose(&"silver_stag", fox, null, noon, feet + Vector2(20, 0)).facing, RigData.Dir.EAST, "it looks at who comes near")
	check_eq(VillageBeasts.pose(&"ash_owl", fox, null, noon, feet + Vector2(20, 0)).facing, RigData.Dir.SOUTH, "asleep it does not")


func _check_built() -> void:
	var d: WorldData = _world(1)
	var zone: SafeZone = SafeZone.for_world(d)
	var b: VillageBeasts.Beast = VillageBeasts.Beast.new()
	b.kind = &"silver_stag"
	VillageBeasts._plan(b, d, zone, 1, 0, VillageBeasts.seats(d, zone))
	var seat: Vector2i = b.seat
	d.set_value(WorldData.Layer.WALL, seat, Walls.KIND_STONE)
	check(VillageBeasts._is_stale(b, d, zone, 1, 30), "built on: seen")
	VillageBeasts._plan(b, d, zone, 1, 30, VillageBeasts.seats(d, zone))
	check(b.seat != seat and b.seat.x >= 0, "built on: it has another place")


func _check_shown() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"lamp_fox")
	var parent: Node2D = add_node(Node2D.new()) as Node2D
	var all: VillageBeasts = VillageBeasts.new()
	check_eq(all.step(parent, d, 1, 100), [&"lamp_fox"] as Array[StringName], "it has come")
	check(all.beasts[0].view.visible and all.beasts[0].shown < 0.2, "fading in")
	for i: int in 30:
		all.step(parent, d, 1, 101 + i)
	check(all.beasts[0].shown == 1.0 and not all.beasts[0].view.bar.visible and not all.beasts[0].view.halo.visible, "whole, with no bar and no ring")
	var near: Vector2 = all.beasts[0].view.position + Vector2(0, 12)
	d.collection.note_capture(&"ash_owl")
	check_eq(all.step(parent, d, 1, 140, near), [&"ash_owl"] as Array[StringName], "then the next")
	check(all.beasts[0].tag.visible and all.beasts[0].tag.text == NamesKo.beast(&"lamp_fox"), "its name for who stands by it")
	for i: int in 30:
		all.step(parent, d, 1, 141 + i)
	var owl: CreatureView = all.beasts[1].view
	check(not owl.glow.visible and owl.body.region_rect == Rect2(CreatureView.region(&"ash_owl", owl.row, VillageBeasts.ASLEEP_FRAME)), "the owl's eyes are shut")
	d.altar_rect = Rect2i()
	for i: int in 30:
		all.step(parent, d, 1, 171 + i)
	check(not all.beasts[0].view.visible and not owl.visible, "the altar carried off: gone with its light")
	all.clear()
	await await_frames(1)
	check_eq(parent.get_child_count(), 0, "cleared")


## All of `d`'s, whole on their places at `ticks`.
func _all(d: WorldData, parent: Node2D, ticks: int) -> VillageBeasts:
	var all: VillageBeasts = VillageBeasts.new()
	for i: int in 25:
		all.step(parent, d, 1, ticks + i)
	return all


func _check_stroked() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"ash_owl")
	var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, 100)
	var owl: VillageBeasts.Beast = all.beasts[0]
	var by: Vector2 = owl.sim.pos + Vector2(16, 0)
	check(all.near(by, Vector2.LEFT) == owl and all.near(by, Vector2.RIGHT) == null and all.near(by + Vector2(40, 0)) == null, "beside him, on the side he looks to")
	var p: Player = Player.new()
	p.setup(d, "archer", by)
	p.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(-1, 0))
	var c: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	check_eq(FKey.press(p, c, null, all), FKey.Does.BEAST, "F strokes it")
	check_ne(FKey.press(p, c), FKey.Does.BEAST, "none on this machine: nothing there")
	all.stroke(owl)
	for i: int in VillageBeasts.STROKE_TICKS / 2:
		all.step(owl.view.get_parent() as Node2D, d, 1, 125 + i, by)
	check(owl.view.glow.visible and owl.sim.facing == RigData.Dir.EAST, "it wakes and turns to him")
	check(owl.flare.enabled and owl.flare.energy > VillageBeasts.FLARE * 0.9, "and lights up the ground about it")
	for i: int in VillageBeasts.STROKE_TICKS:
		all.step(owl.view.get_parent() as Node2D, d, 1, 175 + i, by)
	check(not owl.view.glow.visible and not owl.flare.enabled, "and dozes off again")
	p.free()


## Stroked, each goes after him as he walks off: no jump, in the light, on open ground, near him, no nearer than MET_PX; then home. By day and by night.
func _check_follows() -> void:
	for k: StringName in VillageBeasts.KINDS:
		for from: int in [100, _night(), -100]:
			var village: int = Village.Kind.OAK if from > 0 else Village.Kind.RIVER
			from = absi(from)
			var here: String = "%s at %d, village %d" % [k, from, village]
			var d: WorldData = _world(1, 0, village)
			d.collection.note_capture(k)
			var zone: SafeZone = SafeZone.for_world(d)
			var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, from)
			var b: VillageBeasts.Beast = all.beasts[0]
			var seat: Vector2 = b.sim.pos
			var ways: Dictionary[Vector2i, Vector2i] = VillageBeasts.reach(d, zone, seat)
			# the way he walks: to a tile some way off, by the ways one can go
			var far: Vector2i = Aim.feet_cell(seat)
			for c: Vector2i in ways:
				var off: float = Villagers.feet(c).distance_to(seat)
				if off < 8.0 * Config.TILE and off > Villagers.feet(far).distance_to(seat):
					far = c
			var way: PackedVector2Array = VillageBeasts._straight(d, ways, far, seat)
			var feet: Vector2 = seat.move_toward(way[1], 12.0)
			all.stroke(b)
			var bad: int = 0
			var close: float = INF
			var slow: float = 0.0
			var stop: int = 1
			for i: int in VillageBeasts.FOLLOW_TICKS - 1:
				var was: Vector2 = b.sim.pos
				all.step(b.view.get_parent() as Node2D, d, 1, from + 25, feet)
				if i > 20 and stop < way.size():
					feet = feet.move_toward(way[stop], Config.WALK_SPEED / Config.NET_TICK_RATE)
					stop += 1 if feet == way[stop] else 0
				if b.sim.pos.distance_to(was) > VillageBeasts.RUN_SPEED / Config.NET_TICK_RATE + 0.01 or not zone.is_in_safe_zone(b.sim.pos) or b.shown < 1.0 \
						or not VillageBeasts._open(d, Vector2i((b.sim.pos / Config.TILE).floor())):
					bad += 1
				if b.led:
					close = minf(close, b.sim.pos.distance_to(feet))
					slow = maxf(slow, b.sim.pos.distance_to(feet))
			check(bad == 0 and b.led, "%s: it goes after him, no jump, in the light, on open ground (%d)" % [here, bad])
			check(b.sim.pos.distance_to(feet) <= VillageBeasts.MET_PX + 2.0 and close > VillageBeasts.STROKE_PX and slow < 4.0 * Config.TILE,
				"%s: up to him, never in F's reach, never far behind (%.0f, %.0f..%.0f px)" % [here, b.sim.pos.distance_to(feet), close, slow])
			check(b.view.glow.visible and b.sim.facing == RigData.facing_toward(b.sim.pos, feet), "%s: awake and turned to him" % here)
			var least: float = 1.0
			for i: int in 900:
				all.step(b.view.get_parent() as Node2D, d, 1, from + 25, feet)
				least = minf(least, b.shown)
			check(least == 1.0 and b.sim.pos == seat and b.follows == 0 and b.run.is_empty(), "%s: then it walks home (%s, %s)" % [here, b.sim.pos, seat])
	# he stays beside it: it minds him and that is all; he walks out of the light: it does not
	var d: WorldData = _world(1)
	d.collection.note_capture(&"silver_stag")
	var zone: SafeZone = SafeZone.for_world(d)
	var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, 100)
	var stag: VillageBeasts.Beast = all.beasts[0]
	var parent: Node2D = stag.view.get_parent() as Node2D
	var home: Vector2 = stag.sim.pos
	all.stroke(stag)
	for i: int in VillageBeasts.STROKE_TICKS + 2:
		all.step(parent, d, 1, 125, home + Vector2(14, 0))
	check(stag.follows == 0 and stag.sim.pos == home, "he stays beside it: nothing comes of it")
	all.stroke(stag)
	var out: Vector2 = Vector2.ZERO  # an open way out of the light
	var inward: Vector2 = Vector2.ZERO  # and one that stays in it
	for i: int in 64:
		var way: Vector2 = Vector2.from_angle(i * TAU / 64.0)
		if VillageBeasts._is_leg(d, home, home + way * 6.0 * Config.TILE) and not zone.is_in_safe_zone(home + way * 4.0 * Config.TILE):
			out = way
		if VillageBeasts._is_leg(d, home, home + way * 5.0 * Config.TILE) and zone.is_in_safe_zone(home + way * 5.0 * Config.TILE):
			inward = way
	if not check(out != Vector2.ZERO and inward != Vector2.ZERO, "open ways from the stag's seat"):
		return
	var feet: Vector2 = home
	for i: int in 80:
		feet += out * Config.WALK_SPEED / Config.NET_TICK_RATE
		all.step(parent, d, 1, 125, feet)
		if not zone.is_in_safe_zone(stag.sim.pos):
			check(false, "out of the light after him, tick %d" % i)
			break
	check(not zone.is_in_safe_zone(feet), "he is out there")
	# stroked again on the way: all of its time anew; a fight: home at once
	all = _all(d, parent, 100)
	stag = all.beasts[0]
	all.stroke(stag)
	feet = home + inward * 5.0 * Config.TILE
	for i: int in 300:
		all.step(parent, d, 1, 125, feet)
	var by: Vector2 = stag.sim.pos + (feet - stag.sim.pos).limit_length(VillageBeasts.STROKE_PX - 4.0)
	check(stag.led and all.near(by) == stag, "one step nearer and he strokes it again")
	all.stroke(stag)
	all.step(parent, d, 1, 125, by)
	check(stag.led and stag.follows == VillageBeasts.FOLLOW_TICKS - 1, "and it goes on after him")
	all.let_go()
	all.step(parent, d, 1, 125, by)
	check(stag.follows == 0 and stag.homeward and not stag.run.is_empty(), "a fight: home")
	stag.run.clear()
	stag.follows = 0
	# he is gone; a wall put up right before it; the altar lifted
	stag.follows = VillageBeasts.FOLLOW_TICKS
	stag.led = true
	all.step(parent, d, 1, 125)
	check(stag.follows == 0, "he is gone from the map: over")
	stag.run.clear()
	all = _all(d, parent, 100)
	stag = all.beasts[0]
	all.stroke(stag)
	feet = home + inward * 5.0 * Config.TILE
	for i: int in 12:
		all.step(parent, d, 1, 125, feet)
	var ahead: Vector2i = Aim.feet_cell(stag.sim.pos.move_toward(feet, 2.5 * Config.TILE))
	d.set_value(WorldData.Layer.WALL, ahead, Walls.pack(Walls.KIND_STONE, 0))
	var into: int = 0
	for i: int in 200:
		all.step(parent, d, 1, 125, feet)
		into += 1 if Aim.feet_cell(stag.sim.pos) == ahead else 0
	check(into == 0 and stag.follows == 0, "a wall in its way: not into it (%d), home" % into)
	d.set_value(WorldData.Layer.WALL, ahead, 0)
	stag.run.clear()
	all.stroke(stag)
	d.altar_rect = Rect2i()
	all.step(parent, d, 1, 125, feet)
	check(stag.follows == 0, "the altar carried off: over")


## F's order: what lies there, a door and the ash go before the beast beside him.
func _check_f_order() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"ash_owl")
	var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, 100)
	var p: Player = Player.new()
	p.setup(d, "paladin", all.beasts[0].sim.pos + Vector2(16, 0))
	p.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(-1, 0))
	var c: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	check_eq(FKey.press(p, c, null, all), FKey.Does.BEAST, "nothing else there: the beast")
	d.set_value(WorldData.Layer.VEGETATION, c, WorldItems.value_of(&"mushroom_a"))
	check_eq(FKey.press(p, c, null, all), FKey.Does.PICK_UP, "a mushroom there: that")
	d.set_value(WorldData.Layer.VEGETATION, c, 0)
	d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_DOOR, 0))
	check_eq(FKey.press(p, c, null, all), FKey.Does.DOOR, "a door there: that")
	d.set_value(WorldData.Layer.WALL, c, 0)
	p.purify_on = true
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	d.set_value(WorldData.Layer.CORRUPTION, feet + Vector2i(0, 1), 1)
	check_eq(FKey.press(p, c, null, all), FKey.Does.CHANNEL, "ash beside a paladin: that first")
	p.free()


func _night() -> int:
	return Config.DAY_TICKS + 5 * 60 * 60 / 4


## `d`'s fox after its player was `away` ticks on another map and stands at `at` for `ticks`, from `from` on: how near it came to him (px).
func _came(d: WorldData, all: VillageBeasts, away: int, at: Vector2, from: int, ticks: int) -> float:
	var parent: Node2D = all.beasts[0].view.get_parent() as Node2D
	for i: int in away:
		all.mind_away(d, Vector2.INF)
	var least: float = INF
	for i: int in ticks:
		all.mind_away(d, at)
		all.step(parent, d, 1, from + i, at)
		least = minf(least, all.beasts[0].sim.pos.distance_to(at))
	return least


func _check_greets() -> void:
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER] as Array[int]:
		var met: int = 0
		var of: int = 0
		for world_seed: int in [1, 2, 3]:
			var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
			d.progress = WorldProgress.new()
			d.collection = Collection.new()
			d.collection.note_capture(&"lamp_fox")
			var zone: SafeZone = SafeZone.for_world(d)
			for way: Rect2i in d.footprints(WorldData.PLACEABLE_ENTRANCE) + d.footprints(WorldData.PLACEABLE_ENTRANCE2):
				of += 1
				var side: Vector2 = ((Vector2(way.position) + Vector2(way.size) / 2.0) * Config.TILE - zone.center).normalized()
				var near: Vector2 = zone.center + side * (zone.radius + 3.0 * Config.TILE)
				var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, _night())
				var fox: VillageBeasts.Beast = all.beasts[0]
				var seat: Vector2 = fox.sim.pos
				var here: String = "village %d seed %d, from %s" % [kind, world_seed, way.position]
				var t: int = _night() + 25
				for i: int in VillageBeasts.AWAY_TICKS:
					all.mind_away(d, Vector2.INF)
				var jumps: int = 0
				var through: int = 0
				var ran: bool = false
				for i: int in 420:
					var was: Vector2 = fox.sim.pos
					all.mind_away(d, near)
					all.step(fox.view.get_parent() as Node2D, d, 1, t, near)
					t += 1
					ran = ran or not fox.run.is_empty()
					jumps += 1 if fox.sim.pos.distance_to(was) > 3.0 or not zone.is_in_safe_zone(fox.sim.pos) else 0
					through += 1 if Prayer.in_circle(d, fox.sim.pos) else 0
				check(jumps == 0 and through == 0, "in one run, in the light, round the prayer's circle: %s (%d, %d)" % [here, jumps, through])
				if not ran:
					continue
				met += 1
				var at: Vector2 = fox.sim.pos + Vector2(8, 0)
				for i: int in 900:
					all.mind_away(d, at)
					all.step(fox.view.get_parent() as Node2D, d, 1, t, at)
					t += 1
				check(fox.sim.pos == seat and fox.run.is_empty(), "and went home with him, %s" % here)
		check(met >= of * 2 / 3, "village %d: it met him on %d of %d ways home" % [kind, met, of])


## When it does not run: by day, after a short while, again and again; and an altar taken up ends it.
func _check_greets_not() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"lamp_fox")
	var zone: SafeZone = SafeZone.for_world(d)
	var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, _night())
	var fox: VillageBeasts.Beast = all.beasts[0]
	var seat: Vector2 = fox.sim.pos
	var near: Vector2 = zone.center + (seat - zone.center).normalized() * (zone.radius + 3.0 * Config.TILE)
	check(VillageBeasts.way_out(d, zone, seat, near).size() > 1, "a way out to him")
	_came(d, all, VillageBeasts.AWAY_TICKS - 200, near, _night() + 25, 100)
	check(fox.run.is_empty() and fox.sim.pos == seat, "less than 20 seconds away: it stays")
	_came(d, all, 200, near, _night() + 125, 60)
	check(not fox.run.is_empty() and fox.sim.pos != seat, "longer: it runs")
	var home: Rect2i = d.altar_rect
	d.altar_rect = Rect2i()
	_came(d, all, 0, near, _night() + 185, 5)
	check(fox.run.is_empty(), "the altar taken up: it ends")
	d.altar_rect = home
	_came(d, all, 0, near, _night() + 190, 60)
	check(fox.run.is_empty() and fox.sim.pos == seat, "set down again: it is on its seat, not at the edge")
	_came(d, all, VillageBeasts.AWAY_TICKS, near, _night() + 250, 60)
	check(not fox.run.is_empty(), "away again: it runs again")
	var stayed: int = 0
	for i: int in 3 * VillageBeasts.WAIT_TICKS:  # he stands out there in its sight: it waits
		all.mind_away(d, near)
		all.step(fox.view.get_parent() as Node2D, d, 1, _night() + 310 + i / 10, near)
		stayed += 1 if not fox.run.is_empty() and not fox.homeward else 0
	check_eq(stayed, 3 * VillageBeasts.WAIT_TICKS, "he stays outside, in sight: it waits for him")
	var runs: int = 0
	var going: bool = true
	var off: Vector2 = zone.center + (near - zone.center).normalized() * (zone.radius + VillageBeasts.SEEN_PX + 8.0)
	for i: int in 4 * VillageBeasts.WAIT_TICKS:  # he goes off, and comes again
		var at: Vector2 = off if i < 2 * VillageBeasts.WAIT_TICKS else near
		all.mind_away(d, at)
		all.step(fox.view.get_parent() as Node2D, d, 1, _night() + 600 + i / 10, at)
		runs += 1 if not going and not fox.run.is_empty() else 0
		going = not fox.run.is_empty()
	check(runs == 0 and not going, "he goes off: it gives up, and comes no second time by itself (%d)" % runs)
	all.mind_away(d, zone.center)
	_came(d, all, 0, near, _night() + 1000, VillageBeasts.AWAY_TICKS + 60)
	check(not fox.run.is_empty(), "he was in the light and out for long again: it runs")
	all.rest()
	check(fox.run.is_empty(), "the map hidden: the way is over")
	all = _all(d, add_node(Node2D.new()) as Node2D, Config.DAY_TICKS / 2)
	var out: int = 0
	_came(d, all, VillageBeasts.AWAY_TICKS, near, Config.DAY_TICKS / 2 + 25, 1)
	for i: int in VillageBeasts.ROUND_TICKS:
		_came(d, all, 0, near, Config.DAY_TICKS / 2 + 26 + i, 1)
		out += 0 if all.beasts[0].run.is_empty() else 1
	check_eq(out, 0, "by day it never sets out")
	all = _all(d, add_node(Node2D.new()) as Node2D, _night())
	_came(d, all, VillageBeasts.AWAY_TICKS, near, _night() + 25, 60)
	check(not all.beasts[0].run.is_empty(), "on its way")
	d.progress.altar_tier = 1
	_came(d, all, 0, near, _night() + 85, 1)
	check(all.beasts[0].run.is_empty(), "the light grown: its edge is elsewhere, it ends")


## Who walks from a dungeon's way in straight to the altar, without waiting, has the fox with him on the way: mostly it is by the edge as he
## comes into the light, it goes up to him there and home with him, and it waits on nobody's seat.
func _check_walks_in() -> void:
	var walks: int = 0
	var met: int = 0
	var early: int = 0
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER] as Array[int]:
		for world_seed: int in [1, 2, 3]:
			var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
			d.progress = WorldProgress.new()
			d.collection = Collection.new()
			for k: StringName in VillageBeasts.KINDS:
				d.collection.note_capture(k)
			var zone: SafeZone = SafeZone.for_world(d)
			for way: Rect2i in d.footprints(WorldData.PLACEABLE_ENTRANCE) + d.footprints(WorldData.PLACEABLE_ENTRANCE2):
				var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, _night())
				var fox: VillageBeasts.Beast = all.beasts[0]
				var seat: Vector2 = fox.sim.pos
				for i: int in VillageBeasts.AWAY_TICKS:
					all.mind_away(d, Vector2.INF)
				var at: Vector2 = DungeonGen.arrival_below(way)
				var here: String = "village %d seed %d, from %s" % [kind, world_seed, way.position]
				var least: float = INF
				var ran: bool = false
				var jumps: int = 0
				var at_edge: float = INF
				for i: int in 60 * 60:
					var was: Vector2 = fox.sim.pos
					var by: Vector2 = at.move_toward(zone.center, Config.WALK_SPEED / Config.NET_TICK_RATE)
					at = by if zone.center.distance_to(by) > Config.PRAYER_CIRCLE_RADIUS_PX + 8.0 else at
					all.mind_away(d, at)
					all.step(fox.view.get_parent() as Node2D, d, 1, _night() + 25 + mini(i, 600), at)
					ran = ran or not fox.run.is_empty()
					jumps += 1 if fox.sim.pos.distance_to(was) > 3.0 or not zone.is_in_safe_zone(fox.sim.pos) else 0
					if ran and not fox.homeward and fox.sim.pos == was and not zone.is_in_safe_zone(at):
						for o: VillageBeasts.Beast in all.beasts.slice(1):
							check(fox.sim.pos.distance_to(Villagers.feet(o.seat)) > Config.TILE, "it waits on nobody's seat, %s" % here)
					if at_edge == INF and zone.is_in_safe_zone(at):
						at_edge = fox.sim.pos.distance_to(at)
					least = minf(least, fox.sim.pos.distance_to(at)) if zone.is_in_safe_zone(at) and not fox.run.is_empty() else least
					if ran and fox.run.is_empty():
						break
				if not ran:
					continue
				walks += 1
				met += 1 if least <= VillageBeasts.MET_PX + VillageBeasts.NEAR_ENOUGH and fox.met else 0
				early += 1 if at_edge <= 6.0 * Config.TILE else 0
				check(jumps == 0 and fox.sim.pos == seat, "in one run and home again, %s: %d, %s" % [here, jumps, fox.sim.pos])
	check(walks >= 8 and met >= walks - 1 and early >= walks - 1, "it is with him on %d of %d walks home (near as he comes into the light: %d)" % [met, walks, early])


## It has come up to him: it stands with him long enough to be stroked, and as long as he strokes it, then goes home. A wall set up in its way: it
## takes another. Dawn sends one that waits home.
func _check_meets() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"lamp_fox")
	var zone: SafeZone = SafeZone.for_world(d)
	var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, _night())
	var fox: VillageBeasts.Beast = all.beasts[0]
	var seat: Vector2 = fox.sim.pos
	var near: Vector2 = zone.center + (seat - zone.center).normalized() * (zone.radius + 3.0 * Config.TILE)
	_came(d, all, VillageBeasts.AWAY_TICKS, near, _night() + 25, 300)
	check(not fox.run.is_empty() and fox.sim.pos == fox.run[-1], "it waits at the edge")
	var at: Vector2 = zone.center + (near - zone.center).limit_length(zone.radius - 4.0)
	var t: int = _night() + 325
	while fox.stands == 0 and t < _night() + 1200:
		_came(d, all, 0, at, t, 1)
		t += 1
	check(fox.met and fox.sim.pos.distance_to(at) <= VillageBeasts.MET_PX + VillageBeasts.NEAR_ENOUGH, "it has come up to him")
	var by: Vector2 = fox.sim.pos + (at - fox.sim.pos).limit_length(16.0)
	_came(d, all, 0, by, t, 5)
	check(all.near(by) == fox, "one step nearer and he can stroke it")
	all.stroke(fox)
	_came(d, all, 0, by, t + 5, VillageBeasts.STROKE_TICKS)
	check(fox.stands > 0 and all.near(by) == fox, "it stays for that")
	if not check(fox.run.size() >= 2, "it knows the way it came by"):
		return
	var on_way: Vector2i = Aim.feet_cell(fox.run[-1].lerp(fox.run[-2], 0.3))
	if on_way != Aim.feet_cell(fox.sim.pos):
		d.set_value(WorldData.Layer.WALL, on_way, Walls.pack(Walls.KIND_STONE, 0))
	all.stroke(fox)
	_came(d, all, 0, by, t + 105, VillageBeasts.LOOK_TICKS + 1)
	check(fox.stands > 0 and on_way != Aim.feet_cell(fox.sim.pos), "a wall on the way it came by: nothing to it while it stands")
	d.set_value(WorldData.Layer.WALL, on_way, 0)
	fox.stroked = 0
	var stood: int = 0
	while fox.stands > 0 and stood < 1000:
		_came(d, all, 0, by, t + 140 + stood, 1)
		stood += 1
	check(stood > 30 and stood <= VillageBeasts.STANDS_TICKS, "and a moment more: %d" % stood)
	_came(d, all, 0, by, t + 300, 900)
	check(fox.sim.pos == seat and fox.run.is_empty(), "then home")
	# a wall
	all = _all(d, add_node(Node2D.new()) as Node2D, _night())
	fox = all.beasts[0]
	_came(d, all, VillageBeasts.AWAY_TICKS, near, _night() + 25, 20)
	check(not fox.run.is_empty() and fox.next < fox.run.size(), "on its way")
	var c: Vector2i = Aim.feet_cell(fox.run[-1].lerp(fox.run[-2], 0.3))
	d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))
	var first: PackedVector2Array = fox.run.duplicate()
	var starts: int = 0
	var in_wall: int = 0
	var going: bool = true
	for i: int in VillageBeasts.LOOK_TICKS * 6 + VillageBeasts.SEARCH_TICKS:
		_came(d, all, 0, near, _night() + 45 + i, 1)
		starts += 1 if not going and not fox.run.is_empty() else 0
		going = not fox.run.is_empty()
		in_wall += 1 if Aim.feet_cell(fox.sim.pos) == c else 0
	check(starts == 1 and in_wall < VillageBeasts.LOOK_TICKS, "a wall set up right after it left: it sets out once more, not into it again (%d, %d)" % [starts, in_wall])
	check(not fox.run.is_empty() and fox.run != first, "a wall in its way: it takes another")
	d.set_value(WorldData.Layer.WALL, c, 0)
	_came(d, all, 0, near, 100, VillageBeasts.WAIT_TICKS + 900)
	check(fox.run.is_empty(), "by day it waits no longer")


## He stands where no way leads to: the ways are searched once, and again when something is built or gone.
func _check_no_way() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"lamp_fox")
	var zone: SafeZone = SafeZone.for_world(d)
	var all: VillageBeasts = _all(d, add_node(Node2D.new()) as Node2D, _night())
	var fox: VillageBeasts.Beast = all.beasts[0]
	var c: Vector2i = fox.seat
	var ring: Array[Vector2i] = []
	for y: int in range(-2, 2):  # a wall's face lies on the tile below it
		for x: int in range(-1, 2):
			if (absi(x) == 1 or y == -2 or y == 1) and d.get_value(WorldData.Layer.WALL, c + Vector2i(x, y)) == 0:
				ring.append(c + Vector2i(x, y))
	for w: Vector2i in ring:
		d.set_value(WorldData.Layer.WALL, w, Walls.pack(Walls.KIND_STONE, 0))
	var near: Vector2 = zone.center + (Villagers.feet(c) - zone.center).normalized() * (zone.radius + 3.0 * Config.TILE)
	_came(d, all, VillageBeasts.AWAY_TICKS, near, _night() + 25, 450)
	var far_off: Vector2i = Vector2i(3, 3)
	d.set_value(WorldData.Layer.FLOOR, far_off, Terrain.ASH if d.terrain_at(far_off) != Terrain.ASH else Terrain.GRASS)
	d.set_value(WorldData.Layer.VEGETATION, far_off, 1 - mini(d.get_value(WorldData.Layer.VEGETATION, far_off), 1))
	_came(d, all, 0, near, _night() + 475, 450)
	check(fox.run.is_empty() and all.searches == 1 and fox.seat == c, "shut in, he stands there a quarter of a minute: searched %d times" % all.searches)
	for w: Vector2i in ring:
		d.set_value(WorldData.Layer.WALL, w, 0)
	_came(d, all, 0, near, _night() + 925, VillageBeasts.SEARCH_TICKS + 20)
	check(not fox.run.is_empty() and all.searches == 2, "opened: it comes (%d)" % all.searches)


## In every village, at every tier: the three seats apart, each about as far from the altar as it should, on no tile a player appears on.
func _check_seats() -> void:
	for kind: int in Village.Kind.values():
		for world_seed: int in [1, 2, 3]:
			var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
			d.progress = WorldProgress.new()
			for tier: int in Config.ALTAR_TIER_RADIUS_TILES.size():
				d.progress.altar_tier = tier
				var zone: SafeZone = SafeZone.for_world(d)
				var at: Array[Vector2i] = VillageBeasts.seats(d, zone)
				var here: String = "village %d seed %d tier %d: %s" % [kind, world_seed, tier, at]
				for i: int in 3:
					check(at[i].x >= 0 and VillageBeasts.is_free(d, zone, at[i]), "a free seat, " + here)
					check(not Prayer.in_circle(d, Villagers.feet(at[i])), "out of the prayer's circle, " + here)
					var off: float = absf(Villagers.feet(at[i]).distance_to(zone.center) - VillageBeasts.far_of(VillageBeasts.KINDS[i], zone)) / Config.TILE
					check(off <= 2.0, "the %s's %.1f tiles off its ring, %s" % [VillageBeasts.KINDS[i], off, here])
					for j: int in i:
						check(maxi(absi(at[i].x - at[j].x), absi(at[i].y - at[j].y)) >= VillageBeasts.SEATS_APART, "apart, " + here)
				check(not WorldItems.reserved_feet(d).any(func(f: Vector2) -> bool: return at.has(Aim.feet_cell(f))), "off the players' places, " + here)


## The river village: where a house or a crown hides them in the picture none sits or stops (Village.Layout.hidden), its houses raised; and that list is of the
## layout as it is now.
func _check_seen() -> void:
	var l: Village.Layout = Village.layout(Village.Kind.RIVER)
	var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(l.art + "hidden.json"))
	check(str(made["layout"]) == FileAccess.get_md5(l.art + "layout.json"),
		"the river village's layout.json has changed: make hidden.json again (tools/village/hidden.gd, its first lines say how)")
	for world_seed: int in [1, 3, 7, 8]:
		var d: WorldData = _world(world_seed, 0, Village.Kind.RIVER)
		for tier: int in Config.ALTAR_TIER_RADIUS_TILES.size():
			d.progress.altar_tier = tier
			NewWorldsTest.put(d, Village.raise_edits(d, tier))
			var zone: SafeZone = SafeZone.for_world(d)
			var at: Array[Vector2i] = VillageBeasts.seats(d, zone)
			for i: int in 3:
				var here: String = "seed %d tier %d: the %s at %s" % [world_seed, tier, VillageBeasts.KINDS[i], at[i]]
				check(at[i].x >= 0 and not Village.hidden(d, at[i]), "seen where it sits, " + here)
				var s: VillageBeasts.Stroll = VillageBeasts.stroll_of(VillageBeasts.KINDS[i], d, zone, at[i], 1, 2)
				check(s != null, "it has where to stroll, " + here)
				if s != null:
					for stop: Vector2 in s.stops:
						check(not Village.hidden(d, Aim.feet_cell(stop)), "seen where it stops, " + here)


## Somebody carries the altar when it first comes (a capture then, or a guest who has just come in).
func _check_carried() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"lamp_fox")
	var home: Rect2i = d.altar_rect
	d.altar_rect = Rect2i()
	var parent: Node2D = add_node(Node2D.new()) as Node2D
	var all: VillageBeasts = VillageBeasts.new()
	for i: int in 3:
		all.step(parent, d, 1, 100 + i, home.position * Config.TILE)
	check(not all.beasts[0].view.visible and all.beasts[0].view.kind.is_empty() and not all.beasts[0].tag.visible, "no light: not shown, no error")
	d.altar_rect = home
	for i: int in 30:
		all.step(parent, d, 1, 103 + i)
	check(all.beasts[0].view.visible and all.beasts[0].shown == 1.0, "the altar set down: there it is")


## --time holds the day's clock: the pictures go on.
func _check_pinned() -> void:
	var d: WorldData = _world(1)
	d.collection.note_capture(&"lamp_fox")
	var parent: Node2D = add_node(Node2D.new()) as Node2D
	var all: VillageBeasts = VillageBeasts.new()
	var glows: Dictionary[float, bool] = {}
	var places: Dictionary[Vector2, bool] = {}
	for i: int in VillageBeasts.ROUND_TICKS:
		all.step(parent, d, 1, Config.DAY_TICKS / 2, Vector2.INF, i)
		if all.beasts[0].shown == 1.0:
			glows[all.beasts[0].view.glow.modulate.a] = true
			places[all.beasts[0].sim.pos] = true
	check(glows.size() >= 3 and places.size() > 10, "the clock pinned at noon: it breathes (%d) and strolls (%d)" % [glows.size(), places.size()])


## Who came is told of, but not those that lived here when the surface is first seen, however late that is.
func _check_told() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.world_collection().note_capture(&"lamp_fox")
	main._beasts_data = null
	main.world.visible = false
	main.step_beasts()
	main.step_beasts()
	main.world.visible = true
	main.hud._note_texts.clear()
	main.step_beasts()
	check(main.beasts.beasts.size() == 1 and not main.hud._note_texts.has(NamesKo.beast_came(&"lamp_fox")), "begun below ground, then up: it lived here already")
	main.world_collection().note_capture(&"ash_owl")
	main.step_beasts()
	check(main.hud._note_texts.has(NamesKo.beast_came(&"ash_owl")) and not main.hud._note_texts.has(NamesKo.beast_came(&"lamp_fox")), "a new one is told of")
	main.world.visible = false
	main.beasts._away = 0
	main.player.data = WorldData.new(Vector2i(20, 20))
	for i: int in 40:
		main.step_beasts()
	check_eq(main.beasts._away, 40, "the surface hidden, he is below: that is away too")
	main.player.data = main.world.data
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## --test-greet: by night, as the picture is taken, the fox waits at the light's edge for him who stands outside; =stroke: he stands by it and it glows.
func _check_flag() -> void:
	for kind: Village.Kind in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER, Village.Kind.FRONT] as Array[Village.Kind]:
		Village.new_kind = kind
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		add_node(main)
		await await_frames(2)
		main.set_physics_process(false)
		main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2
		main.day_clock.pinned = true
		main.put_test_greet(false)
		var zone: SafeZone = SafeZone.for_world(main.world.data)
		check(not zone.is_in_safe_zone(main.player.sim_position), "village %d: he is outside the light" % kind)
		for i: int in 130:
			main.step_beasts()
		var fox: VillageBeasts.Beast = main.beasts.beasts[0]
		check(not fox.run.is_empty() and not fox.homeward and fox.sim.pos.distance_to(zone.center) > zone.radius * 0.5, "village %d: it has come out to him" % kind)
		main.put_test_greet(true)
		CliOptions.current().test_greet = "stroke"
		main.beasts.clear()
		for i: int in 90:
			main.step_beasts()
		CliOptions.current().test_greet = ""
		fox = main.beasts.beasts[0]
		check(main.beasts.near(main.player.sim_position) == fox and fox.flare.energy > VillageBeasts.FLARE * 0.9, "village %d: he is by it and it glows" % kind)
		# F strokes it: it is to go after him; at a tool's work still, not once he is hit or at arms
		var p: Player = main.player
		p.data.set_value(WorldData.Layer.VEGETATION, p.action_cell, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
		for row: Array in [[&"watering_can", &"", 0, true], [&"sickle", &"", 0, true], [&"", &"", 0, true], [&"sword", &"", 0, false], [&"", &"smite", 0, false],
				[&"", &"", 5, false]] as Array[Array]:
			fox.run.clear()
			main.beasts.stroke(fox)
			p.action_item = row[0]
			p.action_skill = row[1]
			p.vitals.hurt_ticks = row[2]
			p.action_anim = -1 if p.action_item.is_empty() and p.action_skill.is_empty() else RigData.Anim.WATERING
			main.step_beasts()
			check_eq(fox.follows > 0, row[3], "village %d: it goes on after him: %s" % [kind, row])
		p.action_anim = -1
		p.action_item = &""
		p.action_skill = &""
		p.vitals.hurt_ticks = 0
		main.queue_free()
		await await_frames(1)
	Village.new_kind = Village.Kind.NONE
