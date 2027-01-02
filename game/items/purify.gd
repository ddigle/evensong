class_name Purify
extends RefCounted
## Purification (M5b, offline first): taking corrupted ground back. Pure functions on WorldData + Inventory like
## items/farming.gd; the caller applies the edits (offline core/main.gd; M5c: the host, net/session_host.gd).
##
## ● decided (gameplay-design §3.0 R11, paladin row): anyone purifies a few tiles with holy water (공용 수행); the wide
## purification channel is the paladin's (클래스 전용 "광역 정화 채널링"). The shop's holy water (대체 수단) is the merchant's,
## M8a (items/shop.gd). Corruption sources and re-corruption are not here: the slice has no spread (○ §3.7, game-concept §5).
## ○ / not in the docs (PROVISIONAL, core/config.gd "M5b", README "임시값" M5b):
##   - holy water: a click with it on a target tile in reach plays Config.HOLY_WATER_ANIM; on its effect frame one is used
##     and every corrupted tile within Config.HOLY_WATER_RADIUS_TILES (Chebyshev) of the target is purified. Nothing
##     corrupted there: refused, nothing used;
##   - the channel: F with nothing to pick up on the target tile starts it (○ §1 "F … 정화 시작") while a corrupted tile
##     lies within Config.PURIFY_START_REACH_TILES of the feet tile; it runs Config.PURIFY_CHANNEL_TICKS standing (the
##     shared simulation, actors/player_sim.gd: moving, dashing, a use, a hit or going down break it) and then purifies
##     every corrupted tile within Config.PURIFY_RADIUS_TILES of the feet tile (a disc of tile centres), further beside a
##     source that was stopped (channel_reach);
##   - what purified ground becomes: grass at once (FLOOR ash -> grass, CORRUPTION -> 0; the grass <-> ash tiles of the
##     corruption v05 set draw the zone's new edge). The ash going away is only shown (world/purify_view.gd: an ash
##     smear and a gold flash for a moment), never stored. What lies on a purified tile (the ash-side gatherables) stays.
## Purified tiles are ordinary world edits, so the snapshot, the hash and the edit log carry them; the heretics' spawn
## tiles around the zones (Arena.sync_world) and the crops next to them (Farm.step: Farming.withers_at) follow the data.

const HOLY_WATER: StringName = &"holy_water"
## ● the class that channels the wide purification (gameplay-design §3.0 R11).
const PALADIN: String = "paladin"

## Why holy water or the channel was refused (logs and tests count these).
const WHY_NOTHING: String = "nothing to purify"
const WHY_PALADIN: String = "paladin only"
const WHY_NOT_HOLY: String = "not holy water"
const WHY_GONE: String = "the holy water is gone"
## playtest2 dungeon2-1: F for the channel while flinching (PlayerSim starts no channel then): said, standing in a pool (whose pulses keep the
## flinch coming) or not. View only: the rule is PlayerSim's.
const WHY_FLINCH: String = "flinching"
const WHY_FLINCH_POOL: String = "flinching in a pool"
## playtest2 dungeon2-q2: a channel ended with nothing left in its area (it started with some: another player or holy water took it meanwhile).
const WHY_CLEARED: String = "cleared meanwhile"


## What a pour or a finished channel did: ok or why not, the tiles purified (row order of the area) and their edits.
class Result:
	extends RefCounted
	var why: String = ""
	var cells: Array[Vector2i] = []
	var edits: Array[EditLog.WorldEdit] = []
	## R75: every tile it was poured or prayed over (the corruption pools on them go, Arena.cleanse_pools_on).
	var area: Array[Vector2i] = []

	func ok() -> bool:
		return why.is_empty()

	static func refused(reason: String) -> Result:
		var r: Result = Result.new()
		r.why = reason
		return r


static func is_holy_water(id: StringName) -> bool:
	return id == HOLY_WATER


