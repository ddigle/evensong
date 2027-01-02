class_name WorldData
extends RefCounted
## The tile world as plain data: one byte per cell for each of the six layers of
## gameplay-design §3.1 (● floor / wall / ore / vegetation / corruption / placeables), and (M7-rf) a seventh byte for the
## floor layer's built half, the laid floor pieces (FLOOR_PIECE, below).
##
## Floor = vertex grid of the dual grid: the floor value of world cell (x, y) is the terrain at
## the vertex in the centre of that cell. The ground view draws display cells shifted by half a
## tile, so display cell (dx, dy) has the four vertices (dx, dy), (dx+1, dy), (dx, dy+1),
## (dx+1, dy+1) as its NW / NE / SW / SE corners (world/ground_view.gd). Vertices outside the map
## read OUTSIDE_TERRAIN.
##
## M1 uses FLOOR (grass / soil / ash), CORRUPTION (zone id 1.. per ash cell, 0 = clean) and
## PLACEABLE (PLACEABLE_ALTAR on the altar footprint). M2b puts the gatherables in VEGETATION (the
## thing growing or lying on a tile that F picks: 1 + its index in WorldItems.GATHERABLES, 0 =
## none; items/world_items.gd). WALL and ORE stay 0 until the features that use them exist.
##
## Drops (M2b): items lying on the ground are not tiles but a list (`drops`, by id): item, count,
## grade and a pixel position. They are part of the world like the layers: the content hash covers
## them, the late-join snapshot carries them and edits add, change and remove them (net/edit_log.gd).
##
## M3a: a game holds one WorldData per map (`map_id`: Config.MAP_SURFACE, MAP_DUNGEON). The dungeon
## uses WALL (kind + hits taken) and ORE (world/walls.gd); its FLOOR layer is unused (0). PLACEABLE
## gains the dungeon entrance (surface), a placed torch, the exit stairs, the heretic shrine and the
## decorative wall torches. The map id is not part of the content hash (each map has its own data).
##
## M5b: purified corruption is FLOOR grass + CORRUPTION 0 (items/purify.gd). The altar can move (items/altar_move.gd):
## picking it up and putting it down are PLACEABLE cell edits, and altar_rect follows them (refresh_altar_rect, called by
## EditLog.apply_to_data): empty while the altar is carried.
##
## M7-rf (the human's decision of 2026-10-26; ● gameplay-design §3.1 "바닥 / 벽 / ...", ● §3.3 R37 "건설 벽은 바닥 위 별도 층"):
## FLOOR_PIECE is the built half of §3.1's floor layer: a laid floor piece (FLOOR_PIECE_STONE; 0 = none) on a tile, under
## whatever stands there (a built wall, a door, a lantern, a station, the altar). It is a byte of its own so the FLOOR byte
## stays the ground's dual-grid terrain (grass / soil / ash: the corner keys, the ground view, the fields, purification,
## corruption and the snapshot's terrain check read it as before). M7b kept the floor piece in the WALL byte (Walls kind 6,
## retired), so a tile held a wall or a floor piece, never both. Edits on it are ordinary cell edits (net/edit_log.gd), the
## snapshot carries it like the other layers (net/world_snapshot.gd); the content hash covers it only when it holds a piece
## (content_hash: a world without floor pieces hashes as before, so the generators' golden hashes stay).

enum Layer { FLOOR, WALL, ORE, VEGETATION, CORRUPTION, PLACEABLE, FLOOR_PIECE }

