extends "res://tests/base_test.gd"
## The lamp fox leads who strokes it in the morning to the light's edge, on the side of what the day has out there (world/fox_way.gd,
## VillageBeasts._lead): what it picks, how it walks before him, where it looks, and when it does not.

const DAY: int = 1
const FROM: int = 100

var _t: int = 0


func run() -> Array[String]:
	for tier: int in [0, Config.ALTAR_TIER_MAX]:
		var some: int = 0
		for kind: Village.Kind in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER, Village.Kind.FRONT] as Array[Village.Kind]:
			for world_seed: int in [1, 2, 3]:
				some += 1 if _check_leads(_world(world_seed, kind, tier), "village %d seed %d tier %d" % [kind, world_seed, tier]) else 0
		check(some >= 11, "tier %d: all worlds but one at the most have tracks to lead to (%d)" % [tier, some])
	_check_picks()
	_check_waits()
	_check_not()
	return failures


func _world(world_seed: int, village: Village.Kind = Village.Kind.OAK, tier: int = 0) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, tier):
		d.set_value(e.layer, e.cell, e.value)
	d.collection = Collection.new()
	d.collection.note_capture(&"lamp_fox")
	d.rare_zone = RareZone.place(d, world_seed)
	return d


## The fox of `d` on the morning of DAY, shown, before anyone strokes it.
func _all(d: WorldData, from: int = FROM) -> VillageBeasts:
	var all: VillageBeasts = VillageBeasts.new()
	var parent: Node2D = add_node(Node2D.new()) as Node2D
	all.lead_day = DAY
	_t = from
	for i: int in 25:
		all.step(parent, d, DAY, _t)
		_t += 1
	return all


func _step(all: VillageBeasts, d: WorldData, feet: Vector2, n: int = 1) -> void:
	for i: int in n:
		all.step(all.beasts[0].view.get_parent() as Node2D, d, DAY, _t, feet)
		_t += 1


## He walks after it, a step behind.
func _after(feet: Vector2, fox: Vector2) -> Vector2:
	return feet.move_toward(fox, clampf(feet.distance_to(fox) - 20.0, 0.0, Config.WALK_SPEED / Config.NET_TICK_RATE))


## Whether `from` looking `facing` has `at` before it.
func _sees(from: Vector2, facing: int, at: Vector2) -> bool:
	var way: Vector2 = {RigData.Dir.SOUTH: Vector2.DOWN, RigData.Dir.NORTH: Vector2.UP, RigData.Dir.EAST: Vector2.RIGHT, RigData.Dir.WEST: Vector2.LEFT}[facing]
	return absf(way.angle_to(at - from)) <= PI / 4.0 + 0.01


