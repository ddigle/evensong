extends "res://tests/base_test.gd"
## The sparrows in the trees (world/tree_birds.gd, view3d/wild3d.gd): which trees have them and where they lead, the same from two copies of a map; they mind nobody
## under their tree, an axe sends them over to the nearest thing to pick, and there they are as any on the ground; the fields' flocks come first. The same on two
## machines: tests/test_net_life.gd.

const VIEW: Vector2 = Vector2(480.0, 270.0)
const DAY: int = 2
const STEP: float = 0.05

var _nobody: Dictionary[int, Vector2] = {}
var _clear: Weather = Weather.new()


func run() -> Array[String]:
	for village: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		_check_rule(village)
	_check_flight()
	_check_leaves()
	_check_fields_first()
	_check_nearer()
	_check_seats()
	_check_drawn()
	return failures


## Against the rule written out plainly.
func _check_rule(village: int) -> void:
	var some: int = 0
	for world_seed: int in [1, 2, 3, 4]:
		var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
		var things: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool:
			var id: String = WorldItems.gatherable_at(d, c)
			return (id.begins_with("wild_") or id.begins_with("mushroom_")) and not Purify.is_corrupted(d, c))
		var there: Dictionary[Vector2i, Vector2i] = TreeBirds.there(d, DAY)
		check_eq(there, TreeBirds.there(SurfaceGen.generate(world_seed, Config.MAP_SIZE, village), DAY), "the same from another copy")
		check(there != TreeBirds.there(d, DAY + 1), "other trees the day after")
		for c: Vector2i in Forest.tree_cells(d):
			var near: Array[Vector2i] = things.filter(func(t: Vector2i) -> bool: return Vector2(t - c).length() >= TreeBirds.NEAR and Vector2(t - c).length() <= TreeBirds.FAR)
			check_eq(there.has(c), TreeBirds.drawn(d.world_seed, DAY, c) and not near.is_empty(), "tree %s: drawn, and with somewhere to send them" % c)
			if there.has(c):
				some += 1
				check(near.has(there[c]) and near.all(func(t: Vector2i) -> bool: return Vector2(t - c).length() >= Vector2(there[c] - c).length()), "to the nearest: %s to %s" % [c, there[c]])
		for c: Vector2i in there:
			d.set_value(WorldData.Layer.CORRUPTION, there[c], 255)
			var now: Dictionary[Vector2i, Vector2i] = TreeBirds.there(d, DAY)
			check(not now.has(c) or now[c] != there[c], "not into the ash: %s" % there[c])
		for c: Vector2i in things:
			d.set_value(WorldData.Layer.VEGETATION, c, 0)
		check(TreeBirds.there(d, DAY).is_empty(), "nothing to pick anywhere: no birds")
	check(some > 3, "some of them have birds: %d" % some)


## A bare map with a tree the day has drawn, and something to pick east of it.
func _with_tree(things: Array[Vector2i]) -> Array:
	var d: WorldData = WorldData.new(Vector2i(110, 80))
	d.map_id = Config.MAP_SURFACE
	d.progress = WorldProgress.new()
	d.progress.day = DAY
	var tree: Vector2i = Vector2i(40, 40)
	while not TreeBirds.drawn(d.world_seed, DAY, tree):
		tree.x += 1
	d.set_value(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_TREE)
	for by: Vector2i in things:
		d.set_value(WorldData.Layer.VEGETATION, tree + by, WorldItems.value_of(&"wild_healing"))
	return [d, tree]


func _wild(d: WorldData) -> Wild3D:
	var w: Wild3D = Wild3D.new()
	w._rng.seed = 3
	w.setup(d, Ground3D.new())
	return w


func _run(w: Wild3D, middle: Vector2, sec: float, who: Dictionary[int, Vector2] = _nobody) -> void:
	for i: int in ceili(sec / STEP):
		w.follow(middle, VIEW, who, 0.0, _clear, STEP, MapCam.now.corners(VIEW))


func _of(w: Wild3D, tree: Vector2i) -> Array[Wild3D.Beast]:
	return w.beasts.filter(func(b: Wild3D.Beast) -> bool: return b.herd == tree + Wild3D.TREE_KEY)


static func _all(flock: Array[Wild3D.Beast], doing: int) -> bool:
	return not flock.is_empty() and flock.all(func(b: Wild3D.Beast) -> bool: return b.doing == doing)


