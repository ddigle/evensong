class_name DeepMason
extends RefCounted
## The hewn walls of a wide dungeon (Deep3D): rows of stones with their joints, each stone a block of its own, and worn lighter ones along the upper edge.
## Every joint follows from the wall's place and the row alone, so two tiles that ask for the stone between them get the same one. All in dots.
##
## The first dungeon's stones are one course high; the second one's are larger, two courses go together.

const DOT: float = DeepCut.DOT
const TILE: int = 32
## IMPL (the shapes the art was made for): a wall is looked along for so many tiles each way (what runs on farther ends this far outside), the first row
## is half a course, and a block's joints lie this far apart by the least and by the most.
const LOOK: int = 4
const BEYOND: int = 200
const HALF: int = 10
const ROW: int = 20
const JOINTS: int = 64
const SMALL: Vector2i = Vector2i(14, 45)
const LARGE: Vector2i = Vector2i(24, 45)
const RIM: Vector2i = Vector2i(12, 40)
const ARCH_FREE: float = 2.2  ## stones lower than this (units) end beside the arch
const RAW_BACK: float = 0.72
const SLOPES: float = 0.05  ## a wall whose two ends differ by more (units) climbs
## PROVISIONAL (by eye): where in a tile (dots along) a wall that climbs is broken off, and how high (dots) what is left of it is at the floor. Broken off nearer to a tile's
## end, the stones hide more of who stands behind, or more of the rock behind them shows.
const BREAKS: Vector2i = Vector2i(10, 18)
const LAST: int = 12
const LEAST: int = 9  ## dots: a stone is not narrower (as _joints has it), where one is cut off by a step of the wall
## PROVISIONAL (by eye): so far (dots) the stones reach over broken rock beside them, row about row: cut off straight the ore was a board set into the wall. Some of its
## lumps sit on them.
const TEETH: Array[Vector2i] = [Vector2i(0, 2), Vector2i(6, 11)]

## IMPL: so many of the columns at the right edge of a stone's picture are its joint.
const JOINT: int = 3

var cut: DeepCut
var plan: DeepPlan
var _side: DeepCut.Facing
var _plane: float
var _tile: Vector2i
var _turned: bool


func _init(p_cut: DeepCut) -> void:
	cut = p_cut
	plan = cut.plan


## The face of rock (x, y) to `side`, which stands at `plane` and begins at `s0` along it; its stones begin `low` units up.
func wall(x: int, y: int, side: DeepCut.Facing, plane: float, s0: int, low: float) -> void:
	_stand_at(x, y, side, plane)
	var l: Vector2 = cut.edge(x, y, side)
	_behind(l, s0, low)
	_rows(l, s0, low)
	if _in_steps(l):
		_steps(l, s0)
		return
	_rim(l, s0)
	if side == DeepCut.Facing.SOUTH:
		_half_steps(l.x, s0)


## The same rock's edge to the north alone: nobody sees the wall under it.
func far_edge(x: int, y: int, plane: float) -> void:
	_stand_at(x, y, DeepCut.Facing.NORTH, plane)
	_rim(cut.edge(x, y, _side), x)


func _stand_at(x: int, y: int, side: DeepCut.Facing, plane: float) -> void:
	_side = side
	_plane = plane
	_tile = Vector2i(x, y)
	_turned = DeepCut.turned(side)


## Broken rock shows in the joints.
func _behind(l: Vector2, s0: int, low: float) -> void:
	var row: float = DeepCut.RAW_ROW + DeepWalls.FACE_ROWS
	var u: float = posmod(s0 * TILE + int(DeepPlan.hash01(int(_plane), _side * 31) * 23) * TILE, int(DeepCut.SIZE.x))
	var back: float = 1.0 if _in_steps(l) else RAW_BACK  # one sees more of it over them
	var c: Color = Color(back, back, back)
	cut.solid.quad(_on(s0, low, 0.0), _on(s0 + 1, low, 0.0), _on(s0 + 1, l.y, 0.0), _on(s0, l.x, 0.0), DeepCut.OUT[_side], DeepCut.uv(u, row - low / DOT),
		DeepCut.uv(u + TILE, row - low / DOT), DeepCut.uv(u + TILE, row - l.y / DOT), DeepCut.uv(u, row - l.x / DOT), c, c, c, c, _turned)


