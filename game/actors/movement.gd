class_name Movement
extends RefCounted
## Movement rules shared by every player (pure functions, deterministic: G3 runs the same step on
## the host and for client prediction).
##
## - Input is a Vector2i with -1/0/1 per axis (8 ways). Speed is Config.WALK_SPEED in every
##   direction (diagonals normalised).
## - Collision: the feet box (feet_box) must stay inside move_bounds (the map, with head room at the
##   top) and off obstacles: blocked cells (is_blocked: the altar footprint in M1; M3a: the other
##   blocking placeables, walls and wall faces) and the altar's two side bands (side_bands:
##   Config.ALTAR_SIDE_CLEARANCE px beside its west and east faces while the feet are level with it,
##   so a character beside the altar is not drawn half behind it; its north and south faces stop the
##   feet box flush as before). The step moves x first, then y, and stops flush against what it
##   hits, so a diagonal slides along a wall. Obstacles the box already overlaps before a move are
##   ignored, so nothing gets stuck inside.
## - Facing is 4-way (facing_for).


static func velocity(input: Vector2i, speed: float = Config.WALK_SPEED) -> Vector2:
	var v: Vector2 = Vector2(clampi(input.x, -1, 1), clampi(input.y, -1, 1))
	if v == Vector2.ZERO:
		return v
	return v.normalized() * speed


## Feet collision box for a feet position.
static func feet_box(pos: Vector2) -> Rect2:
	return Rect2(pos.x - Config.FEET_HALF_WIDTH, pos.y - Config.FEET_HEIGHT, 2.0 * Config.FEET_HALF_WIDTH,
		Config.FEET_HEIGHT)


## Area the feet box must stay inside: the map, minus Config.HEAD_ROOM_PX at the top.
static func move_bounds(data: WorldData) -> Rect2:
	var map: Vector2 = Vector2(data.size * Config.TILE)
	var top: float = Config.HEAD_ROOM_PX - Config.FEET_HEIGHT
	return Rect2(0.0, top, map.x, map.y - top)


## Blocked for walking: a placeable that blocks (the altar footprint in M1; M3a: the dungeon entrance,
## the exit stairs and the shrine, not a torch, WorldData.placeable_blocks) and a wall or the face
## tile below it (M3a, world/walls.gd: collision = what is drawn).
## M12a: and a tile WorldData.blockers holds (the boss room's standing pillars).
## Perf [7]: the first three read as one byte (WorldData.blocked_grid, BLOCK_WALK); the pillars live. Outside the map nothing but a pillar.
static func is_blocked(data: WorldData, cell: Vector2i) -> bool:
	if cell.x >= 0 and cell.y >= 0 and cell.x < data.size.x and cell.y < data.size.y \
			and (data.blocked_grid()[cell.y * data.size.x + cell.x] & WorldData.BLOCK_WALK) != 0:
		return true
	return not data.blockers.is_empty() and data.blockers.has(cell)


