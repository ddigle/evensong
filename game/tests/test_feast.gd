extends "res://tests/base_test.gd"
## The village's dance (world/feast.gd): some evenings, clear ones, the same for the same seed and day; in every village the ring is free of walls and
## the altar, evenly spread for as many as there are, everyone in step, nobody jumps, and all are in before the dawn; none with too few people, with
## the altar away or something built on the ring; what they say on such a day.

const DAYS_1: Array[int] = [6, 16]  # seed 1, the first twenty days
const NewWorldsTest := preload("res://tests/test_new_worlds.gd")


func run() -> Array[String]:
	_check_evenings()
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]:
		_check_ring(kind)
	_check_who()
	_check_words()
	_check_merchant()
	await _check_main()
	return failures


func _check_evenings() -> void:
	var n: int = 0
	for day: int in range(1, 201):
		var on: bool = Feast.on(1, day)
		if day <= 20:
			check(on == DAYS_1.has(day), "seed 1, day %d: the same on every machine and in every build (%s)" % [day, on])
		n += 1 if on else 0
		for t: int in range(Feast.TOLD_AT, Feast.UNTIL, 60 * 15) if on else []:
			var w: Weather = Weather.at(1, day, t)
			check(w.rain <= 0.0 and w.fog <= 0.0, "day %d, %d: a dry and clear evening" % [day, t])
	check(n > 20 and n < 80, "some evenings: %d of 200" % n)
	check_eq(Feast.much(Feast.TURNS_FROM - 60), 0.0, "not before the first turn")
	check_eq(Feast.much(Feast.TURNS_FROM + 300), 1.0, "whole in a turn")
	check_eq(Feast.much(Feast.UNTIL), 0.0, "over")
	check_eq(roundi(Feast.TURN_TICKS / Feast.BEAT_TICKS), 16, "a turn is sixteen beats, eight bars")
	var tune: AudioStreamOggVorbis = load(SfxScene.LOOPS[&"feast"]) as AudioStreamOggVorbis
	check(absf(tune.get_length() - 2.0 * Feast.TURN_TICKS / Config.NET_TICK_RATE) < 0.01, "the tune is two turns long: %.3f s" % tune.get_length())


func _world(kind: int, tier: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, kind)
	NewWorldsTest.put(d, Village.raise_edits(d, tier))
	return d


func _groups(d: WorldData) -> Array[StringName]:
	var out: Array[StringName] = []
	for p: Village.Plot in Village.layout_of(d).plots:
		if Village.raised(d, p.id):
			out.append(p.id)
	return out


func _folk(d: WorldData) -> VillagerFolk:
	var l: Village.Layout = Village.layout_of(d)
	var at: Node2D = Node2D.new()
	add_node(at)
	var folk: VillagerFolk = VillagerFolk.new()
	folk.setup(at, l.villagers, Village.origin_of(d), l.altar)
	return folk


func _check_ring(kind: int) -> void:
	for tier: int in [1, 2]:
		var d: WorldData = _world(kind, tier)
		check(Feast.has_room(d), "village %d, tier %d: the ring is free" % [kind, tier])
		var folk: VillagerFolk = _folk(d)
		var plain: Array[Villagers.Plan] = folk.plans.duplicate()
		var groups: Array[StringName] = _groups(d)
		check(folk.dance(true, groups), "they dance")
		var here: Array[Villagers.Plan] = []
		for i: int in folk.plans.size():
			if folk._is_here(i, groups):
				here.append(folk.plans[i])
				for t: int in range(0, Feast.FROM, 97):
					if folk.plans[i].at(t).pos != plain[i].at(t).pos:
						check(false, "%s: the day is as every day (%d)" % [plain[i].id, t])
						break
			else:
				check_eq(folk.plans[i].in_at, plain[i].in_at, "who is not here yet has no part in it")
		check_eq(here.size(), 2 + tier, "tier %d: so many" % tier)
		var middle: Vector2 = Vector2(d.altar_center_px()) - folk.origin
		var altar: Rect2 = Rect2(Vector2(Village.layout_of(d).altar * Config.TILE), Vector2(Config.ALTAR_FOOTPRINT * Config.TILE))
		var most: float = here[0].speed * Feast.PACE + 0.001
		var longest: float = 0.0
		var inside: int = 0
		var uneven: float = 0.0
		var hops: float = 0.0
		var walked: int = 0
		var end: int = Feast.TURNS_FROM + Feast.turns() * Feast.TURN_TICKS
		var last: Array[Vector2] = []
		for p: Villagers.Plan in here:
			last.append(p.at(Feast.FROM - 1).pos)
		for t: int in range(Feast.FROM, DayClock.cycle(), 1):
			for i: int in here.size():
				var s: Villagers.Spot = here[i].at(t)
				longest = maxf(longest, s.pos.distance_to(last[i]))
				last[i] = s.pos
				inside += 1 if altar.has_point(s.pos) else 0
				if t < Feast.TURNS_FROM or t >= end:
					continue
				if not s.dances or not s.outdoors:
					check(false, "%s is in the ring at %d" % [here[i].id, t])
					return
				hops = maxf(hops, s.hop)
				walked += 1 if s.walking else 0
				uneven = maxf(uneven, absf(s.pos.distance_to(middle) - Feast.RADIUS))
				var next: Vector2 = here[(i + 1) % here.size()].at(t).pos
				var apart: float = absf(angle_difference((s.pos - middle).angle(), (next - middle).angle()))
				if apart < TAU / here.size() - 0.05:
					check(false, "%d: %s is %.2f from the next" % [t, here[i].id, apart])
					return
		check(longest <= most, "nobody jumps: %.3f px a tick (%.3f)" % [longest, most])
		check(inside == 0, "nobody goes through the altar (%d)" % inside)
		check(uneven < 0.3, "round: %.2f px off the ring" % uneven)
		check(hops > 1.0, "they hop")
		var share: float = walked / float(here.size() * (end - Feast.TURNS_FROM))
		check(share > 0.7 and share < 0.9, "they turn and rest: %.2f" % share)
		for p: Villagers.Plan in here:
			check(p.home_at >= Feast.UNTIL - 6 * 60 and p.in_at < DayClock.cycle() - Config.DAWN_TICKS, "%s is home before the dawn (%d)" % [p.id, p.in_at])
			check(not p.at(end + 5 * 60).walking and not p.at(end + 5 * 60).dances, "%s stands by the altar after it" % p.id)
		check(not folk.dance(false, groups), "an evening like any other again")
		check_eq(folk.plans[0].in_at, plain[0].in_at, "with its plans")