func _on(s: float, up: float, out: float) -> Vector3:
	return DeepCut.on(_side, _plane, s, up, out)


func _rows(l: Vector2, s0: int, low: float) -> void:
	var key: int = int(_plane) * 4 + _side
	var high: float = minf(l.x, l.y)
	for row: int in 1 + DeepPlan.MOST + DeepPlan.MORE:
		var v0: int = 0 if row == 0 else HALF + (row - 1) * ROW
		var v1: int = HALF + row * ROW
		if high < v1 * DOT - 0.01:
			break
		if v0 * DOT < low - 0.01:
			continue
		if plan.second and row == 4 and _side == DeepCut.Facing.SOUTH and cut.over_stairs(_tile.x, _tile.y):
			_over_the_arch(s0, v0, v1, key)
		elif plan.second and row > 0:
			if row % 2 == 1:
				_large(s0, row, v0, v1, key, high >= (v1 + ROW) * DOT - 0.01)
		else:
			var run: Vector2i = _run(v1 * DOT)
			var js: PackedInt32Array = _joints_of(s0, run, row, key, SMALL, not DeepCut.across(_side))
			var ends: Vector2i = _toothed(run, v1 * DOT, row, key)
			for i: int in js.size() - 1:
				if js[i] >= s0 * TILE and js[i] < s0 * TILE + TILE:
					_stone(js[i] if i > 0 else ends.x, js[i + 1] if i < js.size() - 2 else ends.y, v0, v1, &"half" if row == 0 else &"stone", js[i] * 3 + row, key,
						i == js.size() - 2 and _stands_out(run.y))


func _over_the_arch(s0: int, v0: int, v1: int, key: int) -> void:
	var from: int = plan.stairs.position.x * TILE
	var at: PackedInt32Array = [from, from + 21, from + 43, plan.stairs.end.x * TILE]
	for i: int in 3:
		if at[i] >= s0 * TILE and at[i] < s0 * TILE + TILE:
			_stone(at[i], at[i + 1], v0, v1, &"stone", at[i], key)


## Two courses at once: one large block, or one long stone over or under two short ones.
func _large(s0: int, row: int, v0: int, v1: int, key: int, both: bool) -> void:
	var run: Vector2i = _run(v1 * DOT)
	var js: PackedInt32Array = _joints_of(s0, run, row, key, LARGE, not DeepCut.across(_side))
	var ends: Array[Vector2i] = [_toothed(run, v1 * DOT, row, key), _toothed(run, (v1 + ROW) * DOT, row + 1, key)]
	var block: Vector2i = _toothed(run, (v1 + ROW) * DOT, (row + 1) >> 1, key)  # two rows high: block about block. By its upper row all of them were the short ones.
	var upper: Vector2i = _run((v1 + ROW) * DOT) if plan.turned and both else run
	for i: int in js.size() - 1:
		var a: int = js[i]
		var b: int = js[i + 1]
		var which: int = a * 3 + row
		var its: Vector2i = _held(a, b, upper)
		if its.x < its.y and its != Vector2i(a, b) and its.x >= s0 * TILE and its.x < s0 * TILE + TILE and both:
			_stone(ends[1].x if its.x == run.x else its.x, ends[1].y if its.y == run.y else its.y, v0 + ROW, v1 + ROW, &"stone", which + 130, key, _stands_out(its.y))
		if a < s0 * TILE or a >= s0 * TILE + TILE:
			continue
		var chance: float = DeepPlan.hash01(a + 5, key + row)
		var parted: int = a + int((b - a) * (0.36 + 0.28 * DeepPlan.hash01(a, key + 3)))
		var corner: bool = i == js.size() - 2 and _stands_out(run.y)
		if both and its == Vector2i(a, b) and chance < 0.45:
			_stone(a if i > 0 else block.x, b if i < js.size() - 2 else block.y, v0, v0 + 2 * ROW, &"block", which, key, corner)
			continue
		for k: int in 2 if both and its == Vector2i(a, b) else 1:
			var from: int = a if i > 0 else ends[k].x
			var to: int = b if i < js.size() - 2 else ends[k].y
			if (k == 0) == (chance < 0.72) and b - a > 29:
				_stone(from, parted, v0 + k * ROW, v1 + k * ROW, &"stone", which + k, key)
				_stone(parted, to, v0 + k * ROW, v1 + k * ROW, &"stone", which + k + 50, key, corner)
			else:
				_stone(from, to, v0 + k * ROW, v1 + k * ROW, &"stone", which + k + 90, key, corner)


