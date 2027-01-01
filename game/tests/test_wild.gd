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
	_check_give_way()
	_check_beside_picture()
	_check_fine()
	_check_houses()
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
	w.follow(home, VIEW, nobody, 1.0, clear, 0.016, MapCam.now.corners(VIEW))
	check_eq(w.beasts.any(mine), kind != Wild3D.Kind.BIRD, "out by night, but for the birds")
	w.free()
	w = Wild3D.new()
	w._rng.seed = 1
	w.setup(d, ground)
	for i: int in 200:
		w.follow(home, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	var many: int = w.beasts.filter(mine).size()
	check_eq(many, h[1], "all of the herd stay about")
	for b: Wild3D.Beast in w.beasts.filter(mine):
		check(b.at.distance_to(home) < 90.0 and b.doing != Wild3D.Doing.FLEE and b.there == 1.0, "near home, at rest (%s)" % b.at)
	var one: Wild3D.Beast = w.beasts.filter(mine)[0]
	var hunter: Dictionary[int, Vector2] = {1: one.at + Vector2(20.0, 0.0)}
	w.follow(home, VIEW, hunter, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	w.follow(home, VIEW, hunter, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	for b: Wild3D.Beast in w.beasts.filter(mine):
		check_eq(b.doing, Wild3D.Doing.FLEE, "all of them run")
	for i: int in 100:
		w.follow(home, VIEW, hunter, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
		for b: Wild3D.Beast in w.beasts:
			if b.kind != Wild3D.Kind.BIRD and not check(d.blocked_grid()[int(b.at.y / 16.0) * d.size.x + int(b.at.x / 16.0)] == 0, "round what stands in the way"):
				break
	check(not w.beasts.any(mine), "then they are gone")
	w.follow(home, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	check(not w.beasts.any(mine), "and stay away for a while")
	if kind == Wild3D.Kind.BIRD:  # out as the night comes
		w._now = 0.0
		w._away.clear()
		w.follow(home, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
		check(w.beasts.any(mine), "back again")
		for i: int in 100:
			w.follow(home, VIEW, nobody, 1.0, clear, 0.05, MapCam.now.corners(VIEW))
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
			w.follow(at, view, nobody, 0.0, clear, 1.0 / 60.0, MapCam.now.corners(view))
			for b: Wild3D.Beast in w.beasts:
				if not known.has(b.get_instance_id()):
					known[b.get_instance_id()] = true
					made += 1
					popped += 1 if i > 200 and b.at.distance_to(at) < seen else 0
		check(popped == 0, "nobody comes up in sight (%d)" % popped)
		check(made < 150, "each is made once (%d)" % made)
		var before: int = made
		for i: int in 120:
			w.follow(Vector2(1580.0, 760.0), view, nobody, 0.0, clear, 1.0 / 60.0, MapCam.now.corners(view))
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
			w.follow(middle, VIEW, who, hour, sky, 0.05, MapCam.now.corners(VIEW))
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
				w.follow(stands[1], VIEW, stands, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
				came += 1 if w.beasts.any(ours) else 0
			check_eq(came, 0, "somebody stands at %s: no sparrow comes, nor a sound" % end)
		var middle: Vector2 = Vector2(plots[plots.size() / 2] * Config.TILE)
		var most: int = 0
		var nobody: Dictionary[int, Vector2] = {}
		for i: int in 400:
			w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
			most = maxi(most, w.beasts.filter(ours).size())
		check(most >= Wild3D.FLOCK[Wild3D.Kind.BIRD].x and most <= Wild3D.FLOCK[Wild3D.Kind.BIRD].y, "nobody there: one flock (%d)" % most)
		d.set_value(WorldData.Layer.VEGETATION, plots[0], 0)
		for i: int in 60:
			w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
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
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.01, MapCam.now.corners(VIEW))
		check(flock.all(func(b: Wild3D.Beast) -> bool: return b.at.distance_to(was[b]) < 12.0), "no jump as they rise")
		for i: int in 60:
			w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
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
	var middle: Vector2 = Vector2(50, 40) * Config.TILE  # by the last of them
	for i: int in 200:
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	var rows: Dictionary[int, bool] = {}
	for b: Wild3D.Beast in w.beasts.filter(ours):
		rows[int(b.at.y / Config.TILE)] = true
	check(rows.size() == 2 and rows.has(40) and rows.has(38), "two flocks, on the nearest: %s" % [rows.keys()])
	# the path between them sown and ripe: one field, two flocks, nobody flies up
	var many: int = w.beasts.filter(ours).size()
	var fled: int = w.fled
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(48, 39), ripe)
	for i: int in 100:
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	check(w.fled == fled and w.beasts.filter(ours).size() == many, "grown together: they stay (%d fled)" % (w.fled - fled))  # no walker: no herd flees either
	w.free()
	middle = Vector2(50, 30) * Config.TILE
	# driven off, and then its first plots picked: what is left of it is left alone as well
	d = WorldData.new(Vector2i(100, 80))
	d.map_id = Config.MAP_SURFACE
	for x: int in 8:
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(48 + x, 30), ripe)
	w = Wild3D.new()
	w._rng.seed = 7
	w.setup(d, Ground3D.new())
	for i: int in 100:
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	check(w.beasts.any(ours), "a flock")
	var on: Vector2 = Wild3D._perch(Vector2i(51, 30))
	for i: int in 10:
		w.follow(middle, VIEW, {1: on} as Dictionary[int, Vector2], 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(48, 30), 0)
	d.set_value(WorldData.Layer.VEGETATION, Vector2i(49, 30), 0)
	var came: int = 0
	for i: int in int((Wild3D.FIELD_AWAY - 8.0) / 0.05):
		w.follow(middle, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
		came += 1 if i > 100 and w.beasts.any(ours) else 0
	check_eq(came, 0, "driven off: not back at once on what is left of it")
	w.free()
	middle = Vector2(50, 30) * Config.TILE
	# how near somebody may stand
	check(Wild3D.CLEAR_OF > Wild3D.SHY[Wild3D.Kind.BIRD] + 11.0, "who keeps them off stands farther than who scares them, wherever on a plot they sit")
	for off: float in [Wild3D.CLEAR_OF - 2.0, Wild3D.CLEAR_OF + 2.0] as Array[float]:
		w = Wild3D.new()
		w._rng.seed = 7
		w.setup(d, Ground3D.new())
		var up: int = 0
		var stands: Dictionary[int, Vector2] = {1: Wild3D._perch(Vector2i(55, 30)) + Vector2(off, 0.0)}
		for i: int in 200:
			w.follow(middle, VIEW, stands, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
			up += 1 if w.beasts.any(func(b: Wild3D.Beast) -> bool: return b.on_field and b.doing == Wild3D.Doing.FLEE) else 0
		check_eq(w.beasts.any(ours), off > Wild3D.CLEAR_OF, "somebody %d px from its end" % off)
		check_eq(up, 0, "and none of the field's flies up for him")
		w.free()


## Two flocks out of the picture give way to the fields that are seen, silently; those that come are never made in sight, and nobody comes and goes for nothing.
func _check_give_way() -> void:
	var ripe: int = Farming.Field.new(1, Farming.RIPE_STAGE, true).value()
	var clear: Weather = Weather.new()
	var nobody: Dictionary[int, Vector2] = {}
	var d: WorldData = WorldData.new(Vector2i(160, 80))
	d.map_id = Config.MAP_SURFACE
	for x: int in [30, 34, 60, 64, 68] as Array[int]:
		for i: int in 3:
			d.set_value(WorldData.Layer.VEGETATION, Vector2i(x + i, 40), ripe)
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 11
	w.setup(d, Ground3D.new())
	var ours: Callable = func(b: Wild3D.Beast) -> bool: return b.on_field
	var seen: float = VIEW.length() * 0.5 * Wild3D.SHOWS
	var known: Dictionary[int, bool] = {}
	var walk: Array[Vector2] = [Vector2(33, 40) * Config.TILE]  # where he is; in an array, as a lambda keeps no change to a local
	var n_of: Dictionary[String, int] = {"popped": 0, "jumps": 0, "made": 0}
	var was: Dictionary[int, Vector2] = {}
	var go: Callable = func(to: Vector2, sec: float) -> void:
		var from: Vector2 = walk[0]
		var n: int = ceili(sec / 0.05)
		for i: int in n:
			var at: Vector2 = from.lerp(to, float(i + 1) / n)
			walk[0] = at
			w.follow(at, VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
			for b: Wild3D.Beast in w.beasts.filter(ours):
				var id: int = b.get_instance_id()
				if not known.has(id):
					known[id] = true
					n_of["made"] += 1
					n_of["popped"] += 1 if w._now > 3.0 and _in_picture(b, at, VIEW) else 0
				elif b.at.distance_to(was[id]) > 14.0:
					n_of["jumps"] += 1
				was[id] = b.at
	var on: Callable = func() -> Array[int]:
		var out: Array[int] = []
		for b: Wild3D.Beast in w.beasts.filter(ours):
			var x: int = int(b.home.x / Config.TILE) / 2 * 2
			if not out.has(x):
				out.append(x)
		return out
	go.call(walk[0], 10.0)
	check(w.beasts.filter(ours).all(func(b: Wild3D.Beast) -> bool: return b.home.x < 40 * 16.0) and w._held.size() == 2, "two flocks on the two fields by him: %s" % [on.call()])
	var middle: Vector2 = Vector2(65, 40) * Config.TILE
	check(Vector2(37, 40).distance_to(Vector2(65, 40)) * 16.0 > seen + Wild3D.UNSEEN, "from there the first fields are out of the picture")
	check(Vector2(37, 40).distance_to(Vector2(65, 40)) * 16.0 < seen + Wild3D.FORGET, "but not so far that they are forgotten")
	go.call(middle, 5.0)
	go.call(middle, 12.0)
	check(w._held.size() == 2 and w.beasts.filter(ours).all(func(b: Wild3D.Beast) -> bool: return b.home.x >= 60 * 16.0), "two on those he sees now: %s" % [on.call()])
	check(w.beasts.filter(ours).any(func(b: Wild3D.Beast) -> bool: return int(b.home.x / Config.TILE) in [64, 65, 66]), "one of them in the middle: %s" % [on.call()])
	check_eq(w.fled, 0, "and none flew up for it")
	check_eq(n_of["popped"], 0, "none was made in sight")
	check_eq(n_of["jumps"], 0, "they fly in and jump nowhere")
	var before: int = n_of["made"]
	go.call(middle, 60.0)
	check(n_of["made"] == before and w.fled == 0, "he stands there: nobody comes or goes")
	go.call(middle + Vector2(4.0 * Config.TILE, 0.0), 1.0)
	go.call(walk[0], 5.0)
	go.call(middle, 1.0)
	go.call(middle, 5.0)
	check(n_of["made"] == before, "a few steps to and fro, another field nearer for a while: who is seen stays")
	# plots picked under those who are still coming in
	var one: Vector2i = w._held.keys()[0]
	w._drop(one)
	w._looked = w._now - Wild3D.LOOK
	go.call(middle, 0.05)
	var coming: Array[Wild3D.Beast] = w.beasts.filter(func(b: Wild3D.Beast) -> bool: return b.on_field and b.doing == Wild3D.Doing.LAND and b.wait > Wild3D.LAND_SEC)
	check(not coming.is_empty() and coming.all(func(b: Wild3D.Beast) -> bool: return b.up == Wild3D.LANDS_FROM.y), "%d are still flying in" % coming.size())
	for i: int in 2:
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(int(coming[0].home.x / Config.TILE) / 4 * 4 + i, 40), 0)
	go.call(middle, 12.0)
	check_eq(n_of["jumps"], 0, "two of its three plots picked meanwhile: no jump")
	check(coming.all(func(b: Wild3D.Beast) -> bool: return w.beasts.has(b)), "and none is lost")
	w.free()
	# three fields beyond the picture: the two nearer ones have a flock, the third takes it from nobody
	d = WorldData.new(Vector2i(160, 80))
	d.map_id = Config.MAP_SURFACE
	for i: int in 3:
		for first: Vector2i in [Vector2i(51, 39), Vector2i(108, 39)] as Array[Vector2i]:
			d.set_value(WorldData.Layer.VEGETATION, first + Vector2i(0, i), ripe)
		d.set_value(WorldData.Layer.VEGETATION, Vector2i(79 + i, 9), ripe)
	w = Wild3D.new()
	w._rng.seed = 11
	w.setup(d, Ground3D.new())
	walk[0] = Vector2(80, 40) * Config.TILE
	n_of["made"] = 0
	w.follow(walk[0], VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	before = w.beasts.filter(ours).size()
	w._now = 5.0
	for i: int in 200:
		w.follow(walk[0], VIEW, nobody, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	check(w._held.size() == 2 and w.beasts.filter(ours).size() == before and w.beasts.filter(ours).all(func(b: Wild3D.Beast) -> bool: return b.home.y > 30 * 16.0), "the farther field takes no flock from the nearer")
	w.free()


## Whether `b` shows in a picture of `view` px whose middle is `at`.
func _in_picture(b: Wild3D.Beast, at: Vector2, view: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(Wild3D._behind(b) - at, MapCam.now.corners(view))


## The picture is wide at its far edge, narrow in front, and shows less to the south than to the north: two flocks just out of it, however near, leave
## the field he stands by to nobody. The farther one goes, but for one with a bird still in the picture. By either camera.
func _check_beside_picture() -> void:
	var ripe: int = Farming.Field.new(1, Farming.RIPE_STAGE, true).value()
	var clear: Weather = Weather.new()
	var nobody: Dictionary[int, Vector2] = {}
	var d: WorldData = WorldData.new(Vector2i(160, 100))
	d.map_id = Config.MAP_SURFACE
	var mine: Vector2i = Vector2i(59, 40)
	var south: Vector2i = Vector2i(59, 53)
	var east: Vector2i = Vector2i(78, 45)
	for first: Vector2i in [mine, south, east] as Array[Vector2i]:
		for i: int in 3:
			d.set_value(WorldData.Layer.VEGETATION, first + Vector2i(i, 0), ripe)
	var was: MapCam = MapCam.now
	for cam: MapCam in [MapCam.OLD, MapCam.LAND] as Array[MapCam]:
		MapCam.now = cam
		var px: Vector2 = cam.view_of(VIEW)
		var high: Wild3D.Beast = Wild3D.Beast.new()
		high.up = 78.0
		check(absf(Wild3D._behind(high).y + 78.0 / tan(deg_to_rad(cam.tilt)) * (0.785 if cam == MapCam.OLD else 1.0)) < 1.5, "what one 78 px up hides lies so far behind it: %s" % Wild3D._behind(high))
		var view: Vector2 = px * Vector2(1.0, cam.per_px()) if cam.share == 0.0 else cam.reach(px).size.max(cam.reach(px).position.abs() * 2.0) / Wild3D.SHOWS
		for one_in: bool in [false, true] as Array[bool]:
			var what: String = "%s%s" % ["the old camera" if cam == MapCam.OLD else "a new map's", ", a bird still in it" if one_in else ""]
			var w: Wild3D = Wild3D.new()
			w._rng.seed = 13
			w.setup(d, Ground3D.new())
			var on: Callable = func(first: Vector2i) -> Array[Wild3D.Beast]:
				return w.beasts.filter(func(b: Wild3D.Beast) -> bool: return b.on_field and Rect2i(first, Vector2i(3, 1)).has_point(Vector2i((b.home / Config.TILE).floor())))
			var from: Vector2 = Vector2(70, 50) * Config.TILE
			for i: int in 100:
				w.follow(from, view, nobody, 0.0, clear, 0.05, cam.corners(px))
			var a: Array[Wild3D.Beast] = on.call(south)
			var b2: Array[Wild3D.Beast] = on.call(east)
			check(not a.is_empty() and not b2.is_empty() and w._held.size() == 2, "%s: flocks to the south and the east" % what)
			var at: Vector2 = Vector2(60, 40) * Config.TILE
			check(at.distance_to(b2[0].at) < view.length() * 0.5 * Wild3D.SHOWS, "%s: nearer than its far corner is" % what)
			w._looked = w._now
			if one_in:
				b2[0].at = at
			var known: Array[Wild3D.Beast] = w.beasts.duplicate()
			var popped: int = 0
			var dark: int = 0
			var came: float = -1.0
			for i: int in 160:
				w.follow(at, view, nobody, 0.0, clear, 0.05, cam.corners(px))
				for b: Wild3D.Beast in w.beasts:
					if not known.has(b):
						known.append(b)
						popped += 1 if b.on_field and _in_picture(b, at, px) else 0
				var here: Array[Wild3D.Beast] = on.call(mine)
				dark += here.filter(func(b: Wild3D.Beast) -> bool: return (b.up > 0.0) == (b.mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)).size()
				if came < 0.0 and here.any(func(b: Wild3D.Beast) -> bool: return b.up == 0.0):
					came = i * 0.05
				if i == 30:
					a = on.call(south)
					b2 = on.call(east)
					check(not here.is_empty() and a.is_empty() == one_in and b2.is_empty() != one_in, "%s: one leaves for his (%d, %d, %d)" % [what, here.size(), a.size(), b2.size()])
			check(came > 0.0 and came < 7.0, "%s: down on it after %.1f s" % [what, came])
			check_eq(dark, 0, "%s: a shadow on the ground, none in the air" % what)
			check(popped == 0 and w.fled == 0, "%s: none was made in the picture, none flew up (%d, %d)" % [what, popped, w.fled])
			w.free()
	MapCam.now = was


## Where the picture is of whole dots the sparrows are of them too: each pose whole in its cell and on its foot, by turns cock and hen, a dark under the one that
## sits on the ground and none under the one in a tree or high up; deer and rabbits stay as they were.
func _check_fine() -> void:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.MA
	var sheet: Image = (load(Wild3D.SPARROWS) as Texture2D).get_image()
	var size: Vector2i = Vector2i(Wild3D.SPARROW)
	check_eq(sheet.get_size(), size * Vector2i(Wild3D.Pose.size(), 2), "the sheet's size")
	for i: int in Wild3D.Pose.size() * 2:
		var used: Rect2i = sheet.get_region(Rect2i(Vector2i(i % Wild3D.Pose.size(), i / Wild3D.Pose.size()) * size, size)).get_used_rect()
		var sits: bool = i % Wild3D.Pose.size() <= Wild3D.Pose.PICK
		check(used.size.x > 12 and used.position.x > 0 and used.end.x < size.x and used.position.y > 0 and (used.end.y == size.y) == sits, "picture %d: %s" % [i, used])
	var w: Wild3D = Wild3D.new()
	w.setup(WorldData.new(Vector2i(40, 40)), Ground3D.new())
	var at: Vector2 = Vector2(320, 320)
	var two: Array[Wild3D.Beast] = [w._new_beast(Wild3D.Kind.BIRD, Vector2i.ZERO, at), w._new_beast(Wild3D.Kind.BIRD, Vector2i.ZERO, at)]
	check(two[0].hen != two[1].hen, "a cock and a hen")
	var b: Wild3D.Beast = two[0]
	b.there = 1.0
	for doing: int in Wild3D.Doing.values():
		b.doing = doing
		var seen: Dictionary[int, bool] = {}
		for i: int in 400:
			b.t = i * 0.017
			seen[Wild3D.pose_of(b)] = true
		var flies: bool = doing != Wild3D.Doing.REST and doing != Wild3D.Doing.STROLL
		check(seen.keys().all(func(p: int) -> bool: return (p >= Wild3D.Pose.UP) == flies) and seen.size() == (3 if flies else (4 if doing == Wild3D.Doing.REST else 2)), "doing %d: %s" % [doing, seen.keys()])
	b.doing = Wild3D.Doing.REST
	b.seat = 30.0
	for i: int in 400:
		b.t = i * 0.017
		check(Wild3D.pose_of(b) == Wild3D.Pose.STAND or Wild3D.pose_of(b) == Wild3D.Pose.LOOK, "it does not peck in a tree")
	for one: Wild3D.Beast in two:
		w._show(one)
		var cell: Vector4 = one.mesh.get_instance_shader_parameter(&"cell")
		check_eq(cell.y, Wild3D.SPARROW.y if one.hen else 0.0, "its own row")
		check_eq(one.mesh.get_instance_shader_parameter(&"as_far"), -1.0, "dot for dot")
	var dark: Array[int] = []
	for k: Vector3 in [Vector3.ZERO, Vector3(30.0, 0.0, 0.0), Vector3(10.0, 10.0, 0.0), Vector3(10.0, 10.0, 1.0)] as Array[Vector3]:  # how high it is, how high its seat, whether it goes over
		b.up = k.x
		b.seat = k.y
		b.doing = Wild3D.Doing.CROSS if k.z > 0.0 else Wild3D.Doing.REST
		w._shade.begin()
		w._show(b)
		dark.append(w._shade._n)
		check(b.mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and b.mesh.material_override == w._sparrows, "no shadow in the sun")
	check_eq(dark, [1, 0, 0, 1] as Array[int], "the dark is under the one on the ground, and under one that comes down to it")
	b.doing = Wild3D.Doing.REST
	b.up = 0.0
	b.seat = 0.0
	w._near[Vector2i.ZERO] = 2
	var nobody: Dictionary[int, Vector2] = {}
	var clear: Weather = Weather.new()
	for hour: float in [0.0, 1.0] as Array[float]:  # by day, and at nightfall, when they fly off
		for i: int in 160:
			w.follow(at, VIEW, nobody, hour, clear, 0.05, MapCam.now.corners(VIEW))
			if i % 40 == 0 or i == 159:
				var low: int = w.beasts.filter(func(q: Wild3D.Beast) -> bool: return q.kind == Wild3D.Kind.BIRD and q.seat == 0.0 and q.up < Wild3D.CLEAR_UP - 1.0 and q.there > 0.05).size()
				var drawn: int = w._shade.multimesh.visible_instance_count
				check(drawn >= low and drawn <= w.beasts.size(), "hour %s, %d: %d of them for %d" % [hour, i, drawn, low])
				check(hour == 1.0 or i > 0 or drawn >= 2, "both of ours (%d)" % drawn)
		check(hour == 0.0 or w._shade.multimesh.visible_instance_count == 0, "no dark is left behind (%d)" % w._shade.multimesh.visible_instance_count)
	check(w._new_beast(Wild3D.Kind.DEER, Vector2i.ZERO, at).mesh.material_override == w._mat, "a deer is on the sheet it was on")
	w.free()
	MapCam.now = was


## A village without grass of its own has sparrows among its houses, off the people's ways; scared off they come down again in the picture, which shows
## the whole of it, when nobody is by. The other villages, and the deer and the rabbits, are as they were.
func _check_houses() -> void:
	var flocks: int = 0
	var one: Array[Variant] = []
	var its: WorldData = null
	var square: Vector2i = Vector2i.ZERO
	for s: int in range(1, 13):
		var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, Village.Kind.RIVER)
		var zone: SafeZone = SafeZone.for_world(d)
		for i: int in 80:
			var q: Vector2i = Vector2i(i % 10, i / 10)
			var h: Array[Variant] = Wild3D.herd(d, zone, q)
			if h.is_empty():
				continue
			var kind: int = h[0]
			var c: Vector2i = h[2]
			if not Wild3D.by_houses(d, c):
				check(DecorView.free_grass(d, c), "seed %d: at home in the grass: %s" % [s, c])
				continue
			check(kind == Wild3D.Kind.BIRD and Village.near(d, c) and not Village.keeps_clear(d, c) and not Movement.is_blocked(d, c), "seed %d: only birds, off the ways and the plots: %s" % [s, c])
			flocks += 1
			if one.is_empty() and Vector2(c - d.altar_rect.get_center()).length() < 15.0:
				one = h
				its = d
				square = q
	var fine: Dictionary[int, int] = Village.fine_cells(its)
	check(not fine.is_empty() and fine.keys().all(func(i: int) -> bool: return not Wild3D.by_houses(its, Vector2i(i % its.size.x, i / its.size.x))), "nor by a cart or a tub that fills part of a tile")
	check(flocks >= 24 and flocks <= 60, "some two to five flocks a village: %d in 12" % flocks)
	for kind: int in [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR] as Array[int]:
		var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, kind)
		var any: bool = false
		for i: int in d.size.x * d.size.y:
			any = any or Wild3D.by_houses(d, Vector2i(i % d.size.x, i / d.size.x))
		check(not any, "village %d: as it was" % kind)
	if not check(not one.is_empty(), "a flock near the altar"):
		return
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.LAND
	var at: Vector2i = one[2]
	var many: int = one[1]
	var home: Vector2 = Vector2(at * Config.TILE) + Vector2(8.0, 8.0)
	var middle: Vector2 = home + Vector2(0.0, 120.0)
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 2
	w.setup(its, Ground3D.new())
	var ours: Callable = func(b: Wild3D.Beast) -> bool: return b.herd == square
	var clear: Weather = Weather.new()
	var run_for: Callable = func(sec: float, who: Dictionary[int, Vector2]) -> void:
		for i: int in ceili(sec / 0.05):
			w.follow(middle, VIEW, who, 0.0, clear, 0.05, MapCam.now.corners(VIEW))
	var nobody: Dictionary[int, Vector2] = {}
	var by: Dictionary[int, Vector2] = {1: home}
	run_for.call(4.0, nobody)
	check_eq(w.beasts.filter(ours).size(), many, "there from the first look")
	run_for.call(8.0, by)
	check_eq(w.beasts.filter(ours).size(), 0, "off when he comes near")
	run_for.call(Wild3D.AWAY + 10.0, by)
	check_eq(w.beasts.filter(ours).size(), 0, "and not back while he stands there")
	var came_down: bool = false
	for i: int in 200:
		run_for.call(0.05, nobody)
		var flock: Array[Wild3D.Beast] = w.beasts.filter(ours)
		if not flock.is_empty():
			came_down = flock.all(func(b: Wild3D.Beast) -> bool: return b.doing == Wild3D.Doing.LAND and b.up > 20.0)
			break
	check(came_down, "back on the wing, not out of nothing")
	run_for.call(12.0, nobody)
	var back: Array[Wild3D.Beast] = w.beasts.filter(ours)
	check(back.size() == many and back.all(func(b: Wild3D.Beast) -> bool: return b.up == 0.0 and b.at.distance_to(home) < 90.0 and b.doing != Wild3D.Doing.LAND), "and down by its home: %d" % back.size())
	w.free()
	MapCam.now = was
