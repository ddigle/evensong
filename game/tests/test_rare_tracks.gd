extends "res://tests/base_test.gd"
## The tracks of a rare creature (RareTracks) and their picture (TracksView, Main.step_tracks).


func run() -> Array[String]:
	for tier: int in Config.ALTAR_TIER_MAX + 1:
		var some: int = 0
		for kind: int in Village.Kind.size():
			for world_seed: int in [1, 2, 3]:
				some += 1 if _check_prints(kind, world_seed, tier) else 0
		check(some >= Village.Kind.size() * 3 - 1, "tier %d: all worlds but one at the most have them (%d)" % [tier, some])
	var without: Array[int] = []
	for world_seed: int in range(1, 31):
		if RareTracks.prints(_land(Village.Kind.NEAR, world_seed), 2).is_empty():
			without.append(world_seed)
	check(without.is_empty(), "the near village, thirty worlds: none without (%s)" % [without])
	check(not RareTracks.prints(_land(Village.Kind.OAK, 7), 2).is_empty(), "houses and water by the light: they begin farther out")
	_check_moved()
	_check_field()
	_check_whose()
	_check_told()
	_check_when()
	_check_none()
	await _check_shown()
	_check_fine()
	return failures


func _land(kind: int, world_seed: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.collection = Collection.new()
	d.rare_zone = RareZone.place(d, world_seed)
	return d


## They begin just outside the light, lead towards the zone, and end far from it. Returns whether there are any.
func _check_prints(kind: int, world_seed: int, tier: int) -> bool:
	var d: WorldData = _land(kind, world_seed)
	d.progress.altar_tier = tier
	for e: EditLog.WorldEdit in Village.raise_edits(d, tier):
		d.set_value(e.layer, e.cell, e.value)
	var on: String = "village %d seed %d tier %d" % [kind, world_seed, tier]
	var p: Array[RareTracks.Print] = RareTracks.prints(d, 2)
	if p.is_empty():
		return false
	check(p.size() >= RareTracks.LEAST and p.size() <= RareTracks.MOST, "%s: %d prints" % [on, p.size()])
	_check_place(d, p, on)
	var to: Vector2 = d.rare_zone.center_px()
	for q: RareTracks.Print in p:
		var c: Vector2i = Vector2i((q.at / Config.TILE).floor())
		check(d.blocked_grid()[c.y * d.size.x + c.x] == 0 and d.get_value(WorldData.Layer.VEGETATION, c) == 0 and not Village.covered(d, c), "%s: on open ground" % on)
		check(q.way.dot((to - q.at).normalized()) > 0.9, "%s: it points to the zone" % on)
	check(p[-1].at.distance_to(to) < p[0].at.distance_to(to), "%s: they lead there" % on)
	var again: Array[RareTracks.Print] = RareTracks.prints(d, 2)
	check(again.size() == p.size() and again[0].at == p[0].at, "%s: the same on every machine" % on)
	return true


## All of them within some seven tiles of the light, and none within eight of the zone.
func _check_place(d: WorldData, p: Array[RareTracks.Print], on: String) -> void:
	var light: SafeZone = SafeZone.for_world(d)
	for q: RareTracks.Print in p:
		var out: float = (q.at.distance_to(light.center) - light.radius) / Config.TILE
		check(out > 0.0 and out <= (4.0 if q == p[0] else 9.0), "%s: by the light (%.1f)" % [on, out])
		check(q.at.distance_to(d.rare_zone.center_px()) > d.rare_zone.radius_px() + 8.0 * Config.TILE, "%s: the way only, not the place" % on)


## The altar set down nearer and nearer to the zone: they stop short of it, and at last there are none.
func _check_moved() -> void:
	var d: WorldData = _land(Village.Kind.NONE, 1)
	var from: Vector2 = Vector2(d.altar_rect.position)
	var to: Vector2 = Vector2(d.rare_zone.center)
	var some: int = 0
	var last: int = 0
	for i: int in 20:
		d.altar_rect.position = Vector2i(from.lerp(to, i / 20.0))
		var p: Array[RareTracks.Print] = RareTracks.prints(d, 2)
		some += 1 if not p.is_empty() else 0
		last = p.size()
		_check_place(d, p, "the altar moved %d of 20 of the way" % i)
	var plain: WorldData = WorldData.new(Vector2i(100, 80))
	plain.map_id = Config.MAP_SURFACE
	plain.rare_zone = RareZone.new()
	plain.rare_zone.center = Vector2i(10, 10)
	var light: SafeZone = SafeZone.new()
	light.center = Vector2(60, 50) * Config.TILE
	light.radius = 6.0 * Config.TILE
	var edge: Vector2 = light.center + Vector2(light.radius + 4.0, 0.0)
	check(RareTracks._line(plain, light, edge, Vector2.LEFT).size() < 2 and RareTracks._line(plain, light, edge, Vector2.RIGHT).size() == RareTracks.MOST, "none in the light")
	check(some >= 4 and last == 0, "some on the way, none beside the zone: %d, %d" % [some, last])


func _check_field() -> void:
	var d: WorldData = _land(Village.Kind.NONE, 1)
	for q: RareTracks.Print in RareTracks.prints(d, 2):
		d.set_value(WorldData.Layer.FLOOR, Vector2i((q.at / Config.TILE).floor()), Terrain.SOIL)
	for q: RareTracks.Print in RareTracks.prints(d, 2):
		check(d.terrain_at(Vector2i((q.at / Config.TILE).floor())) != Terrain.SOIL, "none on a tilled field")


func _check_whose() -> void:
	var d: WorldData = _land(Village.Kind.OAK, 1)
	var seen: Dictionary[StringName, bool] = {}
	for day: int in 3:
		seen[RareTracks.kind_of(d, day)] = true
	check_eq(seen.keys(), [Config.CREATURE_STAND_IN], "before the altar's first tier: of who stands in for the others too")
	d.collection.register(&"take_lamp_fox")
	check(RareTracks.kind_of(d, 1) == Config.CREATURE_STAND_IN and not RareTracks.prints(d, 1).is_empty(), "taken too: there are more of it to go for")
	d.collection = Collection.new()
	d.progress.altar_tier = 1
	seen.clear()
	for day: int in 3:
		seen[RareTracks.kind_of(d, day)] = true
	check_eq(seen.size(), 3, "each kind in its turn")
	d.collection.register(&"take_lamp_fox")
	for day: int in 6:
		check(RareTracks.kind_of(d, day) != &"lamp_fox", "a kind the world holds leaves none")
	d.collection.register(&"take_silver_stag")
	d.collection.register(&"take_ash_owl")
	check(RareTracks.kind_of(d, 1).is_empty() and RareTracks.prints(d, 1).is_empty(), "all taken: none")
	for k: StringName in RareTracks.ENTRIES:
		var rare: bool = Config.CREATURES[k]["rare"]
		check(rare and not Collection.row_of(RareTracks.ENTRIES[k]).is_empty(), "%s is a rare one with an entry" % k)
		check(TracksView.PRINTS.has(k) and TracksView.SHIMMER.has(k), "%s has its print" % k)
		var east: Dictionary[Vector2i, bool] = TracksView.pressed_px(k, 0.0)
		var picture: int = "".join(PackedStringArray(TracksView.PRINTS[k])).count("#")
		var toes_east: Dictionary[Vector2i, bool] = {}  # the picture has them up: a quarter turn to the right
		var rows: PackedStringArray = PackedStringArray(TracksView.PRINTS[k])
		for y: int in rows.size():
			for x: int in rows[y].length():
				if rows[y][x] == "#":
					toes_east[Vector2i(rows.size() / 2 - y, x - rows[y].length() / 2)] = true
		check_eq(east.size() == toes_east.size() and east.keys().all(func(px: Vector2i) -> bool: return toes_east.has(px)), true,
			"%s: its toes point the way it went" % k)
		check(east.size() == picture and TracksView.pressed_px(k, 2.0).size() > picture * 3 / 4, "%s: the whole print, whichever way it goes" % k)


## The farmer's word on the kinds the altar's light brought (VillagerTalk.Visit.tells_of_new_rare): from the next morning on, once, till one is taken.
func _check_told() -> void:
	var d: WorldData = _land(Village.Kind.OAK, 1)
	var p: WorldProgress = d.progress
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(1, true, d)
	check_eq(visit.tells_of_new_rare(&"farmer", p), "", "tier 0: nothing new")
	p.altar_tier = 1
	check_eq(visit.tells_of_new_rare(&"farmer", p), "", "the day the altar went up: not yet")
	p.begin_day(2)
	check_eq(visit.tells_of_new_rare(&"smith", p), "", "the farmer's to say")
	var bag: Inventory = Inventory.new()
	check(visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).text != NamesKo.new_rare([&"silver_stag", &"ash_owl"]), "first what he asks for")
	check_eq(visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).text, "못 보던 발자국이 보여요. 은빛 사슴하고 재 올빼미 같아요. 아침에 따라가 보세요.", "then this")
	p.begin_day(3)
	check_eq(visit.tells_of_new_rare(&"farmer", p), "", "once, not every day")
	for about: bool in [true, false] as Array[bool]:  # who is no archer is not sent after what only an archer takes
		visit = VillagerTalk.Visit.new(1, true, d)
		visit.hunts = false
		visit.hunter_about = about
		var words: String = visit.tells_of_new_rare(&"farmer", p)
		check(words.contains("아처") and words.contains("알려 주세요") == about, "no archer himself, another is one %s: %s" % [about, words])
	visit = VillagerTalk.Visit.new(1, true, d)
	d.collection.register(&"take_ash_owl")
	check_eq(visit.tells_of_new_rare(&"farmer", p), "", "one of them taken: it is no news")


