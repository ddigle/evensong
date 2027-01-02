extends "res://tests/base_test.gd"
## The night many stars fall (world/star_shower.gd): one clear night of a world's life, always the same; five on all sides of the altar, far from each other,
## a crystal each; found again after a load; told of by the farmer, as they fall and as they are taken.


func run() -> Array[String]:
	_check_night()
	_check_places()
	_check_landing()
	_check_start()
	_check_words()
	await _check_main()
	await _check_picture()
	return failures


func _check_night() -> void:
	var on: Dictionary[int, int] = {}
	for s: int in range(1, 101):
		var night: int = StarShower.night_of(s)
		on[night] = on.get(night, 0) + 1
		for n: int in StarShower.MANY:
			var t: int = StarShower.tick_of(n)
			var w: Weather = Weather.at(s, night, t)
			check(w.rain <= 0.0 and w.fog <= 0.0 and DayClock.phase_at(t - FallingStar.FALL_TICKS) == DayClock.Phase.NIGHT and DayClock.phase_at(t) == DayClock.Phase.NIGHT,
				"seed %d, star %d: a clear sky by night" % [s, n])
		var all: Dictionary[StringName, bool] = {}
		for n: int in Element.CRYSTALS.size():
			all[StarShower.crystal(s, n)] = true
		check_eq(all.size(), Element.CRYSTALS.size(), "seed %d: the first three are one of each element" % s)
	check(on.keys().all(func(d: int) -> bool: return d >= StarShower.FROM_DAY and d < StarShower.FROM_DAY + 10), "from the ninth night on, soon: %s" % on)
	check(StarShower.night_of(1) == StarShower.night_of(1), "asked twice")


func _check_places() -> void:
	for kind: Village.Kind in [Village.Kind.RIVER, Village.Kind.OAK] as Array[Village.Kind]:
		for s: int in [1, 2, 3]:
			var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, kind)
			var at: Array[Vector2i] = StarShower.spots(d)
			var zone: SafeZone = SafeZone.for_world(d)
			var sides: Dictionary[int, bool] = {}
			for c: Vector2i in at:
				check(FallingStar.is_open(d, c) and not zone.is_in_safe_zone(Villagers.feet(c)), "seed %d: free grass out of the light: %s" % [s, c])
				check(at.all(func(o: Vector2i) -> bool: return o == c or Vector2(o).distance_to(Vector2(c)) >= StarShower.APART), "far from each other: %s" % c)
				sides[posmod(roundi(Vector2(c - d.altar_rect.get_center()).angle() / (PI / 2.0)), 4)] = true
			check(sides.size() >= 3, "seed %d: on all sides: %s" % [s, at])
			check_eq(at, StarShower.spots(d), "the same when asked again")
			d.altar_rect = Rect2i()
			check(StarShower.spots(d).all(func(c: Vector2i) -> bool: return c.x < 0), "no altar, no place")


func _check_landing() -> void:
	var d: WorldData = SurfaceGen.generate(2)
	var night: int = StarShower.night_of(2)
	var first: int = StarShower.tick_of(0)
	var many: StarShower = StarShower.new()
	many.follow(d, night - 1, first)
	check(many.stars.is_empty(), "on no other day")
	var stands: Rect2i = d.altar_rect
	d.altar_rect = Rect2i()
	many.follow(d, night, first - FallingStar.FALL_TICKS + 1)
	check(many.stars.size() == StarShower.MANY and many.stars[0].at.x < 0, "while the altar is carried no place is looked for")
	d.altar_rect = stands
	many.follow(d, night, first - FallingStar.FALL_TICKS)
	check(many.stars[0].at.x < 0, "nor before the first is seen")
	var own: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), StarShower.crystal(2, 0), 1, ItemDB.Grade.NONE, StarShower.spots(d)[0] * Config.TILE + Vector2i(24, 8))
	d.drops[own.id] = own
	many.follow(d, night, first - FallingStar.FALL_TICKS + 1)
	check_eq(many.stars.map(func(s: FallingStar) -> Vector2i: return s.at), StarShower.spots(d), "then all of them")
	check(many.on(d, own.cell(), first - 1) == null, "a crystal that lay there before is no star")
	for n: int in StarShower.MANY:
		var t: int = StarShower.tick_of(n)
		check(many.landing(d, t - 1).is_empty() and many.landing(d, t + 1).is_empty(), "each in its own tick only")
		var put: Array[EditLog.WorldEdit] = many.landing(d, t)
		if check(put.size() == 1 and put[0].drop.count == 1 and put[0].drop.item == StarShower.crystal(2, n), "star %d: one crystal" % n):
			EditLog.apply_to_data(d, put[0])
		check_eq(many.left(d, t).size(), n + 1, "so many lie there")
		check_eq(many.is_over(t + 1), n == StarShower.MANY - 1, "over with the last")
	var end: int = StarShower.tick_of(StarShower.MANY - 1) + 10
	d.drops.erase(own.id)
	var at: Vector2i = many.stars[1].at
	var got: WorldItems.Outcome = WorldItems.pickup(d, Villagers.feet(at), "miner", Inventory.new(), at)
	for e: EditLog.WorldEdit in got.edits:
		EditLog.apply_to_data(d, e)
	check(got.ok() and many.stars[1].took(d, got) and many.on(d, at, end) == null and many.left(d, end).size() == StarShower.MANY - 1, "one taken: %s" % got.why)
	var again: StarShower = StarShower.new()  # the game loaded that night
	again.follow(d, night, end)
	check_eq(again.left(d, end), many.left(d, end), "the others are found again")
	var thrown: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), many.stars[1].item, 1, ItemDB.Grade.NONE, d.altar_rect.end * Config.TILE + Vector2i(24, 24))
	d.drops[thrown.id] = thrown
	check(again.on(d, thrown.cell(), end) == null, "and one's own crystal elsewhere is none of them")
	again.follow(d, night + 1, 10)
	check(again.stars.is_empty(), "over with the day")


