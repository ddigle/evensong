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
## - R93: a cell of the oak village that a turned house or a prop does not fill (WorldData.BLOCK_FINE) blocks by its 4x4 px sub-cells. Their
##   edges are stairs, so a step that is stopped by one goes on along them (_slide): pressed against a slanted wall, or round a
##   post, a character slides instead of hanging on a 4 px corner. Everything else keeps the rule above to the bit.
## - Facing is 4-way (facing_for).


## R93: a sub-cell's side (px); how far to a side a slide looks for a way on (a wall turned 18 degrees or more has a stair within it) and its
## share of the speed. PROVISIONAL (not in docs; by feel: along a wall at 45 degrees it is what is left of the speed).
const FINE_PX: int = Config.TILE / WorldData.FINE
const SLIDE_PX: int = 12
const OPEN_PX: int = FINE_PX + 1
const SLIDE_SHARE: float = 0.7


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


## Perf [7]: whether any cell x0..x1, y0..y1 is blocked (is_blocked; blocked_cells is not empty; R93: a fine one where `box` lies). Builds nothing: one byte per cell from
## WorldData.blocked_grid, the pillars live.
static func _blocked_in(data: WorldData, x0: int, x1: int, y0: int, y1: int, box: Rect2) -> bool:
	var grid: PackedByteArray = data.blocked_grid()
	var w: int = data.size.x
	var h: int = data.size.y
	var pillars: bool = not data.blockers.is_empty()
	for cy: int in range(y0, y1 + 1):
		for cx: int in range(x0, x1 + 1):
			if cx >= 0 and cy >= 0 and cx < w and cy < h:
				var bits: int = grid[cy * w + cx]
				if (bits & WorldData.BLOCK_FINE) != 0:
					if _in_fine(data.fine[cy * w + cx], cx, cy, box):
						return true
				elif (bits & WorldData.BLOCK_WALK) != 0:
					return true
			if pillars and data.blockers.has(Vector2i(cx, cy)):
				return true
	return false


## Whether something one cannot walk through stands at `p` itself.
static func blocks_at(data: WorldData, p: Vector2) -> bool:
	var c: Vector2i = Vector2i((p / Config.TILE).floor())
	return _blocked_in(data, c.x, c.x, c.y, c.y, Rect2(p, Vector2(0.5, 0.5)))


## R93: whether `box` overlaps a blocking sub-cell (`mask`) of fine cell (cx, cy).
static func _in_fine(mask: int, cx: int, cy: int, box: Rect2) -> bool:
	var f: float = float(FINE_PX)
	var left: float = float(cx * Config.TILE)
	var top: float = float(cy * Config.TILE)
	for y: int in range(maxi(floori((box.position.y - top) / f), 0), mini(ceili((box.end.y - top) / f), WorldData.FINE)):
		for x: int in range(maxi(floori((box.position.x - left) / f), 0), mini(ceili((box.end.x - left) / f), WorldData.FINE)):
			if (mask & (1 << (y * WorldData.FINE + x))) != 0:
				return true
	return false


## Whether what blocks tile `c` (a blocked one: blocked_cells) is in `box`: a fine one may be free just there.
static func stands_in(data: WorldData, c: Vector2i, box: Rect2) -> bool:
	var mask: int = _fine_of(data, c)
	return mask < 0 or _in_fine(mask, c.x, c.y, box)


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
		var mask: int = _fine_of(data, cell)
		if mask < 0:
			out.append(Rect2(Vector2(cell) * t, Vector2(t, t)))
			continue
		for i: int in WorldData.FINE * WorldData.FINE:
			var r: Rect2 = Rect2(Vector2(cell) * t + Vector2(i % WorldData.FINE, i / WorldData.FINE) * FINE_PX, Vector2(FINE_PX, FINE_PX))
			if (mask & (1 << i)) != 0 and r.intersects(box):
				out.append(r)
	for band: Rect2 in side_bands(data):
		if band.intersects(box):
			out.append(band)
	return out


## R93: the sub-cell bits of cell `c` (-1: it blocks whole, or not at all).
static func _fine_of(data: WorldData, c: Vector2i) -> int:
	if not data.in_bounds(c) or (data.blocked_grid()[c.y * data.size.x + c.x] & WorldData.BLOCK_FINE) == 0 or data.blockers.has(c):
		return -1
	return data.fine[c.y * data.size.x + c.x]


## True if a character may stand at `pos` (feet box inside the bounds, on no obstacle).
## Perf [7]: obstacles' answer without building it (_blocked_in, the side bands one by one).
static func can_stand(data: WorldData, pos: Vector2) -> bool:
	var box: Rect2 = feet_box(pos)
	if not move_bounds(data).encloses(box):
		return false
	var t: float = float(Config.TILE)
	if _blocked_in(data, floori(box.position.x / t), ceili(box.end.x / t) - 1, floori(box.position.y / t), ceili(box.end.y / t) - 1, box):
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


