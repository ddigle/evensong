extends "res://tests/base_test.gd"
## The river village's water (SfxScene.water_at, VillageLand.to_stream and to_fall): heard where the water tiles of a new world run and fall, still at the
## pond and at the altar, and in no other village.


func run() -> Array[String]:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.RIVER)
	var land: VillageLand = Village.layout_of(d).land
	var corner: Vector2i = Village.origin_of(d)
	var seen: Dictionary[String, int] = {"stream": 0, "pond": 0}
	var loudest: Vector2 = Vector2(-1.0, 0.0)
	var where: Vector2 = Vector2.ZERO
	for y: int in Village.rect(d).size.y:
		for x: int in Village.rect(d).size.x:
			var c: Vector2i = corner + Vector2i(x, y)
			if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_VILLAGE_WATER:
				continue
			var at: Vector2 = SfxEars.centre(c)
			var p: Vector2 = Vector2(x, y) - land.middle  # tiles from the altar's middle
			var heard: Vector2 = SfxScene.water_at(d, at)
			if p.y > -12.5 and p.y < 9.5:
				seen["stream"] += 1
				check(heard.x > 0.9, "the water at %s runs: %.2f" % [p, heard.x])
			elif p.distance_to(Vector2(land.pools[2].x, land.pools[2].y)) > 4.0 and p.y > 11.0 and p.x < -10.0:
				seen["pond"] += 1
				check(heard.x < 0.75 and heard.y == 0.0, "the pond's far side at %s is stiller: %s" % [p, heard])
			if heard.y > loudest.x:
				loudest = Vector2(heard.y, 0.0)
				where = p
	check(seen["stream"] > 40 and seen["pond"] > 2, "water of both kinds: %s" % [seen])
	check(loudest.x == 1.0 and absf(where.y - land.split) < 2.5, "the fall is whole at its foot: %s at %s" % [loudest.x, where])
	var altar: Vector2 = SfxScene.water_at(d, d.altar_center_px())
	check(altar.x < 0.02 and altar.y < 0.02, "both are gone at the altar: %s" % altar)
	check(SfxScene.water_at(d, Arena.spawn_feet(d.altar_rect.position + Vector2i(-4, 1))).x > altar.x + 0.1, "nearer the stream it is louder")
	for kind: int in [Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR]:
		var old: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, kind)
		var most: Vector2 = Vector2.ZERO
		for i: int in old.size.x * old.size.y:
			most = most.max(SfxScene.water_at(old, SfxEars.centre(Vector2i(i % old.size.x, i / old.size.x))))
		check_eq(most, Vector2.ZERO, "village %d: no water is heard" % kind)
	await _check_main()
	return failures


## In the game: a loop comes up beside the stream, goes at the altar and below, and never is there in an old village.
func _check_main() -> void:
	for kind: int in [Village.Kind.RIVER, Village.Kind.NEAR]:
		Village.new_kind = kind
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
		add_node(main)
		await await_frames(3)
		Village.new_kind = Village.Kind.NONE
		main.set_physics_process(false)
		var scene: SfxScene = main.get_node(^"SfxScene") as SfxScene
		var d: WorldData = main.world.data
		check_eq(Village.kind_of(d), kind, "the village asked for")
		var river: bool = kind == Village.Kind.RIVER
		var altar: Vector2 = main.player.position
		main.player.position = Vector2(Village.origin_of(d) * Config.TILE) + (Vector2(22.0, 16.5) + Vector2(0.5, 0.5)) * Config.TILE if river else altar
		for i: int in 120:
			scene._physics_process(1.0 / 60.0)
		check_eq(scene.loops.has(&"stream") and scene.loops.has(&"fall"), river, "village %d: heard beside the fall" % kind)
		if river:
			check(absf(scene.loops[&"fall"].volume_db - SfxScene.LOOP_DB[&"fall"]) < 0.5, "the fall whole: %.1f dB" % scene.loops[&"fall"].volume_db)
			main.current_map = Config.MAP_DUNGEON
			for i: int in 120:
				scene._physics_process(1.0 / 60.0)
			check(not scene.loops.has(&"stream") and not scene.loops.has(&"fall"), "below neither is heard")
			main.current_map = Config.MAP_SURFACE
		main.queue_free()
		await await_frames(2)
