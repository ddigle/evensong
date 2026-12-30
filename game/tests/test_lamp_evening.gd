extends "res://tests/base_test.gd"
## The evening the village's lamps are lit by hand (world/lamp_evening.gd): which days, which lamps, what F does, what is left for the night, what the next
## morning brings, and that the pictures burn as they are told. The river village's own picture is not in the repository: its nodes are the desktop's to check.

const DAY: int = LampEvening.FROM_DAY  # neither a pilgrim's nor a procession's in the worlds here (seeds 1 and 3)
const KINDS: Array[Village.Kind] = [Village.Kind.OAK, Village.Kind.RIVER]


func run() -> Array[String]:
	_check_days()
	for kind: Village.Kind in KINDS:
		for tier: int in 3:
			_check_evening(_world(kind, tier), "village %d tier %d" % [kind, tier], 3 * (tier + 1))
	_check_none()
	_check_reward()
	_check_town()
	for kind: Village.Kind in KINDS:
		for tier: int in 3:
			_check_help(_world(kind, tier), "village %d tier %d" % [kind, tier])
	_check_no_help()
	await _check_main()
	await _check_together()
	return failures


## Every seventh day from the sixth on, each put off by itself to the next that is neither a pilgrim's nor a procession's.
func _check_days() -> void:
	for world_seed: int in range(1, 31):
		var on: Array = range(1, 60).filter(func(day: int) -> bool: return LampEvening.due(world_seed, day))
		var want: Array[int] = []
		for week: int in 8:
			var day: int = LampEvening.FROM_DAY + week * LampEvening.EVERY
			while PilgrimRoad.comes(day) or Procession.comes(world_seed, day):
				day += 1
			want.append(day)
		check_eq(on, want.filter(func(day: int) -> bool: return day < 60), "seed %d: the days" % world_seed)
	check(Procession.comes(1, 13) and not LampEvening.due(1, 13) and LampEvening.due(1, 14) and LampEvening.due(1, 21), "seed 1: the thirteenth is a procession's, so the fourteenth")
	check(Procession.comes(5, 6) and PilgrimRoad.comes(7) and LampEvening.next(5) == 8 and LampEvening.next(5, 9) == 13, "seed 5: from the sixth to the eighth, and the next on the thirteenth")


static func _world(kind: Village.Kind, tier: int = 0) -> WorldData:
	var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, tier):
		EditLog.apply_to_data(d, e)
	d.progress.day = DAY
	return d


## Where one who walks from the altar stands beside a lamp's `foot`, so that F reaches it (INF: nowhere).
static func _beside(d: WorldData, foot: Vector2) -> Vector2:
	var walk: PackedByteArray = FallingStar.walkable(d, Vector2i(d.altar_rect.get_center().x, d.altar_rect.end.y))
	for far: float in [0.9, 1.2, 1.5] as Array[float]:
		for i: int in 16:
			var at: Vector2 = foot + Vector2.from_angle(TAU * i / 16.0) * far * Config.TILE
			var c: Vector2i = Aim.feet_cell(at)
			if Movement.can_stand(d, at) and walk[c.y * d.size.x + c.x] == 1:
				return at
	return Vector2.INF


func _check_evening(d: WorldData, here: String, many: int) -> void:
	var e: LampEvening = LampEvening.new()
	e.step(d, DAY, LampEvening.FROM - 1)
	check(e.out.is_empty() and e.bright().is_empty(), "%s: by day nothing" % here)
	e.step(d, DAY, LampEvening.FROM)
	check_eq(e.out.size(), many, "%s: those that stand are out" % here)
	check_eq(LampEvening.posts_of(d).size(), 9, "%s: of nine" % here)
	for i: int in e.out:
		var c: Vector2i = Aim.feet_cell(e.posts[i].foot)
		check([c, c + Vector2i.LEFT, c + Vector2i.RIGHT].any(func(o: Vector2i) -> bool: return d.get_value(WorldData.Layer.PLACEABLE, o) == WorldData.PLACEABLE_VILLAGE), "%s: a lamp stands at %d" % [here, i])
		check_eq(e.bright()[i], 0.0, "%s: %d is dark" % [here, i])
	for i: int in e.out.duplicate() as Array[int]:
		var at: Vector2 = _beside(d, e.posts[i].foot)
		if not check(at.is_finite(), "%s: one can walk up to %d" % [here, i]):
			continue
		check_eq(e.near(at, e.posts[i].foot - at), i, "%s: F there is for it" % here)
		check_eq(e.near(at, at - e.posts[i].foot), -1, "%s: not with his back to it" % here)
		var last: bool = e.light(i)
		check_eq(last, e.out.is_empty(), "%s: the last one is the last" % here)
	check(e.lit() == many and d.progress.marked(WorldProgress.MARK_LAMPS), "%s: all lit: marked" % here)
	for n: int in LampEvening.UP + LampEvening.SETTLE + LampEvening.WHOLE_TICKS:
		e.step(d, DAY, LampEvening.FROM + 1 + n)
	check(e.bright().is_empty(), "%s: they burn as ever" % here)
	var again: LampEvening = LampEvening.new()
	again.step(d, DAY, LampEvening.FROM + 100)
	check(again.out.is_empty(), "%s: loaded that evening: not again" % here)


