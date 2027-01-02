class_name Dust
extends RefCounted
## R89 (docs/loop.md B, ● game-concept §9.5 in the form anyone uses): the three dusts ground from the element crystals at the magic circle
## (Config.DUST_RECIPES), used with a click like holy water (Config.HOLY_WATER_ANIM, on Purify.impact_tick):
##   ice    얼리기: the stream's tiles within Config.DUST_RADIUS_TILES of the target freeze (WorldData.PLACEABLE_ICE, walked on) for
##          Config.ICE_TICKS, the lava's too (PLACEABLE_LAVA_COLD), and the ground that burns on any of them goes out (`douses`: the arena's,
##          Arena.douse_on, whoever lit it);
##   fire   태우기: the trees there burn down to walkable ground (PLACEABLE_BURNT; no logs: the axe's) for Config.BURNT_TICKS. Nothing else
##          burns: a village tree is the village's (PLACEABLE_VILLAGE), a building, a crop, a stump and the altar are other tiles;
##   earth  감응: the ore in the walls within Config.SENSE_RADIUS_TILES shows to its user for Config.SENSE_TICKS (view only: DustView.sense; the
##          machine that uses it knows the map). Underground only; used up also where there is none (else it would tell for nothing).
## The changed ground is ordinary PLACEABLE edits (the host's in a session), so everyone sees and walks it. It comes back by itself: one Dust
## per map keeps the time (offline Main, the host), like Forest. Nobody is caught by it: while a body stands on frozen or burnt ground, none of
## the patch it belongs to (the tiles of its kind that touch) goes back, nor while a player is where its going would shut him in (the bank behind
## the stream: Building.reaches). It is not saved: a world file holds the stream and the trees
## (thawed, WorldSave._map_bytes), and what stood there when it was saved starts beside them (beside).

const ICE: StringName = &"dust_ice"
const FIRE: StringName = &"dust_fire"
const EARTH: StringName = &"dust_earth"
const ALL: Array[StringName] = [FIRE, ICE, EARTH]
## Changed value -> what it was.
const UNDER: Dictionary[int, int] = {WorldData.PLACEABLE_ICE: WorldData.PLACEABLE_VILLAGE_WATER, WorldData.PLACEABLE_BURNT: WorldData.PLACEABLE_TREE,
	WorldData.PLACEABLE_LAVA_COLD: WorldData.PLACEABLE_LAVA}
## What each makes.
const MAKES: Dictionary[StringName, Array] = {ICE: [WorldData.PLACEABLE_ICE, WorldData.PLACEABLE_LAVA_COLD], FIRE: [WorldData.PLACEABLE_BURNT], EARTH: []}

const WHY_NO_WATER: String = "no water to freeze"  ## nor lava, nor a fire to put out
const WHY_NO_TREE: String = "no tree to burn"
const WHY_NO_ORE_HERE: String = "nothing to sense up here"
const WHY_GONE: String = "the dust is gone"


class Result:
	extends RefCounted
	var why: String = ""
	var cells: Array[Vector2i] = []
	var edits: Array[EditLog.WorldEdit] = []
	## Where the ground that burns goes out (Arena.douse_on).
	var douses: Array[Vector2i] = []

	func ok() -> bool:
		return why.is_empty()


static func is_dust(id: StringName) -> bool:
	return ALL.has(id)