## Whether the feet get from the middle of tile `c` to the middle of its neighbour `n`. Beside a finely divided tile (WorldData.fine) both
## middles may be open with a fence between them. `first`: the walker stands on `c`, perhaps beside its blocked middle.
static func passes(data: WorldData, c: Vector2i, n: Vector2i, first: bool = false) -> bool:
	var to: Vector2 = (Vector2(n) + Vector2(0.5, 0.5)) * Config.TILE
	if not can_stand(data, to):
		return false
	if data.fine.is_empty() or not data.fine.has(data.index_of(c)) and not data.fine.has(data.index_of(n)):
		return true
	var from: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
	if first and not can_stand(data, from):
		return true
	for part: float in [0.25, 0.5, 0.75]:
		if not can_stand(data, from.lerp(to, part)):
			return false
	return true


## The middles of the tiles on the shortest 4-way walk from the feet at `pos` to the nearest tile where `goal` (a Callable of the feet) says yes,
## over tiles where `through` does ("no Callable": any), among the nearest `most` tiles. Empty: none. A search, not for every tick.
static func way_to(data: WorldData, pos: Vector2, goal: Callable, most: int, through: Callable = Callable()) -> PackedVector2Array:
	var s: Search = Search.new(pos, goal, most, through)
	s.grow(data, most)
	return s.way