func _check_none() -> void:
	var d: WorldData = _world(Village.Kind.OAK, 1)
	var e: LampEvening = LampEvening.new()
	e.step(d, DAY + 1, LampEvening.FROM)
	check(e.out.is_empty() and not LampEvening.awaits(d, DAY + 1), "another day: they come on by themselves")
	e.step(d, -1, LampEvening.FROM)
	check(e.out.is_empty(), "no day that counts (a clock that stands still): nothing")
	var plain: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, Village.Kind.NONE)
	check(not LampEvening.awaits(plain, DAY), "no village, no such evening")
	e.step(d, DAY, LampEvening.UNTIL - 10)
	check_eq(e.out.size(), 6, "loaded late: they are out")
	e.light(e.out[2])
	var were: int = e.out.size()
	for t: int in range(LampEvening.UNTIL - 9, LampEvening.UNTIL):
		e.step(d, DAY, t)
	check_eq(e.out.size(), were, "till night they wait")
	for t: int in range(LampEvening.UNTIL, LampEvening.UNTIL + LampEvening.SELF_GAP * were):
		e.step(d, DAY, t)
		check_eq(e.near(e.posts[0].foot + Vector2(0.0, 12.0)), -1, "too late for F")
	check(e.out.is_empty() and not d.progress.marked(WorldProgress.MARK_LAMPS), "then they come on one by one, and that is no mark")
	for t: int in LampEvening.UP + LampEvening.SETTLE:
		e.step(d, DAY, LampEvening.UNTIL + 1000 + t)
	check(e.bright().is_empty(), "as on any night")


## The herbs and mushrooms that come up: twice a morning's share where the fields are bare, and one more share where nothing was picked; no more on top of that.
func _check_reward() -> void:
	for bare: bool in [true, false] as Array[bool]:
		var d: WorldData = SurfaceGen.generate(3, Config.MAP_SIZE, Village.Kind.OAK)
		if bare:
			d.layers[WorldData.Layer.VEGETATION].fill(0)
		var ever: Array[EditLog.WorldEdit] = WildGrowth.edits(d, DAY)
		var twice: Array[EditLog.WorldEdit] = WildGrowth.edits(d, DAY, false, [], false, true)
		for kin: StringName in [&"wild", &"mushroom"] as Array[StringName]:
			var share: int = WildGrowth.count_of(ever, kin)
			if bare:
				check(share > 0 and WildGrowth.count_of(twice, kin) == 2 * (share + NoonFlock.kept(kin, DAY)), "bare fields: twice the %s: %d, %d" % [kin, share, WildGrowth.count_of(twice, kin)])
			else:
				check(share == 0 and WildGrowth.count_of(twice, kin) >= 5, "whole fields: some more %s all the same" % kin)
		check_eq(WildGrowth.count_of(twice, &"stone"), WildGrowth.count_of(ever, &"stone"), "the stones as ever")
		if not bare:
			for e: EditLog.WorldEdit in twice:
				EditLog.apply_to_data(d, e)
			var more: Array[EditLog.WorldEdit] = WildGrowth.edits(d, DAY + 7, false, [], false, true)
			check(WildGrowth.count_of(more, &"wild") == 0 and WildGrowth.count_of(more, &"mushroom") == 0, "nobody picked them: they do not pile up")


