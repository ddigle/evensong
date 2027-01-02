class_name CorruptionSpread
extends RefCounted
## 2-3 (● gameplay-design §3.7 R70, game-concept §5; every number ○, Config "2-3 (the corruption's slow spread)"; 2-4a: in a
## session the host's, SessionHost._step_spread): corruption creeping over the surface from its sources, one tile at a time.
##
## The sources (`sources`): the surface round the dungeon entrance (Kind.ENTRANCE, its land CORRUPTION = ENTRANCE_ZONE), active while the
## dungeon's heretic shrine stands (DungeonGen.shrine_rect: breaking it stops the entrance), and the small heretic shrine of each ash zone
## (Kind.SHRINE, WorldData.PLACEABLE_ASH_SHRINE, its land = the zone's id), active while it stands: attacks break it like the dungeon's shrine
## (Arena: a swing, a weapon skill's arc, a shot; Config.ASH_SHRINE_HP), and then that zone stops. 2-3 (● §7 R75): the second dungeon's
## entrance too (a second Kind.ENTRANCE source, its land ENTRANCE2_ZONE), from when its seal breaks (WorldData.entrance2_open) on until
## the corrupted saint down there is dead (● §9 R77, WorldProgress.boss2_defeated). The third dungeon's, where there is one, the same with its own
## (Config.ENTRANCE3_TIER, boss3_defeated).
##
## Every `interval` ticks of the game clock (Config.SPREAD_INTERVAL_TICKS; the offline game steps it every tick on either map, Main.step_spread)
## each active source takes one tile (spread_now): one of the clean tiles touching (4 ways) its own land or its footprint, within its reach
## (Source.radius_tiles from its middle), that open_tile allows, drawn from the source's own random stream (seeded from the world seed, Config.
## SPREAD_SALT and the source's tile: no generator, arena, herd or boss stream moves, and one source's draws never move another's). A tile
## taken becomes ash with the source's id, as edits (CORRUPTION, then FLOOR: purification's in reverse) the caller applies through
## GameWorld.apply_edit, so the ground, the fields' withering, the heretics' spawn tiles and the creatures follow the data as after a purify.
## Spread land stays; purification (the paladin's channel, holy water) takes it back as before, and an active source takes purified tiles
## again (they are clean tiles next to its land). Land whose source has stopped stays until purified.
##
## open_tile (● the base is safe, the rest IMPL so nothing breaks): never a tile a lit crop would wither from (guarded: within
## Config.CROP_CORRUPTION_REACH_TILES of a tile in the altar's light, Farming.in_light, the light at least as wide as its tier 1 reaches
## (guard_zone) around the altar as it stands now: a moved altar moves the margin, and the raise to tier 1 finds none of the spread inside its
## wider light's margin; ● §7 R79: the raise to tier 2 cleans what lies in its own, cleanse_cells), never the start village
## (+ SurfaceGen.VILLAGE_ASH_MARGIN) nor the rare zone (in_rare_zone: the square its
## site keeps clear of ash); only plain grass with nothing on it: no placeable (a fixture, a station, a tree, a torch, a death bag),
## no built wall or door, no floor piece, no soil (so no field), and no soil next to it (ash beside soil has no tile: WorldData.can_set_terrain).
## Gatherables and drops on a taken tile stay. While the altar is carried (no light to keep the margin from) the spread waits.
##
## World state (WorldSave "SPRD", format 3): the clock, and per source its hit points and random state. The shrines' places are the
## PLACEABLE layer's (SurfaceGen.ash_shrine_edits puts them down); which zone a shrine feeds is the zone whose middle is nearest it.

