class_name SurfaceGen
extends RefCounted
## Seeded surface start area (M1). Same seed + size -> same WorldData on one machine
## (RandomNumberGenerator = PCG32 and integer cell math, but FastNoiseLite is float math, so another
## architecture may differ). Checked on x86_64 only: GOLDEN_HASH below is the x86_64 result and
## --smoke compares the running build with it. Late join does not depend on it: the host sends its
## world (net/world_snapshot.gd) and a joiner only reports whether its own generator agrees.
##
##   1. Altar site: Config.ALTAR_FOOTPRINT cells at the map centre (PLACEABLE_ALTAR).
##   2. Tilled soil: Config.SOIL_PATCH_COUNT rectangles, every cell completely inside the altar
##      safe radius (corners included), not on the altar or the 1-cell walkway around it, and not
##      touching each other.
##   3. Ash: Config.ASH_ZONE_COUNT fixed corruption zones (noise-ragged discs) whose cells all lie
##      at least ASH_CLEARANCE_TILES outside the safe radius. CORRUPTION = zone id (1..). A zone's middle (its shrine, step 7) keeps off the
##      start village and its VILLAGE_ASH_MARGIN, so every zone has ash round it (worlds made before that rule: ash_zones_of).
##   4. Gatherables (M2b, VEGETATION = WorldItems value): Config.GATHER_ON_GRASS on clean grass and
##      Config.GATHER_ON_ASH on ash, in that order and count, every one with its cell centre at least
##      GATHER_CLEARANCE_TILES beyond the safe radius, at least 2 cells from the map edge (so every
##      side can be reached), and none in the 8 cells around another (PROVISIONAL counts and places).
##   5. Dungeon entrance (M3a, PLACEABLE_ENTRANCE): Config.ENTRANCE_FOOTPRINT at Config.
##      ENTRANCE_OFFSET_TILES from the altar footprint's top-left cell, or, if that spot is not clear,
##      the nearest clear one (rings of growing distance around it, row by row): every footprint cell
##      centre beyond the safe radius + 1 tile, the footprint and the tiles around it inside the map
##      (2 tiles from the edge) with no gatherable, no placeable and no soil, and a tile beside it its corruption may take (● §3.7: the
##      entrance is a source; spreads_from). Placed after step 4 and without random numbers, so the gatherables are where they were in M2b.
##   6. Trees (M7b, PLACEABLE_TREE, ● game-concept §12 R37 one species; the rest PROVISIONAL Config "M7b"): Config.TREE_COUNT
##      trunk tiles on clean grass (tree_spot_ok: away from the light, the ash, the edges, the entrance, every gatherable and
##      placeable around the crown, and each other), from their own random stream (Config.TREE_SALT), after step 5, so
##      steps 1-5 are as they were (the gatherables, the entrance).
##   7. 2-3 (● gameplay-design §3.7 R70): the small heretic shrine of each ash zone (WorldData.PLACEABLE_ASH_SHRINE, one
##      tile) on the zone's middle tile as step 3 picked it, or the nearest free tile of its ash (ash_shrine_spots). Not part of generate(): the
##      game (offline, 2-4a: a session's host) puts them down as edits on a new world and on a world saved without them (ash_shrine_edits, no
##      random numbers: WorldRules.place_spread), so GOLDEN_HASH and the hash a joiner compares stay as they were.
##   Everything else is grass. Soil and ash never share a display cell (WorldData.set_terrain
##   refuses it, and the distances keep them far apart anyway).

const MAX_ATTEMPTS: int = 200
## 2-2c: ash keeps this many cells off the start village, and a tree's trunk this many (its crown is about 5 cells wide). PROVISIONAL
## (not in docs; so the village's edge meets plain grass).
const VILLAGE_ASH_MARGIN: int = 3
const VILLAGE_TREE_MARGIN: int = 3
## R92: the first dungeon's entrance keeps this many cells off the oak village (off the front one: 1, as its worlds were made). Its footprint fills
## the entrance's usual place, so the entrance goes to its edge: with room round it for its corruption past VILLAGE_ASH_MARGIN and away from the south
## gate. No tree stands in front of it there (the second entrance's ENTRANCE2_CROWN_* rule) and no rare zone round it (RareZone.site_ok).
## PROVISIONAL (not in docs).
const OAK_ENTRANCE_MARGIN: int = 6
## The second entrance keeps trees (and stumps: they grow back) off the rows below it and the columns beside those, so no crown hides it or
## who arrives there. PROVISIONAL (not in docs; a new-set crown rises about 5.7 tiles and reaches 3.3 to a side).
const ENTRANCE2_CROWN_FRONT_TILES: int = 6
const ENTRANCE2_CROWN_SIDE_TILES: int = 4
## IMPL: WorldData.content_hash() of generate(Config.DEFAULT_SEED) with the current constants, as
## generated on the x86_64 desktop. It pins the output (an unintended change fails test_world.gd,
## and --smoke on another machine shows whether that machine generates the same world); whether
## the rules hold is checked separately over many seeds. When the generator or its constants
## change on purpose, update it (the failure prints the new value). M3a changed it on purpose: step 5
## puts the dungeon entrance into the PLACEABLE layer (the gatherables did not move). M7b changed it on purpose: step 6 puts
## the trees into the PLACEABLE layer (1d9f92c7b5ef2a715f95cc32d7424b36 before; nothing else moved).
const GOLDEN_HASH: String = "0da8e0d26ded851fff02fabdaa33c3ad"
## The same with the river village on it: what a new world has been since R130.
const RIVER_HASH: String = "b45ad108ebc1154a5b1be83fdd162506"
## Cells kept free between a gatherable and the map edge (PROVISIONAL, Config).
const GATHER_EDGE: int = Config.GATHER_EDGE_TILES