## way_to a part at a time: grow() each tick till it says it is done, `way` is what it found. `by_feet`: the first step is taken from where the feet
## stand, not from the middle of their tile (across a fence from it a hound walked at the fence for good); with no such way, as without it.
class Search:
	extends RefCounted
	var way: PackedVector2Array = []
	var _pos: Vector2
	var _from: Vector2i
	var _goal: Callable
	var _most: int
	var _through: Callable
	var _by_feet: bool
	var _parent: Dictionary[Vector2i, Vector2i] = {}
	var _queue: Array[Vector2i] = []
	var _i: int = 0

	func _init(pos: Vector2, goal: Callable, most: int, through: Callable = Callable(), by_feet: bool = false) -> void:
		_pos = pos
		_from = Vector2i((pos / Config.TILE).floor())
		_goal = goal
		_most = most
		_through = through
		_by_feet = by_feet
		_begin()

	func _begin() -> void:
		_i = 0
		_parent = {_from: _from}
		_queue = [_from]

	## `tiles` more. True: done.
	func grow(data: WorldData, tiles: int) -> bool:
		var parent: Dictionary[Vector2i, Vector2i] = _parent
		var queue: Array[Vector2i] = _queue
		var end: int = mini(_i + tiles, _most)
		while _i < queue.size() and _i < end:
			var c: Vector2i = queue[_i]
			_i += 1
			if c != _from and _goal.call((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE):
				while c != _from:
					way.append((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE)
					c = parent[c]
				way.reverse()
				return true
			for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT] as Array[Vector2i]:
				var n: Vector2i = c + d
				if parent.has(n) or not data.in_bounds(n) or not (_straight_to(data, n) if _by_feet and c == _from else Movement.passes(data, c, n, c == _from)):
					continue
				if _through.is_valid() and not _through.call((Vector2(n) + Vector2(0.5, 0.5)) * Config.TILE):
					continue
				parent[n] = c
				queue.append(n)
		if _i < queue.size() and _i < _most:
			return false
		if not _by_feet:
			return true
		_by_feet = false
		_begin()
		return false

	## Whether the feet get straight to the middle of tile `n` beside theirs.
	func _straight_to(data: WorldData, n: Vector2i) -> bool:
		for part: float in [0.25, 0.5, 0.75, 1.0]:
			if not Movement.can_stand(data, _pos.lerp((Vector2(n) + Vector2(0.5, 0.5)) * Config.TILE, part)):
				return false
		return true


## The step (-1, 0, 1 an axis) from `pos` toward the first place of `way`, places within a pixel taken off it; ZERO: the way is walked.
static func along(way: PackedVector2Array, pos: Vector2) -> Vector2i:
	while not way.is_empty():
		var d: Vector2 = way[0] - pos
		if absf(d.x) > 1.0 or absf(d.y) > 1.0:
			return Vector2i(0 if absf(d.x) <= 1.0 else int(signf(d.x)), 0 if absf(d.y) <= 1.0 else int(signf(d.y)))
		way.remove_at(0)
	return Vector2i.ZERO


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
	if p != pos + d and not data.fine.is_empty() and _near_fine(data, p):  # whole vectors: a sum of floats would differ by its 64 bits
		return _slide(data, pos, p, d)
	return p


## R93: whether a fine cell lies within a slide's reach of someone at `pos`.
static func _near_fine(data: WorldData, pos: Vector2) -> bool:
	var grid: PackedByteArray = data.blocked_grid()
	var box: Rect2 = feet_box(pos).grow(FINE_PX)
	for cy: int in range(maxi(floori(box.position.y / Config.TILE), 0), mini(ceili(box.end.y / Config.TILE), data.size.y)):
		for cx: int in range(maxi(floori(box.position.x / Config.TILE), 0), mini(ceili(box.end.x / Config.TILE), data.size.x)):
			if (grid[cy * data.size.x + cx] & WorldData.BLOCK_FINE) != 0:
				return true
	return false


## R93: the step from `pos` by `d` was stopped at `p` beside a fine cell: on along the stairs of its edge.
##   one axis pressed   it goes to the nearer side the way is free again from, at most SLIDE_PX off, at SLIDE_SHARE of the speed
##   a diagonal         the axis that is open (OPEN_PX: no stair right ahead) goes first; with neither open, back over the one stair that opens
##                      the other axis (none: he stands square before the wall)
## Only from what stands around him and the step itself, so the host and a predicting client go the same way.
static func _slide(data: WorldData, pos: Vector2, p: Vector2, d: Vector2) -> Vector2:
	if d.x == 0.0 or d.y == 0.0:
		var main: int = 0 if d.x != 0.0 else 1
		if p[main] != pos[main]:
			return p  # it got on, if only a part
		var ahead: Vector2 = Vector2.ZERO
		ahead[main] = signf(d[main])
		var plus: float = _free_from(data, pos, 1 - main, 1.0, ahead, SLIDE_PX)
		var minus: float = _free_from(data, pos, 1 - main, -1.0, ahead, SLIDE_PX)
		if plus == INF and minus == INF:
			return p
		return _nudge(data, pos, 1 - main, plus if plus <= minus else -minus, absf(d[main]))
	var way: Vector2 = Vector2(signf(d.x), signf(d.y))
	var room: Vector2 = Vector2(_reach(data, pos, way.x, 0), _reach(data, pos, way.y, 1))
	if room.x >= OPEN_PX or (room.y < OPEN_PX and room.x > 0.0 and room.y > 0.0):
		return p
	if room.y >= OPEN_PX:  # that one first: the other would run him onto the stair he is about to pass
		p.y = _move_axis(data, pos, d.y, 1)
		p.x = _move_axis(data, Vector2(pos.x, p.y), d.x, 0)
		return p
	# In a corner of the stairs, or on his way out of one: decided from where he would be pressed into it, so the next tick decides the same.
	var nook: Vector2 = pos + room * way
	var up: Vector2 = Vector2(nook.x, nook.y - way.y * FINE_PX)
	var aside: Vector2 = Vector2(nook.x - way.x * FINE_PX, nook.y)
	var over_y: bool = can_stand(data, up) and _reach(data, up, way.x, 0) >= OPEN_PX
	var over_x: bool = can_stand(data, aside) and _reach(data, aside, way.y, 1) >= OPEN_PX
	if over_y:
		return _nudge(data, pos, 1, up.y - pos.y, absf(d.y))
	return _nudge(data, pos, 0, aside.x - pos.x, absf(d.x)) if over_x else p


## How far (px, at most OPEN_PX) someone at `pos` gets along `axis` toward `side`.
static func _reach(data: WorldData, pos: Vector2, side: float, axis: int) -> float:
	return absf(_move_axis(data, pos, side * OPEN_PX, axis) - pos[axis])


## How far (px, at most `most`) from `pos` along `axis` toward `side` a step `ahead` is free, with nothing in between; INF: it is not. Edges lie on
## whole px, so the places looked at do too.
static func _free_from(data: WorldData, pos: Vector2, axis: int, side: float, ahead: Vector2, most: int) -> float:
	for n: int in range(1, most + 1):
		var at: Vector2 = pos
		at[axis] = floorf(pos[axis] + n) if side > 0.0 else ceilf(pos[axis] - n)
		if not can_stand(data, at):
			return INF
		if can_stand(data, at + ahead):
			return absf(at[axis] - pos[axis])
	return INF


## `pos` moved toward `by` px along `axis`, at most a step's share.
static func _nudge(data: WorldData, pos: Vector2, axis: int, by: float, step_px: float) -> Vector2:
	var out: Vector2 = pos
	out[axis] += clampf(by, -step_px * SLIDE_SHARE, step_px * SLIDE_SHARE)
	return out if can_stand(data, out) else pos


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
			var bits: int = grid[cy * w + cx] if cx >= 0 and cy >= 0 and cx < w and cy < h else 0
			if bits == 0 and not pillars:
				continue
			if (bits & WorldData.BLOCK_FINE) != 0:
				target[axis] = _stop_fine(data.fine[cy * w + cx], cx, cy, before, box, target[axis], amount, axis)
				continue
			if cx >= bx0 and cx <= bx1 and cy >= by0 and cy <= by1:
				continue
			if (bits & WorldData.BLOCK_WALK) != 0 \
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


## R93: the same for the sub-cells (`mask`) of fine cell (cx, cy): each is an obstacle of its own, passed over too (a dash goes a sub-cell a tick).
static func _stop_fine(mask: int, cx: int, cy: int, before: Rect2, after: Rect2, v: float, amount: float, axis: int) -> float:
	var sweep: Rect2 = before.merge(after)
	for i: int in WorldData.FINE * WorldData.FINE:
		if (mask & (1 << i)) == 0:
			continue
		var r: Rect2 = Rect2(cx * Config.TILE + (i % WorldData.FINE) * FINE_PX, cy * Config.TILE + (i / WorldData.FINE) * FINE_PX, FINE_PX, FINE_PX)
		if r.intersects(sweep) and not r.intersects(before):
			v = _stop_at(v, r, amount, axis)
	return v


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