func _check_who() -> void:
	var d: WorldData = _world(Village.Kind.OAK, 0)
	var folk: VillagerFolk = _folk(d)
	check(not folk.dance(true, _groups(d)), "the farmer alone does not dance")
	var full: WorldData = _world(Village.Kind.OAK, 2)
	folk = _folk(full)
	folk.altar_at(Rect2i())
	check(not folk.dance(true, _groups(full)), "nor does anyone with the altar carried off")
	folk.altar_at(full.altar_rect)
	check(folk.dance(true, _groups(full)), "it is back: they do")
	folk.altar_at(Rect2i())
	folk.dance(true, _groups(full))
	check(not folk.plans[0].at(Feast.TURNS_FROM + 100).dances, "it is carried off in the middle of it: no ring")
	var c: Vector2i = Vector2i((Feast.point(full.altar_center_px(), 0.0) / Config.TILE).floor())
	full.put_placeable(Rect2i(c, Vector2i.ONE), WorldData.PLACEABLE_CHEST)
	check(not Feast.has_room(full), "something stands on the ring")
	# one that is held by the player when the turn begins, and one beside the ring
	var hold: Villagers.Hold = Villagers.Hold.new()
	folk = _folk(full)
	folk.dance(true, _groups(full))
	var p: Villagers.Plan = folk.plans[0]
	for t: int in range(Feast.TURNS_FROM, Feast.TURNS_FROM + 300):
		var s: Villagers.Spot = hold.step(p, t, p.at(t).pos + Vector2(6, 0))
		if s.pos != p.at(t).pos:
			check(false, "a player beside it stops nobody in the ring")
			break
	# one the player kept by his side since before the ring formed: he goes and joins it (VillagerFolk fades him over)
	var kept: Villagers.Hold = Villagers.Hold.new()
	var by: Vector2 = p.at(p.dusk_at + 200).pos
	for t: int in range(p.dusk_at + 100, Feast.TURNS_FROM + 100):
		var s: Villagers.Spot = kept.step(p, t, by)
		if t == Feast.FROM - 1:
			check(s.pos != p.at(t).pos, "he is kept (%s, %d behind)" % [s.pos, kept.lag])
	check_eq(kept.lag, 0, "and dances with the others")