const LAYER_COUNT: int = 7
const LAYER_NAMES: PackedStringArray = ["floor", "wall", "ore", "vegetation", "corruption", "placeable", "floor_piece"]
## M7-rf: the layers the content hash always covers (M1-M7's six: its header counts them); FLOOR_PIECE only when it holds a
## piece (content_hash).
const HASH_LAYERS: int = 6
## M7-rf: FLOOR_PIECE values (the slice's material is stone only, ● §3.3 R37).
const FLOOR_PIECE_NONE: int = 0
const FLOOR_PIECE_STONE: int = 1
const FLOOR_PIECE_NAMES: PackedStringArray = ["none", "stone"]
const OUTSIDE_TERRAIN: int = Terrain.GRASS
const PLACEABLE_NONE: int = 0
const PLACEABLE_ALTAR: int = 1
## M3a: the surface's way down (footprint Config.ENTRANCE_FOOTPRINT), a torch a player placed, the
## dungeon's way up (Config.EXIT_FOOTPRINT, on wall face tiles), the heretic shrine (Config.
## SHRINE_FOOTPRINT, fire off), a decorative wall torch (on a wall tile with a face).
const PLACEABLE_ENTRANCE: int = 2
const PLACEABLE_TORCH: int = 3
const PLACEABLE_EXIT: int = 4
const PLACEABLE_SHRINE: int = 5
const PLACEABLE_WALL_TORCH: int = 6
## M4a: a death bag lies on this tile (its contents are the drops on the tile; F takes them all; it does
## not block), and the heretic shrine once broken by combat (Config.SHRINE_HP; it still blocks).
const PLACEABLE_BAG: int = 7
const PLACEABLE_SHRINE_BROKEN: int = 8
## M6a: the alchemy table (Config.ALCHEMY_FOOTPRINT, a crafting station, items/crafting.gd; it blocks).
const PLACEABLE_ALCHEMY: int = 9
## M7a: the workbench chain's stations (Config.WORKBENCH_FOOTPRINT, ANVIL_FOOTPRINT, RELIC_BENCH_FOOTPRINT; items/crafting.gd)
## and the storage chest (Config.CHEST_FOOTPRINT, items/storage.gd: its contents are `chests`). All block.
const PLACEABLE_WORKBENCH: int = 10
const PLACEABLE_ANVIL: int = 11
const PLACEABLE_RELIC: int = 12
const PLACEABLE_CHEST: int = 13
## M7b: a tree (the trunk's one tile; SurfaceGen step 6, world/forest.gd), the stump a felled tree leaves (it grows back,
## Config.TREE_REGROW_TICKS) and a built lantern post (the light piece of building, items/building.gd). All three block.
const PLACEABLE_TREE: int = 14
const PLACEABLE_STUMP: int = 15
const PLACEABLE_LANTERN: int = 16
## M8a: the merchant beside the altar (one tile on the surface, items/merchant.gd: where he stands follows the altar; he blocks
## while PROVISIONAL Config.MERCHANT_BLOCKS). Not a generator's: the offline game puts him down.
const PLACEABLE_MERCHANT: int = 17
## 2-2c (● R68): the start village's cells (world/village.gd stamps them; world/village_view.gd draws the village). A building,
## the well, a stone wall or a prop blocks (VILLAGE); the stream blocks walking but not a shot or sight (VILLAGE_WATER, Combat.
## blocks_line); a path, the cobble, the bridge and the grass their tiles reach are walkable, but nothing may be tilled, built or put
## there except what Village.open_for allows (VILLAGE_FLOOR). Generators only.
const PLACEABLE_VILLAGE: int = 18
const PLACEABLE_VILLAGE_FLOOR: int = 19
const PLACEABLE_VILLAGE_WATER: int = 20
## 2-3 (● gameplay-design §3.7 R70): the small heretic shrine in the middle of an ash zone (one tile, Config.ASH_SHRINE_HP; SurfaceGen.
## ash_shrine_edits puts them down) and the same broken by attacks (its zone's spread stops; it still blocks). Both block.
const PLACEABLE_ASH_SHRINE: int = 21
const PLACEABLE_ASH_SHRINE_BROKEN: int = 22
## 2-3 (● gameplay-design §7 R75): the second dungeon's entrance on the surface's far side (Config.ENTRANCE_FOOTPRINT, it blocks; SurfaceGen.
## entrance2_edits puts it down; a session has no way through it until 2-4b). Sealed or open is the world's altar tier (entrance2_open), not a tile value.
const PLACEABLE_ENTRANCE2: int = 23
## R89: the magic circle (Config.MAGIC_CIRCLE_FOOTPRINT, a crafting station: items/element.gd). It blocks.
const PLACEABLE_CIRCLE: int = 24
## R89 (items/dust.gd): the stream frozen and a tree burnt down, for a while; both are walked on, neither is ever saved.
const PLACEABLE_ICE: int = 25
const PLACEABLE_BURNT: int = 26
## The second dungeon's sealed tomb (combat/tomb.gd): shut, opened and fought over, empty. All three block.
const PLACEABLE_TOMB_SEALED: int = 27
const PLACEABLE_TOMB_OPEN: int = 28
const PLACEABLE_TOMB_EMPTY: int = 29
## A lantern of the pilgrims' road that somebody put out (R124): it blocks and lights nothing, F lights it (Building.toggle_door) and so does the dawn
## (PilgrimRoad.relit).
const PLACEABLE_LANTERN_OUT: int = 30
## The load of a pilgrim who went before (combat/day_find.gd): what is in it lies on its tile as a bag's does, it is walked on, and F takes it all.
const PLACEABLE_LOAD: int = 31
## The third dungeon: its way in on the surface (as the second's; SurfaceGen.entrance3_spot, open_to) and the lava down there, which blocks
## walking but not a shot or sight, as the stream does.
const PLACEABLE_ENTRANCE3: int = 32
const PLACEABLE_LAVA: int = 33
## Lava the ice dust froze over (items/dust.gd): walked on, and lava again after a while.
const PLACEABLE_LAVA_COLD: int = 34
## What holds the drops on its tile (WorldItems.open_bag): they are not seen, and go to nobody but who takes them.
const BAGS: Array[int] = [PLACEABLE_BAG, PLACEABLE_LOAD]
const PLACEABLE_NAMES: PackedStringArray = ["none", "altar", "entrance", "torch", "exit", "shrine", "wall_torch", "bag",
	"shrine_broken", "alchemy", "workbench", "anvil", "relic_bench", "chest", "tree", "stump", "lantern", "merchant", "village",
	"village_floor", "village_water", "ash_shrine", "ash_shrine_broken", "entrance2",
	"magic_circle", "ice", "burnt", "tomb_sealed", "tomb_open", "tomb_empty", "lantern_out", "load", "entrance3", "lava", "lava_cold"]