## The first sets out where one sees it, on the side away from where it lands.
func _check_start() -> void:
	var view: Vector2 = Vector2(480, 270)
	for look: MapCam in [MapCam.OLD, MapCam.LAND] as Array[MapCam]:
		var pic: Vector2 = look.view_of(view)
		var me: Vector3 = Vector3(60.0, 0.5, 40.0)
		for way: Vector3 in [Vector3(20, 0, 0), Vector3(-14, 0, 14), Vector3(0, 0, -18), Vector3(0, 0, 18)] as Array[Vector3]:
			var from: Vector3 = Star3D.within(look, pic, me + way, me)
			check(is_equal_approx(from.y - me.y, Star3D.OVER), "as high as the others go over him")
			var eye: Vector3 = me + look.lift(pic.y) + look.back() * look.away(pic.y)
			var to: Vector3 = from - eye
			var ahead: Vector3 = Vector3(0.0, -sin(look.angle), -cos(look.angle))
			var half: float = tan(deg_to_rad(look.fov / 2.0)) * to.dot(ahead)
			var on: Vector2 = Vector2(to.x / (half * pic.x / pic.y), to.dot(Vector3(0.0, cos(look.angle), -sin(look.angle))) / half)
			check(absf(on.x) <= 0.71 and absf(on.y) <= 0.71, "in the picture: %s" % on)
			check(Vector2(on.x, -on.y).dot(Vector2(way.x, way.z)) < 0.0, "on the far side: %s for %s" % [on, way])


func _check_words() -> void:
	check_eq(NamesKo.shower_falls([Vector2(10, 0), Vector2(0, -10), Vector2(12, 1)]), "별이 쏟아집니다 · 동쪽, 북쪽", "each side once")
	check_eq(NamesKo.shower_left(3, Vector2(0, 9)), "떨어진 별이 3개 남았습니다 · 가까운 별은 남쪽", "how many, and the nearest")
	check_eq(NamesKo.shower_left(0, Vector2.INF), NamesKo.SHOWER_DONE, "none")
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(1)
	var p: WorldProgress = WorldProgress.new()
	p.day = 9
	check_eq(visit.tells_of_stars(&"farmer", p), "", "on another day nothing of it")
	visit.stars_tonight = true
	check_eq(visit.tells_of_stars(&"smith", p), "", "the farmer's to say")
	var bag: Inventory = Inventory.new()
	check(visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).text != NamesKo.SHOWER_TONIGHT, "first what he asks for")
	check_eq(visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).text, NamesKo.SHOWER_TONIGHT, "then this")
	check_eq(visit.tells_of_stars(&"farmer", p), "", "once")


