class_name PilgrimRoad
extends RefCounted
## The lamps of the pilgrims' road (docs/design/life.md "발굴", ○): from the altar's light to the way down, and as each of them opens
## (Config.tier_to) to the second and the third, there are places where a lamp is wanted. A lantern anybody built by such a place lights it, each the place it is nearest to. They lie a
## set way apart from the entrance inwards, over ground that takes a lantern (a village's paving takes none), and end at the altar's light. A light grown
## larger, or an altar set down nearer, takes some in: those are asked for no more, the others stay where they are and in the stretch they were. Every COMES_EVERY days a pilgrim comes in by the lamps that stand (Pilgrim). Round the
## lamps he would come by nobody of the night is to rise: `guards` answers that for the arena's spawns.
## Pure: from the map as it is, the altar's tier and the day; only what the pilgrim thanked for is stored and sent (thank). What is kept here is looked up
## again as soon as it may differ.
## The lamps are lanterns like any other.

## PROVISIONAL, all of these: how far apart the places are, how far from the altar's light and from an entrance the first and the last lie (tiles), how far
## off a place a lantern still lights it, how many tiles round it must take one, how many places are asked for at once (a stretch), and how far a lamp
## keeps the night off (tiles). A road with fewer places left than SHORTEST (the altar set down near the entrance) is none: one lamp is no road.
const APART: int = 7
const FROM_LIGHT: float = 2.0
const FROM_WAY: int = 3
const NEAR: int = 4
const ROOM: int = 16
const STRETCH: int = 3
const GUARD: float = 6.0
const SHORTEST: int = 2
## PROVISIONAL: a pilgrim is on the way every so many days, first on day FIRST_DAY.
const COMES_EVERY: int = 4
const FIRST_DAY: int = 3

## The dungeon each road comes from, the first first: there is a road as soon as its way down is open (Config.tier_to), and its stretches are counted with
## the light as wide as it is at that tier.
const FROM: Array[int] = [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]

static var _nearest_first: Array[Vector2i] = []
## The places of the map asked for last (_places), and what they are for: the map, how wide the light is, the altar's tier (which ways are open) and where it stands.
static var _kept: Array[Post] = []
static var _kept_for: Array = []
## The lamps that keep the night off (guards), and the lanterns and places they were found by.
static var _guarding: PackedVector2Array = []
static var _guarding_for: Array = []


## The way down road `road` comes from on surface `data` (no area: that world has none, or it is sealed yet).
static func way_down(data: WorldData, road: int) -> Rect2i:
	return SurfaceGen.way_to(data, FROM[road]) if data.open_to(FROM[road]) else Rect2i()


## One place for a lamp: about which tile, on which road (of FROM), and which stretch of it.
class Post:
	extends RefCounted
	var at: Vector2i
	var road: int = 0
	var stretch: int = 0
	## The tile of the lantern that lights it ((-1, -1): none).
	var lamp: Vector2i = Vector2i(-1, -1)
	## Dark, but the lantern on this tile would light it: somebody put it out ((-1, -1): none).
	var out: Vector2i = Vector2i(-1, -1)


static func comes(day: int) -> bool:
	return day >= FIRST_DAY and (day - FIRST_DAY) % COMES_EVERY == 0


## Every place of `data`'s roads, from the altar outward, the first road first, with the lanterns that light them.
static func posts(data: WorldData) -> Array[Post]:
	var places: Array[Post] = _places(data)
	if places.is_empty():
		return places
	var all: Array[Post] = _with_lamps(places, _lanterns(data), data.size.x)
	for i: int in _lanterns(data, WorldData.PLACEABLE_LANTERN_OUT):
		var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
		var p: Post = _nearest(all, c)
		if p != null and p.lamp.x < 0:
			p.out = c
	return all