## Blocked cells the box overlaps (half-open: touching an edge is not overlapping).
static func blocked_cells(data: WorldData, box: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var t: float = float(Config.TILE)
	var x0: int = floori(box.position.x / t)
	var x1: int = ceili(box.end.x / t) - 1
	var y0: int = floori(box.position.y / t)
	var y1: int = ceili(box.end.y / t) - 1
	for cy: int in range(y0, y1 + 1):
		for cx: int in range(x0, x1 + 1):
			if is_blocked(data, Vector2i(cx, cy)):
				out.append(Vector2i(cx, cy))
	return out


## Perf [7]: whether any cell x0..x1, y0..y1 is blocked (is_blocked; blocked_cells is not empty). Builds nothing: one byte per cell from
## WorldData.blocked_grid, the pillars live.
static func _blocked_in(data: WorldData, x0: int, x1: int, y0: int, y1: int) -> bool:
	var grid: PackedByteArray = data.blocked_grid()
	var w: int = data.size.x
	var h: int = data.size.y
	var pillars: bool = not data.blockers.is_empty()
	for cy: int in range(y0, y1 + 1):
		for cx: int in range(x0, x1 + 1):
			if cx >= 0 and cy >= 0 and cx < w and cy < h and (grid[cy * w + cx] & WorldData.BLOCK_WALK) != 0:
				return true
			if pillars and data.blockers.has(Vector2i(cx, cy)):
				return true
	return false


## The altar's side bands in px (empty without an altar): beside the footprint's west and east
## faces, Config.ALTAR_SIDE_CLEARANCE wide, from its top edge down to FEET_HEIGHT above its bottom
## edge. A feet box overlaps a band exactly while the feet are strictly between the footprint's top
## and bottom edges (drawn behind the altar); south of that the character is drawn in front.
static func side_bands(data: WorldData) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not data.altar_rect.has_area():
		return out
	var fp: Rect2 = Rect2(Vector2(data.altar_rect.position * Config.TILE), Vector2(data.altar_rect.size * Config.TILE))
	var h: float = fp.size.y - Config.FEET_HEIGHT
	var west: float = float(Config.ALTAR_SIDE_CLEARANCE.x)
	var east: float = float(Config.ALTAR_SIDE_CLEARANCE.y)
	if west > 0.0:
		out.append(Rect2(fp.position.x - west, fp.position.y, west, h))
	if east > 0.0:
		out.append(Rect2(fp.end.x, fp.position.y, east, h))
	return out


## Obstacles the box overlaps (positive area; touching an edge is not overlapping): blocked cells
## and side bands, in px.
static func obstacles(data: WorldData, box: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var t: float = float(Config.TILE)
	for cell: Vector2i in blocked_cells(data, box):
		out.append(Rect2(Vector2(cell) * t, Vector2(t, t)))
	for band: Rect2 in side_bands(data):
		if band.intersects(box):
			out.append(band)
	return out


## True if a character may stand at `pos` (feet box inside the bounds, on no obstacle).
## Perf [7]: obstacles' answer without building it (_blocked_in, the side bands one by one).
static func can_stand(data: WorldData, pos: Vector2) -> bool:
	var box: Rect2 = feet_box(pos)
	if not move_bounds(data).encloses(box):
		return false
	var t: float = float(Config.TILE)
	if _blocked_in(data, floori(box.position.x / t), ceili(box.end.x / t) - 1, floori(box.position.y / t), ceili(box.end.y / t) - 1):
		return false
	if data.altar_rect.has_area():
		var fp: Rect2 = Rect2(Vector2(data.altar_rect.position * Config.TILE), Vector2(data.altar_rect.size * Config.TILE))
		var h: float = fp.size.y - Config.FEET_HEIGHT
		var west: float = float(Config.ALTAR_SIDE_CLEARANCE.x)
		var east: float = float(Config.ALTAR_SIDE_CLEARANCE.y)
		if west > 0.0 and Rect2(fp.position.x - west, fp.position.y, west, h).intersects(box):
			return false
		if east > 0.0 and Rect2(fp.end.x, fp.position.y, east, h).intersects(box):
			return false
	return true


## Where a walker at `pos` whose way to `to` is blocked stands once the axis it is within `dead` of is made good (that axis is not walked along):
## within half a pixel of the line of someone hugging a wall it hung on the corner before him. `pos` itself: nothing to make good, or no room.
static func off_corner(data: WorldData, pos: Vector2, to: Vector2, dead: float) -> Vector2:
	var d: Vector2 = to - pos
	var next: Vector2 = pos + Vector2(d.x if absf(d.x) < dead else 0.0, d.y if absf(d.y) < dead else 0.0)
	return next if next != pos and can_stand(data, next) else pos


## The way a walker at `pos` takes instead of `dir` (its way to `to`, 8 ways) when that step (to `next`) brings it no nearer along the longer
## axis: that axis alone if it is free; hung on the jamb of a door, a corner or a tree by less than half its width, the side way to the nearest
## place it is free from. ZERO: `dir` it is (it got on, or it stands before a real wall). Loop 12-24: sight is a line, the body 10 px wide: a
## foe that saw someone through a door, not in the middle of it, stood at the jamb for good. Only while the longer axis stays the longer one
## where it comes free: else it would slide back the next tick, for good (someone behind a block at 45 degrees).
static func past_corner(data: WorldData, pos: Vector2, to: Vector2, dir: Vector2i, next: Vector2) -> Vector2i:
	var d: Vector2 = to - pos
	var main: int = 0 if absf(d.x) > absf(d.y) else 1
	if dir[main] == 0 or next[main] != pos[main]:
		return Vector2i.ZERO
	var ahead: Vector2i = Vector2i.ZERO
	ahead[main] = dir[main]
	if can_stand(data, pos + Vector2(ahead)):
		return ahead
	var side: Vector2i = Vector2i.ZERO
	side[1 - main] = dir[1 - main] if dir[1 - main] != 0 else 1
	var near: bool = true
	var far: bool = true
	for px: int in range(1, ceili(Config.FEET_HALF_WIDTH) + 1):
		near = near and can_stand(data, pos + Vector2(side * px))
		if near and can_stand(data, pos + Vector2(side * px + ahead)):
			return _side_way(pos, to, main, side, px)
		far = far and can_stand(data, pos - Vector2(side * px))
		if far and can_stand(data, pos + Vector2(ahead - side * px)):
			return _side_way(pos, to, main, -side, px)
	return Vector2i.ZERO


## `side` if the way to `to` is still longer along axis `main` at the place, `px` px or a part less that way, where the box is free (edges lie on
## whole px).
static func _side_way(pos: Vector2, to: Vector2, main: int, side: Vector2i, px: int) -> Vector2i:
	var s: int = 1 - main
	var free: float = floorf(pos[s] + px) if side[s] > 0 else ceilf(pos[s] - px)
	return side if absf(to[main] - pos[main]) > absf(to[s] - free) else Vector2i.ZERO


## One movement step: new feet position after `delta` seconds of `input` at `speed` px/s (walking;
## M4a: a dash and a heretic use the same collision at their own speed).
static func step(data: WorldData, pos: Vector2, input: Vector2i, delta: float, speed: float = Config.WALK_SPEED) -> Vector2:
	var d: Vector2 = velocity(input, speed) * delta
	var p: Vector2 = pos
	if d.x != 0.0:
		p.x = _move_axis(data, p, d.x, 0)
	if d.y != 0.0:
		p.y = _move_axis(data, p, d.y, 1)
	return p


static func _move_axis(data: WorldData, pos: Vector2, amount: float, axis: int) -> float:
	var before: Rect2 = feet_box(pos)
	var target: Vector2 = pos
	target[axis] += amount
	# Map bounds.
	var bounds: Rect2 = move_bounds(data)
	var lo: float = bounds.position[axis] + (Config.FEET_HALF_WIDTH if axis == 0 else Config.FEET_HEIGHT)
	var hi: float = bounds.end[axis] - (Config.FEET_HALF_WIDTH if axis == 0 else 0.0)
	target[axis] = clampf(target[axis], minf(lo, pos[axis]), maxf(hi, pos[axis]))
	# Obstacles (what the box at the target overlaps, obstacles()) that the box did not overlap before: stop flush against the nearest
	# one in the direction of travel. Perf [7]: the same obstacles without building the two lists: a blocked cell under the box before
	# is the same obstacle (the same Rect2) under it after, a side band the same band (a band is never a whole tile: Config.
	# ALTAR_SIDE_CLEARANCE), and the stops are a min or a max, so their order does not matter.
	var box: Rect2 = feet_box(target)
	var t: float = float(Config.TILE)
	var bx0: int = floori(before.position.x / t)
	var bx1: int = ceili(before.end.x / t) - 1
	var by0: int = floori(before.position.y / t)
	var by1: int = ceili(before.end.y / t) - 1
	var grid: PackedByteArray = data.blocked_grid()
	var w: int = data.size.x
	var h: int = data.size.y
	var pillars: bool = not data.blockers.is_empty()
	for cy: int in range(floori(box.position.y / t), ceili(box.end.y / t)):
		for cx: int in range(floori(box.position.x / t), ceili(box.end.x / t)):
			if cx >= bx0 and cx <= bx1 and cy >= by0 and cy <= by1:
				continue
			if (cx >= 0 and cy >= 0 and cx < w and cy < h and (grid[cy * w + cx] & WorldData.BLOCK_WALK) != 0) \
					or (pillars and data.blockers.has(Vector2i(cx, cy))):
				target[axis] = _stop_at(target[axis], Rect2(Vector2(Vector2i(cx, cy)) * t, Vector2(t, t)), amount, axis)
	if data.altar_rect.has_area():
		var fp: Rect2 = Rect2(Vector2(data.altar_rect.position * Config.TILE), Vector2(data.altar_rect.size * Config.TILE))
		var band_h: float = fp.size.y - Config.FEET_HEIGHT
		var west: float = float(Config.ALTAR_SIDE_CLEARANCE.x)
		var east: float = float(Config.ALTAR_SIDE_CLEARANCE.y)
		if west > 0.0:
			var band: Rect2 = Rect2(fp.position.x - west, fp.position.y, west, band_h)
			if band.intersects(box) and not band.intersects(before):
				target[axis] = _stop_at(target[axis], band, amount, axis)
		if east > 0.0:
			var band: Rect2 = Rect2(fp.end.x, fp.position.y, east, band_h)
			if band.intersects(box) and not band.intersects(before):
				target[axis] = _stop_at(target[axis], band, amount, axis)
	return target[axis]


## Where a move of `amount` along `axis` stops against obstacle `r` (flush with its near side), from `v`.
static func _stop_at(v: float, r: Rect2, amount: float, axis: int) -> float:
	if amount > 0.0:
		var reach: float = Config.FEET_HALF_WIDTH if axis == 0 else 0.0
		return minf(v, r.position[axis] - reach)
	var reach: float = Config.FEET_HALF_WIDTH if axis == 0 else Config.FEET_HEIGHT
	return maxf(v, r.end[axis] + reach)


## 4-way facing for an 8-way input: a single axis faces that way; on a diagonal the current facing
## is kept if it is one of the two axes, otherwise the horizontal one wins. No input keeps it.
static func facing_for(input: Vector2i, current: int) -> int:
	if input == Vector2i.ZERO:
		return current
	var horizontal: int = RigData.Dir.EAST if input.x > 0 else RigData.Dir.WEST
	var vertical: int = RigData.Dir.SOUTH if input.y > 0 else RigData.Dir.NORTH
	if input.x == 0:
		return vertical
	if input.y == 0:
		return horizontal
	if current == horizontal or current == vertical:
		return current
	return horizontal
