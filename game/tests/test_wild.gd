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
	_check_fields()
	_check_field_ends()
	_check_many_fields()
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


## Sparrows come down on ripe plots nobody is by, keep to them, fly up from whoever comes and when the last is picked, and take nothing.
func _check_fields() -> void:
	var d: WorldData = WorldData.new(Vector2i(80, 60))
	d.map_id = Config.MAP_SURFACE
	var plots: Array[Vector2i] = [Vector2i(40, 30), Vector2i(41, 30), Vector2i(42, 30), Vector2i(43, 30)]
	var ripe: int = Farming.Field.new(1, Farming.RIPE_STAGE, true).value()
	var middle: Vector2 = Vector2(plots[1] * Config.TILE)
	var clear: Weather = Weather.new()
	var nobody: Dictionary[int, Vector2] = {}
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 3
	w.setup(d, Ground3D.new())
	var ours: Callable = func(b: Wild3D.Beast) -> bool: return b.on_field
	var run_for: Callable = func(sec: float, who: Dictionary[int, Vector2], hour: float, sky: Weather) -> void:
		for i: int in ceili(sec / 0.05):
			w.follow(middle, VIEW, who, hour, sky, 0.05)
	for c: Vector2i in plots:
		d.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(1, Farming.RIPE_STAGE - 1).value())
	run_for.call(5.0, nobody, 0.0, clear)
	check(not w.beasts.any(ours), "nothing ripe: none")
	d.set_value(WorldData.Layer.VEGETATION, plots[0], ripe)
	d.set_value(WorldData.Layer.VEGETATION, plots[1], Farming.Field.new(2, Farming.RIPE_STAGE, false, true).value())
	d.set_value(WorldData.Layer.VEGETATION, plots[2], Farming.Field.new(1, Farming.RIPE_STAGE, false, false, true).value())
	run_for.call(3.0, nobody, 0.0, clear)
	check(not w.beasts.any(ours), "two ripe and one withered: too few")
	d.set_value(WorldData.Layer.VEGETATION, plots[2], ripe)
	run_for.call(3.0, {1: middle + Vector2(60.0, 0.0)} as Dictionary[int, Vector2], 0.0, clear)
	check(not w.beasts.any(ours), "somebody by it: they do not come")
	var before: PackedByteArray = d.layers[WorldData.Layer.VEGETATION].duplicate()
	run_for.call(1.1, nobody, 0.0, clear)
	var flock: Array[Wild3D.Beast] = w.beasts.filter(ours)
	check(flock.size() >= Wild3D.FLOCK[Wild3D.Kind.BIRD].x and flock.all(func(b: Wild3D.Beast) -> bool: return b.doing == Wild3D.Doing.LAND and b.up > 5.0), "they come down: %d" % flock.size())
	run_for.call(20.0, nobody, 0.0, clear)
	check(w.beasts.filter(ours).size() == flock.size(), "and stay")
	for b: Wild3D.Beast in flock:
		check(b.up == 0.0 and b.doing != Wild3D.Doing.LAND and plots.slice(0, 3).has(Vector2i((b.at / Config.TILE).floor())), "on the ripe plots: %s" % b.at)
	check(d.layers[WorldData.Layer.VEGETATION] == before, "they take nothing")
	run_for.call(0.1, {1: flock[0].at + Vector2(30.0, 0.0)} as Dictionary[int, Vector2], 0.0, clear)
	check(flock.all(func(b: Wild3D.Beast) -> bool: return b.doing == Wild3D.Doing.FLEE), "one comes near: all fly up")
	run_for.call(Wild3D.FIELD_AWAY - 5.0, nobody, 0.0, clear)
	check(not w.beasts.any(ours), "gone for a while")
	run_for.call(12.0, nobody, 0.0, clear)
	check(w.beasts.any(ours), "then back")
	run_for.call(6.0, nobody, 0.0, Weather.of(Weather.Kind.RAIN))
	check(not w.beasts.any(ours), "not in the rain")
	w._away.clear()
	run_for.call(3.0, nobody, 1.0, clear)
	check(not w.beasts.any(ours), "nor by night")
	run_for.call(6.0, nobody, 0.0, clear)
	check(w.beasts.any(ours), "in the morning they are there")
	for c: Vector2i in plots:
		d.set_value(WorldData.Layer.VEGETATION, c, 0)
	run_for.call(1.1, nobody, 0.0, clear)
	check(w.beasts.filter(ours).all(func(b: Wild3D.Beast) -> bool: return b.doing == Wild3D.Doing.FLEE), "all picked: off they go")
	w.free()