var size: Vector2i = Vector2i.ZERO
var world_seed: int = 0
## Which map this is (M3a). Not in the content hash or the snapshot.
var map_id: int = Config.MAP_SURFACE
## Altar footprint in cells (PLACEABLE_ALTAR cells). Empty rect = no altar.
var altar_rect: Rect2i = Rect2i()
var layers: Array[PackedByteArray] = []
## Items on the ground by id (M2b).
var drops: Dictionary[int, Drop] = {}
## Next id new_drop_id() hands out (not part of the world's content: only the host makes drops).
var drop_serial: int = 1
## M7a: what each storage chest holds, by its footprint's top-left tile (items/storage.gd). A chest without an entry is
## empty. The world's, not a player's (○ gameplay-design §5 "공유 창고"): the content hash covers the chests that hold
## something (none on a generated map, so the golden hashes stay). M7c: the late-join snapshot carries them and a chest
## slot edit changes one slot (net/edit_log.gd), so a session's clients hold the host's chests.
var chests: Dictionary[Vector2i, Chest] = {}
## M8b: the merchant's shop (items/shop.gd: his stock and its game clock), one per world, on the surface of a world that has
## a merchant (offline Main and a session host put it there; null on a generated map). The world's, like the chests: the
## content hash covers its stock (not its clock) when there is one (a generated world hashes as before), the snapshot carries
## the stock (net/world_snapshot.gd) and a shop stock edit sets one offer's (net/edit_log.gd), so a session's clients hold the
## host's stock.
var shop: Shop = null
## M11b: the world's collection (items/collection.gd): one per world, the same object on the surface's and the dungeon's data (offline Main
## puts it there, M11c: a session host and, its copy, a client; a generated map has none). M11c: the surface's snapshot and content hash cover it.
var collection: Collection = null
## M11b: the surface's rare zone (world/rare_zone.gd; the herd places it when the world starts, null on any other map or a map with no
## site). No tile changes, and generated data has none yet (the herd comes later), so the generated worlds hash as before. M11c: the surface's
## snapshot and content hash cover it: a client never places it itself.
var rare_zone: RareZone = null
## M12a: the world's progress (items/world_progress.gd: the altar's tier, the boss defeated): one per world, the same object on the surface's
## and the dungeon's data like the collection (offline Main puts it there; null on a generated map and in a session until M12c). Not in the
## content hash or a snapshot in M12a. SafeZone.for_world reads the tier's radius from it.
## M12c: a session host puts it on every map's data (SessionHost._setup_progress), a client keeps one copy for the session
## (SessionClient._keep_progress); every snapshot carries it (net/world_snapshot.gd) and the surface's content hash covers the tier once it is
## above 0 (PROGRESS_HASH_TAG: a world at tier 0, a generated one too, hashes as before).
var progress: WorldProgress = null
## M12a: tiles blocked by objects that are not tiles (the boss room's standing pillars, combat/boss_fight.gd): Movement.is_blocked (walking,
## dashing, heretics and the boss) and Combat.blocks_line (shots, sight) see them like a station's footprint. Not in a layer, the content
## hash or a snapshot (the fight derives them from the world seed); empty on every map without a boss fight (every session in M12a).
## M12c: a client's mirror fight (BossFight.mirror) sets them from the host's pillar states, so its prediction walks round them too.
var blockers: Dictionary[Vector2i, bool] = {}
## M12c: the boss fight on this map (combat/boss_fight.gd sets itself here: the host's, offline Main's, a client's mirror; null on a map
## without one). The dungeon's snapshot carries its site (the room, the home, the pillars and their states: BossFight.site), never the
## content hash (the generated dungeon's golden hash stays with the fight on it, M12a). Held weakly (the fight holds this data: its arena
## owns it).
var boss_fight: BossFight:
	get:
		if _boss_fight == null:
			return null
		var f: BossFight = _boss_fight.get_ref()
		return f
	set(value):
		_boss_fight = weakref(value) if value != null else null
var _boss_fight: WeakRef = null
## M12c: the boss site a snapshot brought (BossFight.Site, decoded: a client builds its mirror fight from it, NetCombat.reset); null otherwise.
var boss_site: BossFight.Site = null
## 2-3: the ash zones' middle tiles as SurfaceGen picked them (x, y = the tile, z = the zone id; where the small shrines go, SurfaceGen.
## ash_shrine_spots). Only on data SurfaceGen just made: not in a layer, the content hash, a snapshot or a file.
var ash_centres: Array[Vector3i] = []
## The tiles of that first ash, wherever ash_centres is known: where it is gone, the land was healed (FieldPlants; view only).
var ash_first: Dictionary[Vector2i, bool] = {}
## 2-3 (offline; Arena keeps it): the corruption pools on this map now (x, y = the middle in px at feet level, z = the radius), so the purify
## rules see one under or beside the feet (Purify.pool_near). Gone after a few seconds: not in a layer, the content hash, a snapshot or a file.
var pools: Array[Vector3] = []
## The ground that burns on this map now, the same way (the ice dust puts it out: Dust.douses).
var fires: Array[Vector3] = []
## Perf [7] (2026-12-11): what blocks each cell, one byte per cell (BLOCK_* bits), so Movement.is_blocked and Combat.blocks_line read
## one byte instead of five or six calls. It is the rules' own answer (blocked_bits_at: placeable_blocks and Walls.blocks), worked out
## for every cell the first time it is read (blocked_grid) and kept by set_value: a WALL write redoes its cell and the one below (the
## face rule), a PLACEABLE write its cell. The boss's pillars (blockers) are not in it: the readers ask them live. Not in a layer, the
## content hash, a snapshot or a file; a snapshot decodes into a new WorldData, which works it out when first read. Code that writes a
## layer array without set_value calls layers_changed() after.
var _blocked: PackedByteArray = PackedByteArray()
var _blocked_ok: bool = false

