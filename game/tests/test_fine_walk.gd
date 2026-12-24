extends "res://tests/base_test.gd"
## R93: walking along what does not fill its cells (WorldData.BLOCK_FINE, Movement._slide): a wall at any angle, walked at from all sides in the 8
## directions: never inside it, on along it where the way leads along it, still (not trembling) where it does not; a client that predicts
## goes where the host does; a line or a shot meets what stands in the cell; and what asks for the cell (building, reach) still finds it blocked.

const TICK: float = 1.0 / 60.0
const SIZE: Vector2i = Vector2i(40, 30)
const MID: Vector2 = Vector2(320.0, 240.0)
## Off square by no more than this (degrees) he stands before the wall.
const SQUARE: float = 16.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1),
	Vector2i(1, -1)]


func run() -> Array[String]:
	_check_along()
	_check_cells_and_dash()
	_check_lines()
	_check_village()
	return failures


## A map with one block `box` px large round MID, turned by `deg`: village cells with their fine sub-cells.
static func turned(box: Vector2, deg: float) -> WorldData:
	var d: WorldData = WorldData.new(SIZE)
	d.layers[WorldData.Layer.FLOOR].fill(Terrain.GRASS)
	var masks: Dictionary[int, int] = {}
	var f: int = Movement.FINE_PX
	for y: int in SIZE.y * WorldData.FINE:
		for x: int in SIZE.x * WorldData.FINE:
			var at: Vector2 = (Vector2(x + 0.5, y + 0.5) * f - MID).rotated(-deg_to_rad(deg))
			if absf(at.x) < box.x / 2.0 and absf(at.y) < box.y / 2.0:
				var i: int = (y / WorldData.FINE) * SIZE.x + x / WorldData.FINE
				masks[i] = masks.get(i, 0) | (1 << ((y % WorldData.FINE) * WorldData.FINE + x % WorldData.FINE))
	for i: int in masks:
		d.set_value(WorldData.Layer.PLACEABLE, Vector2i(i % SIZE.x, i / SIZE.x), WorldData.PLACEABLE_VILLAGE)
	d.blocked_grid()
	d.fine = masks
	for i: int in masks:
		if masks[i] != 0xffff:
			d._blocked[i] |= WorldData.BLOCK_FINE
	return d


func _check_along() -> void:
	var slow: PackedStringArray = []
	for deg: float in [0.0, 14.0, 20.0, 30.0, -34.0, 45.0, 58.0, 70.0]:
		var d: WorldData = turned(Vector2(150.0, 60.0), deg)
		for dir: Vector2i in DIRS:
			var n: Vector2 = Vector2(dir).normalized()
			for off: float in [-55.0, -30.0, -7.0, 0.0, 11.0, 36.0, 62.0]:
				var p: Vector2 = MID - n * 130.0 + n.orthogonal() * off
				var bad: String = "%d deg, way %s, from %.0f" % [deg, dir, off]
				var trail: PackedVector2Array = [p]
				for k: int in 420:
					p = Movement.step(d, p, dir, TICK)
					trail.append(p)
					if not Movement.can_stand(d, p):
						fail(bad + ": inside at %s" % p)
						return
				# The way goes on past the block (it slid off the wall), or it stands before it.
				var last: Vector2 = trail[420] - trail[360]
				if last.length() < 20.0:
					var path: float = 0.0
					for k: int in range(361, 421):
						path += trail[k].distance_to(trail[k - 1])
					if path > last.length() + 0.5:
						fail(bad + ": it trembles (%.1f px walked, %.1f px got)" % [path, last.length()])
						return
					# standing still is right only square before a wall
					var wall: float = INF
					for side: float in [0.0, 90.0, 180.0, 270.0]:
						wall = minf(wall, absf(angle_difference(n.angle(), deg_to_rad(deg + side))))
					if rad_to_deg(wall) > SQUARE and Rect2(MID, Vector2.ZERO).grow(140.0).has_point(p):
						slow.append(bad + " (%.0f off square) at %s" % [rad_to_deg(wall), p])
	check(slow.is_empty(), "%d stand though the wall leads on:\n%s" % [slow.size(), "\n".join(slow.slice(0, 30))])


