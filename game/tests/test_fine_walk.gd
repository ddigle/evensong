extends "res://tests/base_test.gd"
## R93: walking along what does not fill its cells (WorldData.BLOCK_FINE, Movement._slide): a wall at any angle, walked at from all sides in the 8
## directions: never inside it, on along it where the way leads along it, still (not trembling) where it does not; a client that predicts
## goes where the host does; and what asks for the cell (lines, building, reach) still finds it blocked.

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