## Test only (--test-perturb-generator, set by the Cli autoload before the world is generated):
## shifts the ash edge noise seed, so this process generates a different world from the same seed,
## like a machine whose float noise came out differently. tests/test_net_session.gd gives it to a
## late joiner, which must still end with the host's world.
static var test_perturb: bool = false


## 2-2c (● R68): `village` (Village.Kind, R92) stamps that start village (world/village.gd) in place of steps 1 and 2, the altar on its plaza at
## the same spot, the start soil in its garden and the oak village's own trees; steps 3-6 then keep off it (Village.near). Without it the world is as before (GOLDEN_HASH).
## `zones_anywhere` (ash_zones_of only): step 3 as it was before a zone's middle kept off the village.
static func generate(world_seed: int, size: Vector2i = Config.MAP_SIZE, village: int = Village.Kind.NONE, zones_anywhere: bool = false) -> WorldData:
	var data: WorldData = WorldData.new(size)
	data.world_seed = world_seed
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world_seed
	if village != Village.Kind.NONE and Village.fits(size, village):
		Village.stamp(data, village)
	else:
		_place_altar(data)
		_place_soil(data, rng)
	_place_ash(data, rng, zones_anywhere)
	_place_gate_stones(data)  # R82 (start-2): a village world only; its own stream, so the other steps draw as before
	_place_gatherables(data, rng, Config.GATHER_ON_GRASS, Terrain.GRASS)
	_place_gatherables(data, rng, Config.GATHER_ON_ASH, Terrain.ASH)
	_place_entrance(data)
	_place_trees(data)
	return data


static func _place_altar(data: WorldData) -> void:
	var origin: Vector2i = (data.size - Config.ALTAR_FOOTPRINT) / 2
	data.altar_rect = Rect2i(origin, Config.ALTAR_FOOTPRINT)
	for y: int in range(data.altar_rect.position.y, data.altar_rect.end.y):
		for x: int in range(data.altar_rect.position.x, data.altar_rect.end.x):
			data.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_ALTAR)


## True if every point of the cell rect (pixel corners) lies within `radius` px of `center`.
static func rect_inside_radius(rect: Rect2i, center: Vector2, radius: float) -> bool:
	var p0: Vector2 = Vector2(rect.position * Config.TILE)
	var p1: Vector2 = Vector2(rect.end * Config.TILE)
	for corner: Vector2 in [p0, Vector2(p1.x, p0.y), Vector2(p0.x, p1.y), p1]:
		if corner.distance_to(center) > radius:
			return false
	return true