## A field is what lies side by side, however the squares cut it: one flock. Somebody at its end keeps it empty, and quiet; whose plot is picked goes to another.
func _check_field_ends() -> void:
	var ripe: int = Farming.Field.new(1, Farming.RIPE_STAGE, true).value()
	var clear: Weather = Weather.new()
	var long: Array[Vector2i] = []
	for x: int in range(52, 64):
		long.append_array([Vector2i(x, 40), Vector2i(x, 41)] as Array[Vector2i])
	for plots: Array[Vector2i] in [long, [Vector2i(50, 40), Vector2i(51, 40), Vector2i(52, 41), Vector2i(53, 41)] as Array[Vector2i]] as Array[Array]:
		var d: WorldData = WorldData.new(Vector2i(100, 80))
		d.map_id = Config.MAP_SURFACE
		for c: Vector2i in plots:
			d.set_value(WorldData.Layer.VEGETATION, c, ripe)
		check_eq(Wild3D.ripe_fields(d).size(), 1, "%d plots, one field" % plots.size())
		var w: Wild3D = Wild3D.new()
		w._rng.seed = 5
		w.setup(d, Ground3D.new())
		var ours: Callable = func(b: Wild3D.Beast) -> bool: return b.on_field
		for end: Vector2i in [plots[0], plots[plots.size() - 1]] as Array[Vector2i]:
			var stands: Dictionary[int, Vector2] = {1: Vector2(end * Config.TILE) + Vector2(8.0, 40.0)}
			var came: int = 0
			for i: int in 6000:
				w.follow(stands[1], VIEW, stands, 0.0, clear, 0.05)
				came += 1 if w.beasts.any(ours) else 0
			check_eq(came, 0, "somebody stands at %s: no sparrow comes, nor a sound" % end)
		var middle: Vector2 = Vector2(plots[plots.size() / 2] * Config.TILE)
		var most: int = 0
		var nobody: Dictionary[int, Vector2] = {}
		for i: int in 400:
			w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
			most = maxi(most, w.beasts.filter(ours).size())
		check(most >= Wild3D.FLOCK[Wild3D.Kind.BIRD].x and most <= Wild3D.FLOCK[Wild3D.Kind.BIRD].y, "nobody there: one flock (%d)" % most)
		d.set_value(WorldData.Layer.VEGETATION, plots[0], 0)
		for i: int in 60:
			w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
		check_eq(w.beasts.filter(ours).size(), most, "its first plot picked: still the one flock")
		var left: Vector2i = plots[plots.size() - 1]
		for c: Vector2i in plots:
			if c != left:
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
		var flock: Array[Wild3D.Beast] = w.beasts.filter(ours)
		var was: Dictionary[Wild3D.Beast, Vector2] = {}
		for b: Wild3D.Beast in flock:
			was[b] = b.at
		w._looked = -Wild3D.LOOK
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.01)
		check(flock.all(func(b: Wild3D.Beast) -> bool: return b.at.distance_to(was[b]) < 12.0), "no jump as they rise")
		for i: int in 60:
			w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
		check(w.beasts.filter(ours).size() == most and flock.all(func(b: Wild3D.Beast) -> bool:
			return b.doing != Wild3D.Doing.FLEE and b.up == 0.0 and Vector2i((b.at / Config.TILE).floor()) == left), "all but one picked: they sit on that")
		w.free()