## The tiles within the dust's reach of target `c` that `item` changes (or, frozen or burnt already, starts over), row by row.
static func cells(d: WorldData, item: StringName, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for at: Vector2i in reach(c):
		if d.in_bounds(at) and made_of(item, d.get_value(WorldData.Layer.PLACEABLE, at)) >= 0:
			out.append(at)
	return out


## The tiles it is thrown over, row by row.
static func reach(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: int = Config.DUST_RADIUS_TILES
	for y: int in range(c.y - r, c.y + r + 1):
		for x: int in range(c.x - r, c.x + r + 1):
			out.append(Vector2i(x, y))
	return out


## What `item` makes of a tile that holds `p` (-1: nothing; of what it has made already the same again).
static func made_of(item: StringName, p: int) -> int:
	for made: int in MAKES[item]:
		if p == made or p == UNDER[made]:
			return made
	return -1


## Whether `item` on tile `c` puts out any ground that burns.
static func douses(d: WorldData, item: StringName, c: Vector2i) -> bool:
	var on: Array[Vector2i] = reach(c)
	return item == ICE and d.fires.any(func(fire: Vector3) -> bool: return Purify.pool_on(fire, on))


static func _lasts(made: int) -> int:
	return Config.BURNT_TICKS if made == WorldData.PLACEABLE_BURNT else Config.ICE_TICKS


## Why `item` may not be used on tile `c` from feet `feet` ("" = it may).
static func refusal(d: WorldData, feet: Vector2, item: StringName, c: Vector2i) -> String:
	if item == EARTH:
		return "" if d.map_id != Config.MAP_SURFACE else WHY_NO_ORE_HERE
	if not d.in_bounds(c):
		return WorldItems.WHY_OUTSIDE
	if not WorldItems.in_reach(feet, c):
		return WorldItems.WHY_REACH
	if cells(d, item, c).is_empty() and not douses(d, item, c):
		return WHY_NO_WATER if item == ICE else WHY_NO_TREE
	return ""


## The ore tiles the earth dust shows from feet `feet`: a disc round the feet tile, row by row.
static func ores_near(d: WorldData, feet: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var f: Vector2i = Aim.feet_cell(feet)
	var r: int = Config.SENSE_RADIUS_TILES
	for y: int in range(maxi(f.y - r, 0), mini(f.y + r + 1, d.size.y)):
		for x: int in range(maxi(f.x - r, 0), mini(f.x + r + 1, d.size.x)):
			var at: Vector2i = Vector2i(x, y)
			if (at - f).length_squared() <= r * r and Walls.ore_at(d, at) != Walls.ORE_NONE and Walls.is_wall(d, at):
				out.append(at)
	return out


## Of `away`, those of `ores` that are out of the picture, the one a player of `class_id` at `feet` is told of: one he can dig himself before one he cannot, then
## a kind of which he sees none, the rarest of them first, then the nearest. NO_CELL: there is none.
static func to_tell(d: WorldData, feet: Vector2, class_id: String, ores: Array[Vector2i], away: Array[Vector2i]) -> Vector2i:
	var seen: Dictionary[int, bool] = {}
	for c: Vector2i in ores:
		if not away.has(c):
			seen[Walls.ore_at(d, c)] = true
	var best: Vector2i = Walls.NO_CELL
	var most: Array = []
	for c: Vector2i in away:
		var kind: int = Walls.ore_at(d, c)
		var rank: Array = [int(Walls.hardness(d, c) <= Mining.hardness_cap(class_id)), 0 if seen.has(kind) else kind, -middle_of(c).distance_squared_to(feet)]
		if most.is_empty() or rank > most:
			most = rank
			best = c
	return best


static func middle_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2.ONE / 2.0) * Config.TILE


## `d` as it is saved: itself, or with frozen and burnt ground a copy with the stream and the trees back.
static func thawed(d: WorldData) -> WorldData:
	var grid: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE]
	if not UNDER.keys().any(func(v: int) -> bool: return grid.has(v)):
		return d
	var copy: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	for i: int in grid.size():
		if UNDER.has(grid[i]):
			copy.set_value(WorldData.Layer.PLACEABLE, Vector2i(i % d.size.x, i / d.size.x), UNDER[grid[i]])
	copy.drop_serial = d.drop_serial  # not in the raw bytes
	return copy


## `feet`, or when the stream or a tree is on them (a world saved while they were ice or burnt) the nearest place to stand.
static func beside(d: WorldData, feet: Vector2) -> Vector2:
	if Movement.can_stand(d, feet):
		return feet
	var on: Vector2i = Aim.feet_cell(feet)
	var in_it: bool = false
	for c: Vector2i in Movement.blocked_cells(d, Movement.feet_box(feet)):
		in_it = in_it or UNDER.values().has(d.get_value(WorldData.Layer.PLACEABLE, c))
	if not in_it:
		return feet
	var best: Vector2 = feet
	for y: int in range(on.y - 4, on.y + 5):
		for x: int in range(on.x - 4, on.x + 5):
			var at: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if d.in_bounds(Vector2i(x, y)) and Movement.can_stand(d, at) \
					and (best == feet or at.distance_squared_to(feet) < best.distance_squared_to(feet)):
				best = at
	return best


# --- one map's changed ground ---

var data: WorldData
## Ticks left by tile.
var left: Dictionary[Vector2i, int] = {}


## Ground changed already (a world taken over from a session's host that left, or opened to one) starts its time over.
func _init(p_data: WorldData) -> void:
	data = p_data
	var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
	for v: int in UNDER:
		var i: int = grid.find(v)
		while i >= 0:
			left[Vector2i(i % data.size.x, i / data.size.x)] = _lasts(v)
			i = grid.find(v, i + 1)


## The effect frame: checked again, one taken out of `inv` (the action's slot, else the first of it), the edits; their time starts (over).
func use(feet: Vector2, inv: Inventory, slot: int, item: StringName, c: Vector2i) -> Result:
	var r: Result = Result.new()
	r.why = refusal(data, feet, item, c)
	if r.ok() and not Potions.take_one(inv, slot, item, ItemDB.Grade.NONE):
		r.why = WHY_GONE
	if not r.ok() or item == EARTH:
		return r
	r.cells = cells(data, item, c)
	if item == ICE:
		r.douses = reach(c)
	for at: Vector2i in r.cells:
		var made: int = made_of(item, data.get_value(WorldData.Layer.PLACEABLE, at))
		left[at] = _lasts(made)
		if data.get_value(WorldData.Layer.PLACEABLE, at) != made:
			r.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, made))
	return r