## Whether there was anything to lead to on `d`.
func _check_leads(d: WorldData, here: String) -> bool:
	var goal: FoxWay.Goal = FoxWay.pick(d, DAY, FROM)
	if goal == null:
		return false
	var zone: SafeZone = SafeZone.for_world(d)
	var all: VillageBeasts = _all(d)
	var fox: VillageBeasts.Beast = all.beasts[0]
	var seat: Vector2 = fox.sim.pos
	var feet: Vector2 = seat + Vector2(14, 0)
	all.stroke(fox)
	_step(all, d, feet, VillageBeasts.STROKE_TICKS)
	check(fox.goal != null and fox.sim.pos == seat and fox.follows == 0, "%s: first it minds him" % here)
	var bad: int = 0
	var behind: float = 0.0
	var ticks: int = 0
	while fox.goal != null and fox.greets_at != fox.run[fox.run.size() - 1] and ticks < 3000:
		var was: Vector2 = fox.sim.pos
		_step(all, d, feet)
		feet = _after(feet, fox.sim.pos)
		behind = maxf(behind, feet.distance_to(fox.sim.pos))
		ticks += 1
		if fox.sim.pos.distance_to(was) > VillageBeasts.LEAD_SPEED / Config.NET_TICK_RATE + 0.01 or not zone.is_in_safe_zone(fox.sim.pos) or fox.shown < 1.0 \
				or Prayer.in_circle(d, fox.sim.pos) and not Prayer.in_circle(d, seat) or not VillageBeasts._open(d, Aim.feet_cell(fox.sim.pos)):
			bad += 1
	if not check(fox.goal != null and bad == 0, "%s: it leads him there, in the light, on open ground, no jump (%d wrong of %d)" % [here, bad, ticks]):
		return true
	check(behind <= VillageBeasts.BEHIND_PX + 2.0, "%s: he keeps up with it (%.0f px)" % [here, behind])
	_step(all, d, feet, 60)
	check(not fox.sim.walking and fox.sim.facing == RigData.facing_toward(fox.sim.pos, goal.look) and _sees(fox.sim.pos, fox.sim.facing, goal.look),
		"%s: it stands and looks that way" % here)
	var nearest: float = INF
	for c: Vector2i in VillageBeasts.reach(d, zone, seat):
		if VillageBeasts.is_free(d, zone, c):
			nearest = minf(nearest, Villagers.feet(c).distance_to(goal.at))
	check(fox.sim.pos.distance_to(goal.at) <= nearest + 2.0 * Config.TILE, "%s: as near as the light lets it (%.0f, %.0f px)" % [here, fox.sim.pos.distance_to(goal.at), nearest])
	var strays: int = 0
	for i: int in VillageBeasts.POINTS_TICKS - 100:  # its stroll's time comes meanwhile
		_step(all, d, feet)
		strays += 1 if fox.sim.walking or fox.sim.facing != RigData.facing_toward(fox.sim.pos, goal.look) else 0
	check(fox.goal != null and strays == 0, "%s: and stays so (%d)" % [here, strays])
	_step(all, d, feet, 101)
	check(fox.goal == null, "%s: then it is over" % here)
	_step(all, d, feet, 1500)
	check(fox.run.is_empty() and fox.sim.pos.distance_to(seat) < 6.0 * Config.TILE and fox.shown == 1.0, "%s: and it is home" % here)
	return true


## The star's crystals before a ring, a ring before the tracks; gone when they are taken; the tracks go with the morning.
func _check_picks() -> void:
	var world_seed: int = 0
	var day: int = 0
	for s: int in range(1, 200):  # a morning in fog after a night with a star
		for n: int in range(2, 12):
			if day == 0 and FallingStar.tick_of(s, n - 1) >= 0 and Weather.kind_of(s, n, 0) == Weather.Kind.FOG:
				world_seed = s
				day = n
	if not check(day > 0, "a star, and fog the morning after"):
		return
	var d: WorldData = _world(world_seed)
	check_eq(FoxWay.pick(d, day, FROM).kind, FoxWay.Kind.TRACKS, "the tracks, with nothing else")
	check(FoxWay.pick(d, day, RareTracks.LIE_TICKS) == null, "they are gone: nothing")
	var ring: Array[EditLog.WorldEdit] = WildGrowth.ring(d, day)
	for e: EditLog.WorldEdit in ring:
		EditLog.apply_to_data(d, e)
	if check(not ring.is_empty(), "a ring that morning"):
		var g: FoxWay.Goal = FoxWay.pick(d, day, FROM)
		check(g.kind == FoxWay.Kind.RING and Vector2i((g.at / Config.TILE).floor()) == WildGrowth.ring_there(d, day), "the ring before the tracks, its middle")
		check_eq(FoxWay.pick(d, day + 1, FROM).kind, FoxWay.Kind.RING, "yesterday's too: it has herbs in it")
	var star: Vector2i = FallingStar.spot(d, day - 1)
	var put: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), FallingStar.crystal(world_seed, day - 1), FallingStar.many(world_seed, day - 1), ItemDB.Grade.NONE,
		star * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)
	EditLog.apply_to_data(d, EditLog.WorldEdit.drop_put(put))
	var best: FoxWay.Goal = FoxWay.pick(d, day, FROM)
	check(best.kind == FoxWay.Kind.STAR and Vector2i((best.at / Config.TILE).floor()) == star, "last night's star before all")
	d.drops.clear()
	check(FoxWay.pick(d, day, FROM).kind != FoxWay.Kind.STAR, "taken: no more")
	for e: EditLog.WorldEdit in ring:
		d.set_value(WorldData.Layer.VEGETATION, e.cell, 0)
	for k: StringName in VillageBeasts.KINDS:
		d.collection.note_capture(k)
	check(FoxWay.pick(d, day, FROM) == null, "the ring picked and all taken: nothing")