enum Kind { ENTRANCE, SHRINE }
const KIND_NAMES: PackedStringArray = ["entrance", "shrine"]
## The entrance's land: the CORRUPTION value after the generator's ash zones (1..Config.ASH_ZONE_COUNT).
const ENTRANCE_ZONE: int = Config.ASH_ZONE_COUNT + 1
const ENTRANCE2_ZONE: int = Config.ASH_ZONE_COUNT + 2
## The third's (the one between them is the procession's land, Procession.ZONE).
const ENTRANCE3_ZONE: int = Config.ASH_ZONE_COUNT + 4
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## One source of the spread.
class Source:
	extends RefCounted
	var kind: int = CorruptionSpread.Kind.SHRINE
	## The CORRUPTION value its land carries (an ash zone's id; the entrance: ENTRANCE_ZONE).
	var zone: int = 0
	## Its footprint: the entrance's, or the shrine's one tile.
	var rect: Rect2i = Rect2i()
	## A shrine's hit points (0 once broken; the entrance has none).
	var hp: int = 0
	## Display: ticks the shrine shows a hit (Config.HIT_FLASH_TICKS).
	var flash: int = 0
	## View only: whose its last blow was and how he struck (Arena.shrine_by, shrine_how).
	var struck_by: int = 0
	var struck_how: HereticSim.Struck = HereticSim.Struck.AFAR
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	## Tiles it took since this world was opened (logs, tests).
	var taken: int = 0

	func centre_px() -> Vector2:
		return (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Config.TILE

	func radius_tiles() -> int:
		return Config.SPREAD_ENTRANCE_RADIUS_TILES if kind == CorruptionSpread.Kind.ENTRANCE else Config.SPREAD_SHRINE_RADIUS_TILES

	func describe() -> String:
		return "%s@%d,%d zone=%d hp=%d taken=%d" % [CorruptionSpread.KIND_NAMES[kind], rect.position.x, rect.position.y, zone, hp, taken]


## The surface it spreads on, and the dungeon whose shrine feeds the entrance (null: unknown, the entrance stays active).
var data: WorldData = null
var dungeon: WorldData = null
var sources: Array[Source] = []
## Ticks since the last spread tick.
var clock: int = 0
## Ticks between spread ticks (Config.SPREAD_INTERVAL_TICKS; --spread-fast: SPREAD_FAST_INTERVAL_TICKS).
var interval: int = Config.SPREAD_INTERVAL_TICKS
## The tiles the last spread tick took (the view's shimmer, the log).
var newest: Array[Vector2i] = []
## Counters for logs and tests.
var stats: Dictionary[String, int] = {}
## Loop 12-23 (perf): the tiles each source may take (candidates, by its index in `sources`), looked for in the ticks before the spread tick, one
## source a tick (_look_ahead), so the spread tick does not scan every source's reach at once. Only good while the ground is as `_ahead_ground`
## keeps it (_ground); otherwise the spread tick looks again. Not saved: a world opened between just looks at its spread tick.
var _ahead: Dictionary[int, Array] = {}
var _ahead_ground: Array = []


## The sources of surface `p_data`: the entrance (when it has one), then every shrine standing or broken, row by row, each feeding the zone
## of `zones` (SurfaceGen.ash_zones_of: x, y = a zone's middle, z = its id) whose middle is nearest. `p_dungeon`: the world's dungeon.
func setup(p_data: WorldData, p_dungeon: WorldData, world_seed: int, zones: Array[Vector3i]) -> void:
	data = p_data
	dungeon = p_dungeon
	sources.clear()
	clock = 0
	newest.clear()
	stats.clear()
	_ahead.clear()
	var way: Rect2i = SurfaceGen.entrance_rect(data)
	if way.has_area():
		_add(Kind.ENTRANCE, ENTRANCE_ZONE, way, world_seed)
	var tiles: Array[Vector2i] = []
	for p: int in [WorldData.PLACEABLE_ASH_SHRINE, WorldData.PLACEABLE_ASH_SHRINE_BROKEN]:
		for r: Rect2i in data.footprints(p):
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					tiles.append(Vector2i(x, y))
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c: Vector2i in tiles:
		var zone: int = nearest_zone(c, zones)
		if zone > 0:
			var s: Source = _add(Kind.SHRINE, zone, Rect2i(c, Vector2i.ONE), world_seed)
			s.hp = Config.ASH_SHRINE_HP if tile_standing(s) else 0
	var way2: Rect2i = SurfaceGen.entrance2_rect(data)
	if way2.has_area():
		_add(Kind.ENTRANCE, ENTRANCE2_ZONE, way2, world_seed)  # R75: last, so the other sources keep their turns
	var way3: Rect2i = SurfaceGen.entrance3_rect(data)
	if way3.has_area():
		_add(Kind.ENTRANCE, ENTRANCE3_ZONE, way3, world_seed)  # and this one after it


## The id of the zone of `zones` whose middle is nearest tile `c` (the first on a tie; 0 when there is none).
static func nearest_zone(c: Vector2i, zones: Array[Vector3i]) -> int:
	var best: int = 0
	var best_d: int = -1
	for z: Vector3i in zones:
		var d: int = (z.x - c.x) * (z.x - c.x) + (z.y - c.y) * (z.y - c.y)
		if best_d < 0 or d < best_d:
			best_d = d
			best = z.z
	return best


func _add(kind: int, zone: int, rect: Rect2i, world_seed: int) -> Source:
	var s: Source = Source.new()
	s.kind = kind
	s.zone = zone
	s.rect = rect
	s.rng.seed = hash([world_seed, Config.SPREAD_SALT, kind, rect.position.x, rect.position.y])
	sources.append(s)
	return s


func stat(key: String) -> int:
	var v: int = stats.get(key, 0)
	return v


func count(key: String, n: int = 1) -> void:
	var v: int = stats.get(key, 0)
	stats[key] = v + n


## Whether shrine source `s` still stands: hit points left and its tile a standing shrine (a shrine its last blow broke this step stands no
## more, though the edits that show it broken come after the arena's step: a second arrow the same step does not break it again).
func standing(s: Source) -> bool:
	return s.hp > 0 and tile_standing(s)


## Whether shrine source `s`'s tile is a standing shrine (setup and a load read its hit points from it).
func tile_standing(s: Source) -> bool:
	return s.kind == Kind.SHRINE and data.get_value(WorldData.Layer.PLACEABLE, s.rect.position) == WorldData.PLACEABLE_ASH_SHRINE


## Whether the dungeon's heretic shrine still stands (no dungeon known: as if it did).
func entrance_open() -> bool:
	return dungeon == null or DungeonGen.shrine_rect(dungeon).has_area()


## Whether source `s` spreads now: a standing shrine, or the entrance while the dungeon's shrine stands.
func active(s: Source) -> bool:
	if s.kind == Kind.ENTRANCE:
		if s.zone == ENTRANCE2_ZONE:
			return data.entrance2_open() and not WorldProgress.boss2_dead(data)  # 2-3 (● R77): the saint's death stops it for good
		if s.zone == ENTRANCE3_ZONE:
			return data.open_to(Config.MAP_DUNGEON3) and not WorldProgress.boss3_dead(data)
		return entrance_open()
	return standing(s)


## One tick of the game clock: a shrine's hit display fades; every `interval` ticks the sources spread (spread_now). Returns the edits.
func step() -> Array[EditLog.WorldEdit]:
	for s: Source in sources:
		if s.flash > 0:
			s.flash -= 1
	clock += 1
	if clock < maxi(interval, 1):
		if interval - clock <= sources.size():
			_look_ahead(interval - clock - 1)
		return [] as Array[EditLog.WorldEdit]
	clock = 0
	return spread_now()


## Every active source takes one tile now (the class comment's rule), in source order (a tile one took is not another's). Returns the
## edits: CORRUPTION = the source's zone, then FLOOR = ash, per tile. None while the altar is carried.
func spread_now() -> Array[EditLog.WorldEdit]:
	newest.clear()
	var out: Array[EditLog.WorldEdit] = []
	if data == null or not data.altar_rect.has_area():
		count("waited")
		return out
	var zone: SafeZone = guard_zone(data)
	var taken: Dictionary[Vector2i, bool] = {}
	if not _ahead.is_empty() and _ahead_ground != _ground():
		_ahead.clear()
	for i: int in sources.size():
		var s: Source = sources[i]
		if not active(s):
			continue
		var cands: Array[Vector2i] = []
		if _ahead.has(i):
			for c: Vector2i in _ahead[i]:
				if not taken.has(c):
					cands.append(c)
		else:
			cands = candidates(s, zone, taken)
		if cands.is_empty():
			count("full")
			continue
		if _ahead.has(i):
			count("looked_ahead")
		var c: Vector2i = cands[s.rng.randi_range(0, cands.size() - 1)]
		taken[c] = true
		s.taken += 1
		newest.append(c)
		out.append(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c, s.zone))
		out.append(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.ASH))
	count("crept", newest.size())
	_ahead.clear()
	return out