## The first such evening of world `world_seed` on a day without rain.
static func _dry(world_seed: int) -> int:
	var day: int = LampEvening.next(world_seed)
	while not Weather.rains(world_seed, day).is_empty():
		day = LampEvening.next(world_seed, day + 1)
	return day


## The villagers go out too (LampHelp): one lamp each over open ground, some left, back before the dance; theirs count, and alone they never light them all.
func _check_help(d: WorldData, here: String) -> void:
	var posts: Array[LampEvening.Post] = LampEvening.posts_of(d)
	var dry: int = _dry(3)
	d.progress.day = dry
	d.progress.tales[LampHelp.KEY] = LampHelp.AFTER - 1
	check(LampHelp.errands(d, dry, posts).is_empty(), "%s: not yet" % here)
	d.progress.tales[LampHelp.KEY] = LampHelp.AFTER
	var e: LampEvening = LampEvening.new()
	e.step(d, dry, LampEvening.FROM)
	var many: int = e.out.size()
	var lamps: Array = e.errands.map(func(x: LampHelp.Errand) -> int: return x.lamp)
	check_eq(e.errands.map(func(x: LampHelp.Errand) -> StringName: return x.id), VillagerTalk.IDS.filter(func(id: StringName) -> bool: return VillagerTalk.lives(d, id)), "%s: whoever lives there" % here)
	check(many - lamps.size() >= LampHelp.LEFT and lamps.all(func(i: int) -> bool: return posts[i].stands and lamps.count(i) == 1), "%s: a lamp each, some left: %s of %d" % [here, lamps, many])
	var l: Village.Layout = Village.layout_of(d)
	var origin: Vector2i = Village.origin_of(d)
	for x: LampHelp.Errand in e.errands:
		var way: Array[Vector2i] = x.cells.slice(1)
		check(way.all(func(c: Vector2i) -> bool: return d.blocked_grid()[(c + origin).y * d.size.x + (c + origin).x] == 0), "%s: %s goes over open ground" % [here, x.id])
		var entry: Dictionary = l.villagers.filter(func(v: Dictionary) -> bool: return StringName(str(v["id"])) == x.id)[0]
		var ring: Villagers.Plan = Villagers.plan(entry, l.altar, Config.NET_TICK_RATE, false, 0.5)
		Villagers.keep_dry(ring, entry, Weather.rains(3, dry), VillagerTalk.IDS.find(x.id))
		var dances: int = ring.legs.filter(func(g: Villagers.Leg) -> bool: return g.dances).size()
		var stands: Vector2 = ring.at(Feast.FROM - 1).pos
		Villagers.light(ring, entry, x)
		check(ring.at(x.at).pos.distance_to(x.foot) <= LampHelp.BESIDE.y and not ring.at(x.at).walking and ring.at(x.at).busy, "%s: %s stands by it as it burns" % [here, x.id])
		check(dances > 0 and ring.legs.filter(func(g: Villagers.Leg) -> bool: return g.dances).size() == dances and ring.at(Feast.FROM - 1).pos == stands, "%s: %s is back for the dance" % [here, x.id])
		var last: Vector2 = ring.at(LampEvening.FROM).pos
		for t: int in range(LampEvening.FROM, LampEvening.UNTIL):
			var now: Vector2 = ring.at(t).pos
			if not check(ring.at(t).dances or now.distance_to(last) <= 2.0, "%s: %s does not jump at %d" % [here, x.id, t]):
				break
			last = now
	for t: int in range(LampEvening.FROM + 1, LampEvening.UNTIL):
		e.step(d, dry, t)
	check(e.lit() == lamps.size() and e.fresh == lamps and e.by.size() == lamps.size() and not d.progress.marked(WorldProgress.MARK_LAMPS), "%s: nobody else came: theirs burn, no more" % here)
	var late: LampEvening = LampEvening.new()
	late.step(d, dry, LampEvening.UNTIL - 300)
	check(late.lit() == lamps.size() and late.total == many and late.fresh.is_empty(), "%s: taken up late: theirs burn already, no news" % here)
	for i: int in late.waiting.duplicate() as Array[int]:
		late.light(i)
	check(d.progress.marked(WorldProgress.MARK_LAMPS) and d.progress.tale(LampHelp.KEY) == LampHelp.AFTER + 1, "%s: with the player's all are lit, and it counts" % here)


