class_name DeepGround
extends RefCounted
## The two small pictures of a wide dungeon's grid that its floor's shader asks (ground.gdshader, small.gdshader), DeepWays.PER points to a tile:
##   ask   earth between and over the paving, where people go, sickness, water (in the third dungeon's own look: lava, 0.5 at its shore, half as much more a
##         tile within and less a tile off)
##   more  nearness of rock, ash, moss, dug earth

const PER: int = DeepWays.PER
const NEAR: int = 2  ## what lies farther (tiles) changes nothing here
## PROVISIONAL (by eye): how round a pool of lava's corners are, up to how far from its tiles' edge that counts, how far its shore wanders (tiles).
const ROUND: float = 0.8
const ROUND_TO: float = 0.55
const WANDERS: float = 0.15

var ask: PackedByteArray
var more: PackedByteArray
var _plan: DeepPlan
var _ways: DeepWays


func _init(plan: DeepPlan, ways: DeepWays) -> void:
	_plan = plan
	_ways = ways
	ask.resize(plan.size.x * plan.size.y * PER * PER * 4)
	more.resize(ask.size())


func picture(of: PackedByteArray) -> Image:
	return Image.create_from_data(_plan.size.x * PER, _plan.size.y * PER, false, Image.FORMAT_RGBA8, of)


## How broken the paving is at `p` (0..1), how sick.
func earth_at(p: Vector2) -> float:
	return ask[_index(p)] / 255.0


func sick_at(p: Vector2) -> float:
	return ask[_index(p) + 2] / 255.0


func _index(p: Vector2) -> int:
	return (clampi(int(p.y * PER), 0, _plan.size.y * PER - 1) * _plan.size.x * PER + clampi(int(p.x * PER), 0, _plan.size.x * PER - 1)) * 4


## The tiles in `area` anew. Several threads may each do their own rows.
func lay(area: Rect2i) -> void:
	area = area.intersection(Rect2i(Vector2i.ZERO, _plan.size))
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			_tile(x, y)


func _tile(x: int, y: int) -> void:
	var rocks: PackedVector2Array = []
	var dugs: PackedVector2Array = []
	var sick: PackedVector2Array = []
	var well: PackedVector2Array = []
	var melt: PackedVector2Array = []
	var dry: PackedVector2Array = []
	var by_floor: bool = false
	for j: int in range(-NEAR, NEAR + 1):
		for i: int in range(-NEAR, NEAR + 1):
			if _plan.third:
				(melt if _plan.lava.has(Vector2i(x + i, y + j)) else dry).append(Vector2(x + i, y + j))
			var beside: bool = absi(i) <= 1 and absi(j) <= 1
			if _plan.rock(x + i, y + j):
				if beside:
					rocks.append(Vector2(x + i, y + j))
				continue
			by_floor = by_floor or beside
			if _plan.dug(x + i, y + j):
				dugs.append(Vector2(x + i, y + j))
			if _plan.sick(x + i, y + j):
				sick.append(Vector2(x + i, y + j))
			else:
				well.append(Vector2(x + i, y + j))
	if not by_floor:
		return
	var bare: Array[DeepSpots.Spot] = _plan.spots.bare_about(x, y)
	for j: int in PER:
		for i: int in PER:
			var p: Vector2 = Vector2(x + (i + 0.5) / PER, y + (j + 0.5) / PER)
			_point((y * PER + j) * _plan.size.x * PER + x * PER + i, p, _off(p, rocks, 1.0), _off(p, dugs, 2.0), 0.0 if sick.is_empty() else _off(p, well, 1.5) - _off(p, sick, 1.5),
				1.5 if sick.is_empty() else _off(p, sick, 1.5), not sick.is_empty(), DeepSpots.under(p, bare), _melts(p, melt, dry) if _plan.third else 0.0)


## How far within the lava `p` lies (tiles, 1 at most; below 0: so far from it). It covers its tiles, whose outer corners are rounded, and its shore wanders a little.
func _melts(p: Vector2, melt: PackedVector2Array, dry: PackedVector2Array) -> float:
	if melt.is_empty():
		return -1.0
	var far: float = _off(p, dry, 1.0) - _off(p, melt, 1.0)
	if absf(far) < ROUND_TO:
		var much: float = 0.0  # of a wide soft spot about `p`: half along a side, a quarter at a corner
		for c: Vector2 in melt:
			much += _soft(p.x - c.x) * _soft(p.y - c.y)
		far = lerpf((much - 0.5) * ROUND * 4.0 / 3.0, far, smoothstep(ROUND_TO * 0.4, ROUND_TO, absf(far)))
	return clampf(far + WANDERS * _ways.lumps.get_noise_2d(p.x * 0.9, p.y * 0.9 + 30.0), -1.0, 1.0)