## What a stone from `a` to `b` has of `upper`, as far as the wall is high enough for its upper row: a step of the wall cuts it off there, and the stone beside it
## takes what would be too narrow (then `x` is not under `y`).
static func _held(a: int, b: int, upper: Vector2i) -> Vector2i:
	if b - upper.x < LEAST or upper.y - a < LEAST:
		return Vector2i.ZERO
	return Vector2i(a if a - upper.x >= LEAST else upper.x, b if upper.y - b >= LEAST else upper.y)


func _in_steps(l: Vector2) -> bool:
	return plan.turned and _side == DeepCut.Facing.EAST and absf(l.x - l.y) > SLOPES


## With the ground turned an east wall that climbs is broken off in steps, one to a tile: with its coping along the slope, down to the floor, it was taken for a way up, and with
## two to a tile for stairs. A step goes from about the middle of one tile to about that of the next, as high as the slope between them: the stones over the last whole row,
## cut off level, and a stone of the coping on them.
func _steps(l: Vector2, s0: int) -> void:
	var key: int = int(_plane) * 4 + _side
	var mid: int = BREAKS.x + int(DeepPlan.hash01(s0 * 5, key + 507) * (BREAKS.y - BREAKS.x))
	var at: Vector2 = l / DOT
	for k: int in 2:
		var a: int = 0 if k == 0 else mid
		var b: int = mid if k == 0 else TILE
		var v: int = maxi(roundi(at.x if k == 0 else at.y), LAST)
		for row: int in 1 + DeepPlan.MOST + DeepPlan.MORE:
			var v0: int = 0 if row == 0 else HALF + (row - 1) * ROW
			if HALF + row * ROW > minf(at.x, at.y) + 0.3 and v0 < v:
				_cut_stone(s0, a, b, Vector2i(v0, HALF + row * ROW), v, s0 * 7 + row * 3 + k, key)
		var from: int = (s0 * TILE + a) * 3
		var tone: float = 0.86 + 0.14 * DeepPlan.hash01(from, key + 505)
		var up: int = 1 + int(DeepPlan.hash01(from + 1, key) * 2)
		var r: Rect2 = DeepCut.pick(&"rim", from, key + 503)
		_box(s0 * TILE + a, s0 * TILE + b, v + up - 8, v + up, -(9 + int(DeepPlan.hash01(from, key + 509) * 4)) * DOT, 2.0 * DOT, r, 9, 8, Color(tone, tone, tone), DeepCut.OUT[_side],
			r.position.y + 9, b == TILE and _stands_out(s0 * TILE + b))