func _check_when() -> void:
	check_eq(RareTracks.plain(0), 1.0, "plain at daybreak")
	check(RareTracks.plain(RareTracks.LIE_TICKS - RareTracks.FADE_TICKS / 2) == 0.5, "they fade")
	check(RareTracks.plain(RareTracks.LIE_TICKS) == 0.0 and RareTracks.plain(Config.DAY_TICKS) == 0.0, "and are gone for the rest of the day")
	check(RareTracks.LIE_TICKS < Config.DAY_TICKS / 2, "before noon")


func _check_none() -> void:
	var d: WorldData = _land(Village.Kind.NONE, 1)
	d.rare_zone = null
	check(RareTracks.prints(d, 1).is_empty(), "no zone: none")
	d = _land(Village.Kind.NONE, 1)
	d.altar_rect = Rect2i()
	check(RareTracks.prints(d, 1).is_empty(), "the altar carried: none")
	d = _land(Village.Kind.NONE, 1)
	d.map_id = Config.MAP_DUNGEON
	check(RareTracks.prints(d, 1).is_empty(), "not below ground")


## In the game: everybody sees them in the morning; caught, they are gone, and with the map hidden.
## Through a camera of whole dots each print is a picture pressed into the ground where the flat game has it, the grass down round it; they go with the tracks.
func _check_fine() -> void:
	var src: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/04-env/fine-plants/prints_f01.png")
	check(FileAccess.get_md5(Prints3D.SHEET) == FileAccess.get_md5(src), "the picture is a byte copy of fine-plants")
	check_eq(Vector2i((load(Prints3D.SHEET) as Texture2D).get_size()), Vector2i(Prints3D.CELL * Prints3D.KINDS.size(), Prints3D.CELL), "a column for each kind")
	for k: StringName in RareTracks.ENTRIES:
		check(Prints3D.KINDS.has(k), "%s has one" % k)
	var v: TracksView = TracksView.new()
	var fine: Prints3D = Prints3D.new()
	add_node(fine)
	var ground: Ground3D = Ground3D.new()
	var flat: Flat3D = Flat3D.new()
	var line: Array[RareTracks.Print] = []
	for i: int in RareTracks.LEAST:
		var p: RareTracks.Print = RareTracks.Print.new()
		p.at = Vector2(100 + 11 * i, 100)
		p.way = Vector2.RIGHT
		line.append(p)
	v.show_prints(&"ash_owl", line, 0.5)
	fine.follow(v, ground, flat)
	check(fine.laid.is_empty() and not fine.visible and fine.under(16).is_empty(), "in every other look the flat game's are all there is")
	MapCam.use(MapCam.MA)
	fine.follow(v, ground, flat)
	check(fine.visible and fine.laid.size() == line.size(), "one for each print")
	for i: int in mini(fine.laid.size(), line.size()):
		var at: Vector3 = ground.at(line[i].at)
		check(Vector2(fine.laid[i].position.x - at.x, fine.laid[i].position.z - at.z).length() < 0.001, "where it is")
		check_eq(fine.laid[i].get_instance_shader_parameter(&"own"), Vector4(1.0, 0.0, 2.0, 0.5), "its way, its kind and how plain it is")
	check_eq(fine.under(16).size(), line.size(), "and the grass lies down for each")
	check_eq(fine.under(2).size(), 2, "as many as there is room for")
	v.show_prints(&"ash_owl", line, 0.0)
	fine.follow(v, ground, flat)
	check(not fine.visible and fine.under(16).is_empty(), "before noon they are gone")
	MapCam.use(MapCam.OLD)
	v.free()
	flat.free()