## The dawn lights the lanterns that were put out again, on the road or not (Morning).
static func relit(data: WorldData) -> Array[EditLog.WorldEdit]:
	var edits: Array[EditLog.WorldEdit] = []
	for i: int in _lanterns(data, WorldData.PLACEABLE_LANTERN_OUT):
		edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(i % data.size.x, i / data.size.x), WorldData.PLACEABLE_LANTERN))
	return edits


## Whether the altar stands so near the ways down that no road is left to come by.
static func too_short(data: WorldData) -> bool:
	return data != null and data.altar_rect.has_area() and data.altar_rect != Village.altar_home(data) and Village.grows(Village.kind_of(data)) \
		and SurfaceGen.entrance_rect(data).has_area() and posts(data).is_empty()


static func _with_lamps(places: Array[Post], lanterns: PackedInt32Array, wide: int) -> Array[Post]:
	var out: Array[Post] = []
	for at: Post in places:
		var p: Post = Post.new()
		p.at = at.at
		p.road = at.road
		p.stretch = at.stretch
		out.append(p)
	for i: int in lanterns:
		var c: Vector2i = Vector2i(i % wide, i / wide)
		var p: Post = _nearest(out, c)
		if p != null and (p.lamp.x < 0 or (c - p.at).length_squared() < (p.lamp - p.at).length_squared()):
			p.lamp = c
	return out


## Every lantern of `data` that burns, or every one that is `kind` (cell indices).
static func _lanterns(data: WorldData, kind: int = WorldData.PLACEABLE_LANTERN) -> PackedInt32Array:
	var out: PackedInt32Array = []
	if data != null:
		var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
		var i: int = grid.find(kind)
		while i >= 0:
			out.append(i)
			i = grid.find(kind, i + 1)
	return out


## Which of `all` a lantern on `c` lights: the nearest, if within NEAR (null: none).
static func _nearest(all: Array[Post], c: Vector2i) -> Post:
	var best: Post = null
	for p: Post in all:
		if maxi(absi(p.at.x - c.x), absi(p.at.y - c.y)) <= NEAR and (best == null or (p.at - c).length_squared() < (best.at - c).length_squared()):
			best = p
	return best


static func _places(data: WorldData) -> Array[Post]:
	if data == null or data.map_id != Config.MAP_SURFACE or not Village.grows(Village.kind_of(data)):
		return []
	var asked: Array = [data.get_instance_id(), data.size, WorldProgress.radius_px(data), WorldProgress.tier_of(data), data.altar_rect]
	if asked == _kept_for:
		return _kept
	_kept_for = asked
	_kept = []
	var from: Vector2 = Vector2(Village.altar_home(data).get_center())
	var stands: Vector2 = Vector2(data.altar_rect.get_center()) if data.altar_rect.has_area() else from
	var light: float = WorldProgress.radius_px(data) / Config.TILE + FROM_LIGHT
	for road: int in FROM.size():
		var down: Rect2i = way_down(data, road)
		if not down.has_area():
			continue
		var to: Vector2 = Vector2(down.position) + Vector2(down.size.x / 2.0, 1.0)
		var long: float = from.distance_to(to)
		var along: Array[Vector2i] = []
		var off: int = FROM_WAY
		# as many as there are while the light is at its smallest: the stretches are told by those
		var least: float = Config.ALTAR_TIER_RADIUS_TILES[Config.tier_to(FROM[road])] + FROM_LIGHT
		while off < long - least:
			var c: Vector2i = Vector2i(to.lerp(from, off / long).round())
			if _takes_lamps(data, c):
				along.append(c)
				off += APART
			else:
				off += 1
		along.reverse()
		var left: Array[Post] = []
		for i: int in along.size():
			if Vector2(along[i]).distance_to(stands) <= light:
				continue
			var p: Post = Post.new()
			p.at = along[i]
			p.road = road
			p.stretch = i / STRETCH
			left.append(p)
		if left.size() >= SHORTEST:
			_kept.append_array(left)
	return _kept