## Many fields: two flocks at the most, on the nearest. Two that grow together keep theirs, in peace. Every plot of a field they were driven off stays empty a while.
func _check_many_fields() -> void:
	var ripe: int = Farming.Field.new(1, Farming.RIPE_STAGE, true).value()
	var clear: Weather = Weather.new()
	var nobody: Dictionary[int, Vector2] = {}
	var d: WorldData = WorldData.new(Vector2i(100, 80))
	d.map_id = Config.MAP_SURFACE
	for row: int in 6:
		for x: int in 5:
			d.set_value(WorldData.Layer.VEGETATION, Vector2i(48 + x, 30 + row * 2), ripe)
	check_eq(Wild3D.ripe_fields(d).size(), 6, "six rows with paths between")
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 7
	w.setup(d, Ground3D.new())
	var ours: Callable = func(b: Wild3D.Beast) -> bool: return b.on_field
	var middle: Vector2 = Vector2(50, 30) * Config.TILE
	for i: int in 200:
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
	var rows: Dictionary[int, bool] = {}
	for b: Wild3D.Beast in w.beasts.filter(ours):
		rows[int(b.at.y / Config.TILE)] = true
	check(rows.size() == 2 and rows.has(30) and rows.has(32), "two flocks, on the nearest: %s" % [rows.keys()])
	# the path between them sown and ripe: one field, two flocks, nobody flies up
	var many: int = w.beasts.filter(ours).size()
	var fled: int = w.fled
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(48, 31), ripe)
	for i: int in 100:
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
	check(w.fled == fled and w.beasts.filter(ours).size() == many, "grown together: they stay (%d fled)" % (w.fled - fled))  # no walker: no herd flees either
	w.free()
	# driven off, and then its first plots picked: what is left of it is left alone as well
	d = WorldData.new(Vector2i(100, 80))
	d.map_id = Config.MAP_SURFACE
	for x: int in 8:
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(48 + x, 30), ripe)
	w = Wild3D.new()
	w._rng.seed = 7
	w.setup(d, Ground3D.new())
	for i: int in 100:
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
	check(w.beasts.any(ours), "a flock")
	var on: Vector2 = Wild3D._perch(Vector2i(51, 30))
	for i: int in 10:
		w.follow(middle, VIEW, {1: on} as Dictionary[int, Vector2], 0.0, clear, 0.05)
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(48, 30), 0)
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(49, 30), 0)
	var came: int = 0
	for i: int in int((Wild3D.FIELD_AWAY - 8.0) / 0.05):
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05)
		came += 1 if i > 100 and w.beasts.any(ours) else 0
	check_eq(came, 0, "driven off: not back at once on what is left of it")
	w.free()
	# how near somebody may stand
	check(Wild3D.CLEAR_OF > Wild3D.SHY[Wild3D.Kind.BIRD] + 11.0, "who keeps them off stands farther than who scares them, wherever on a plot they sit")
	for off: float in [Wild3D.CLEAR_OF - 2.0, Wild3D.CLEAR_OF + 2.0] as Array[float]:
		w = Wild3D.new()
		w._rng.seed = 7
		w.setup(d, Ground3D.new())
		var up: int = 0
		var stands: Dictionary[int, Vector2] = {1: Wild3D._perch(Vector2i(55, 30)) + Vector2(off, 0.0)}
		for i: int in 200:
			w.follow(middle, VIEW, stands, 0.0, clear, 0.05)
			up += 1 if w.beasts.any(func(b: Wild3D.Beast) -> bool: return b.on_field and b.doing == Wild3D.Doing.FLEE) else 0
		check_eq(w.beasts.any(ours), off > Wild3D.CLEAR_OF, "somebody %d px from its end" % off)
		check_eq(up, 0, "and none of the field's flies up for him")
		w.free()