func _check_shown() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main._ticks_run = 0
	main.day_clock.ticks = 600
	main.player.character.class_id = "paladin"
	main.step_tracks()
	var v: TracksView = main.world.tracks
	check(v != null and v.visible and v.prints.size() >= RareTracks.LEAST, "a paladin sees them too")
	if v == null:
		return
	check(v.get_index() > main.world.ground.get_index() and v.get_index() < main.world.entities.get_index(), "on the ground, under the characters")
	main.world.visible = false
	main._ticks_run = 7
	main.step_tracks()
	check(not v.visible, "the map hidden: put away at once, no old ones as it comes back")
	main.world.visible = true
	main._ticks_run = 0
	main.step_tracks()
	check(v.visible, "again")
	main.day_clock.ticks = RareTracks.LIE_TICKS
	main.step_tracks()
	check(not v.visible, "gone before noon")
	main.day_clock.ticks = 600
	main.put_test_tracks(&"silver_stag")
	main.step_tracks()
	check(v.visible and v.kind == &"silver_stag", "the kind that is left")
	check(v.prints.any(func(p: RareTracks.Print) -> bool: return p.at.distance_to(main.player.sim_position) < 4.0 * Config.TILE), "he stands by them")
	main.world_collection().register(&"take_silver_stag")
	main.step_tracks()
	check(not v.visible, "taken: gone")
	main.queue_free()
	await await_frames(1)