func _check_no_help() -> void:
	var d: WorldData = _world(Village.Kind.OAK, 1)
	d.progress.tales[LampHelp.KEY] = LampHelp.AFTER
	var dry: int = _dry(3)
	check(LampHelp.comes(d, dry) and LampEvening.due(3, DAY) and not LampHelp.comes(d, DAY), "not in the rain")
	var e: LampEvening = LampEvening.new()
	e.step(d, dry, LampEvening.FROM)
	var first: LampHelp.Errand = e.errands[0]
	e.light(first.lamp)
	e.step(d, dry, first.at)
	check(e.lit() == 1 and e.by.is_empty(), "he was there first: it is his")
	d.altar_rect.position += Vector2i(3, 0)
	for t: int in range(first.at + 1, LampEvening.UNTIL):
		e.step(d, dry, t)
	check(e.lit() == 1 and e.errands.is_empty() and not LampHelp.comes(d, dry), "the altar taken elsewhere: they went home")
	d.altar_rect.position -= Vector2i(3, 0)


## The village's pictures: the villager stands by its lamp as that burns though the player stood in its way, and hops; and the evening after which they come.
func _check_together() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	Village.new_kind = Village.Kind.NONE
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	var d: WorldData = main.world.data
	main.world_progress().day = _dry(d.world_seed)
	main.world_progress().tales[LampHelp.KEY] = LampHelp.AFTER - 1
	var tick: Callable = func(t: int) -> void:
		main.day_clock.set_ticks(t)
		main.step_lamps()
		main._feast_wait = 0 if t % 30 == 0 else 9
		main.step_folk()
	tick.call(LampEvening.FROM - 30)
	check(main.visit.lamps_tonight and not main.visit.lamps_together, "the last evening he goes alone")
	for t: int in range(LampEvening.FROM, LampEvening.FROM + 5):
		tick.call(t)
	main.player.teleport(main.folk.views[0].position + Vector2(20, 0))
	for i: int in main.lamp_evening.waiting.duplicate() as Array[int]:
		main._light_lamp(i)
	check_eq(" ".join(main.folk.views[0].bubble.lines), NamesKo.LAMPS_PROMISE, "the nearest says they will come too")
	check_eq(main.visit.tells_of_promise(), "", "once")
	main.world_progress().tales[LampHelp.KEY] = LampHelp.AFTER - 1
	main.world_progress().marks = 0
	main.lamp_evening = LampEvening.new()
	tick.call(LampEvening.FROM - 30)
	tick.call(LampEvening.FROM)
	main.player.teleport(main.world.data.altar_center_px() + Vector2(0, 30 * Config.TILE))
	for i: int in main.lamp_evening.waiting.duplicate() as Array[int]:
		main._light_lamp(i)
	var bag: Inventory = Inventory.new()
	var late: WorldProgress = main.world_progress()
	var words: Array[String] = []
	for i: int in 3:
		words.append(main.visit.talk(&"miller", late, bag, DayClock.Phase.DUSK).text)
	check_eq(words.count(NamesKo.LAMPS_PROMISE), 1, "nobody near: the next he talks to: %s" % [words])
	for says: String in [NamesKo.LAMPS_PROMISE, NamesKo.LAMPS_PROMISE_ALL, NamesKo.LAMPS_TOGETHER, NamesKo.LAMPS_TONIGHT] as Array[String]:
		check(SpeechBubble.lines_of(says).size() <= 4, "in four short lines: %s" % says)

	main.world_progress().marks = 0
	main.lamp_evening = LampEvening.new()
	main.visit._lamps_told = -1
	tick.call(LampEvening.FROM - 30)
	check(main.visit.lamps_together and main.visit.tells_of_lamps(&"farmer", main.world_progress()) == NamesKo.LAMPS_TOGETHER, "and the farmer, that day")
	main.visit._lamps_told = -1
	var v: VillagerView = main.folk.views[0]
	for t: int in range(LampEvening.FROM - 29, LampEvening.FROM + 1):
		main.player.teleport(v.position + Vector2(10, 0))
		tick.call(t)
	var e: LampHelp.Errand = main.lamp_evening.errands[0]
	check_eq(e.id, v.id, "the farmer goes")
	main._feast_wait = 0
	main.step_folk()
	check_eq(main.visit.tells_of_lamps(&"farmer", main.world_progress()), "", "and asks nobody to come once he is out")
	for t: int in range(LampEvening.FROM + 1, e.at + 1):
		main.player.teleport(v.position + Vector2(10, 0))
		tick.call(t)
	check(main.lamp_evening.lit() == 1 and v.position.distance_to(main.lamp_evening.posts[e.lamp].foot) <= LampHelp.BESIDE.y + 1.0, "it stands by it as it burns, held up or not (%.0f px)" % v.position.distance_to(main.lamp_evening.posts[e.lamp].foot))
	var anyone: Callable = func(id: StringName) -> bool: return id == v.id
	for other: VillagerView in main.folk.views:
		other.bubble.hide()
	check_eq(main.folk.greeter(d, v.position + Vector2(10, 0), anyone), &"", "nor does it stop there for a hello")
	check(main.folk._hails.has(0) and _said(main) == NamesKo.lamps(1, 3, false), "hops, and it is counted: %s" % [main.hud._note_texts])
	main.queue_free()