## BLOCK_WALK: Movement.is_blocked without the blockers (a blocking placeable, a wall or its face). BLOCK_LINE: Combat.blocks_line
## without them (BLOCK_WALK, but not the village's stream or lava). BLOCK_WATER: those two (a line passes them whatever stands there).
const BLOCK_WALK: int = 1
const BLOCK_LINE: int = 2
const BLOCK_WATER: int = 4
## R93: with BLOCK_WALK on a cell of the oak village a wall or a prop does not fill: walking asks its 4x4 px sub-cells (`fine`, by cell index:
## Village.Layout.fine's bits). A line or a shot does too (Combat.stops). Whoever asks for the cell itself (building, reach, ways) reads it as blocked, as ever.
const BLOCK_FINE: int = 8
const FINE: int = 4
var fine: Dictionary[int, int] = {}


## 2-3 (● R75): whether the second entrance's seal is broken: the altar's tier is at least Config.ENTRANCE2_TIER.
func entrance2_open() -> bool:
	return WorldProgress.tier_of(self) >= Config.ENTRANCE2_TIER


## Whether the way down to dungeon `map` is open, where this surface has one.
func open_to(map: int) -> bool:
	return WorldProgress.tier_of(self) >= Config.tier_to(map)


## What stops a walk, but no shot and no look: the village's stream, the lava.
static func lies_low(p: int) -> bool:
	return p == PLACEABLE_VILLAGE_WATER or p == PLACEABLE_LAVA


## Part of a pool of lava, frozen over or not.
static func is_lava(p: int) -> bool:
	return p == PLACEABLE_LAVA or p == PLACEABLE_LAVA_COLD


## M7a: one storage chest's slots (Config.CHEST_SLOTS; null = empty). Stacks keep their durability (format-29: and what a piece's cell
## holds besides, an inscription and tempered uses).
class Chest:
	extends RefCounted
	var slots: Array[ItemStack] = []

	func _init(n: int = Config.CHEST_SLOTS) -> void:
		slots.resize(maxi(n, 1))

	func is_empty() -> bool:
		for st: ItemStack in slots:
			if st != null:
				return false
		return true

	func describe() -> String:
		var parts: PackedStringArray = []
		for i: int in slots.size():
			if slots[i] != null:
				parts.append("%d:%s" % [i, str(slots[i])])
		return ", ".join(parts)


## An item lying on the ground (M2b, debug drop). Whoever picks it up first gets it
## (PROVISIONAL, ○ gameplay-design §5 "드롭은 주운 사람 것").
class Drop:
	extends RefCounted
	var id: int = 0
	var item: StringName = &""
	var count: int = 0
	var grade: int = 0
	## World px (whole pixels): the centre of the tile it was dropped on.
	var pos: Vector2i = Vector2i.ZERO

	func _init(p_id: int = 0, p_item: StringName = &"", p_count: int = 0, p_grade: int = 0,
			p_pos: Vector2i = Vector2i.ZERO) -> void:
		id = p_id
		item = p_item
		count = p_count
		grade = p_grade
		pos = p_pos

	## The tile it lies on.
	func cell() -> Vector2i:
		return Vector2i(floori(pos.x / float(Config.TILE)), floori(pos.y / float(Config.TILE)))

	func copy() -> Drop:
		return Drop.new(id, item, count, grade, pos)

	func same_as(o: Drop) -> bool:
		return o != null and id == o.id and item == o.item and count == o.count and grade == o.grade and pos == o.pos

	func describe() -> String:
		return "drop %d %s x%d g%d at %d,%d" % [id, item, count, grade, pos.x, pos.y]


## Bytes per drop in drops_bytes(): u32 id, u8 item index, u8 count, u8 grade, u16 x, u16 y.
const DROP_BYTES: int = 11


func _init(p_size: Vector2i = Vector2i.ZERO) -> void:
	size = p_size
	layers.clear()
	for i: int in LAYER_COUNT:
		var grid: PackedByteArray = PackedByteArray()
		grid.resize(size.x * size.y)
		grid.fill(0)
		layers.append(grid)
	layers[Layer.FLOOR].fill(OUTSIDE_TERRAIN)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


func index_of(c: Vector2i) -> int:
	return c.y * size.x + c.x


## Layer value at a cell (0 outside the map; floor reads OUTSIDE_TERRAIN outside).
func get_value(layer: int, c: Vector2i) -> int:
	if not in_bounds(c):
		return OUTSIDE_TERRAIN if layer == Layer.FLOOR else 0
	return layers[layer][index_of(c)]


## Raw write without rules. Returns true if the value changed.
func set_value(layer: int, c: Vector2i, value: int) -> bool:
	if not in_bounds(c):
		return false
	var i: int = index_of(c)
	if layers[layer][i] == value:
		return false
	layers[layer][i] = value
	if _blocked_ok and (layer == Layer.WALL or layer == Layer.PLACEABLE):
		_blocked[i] = blocked_bits_at(c)
		if layer == Layer.WALL and c.y + 1 < size.y:
			_blocked[i + size.x] = blocked_bits_at(Vector2i(c.x, c.y + 1))  # its face, or no longer one
	return true


