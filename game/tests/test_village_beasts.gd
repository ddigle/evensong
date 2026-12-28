extends "res://tests/base_test.gd"
## The captured creatures that live in the altar's light (world/village_beasts.gd): who, where, when, and that nothing in the world meets them.


func run() -> Array[String]:
	_check_living()
	for world_seed: int in [1, 2, 3]:
		for tier: int in [0, 2]:
			_check_day(world_seed, tier)
	_check_habits()
	_check_built()
	await _check_shown()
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
		for t: int in range(0, DayClock.cycle(), 10):
			VillageBeasts._plan(b, d, zone, 3, t)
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
	var fox: Vector2i = VillageBeasts.seat_of(&"lamp_fox", d, zone)
	check(VillageBeasts.pose(&"lamp_fox", fox, null, midnight).shine > VillageBeasts.pose(&"lamp_fox", fox, null, noon).shine, "the fox's lamp is up at night")
	check(Villagers.feet(fox).distance_to(zone.center) < 5.0 * Config.TILE, "by the altar")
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
	VillageBeasts._plan(b, d, zone, 1, 0)
	var seat: Vector2i = b.seat
	d.set_value(WorldData.Layer.WALL, seat, Walls.KIND_STONE)
	VillageBeasts._plan(b, d, zone, 1, 30)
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