static func _place_soil(data: WorldData, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = data.altar_center_px()
	var radius: float = Config.safe_radius_px()
	var keep_out: Rect2i = data.altar_rect.grow(1)
	var lo: Vector2i = Vector2i(floori((center.x - radius) / Config.TILE), floori((center.y - radius) / Config.TILE))
	var hi: Vector2i = Vector2i(ceili((center.x + radius) / Config.TILE), ceili((center.y + radius) / Config.TILE))
	var placed: Array[Rect2i] = []
	for p: int in Config.SOIL_PATCH_COUNT:
		for attempt: int in MAX_ATTEMPTS:
			var w: int = rng.randi_range(Config.SOIL_PATCH_MIN.x, Config.SOIL_PATCH_MAX.x)
			var h: int = rng.randi_range(Config.SOIL_PATCH_MIN.y, Config.SOIL_PATCH_MAX.y)
			var rect: Rect2i = Rect2i(rng.randi_range(lo.x, hi.x - w), rng.randi_range(lo.y, hi.y - h), w, h)
			if not rect_inside_radius(rect, center, radius) or rect.intersects(keep_out):
				continue
			if not Rect2i(Vector2i.ZERO, data.size).encloses(rect):
				continue
			var clear: bool = true
			for other: Rect2i in placed:
				if other.grow(1).intersects(rect):
					clear = false
					break
			if not clear:
				continue
			placed.append(rect)
			for y: int in range(rect.position.y, rect.end.y):
				for x: int in range(rect.position.x, rect.end.x):
					data.set_terrain(Vector2i(x, y), Terrain.SOIL)
			break


static func _place_ash(data: WorldData, rng: RandomNumberGenerator, zones_anywhere: bool = false) -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = (data.world_seed & 0x7fffffff) ^ (1 if test_perturb else 0)
	noise.frequency = Config.ASH_EDGE_NOISE_FREQUENCY
	var altar: Vector2 = data.altar_center_px()
	var min_dist_px: float = Config.safe_radius_px() + Config.ASH_CLEARANCE_TILES * Config.TILE
	var amp: float = Config.ASH_EDGE_NOISE_TILES
	var zones: Array[Vector3i] = []  # x, y = centre cell, z = reach in cells
	for z: int in Config.ASH_ZONE_COUNT:
		for attempt: int in MAX_ATTEMPTS:
			var radius: int = rng.randi_range(Config.ASH_ZONE_RADIUS_MIN, Config.ASH_ZONE_RADIUS_MAX)
			var reach: int = radius + ceili(amp) + 1
			if data.size.x <= 2 * reach + 4 or data.size.y <= 2 * reach + 4:
				break
			var c: Vector2i = Vector2i(rng.randi_range(reach + 1, data.size.x - reach - 2),
				rng.randi_range(reach + 1, data.size.y - reach - 2))
			var c_px: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
			if c_px.distance_to(altar) - reach * Config.TILE < min_dist_px:
				continue
			if not zones_anywhere and Village.near(data, c, VILLAGE_ASH_MARGIN):
				continue
			var clear: bool = true
			for other: Vector3i in zones:
				if Vector2(c).distance_to(Vector2(other.x, other.y)) < reach + other.z + 2:
					clear = false
					break
			if not clear:
				continue
			zones.append(Vector3i(c.x, c.y, reach))
			data.ash_centres.append(Vector3i(c.x, c.y, z + 1))  # 2-3: where the zone's small shrine goes (step 7)
			_fill_zone(data, noise, c, radius, reach, z + 1, altar, min_dist_px)
			break


static func _fill_zone(data: WorldData, noise: FastNoiseLite, c: Vector2i, radius: int, reach: int, zone_id: int,
		altar: Vector2, min_dist_px: float) -> void:
	for y: int in range(c.y - reach, c.y + reach + 1):
		for x: int in range(c.x - reach, c.x + reach + 1):
			var cell: Vector2i = Vector2i(x, y)
			var d: float = Vector2(cell).distance_to(Vector2(c))
			if d + noise.get_noise_2d(x, y) * Config.ASH_EDGE_NOISE_TILES > radius:
				continue
			var cell_px: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Config.TILE
			if cell_px.distance_to(altar) < min_dist_px or Village.near(data, cell, VILLAGE_ASH_MARGIN):
				continue
			if data.set_terrain(cell, Terrain.ASH):
				data.set_value(WorldData.Layer.CORRUPTION, cell, zone_id)
				data.ash_first[cell] = true


## Whether a gatherable may lie on cell `c` of ground `terrain` (step 4 of the class comment).
static func gatherable_spot_ok(data: WorldData, c: Vector2i, terrain: int) -> bool:
	if c.x < GATHER_EDGE or c.y < GATHER_EDGE or c.x >= data.size.x - GATHER_EDGE or c.y >= data.size.y - GATHER_EDGE:
		return false
	if data.terrain_at(c) != terrain or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE:
		return false
	if Village.near(data, c, 1):
		return false
	var min_px: float = Config.safe_radius_px() + Config.GATHER_CLEARANCE_TILES * Config.TILE
	if ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(data.altar_center_px()) < min_px:
		return false
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			if data.get_value(WorldData.Layer.VEGETATION, c + Vector2i(ox, oy)) != 0:
				return false
	return true


static func _place_gatherables(data: WorldData, rng: RandomNumberGenerator, counts: Dictionary[StringName, int],
		terrain: int) -> void:
	if data.size.x <= 2 * GATHER_EDGE or data.size.y <= 2 * GATHER_EDGE:
		return
	# Grass is most of the map: random cells. Ash is a few hundred cells: random picks from a list of
	# them (random map cells would mostly miss).
	var candidates: Array[Vector2i] = []
	if terrain != Terrain.GRASS:
		var floor_grid: PackedByteArray = data.layers[WorldData.Layer.FLOOR]
		for i: int in floor_grid.size():
			if floor_grid[i] == terrain:
				candidates.append(Vector2i(i % data.size.x, i / data.size.x))
		if candidates.is_empty():
			return
	for id: StringName in counts:
		var value: int = WorldItems.value_of(id)
		for n: int in counts[id]:
			for attempt: int in MAX_ATTEMPTS:
				var c: Vector2i = Vector2i.ZERO
				if candidates.is_empty():
					c = Vector2i(rng.randi_range(GATHER_EDGE, data.size.x - GATHER_EDGE - 1),
						rng.randi_range(GATHER_EDGE, data.size.y - GATHER_EDGE - 1))
				else:
					c = candidates[rng.randi_range(0, candidates.size() - 1)]
				if gatherable_spot_ok(data, c, terrain):
					data.set_value(WorldData.Layer.VEGETATION, c, value)
					break


## R82 (start-2, 사람이 정함 "남쪽 문 밖 6칸 안에 돌 2~3개"): in a village world, Config.GATE_STONES on the grass just outside the village's
## south gate (Village.south_gate; within Config.GATE_STONE_REACH_TILES of it), so the first axe is a minute or two away. The spots come from
## their own stream (Config.GATE_STONE_SALT): the other steps draw as before. Before the other gatherables and the trees (they keep clear).
static func _place_gate_stones(data: WorldData) -> void:
	var gate: Vector2i = Village.south_gate(data)
	if gate.x < 0:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = data.world_seed ^ Config.GATE_STONE_SALT
	var r: int = Config.GATE_STONE_REACH_TILES
	var spots: Array[Vector2i] = []
	for y: int in range(gate.y + 2, gate.y + r + 1):
		for x: int in range(gate.x - r, gate.x + r + 1):
			spots.append(Vector2i(x, y))
	for i: int in range(spots.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: Vector2i = spots[i]
		spots[i] = spots[j]
		spots[j] = t
	var n: int = 0
	for c: Vector2i in spots:
		if n >= Config.GATE_STONES.size():
			return
		if _gate_stone_ok(data, c):
			data.set_value(WorldData.Layer.VEGETATION, c, WorldItems.value_of(Config.GATE_STONES[n]))
			n += 1


## A start stone may lie on tile `c` (gatherable_spot_ok without the light's clearance: these lie by the village on purpose).
static func _gate_stone_ok(data: WorldData, c: Vector2i) -> bool:
	if c.x < GATHER_EDGE or c.y < GATHER_EDGE or c.x >= data.size.x - GATHER_EDGE or c.y >= data.size.y - GATHER_EDGE:
		return false
	if data.terrain_at(c) != Terrain.GRASS or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE \
			or Village.near(data, c, 1):
		return false
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			if data.get_value(WorldData.Layer.VEGETATION, c + Vector2i(ox, oy)) != 0:
				return false
	return true


## Whether the dungeon entrance may take footprint `rect` (step 5).
static func entrance_spot_ok(data: WorldData, rect: Rect2i) -> bool:
	var area: Rect2i = rect.grow(1)
	if not Rect2i(Vector2i(GATHER_EDGE, GATHER_EDGE), data.size - Vector2i(2 * GATHER_EDGE, 2 * GATHER_EDGE)).encloses(area):
		return false
	var min_px: float = Config.safe_radius_px() + Config.TILE
	var off: int = OAK_ENTRANCE_MARGIN if Village.grows(Village.kind_of(data)) else 1
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var c: Vector2i = Vector2i(x, y)
			if data.get_value(WorldData.Layer.VEGETATION, c) != 0 or data.get_value(WorldData.Layer.PLACEABLE, c) != 0:
				return false
			if Village.near(data, c, off):
				return false
			if data.terrain_at(c) == Terrain.SOIL:
				return false
			if rect.has_point(c) and ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(data.altar_center_px()) < min_px:
				return false
	return true


static func _place_entrance(data: WorldData) -> void:
	var want: Vector2i = data.altar_rect.position + Config.ENTRANCE_OFFSET_TILES
	var reach: int = maxi(data.size.x, data.size.y)
	var zone: SafeZone = CorruptionSpread.guard_zone(data)
	for spreading: bool in [true, false]:  # a map too small for a spreading one still gets its entrance
		for d: int in reach:
			for y: int in range(want.y - d, want.y + d + 1):
				for x: int in range(want.x - d, want.x + d + 1):
					if maxi(absi(x - want.x), absi(y - want.y)) != d:
						continue
					var rect: Rect2i = Rect2i(Vector2i(x, y), Config.ENTRANCE_FOOTPRINT)
					if entrance_spot_ok(data, rect) and (not spreading or spreads_from(data, rect, zone)):
						data.put_placeable(rect, WorldData.PLACEABLE_ENTRANCE)
						return


## Whether corruption can creep out of an entrance on footprint `rect`: a tile touching it (4 ways) that CorruptionSpread.open_tile allows
## (`zone`: guard_zone, whose margin reaches farther out than entrance_spot_ok's distance from the light).
static func spreads_from(data: WorldData, rect: Rect2i, zone: SafeZone) -> bool:
	for x: int in range(rect.position.x, rect.end.x):
		if CorruptionSpread.open_tile(data, Vector2i(x, rect.position.y - 1), zone) or CorruptionSpread.open_tile(data, Vector2i(x, rect.end.y), zone):
			return true
	for y: int in range(rect.position.y, rect.end.y):
		if CorruptionSpread.open_tile(data, Vector2i(rect.position.x - 1, y), zone) or CorruptionSpread.open_tile(data, Vector2i(rect.end.x, y), zone):
			return true
	return false


## The dungeon entrance's footprint (empty rect when there is none).
static func entrance_rect(data: WorldData) -> Rect2i:
	var all: Array[Rect2i] = data.footprints(WorldData.PLACEABLE_ENTRANCE)
	return all[0] if not all.is_empty() else Rect2i()


## 2-3: the second dungeon's entrance (PLACEABLE_ENTRANCE2; empty rect when there is none: a session's own world).
static func entrance2_rect(data: WorldData) -> Rect2i:
	var all: Array[Rect2i] = data.footprints(WorldData.PLACEABLE_ENTRANCE2)
	return all[0] if not all.is_empty() else Rect2i()


## The third's (none: it was never put down here, WorldRules.has_third).
static func entrance3_rect(data: WorldData) -> Rect2i:
	var all: Array[Rect2i] = data.footprints(WorldData.PLACEABLE_ENTRANCE3)
	return all[0] if not all.is_empty() else Rect2i()


## The surface's way down to dungeon `map` (no area: none).
static func way_to(data: WorldData, map: int) -> Rect2i:
	match map:
		Config.MAP_DUNGEON2:
			return entrance2_rect(data)
		Config.MAP_DUNGEON3:
			return entrance3_rect(data)
	return entrance_rect(data)


## The dungeons whose way down on surface `data` the altar opens as it reaches tier `tier`.
static func opened_by(data: WorldData, tier: int) -> Array[int]:
	var out: Array[int] = []
	for map: int in [Config.MAP_DUNGEON2, Config.MAP_DUNGEON3] as Array[int]:
		if data != null and Config.tier_to(map) == tier and way_to(data, map).has_area():
			out.append(map)
	return out


## 2-3 (● gameplay-design §7 R75 "지상 먼 쪽의 둘째 입구"): where the second entrance goes on surface `data` as it is now (a new world, or one
## saved before it: no random numbers, not part of generate(), so every seed's generated world stays as it was): near the side farther from
## the altar, in its row (Config.ENTRANCE2_EDGE_TILES; an altar about the middle, ENTRANCE2_SIDE_SLACK_TILES: the side away from the first
## entrance), or the clear spot nearest that one (rings of growing Chebyshev distance, row by row). A clear spot: entrance_spot_ok's rules on the
## map as it is, nothing built, no drop, no
## ash near, no tree in front of it (ENTRANCE2_CROWN_FRONT_TILES), outside the light's margin, the village's and the rare zone's land, off `bodies` (a saved world's creatures and heretics) and
## the altar's spawn slots, and (first pass) its arrival tile walkable from the altar. An empty rect when the map has no such spot.
static func entrance2_spot(data: WorldData, bodies: Array[Vector2] = []) -> Rect2i:
	return _far_spot(data, bodies, {})


## The third's: by the same rule, and Config.ENTRANCE3_FROM_SECOND_TILES from the second.
static func entrance3_spot(data: WorldData, bodies: Array[Vector2] = []) -> Rect2i:
	var apart: Dictionary[Rect2i, int] = {}
	var second: Rect2i = entrance2_rect(data)
	if second.has_area():
		apart[second] = Config.ENTRANCE3_FROM_SECOND_TILES
	return _far_spot(data, bodies, apart)


## `apart`: from what footprints else, and how far (tiles).
static func _far_spot(data: WorldData, bodies: Array[Vector2], apart: Dictionary[Rect2i, int]) -> Rect2i:
	var fp: Vector2i = Config.ENTRANCE_FOOTPRINT
	var altar: Vector2i = data.altar_rect.position + data.altar_rect.size / 2
	var first: Rect2i = entrance_rect(data)
	var west: bool = altar.x > data.size.x - 1 - altar.x
	if absi(altar.x * 2 - data.size.x) <= 2 * Config.ENTRANCE2_SIDE_SLACK_TILES or not data.altar_rect.has_area():
		west = not first.has_area() or first.position.x >= altar.x
	var want: Vector2i = Vector2i(Config.ENTRANCE2_EDGE_TILES if west else data.size.x - Config.ENTRANCE2_EDGE_TILES - fp.x,
		altar.y if data.altar_rect.has_area() else data.size.y / 2)
	var keep: Dictionary[Vector2i, bool] = shrine_keep_clear(data, bodies)
	for id: int in data.drops:
		keep[data.drops[id].pos / Config.TILE] = true
	var walk: Dictionary[Vector2i, bool] = {}
	if data.altar_rect.has_area():
		var slots: Array[Vector2i] = Village.slot_offsets(data, data.altar_rect)
		walk = DungeonGen.reachable(data, Aim.feet_cell(data.altar_center_px() + Vector2(slots[0])))
	var zone: SafeZone = CorruptionSpread.guard_zone(data)
	for walked: bool in ([true, false] if not walk.is_empty() else [false]):
		for d: int in maxi(data.size.x, data.size.y):
			for y: int in range(want.y - d, want.y + d + 1):
				for x: int in range(want.x - d, want.x + d + 1):
					if maxi(absi(x - want.x), absi(y - want.y)) != d:
						continue
					var rect: Rect2i = Rect2i(Vector2i(x, y), fp)
					if walked and not walk.has(Vector2i(x, y + fp.y)):
						continue
					if apart.keys().any(func(o: Rect2i) -> bool: return (o.position - rect.position).length_squared() < apart[o] * apart[o]):
						continue
					if entrance2_spot_ok(data, rect, zone, keep):
						return rect
	return Rect2i()


## 2-3: whether the second entrance may take footprint `rect` (entrance2_spot's clear spot; its walk from the altar apart).
static func entrance2_spot_ok(data: WorldData, rect: Rect2i, zone: SafeZone, keep: Dictionary[Vector2i, bool]) -> bool:
	if not Rect2i(Vector2i(GATHER_EDGE, GATHER_EDGE), data.size - Vector2i(2 * GATHER_EDGE, 2 * GATHER_EDGE)).encloses(rect.grow(2)) \
			or not entrance_spot_ok(data, rect):
		return false
	var min_sq: int = Config.ENTRANCE2_MIN_TILES * Config.ENTRANCE2_MIN_TILES
	for other: Rect2i in [data.altar_rect, entrance_rect(data)]:
		if other.has_area() and (other.position + other.size / 2 - rect.position).length_squared() < min_sq:
			return false
	var around: Rect2i = rect.grow_individual(1, 1, 1, 2)  # the arrival tiles below and a step past them
	for y: int in range(around.position.y, around.end.y):
		for x: int in range(around.position.x, around.end.x):
			var c: Vector2i = Vector2i(x, y)
			if keep.has(c) or data.terrain_at(c) != Terrain.GRASS or data.get_value(WorldData.Layer.WALL, c) != 0 or data.has_floor_piece(c) \
					or data.get_value(WorldData.Layer.PLACEABLE, c) != 0 or CorruptionSpread.in_rare_zone(data, c) \
					or CorruptionSpread.guarded(data, c, zone) or Village.near(data, c, VILLAGE_ASH_MARGIN):
				return false
	for y: int in range(rect.end.y, rect.end.y + ENTRANCE2_CROWN_FRONT_TILES):
		for x: int in range(rect.position.x - ENTRANCE2_CROWN_SIDE_TILES, rect.end.x + ENTRANCE2_CROWN_SIDE_TILES):
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) in [WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP]:
				return false
	var ash: Rect2i = rect.grow(Config.ENTRANCE2_ASH_CLEARANCE_TILES)
	for y: int in range(ash.position.y, ash.end.y):
		for x: int in range(ash.position.x, ash.end.x):
			if data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				return false
	return true


## 2-3: the edits that put the second entrance (or the third: `value`) on footprint `rect` (none for an empty rect).
static func entrance2_edits(rect: Rect2i, value: int = WorldData.PLACEABLE_ENTRANCE2) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, y), value))
	return out