## Perf [7]: the blocked byte of every cell, row by row (BLOCK_* bits; worked out now if a write left it stale). Read it, never write it.
func blocked_grid() -> PackedByteArray:
	if not _blocked_ok:
		_build_blocked()
	return _blocked


## Perf [7]: a layer array was written without set_value (a whole layer swapped, a fill): the blocked bytes are worked out again when next read.
## Writing through a local `var g: PackedByteArray = layers[...]` is such a write too: in Godot 4.7.2 it shares the layer.
func layers_changed() -> void:
	_blocked_ok = false


## Perf [7]: true when the kept blocked bytes are what the layers give now (smoke and test_blocked ask after edits, a catch-all for a
## path the side-by-side does not know). False: a layer was written around set_value without layers_changed(), or blocked_grid() was
## written into. Works the bytes out again either way.
func blocked_grid_fresh() -> bool:
	if not _blocked_ok:
		return true
	var kept: PackedByteArray = _blocked.duplicate()
	_build_blocked()
	return _blocked == kept


## Perf [7]: the BLOCK_* bits of cell `c` (inside the map) by the rules themselves.
func blocked_bits_at(c: Vector2i) -> int:
	var p: int = get_value(Layer.PLACEABLE, c)
	var bits: int = BLOCK_WATER if lies_low(p) else 0
	if placeable_blocks(p) or Walls.blocks(self, c):
		bits |= BLOCK_WALK if lies_low(p) else BLOCK_WALK | BLOCK_LINE
	if (p == PLACEABLE_VILLAGE or p == PLACEABLE_VILLAGE_WATER) and fine.has(index_of(c)):
		bits |= BLOCK_FINE
	return bits


## Perf [7]: the BLOCK_* bits a PLACEABLE value gives by itself, by value (0..255; placeable_blocks, the stream).
static var _place_bits: PackedByteArray = PackedByteArray()


## blocked_bits_at for every cell, straight from the two layers' bytes (the same rules: a placeable by _place_bits, else Walls.blocks:
## a wall that is not an open door, or a face, the tile below one; a whole map at once costs a few ms, not a call per rule per cell).
func _build_blocked() -> void:
	if _place_bits.is_empty():
		_place_bits.resize(256)
		for p: int in 256:
			var bits: int = BLOCK_WATER if lies_low(p) else 0
			if placeable_blocks(p):
				bits |= BLOCK_WALK if lies_low(p) else BLOCK_WALK | BLOCK_LINE
			_place_bits[p] = bits
	var n: int = size.x * size.y
	var walls: PackedByteArray = layers[Layer.WALL]
	var places: PackedByteArray = layers[Layer.PLACEABLE]
	var table: PackedByteArray = _place_bits
	_blocked.resize(n)
	for i: int in n:
		var bits: int = table[places[i]]
		if (bits & BLOCK_WALK) == 0:
			var k: int = walls[i] & Walls.KIND_MASK
			var walled: bool
			if k >= Walls.KIND_ROCK and k <= Walls.KIND_DOOR_OPEN:
				walled = k != Walls.KIND_DOOR_OPEN
			elif i >= size.x:
				var above: int = walls[i - size.x] & Walls.KIND_MASK
				walled = above >= Walls.KIND_ROCK and above < Walls.KIND_DOOR_OPEN
			else:
				walled = false
			if walled:
				bits |= BLOCK_WALK | BLOCK_LINE  # not the stream: the stream blocks by itself (its bits have BLOCK_WALK)
		_blocked[i] = bits
	fine = Village.fine_cells(self)
	for i: int in fine:
		if places[i] == PLACEABLE_VILLAGE or places[i] == PLACEABLE_VILLAGE_WATER:  # the pond's bank too
			_blocked[i] |= BLOCK_FINE
	_blocked_ok = true


## Floor terrain at vertex v (= world cell v).
func terrain_at(v: Vector2i) -> int:
	if v.x < 0 or v.y < 0 or v.x >= size.x or v.y >= size.y:
		return OUTSIDE_TERRAIN
	return layers[Layer.FLOOR][v.y * size.x + v.x]


## Corner key of display cell d (corners = vertices d, d+(1,0), d+(0,1), d+(1,1)).
func key_at_display(d: Vector2i) -> int:
	if d.x >= 0 and d.y >= 0 and d.x + 1 < size.x and d.y + 1 < size.y:
		var floor_grid: PackedByteArray = layers[Layer.FLOOR]
		var i: int = d.y * size.x + d.x
		return floor_grid[i] + 3 * floor_grid[i + 1] + 9 * floor_grid[i + size.x] + 27 * floor_grid[i + size.x + 1]
	return Terrain.key_of(terrain_at(d), terrain_at(d + Vector2i(1, 0)), terrain_at(d + Vector2i(0, 1)),
		terrain_at(d + Vector2i(1, 1)))


## Whether vertex v may become `terrain` (inside the map, and no soil next to ash: the 8
## neighbouring vertices share a display cell with v).
func can_set_terrain(v: Vector2i, terrain: int) -> bool:
	if not in_bounds(v) or terrain < 0 or terrain >= Terrain.COUNT:
		return false
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			if (ox != 0 or oy != 0) and not Terrain.can_touch(terrain, terrain_at(v + Vector2i(ox, oy))):
				return false
	return true