func _check_flight() -> void:
	var by: Vector2i = Vector2i(11, 2)
	var made: Array = _with_tree([by, Vector2i(-14, 0)])
	var d: WorldData = made[0]
	var tree: Vector2i = made[1]
	var foot: Vector2 = Wild3D._tree_foot(tree)
	var w: Wild3D = _wild(d)
	var smith: Player = Player.new()
	smith.sim_position = foot + Vector2(16.0, 0.0)
	var one: Array[Player] = [smith]
	_run(w, foot, 1.0)
	var flock: Array[Wild3D.Beast] = _of(w, tree)
	check(flock.size() >= Wild3D.TREE_FLOCK.x and flock.size() <= Wild3D.TREE_FLOCK.y and flock.all(func(b: Wild3D.Beast) -> bool: return b.up > 20.0), "they sit up in it: %d" % flock.size())
	var places: Array = flock.map(func(b: Wild3D.Beast) -> Vector2: return b.at)
	_run(w, foot, 12.0, {1: smith.sim_position})
	check(_all(flock, Wild3D.Doing.REST) and w.fled == 0 and flock.map(func(b: Wild3D.Beast) -> Vector2: return b.at) == places, "and stay so, whoever stands under it")
	for wrong: Array in [[RigData.Anim.PICKAXE, 99, 16.0], [RigData.Anim.AXE, Forest.impact_tick() - 1, 16.0], [RigData.Anim.AXE, Forest.impact_tick(), 60.0]] as Array[Array]:
		smith.action_anim = wrong[0]
		smith.action_tick = wrong[1]
		var off: float = wrong[2]
		smith.sim_position = foot + Vector2(off, 0.0)
		w.struck(one)
		check(_all(flock, Wild3D.Doing.REST), "another tool, before it lands, or from afar: they stay (%s)" % [wrong])
	smith.sim_position = foot + Vector2(16.0, 0.0)
	smith.action_tick = Forest.impact_tick() + 2  # another player's is seen every few ticks
	w.struck(one)
	check(_all(flock, Wild3D.Doing.CROSS) and w._trees[tree + Wild3D.TREE_KEY] == tree + by, "the axe lands: all over to the nearest")
	var was: Dictionary[Wild3D.Beast, Vector2] = {}
	var jump: float = 0.0
	for i: int in 160:
		for b: Wild3D.Beast in flock:
			was[b] = b.at - Vector2(0.0, b.up)
		_run(w, foot, STEP, {1: smith.sim_position})
		for b: Wild3D.Beast in flock:
			jump = maxf(jump, was[b].distance_to(b.at - Vector2(0.0, b.up)))
	check(jump < 20.0, "with no jump: %.1f px in a twentieth of a second at most" % jump)
	check(flock.all(func(b: Wild3D.Beast) -> bool: return b.up == 0.0 and b.doing != Wild3D.Doing.FLEE and b.at.distance_to(Wild3D._perch(tree + by)) < 60.0), "and down on the ground by it")
	var before: PackedByteArray = d.layers[WorldData.Layer.VEGETATION].duplicate()
	_run(w, foot, 0.1, {1: flock[0].at + Vector2(30.0, 0.0)})
	check(_all(flock, Wild3D.Doing.FLEE) and d.layers[WorldData.Layer.VEGETATION] == before, "he comes: they scatter, and took nothing")
	_run(w, foot, 200.0)
	check(_of(w, tree).is_empty(), "not back in it that day")
	d.progress.day = DAY + 1
	while not TreeBirds.drawn(d.world_seed, d.progress.day, tree):
		d.progress.day += 1
	_run(w, foot, 1.1)
	check(_all(_of(w, tree), Wild3D.Doing.LAND), "on another of its days they come in to it")
	_run(w, foot, 8.0, {1: smith.sim_position})
	check(_all(_of(w, tree), Wild3D.Doing.REST) and _of(w, tree).all(func(b: Wild3D.Beast) -> bool: return b.up > 20.0), "and sit there, whoever stands by")
	smith.free()
	w.free()


## What sends them into the sky, or over with no blow seen.
func _check_leaves() -> void:
	for how: String in ["picked", "waited", "none left", "felled"] as Array[String]:
		var by: Vector2i = Vector2i(10, 0)
		var made: Array = _with_tree([by])
		var d: WorldData = made[0]
		var tree: Vector2i = made[1]
		var foot: Vector2 = Wild3D._tree_foot(tree)
		var w: Wild3D = _wild(d)
		_run(w, foot, 1.0)
		if how == "none left":
			d.set_value(WorldData.Layer.VEGETATION, tree + by, 0)
			_run(w, foot, 1.1)
			check(_all(_of(w, tree), Wild3D.Doing.FLEE), "nothing left to lead to: they are off")
			w.free()
			continue
		if how == "felled":
			d.set_value(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_STUMP)
			_run(w, foot, 1.1)
		else:
			w._send(tree + Wild3D.TREE_KEY)
		check(_all(_of(w, tree), Wild3D.Doing.CROSS), "%s: they go over" % how)
		_run(w, foot, 8.0)
		check(_of(w, tree).size() >= Wild3D.TREE_FLOCK.x and w.fled == 0, "%s: and are there" % how)
		if how == "picked":
			d.set_value(WorldData.Layer.VEGETATION, tree + by, 0)
			_run(w, foot, 1.1)
			check(_all(_of(w, tree), Wild3D.Doing.FLEE), "somebody picked it: they are off")
		elif how == "waited":
			_run(w, foot, Wild3D.CROSS_STAYS - 12.0)
			check(not _of(w, tree).is_empty(), "they wait for him a while")
			_run(w, foot, 20.0)
			check(_of(w, tree).is_empty(), "and not for ever")
		w.free()