## M7b: whether a tree's trunk may take tile `c` (step 6): clean grass at least Config.TREE_EDGE_TILES from the map's sides
## and bottom and Config.TREE_TOP_TILES from its top (the crown rises about 4.4 tiles), its centre at least
## Config.TREE_LIGHT_CLEARANCE_TILES beyond the safe radius, no ash within Config.TREE_ASH_CLEARANCE_TILES, nothing growing
## (a gatherable, soil) and no placeable in the crown's and the trunk's surroundings (Config.TREE_CLEAR_SIDE_TILES to either
## side, from Config.TREE_CLEAR_ABOVE_TILES above to Config.TREE_CLEAR_BELOW_TILES below), not within
## Config.TREE_ENTRANCE_CLEARANCE_TILES of the entrance, and no other tree within Config.TREE_SPACING_TILES.
static func tree_spot_ok(data: WorldData, c: Vector2i) -> bool:
	if c.x < Config.TREE_EDGE_TILES or c.x >= data.size.x - Config.TREE_EDGE_TILES or c.y < Config.TREE_TOP_TILES \
			or c.y >= data.size.y - Config.TREE_EDGE_TILES:
		return false
	if data.terrain_at(c) != Terrain.GRASS or Village.near(data, c, VILLAGE_TREE_MARGIN):
		return false
	var min_px: float = Config.safe_radius_px() + Config.TREE_LIGHT_CLEARANCE_TILES * Config.TILE
	if data.altar_rect.has_area() and ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(data.altar_center_px()) < min_px:
		return false
	var ash: int = Config.TREE_ASH_CLEARANCE_TILES
	for y: int in range(c.y - ash, c.y + ash + 1):
		for x: int in range(c.x - ash, c.x + ash + 1):
			if data.terrain_at(Vector2i(x, y)) == Terrain.ASH or data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				return false
	for y2: int in range(c.y - Config.TREE_CLEAR_ABOVE_TILES, c.y + Config.TREE_CLEAR_BELOW_TILES + 1):
		for x2: int in range(c.x - Config.TREE_CLEAR_SIDE_TILES, c.x + Config.TREE_CLEAR_SIDE_TILES + 1):
			var t: Vector2i = Vector2i(x2, y2)
			if data.get_value(WorldData.Layer.VEGETATION, t) != 0 or data.terrain_at(t) == Terrain.SOIL:
				return false
			if data.get_value(WorldData.Layer.PLACEABLE, t) != WorldData.PLACEABLE_NONE:
				return false
	var way: Rect2i = entrance_rect(data)
	if way.has_area() and way.grow(Config.TREE_ENTRANCE_CLEARANCE_TILES).has_point(c):
		return false
	if way.has_area() and Village.grows(Village.kind_of(data)) and Rect2i(way.position.x - ENTRANCE2_CROWN_SIDE_TILES, way.end.y,
			way.size.x + 2 * ENTRANCE2_CROWN_SIDE_TILES, ENTRANCE2_CROWN_FRONT_TILES).has_point(c):
		return false  # R92: older worlds' trees stay where they were made
	var gap: int = Config.TREE_SPACING_TILES
	for y3: int in range(c.y - gap, c.y + gap + 1):
		for x3: int in range(c.x - gap, c.x + gap + 1):
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x3, y3)) == WorldData.PLACEABLE_TREE:
				return false
	return true