## One tick, with the feet of everyone on the map (`bodies`) and of its players (`players`), asked only when some ground's time is up: what goes
## back, row by row. loop 12-24: `guests` = the feet of the players on other machines (a session's host): they walk a round trip ahead, so a patch
## also waits while one is within Config.BLOCK_CLEARANCE_PX of it (a door's rule, Building.clear_of_others), or he would be pulled back.
func step(bodies: Callable, players: Callable = Callable(), guests: Callable = Callable()) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if left.is_empty():
		return out
	var due: Array[Vector2i] = []
	for c: Vector2i in left.keys():
		if not UNDER.has(data.get_value(WorldData.Layer.PLACEABLE, c)):
			left.erase(c)
			continue
		left[c] = maxi(left[c] - 1, 0)
		if left[c] == 0:
			due.append(c)
	if due.is_empty():
		return out
	var held: Dictionary[Vector2i, bool] = {}
	var feet: Array[Vector2] = bodies.call()
	for f: Vector2 in feet:
		var box: Rect2 = Movement.feet_box(f)
		var lo: Vector2i = Vector2i((box.position / Config.TILE).floor())
		var hi: Vector2i = Vector2i((box.end / Config.TILE).ceil())
		for y: int in range(lo.y, hi.y):
			for x: int in range(lo.x, hi.x):
				_hold(Vector2i(x, y), held)
	due.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var walkers: Array[Vector2] = []
	if players.is_valid():
		walkers = players.call()
	var ahead: Array[Vector2] = []
	if guests.is_valid():
		ahead = guests.call()
	var gone: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in due:
		if held.has(c):
			continue
		if not gone.has(c):
			var patch: Dictionary[Vector2i, bool] = {}
			_hold(c, patch)
			var whole: Array[Vector2i] = []
			whole.assign(patch.keys())
			if not Building.clear_of_others(whole, ahead):
				held.merge(patch)
				continue
			var shut: Dictionary[Vector2i, bool] = gone.duplicate()
			for at: Vector2i in patch:
				if left.get(at, 1) == 0:
					shut[at] = true
			if walkers.any(_shut_in.bind(shut)):
				for at: Vector2i in patch:
					held[at] = true
					if left.has(at) and left[at] == 0:
						left[at] = Config.DUST_WAIT_TICKS
				continue
			gone = shut
		left.erase(c)
		out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, UNDER[data.get_value(WorldData.Layer.PLACEABLE, c)]))
	return out


## Whether a player at feet `f` gets away from there now but not with the tiles `shut` closed.
func _shut_in(f: Vector2, shut: Dictionary[Vector2i, bool]) -> bool:
	var at: Vector2i = Aim.feet_cell(f)
	return not Building.walks_out(data, at, shut) and Building.walks_out(data, at, {} as Dictionary[Vector2i, bool])


## Whether a body at feet `f` stands on ground that goes back (an altar's spawn slot may not: AltarMove).
static func under(d: WorldData, f: Vector2) -> bool:
	var box: Rect2 = Movement.feet_box(f)
	for y: int in range(floori(box.position.y / Config.TILE), ceili(box.end.y / Config.TILE)):
		for x: int in range(floori(box.position.x / Config.TILE), ceili(box.end.x / Config.TILE)):
			if d.in_bounds(Vector2i(x, y)) and UNDER.has(d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))):
				return true
	return false


## Marks the whole patch of changed ground tile `c` is part of.
func _hold(c: Vector2i, held: Dictionary[Vector2i, bool]) -> void:
	var kind: int = data.get_value(WorldData.Layer.PLACEABLE, c) if data.in_bounds(c) else WorldData.PLACEABLE_NONE
	if not UNDER.has(kind) or held.has(c):
		return
	held[c] = true
	var open: Array[Vector2i] = [c]
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		for y: int in range(at.y - 1, at.y + 2):
			for x: int in range(at.x - 1, at.x + 2):
				var n: Vector2i = Vector2i(x, y)
				if data.in_bounds(n) and not held.has(n) and data.get_value(WorldData.Layer.PLACEABLE, n) == kind:
					held[n] = true
					open.append(n)