## A stone from `a` to `b` along tile `s0`, `rows.x` to `rows.y` up, cut off level at `top` (dots).
func _cut_stone(s0: int, a: int, b: int, rows: Vector2i, top: int, which: int, key: int) -> void:
	var r: Rect2 = DeepCut.pick(&"half" if rows.x == 0 else &"stone", which, key + 7)
	var corner: bool = b == TILE and _stands_out((s0 + 1) * TILE)
	var c: Color = _tint(Vector2i(which, key) if not corner else _at_corner((s0 + 1) * TILE, rows.x))
	var mid: int = a + (b - a) / 2
	var low: float = rows.x * DOT
	var high: float = mini(top, rows.y) * DOT
	var v0: float = r.position.y + rows.y - rows.x
	var v1: float = r.position.y + rows.y - mini(top, rows.y)
	for half: int in 2:
		var p: int = a if half == 0 else mid
		var q: int = mid if half == 0 else b
		var u: float = r.position.x if half == 0 else r.end.x - (q - p) - (JOINT if corner else 0)
		var s: float = s0 + p * DOT
		var e: float = s0 + q * DOT
		cut.solid.quad(_on(s, low, DOT), _on(e, low, DOT), _on(e, high, DOT), _on(s, high, DOT), DeepCut.OUT[_side], DeepCut.uv(u, v0), DeepCut.uv(u + q - p, v0),
			DeepCut.uv(u + q - p, v1), DeepCut.uv(u, v1), c * _dark(s, low), c * _dark(e, low), c * _dark(e, high), c * _dark(s, high), _turned)


## Worn lighter stones along the upper edge; where it climbs they lie along the slope (but _in_steps).
func _rim(l: Vector2, s0: int) -> void:
	var key: int = int(_plane) * 4 + _side + 500
	if absf(l.x - l.y) > SLOPES:
		if not plan.turned:
			_slant(s0, l, 0, TILE, s0 * TILE * 3, key + 3)
			return
		var mid: int = 13 + int(DeepPlan.hash01(s0 * 5, key + 7) * 7)
		_slant(s0, l, 0, mid, s0 * TILE * 3, key + 3)
		_slant(s0, l, mid, TILE, s0 * TILE * 3 + 1, key + 3)
		return
	var js: PackedInt32Array = _joints_of(s0, _level(), 9, key, RIM, false)
	for i: int in js.size() - 1:
		var a: int = js[i]
		if a < s0 * TILE or a >= s0 * TILE + TILE or DeepPlan.hash01(a * 3, key) < 0.04:
			continue
		var v: int = roundi(l.x / DOT)
		if js[i + 1] > s0 * TILE + TILE:  # it reaches into the next tile: not higher than that one
			var next: Vector2i = _tile + DeepCut.along(_side)
			var its: Vector2 = cut.edge(next.x, next.y, _side)
			v = mini(v, roundi(lerpf(its.x, its.y, clampf(js[i + 1] * DOT - s0 - 1.0, 0.0, 1.0)) / DOT) + 5)
		var up: int = 2 + int(DeepPlan.hash01(a * 3 + 1, key) * 3)
		var r: Rect2 = DeepCut.pick(&"rim", a * 3, key + 3)
		var tone: float = 0.86 + 0.14 * DeepPlan.hash01(a * 3, key + 5)
		var back: int = (6 if _side == DeepCut.Facing.SOUTH else 9) + int(DeepPlan.hash01(a * 3, key + 9) * 4)
		_box(a, js[i + 1], v + up - 8, v + up, -back * DOT, (2 + int(DeepPlan.hash01(a * 3 + 2, key) * 2)) * DOT, r, 9, 8, Color(tone, tone, tone),
			DeepCut.OUT[_side], r.position.y + 9, i == js.size() - 2 and _stands_out(js[i + 1]))