## M7b, step 6: Config.TREE_COUNT trees (random grass tiles from the trees' own stream, Config.TREE_SALT; a tree that finds
## no spot in MAX_ATTEMPTS tries is left out).
static func _place_trees(data: WorldData) -> void:
	if data.size.x <= 2 * Config.TREE_EDGE_TILES or data.size.y <= Config.TREE_TOP_TILES + Config.TREE_EDGE_TILES:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, Config.TREE_SALT])
	for n: int in Config.TREE_COUNT:
		for attempt: int in MAX_ATTEMPTS:
			var c: Vector2i = Vector2i(rng.randi_range(Config.TREE_EDGE_TILES, data.size.x - Config.TREE_EDGE_TILES - 1),
				rng.randi_range(Config.TREE_TOP_TILES, data.size.y - Config.TREE_EDGE_TILES - 1))
			if tree_spot_ok(data, c):
				data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TREE)
				break


## 2-3, step 7: whether the small shrine may stand on tile `c`: inside the map (GATHER_EDGE from its sides), nothing on it (no placeable,
## wall, floor piece, gatherable or crop, drop), not soil, not at the start village, not by the rare zone when it is known (an old world's
## purified zone may hold it: CorruptionSpread.in_rare_zone), not within the light's margin (CorruptionSpread.guarded: an old world's
## altar may have moved by a zone), not in `keep_clear` (ash_shrine_spots: the altar's spawn slots, a saved world's bodies).
static func ash_shrine_spot_ok(data: WorldData, c: Vector2i, keep_clear: Dictionary[Vector2i, bool] = {}) -> bool:
	if c.x < GATHER_EDGE or c.y < GATHER_EDGE or c.x >= data.size.x - GATHER_EDGE or c.y >= data.size.y - GATHER_EDGE:
		return false
	if keep_clear.has(c) or CorruptionSpread.in_rare_zone(data, c) 			or CorruptionSpread.guarded(data, c, CorruptionSpread.guard_zone(data)):
		return false
	if data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE or data.get_value(WorldData.Layer.WALL, c) != 0 \
			or data.get_value(WorldData.Layer.VEGETATION, c) != 0 or data.has_floor_piece(c):
		return false
	if data.terrain_at(c) == Terrain.SOIL or Village.near(data, c, 1):
		return false
	return data.drops_at(c).is_empty()


