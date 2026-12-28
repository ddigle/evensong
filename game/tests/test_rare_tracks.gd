extends "res://tests/base_test.gd"
## The tracks of a rare creature (RareTracks) and their picture (TracksView, Main.step_tracks).


func run() -> Array[String]:
	for kind: int in Village.Kind.size():
		for world_seed: int in [1, 2, 3]:
			_check_prints(kind, world_seed)
	_check_whose()
	_check_when()
	_check_none()
	await _check_shown()
	return failures


func _land(kind: int, world_seed: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.collection = Collection.new()
	d.rare_zone = RareZone.place(d, world_seed)
	return d


## They begin outside the light, as near it as there is ground for them, lead towards the zone, and end far from it.
func _check_prints(kind: int, world_seed: int) -> void:
	var d: WorldData = _land(kind, world_seed)
	var on: String = "village %d seed %d" % [kind, world_seed]
	var p: Array[RareTracks.Print] = RareTracks.prints(d, 2)
	check(p.size() >= RareTracks.LEAST and p.size() <= RareTracks.MOST, "%s: %d prints" % [on, p.size()])
	if p.is_empty():
		return
	var light: SafeZone = SafeZone.for_world(d)
	var to: Vector2 = d.rare_zone.center_px()
	var out: float = p[0].at.distance_to(light.center) - light.radius
	check(out > 0.0 and out <= RareTracks.OUT_PX + RareTracks.STEP_PX, "%s: just outside the light" % on)
	for q: RareTracks.Print in p:
		var c: Vector2i = Vector2i((q.at / Config.TILE).floor())
		check(d.blocked_grid()[c.y * d.size.x + c.x] == 0 and d.get_value(WorldData.Layer.VEGETATION, c) == 0 and not Village.covered(d, c), "%s: on open ground" % on)
		check(q.way.dot((to - q.at).normalized()) > 0.9, "%s: it points to the zone" % on)
	check(p[-1].at.distance_to(to) < p[0].at.distance_to(to), "%s: they lead there" % on)
	check(p[-1].at.distance_to(to) > d.rare_zone.radius_px() + 8.0 * Config.TILE, "%s: the way only, not the place" % on)
	var again: Array[RareTracks.Print] = RareTracks.prints(_land(kind, world_seed), 2)
	check(again.size() == p.size() and again[0].at == p[0].at, "%s: the same on every machine" % on)


func _check_whose() -> void:
	var d: WorldData = _land(Village.Kind.OAK, 1)
	var seen: Dictionary[StringName, bool] = {}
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


## In the game: an archer sees them in the morning, others do not; caught, they are gone.
func _check_shown() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main._ticks_run = 0
	main.day_clock.ticks = 600
	main.player.character.class_id = "archer"
	main.step_tracks()
	var v: TracksView = main.world.tracks
	check(v != null and v.visible and v.prints.size() >= RareTracks.LEAST, "an archer sees them")
	if v == null:
		return
	check(v.get_index() > main.world.ground.get_index() and v.get_index() < main.world.entities.get_index(), "on the ground, under the characters")
	main.player.character.class_id = "paladin"
	main.step_tracks()
	check(not v.visible, "no archer there: none")
	main.player.character.class_id = "archer"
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