## Where the wall goes up by a course a broken stone lies in the corner: half a step.
func _half_steps(high: float, s0: int) -> void:
	var x: int = _tile.x
	var y: int = _tile.y
	for e: int in [-1, 1] as Array[int]:
		if not cut.hewn(x + e, y, _side) or absf(cut.edge(x + e, y, _side).x - high - DeepPlan.COURSE) > 0.02:
			continue
		var wide: int = 13 + int(DeepPlan.hash01(x + e, y + 33) * 8)
		var a: int = s0 * TILE if e < 0 else s0 * TILE + TILE - wide
		var tone: float = 0.80 + 0.12 * DeepPlan.hash01(x, y + 35)
		var r: Rect2 = DeepCut.pick(&"half", x * 7, y)
		_box(a, a + wide, roundi(high / DOT), roundi(high / DOT) + 11, -0.36, 2.0 * DOT, r, 0, 11, Color(tone, tone, tone), DeepCut.OUT[_side], r.position.y)


## The two ends of the wall's part `run` and the joints between them near tile `s0`.
func _joints_of(s0: int, run: Vector2i, row: int, key: int, apart: Vector2i, longer: bool) -> PackedInt32Array:
	var out: PackedInt32Array = [run.x]
	out.append_array(_joints(maxi(run.x, s0 * TILE - 3 * TILE), mini(run.y, s0 * TILE + 4 * TILE), row, key, apart, longer))
	out.append(run.y)
	return out


## Joints of row `row` of wall `key` between two dots. `longer`: a side wall is seen along its face, and there short stones look like boards.
func _joints(lo: int, hi: int, row: int, key: int, apart: Vector2i, longer: bool) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for k: int in range(floori(lo / float(JOINTS)) - 1, floori(hi / float(JOINTS)) + 2):
		var a: int = k * JOINTS + int(DeepPlan.hash01(k + key * 13, row * 7 + 3) * 22) - 11
		var w: int = (k + 1) * JOINTS + int(DeepPlan.hash01(k + 1 + key * 13, row * 7 + 3) * 22) - 11 - a
		var m: int = 2 if w <= apart.y * 2 and (DeepPlan.hash01(k + key, row + 71) < 0.6 or w < apart.x * 3 + 6) else 3
		if w / m > apart.y:
			m += 1
		if longer:
			m = 1 if DeepPlan.hash01(k + key, row + 71) < 0.45 else 2
		for q: int in m:
			var j: int = a if q == 0 else a + int(w * (q + (DeepPlan.hash01(k * 5 + q, row + key * 3) - 0.5) * 0.36) / m)
			if j >= lo + 9 and j <= hi - 9:
				out.append(j)
	return out


## The ends of the wall that stones `need` units high may use.
func _run(need: float) -> Vector2i:
	return _ends(func(c: Vector2i) -> bool:
		if not cut.hewn(c.x, c.y, _side) or need < ARCH_FREE and _side == DeepCut.Facing.SOUTH and cut.over_stairs(c.x, c.y):
			return false
		var l: Vector2 = cut.edge(c.x, c.y, _side)
		return minf(l.x, l.y) >= need - 0.01)


## Whether the rock's own corner is at dot `s`, the far end of this wall: seen over its corner both its faces show there. Each of their stones ended with its joint, and
## the two together drew a broad black line down the corner. There they meet without one, as one stone that lies in both walls.
func _stands_out(s: int) -> bool:
	if not plan.turned or _side != DeepCut.Facing.SOUTH and _side != DeepCut.Facing.EAST or posmod(s, TILE) != 0:
		return false
	var c: Vector2i = Vector2i(s / TILE - 1, _tile.y) if DeepCut.across(_side) else Vector2i(_tile.x, s / TILE - 1)
	return cut.hewn(c.x, c.y, DeepCut.Facing.SOUTH) and cut.hewn(c.x, c.y, DeepCut.Facing.EAST)


## `run` of row `row`, and how far its stones reach over the broken rock at either end, where that is as high as they are.
func _toothed(run: Vector2i, need: float, row: int, key: int) -> Vector2i:
	var far: Vector2i = TEETH[posmod(row, 2)]
	return Vector2i(run.x - (_tooth(far, run.x, row + key) if _broken(run.x / TILE - 1, need) else 0), run.y + (_tooth(far, run.y, row + key) if _broken(run.y / TILE, need) else 0))