## The river village's picture with lights where its scene has them (Town3D): each burns as told, its halo with it, and one that is out has its glass dark.
func _check_town() -> void:
	var t: Town3D = Town3D.new()
	add_node(t)
	var spots: Array[Vector3] = [Vector3(-5.22, 0.588, 16.02)]  # a low light, no lamp's
	for at: Vector2 in LampEvening.RIVER_AT:
		spots.append(Vector3(at.x, 2.04, at.y))
	var its: Array[Town3D.Piece] = []
	for at: Vector3 in spots:
		var l: OmniLight3D = OmniLight3D.new()
		l.position = at
		t.add_child(l)
		its.append(t._piece(l))
		t._know_post(its[-1])
	var halos: ShaderMaterial = ShaderMaterial.new()
	halos.shader = load("res://view3d/town/halos.gdshader") as Shader
	t._halos.append(halos)
	var bright: PackedFloat32Array = [0.0, 1.0, 1.35, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0]
	t.show_lamps(bright)
	check_eq(its.map(func(p: Town3D.Piece) -> float: return snappedf(p.burns, 0.01)), [1.0, 0.0, 1.0, 1.35, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0], "each its own, the low light as ever")
	var shown: Array = t._dark.map(func(n: MeshInstance3D) -> bool: return n != null and n.visible)
	check_eq(shown, [true, false, false, false, false, true, false, false, false], "dark glass before the two that are out")
	check_eq(t._dark[5].position, Vector3(24.85, 2.04, -1.0), "where its light is")
	var less: PackedVector4Array = halos.get_shader_parameter(&"lamps")
	check(less.size() == 9 and less[0].is_equal_approx(Vector4(-5.35, 2.04, -1.9, 1.0)) and is_equal_approx(less[2].w, -0.35) and less[1].w == 0.0, "the halos are told: %s" % [less])
	t.from = 1  # the dusk, half way to night (set_hour's own; its pictures are not in the repository)
	t.to = 2
	t.share = 0.5
	for p: Town3D.Piece in its:
		p.hours = {"light_energy": [0.0, 1.0, 3.0]}
		t._to_hour(p)
	check_eq(its.map(func(p: Town3D.Piece) -> float: return snappedf(p.lamp.light_energy, 0.01)), [2.0, 0.0, 2.0, 2.7, 2.0, 2.0, 0.0, 2.0, 2.0, 2.0],
		"another hour's light: those that are out stay so in that very frame")
	t.show_lamps([])
	check(its.all(func(p: Town3D.Piece) -> bool: return p.burns == 1.0) and not t._dark[0].visible, "as ever again")


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	Village.new_kind = Village.Kind.NONE
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	var d: WorldData = main.world.data
	main.world_progress().day = DAY
	var lights: Array[PointLight2D] = main.world.village._lights
	var hour: Callable = func(t: int) -> void:
		main.day_clock.set_ticks(t)
		main._show_daylight()
		main.step_lamps()
		main._show_daylight()
	hour.call(9000)
	main.visit.today = DAY
	var row: Callable = func() -> String:
		main._feast_wait = 0
		main.step_folk()
		return main._row_under(main._errand())
	check_eq(row.call(), NamesKo.HINT_LAMPS, "the row under the line has it from the morning on, before any request")
	main.visit._lamps_told = DAY
	check_eq(row.call(), NamesKo.HINT_ASKS.format({"who": NamesKo.villager(&"farmer")}), "his request once he said it")
	hour.call(LampEvening.FROM - 600)
	check_eq(row.call(), NamesKo.HINT_LAMPS, "but at dusk again")
	main.visit._lamps_told = -1
	main._feast_wait = 0
	main.step_folk()
	check(main.visit.lamps_tonight, "by day the farmer has a word for it")
	check_eq(main.visit.tells_of_lamps(&"smith", main.world_progress()), "", "nobody else")
	check_eq(main.visit.tells_of_lamps(&"farmer", main.world_progress()), NamesKo.LAMPS_TONIGHT, "he says it")
	check_eq(main.visit.tells_of_lamps(&"farmer", main.world_progress()), "", "once")

	# he is below as the evening begins: nothing is said there, and as he comes up he is told
	main.travel(Config.MAP_DUNGEON)
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	hour.call(LampEvening.FROM + 60)
	check(main.lamp_evening.total == 3 and _said(main).is_empty() and main.lamps_out.is_empty(), "below: they are out, and he hears nothing")
	main.travel(Config.MAP_SURFACE)
	d = main.world.data
	hour.call(LampEvening.FROM + 600)
	check_eq(_said(main), NamesKo.lamps(0, 3, true), "up again: told")
	for n: int in 3:
		main.hud.recount(StringName("other%d" % n), "other %d" % n)
	main.hud.note("another")
	check_eq(_said(main), NamesKo.lamps(0, 3, true), "and still, though more notes come: %s" % [main.hud._note_texts])
	check_eq(main.lamps_out.size(), 3, "and shown where")
	lights = main.world.village._lights
	check_eq(lights[main.lamp_evening.out[0]].energy, 0.0, "its light is out")
	var windows: Array[PointLight2D] = lights.slice(main.world.village._layout.lamps.size())
	check(windows.all(func(l: PointLight2D) -> bool: return l.energy > 0.0), "the windows shine as ever")

	var p: Player = main.player
	for n: int in 3:
		var i: int = main.lamp_evening.out[0]
		var foot: Vector2 = main.lamp_evening.posts[i].foot
		p.teleport(_beside(d, foot))
		p.aim_sector = posmod(roundi((foot - p.sim_position).angle() / (TAU / 8.0)), 8)
		var c: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
		if not check_eq(main._pressed(p, c), FKey.Does.LAMP, "F beside lamp %d is for it" % i):
			continue
		check_eq(main.prompt_for(p)[1], NamesKo.LIGHT_LAMP, "and says so")
		check(main.pick_up(), "taken")
		check_eq(_said(main), NamesKo.lamps(n + 1, 3, false), "how many by now")
		if n == 0:
			main.travel(Config.MAP_DUNGEON)
			main.step_lamps()
			main.travel(Config.MAP_SURFACE)
			hour.call(LampEvening.FROM + 700)
			check(main.lamp_evening.lit() == 1 and main.lamps_out.size() == 2, "down and up again: that one burns")
			lights = main.world.village._lights
			await _check_halos(main, i)
	check(main.lamps_out.is_empty() or main.lamp_evening.out.is_empty(), "none is out")
	for n: int in LampEvening.UP:
		hour.call(LampEvening.FROM + 800 + n)
	check(lights[0].energy > 0.0, "it burns")
	check(main.world_progress().marked(WorldProgress.MARK_LAMPS), "the day has its mark")

	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	d.layers[WorldData.Layer.VEGETATION].fill(0)
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main._show_daylight()
	main.step_day()
	check(main.hud._note_texts.has(NamesKo.dawn(NamesKo.Grown.AFTER_LAMPS)), "the morning says so: %s" % [main.hud._note_texts])
	hour.call(LampEvening.FROM + 60)
	check(main.lamp_evening.out.is_empty() and lights[0].energy > 0.0, "the next evening is as ever")
	for day: int in [13, 14] as Array[int]:  # the seventh day is a procession's
		main.world_progress().day = day
		main.world_progress().marks = 0
		hour.call(LampEvening.FROM - 600)
		main._feast_wait = 0
		main.step_folk()
		check_eq(main.visit.lamps_tonight, day == 14, "day %d: whether the farmer has a word for it" % day)
		hour.call(LampEvening.FROM + 5)
		check_eq(main.lamp_evening.out.is_empty(), day != 14, "and whether they are out")
	_check_guest(main)