## How much of a tile that begins at 0 a soft spot has whose middle is at `at`, along one way.
static func _soft(at: float) -> float:
	return smoothstep(-ROUND, ROUND, at) - smoothstep(-ROUND, ROUND, at - 1.0)


## How far `p` lies from the nearest of these tiles, `most` at most.
static func _off(p: Vector2, tiles: PackedVector2Array, most: float) -> float:
	for c: Vector2 in tiles:
		most = minf(most, Vector2(maxf(maxf(c.x - p.x, p.x - c.x - 1.0), 0.0), maxf(maxf(c.y - p.y, p.y - c.y - 1.0), 0.0)).length())
	return most


## Point `k` of the pictures: `rock`, `dug`, `sick` = how far these lie, `into` = how much nearer sick ground is than sound, `bare` = how much of the paving
## is lost here (DeepSpots). IMPL (the look the art was made for): all numbers here.
func _point(k: int, p: Vector2, rock: float, dug: float, into: float, sick: float, any_sick: bool, bare: float, melts: float) -> void:
	var lumps: FastNoiseLite = _ways.lumps
	var second: bool = _plan.second
	var n1: float = lumps.get_noise_2d(p.x * 0.17, p.y * 0.17)  # lumps of about three tiles
	var n2: float = lumps.get_noise_2d(p.x * 0.29 + 50.0, p.y * 0.29)
	var n3: float = lumps.get_noise_2d(p.x * 0.23, p.y * 0.23 + 80.0)
	var n4: float = lumps.get_noise_2d(p.x * 0.33 + 20.0, p.y * 0.33 + 140.0)
	var way: float = _ways.way[k]
	var soot: float = _ways.soot[k]
	var earth: float = 0.36 * smoothstep(0.70, 0.0, rock) + 0.85 * smoothstep(1.6, 0.0, dug) + 0.60 * smoothstep(0.42, 0.80, n1) + 0.16 * n2 - 0.20 * way + (0.16 if second else 0.08)
	if bare > 0.0:
		earth = maxf(earth, 1.05 * smoothstep(0.0, 0.55, bare + 0.14 * n2))
	var skin: float = 0.0
	if any_sick:  # its shore wanders about half a tile, or it shows the tiles
		skin = clampf(0.5 + into * 0.55 + (0.34 * lumps.get_noise_2d(p.x * 0.62 + 90.0, p.y * 0.62) + 0.22 * lumps.get_noise_2d(p.x * 1.5, p.y * 1.5 + 60.0)) * smoothstep(1.5, 0.8, sick), 0.0, 1.0)
	var water: float = 0.33 + 0.50 * n4 - 0.30 * way * float(n4 < 0.75) - 0.25 * smoothstep(0.35, 0.0, rock) if second else 0.16 + 0.42 * n4 + 0.16 * smoothstep(1.0, 0.1, rock) - 0.30 * way
	water *= 1.0 - 0.6 * bare  # in bare earth it looks like a hole
	var ash: float = maxf(soot * 0.5 if second else soot * smoothstep(1.0, 0.25, rock), (0.40 if second else 0.62) * smoothstep(0.7, 0.05, rock) * smoothstep(0.10, 0.50, n3)) - 0.2 * way
	var moss: float = clampf((0.58 if second else 0.52) * smoothstep(0.15, 0.60, n2 - n3 * 0.6) * smoothstep(1.0, 0.25, rock) - 0.3 * way, 0.0, 1.0) * (0.72 if dug <= 0.0 else 1.0)
	if _plan.third:  # bare rock that never was wet
		water = 0.5 + 0.5 * melts
		earth -= 0.10
		moss = 0.0
	k *= 4
	ask[k] = int(clampf(earth, 0.0, 1.0) * 255.0)
	ask[k + 1] = int(way * 255.0)
	ask[k + 2] = int(skin * 255.0)
	ask[k + 3] = int(clampf(water, 0.0, 1.0) * 255.0)
	more[k] = int((1.0 - rock) * 255.0)
	more[k + 1] = int(clampf(ash, 0.0, 1.0) * 255.0)
	more[k + 2] = int(moss * 255.0)
	more[k + 3] = int(smoothstep(0.6, 0.0, dug) * 255.0)
