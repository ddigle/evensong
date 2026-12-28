class_name PilgrimRoad
extends RefCounted
## The lamps of the pilgrims' road (docs/design/life.md "발굴", ○): from the altar's place in the village to the way down, and once that opens
## (Config.ENTRANCE2_TIER) to the second one, there are places where a lamp is wanted. A lantern anybody built by such a place lights it. They lie a set
## way apart and end at the entrances, so the road has an end and the night outside it stays. Every COMES_EVERY days a pilgrim comes in by the lamps
## that stand (Pilgrim). Round a lamp of the road nobody of the night is to rise: `guards` answers that for the arena's spawns.
## Pure: from the map as it is, the altar's tier and the day; nothing is stored or sent. The lamps are lanterns like any other.

## PROVISIONAL, all of these: how far apart the places are and how far from the altar's place and an entrance the first and the last lie (tiles), how far
## off a place a lantern still lights it, how many places are asked for at once (a stretch), and how far a lamp keeps the night off (tiles).
const APART: float = 7.0
const FROM_ALTAR: float = 10.0
const FROM_WAY: float = 3.0
const NEAR: int = 4
const STRETCH: int = 3
const GUARD: float = 6.0
## PROVISIONAL: a pilgrim is on the way every so many days, first on day FIRST_DAY.
const COMES_EVERY: int = 4
const FIRST_DAY: int = 3

static var _nearest_first: Array[Vector2i] = []


## One place for a lamp: about which tile, on which road (0: to the first way down, 1: to the second), and which stretch of it.
class Post:
	extends RefCounted
	var at: Vector2i
	var road: int = 0
	var stretch: int = 0
	## The tile of the lantern that lights it ((-1, -1): none).
	var lamp: Vector2i = Vector2i(-1, -1)


static func comes(day: int) -> bool:
	return day >= FIRST_DAY and (day - FIRST_DAY) % COMES_EVERY == 0


## Every place of `data`'s roads, from the altar outward, the first road first, with the lanterns that stand by them.
static func posts(data: WorldData) -> Array[Post]:
	var out: Array[Post] = _places(data)
	for p: Post in out:
		p.lamp = _lamp_by(data, p.at)
	return out


static func _places(data: WorldData) -> Array[Post]:
	var out: Array[Post] = []
	if data == null or data.map_id != Config.MAP_SURFACE or not Village.grows(Village.kind_of(data)):
		return out
	var from: Vector2 = Vector2(Village.altar_home(data).get_center())
	var ways: Array[Rect2i] = [SurfaceGen.entrance_rect(data)]
	if data.entrance2_open():
		ways.append(SurfaceGen.entrance2_rect(data))
	for road: int in ways.size():
		if not ways[road].has_area():
			continue
		var to: Vector2 = Vector2(ways[road].position) + Vector2(ways[road].size.x / 2.0, 1.0)
		var long: float = from.distance_to(to)
		var n: int = floori((long - FROM_ALTAR - FROM_WAY) / APART) + 1
		for i: int in n:
			var p: Post = Post.new()
			p.at = Vector2i(to.lerp(from, (FROM_WAY + APART * (n - 1 - i)) / long).round())
			p.road = road
			p.stretch = i / STRETCH
			out.append(p)
	return out