static func _tooth(far: Vector2i, at: int, which: int) -> int:
	return far.x + int(DeepPlan.hash01(at + 7, which * 5 + 3) * (far.y - far.x + 1))


## Whether the rock `s` tiles along this wall is broken there, flush with it and `need` units high.
func _broken(s: int, need: float) -> bool:
	var c: Vector2i = Vector2i(s, _tile.y) if DeepCut.across(_side) else Vector2i(_tile.x, s)
	var before: Vector2i = c + DeepShape.STEPS[_side]
	if not plan.inside(c.x, c.y) or not plan.rock(c.x, c.y) or cut.hewn(c.x, c.y, _side) or plan.rock(before.x, before.y):
		return false
	var l: Vector2 = cut.edge(c.x, c.y, _side)
	return minf(l.x, l.y) >= need - 0.01


## The ends of the upper edge that runs on level: a rim stone never reaches over a step of the wall.
func _level() -> Vector2i:
	var l: Vector2 = cut.edge(_tile.x, _tile.y, _side)
	return _ends(func(c: Vector2i) -> bool: return cut.hewn(c.x, c.y, _side) and cut.edge(c.x, c.y, _side).is_equal_approx(l))


func _ends(goes_on: Callable) -> Vector2i:
	var way: Vector2i = DeepCut.along(_side)
	var lo: int = 0
	var hi: int = 1
	while lo > -LOOK and goes_on.call(_tile + way * (lo - 1)):
		lo -= 1
	while hi < LOOK + 1 and goes_on.call(_tile + way * hi):
		hi += 1
	var s0: int = _tile.x if DeepCut.across(_side) else _tile.y
	return Vector2i((s0 + lo) * TILE - (0 if lo > -LOOK else BEYOND), (s0 + hi) * TILE + (0 if hi < LOOK + 1 else BEYOND))


## How dark a place on the wall is: at its foot, in an inner corner.
func _dark(s: float, up: float) -> float:
	var k: float = 0.66 + 0.34 * smoothstep(0.0, 0.9, up)
	var way: Vector2i = DeepCut.along(_side)
	var f: Vector2i = _tile + DeepShape.STEPS[_side]
	var s0: float = _tile.x if DeepCut.across(_side) else _tile.y
	if plan.rock(f.x - way.x, f.y - way.y):
		k *= 0.62 + 0.38 * smoothstep(0.0, 0.75, s - s0)
	if plan.rock(f.x + way.x, f.y + way.y):
		k *= 0.62 + 0.38 * smoothstep(0.0, 0.75, s0 + 1.0 - s)
	return k


## A stone from `a` to `b` along the wall, `v0` to `v1` up; `h1`, `h2`: its chance. Each stands out of the wall and leans as it likes; those of a side wall
## are all in one plane, or their ends crowd into a fence of slats. `corner`: it ends at the rock's own corner (_stands_out) and has the other wall's colour.
func _stone(a: int, b: int, v0: int, v1: int, sort: StringName, h1: int, h2: int, corner: bool = false) -> void:
	var flat: bool = DeepCut.across(_side)
	var r: Rect2 = DeepCut.pick(sort, h1, h2 + 7)
	var out: float = (1 + int(DeepPlan.hash01(h1 + 3, h2) * 2.3) if flat else 1) * DOT
	var lean: Vector3 = Vector3(DeepPlan.hash01(h1, h2 + 2) - 0.5, DeepPlan.hash01(h1, h2 + 4) - 0.5, DeepPlan.hash01(h1, h2 + 6) - 0.5) * (0.22 if flat else 0.08)
	_box(a, b, v0, v1, 0.0, out, r, 0, v1 - v0, _tint(_at_corner(b, v0) if corner else Vector2i(h1, h2)), (DeepCut.OUT[_side] + lean).normalized(), r.position.y, corner)