## Two flocks at the most, and the fields have them first: a tree's in sight flies up for one, and comes when one is free again.
func _check_fields_first() -> void:
	var made: Array = _with_tree([Vector2i(11, 0)])
	var d: WorldData = made[0]
	var tree: Vector2i = made[1]
	var foot: Vector2 = Wild3D._tree_foot(tree)
	var ripe: int = Farming.Field.new(1, Farming.RIPE_STAGE, true).value()
	var w: Wild3D = _wild(d)
	for x: int in 3:
		d.set_value(WorldData.Layer.VEGETATION, tree + Vector2i(x - 8, 3), ripe)
	_run(w, foot, 6.0)
	check(w._held.size() == 1 and _all(_of(w, tree), Wild3D.Doing.REST), "one field and one tree")
	for x: int in 3:
		d.set_value(WorldData.Layer.VEGETATION, tree + Vector2i(x + 5, 4), ripe)
	var most: int = 0
	var up: bool = false
	for i: int in 300:
		_run(w, foot, STEP)
		most = maxi(most, w._held.size() + w._trees.size())
		up = up or _all(_of(w, tree), Wild3D.Doing.FLEE)
	check(up and w._held.size() == 2 and _of(w, tree).is_empty(), "a second field: the tree's are off, it has both")
	check_eq(most, Wild3D.FLOCKS, "never more at once")
	w.free()


## A tree out of sight keeps none from a nearer one.
func _check_nearer() -> void:
	var made: Array = _with_tree([])
	var d: WorldData = made[0]
	var first: Vector2i = made[1]
	var trees: Array[Vector2i] = [first]
	for x: int in range(first.x + 4, 100):
		if TreeBirds.drawn(d.world_seed, DAY, Vector2i(x, 40)) and x - trees[-1].x >= 4:
			trees.append(Vector2i(x, 40))
			d.set_value(WorldData.Layer.PLACEABLE, trees[-1], WorldData.PLACEABLE_TREE)
	for t: Vector2i in trees:
		d.set_value(WorldData.Layer.VEGETATION, t + Vector2i(0, 9), WorldItems.value_of(&"mushroom_a"))
	if not check(trees.size() >= 4, "setup: a row of trees: %s" % [trees]):
		return
	var w: Wild3D = _wild(d)
	_run(w, Wild3D._tree_foot(trees[0]), 5.0)
	check(not _of(w, trees[0]).is_empty() and not _of(w, trees[1]).is_empty(), "the two nearest")
	var at: Vector2 = Wild3D._tree_foot(trees[0])
	var to: Vector2 = Wild3D._tree_foot(trees[-1])
	var popped: int = 0
	var known: Dictionary[int, bool] = {}
	for b: Wild3D.Beast in w.beasts:
		known[b.get_instance_id()] = true
	while at.x < to.x:
		at.x += 4.0
		_run(w, at, STEP)
		var near: PackedVector2Array = Transform2D(0.0, at) * Geometry2D.offset_polygon(MapCam.now.corners(VIEW), Wild3D.UNSEEN - 12.0)[0]  # they came a step nearer since
		for b: Wild3D.Beast in w.beasts:
			popped += int(not known.has(b.get_instance_id()) and Geometry2D.is_point_in_polygon(Wild3D._behind(b), near))
			known[b.get_instance_id()] = true
	_run(w, to, 5.0)
	check(not _of(w, trees[-1]).is_empty() and w._trees.size() <= Wild3D.FLOCKS, "he walks on: the nearest have them, two at the most")
	check_eq(popped, 0, "and nobody saw any appear")
	w.free()