## 2-3, step 7: the ash zones' middle tiles (x, y = the tile, z = the zone id) of the world `data`, as generate() picked them for its seed,
## size and start village: `data.ash_centres` when SurfaceGen just made it, else from generating it again (a saved world's zones may be
## purified, or its altar moved, since) and kept there (neither saved nor hashed: WorldRules asks twice).
static func ash_zones_of(data: WorldData) -> Array[Vector3i]:
	if data.ash_centres.is_empty():
		var made: WorldData = _made_again(data)
		data.ash_centres = made.ash_centres
		data.ash_first = made.ash_first
	return data.ash_centres


## ash_zones_of's second generation. A start-village world made before a zone's middle kept off the village has the zones of that rule: they
## differ only when one of its middles lies by the village, and then the world's own ash says which rule made it. Land that spread for long
## may match the other rule's ash as well (5 of the 109 such worlds of seeds 1-1200, after 600 spread ticks) and gets that rule's middles:
## harmless, for a world that spread has its shrines, and each feeds the same zone by either (the file keeps it too: WorldSave.apply_spread).
static func _made_again(data: WorldData) -> WorldData:
	var village: int = Village.kind_of(data)
	if village == Village.Kind.RIVER:  # younger than that rule: no world with it was made by the one before
		return generate(data.world_seed, data.size, village)
	var before: WorldData = generate(data.world_seed, data.size, village, true)
	for z: Vector3i in before.ash_centres:
		if Village.near(data, Vector2i(z.x, z.y), VILLAGE_ASH_MARGIN):
			var now: WorldData = generate(data.world_seed, data.size, village)
			return before if _same_ash(data, before) > _same_ash(data, now) else now
	return before