## The chance of a stone that ends at the rock's own corner, dot `s` along this wall and `v0` up: the same in both its walls.
func _at_corner(s: int, v0: int) -> Vector2i:
	var flat: bool = DeepCut.across(_side)
	return Vector2i(s if flat else int(_plane) * TILE, (int(_plane) * TILE if flat else s) * 7 + v0)


## The colour of a stone of chance `of`.
func _tint(of: Vector2i) -> Color:
	var t: float = DeepPlan.hash01(of.x, of.y + 19)
	var tone: float = 0.70 + 0.24 * t + (0.06 if t > 0.8 else 0.0)
	var warm: float = (DeepPlan.hash01(of.x + 1, of.y + 23) - 0.5) * 0.11
	var by_side: float = 0.80 if _side == DeepCut.Facing.EAST else (1.06 if _side == DeepCut.Facing.WEST else 1.0)  # the room turns: one side dark, one light
	return Color(tone + warm, tone, tone - warm) * by_side


## A block: `a` to `b` along the wall, `v0` to `v1` up, from `deep` to `out` out of it. Picture `r`'s left and right halves are used whatever its width, so no
## stone is cut in the middle of its edge; `lid` rows of it are the block's top, `front` rows from row `fy` on its face. At a `corner` its face has no joint, and
## the south wall's reaches round the east wall's, with the picture's lit left edge.
func _box(a: int, b: int, v0: int, v1: int, deep: float, out: float, r: Rect2, lid: int, front: int, tint: Color, normal: Vector3, fy: float, corner: bool = false) -> void:
	if corner and _side == DeepCut.Facing.SOUTH:
		b += 2 if lid > 0 else 1
	var low: float = v0 * DOT
	var top: float = v1 * DOT
	var mid: int = a + (b - a) / 2
	for half: int in 2:
		var p: int = a if half == 0 else mid
		var q: int = mid if half == 0 else b
		var wide: int = q - p
		var u: float = r.position.x if half == 0 else r.end.x - wide - (JOINT if corner else 0)
		var s: float = p * DOT
		var e: float = q * DOT
		var c2: Color = tint * _dark(e, top)
		var c3: Color = tint * _dark(s, top)
		if _side != DeepCut.Facing.NORTH:
			cut.solid.quad(_on(s, low, out), _on(e, low, out), _on(e, top, out), _on(s, top, out), normal, DeepCut.uv(u, fy + front), DeepCut.uv(u + wide, fy + front),
				DeepCut.uv(u + wide, fy), DeepCut.uv(u, fy), tint * _dark(s, low), tint * _dark(e, low), c2, c3, _turned)
		var t0: float = r.position.y if lid > 0 else fy
		var t1: float = r.position.y + lid if lid > 0 else fy + minf(1.0, (out - deep) / DOT)
		if lid == 0 and out - deep > 4.0 * DOT:  # a broken stone's top is a rim stone's
			var rim: Rect2 = DeepCut.pick(&"rim", a, _tile.y)
			t0 = rim.position.y
			t1 = t0 + 9.0
			u = rim.position.x if half == 0 else rim.end.x - wide
		cut.solid.quad(_on(s, top, out), _on(e, top, out), _on(e, top, deep), _on(s, top, deep), Vector3.UP, DeepCut.uv(u, t1), DeepCut.uv(u + wide, t1),
			DeepCut.uv(u + wide, t0), DeepCut.uv(u, t0), c3, c2, c2, c3, _turned)
	var thick: float = minf((out - deep) / DOT, 12.0)
	for end: int in 2:
		var s: float = (a if end == 0 else b) * DOT
		var u: float = r.position.x if end == 0 or corner else r.end.x - 1.0 - thick
		var c: Color = tint * 0.86 * _dark(s, (v0 + v1) * 0.5 * DOT)
		cut.solid.quad(_on(s, low, deep), _on(s, low, out), _on(s, top, out), _on(s, top, deep), _way() * (end * 2 - 1), DeepCut.uv(u, fy + front - 1),
			DeepCut.uv(u + thick, fy + front - 1), DeepCut.uv(u + thick, fy), DeepCut.uv(u, fy), c, c, c, c, _turned == (end == 1))


