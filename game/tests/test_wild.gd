extends "res://tests/base_test.gd"
## The surface's wild animals (view3d/wild3d.gd): a herd's home is the same every time and out in the grass, deer and rabbits keep off the altar's light;
## they stand about, run from whoever comes near, all of a herd, and are gone for a while; birds sleep at night.


const VIEW: Vector2 = Vector2(480.0, 270.0)


func run() -> Array[String]:
	var d: WorldData = SurfaceGen.generate(1)
	var zone: SafeZone = SafeZone.for_world(d)
	var herds: Array[Array] = []
	var kinds: Dictionary[int, int] = {}
	for y: int in ceili(d.size.y / float(Wild3D.SQUARE)):
		for x: int in ceili(d.size.x / float(Wild3D.SQUARE)):
			var h: Array[Variant] = Wild3D.herd(d, zone, Vector2i(x, y))
			check_eq(h, Wild3D.herd(d, zone, Vector2i(x, y)), "the same herd every time")
			if h.is_empty():
				continue
			herds.append(h)
			var kind: int = h[0]
			var c: Vector2i = h[2]
			kinds[kind] = kinds.get(kind, 0) + 1
			check(d.in_bounds(c) and DecorView.free_grass(d, c), "at home in the grass: %s" % c)
			if kind != Wild3D.Kind.BIRD:
				check(not zone.is_in_safe_zone(Vector2(c * Config.TILE)), "out of the light: %s" % c)
	check(kinds.size() == 3 and herds.size() > 8, "all three kinds live there: %s" % kinds)
	for h: Array in herds:
		_check_herd(d, h)
	_check_walk(d)
	return failures


func _check_herd(d: WorldData, h: Array) -> void:
	var kind: int = h[0]
	var c: Vector2i = h[2]
	var home: Vector2 = Vector2(c * Config.TILE)
	var ground: Ground3D = Ground3D.new()
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 1
	w.setup(d, ground)
	var nobody: Dictionary[int, Vector2] = {}
	var clear: Weather = Weather.new()
	var mine: Callable = func(b: Wild3D.Beast) -> bool: return b.herd == c / Wild3D.SQUARE
	w.follow(home, VIEW, nobody, 1.0, clear, 0.016)
	check_eq(w.beasts.any(mine), kind != Wild3D.Kind.BIRD, "out by night, but for the birds")
	w.free()
	w = Wild3D.new()
	w._rng.seed = 1
	w.setup(d, ground)
	for i: int in 200:
		w.follow(home, VIEW, nobody, 0.0, clear, 0.05)
	var many: int = w.beasts.filter(mine).size()
	check_eq(many, h[1], "all of the herd stay about")
	for b: Wild3D.Beast in w.beasts.filter(mine):
		check(b.at.distance_to(home) < 90.0 and b.doing != Wild3D.Doing.FLEE and b.there == 1.0, "near home, at rest (%s)" % b.at)
	var one: Wild3D.Beast = w.beasts.filter(mine)[0]
	var hunter: Dictionary[int, Vector2] = {1: one.at + Vector2(20.0, 0.0)}
	w.follow(home, VIEW, hunter, 0.0, clear, 0.05)
	w.follow(home, VIEW, hunter, 0.0, clear, 0.05)
	for b: Wild3D.Beast in w.beasts.filter(mine):
		check_eq(b.doing, Wild3D.Doing.FLEE, "all of them run")
	for i: int in 100:
		w.follow(home, VIEW, hunter, 0.0, clear, 0.05)
		for b: Wild3D.Beast in w.beasts:
			if b.kind != Wild3D.Kind.BIRD and not check(d.blocked_grid()[int(b.at.y / 16.0) * d.size.x + int(b.at.x / 16.0)] == 0, "round what stands in the way"):
				break
	check(not w.beasts.any(mine), "then they are gone")
	w.follow(home, VIEW, nobody, 0.0, clear, 0.05)
	check(not w.beasts.any(mine), "and stay away for a while")
	if kind == Wild3D.Kind.BIRD:  # out as the night comes
		w._now = 0.0
		w._away.clear()
		w.follow(home, VIEW, nobody, 0.0, clear, 0.05)
		check(w.beasts.any(mine), "back again")
		for i: int in 100:
			w.follow(home, VIEW, nobody, 1.0, clear, 0.05)
		check(not w.beasts.any(mine), "asleep by night")
	w.free()


## On a walk across the map nobody comes up in the picture, and nobody is made and forgotten again and again.
func _check_walk(d: WorldData) -> void:
	var clear: Weather = Weather.new()
	var nobody: Dictionary[int, Vector2] = {}
	for view: Vector2 in [VIEW, Vector2(683.0, 384.0)] as Array[Vector2]:
		var w: Wild3D = Wild3D.new()
		w._rng.seed = 1
		w.setup(d, Ground3D.new())
		var known: Dictionary[int, bool] = {}
		var made: int = 0
		var popped: int = 0
		var seen: float = view.length() * 0.5 * Wild3D.SHOWS
		for i: int in 900:
			var at: Vector2 = Vector2(500.0 + i * 1.2, 760.0)
			w.follow(at, view, nobody, 0.0, clear, 1.0 / 60.0)
			for b: Wild3D.Beast in w.beasts:
				if not known.has(b.get_instance_id()):
					known[b.get_instance_id()] = true
					made += 1
					popped += 1 if i > 200 and b.at.distance_to(at) < seen else 0
		check(popped == 0, "nobody comes up in sight (%d)" % popped)
		check(made < 150, "each is made once (%d)" % made)
		var before: int = made
		for i: int in 120:
			w.follow(Vector2(1580.0, 760.0), view, nobody, 0.0, clear, 1.0 / 60.0)
			for b: Wild3D.Beast in w.beasts:
				if not known.has(b.get_instance_id()):
					known[b.get_instance_id()] = true
					made += 1
		check(made - before < 12, "standing still, no new ones all the time (%d)" % (made - before))
		w.free()