## Whether tile `c` is corrupted (the CORRUPTION layer: a zone id; the generator keeps it with the ash floor).
static func is_corrupted(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and data.get_value(WorldData.Layer.CORRUPTION, c) != 0


## The tick of the pouring action on which holy water works (Config.HOLY_WATER_EFFECT_FRAME).
static func impact_tick() -> int:
	return Config.HOLY_WATER_EFFECT_FRAME * Config.ACTION_FRAME_TICKS


## The tiles one holy water reaches around target `c`: Chebyshev Config.HOLY_WATER_RADIUS_TILES, row by row.
static func holy_water_area(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: int = Config.HOLY_WATER_RADIUS_TILES
	for y: int in range(c.y - r, c.y + r + 1):
		for x: int in range(c.x - r, c.x + r + 1):
			out.append(Vector2i(x, y))
	return out


## Whether a source of the spread that spreads no more (CorruptionSpread: a small heretic shrine that was broken, the second entrance once the saint is
## dead) lies within Config.PURIFY_SEAL_NEAR_TILES (Chebyshev) of tile `c`. Read off the map, so a guest's machine says the same as the host's. Not the
## first entrance: what stops that one stands in the dungeon, which a guest on the surface may not have.
static func stopped_source(data: WorldData, c: Vector2i) -> bool:
	var r: int = Config.PURIFY_SEAL_NEAR_TILES
	for y: int in range(c.y - r, c.y + r + 1):
		for x: int in range(c.x - r, c.x + r + 1):
			if not data.in_bounds(Vector2i(x, y)):
				continue
			var p: int = data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))
			if p == WorldData.PLACEABLE_ASH_SHRINE_BROKEN or p == WorldData.PLACEABLE_ENTRANCE2 and WorldProgress.boss2_dead(data) \
					or p == WorldData.PLACEABLE_ENTRANCE3 and WorldProgress.boss3_dead(data):
				return true
	return false


## ○ (docs/design/life.md): whether what a channel by feet tile `c` would cleanse is taken again (CorruptionSpread): ash of a small heretic shrine's zone by it, and the
## nearest of those shrines that reaches here stands. Read off the map, as stopped_source.
static func comes_back(data: WorldData, c: Vector2i) -> bool:
	var near: int = Config.PURIFY_START_REACH_TILES
	var ash: bool = false
	for i: int in (2 * near + 1) * (2 * near + 1):
		var zone: int = data.get_value(WorldData.Layer.CORRUPTION, c + Vector2i(i % (2 * near + 1), i / (2 * near + 1)) - Vector2i(near, near))
		ash = ash or zone > 0 and zone <= Config.ASH_ZONE_COUNT
	if not ash:
		return false
	var r: int = Config.SPREAD_SHRINE_RADIUS_TILES
	var least: int = r * r + 1
	var stands: bool = false
	for y: int in range(c.y - r, c.y + r + 1):
		for x: int in range(c.x - r, c.x + r + 1):
			var far: int = (Vector2i(x, y) - c).length_squared()
			if far >= least or not data.in_bounds(Vector2i(x, y)):
				continue
			var p: int = data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))
			if p == WorldData.PLACEABLE_ASH_SHRINE or p == WorldData.PLACEABLE_ASH_SHRINE_BROKEN:
				least = far
				stands = p == WorldData.PLACEABLE_ASH_SHRINE
	return stands


## How far (tiles) a channel around tile `centre` reaches.
static func channel_reach(data: WorldData, centre: Vector2i) -> int:
	return Config.PURIFY_SEAL_RADIUS_TILES if stopped_source(data, centre) else Config.PURIFY_RADIUS_TILES


## The tiles a finished channel reaches around its centre tile: every tile whose centre lies within
## `r` (channel_reach) tiles of the centre tile's centre, row by row.
static func channel_area(centre: Vector2i, r: int = Config.PURIFY_RADIUS_TILES) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(centre.y - r, centre.y + r + 1):
		for x: int in range(centre.x - r, centre.x + r + 1):
			var d: Vector2i = Vector2i(x, y) - centre
			if d.x * d.x + d.y * d.y <= r * r:
				out.append(Vector2i(x, y))
	return out


## The corrupted tiles among `cells` (in their order).
static func corrupted_in(data: WorldData, cells: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in cells:
		if is_corrupted(data, c):
			out.append(c)
	return out


## The edits that purify `cells` (each corrupted one: CORRUPTION 0, then an ash floor becomes grass).
static func edits_for(data: WorldData, cells: Array[Vector2i]) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for c: Vector2i in cells:
		if not is_corrupted(data, c):
			continue
		out.append(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c, 0))
		if data.terrain_at(c) == Terrain.ASH:
			out.append(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.GRASS))
	return out