## The same machine as a session's guest, whom the host tells which are still to be lit (LampEvening.word): F asks, and what he sees and hears comes with the
## host's word, whoever lit it; below he is told nothing. The host's side and the way between: tests/test_net_lamps.gd.
func _check_guest(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	main.net.role = NetSession.Role.CLIENT
	main.net.world = main.world
	main.net.day = main.day_clock
	main.net.client = SessionClient.new(main.net)
	main.net.client.hour = NetProtocol.WorldState.new()
	p.day = LampEvening.next(main.world.data.world_seed, p.day + 1)  # one he was not told of yet
	p.marks = 0
	main.net.client.hour.day = p.day
	var says: Callable = func(bits: int, t: int) -> String:
		main.net.client.hour.lamps = bits
		main.day_clock.set_ticks(t)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.step_lamps()
		return _said(main)
	const THREE: int = 3 << LampEvening.COUNT_AT
	check_eq(says.call(0, LampEvening.FROM + 5), "", "a guest: the host has not said so yet")
	check(main.lamps_out.is_empty() and LampEvening.awaits(main.world.data, p.day), "they burn")
	check_eq(says.call(THREE | 0b110, LampEvening.FROM + 9), NamesKo.lamps(1, 3, true), "he came as one was lit: told how it stands")
	check_eq(main.lamps_out.size(), 2, "and shown which")
	main._light_lamp(1)
	check(main.lamp_evening.out == [1, 2] and main.net.local_ops.size() == 1 and main.net.local_ops[0].op == NetProtocol.Op.LAMP and main.net.local_ops[0].slot == 1, "his F asks the host")
	check_eq(says.call(THREE | 0b100, LampEvening.FROM + 20), NamesKo.lamps(2, 3, false), "one is lit, by whomever: counted")
	check(main.lamp_evening.waves.size() == 1 and main.lamp_evening.fresh.is_empty(), "with its ring")
	main._show_map(Config.MAP_DUNGEON)
	check_eq(says.call(THREE | LampEvening.ALL_LIT, LampEvening.FROM + 30), "", "below: he is not told")
	check(main.lamp_evening.waves.is_empty() and p.marked(WorldProgress.MARK_LAMPS) and not LampEvening.awaits(main.world.data, p.day), "but knows it was the last")
	main._show_map(Config.MAP_SURFACE)
	check_eq(says.call(THREE | LampEvening.ALL_LIT, LampEvening.FROM + 40), "", "up again: nothing is left to do, and nothing said")
	main.net.local_ops.clear()
	main.net.client = null
	main.net.world = null
	main.net.day = null
	main.net.role = NetSession.Role.OFFLINE


## The oak village in the 3D view: the one lamp that was lit, number `i`, has a halo before its head; none has by night.
func _check_halos(main: Main, i: int) -> void:
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	var all: Array[Sprite3D] = view.road._halos
	check_eq(range(all.size()).filter(func(n: int) -> bool: return all[n].visible), [i], "the lit one alone has a halo")
	var head: Vector3 = view.solids.lifts[main.world.village.lamps()[i]]
	check(all.size() > i and is_equal_approx(all[i].position.distance_to(head), View3D.HALO_BEFORE) and head.y > 1.0, "at its head")
	var was: int = main.day_clock.ticks
	main.day_clock.set_ticks(LampEvening.UNTIL + 10)
	main._show_daylight()
	await await_frames(2)
	check(not all.any(func(h: Sprite3D) -> bool: return h.visible), "the night looks as ever")
	main.day_clock.set_ticks(was)
	view.free()


static func _said(main: Main) -> String:
	for t: String in main.hud._note_texts:
		if t.contains("마을의 등"):
			return t
	return ""