## The tiles that carry the same ash zone in `a` and `b`.
static func _same_ash(a: WorldData, b: WorldData) -> int:
	var of_a: PackedByteArray = a.layers[WorldData.Layer.CORRUPTION]
	var of_b: PackedByteArray = b.layers[WorldData.Layer.CORRUPTION]
	var n: int = 0
	for i: int in of_a.size():
		if of_a[i] != 0 and of_a[i] == of_b[i]:
			n += 1
	return n


## 2-3, step 7: where each zone of `zones` (ash_zones_of) puts its shrine: x, y = the tile, z = the zone id, per zone with a free tile
## (ash_shrine_spot_ok) at its middle or within Config.ASH_SHRINE_SEARCH_TILES of it (rings of growing Chebyshev distance, row by row), on
## the zone's own ash when it has such a tile (a middle next to the start village has grass beside it, an old world's zone may be purified).
## `bodies`: the feet positions a shrine keeps off (shrine_keep_clear).
static func ash_shrine_spots(data: WorldData, zones: Array[Vector3i], bodies: Array[Vector2] = []) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var keep_clear: Dictionary[Vector2i, bool] = shrine_keep_clear(data, bodies)
	for z: Vector3i in zones:
		var spot: Vector2i = _nearest_shrine_spot(data, z, keep_clear)
		if spot != Walls.NO_CELL:
			out.append(Vector3i(spot.x, spot.y, z.z))
	return out


