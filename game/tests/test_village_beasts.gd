extends "res://tests/base_test.gd"
## The captured creatures that live in the altar's light (world/village_beasts.gd): who, where, when, and that nothing in the world meets them.


func run() -> Array[String]:
	_check_living()
	for world_seed: int in [1, 2, 3]:
		for tier: int in [0, 2]:
			_check_day(world_seed, tier)
	_check_seats()
	_check_habits()
	_check_built()
	_check_stroked()
	_check_greets()
	_check_carried()
	_check_pinned()
	await _check_shown()
	await _check_told()
	return failures


func _world(world_seed: int, tier: int = 0) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, Village.Kind.OAK)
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
	for i: int in VillageBeasts.STROKE_TICKS:
		all.step(owl.view.get_parent() as Node2D, d, 1, 175 + i, by)
	check(not owl.view.glow.visible, "and dozes off again")
	p.free()


func _check_greets() -> void:
	var met: int = 0
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = _world(world_seed)
		d.collection.note_capture(&"lamp_fox")
		var zone: SafeZone = SafeZone.for_world(d)
		var night: int = Config.DAY_TICKS + 5 * 60 * 60 / 4
		var parent: Node2D = add_node(Node2D.new()) as Node2D
		var all: VillageBeasts = _all(d, parent, night)
		var fox: VillageBeasts.Beast = all.beasts[0]
		var seat: Vector2 = fox.sim.pos
		var way: Vector2 = (seat - zone.center).normalized()
		var far: Vector2 = zone.center + way * (zone.radius + 20.0 * Config.TILE)
		var t: int = night + 25
		for i: int in VillageBeasts.AWAY_TICKS + 10:
			all.step(parent, d, 1, t, far)
			t += 1
		check_eq(fox.sim.pos, seat, "he is far off: it stays (seed %d)" % world_seed)
		var near: Vector2 = zone.center + way * (zone.radius + 3.0 * Config.TILE)
		var least: float = INF
		var jumps: int = 0
		for i: int in 400:
			var was: Vector2 = fox.sim.pos
			all.step(parent, d, 1, t, near)
			t += 1
			least = minf(least, fox.sim.pos.distance_to(near))
			jumps += 1 if fox.sim.pos.distance_to(was) > 3.0 or not zone.is_in_safe_zone(fox.sim.pos) else 0
		if least >= seat.distance_to(near) - 4.0:
			continue  # no straight way out there in this village
		met += 1
		var inside: Vector2 = fox.sim.pos + Vector2(8, 0)
		for i: int in 900:
			all.step(parent, d, 1, t, inside)
			t += 1
		check(jumps == 0 and fox.sim.pos == seat and not fox.meets.is_finite(), "it ran out to him in the light and went home (seed %d, %d jumps)" % [world_seed, jumps])
	check(met >= 2, "met at the light's edge in %d of 4 villages" % met)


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
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