## Sets the floor terrain at vertex v if allowed. Returns true if the value changed.
func set_terrain(v: Vector2i, terrain: int) -> bool:
	if not can_set_terrain(v, terrain):
		return false
	return set_value(Layer.FLOOR, v, terrain)


func count_value(layer: int, value: int) -> int:
	return layers[layer].count(value)


## M7-rf: whether a floor piece is laid on tile `c` (FLOOR_PIECE; none outside the map).
func has_floor_piece(c: Vector2i) -> bool:
	return get_value(Layer.FLOOR_PIECE, c) != FLOOR_PIECE_NONE


## M7-rf: how many tiles hold a floor piece.
func floor_piece_count() -> int:
	return layers[Layer.FLOOR_PIECE].size() - layers[Layer.FLOOR_PIECE].count(FLOOR_PIECE_NONE)


## Display cells whose corners mix soil and ash (no art). 0 on a valid surface.
func soil_ash_contacts() -> int:
	var n: int = 0
	for dy: int in range(-1, size.y):
		for dx: int in range(-1, size.x):
			if not Terrain.key_has_art(key_at_display(Vector2i(dx, dy))):
				n += 1
	return n


## Whether placeable value `p` blocks walking (M3a: everything but a torch; a wall torch sits on a
## wall, which blocks anyway). PROVISIONAL for the torch (Config "torch ... does not block"). M4a: a
## death bag does not block; the broken shrine does (PROVISIONAL, README "임시값" M4a). M6a: the alchemy table
## blocks, like the other fixtures; M7a: so do the three stations and the storage chest. M7b: the tree's trunk and the
## lantern post block; the stump while Config.TREE_STUMP_BLOCKS (PROVISIONAL). M8a: the merchant while Config.MERCHANT_BLOCKS
## (PROVISIONAL). 2-2c: the village floor does not block; its buildings and water do.
static func placeable_blocks(p: int) -> bool:
	if p == PLACEABLE_VILLAGE_FLOOR or p == PLACEABLE_ICE or p == PLACEABLE_BURNT or p == PLACEABLE_LAVA_COLD:
		return false
	if p == PLACEABLE_STUMP:
		return Config.TREE_STUMP_BLOCKS
	if p == PLACEABLE_MERCHANT:
		return Config.MERCHANT_BLOCKS
	return p != PLACEABLE_NONE and p != PLACEABLE_TORCH and p != PLACEABLE_WALL_TORCH and p not in BAGS


## The footprint (cells) of the placeable covering tile `c`: the rectangle of equal values that
## contains it (an empty rect when `c` has none). Placeables of one kind never touch each other, but for torches (one tile each).
func footprint_at(c: Vector2i) -> Rect2i:
	var p: int = get_value(Layer.PLACEABLE, c)
	if p == PLACEABLE_NONE:
		return Rect2i()
	var lo: Vector2i = c
	while get_value(Layer.PLACEABLE, lo + Vector2i(-1, 0)) == p:
		lo.x -= 1
	while get_value(Layer.PLACEABLE, lo + Vector2i(0, -1)) == p:
		lo.y -= 1
	var hi: Vector2i = lo
	while get_value(Layer.PLACEABLE, hi + Vector2i(1, 0)) == p:
		hi.x += 1
	while get_value(Layer.PLACEABLE, hi + Vector2i(0, 1)) == p:
		hi.y += 1
	return Rect2i(lo, hi - lo + Vector2i.ONE)


## Every footprint of placeable value `p`, by its top-left cell, row by row.
func footprints(p: int) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var grid: PackedByteArray = layers[Layer.PLACEABLE]
	var i: int = grid.find(p)  # from one of its cells to the next (the spots where players appear ask for three values each time)
	while i >= 0:
		var c: Vector2i = Vector2i(i % size.x, i / size.x)
		if get_value(Layer.PLACEABLE, c + Vector2i(-1, 0)) != p and get_value(Layer.PLACEABLE, c + Vector2i(0, -1)) != p:
			out.append(footprint_at(c))
		i = grid.find(p, i + 1)
	return out


## Fills footprint `rect` with placeable `p`.
func put_placeable(rect: Rect2i, p: int) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			set_value(Layer.PLACEABLE, Vector2i(x, y), p)


func altar_center_px() -> Vector2:
	return (Vector2(altar_rect.position) + Vector2(altar_rect.size) / 2.0) * Config.TILE


## M5b: the altar's footprint read back from the PLACEABLE layer (picking the altar up and putting it down are cell
## edits, items/altar_move.gd): the rectangle of PLACEABLE_ALTAR cells when they form one whole Config.ALTAR_FOOTPRINT,
## else empty (no altar: carried, or half way through the edits that move it). Returns whether altar_rect changed.
func refresh_altar_rect() -> bool:
	var was: Rect2i = altar_rect
	var grid: PackedByteArray = layers[Layer.PLACEABLE]
	var first: int = grid.find(PLACEABLE_ALTAR)
	altar_rect = Rect2i()
	if first >= 0:
		var r: Rect2i = footprint_at(Vector2i(first % size.x, first / size.x))
		if r.size == Config.ALTAR_FOOTPRINT and grid.count(PLACEABLE_ALTAR) == r.size.x * r.size.y:
			altar_rect = r
	return altar_rect != was