func _check_words() -> void:
	for id: StringName in VillagerTalk.IDS:
		for phase: int in [DayClock.Phase.DAY, DayClock.Phase.DUSK, DayClock.Phase.NIGHT]:
			var fits: PackedStringArray = VillagerTalk.lines_for(id, phase, null, null, Weather.Kind.CLEAR, true)
			var plain: PackedStringArray = VillagerTalk.lines_for(id, phase, null)
			check(not plain.has(fits[0]) and fits.size() == plain.size() + 1, "%s speaks of the dance first: %s" % [id, fits[0]])
			for text: String in VillagerTalk.lines_for(id, phase, null, null, Weather.Kind.RAIN, true):
				check(not text.contains("맑으니") and not text.contains("비는 안"), "%s, in the rain: %s" % [id, text])
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(3, false)
	for i: int in 5:
		visit.talk(&"smith", null, null, DayClock.Phase.DAY)
	visit.feast = true
	check_eq(visit.talk(&"smith", null, null, DayClock.Phase.DAY).text, NamesKo.villager_line(VillagerTalk.lines_for(&"smith", DayClock.Phase.DAY, null, null, Weather.Kind.CLEAR, true)[0]),
		"after many talks too")
	visit.today = 9  # another dance: told of again, though he has heard it
	check_eq(visit.remark(&"smith", null, DayClock.Phase.DAY), NamesKo.villager_line(VillagerTalk.lines_for(&"smith", DayClock.Phase.DAY, null, null, Weather.Kind.CLEAR, true)[0]), "and at the next one")
	for id: StringName in VillagerTalk.IDS:  # in a wind too, whose lines stand among the dance's, on every day
		var windy: PackedStringArray = VillagerTalk.lines_for(id, DayClock.Phase.DAY, null, null, Weather.Kind.WIND)
		var p: WorldProgress = WorldProgress.new()
		for day: int in range(1, 7):
			p.day = day
			visit.today = day
			var said: String = visit.remark(id, p, DayClock.Phase.DAY, Weather.Kind.WIND)
			check(not Array(windy).map(NamesKo.villager_line).has(said), "%s, a windy day %d with a dance: of the dance first: %s" % [id, day, said])


## The merchant finds his place off the ring, though his usual one is taken.
func _check_merchant() -> void:
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]:
		var d: WorldData = _world(kind, 2)
		for e: EditLog.WorldEdit in Merchant.settle_edits(d):
			EditLog.apply_to_data(d, e)
		check(Merchant.tile_of(d) != Walls.NO_CELL and Feast.has_room(d), "village %d: he stands off the ring" % kind)
		var stands: Vector2i = Merchant.tile_of(d)
		var usual: Vector2 = (Vector2(stands) + Vector2(0.5, 0.5)) * Config.TILE
		var to: Vector2i = Merchant.target(d, [usual], [usual])
		check(to != stands and not Feast.tiles(d).has(to), "village %d, somebody on his place: he goes to %s, not on the ring" % [kind, to])


## In the game: told once, seen at once when the surface comes up, F in the prayer's circle is the prayer's.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var p: Player = main.player
	p.local_input = false
	var progress: WorldProgress = main.world_progress()
	progress.altar_tier = 2
	main.raise_village(true)
	var day: int = 1
	while not Feast.on(main.world.data.world_seed, day) or Feast.on(main.world.data.world_seed, day + 1):
		day += 1
	progress.day = day
	main.day_clock.set_ticks(9000)
	main._feast_wait = 0
	main.step_folk()
	check(main.feast and main.visit.feast and not main.hud._note_texts.has(NamesKo.FEAST_TONIGHT), "it is that day: they speak of it, no note yet")
	main.day_clock.set_ticks(Feast.TURNS_FROM + 100)
	main._feast_wait = 0
	main.step_folk()
	check(main.hud._note_texts.has(NamesKo.FEAST_TONIGHT), "at dusk the note")
	var middle: Vector2 = main.world.data.altar_center_px()
	var who: Vector2 = main.folk.views[0].position
	check(absf(who.distance_to(middle) - Feast.RADIUS) < 1.5, "in the ring")
	p.teleport(who + (who - middle).normalized() * 8.0)
	p.aim_sector = posmod(roundi((who - p.sim_position).angle() / (PI / 4.0)), 8)
	var on: Array[int] = []
	for sector: int in 8:
		p.aim_sector = sector
		if not FKey.villager(p, Aim.target_cell(p.sim_position, sector), main.folk).is_empty():
			on.append(sector)
	check(Prayer.in_circle(main.world.data, p.sim_position) and on.is_empty(), "in the circle no dancer takes the F (%s)" % [on])
	p.teleport(who + (who - middle).normalized() * 20.0)
	for sector: int in 8:
		p.aim_sector = sector
		if not FKey.villager(p, Aim.target_cell(p.sim_position, sector), main.folk).is_empty():
			on.append(sector)
	check(not Prayer.in_circle(main.world.data, p.sim_position) and not on.is_empty(), "from outside one speaks to them")
	main.world.visible = false
	main.step_folk()
	check(not main.feast, "below ground: none")
	progress.day = day + 1
	main.world.visible = true
	main.step_folk()
	check(not main.feast and not main.folk.plans[0].at(Feast.TURNS_FROM + 100).dances, "up again on another evening: not for one step")
	Village.new_kind = Village.Kind.NONE
	check_eq(SfxScene.tune_at(Feast.TURNS_FROM, 20.0), 0.0, "the tune begins with the first turn")
	check(is_equal_approx(SfxScene.tune_at(Feast.TURNS_FROM - 60, 20.0), 19.0), "and a second early in its last bar")