## Why holy water may not be poured on tile `c` from feet `feet` ("" = it may): on the map, in reach
## (WorldItems.in_reach), something corrupted within its area.
static func holy_water_refusal(data: WorldData, feet: Vector2, c: Vector2i) -> String:
	if not data.in_bounds(c):
		return WorldItems.WHY_OUTSIDE
	if not WorldItems.in_reach(feet, c):
		return WorldItems.WHY_REACH
	if corrupted_in(data, holy_water_area(c)).is_empty() and not pools_on(data, holy_water_area(c)):
		return WHY_NOTHING
	return ""


## R75 (● gameplay-design §9, the bloated): corruption pool `pool` (WorldData.pools: its middle and radius, px) lies on one of `cells`.
static func pool_on(pool: Vector3, cells: Array[Vector2i]) -> bool:
	var at: Vector2 = Vector2(pool.x, pool.y)
	for c: Vector2i in cells:
		var lo: Vector2 = Vector2(c * Config.TILE)
		if at.clamp(lo, lo + Vector2(Config.TILE, Config.TILE)).distance_to(at) < pool.z:
			return true
	return false


## R75: any pool of `data` lies on one of `cells` (a session's data has none).
static func pools_on(data: WorldData, cells: Array[Vector2i]) -> bool:
	for pool: Vector3 in data.pools:
		if pool_on(pool, cells):
			return true
	return false


## The holy water's effect frame (one rule for offline Main and M5c's host): checked again, one taken out of `inv`
## (the action's `slot` when it still holds holy water, else the first stack of it), the area purified.
static func pour(data: WorldData, feet: Vector2, inv: Inventory, slot: int, c: Vector2i) -> Result:
	var why: String = holy_water_refusal(data, feet, c)
	if not why.is_empty():
		return Result.refused(why)
	if not Potions.take_one(inv, slot, HOLY_WATER, ItemDB.Grade.NONE):
		return Result.refused(WHY_GONE)
	var r: Result = Result.new()
	r.area = holy_water_area(c)
	r.cells = corrupted_in(data, r.area)
	r.edits = edits_for(data, r.cells)
	return r


## The tile a channel started from feet `feet` purifies around (the feet tile, Aim.feet_cell).
static func channel_centre(feet: Vector2) -> Vector2i:
	return Aim.feet_cell(feet)


## Why a player of `class_id` with feet at `feet` may not start the channel ("" = it may): ● the paladin, and a corrupted
## tile within Config.PURIFY_START_REACH_TILES of the feet tile (on it or next to it). Being up and free (no action, dash
## or stagger) is the simulation's (PlayerSim.step). R75: a corruption pool on those tiles counts like a corrupted one.
static func channel_refusal(data: WorldData, class_id: String, feet: Vector2) -> String:
	if class_id != PALADIN:
		return WHY_PALADIN
	var f: Vector2i = channel_centre(feet)
	var r: int = Config.PURIFY_START_REACH_TILES
	var near: Array[Vector2i] = []
	for y: int in range(f.y - r, f.y + r + 1):
		for x: int in range(f.x - r, f.x + r + 1):
			if is_corrupted(data, Vector2i(x, y)):
				return ""
			near.append(Vector2i(x, y))
	return "" if pools_on(data, near) else WHY_NOTHING


## A channel completed around tile `centre`: the corrupted tiles of its area and their edits (none left: refused,
## WHY_CLEARED: another player or holy water may have purified them meanwhile).
static func channel_done(data: WorldData, centre: Vector2i) -> Result:
	var area: Array[Vector2i] = channel_area(centre, channel_reach(data, centre))
	var cells: Array[Vector2i] = corrupted_in(data, area)
	if cells.is_empty() and not pools_on(data, area):
		return Result.refused(WHY_CLEARED)
	var r: Result = Result.new()
	r.area = area
	r.cells = cells
	r.edits = edits_for(data, cells)
	return r


## Corrupted tiles of `data` (tests, the smoke).
static func corrupted_count(data: WorldData) -> int:
	return data.layers[WorldData.Layer.CORRUPTION].size() - data.layers[WorldData.Layer.CORRUPTION].count(0)