## md5 of the size, seed, altar, every layer and the drops (M7a: the chests that hold something; M8b: the shop's stock when
## the world has a shop). Equal hashes = equal worlds.
## M7-rf: the header counts HASH_LAYERS (M1-M7's six layers, hashed as before); the floor pieces (FLOOR_PIECE) come last, after
## a tag of their own (the layer's index and how many tiles hold one), and only when a tile holds one, like M7a's chests: a
## world without floor pieces (every generated one) hashes as before, so SurfaceGen.GOLDEN_HASH, DungeonGen.GOLDEN_HASH /
## SEEDS_GOLDEN and the smoke's hashes stay.
func content_hash() -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var header: PackedInt64Array = PackedInt64Array([size.x, size.y, world_seed, altar_rect.position.x,
		altar_rect.position.y, altar_rect.size.x, altar_rect.size.y, HASH_LAYERS])
	ctx.update(header.to_byte_array())
	for i: int in HASH_LAYERS:
		ctx.update(layers[i])
	ctx.update(drops_bytes())
	var held: PackedByteArray = chests_hash_bytes()
	if not held.is_empty():
		ctx.update(held)  # M7a: only when a chest holds something (a world without one hashes as before)
		# format-29: a chest's cells got two bytes more (EditLog.STACK_BYTES). The hash still takes the cells in the shape they had (so a world
		# saved before format 7 hashes to the value in its file), and the two new bytes of every cell, after a tag of their own, only when one
		# of them is not 0 (a piece with an inscription or tempered uses lies in a chest).
		var marks: PackedByteArray = chests_marks()
		if not marks.is_empty():
			ctx.update(PackedInt64Array([CHEST_MARKS_HASH_TAG, marks.size()]).to_byte_array())
			ctx.update(marks)
	var floors: int = floor_piece_count()
	if floors > 0:
		ctx.update(PackedInt64Array([Layer.FLOOR_PIECE, floors]).to_byte_array())
		ctx.update(layers[Layer.FLOOR_PIECE])
	if shop != null:
		# M8b: the shop's stock, after a tag of its own (SHOP_HASH_TAG and the offer count), only when the world has a shop.
		var stock: PackedByteArray = shop.stock_bytes()
		ctx.update(PackedInt64Array([SHOP_HASH_TAG, stock.size()]).to_byte_array())
		ctx.update(stock)
	if rare_zone != null:
		# M11c: the rare zone and the collection, each after a tag of its own, only when the world has them (a generated map has neither,
		# so the golden hashes stay). The collection is one object on every map's data: only the surface's hash covers it.
		ctx.update(PackedInt64Array([ZONE_HASH_TAG, rare_zone.center.x, rare_zone.center.y, rare_zone.radius]).to_byte_array())
	if collection != null and map_id == Config.MAP_SURFACE:
		# format-29: the registered rows are 16 bytes now. The hash still takes the first 64 rows as the one integer they were (so a world saved
		# before format 7 hashes to the value in its file), and the rows from the 65th on, after a tag of their own, only when one of them is
		# registered. A row's count and a class's chosen skill are not in it (a count moves often: host and guests would hash apart meanwhile).
		var registered: PackedByteArray = collection.bits()
		ctx.update(PackedInt64Array([COLLECTION_HASH_TAG, Collection.low_bits(registered), collection.kills]).to_byte_array())
		var later: PackedByteArray = collection_rows_hash_bytes(registered)
		if not later.is_empty():
			ctx.update(later)
	if progress != null and progress.altar_tier > 0 and map_id == Config.MAP_SURFACE:
		# M12c: the altar's tier, after a tag of its own, only once it went up (the surface's: its light; a world at tier 0 hashes as before).
		ctx.update(PackedInt64Array([PROGRESS_HASH_TAG, progress.altar_tier]).to_byte_array())
	return ctx.finish().hex_encode()


## M8b: the shop stock's tag in content_hash (no layer index: the layers are 0..LAYER_COUNT - 1). M11c: the rare zone's, the collection's.
## M12c: the altar tier's. format-29: the chest cells' inscriptions and tempered uses (right after the chests, chests_marks).
const SHOP_HASH_TAG: int = 100
const ZONE_HASH_TAG: int = 101
const COLLECTION_HASH_TAG: int = 102
const PROGRESS_HASH_TAG: int = 103
const CHEST_MARKS_HASH_TAG: int = 104
## format-29: the collection's rows from the 65th on (right after the collection's own, collection_rows_hash_bytes). The next free tag is 106.
const COLLECTION_ROWS_HASH_TAG: int = 105


## format-29: what content_hash adds for the registered rows `registered` (Collection.bits()) beyond the first 64: nothing while none of them
## is registered (every world of a table of up to 64 rows), else their tag and the rows 64 to 127 as one integer.
static func collection_rows_hash_bytes(registered: PackedByteArray) -> PackedByteArray:
	var later: int = Collection.high_bits(registered)
	if later == 0:
		return PackedByteArray()
	return PackedInt64Array([COLLECTION_ROWS_HASH_TAG, later]).to_byte_array()


# --- storage chests (M7a) ----------------------------------------------------------------------

## The chest whose footprint holds tile `c` (made empty the first time), or null when `c` is no chest tile.
func chest_at(c: Vector2i) -> Chest:
	if get_value(Layer.PLACEABLE, c) != PLACEABLE_CHEST:
		return null
	var key: Vector2i = footprint_at(c).position
	if not chests.has(key):
		chests[key] = Chest.new()
	return chests[key]