func _check_cells_and_dash() -> void:
	var d: WorldData = turned(Vector2(120.0, 40.0), 24.0)
	var walked: int = 0
	for i: int in d.fine:
		var c: Vector2i = Vector2i(i % SIZE.x, i / SIZE.x)
		check(Movement.is_blocked(d, c) and Combat.blocks_line(d, c), "cell %s blocks a line and building as before" % c)
		if d.fine[i] != 0xffff:
			walked += 1
	check(walked > 10, "%d cells of it are not whole" % walked)
	# a dash (Config.DASH_SPEED) never jumps a sub-cell
	for dir: Vector2i in DIRS:
		for off: float in range(-60, 61, 5):
			var n: Vector2 = Vector2(dir).normalized()
			var p: Vector2 = MID - n * 110.0 + n.orthogonal() * off
			for k: int in 60:
				p = Movement.step(d, p, dir, TICK, Config.DASH_SPEED)
				if not Movement.can_stand(d, p):
					fail("dash %s from %.0f: inside at %s" % [dir, off, p])
					return


## A line and a shot meet what stands in a half-filled cell, not the cell: the same as the px of the line say.
func _check_lines() -> void:
	var d: WorldData = turned(Vector2(120.0, 40.0), 24.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var wrong: PackedStringArray = []
	var part: int = 0
	for k: int in 1500:
		var a: Vector2 = MID + Vector2(rng.randf_range(-90.0, 90.0), rng.randf_range(-60.0, 60.0))
		var b: Vector2 = a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 60.0)
		var hits: int = 0  # px of it in a solid sub-cell
		var cells: bool = false
		for q: int in 241:
			var at: Vector2i = Vector2i((a.lerp(b, q / 240.0) / Movement.FINE_PX).floor())
			var i: int = (at.y / WorldData.FINE) * SIZE.x + at.x / WorldData.FINE
			cells = cells or d.fine.has(i)
			if d.fine.has(i) and (d.fine[i] & (1 << ((at.y % WorldData.FINE) * WorldData.FINE + at.x % WorldData.FINE))) != 0:
				hits += 1
		if cells and hits == 0:
			part += 1
		if hits != 0 and Combat.line_clear(d, a, b) or hits == 0 and not Combat.line_clear(d, a, b) and Combat.line_clear(d, a + Vector2(0.3, 0.3), b + Vector2(0.3, 0.3)):
			wrong.append("%s -> %s (%d)" % [a, b, hits])
	check(part > 40 and wrong.is_empty(), "lines past the turned wall's corners: %d through half-filled cells, wrong %s" % [part, wrong])


## The oak village itself with everything up: whoever walks at random never gets into anything and never sticks; a client, who has the world from the
## host's snapshot, walks the very same steps ahead of it.
func _check_village() -> void:
	var host: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.OAK)
	for e: EditLog.WorldEdit in Village.raise_edits(host, 2):
		host.set_value(e.layer, e.cell, e.value)
	var client: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(host))
	host.blocked_grid()
	client.blocked_grid()
	check(host.fine.size() > 100 and host.fine == client.fine, "the village's %d half-filled cells, the same at the client" % host.fine.size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var o: Vector2i = Village.origin_of(host)
	var near: Dictionary[int, bool] = {}
	for run: int in 60:
		var p: Vector2 = Vector2.INF
		while p == Vector2.INF or not Movement.can_stand(host, p):
			p = Arena.spawn_feet(o + Vector2i(rng.randi_range(1, 50), rng.randi_range(1, 34)))
		var q: Vector2 = p
		for leg: int in 25:
			var dir: Vector2i = DIRS[rng.randi() % DIRS.size()]
			for k: int in 30:
				p = Movement.step(host, p, dir, TICK)
				q = Movement.step(client, q, dir, TICK)
				if not Movement.can_stand(host, p) or p != q:
					fail("in the village: at %s (client %s), way %s" % [p, q, dir])
					return
			var i: int = host.index_of(Aim.feet_cell(p))
			if host.fine.has(i):
				near[i] = true
			var out: bool = false
			for way: Vector2i in DIRS:
				out = out or Movement.step(host, p, way, TICK) != p
			if not out:
				fail("in the village: stuck at %s" % p)
				return
	check(near.size() > 10, "they stood in %d of the half-filled cells" % near.size())