## Whether the ground round `c` takes a lantern on ROOM tiles at the least, whatever grows or was built there: no water, no village's paving, houses or
## ground kept for them.
static func _takes_lamps(data: WorldData, c: Vector2i) -> bool:
	var blocked: PackedByteArray = data.blocked_grid()
	var n: int = 0
	for y: int in range(c.y - NEAR, c.y + NEAR + 1):
		for x: int in range(c.x - NEAR, c.x + NEAR + 1):
			var t: Vector2i = Vector2i(x, y)
			if data.in_bounds(t) and blocked[y * data.size.x + x] & WorldData.BLOCK_WATER == 0 and not Building.is_village(data, t) \
					and not Village.covered(data, t) and not Village.keeps_clear(data, t) and Village.plot_at(data, t) == null:
				n += 1
	return n >= ROOM


## The first stretch with a place that has no lantern, those places only (empty: every road has all of its own). `all`: posts().
static func wanted(all: Array[Post]) -> Array[Post]:
	var out: Array[Post] = []
	for p: Post in all:
		if p.lamp.x < 0 and p.out.x < 0 and (out.is_empty() or p.road == out[0].road and p.stretch == out[0].stretch):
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


## The roads a pilgrim can come in by (lit), the first first.
static func lit_roads(all: Array[Post]) -> Array[int]:
	var out: Array[int] = []
	for p: Post in all:
		if not out.has(p.road) and not lit(all, p.road).is_empty():
			out.append(p.road)
	return out


## The lamps the pilgrim of day `day` follows: by each road there is in turn, and by the next that is lit if his is dark (empty: all are, nobody comes). The turn
## goes by the roads, not by how many are lit: who works it out later that night (a guest, a game loaded) has the same one, though another was lit since.
static func followed(all: Array[Post], day: int) -> Array[Post]:
	var roads: Array[int] = []
	for p: Post in all:
		if not roads.has(p.road):
			roads.append(p.road)
	for i: int in roads.size():
		var out: Array[Post] = lit(all, roads[((day - FIRST_DAY) / COMES_EVERY + i) % roads.size()])
		if not out.is_empty():
			return out
	return []


## Which place of its road `p` (one of `all`: posts()) is, counted from the way down: 0 the outermost. An altar that takes the inner ones in changes none.
static func place_of(all: Array[Post], p: Post) -> int:
	var on: Array[Post] = all.filter(func(o: Post) -> bool: return o.road == p.road)
	return on.size() - 1 - on.find_custom(func(o: Post) -> bool: return o.at == p.at)


## The pilgrim's thanks for the lamps of road `road` that are lit and that he came by, the outermost at place `by`: how many stretches among them he never
## thanked for, and `data`'s world remembers the outermost of them (WorldProgress.road_place). 0: none is new.
static func thank(data: WorldData, road: int, by: int) -> int:
	var all: Array[Post] = posts(data)
	var before: int = data.progress.road_place(road) if data.progress != null else -1
	var fresh: Dictionary[int, bool] = {}
	var out: int = WorldProgress.ROAD_PLACE_MAX + 1
	for p: Post in lit(all, road):
		var place: int = mini(place_of(all, p), WorldProgress.ROAD_PLACE_MAX)
		if place >= by and (before < 0 or place < before):
			fresh[p.stretch] = true
			out = mini(out, place)
	if not fresh.is_empty() and data.progress != null:
		data.progress.set_road_place(road, out)
	return fresh.size()