## The whole game, played alone: the notes, the crystals and what the collection has of them; and no other star that night.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	main.day_clock.pinned = false
	main.put_test_shower(1)
	check_eq(main._star_day(d), -1, "the night's own star stays away")
	main.world_progress().day += 1
	check_eq(main._star_day(d), main.sky_day(), "the next night's does not")
	main.world_progress().day -= 1
	var clock: Callable = func(to: int) -> void:
		main.day_clock.set_ticks(to - 1)
		main.step_day()
		main._show_daylight()
	var falls: Array[String] = []
	for n: int in StarShower.MANY:
		clock.call(StarShower.tick_of(n) - FallingStar.FALL_TICKS + 1)
		falls.append(main.hud._note_texts[0])
		check(main.hud._note_until[0] - Time.get_ticks_msec() > StarShower.GAP * 1000 / Config.NET_TICK_RATE, "it stays till the next falls")
		clock.call(StarShower.tick_of(n))
	check(falls[0].begins_with("별이 쏟아집니다 · ") and falls[-1].count(",") > falls[0].count(","), "one note that grows: %s" % [falls])
	check_eq(Array(main.hud._note_texts).filter(func(t: String) -> bool: return t.begins_with("별이")).size(), 1, "only one of it")
	var ticks: int = StarShower.tick_of(StarShower.MANY - 1) + 1
	clock.call(ticks)
	var left: Array[Vector2i] = main.shower.left(d, ticks)
	check(left.size() == StarShower.MANY and main.hud._note_texts[0].contains("%d개" % StarShower.MANY), "all down: %s" % main.hud._note_texts[0])
	check(not main.world_collection().has(&"star_found"), "none found yet")
	for i: int in left.size():
		main.player.teleport(Arena.spawn_feet(left[i] + Vector2i(0, 1)))
		main.player.aim_sector = Aim.Sector.NORTH
		check(main.pick_up() and main._star_on(d, left[i]) == null, "taken by F: %s" % left[i])
		ticks += 1
		clock.call(ticks)
		var says: String = main.hud._note_texts[0]
		check(says == NamesKo.SHOWER_DONE if i == left.size() - 1 else says.contains("%d개" % (left.size() - 1 - i)), "%d taken: %s" % [i + 1, says])
	check(main.world_collection().has(&"star_found"), "the collection has it")
	clock.call(ticks + 50)
	check_eq(Array(main.hud._note_texts).count(NamesKo.SHOWER_DONE), 1, "and that is all")
	main.visit = VillagerTalk.Visit.new(d.world_seed, true, d)
	main.day_clock.set_ticks(100)
	main._feast_wait = 0
	main.step_folk()
	check(main.visit.stars_tonight, "in that day's morning the farmer has a word for it")
	main.world_progress().day += 1
	main._feast_wait = 0
	main.step_folk()
	check(not main.visit.stars_tonight, "not on the next")
	await _check_told(main)
	await _check_guest(main)


## Told of again that evening: once, below too, after a fight; and the row under the line till the first falls, but the village's lamps come before it.
func _check_told(main: Main) -> void:
	var night: int = StarShower.night_of(main.world.data.world_seed)
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	var first: int = StarShower.tick_of(0) - FallingStar.FALL_TICKS
	var last: int = StarShower.tick_of(StarShower.MANY - 1) - FallingStar.FALL_TICKS
	var at: Callable = func(day: int, t: int) -> void:
		main.world_progress().day = day
		main.day_clock.set_ticks(t)
		main._show_daylight()
	var said: Callable = func() -> Array:  # what is said of it once he may read
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		for i: int in main.hud._kept_back.size():
			main.hud.say_kept_back()
			main.hud._note_until.fill(0)
			var is_it: bool = Array(main.hud._note_texts).any(func(x: String) -> bool: return x == NamesKo.SHOWER_SOON or x == NamesKo.SHOWER_NOW)
			if is_it:
				return [main.hud._note_texts[0]]
			main.hud._note_texts.clear()
			main.hud._note_until.clear()
		return []
	var row: Callable = func() -> String: return main._village_says()[0]
	var calls: StringName = main._village_calls
	var hour: int = main.day_clock.ticks
	main._village_calls = &""
	main.hud.fighting = false
	for day: int in [night - 1, night + 1]:
		for t: int in [dusk, first, last]:
			main._shower_said = -1
			at.call(day, t)
			check_eq([said.call(), row.call() == NamesKo.HINT_SHOWER], [[], false], "day %d of a world with its night on %d, %d: nothing" % [day, night, t])
	at.call(night, dusk - 1)
	check_eq([said.call(), row.call() == NamesKo.HINT_SHOWER], [[], false], "by day: the farmer's word only")
	at.call(night, dusk)
	main.hud.fighting = true
	check_eq([said.call(), main.hud.keeps(main._shower_words)], [[], true], "in a fight it waits")
	main.hud.fighting = false
	check_eq(said.call(), [NamesKo.SHOWER_SOON], "then he is told")
	at.call(night, dusk + 100)
	check_eq(said.call(), [], "once")
	check_eq(row.call(), NamesKo.HINT_SHOWER, "and the row has it")
	main._village_calls = VillagerTalk.Visit.LAMPS
	check_eq(row.call(), NamesKo.HINT_LAMPS, "after the lamps")
	main._village_calls = &"farmer"
	at.call(night, first)
	check_eq(row.call(), NamesKo.HINT_SHOWER, "before a request, till the first is seen")
	at.call(night, first + 1)
	check_eq(row.call(), Main.asks_row(&"farmer"), "then no more")
	main._village_calls = calls
	main._show_map(Config.MAP_DUNGEON)
	main._shower_said = -1
	at.call(night, dusk)
	check_eq(said.call(), [NamesKo.SHOWER_SOON], "below he is told too")
	main._shower_said = -1
	at.call(night, dusk)
	main.hud.fighting = true
	at.call(night, last)
	main.hud.fighting = false
	check_eq(said.call(), [NamesKo.SHOWER_NOW], "out of a long fight, they still fall")
	main._shower_said = -1
	at.call(night, dusk)
	at.call(night, last + 1)
	check_eq(said.call(), [], "all seen: no word of it")
	main._show_map(Config.MAP_SURFACE)
	main._shower_said = -1
	at.call(night, first + 1)
	check_eq(said.call(), [], "up here the first tells of itself")
	main.hud._kept_back.clear()
	at.call(night, hour)