## 2-3, step 7: the tiles a shrine put down now keeps off: the tile of each of the altar's spawn slots' feet (GameWorld.spawn_point's
## rule) and the tiles around each feet position of `bodies` (a saved world's heretics and creatures, WorldRules.place_spread: a blocking tile
## under or beside one would hold it fast).
static func shrine_keep_clear(data: WorldData, bodies: Array[Vector2]) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if data.altar_rect.has_area():
		for o: Vector2i in Village.slot_offsets(data, data.altar_rect):
			var feet: Vector2 = data.altar_center_px() + Vector2(o)
			out[Vector2i(floori(feet.x / Config.TILE), floori(feet.y / Config.TILE))] = true
	for feet: Vector2 in bodies:
		var c: Vector2i = Vector2i(floori(feet.x / Config.TILE), floori(feet.y / Config.TILE))
		for oy: int in range(-1, 2):
			for ox: int in range(-1, 2):
				out[c + Vector2i(ox, oy)] = true
	return out


static func _nearest_shrine_spot(data: WorldData, want: Vector3i, keep_clear: Dictionary[Vector2i, bool]) -> Vector2i:
	for own_ash: bool in [true, false]:
		for d: int in Config.ASH_SHRINE_SEARCH_TILES + 1:
			for y: int in range(want.y - d, want.y + d + 1):
				for x: int in range(want.x - d, want.x + d + 1):
					if maxi(absi(x - want.x), absi(y - want.y)) != d or (own_ash and data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != want.z):
						continue
					if ash_shrine_spot_ok(data, Vector2i(x, y), keep_clear):
						return Vector2i(x, y)
	return Walls.NO_CELL


## 2-3, step 7: the edits that put the shrines of `spots` (ash_shrine_spots) down: one PLACEABLE cell each, in zone order.
static func ash_shrine_edits(spots: Array[Vector3i]) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for s: Vector3i in spots:
		out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(s.x, s.y), WorldData.PLACEABLE_ASH_SHRINE))
	return out