## In every look at every tree they sit on the outline of the leaves that are drawn: their feet a px or two in them, and nothing of them over their heads. (The new
## village's leaves, which are mostly holes, are in no public build: the old ones, some of whose rows have holes too, stand for them.)
func _check_seats() -> void:
	var before: MapCam = MapCam.now
	var d: WorldData = WorldData.new(Vector2i(110, 80))
	var tiles: Dictionary[StringName, Vector2i] = {}
	for i: int in 400:
		var c: Vector2i = Vector2i(i % 40, i / 40)
		tiles[SolidArt.tree_key(c, d.size)] = c
	check_eq(tiles.size(), SolidArt.TREES, "every tree there is")
	var w: Wild3D = _wild(d)
	for cam: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.now = cam
		var up: Vector3 = cam.turned(Vector3(0.0, cos(cam.angle), -sin(cam.angle)))
		for key: StringName in tiles:
			for aside: float in [-16.0, -7.0, 0.0, 7.0, 16.0] as Array[float]:
				var seat: Vector3 = w._seat(tiles[key], aside)
				check(seat.y > 25.0 * Ground3D.PX, "%s: up in it (%.0f px)" % [key, seat.y / Ground3D.PX])
				check_between(_drawn_top(key, aside) - seat.dot(up) / Ground3D.PX, 0.0, 4.0, "%s, %.0f px aside, turned %d: how far over its feet the leaves end (px)" % [key, aside, cam.turns])
	MapCam.now = before
	w.free()


## They are drawn there too, whatever the ground under the tree does: on a slope, in every look.
func _check_drawn() -> void:
	var before: MapCam = MapCam.now
	for cam: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.now = cam
		var made: Array = _with_tree([Vector2i(11, 2), Vector2i(-14, 0)])
		var d: WorldData = made[0]
		var tree: Vector2i = made[1]
		var foot: Vector2 = Wild3D._tree_foot(tree)
		var w: Wild3D = _wild(d)
		var slope: PackedFloat32Array = []
		for i: int in (d.size.x + 1) * (d.size.y + 1):
			slope.append(4.0 * (i % (d.size.x + 1)) + 6.0 * (i / (d.size.x + 1)))  # a tile is 4 px higher than the one to its left, 6 than the one behind
		w._ground.set_heights(slope, d.size.x + 1, d.size.y + 1, Config.TILE, Vector2(d.size * Config.TILE), Vector2.ZERO)
		_run(w, foot, 1.0)
		var right: Vector3 = cam.turned(Vector3.RIGHT)
		var up: Vector3 = cam.turned(Vector3(0.0, cos(cam.angle), -sin(cam.angle)))
		check(_of(w, tree).size() >= Wild3D.TREE_FLOCK.x, "they sit in it")
		for b: Wild3D.Beast in _of(w, tree):
			var from: Vector3 = (b.mesh.position - w._ground.at(foot)) / Ground3D.PX
			check_between(_drawn_top(SolidArt.tree_key(tree, d.size), from.dot(right)) - from.dot(up), -0.5, 4.5,
				"on a slope, turned %d: how far over its feet the leaves end (px)" % cam.turns)
		w.free()
	MapCam.now = before


## How high (px over its foot) the picture shows tree `key` so far to the right of its trunk: each of its triangles as it is seen, less the holes of its leaves.
func _drawn_top(key: StringName, aside: float) -> float:
	var all: Array = Solids3D.mesh(key).surface_get_arrays(0)
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = all[Mesh.ARRAY_TEX_UV]
	var order: PackedInt32Array = all[Mesh.ARRAY_INDEX]
	var leaves: Image = Solids3D.picture_of(key)
	var right: Vector3 = MapCam.now.turned(Vector3.RIGHT)
	var up: Vector3 = MapCam.now.turned(Vector3(0.0, cos(MapCam.now.angle), -sin(MapCam.now.angle)))
	var top: float = -INF
	for t: int in range(0, order.size(), 3):
		var ends: Array[Vector4] = []  # where its edges cross the line up there: how high, and where in the picture of its leaves
		for i: int in 3:
			var a: int = order[t + i]
			var b: int = order[t + (i + 1) % 3]
			var from: float = at[a].dot(right) / Ground3D.PX - aside
			var to: float = at[b].dot(right) / Ground3D.PX - aside
			if from * to < 0.0:
				var k: float = from / (from - to)
				var on: Vector2 = uv[a].lerp(uv[b], k)
				ends.append(Vector4(at[a].lerp(at[b], k).dot(up) / Ground3D.PX, on.x, on.y, 0.0))
		if ends.size() != 2 or maxf(ends[0].x, ends[1].x) <= top:
			continue
		var steps: int = maxi(ceili(absf(ends[0].x - ends[1].x) * 4.0), 1)
		for i: int in steps + 1:
			var on: Vector4 = ends[0].lerp(ends[1], float(i) / steps)
			var px: Vector2i = Vector2i(Vector2(on.y, on.z) * Vector2(leaves.get_size())).clamp(Vector2i.ZERO, leaves.get_size() - Vector2i.ONE)
			if on.x > top and leaves.get_pixelv(px).a >= 0.5:
				top = on.x
	return top