## One where the thing lies more than sixteen tiles from its seat (null: none).
func _far_world() -> WorldData:
	for world_seed: int in range(1, 20):
		var d: WorldData = _world(world_seed, Village.Kind.OAK, Config.ALTAR_TIER_MAX)
		var goal: FoxWay.Goal = FoxWay.pick(d, DAY, FROM)
		if goal != null and goal.at.distance_to(_all(d).beasts[0].sim.pos) > 16.0 * Config.TILE:
			return d
	return null


## He stands: it looks round and waits, and goes on as he comes; he does not: home. He goes his own way: home at once, not after him.
func _check_waits() -> void:
	var d: WorldData = _far_world()
	if not check(d != null, "a world where it leads him some way"):
		return
	var all: VillageBeasts = _all(d)
	var fox: VillageBeasts.Beast = all.beasts[0]
	var feet: Vector2 = fox.sim.pos + Vector2(14, 0)
	all.stroke(fox)
	_step(all, d, feet, VillageBeasts.STROKE_TICKS + 200)
	var at: Vector2 = fox.sim.pos
	if not check(fox.goal != null and fox.holds and not fox.sim.walking, "he stands: it waits for him"):
		return
	check(at.distance_to(feet) < VillageBeasts.BEHIND_PX + 2.0 and fox.sim.facing == RigData.facing_toward(at, feet), "not far off, turned to him")
	feet = at + (feet - at).limit_length(20.0)
	_step(all, d, feet, 30)
	check(fox.goal != null and fox.sim.pos != at, "he comes: it goes on")
	_step(all, d, feet, 200 + VillageBeasts.LEAD_WAIT_TICKS)
	check(fox.goal == null, "he comes no more: it gives up")
	_step(all, d, feet, 1500)
	check(fox.run.is_empty() and fox.follows == 0, "and goes home")
	all = _all(d)
	fox = all.beasts[0]
	feet = fox.sim.pos + Vector2(14, 0)
	all.stroke(fox)
	_step(all, d, feet, VillageBeasts.STROKE_TICKS + 40)
	_step(all, d, fox.sim.pos + Vector2.RIGHT * (VillageBeasts.GONE_PX + 4.0), 2)
	check(fox.goal == null and fox.follows == 0, "he is far off on his own way: home")


## When it only minds him and goes after him, as ever.
func _check_not() -> void:
	var d: WorldData = _far_world()
	if d == null:
		return
	for row: Array in [["a morning", DAY, FROM, true], ["later in the day", DAY, VillageBeasts.LEAD_TICKS, false], ["night", DAY, Config.DAY_TICKS + 5000, false],
			["a session", -1, FROM, false]] as Array[Array]:
		var from: int = row[2]
		var all: VillageBeasts = _all(d, from)
		var fox: VillageBeasts.Beast = all.beasts[0]
		all.lead_day = row[1]
		all.stroke(fox)
		_step(all, d, fox.sim.pos + Vector2(14, 0), 2)
		var leads: bool = row[3]
		check(leads == (fox.goal != null) and leads == (fox.follows == 0), "%s: it leads him: %s" % [row[0], leads])
	var all: VillageBeasts = _all(d)
	var fox: VillageBeasts.Beast = all.beasts[0]
	var feet: Vector2 = fox.sim.pos + Vector2(14, 0)
	all.stroke(fox)
	_step(all, d, feet, VillageBeasts.STROKE_TICKS + 60)
	check(fox.goal != null, "on its way")
	all.let_go()
	_step(all, d, feet)
	check(fox.goal == null and not fox.run.is_empty() and fox.homeward, "a fight: home")
	d.collection.note_capture(&"silver_stag")
	d.collection.note_capture(&"ash_owl")
	all = _all(d)
	fox = all.beasts[0]
	all.stroke(fox)
	_step(all, d, fox.sim.pos + Vector2(14, 0), 2)
	check(fox.goal == null and fox.follows > 0, "nothing out there: as ever")