func _way() -> Vector3:
	return Vector3.RIGHT if DeepCut.across(_side) else Vector3.BACK


## The coping of a wall that climbs with the camera's look, from `a` to `b` (dots) of tile `s0`: a stone along the slope. With the old camera a tile has one,
## all alike.
func _slant(s0: int, l: Vector2, a: int, b: int, h1: int, h2: int) -> void:
	var r: Rect2 = DeepCut.pick(&"rim", h1, h2)
	var tone: float = 0.84 + 0.14 * DeepPlan.hash01(h1, h2 + 2) if plan.turned else 0.92
	var c: Color = Color(tone, tone, tone)
	var out: float = 2.0 * DOT
	var deep: float = -10.0 * DOT
	var ends: Vector2 = Vector2(lerpf(l.x, l.y, a / float(TILE)), lerpf(l.x, l.y, b / float(TILE)))
	var up: Vector2 = ends + Vector2.ONE * (2.0 + int(DeepPlan.hash01(h1, h2 + 4) * 2.0) if plan.turned else 3.0) * DOT
	var low: Vector2 = ends - Vector2.ONE * 5.0 * DOT
	var p: float = s0 + a * DOT
	var q: float = s0 + b * DOT
	var mid: float = (p + q) / 2.0
	var y0: float = r.position.y
	var joint: float = JOINT if b == TILE and _stands_out((s0 + 1) * TILE) else 0
	for half: int in 2:  # the picture's left and right halves, as _box has them: its ends are the stone's
		var f: Vector2 = Vector2(0.0, 0.5) if half == 0 else Vector2(0.5, 1.0)
		var u: float = r.position.x if half == 0 else r.end.x - (b - a) / 2.0 - joint if plan.turned else r.position.x + TILE / 2.0
		var v: float = u + (b - a) / 2.0
		var s: float = p if half == 0 else mid
		var e: float = mid if half == 0 else q
		var lows: Vector2 = Vector2(lerpf(low.x, low.y, f.x), lerpf(low.x, low.y, f.y))
		var ups: Vector2 = Vector2(lerpf(up.x, up.y, f.x), lerpf(up.x, up.y, f.y))
		cut.solid.quad(_on(s, lows.x, out), _on(e, lows.y, out), _on(e, ups.y, out), _on(s, ups.x, out), DeepCut.OUT[_side], DeepCut.uv(u, y0 + 17),
			DeepCut.uv(v, y0 + 17), DeepCut.uv(v, y0 + 9), DeepCut.uv(u, y0 + 9), c, c, c, c, _turned)
		cut.solid.quad(_on(s, ups.x, out), _on(e, ups.y, out), _on(e, ups.y, deep), _on(s, ups.x, deep), Vector3.UP, DeepCut.uv(u, y0 + 9),
			DeepCut.uv(v, y0 + 9), DeepCut.uv(v, y0), DeepCut.uv(u, y0), c, c, c, c, _turned)
	var x0: float = r.position.x
	for end: int in 2:
		var s: float = p if end == 0 else q
		var t: Color = c * 0.86
		cut.solid.quad(_on(s, low[end], deep), _on(s, low[end], out), _on(s, up[end], out), _on(s, up[end], deep), _way() * (end * 2 - 1), DeepCut.uv(x0, y0 + 16),
			DeepCut.uv(x0 + 12, y0 + 16), DeepCut.uv(x0 + 12, y0 + 9), DeepCut.uv(x0, y0 + 9), t, t, t, t, _turned == (end == 1))