## M7c: the keys (footprint top-left tiles) of the chests that hold something, row by row.
func held_chests() -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	for k: Vector2i in chests:
		if not chests[k].is_empty():
			keys.append(k)
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return keys


## Every chest that holds something, by its key row by row: u16 x, u16 y, then per slot EditLog.write_stack's form (EditLog.STACK_BYTES:
## u8 item index + 1 (0 = empty), u8 count, u8 grade, u16 durability, format-29: u8 inscription, u8 tempered uses). Empty when no chest holds
## anything. M7c: the snapshot carries these after a u16 count (net/world_snapshot.gd).
func chests_bytes() -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	for k: Vector2i in held_chests():
		var at: int = out.size()
		var slots: Array[ItemStack] = chests[k].slots
		out.resize(at + 4 + EditLog.STACK_BYTES * slots.size())
		out.encode_u16(at, k.x)
		out.encode_u16(at + 2, k.y)
		for i: int in slots.size():
			EditLog.write_stack(out, at + 4 + EditLog.STACK_BYTES * i, slots[i])
	return out


## format-29: the chests as content_hash takes them: chests_bytes() as it was before a slot grew (EditLog.STACK_BYTES_V6 a slot: no
## inscription, no tempered uses), so the hash of a world whose chests hold no such piece is what it was in every earlier build and file.
func chests_hash_bytes() -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	var cell: PackedByteArray = PackedByteArray()
	cell.resize(EditLog.STACK_BYTES)
	for k: Vector2i in held_chests():
		var at: int = out.size()
		out.resize(at + 4)
		out.encode_u16(at, k.x)
		out.encode_u16(at + 2, k.y)
		for st: ItemStack in chests[k].slots:
			EditLog.write_stack(cell, 0, st)
			out.append_array(cell.slice(0, EditLog.STACK_BYTES_V6))
	return out


## format-29: the two bytes chests_hash_bytes() leaves out of every slot (inscription, tempered uses: EditLog.write_stack's), chest by chest
## and slot by slot in chests_bytes()'s order; empty when all of them are 0 (content_hash then adds nothing).
func chests_marks() -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	var any: bool = false
	for k: Vector2i in held_chests():
		for st: ItemStack in chests[k].slots:
			var inscription: int = st.inscription() if st != null else 0
			var tempered: int = st.tempered_byte() if st != null else 0
			out.append(inscription)
			out.append(tempered)
			any = any or inscription != 0 or tempered != 0
	return out if any else PackedByteArray()


# --- drops (M2b) -----------------------------------------------------------------------------

## Drop ids in ascending order.
func drop_ids() -> Array[int]:
	var ids: Array[int] = []
	ids.assign(drops.keys())
	ids.sort()
	return ids


## A new drop id (larger than any drop's).
func new_drop_id() -> int:
	for id: int in drops:
		drop_serial = maxi(drop_serial, id + 1)
	drop_serial += 1
	return drop_serial - 1


## Drops lying on tile `c`, lowest id first.
func drops_at(c: Vector2i) -> Array[Drop]:
	var out: Array[Drop] = []
	for id: int in drop_ids():
		if drops[id].cell() == c:
			out.append(drops[id])
	return out


## Every drop as bytes, by id: u16 count, then DROP_BYTES per drop (the snapshot and the content
## hash use it).
func drops_bytes() -> PackedByteArray:
	var ids: Array[int] = drop_ids()
	var out: PackedByteArray = PackedByteArray()
	out.resize(2 + DROP_BYTES * ids.size())
	out.encode_u16(0, ids.size())
	for i: int in ids.size():
		write_drop(out, 2 + DROP_BYTES * i, drops[ids[i]])
	return out


static func write_drop(out: PackedByteArray, at: int, d: Drop) -> void:
	out.encode_u32(at, d.id)
	out.encode_u8(at + 4, maxi(ItemDB.index_of(d.item), 0))
	out.encode_u8(at + 5, d.count)
	out.encode_u8(at + 6, d.grade)
	out.encode_u16(at + 7, d.pos.x)
	out.encode_u16(at + 9, d.pos.y)


## The drop at `at`, or null when it is not a valid one in a world of `world_size` cells (unknown
## item, count outside 1..stack size, a grade the item cannot have, outside the map).
static func read_drop(bytes: PackedByteArray, at: int, world_size: Vector2i) -> Drop:
	if at < 0 or bytes.size() < at + DROP_BYTES:
		return null
	var d: Drop = Drop.new(bytes.decode_u32(at), ItemDB.id_at(bytes.decode_u8(at + 4)), bytes.decode_u8(at + 5),
		bytes.decode_u8(at + 6), Vector2i(bytes.decode_u16(at + 7), bytes.decode_u16(at + 9)))
	if not valid_drop(d, world_size):
		return null
	return d


static func valid_drop(d: Drop, world_size: Vector2i) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(d.item)
	if def == null or d.count < 1 or d.count > def.stack_max or not ItemDB.valid_grade(d.item, d.grade):
		return false
	return d.pos.x >= 0 and d.pos.y >= 0 and d.pos.x < world_size.x * Config.TILE and d.pos.y < world_size.y * Config.TILE