## Where a lantern for `p` may be built: the free tile nearest to its place that lights it and no other ((-1, -1): none, something fills it all).
static func spot(data: WorldData, p: Post) -> Vector2i:
	if _nearest_first.is_empty():
		for y: int in range(-NEAR, NEAR + 1):
			for x: int in range(-NEAR, NEAR + 1):
				_nearest_first.append(Vector2i(x, y))
		_nearest_first.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.length_squared() < b.length_squared() or a.length_squared() == b.length_squared() and a < b)
	var all: Array[Post] = _places(data)
	for off: Vector2i in _nearest_first:
		var c: Vector2i = p.at + off
		var lights: Post = _nearest(all, c)
		if lights == null or lights.at != p.at:
			continue
		var stands: Vector2 = Villagers.feet(c + Vector2i(0, 1))
		if not Village.covered(data, c) and Movement.can_stand(data, stands) and Building.refusal(data, stands, Building.LANTERN, c, 1).is_empty():
			return c
	return Vector2i(-1, -1)


## For the arena's spawns (the surface's night): whether feet `feet` (px) lie in the light of a lamp a pilgrim comes in by (lit). Cheap: the lamps are looked up
## anew only when a lantern came or went, or the places are others.
static func guards(data: WorldData, feet: Vector2) -> bool:
	var places: Array[Post] = _places(data)
	if places.is_empty():
		return false
	var lanterns: PackedInt32Array = _lanterns(data)
	var by: Array = [lanterns, _kept_for]
	if by != _guarding_for:
		_guarding_for = by
		_guarding = []
		var all: Array[Post] = _with_lamps(places, lanterns, data.size.x)
		for road: int in lit_roads(all):
			for p: Post in lit(all, road):
				_guarding.append(Villagers.feet(p.lamp))
	for lamp: Vector2 in _guarding:
		if lamp.distance_to(feet) <= GUARD * Config.TILE:
			return true
	return false


## The way on foot from the last of `lamps` (from the altar outward) along them all to a place before the altar, out of the prayer's circle; empty if
## nothing leads there. A lamp one cannot get to is passed by, as near as may be. Straight where the ground is open.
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
	var blocked: PackedByteArray = data.blocked_grid()
	for i: int in blocked.size():
		if blocked[i] != 0:
			var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
			if blocked[i] & WorldData.BLOCK_FINE == 0 or not _has_room(data, c):
				grid.set_point_solid(c)
	var cells: Array[Vector2i] = [_open_by(data, grid, Vector2i(data.altar_rect.get_center().x, data.altar_rect.end.y))]
	if cells[0].x < 0:
		return out
	for p: Post in lamps:
		var to: Vector2i = _open_by(data, grid, p.lamp)
		if to.x < 0:
			continue
		var part: Array[Vector2i] = grid.get_id_path(cells[-1], to, true)
		if not part.is_empty() and (part[-1] - p.lamp).length() <= NEAR + 1.0:
			cells.append_array(part.slice(1))
	for i: int in range(cells.size() - 1, -1, -1):
		var at: Vector2 = Villagers.feet(cells[i])
		out.append(at)
		if at.distance_to(data.altar_center_px()) <= Config.PRAYER_CIRCLE_RADIUS_PX + Config.TILE:
			break
	return out if out.size() > 1 else PackedVector2Array()


## Whether his feet have room on tile `c`, which a village's house or fence fills in part, and half way to the tiles beside it that are open too.
static func _has_room(data: WorldData, c: Vector2i) -> bool:
	var feet: Vector2 = Villagers.feet(c)
	if not Movement.can_stand(data, feet):
		return false
	for d: Vector2i in DungeonGen.STEPS:
		if Movement.can_stand(data, feet + Vector2(d) * Config.TILE) and not Movement.can_stand(data, feet + Vector2(d) * Config.TILE / 2.0):
			return false
	return true


## The open tile nearest below or beside `c`.
static func _open_by(data: WorldData, grid: AStarGrid2D, c: Vector2i) -> Vector2i:
	for r: int in range(1, 4):
		for off: Vector2i in [Vector2i(0, r), Vector2i(-r, 0), Vector2i(r, 0), Vector2i(0, -r), Vector2i(-r, r), Vector2i(r, r)] as Array[Vector2i]:
			if data.in_bounds(c + off) and not grid.is_point_solid(c + off):
				return c + off
	return Vector2i(-1, -1)