## Looks for source `i`'s tiles before the spread tick (_ahead); what was found on other ground is dropped first.
func _look_ahead(i: int) -> void:
	if data == null or not data.altar_rect.has_area() or not active(sources[i]):
		return
	var ground: Array = _ground()
	if _ahead_ground != ground:
		_ahead.clear()
		_ahead_ground = ground
	_ahead[i] = candidates(sources[i], guard_zone(data))


## Everything candidates() reads that can change: the layers (copies: a kept reference would follow the writes), the light the margin keeps
## from, the rare zone and the village.
func _ground() -> Array:
	var zone: SafeZone = guard_zone(data)
	return [data.layers[WorldData.Layer.CORRUPTION].duplicate(), data.layers[WorldData.Layer.FLOOR].duplicate(),
		data.layers[WorldData.Layer.PLACEABLE].duplicate(), data.layers[WorldData.Layer.WALL].duplicate(),
		data.layers[WorldData.Layer.FLOOR_PIECE].duplicate(), zone.center, zone.radius, data.rare_zone, village_ash_rect(data)]


## The tiles source `s` may take now, row by row: clean, within its reach, touching its land or its footprint, open_tile, not in `taken`.
## `zone`: the light the margin keeps from (guard_zone). Reads the corruption grid directly, the cheap test first (a spread tick scans every
## source's reach in one go): next to its land by the grid, next to its footprint (_touches) only round that.
func candidates(s: Source, zone: SafeZone, taken: Dictionary[Vector2i, bool] = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var mid: Vector2 = s.centre_px()
	var r: int = s.radius_tiles()
	var reach_sq: float = float(r * Config.TILE) * float(r * Config.TILE)
	var c0: Vector2i = Vector2i(floori(mid.x / Config.TILE), floori(mid.y / Config.TILE))
	var w: int = data.size.x
	var h: int = data.size.y
	var grid: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
	var any_taken: bool = not taken.is_empty()
	var village: Rect2i = village_ash_rect(data)
	var own: int = s.zone
	var mouth: Rect2i = s.rect.grow(1)
	for y: int in range(maxi(c0.y - r - 1, 0), mini(c0.y + r + 2, h)):
		var dy: float = (y + 0.5) * Config.TILE - mid.y
		var row: int = y * w
		for x: int in range(maxi(c0.x - r - 1, 0), mini(c0.x + r + 2, w)):
			var i: int = row + x
			if grid[i] != 0:
				continue
			if not ((x + 1 < w and grid[i + 1] == own) or (x > 0 and grid[i - 1] == own) or (y + 1 < h and grid[i + w] == own) \
					or (y > 0 and grid[i - w] == own) or (mouth.has_point(Vector2i(x, y)) and _touches(s, Vector2i(x, y)))):
				continue
			var dx: float = (x + 0.5) * Config.TILE - mid.x
			if dx * dx + dy * dy > reach_sq:
				continue
			var c: Vector2i = Vector2i(x, y)
			if any_taken and taken.has(c):
				continue
			if _open(data, c, zone, village):
				out.append(c)
	return out


func _touches(s: Source, c: Vector2i) -> bool:
	for d: Vector2i in STEPS:
		var n: Vector2i = c + d
		if s.rect.has_point(n) or data.get_value(WorldData.Layer.CORRUPTION, n) == s.zone:
			return true
	return false


## Whether corruption may creep onto tile `c` of `d` (the class comment's list), `zone` = the light its margin keeps from (guard_zone).
static func open_tile(d: WorldData, c: Vector2i, zone: SafeZone) -> bool:
	return _open(d, c, zone, village_ash_rect(d))


## The start village's tiles with its ash margin (Village.near with SurfaceGen.VILLAGE_ASH_MARGIN; no village: an empty rect).
static func village_ash_rect(d: WorldData) -> Rect2i:
	var r: Rect2i = Village.rect(d)
	return r.grow(SurfaceGen.VILLAGE_ASH_MARGIN) if r.has_area() else Rect2i()


## open_tile with the village's rect worked out once (village_ash_rect), the cheap tests first (a spread tick asks it of every tile at
## its sources' edges).
static func _open(d: WorldData, c: Vector2i, zone: SafeZone, village: Rect2i) -> bool:
	if not d.in_bounds(c) or d.terrain_at(c) != Terrain.GRASS or village.has_point(c):
		return false
	var w: int = d.size.x
	var i: int = c.y * w + c.x
	if d.layers[WorldData.Layer.PLACEABLE][i] != WorldData.PLACEABLE_NONE or d.layers[WorldData.Layer.WALL][i] != 0 \
			or d.layers[WorldData.Layer.FLOOR_PIECE][i] != WorldData.FLOOR_PIECE_NONE:
		return false
	if in_rare_zone(d, c) or guarded(d, c, zone):
		return false
	if c.x < 1 or c.y < 1 or c.x >= w - 1 or c.y >= d.size.y - 1:
		return d.can_set_terrain(c, Terrain.ASH)
	var ground: PackedByteArray = d.layers[WorldData.Layer.FLOOR]  # can_set_terrain off the map's edge: soil is all that ash may not touch
	return ground[i - 1] != Terrain.SOIL and ground[i + 1] != Terrain.SOIL \
		and ground[i - w - 1] != Terrain.SOIL and ground[i - w] != Terrain.SOIL and ground[i - w + 1] != Terrain.SOIL \
		and ground[i + w - 1] != Terrain.SOIL and ground[i + w] != Terrain.SOIL and ground[i + w + 1] != Terrain.SOIL


## The light the spread's margin keeps from on surface `d`: around the altar as it stands now, as wide as its light, at least tier 1's
## (Config.SPREAD_GUARD_TIER), so the raise to tier 1 never finds spread land inside its new light's margin (the crops of the newly lit ring
## never wither from it: ● §3.7). No altar (carried): an empty zone.
static func guard_zone(d: WorldData) -> SafeZone:
	var zone: SafeZone = SafeZone.for_world(d)
	if zone.radius <= 0.0:
		return zone
	return SafeZone.new(zone.center, maxf(zone.radius, Config.safe_radius_px_at(Config.SPREAD_GUARD_TIER)))


## 2-3 (● §7 R79 "올리는 순간 새 빛 안과 그 가장자리의 오염된 땅이 깨끗해진다"): the corrupted tiles of surface `d` that go clean when its altar, where
## it stands now, is raised to tier `tier`: every one `guarded` from that tier's light (lit, or within a crop's reach of a lit tile: no crop of
## the new light withers), row by row. No altar (carried): none. Purify.edits_for makes the edits.
static func cleanse_cells(d: WorldData, tier: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if d == null or not d.altar_rect.has_area():
		return out
	var zone: SafeZone = SafeZone.new(d.altar_center_px(), Config.safe_radius_px_at(tier))
	var reach: int = ceili(zone.radius / Config.TILE) + Config.CROP_CORRUPTION_REACH_TILES + 1
	var mid: Vector2i = Vector2i((zone.center / Config.TILE).floor())
	for y: int in range(mid.y - reach, mid.y + reach + 1):
		for x: int in range(mid.x - reach, mid.x + reach + 1):
			var c: Vector2i = Vector2i(x, y)
			if Purify.is_corrupted(d, c) and guarded(d, c, zone):
				out.append(c)
	return out


## ● §3.7 "제단 빛에서 2칸 앞": whether corruption on tile `c` would reach a tile in light `zone` (Farming.in_light: all four corners
## inside) within Config.CROP_CORRUPTION_REACH_TILES (Chebyshev): the reach a lit crop withers from (Farming.near_corruption), so a crop at
## the light's edge never withers from the spread. Exact and cheap: a tile is lit when its farthest corner is, and that corner's squared
## distance is a sum of one term per axis, so the square's nearest-to-lit tile is found axis by axis (whole pixels: no rounding).
static func guarded(_d: WorldData, c: Vector2i, zone: SafeZone) -> bool:
	if zone == null or zone.radius <= 0.0:
		return false
	var reach: int = Config.CROP_CORRUPTION_REACH_TILES
	return _nearest_far_sq(c.x, reach, zone.center.x) + _nearest_far_sq(c.y, reach, zone.center.y) <= zone.radius * zone.radius


## The least, over tiles `v - reach .. v + reach` along one axis, of the squared distance from `centre` to the tile's farther edge.
## (the tile the centre lies on, or the one of them nearest it).
static func _nearest_far_sq(v: int, reach: int, centre: float) -> float:
	var t: int = clampi(floori(centre / Config.TILE), v - reach, v + reach)
	var far: float = maxf(absf(t * Config.TILE - centre), absf((t + 1) * Config.TILE - centre))
	return far * far


## ○ §3.7 "희귀 생물 구역에도 번지지 않음": whether tile `c` lies in the square the rare zone's site keeps clear of ash (its radius +
## Config.RARE_ZONE_ASH_CLEARANCE_TILES from its middle, Chebyshev: RareZone.site_ok), so the zone, placed again from the map on every load,
## stays where it is (no zone yet: false; WorldRules.place_spread places it before the first spread).
static func in_rare_zone(d: WorldData, c: Vector2i) -> bool:
	var z: RareZone = d.rare_zone
	if z == null:
		return false
	return maxi(absi(c.x - z.center.x), absi(c.y - z.center.y)) <= z.radius + Config.RARE_ZONE_ASH_CLEARANCE_TILES


# --- the small shrines (Arena hits them) -----------------------------------------------------------------------------

## The index (in `sources`) of the standing shrine on tile `c` (standing: hit points left, not only its tile), or -1.
func shrine_at(c: Vector2i) -> int:
	for i: int in sources.size():
		if sources[i].kind == Kind.SHRINE and sources[i].rect.has_point(c) and standing(sources[i]):
			return i
	return -1


## The indices of the standing shrines, in source order.
func standing_shrines() -> Array[int]:
	var out: Array[int] = []
	for i: int in sources.size():
		if standing(sources[i]):
			out.append(i)
	return out


## `amount` damage on standing shrine `i` (● §3.0: anyone destroys a corruption source by combat). At 0 it breaks: its tile becomes
## WorldData.PLACEABLE_ASH_SHRINE_BROKEN (the edits returned, once: at 0 it no longer stands).
func damage(i: int, amount: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if i < 0 or i >= sources.size() or amount <= 0 or not standing(sources[i]):
		return out
	var s: Source = sources[i]
	s.hp = maxi(s.hp - amount, 0)
	s.flash = Config.HIT_FLASH_TICKS
	count("shrine_hits")
	if s.hp > 0:
		return out
	for y: int in range(s.rect.position.y, s.rect.end.y):
		for x: int in range(s.rect.position.x, s.rect.end.x):
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_ASH_SHRINE_BROKEN))
	count("shrine_broken")
	return out


## The corrupted tiles of source `s`'s land (tests, logs).
func land_of(s: Source) -> int:
	return data.layers[WorldData.Layer.CORRUPTION].count(s.zone)


func describe() -> String:
	var parts: PackedStringArray = []
	for s: Source in sources:
		parts.append(s.describe() + ("" if active(s) else " stopped"))
	return "clock=%d/%d %s" % [clock, interval, "; ".join(parts)]