## The lantern nearest to `c` within NEAR ((-1, -1): none).
static func _lamp_by(data: WorldData, c: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for y: int in range(c.y - NEAR, c.y + NEAR + 1):
		for x: int in range(c.x - NEAR, c.x + NEAR + 1):
			var t: Vector2i = Vector2i(x, y)
			if data.in_bounds(t) and data.get_value(WorldData.Layer.PLACEABLE, t) == WorldData.PLACEABLE_LANTERN \
					and (best.x < 0 or (t - c).length_squared() < (best - c).length_squared()):
				best = t
	return best


## The first stretch with a place still dark, those places only (empty: every road is lit). `all`: posts().
static func wanted(all: Array[Post]) -> Array[Post]:
	var out: Array[Post] = []
	for p: Post in all:
		if p.lamp.x < 0 and (out.is_empty() or p.road == out[0].road and p.stretch == out[0].stretch):
			out.append(p)
	return out


## The lamps of road `road` a pilgrim comes in by, from the altar outward: its stretches lit whole, up to the first that is not.
static func lit(all: Array[Post], road: int) -> Array[Post]:
	var out: Array[Post] = []
	var dark: int = 1000
	for p: Post in all:
		if p.road == road and p.lamp.x < 0:
			dark = mini(dark, p.stretch)
	for p: Post in all:
		if p.road == road and p.stretch < dark:
			out.append(p)
	return out


## The lamps the pilgrim of day `day` follows: by the two roads in turn, if both have some (empty: it is too dark, nobody comes).
static func followed(all: Array[Post], day: int) -> Array[Post]:
	var turn: int = (day - FIRST_DAY) / COMES_EVERY % 2
	var out: Array[Post] = lit(all, turn)
	return out if not out.is_empty() else lit(all, 1 - turn)


## Where a lantern for `p` may be built: the free tile nearest to its place ((-1, -1): none, something fills it all).
static func spot(data: WorldData, p: Post) -> Vector2i:
	if _nearest_first.is_empty():
		for y: int in range(-NEAR, NEAR + 1):
			for x: int in range(-NEAR, NEAR + 1):
				_nearest_first.append(Vector2i(x, y))
		_nearest_first.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.length_squared() < b.length_squared() or a.length_squared() == b.length_squared() and a < b)
	for off: Vector2i in _nearest_first:
		var c: Vector2i = p.at + off
		var stands: Vector2 = Villagers.feet(c + Vector2i(0, 1))
		if not Village.covered(data, c) and Movement.can_stand(data, stands) and Building.refusal(data, stands, Building.LANTERN, c, 1).is_empty():
			return c
	return Vector2i(-1, -1)


## For the arena's spawns (the surface's night): whether feet `feet` (px) lie in the light of a lamp of the road. Cheap: it looks for lanterns only by
## the places near `feet`.
static func guards(data: WorldData, feet: Vector2) -> bool:
	for p: Post in _places(data):
		if Villagers.feet(p.at).distance_to(feet) > (GUARD + 1.5 * NEAR) * Config.TILE:
			continue
		p.lamp = _lamp_by(data, p.at)
		if p.lamp.x >= 0 and Villagers.feet(p.lamp).distance_to(feet) <= GUARD * Config.TILE:
			return true
	return false


## The way on foot from the last of `lamps` (from the altar outward) along them all to a place before the altar, out of the prayer's circle; empty if
## something bars it. Straight where the ground is open.
static func way(data: WorldData, lamps: Array[Post]) -> PackedVector2Array:
	var out: PackedVector2Array = []
	if lamps.is_empty() or not data.altar_rect.has_area():
		return out
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, data.size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var solid: PackedByteArray = data.blocked_grid()
	for i: int in solid.size():
		if solid[i] != 0:
			grid.set_point_solid(Vector2i(i % data.size.x, i / data.size.x))
	var stops: Array[Vector2i] = []
	for i: int in range(lamps.size() - 1, -1, -1):
		stops.append(_open_by(data, solid, lamps[i].lamp))
	stops.append(_open_by(data, solid, Vector2i(data.altar_rect.get_center().x, data.altar_rect.end.y)))
	var cells: Array[Vector2i] = [stops[0]]
	for i: int in range(1, stops.size()):
		if stops[i - 1].x < 0 or stops[i].x < 0:
			return out
		var part: Array[Vector2i] = grid.get_id_path(stops[i - 1], stops[i])
		if part.is_empty():
			return out
		cells.append_array(part.slice(1))
	for c: Vector2i in cells:
		var at: Vector2 = Villagers.feet(c)
		out.append(at)
		if at.distance_to(data.altar_center_px()) <= Config.PRAYER_CIRCLE_RADIUS_PX + Config.TILE:
			break
	return out


## The open tile nearest below or beside `c`.
static func _open_by(data: WorldData, solid: PackedByteArray, c: Vector2i) -> Vector2i:
	for r: int in range(1, 4):
		for off: Vector2i in [Vector2i(0, r), Vector2i(-r, 0), Vector2i(r, 0), Vector2i(0, -r), Vector2i(-r, r), Vector2i(r, r)] as Array[Vector2i]:
			var t: Vector2i = c + off
			if data.in_bounds(t) and solid[t.y * data.size.x + t.x] == 0:
				return t
	return Vector2i(-1, -1)
