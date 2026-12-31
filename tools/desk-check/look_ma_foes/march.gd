extends "packs.gd"
## --look=ma: the heretics' procession on its way in the night. One after another they should turn at the same place, and look where they go.
## OUT/march_<1 | 2 | 3>_<a | b | c>.png


func _play() -> void:
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	a.spawning = true  # or no procession is stepped either
	a.spawn_timer = -100000  # and nobody else comes
	a.elite_rest = 0
	var by: Vector2 = a.procession.march_for_test(a, a.data.world_seed)
	print("FILM   they come by ", by, ", ", a.heretics.size())
	for part: int in 3:
		var midst: Vector2 = Vector2.ZERO
		for h: HereticSim in a.heretics:
			midst += h.pos / maxi(a.heretics.size(), 1)
		_main.player.teleport(midst + Vector2(MapCam.now.key(Vector2i(0, 1))).normalized() * 70.0)
		for h: HereticSim in a.heretics:  # he is not there for them
			h.cooldown = 600
		await _film("march_%d" % (part + 1), func() -> Dictionary: return _shown().heretics)
		await _wait(60)