## The same machine as a session's guest: he works the night out for himself, is told as one alone is, and what falls while he is below is no news to him.
## The host's side: tests/test_net_stars.gd.
func _check_guest(main: Main) -> void:
	var d: WorldData = main.world.data
	main.net.role = NetSession.Role.CLIENT
	main.net.world = main.world
	main.net.day = main.day_clock
	main.net.client = SessionClient.new(main.net)
	main.net.client.hour = NetProtocol.WorldState.new()
	main.world_progress().day = StarShower.night_of(d.world_seed)
	main._feast_wait = 0
	main.step_folk()
	check(main.visit.stars_tonight, "the farmer has a word for it to a guest too")
	main.step_beasts()
	check_eq(main.beasts.lead_day, StarShower.night_of(d.world_seed), "and his fox leads, his owl watches")
	main.shower.forget()
	var first: String = _says_at(main, StarShower.tick_of(0) - 50)
	check(main.shower.stars.size() == StarShower.MANY and first.begins_with("별이 쏟아집니다 · "), "the first falls: %s" % first)
	main._show_map(Config.MAP_DUNGEON)
	check(_says_at(main, StarShower.tick_of(1) - 50) == "" and main.shower.stars.is_empty(), "below: nothing")
	main._show_map(Config.MAP_SURFACE)
	var third: String = _says_at(main, StarShower.tick_of(2) - 50)
	check(third.begins_with("별이 쏟아집니다 · ") and not third.contains(","), "up again: told of the one that falls now: %s" % third)
	for n: int in 4:  # the last is on its way to him yet
		var e: EditLog.WorldEdit = EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), StarShower.crystal(d.world_seed, n), 1, ItemDB.Grade.NONE,
			main.shower.stars[n].at * Config.TILE + Vector2i(8, 8)))
		EditLog.apply_to_data(d, e)
	var end: int = StarShower.tick_of(StarShower.MANY - 1)
	check(not _says_at(main, end + 5).contains("남았습니다"), "the last has just landed there: no count yet")
	check(_says_at(main, end + FallingStar.LATE + 1).contains("4개"), "then so many as there are")
	main.net.client = null
	main.net.world = null
	main.net.day = null
	main.net.role = NetSession.Role.OFFLINE


## What the notes of `main` say of stars as its clock comes to `t`.
static func _says_at(main: Main, t: int) -> String:
	main.day_clock.set_ticks(t)
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._show_daylight()
	return "\n".join(Array(main.hud._note_texts).filter(func(x: String) -> bool: return x.contains("별")))


## Its picture: five of them, each seen to land; gone with the map as he goes below, and there again as he comes up.
func _check_picture() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.day_clock.pinned = false
	main.put_test_shower(1)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	if not check(View3D.live == view and view.shower.is_empty(), "drawn; none yet"):
		return
	var clock: Callable = func(to: int) -> void:
		main.day_clock.set_ticks(to - 1)
		main.step_day()
		main._show_daylight()
	for n: int in StarShower.MANY:
		for back: int in [FallingStar.FALL_TICKS - 1, 100, 0]:
			clock.call(StarShower.tick_of(n) - back)
			await await_frames(2)
			check(view.shower.size() == StarShower.MANY and view.shower[n]._trail.visible == (back > 0) and view.shower[n]._beam.visible == (back == 0),
				"star %d, %d ticks before it lands" % [n, back])
		check_eq(view.shower[n].landed, 1, "star %d lands" % n)
	main.travel(Config.MAP_DUNGEON)
	await await_frames(4)
	main.travel(Config.MAP_SURFACE)
	await await_frames(4)
	check(view.shower.size() == StarShower.MANY and view.shower.all(func(s: Star3D) -> bool: return is_instance_valid(s) and s._beam.visible), "he went below and came up: their beams stand")
	main.queue_free()
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE
