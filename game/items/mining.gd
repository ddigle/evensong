class_name Mining
extends RefCounted
## Mining (M3a): what one pickaxe swing does to the walls (world/walls.gd). Pure functions on WorldData
## + Inventory, like items/world_items.gd: strike() changes the inventory and returns the world edits
## (the caller applies, logs and sends them: offline core/main.gd, the host net/session_host.gd).
##
## ● gameplay-design §3.0 (R11) miner row: anyone mines, "느리고 1×1, 경도 상한"; the miner "3×3 고속,
## 상위 경도". So a common player's swing hits the one tile, the miner's swing a 3x3 block, and each
## class breaks tiles up to its hardness cap. The numbers (hardness grades, hits per tile, hits per
## swing: the miner's counts double), whether the 3x3 reaches away from the player, and what a broken
## tile gives are PROVISIONAL (core/config.gd "M3a"). ○ §3.2: the target is the tile next to the feet
## toward the mouse (the M2 target tile), holding repeats (M2), "드롭은 인벤토리로 자동" (what does not
## fit lies on the broken tile).
##
## The swing lands on Config.MINING_IMPACT_FRAME of the pickaxe action (Mining.impact_tick()).
## A target that is a wall's face tile hits that wall (Walls.owner_of). Nothing breakable there (no
## wall, bedrock, the rock above the exit stairs, too hard for the class): nothing happens but the
## swing. That holds for the miner's 3x3 too: it only reaches around a tile the swing can break
## (M3-fix: a miner swinging at the exit stairs broke the rock beside and behind their bedrock cap).
##
## Hardness (PROVISIONAL): gameplay-design §3.1 (unmarked bullet) gates breaking by pickaxe grade
## ("곡괭이 등급이 경도 이상이어야 파괴", higher ores need a higher pickaxe). M3 has one pickaxe without a
## grade; the class cap (● R11 "경도 상한" / "상위 경도", hardness_cap) stands in for it. Pickaxe tiers
## are not modelled (README "임시값", for the human to confirm).

const PICKAXE: StringName = &"pickaxe"
## ● the class whose mining is 3x3, fast and reaches the higher hardness (gameplay-design §3.0 R11).
const MINER_CLASS: String = "miner"
const WHY_NO_WALL: String = "no wall"
const WHY_TOO_HARD: String = "too hard"
const WHY_BUILT: String = "built, not mined"
## playtest2 dungeon1-3: the wall is iron ore above the class's cap (a non-miner's): the HUD names the other way to iron, the merchant.
const WHY_IRON: String = "iron is too hard"
## An ore met by something else than a pickaxe (unmined): he has one in the bag, or none.
const WHY_PICK: String = "ore wants the pickaxe"
const WHY_NO_PICK: String = "ore wants a pickaxe"


## What one swing did.
## R89: broken tiles give element crystals (Element.crystal_in). A test that counts what a wall gives turns it off, and puts it back.
static var crystals_on: bool = true


class Result:
	extends RefCounted
	var why: String = ""
	var edits: Array[EditLog.WorldEdit] = []
	## Tiles the swing hit (each took the swing's hits) and those of them that broke.
	var hit: Array[Vector2i] = []
	var broken: Array[Vector2i] = []
	## Items from broken tiles that went into the inventory, and those that did not fit (dropped on
	## their tile) or were lost (the ground already held Config.MAX_DROPS drops).
	var gained: Dictionary[StringName, int] = {}
	var dropped: Dictionary[StringName, int] = {}
	var lost: int = 0

	func ok() -> bool:
		return why.is_empty()

	func describe() -> String:
		return "hit=%d broken=%d gained=%s dropped=%s lost=%d" % [hit.size(), broken.size(), gained, dropped, lost]


## The simulation tick of the pickaxe action on which the swing lands.
static func impact_tick() -> int:
	return Config.MINING_IMPACT_FRAME * Config.ACTION_FRAME_TICKS


static func is_miner(class_id: String) -> bool:
	return class_id == MINER_CLASS


## The wall with ore `ore` in it that is the fewest steps from the stairs of dungeon `data`, of those the miner on its floor can break
## (Walls.NO_CELL: none). It looks no farther than that one.
static func nearest(data: WorldData, ore: int) -> Vector2i:
	var start: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(data))
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var queue: Array[Vector2i] = [start]
	var i: int = 0
	while i < queue.size():
		for d: Vector2i in DungeonGen.STEPS:
			var c: Vector2i = queue[i] + d
			if seen.has(c) or not data.in_bounds(c):
				continue
			seen[c] = true
			if not Arena.terrain_blocked(data, c):
				queue.append(c)
				continue
			var wall: Vector2i = Walls.owner_of(data, c)
			if wall != Walls.NO_CELL and Walls.ore_at(data, wall) == ore and Walls.hardness(data, wall) <= Config.HARDNESS_CAP_MINER:
				return wall
		i += 1
	return Walls.NO_CELL


## Hits one swing deals (PROVISIONAL, the miner's "고속").
static func power(class_id: String) -> int:
	return Config.MINING_POWER_MINER if is_miner(class_id) else Config.MINING_POWER_COMMON


## Highest hardness grade the class breaks (PROVISIONAL, ● "경도 상한" / "상위 경도").
static func hardness_cap(class_id: String) -> int:
	return Config.HARDNESS_CAP_MINER if is_miner(class_id) else Config.HARDNESS_CAP_COMMON


## Tiles a swing on wall `owner` covers for a player whose feet tile is `feet_cell`: the tile alone,
## or for the miner 3x3 (● R11): starting at the tile and reaching away from the player, centred
## across the swing (Config.MINER_AREA_AWAY), or centred on the tile.
static func area(owner: Vector2i, feet_cell: Vector2i, class_id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not is_miner(class_id):
		out.append(owner)
		return out
	var lo: Vector2i = Vector2i(-1, -1)
	if Config.MINER_AREA_AWAY:
		var d: Vector2i = Vector2i(signi(owner.x - feet_cell.x), signi(owner.y - feet_cell.y))
		lo = Vector2i(-1 if d.x == 0 else (0 if d.x > 0 else -2), -1 if d.y == 0 else (0 if d.y > 0 else -2))
	for y: int in range(lo.y, lo.y + 3):
		for x: int in range(lo.x, lo.x + 3):
			out.append(owner + Vector2i(x, y))
	return out


## ● R124: the hits a wall may have left after a blow with `pick` and fall all the same: a silver pickaxe's (whole, of whatever element); 0 with another.
static func fells(pick: ItemStack) -> int:
	return Config.SILVER_PICK_LEFT_HITS if pick != null and Gear.base(pick.id) == PICKAXE and Gear.is_silver(pick.id) and not pick.broken() else 0


## One swing of a player of `class_id` with feet at `feet` on target tile `target`, with the pickaxe `pick` (null: a plain one).
static func strike(data: WorldData, feet: Vector2, class_id: String, inv: Inventory, target: Vector2i, pick: ItemStack = null) -> Result:
	var r: Result = Result.new()
	var owner: Vector2i = Walls.owner_of(data, target)
	if owner == Walls.NO_CELL:
		r.why = WHY_NO_WALL
		return r
	# Defensive: in play this cannot fail (the use was checked in reach when the action started and
	# Config.ACTION_LOCKS_MOVEMENT keeps the feet still until the swing lands); it matters only if
	# that provisional lock is turned off.
	if not WorldItems.in_reach(feet, target):
		r.why = WorldItems.WHY_REACH
		return r
	var cap: int = hardness_cap(class_id)
	if Walls.hardness(data, owner) > cap:
		r.why = too_hard(data, owner)
		return r
	_break(data, area(owner, Aim.feet_cell(feet), class_id), class_id, inv, r, fells(pick))
	if r.hit.is_empty():
		r.why = too_hard(data, owner)
	return r


## The tiles whose walls such a swing covers, whatever they are.
static func struck(data: WorldData, feet: Vector2, class_id: String, target: Vector2i) -> Array[Vector2i]:
	var owner: Vector2i = Walls.owner_of(data, target)
	return area(owner, Aim.feet_cell(feet), class_id) if owner != Walls.NO_CELL else [] as Array[Vector2i]


## The rock round a miner's feet `feet` is struck as his pickaxe strikes it (the ground slam with his benefit, Collection.boon): the rock and the ore he can
## break within `radius` px, nothing built, nothing that holds a torch. All of it one strike, so that the buried room falls in once.
static func quake(data: WorldData, feet: Vector2, radius: float, class_id: String, inv: Inventory) -> Result:
	var r: Result = Result.new()
	_break(data, quaked(data, feet, radius), class_id, inv, r)
	return r


## The tiles of rock such a slam covers, too hard for him or not.
static func quaked(data: WorldData, feet: Vector2, radius: float) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var lo: Vector2i = Vector2i(((feet - Vector2(radius, radius)) / Config.TILE).floor())
	var hi: Vector2i = Vector2i(((feet + Vector2(radius, radius)) / Config.TILE).floor())
	for y: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var c: Vector2i = Vector2i(x, y)
			var from: Vector2 = Vector2(c * Config.TILE)
			if data.in_bounds(c) and Walls.is_natural(data, c) and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE \
					and feet.distance_to(feet.clamp(from, from + Vector2(Config.TILE, Config.TILE))) <= radius:
				cells.append(c)
	return cells


## A foe brings tile `c` down whole (Config.FOES_BREAK_ROCK): what a pickaxe of no miner's can (not iron, bedrock or what was built) falls. Nobody's work. What was in it
## lies on the first floor there is from it toward `from`, where it was struck from: the tile itself is mostly the face of the rock over it by then.
static func foe_breaks(data: WorldData, c: Vector2i, from: Vector2) -> Result:
	var r: Result = Result.new()
	_break(data, [c] as Array[Vector2i], "", null, r, Walls.max_hits(data, c))
	var middle: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
	var lands: Vector2i = Aim.feet_cell(from)
	for i: int in 8:
		var at: Vector2i = Vector2i((middle.lerp(Combat.body_point(from), i / 8.0) / Config.TILE).floor())
		if (at == c or not Walls.is_wall(data, at)) and (at + Vector2i.UP == c or not Walls.is_wall(data, at + Vector2i.UP)) and not WorldData.placeable_blocks(data.get_value(WorldData.Layer.PLACEABLE, at)):
			lands = at
			break
	for e: EditLog.WorldEdit in r.edits:
		if e.kind == EditLog.Kind.DROP_PUT and e.drop.pos == Vector2i(middle):
			e.drop.pos += (lands - c) * Config.TILE
	return r


## One blow of a player of `class_id` on each of `cells`: what it does goes into `r`. A wall left with `left` hits or fewer falls too (fells).
static func _break(data: WorldData, cells: Array[Vector2i], class_id: String, inv: Inventory, r: Result, left: int = 0) -> void:
	var hits: int = power(class_id)
	var cap: int = hardness_cap(class_id)
	var drops_left: int = Config.MAX_DROPS - data.drops.size()
	var iron: int = 0
	for c: Vector2i in cells:
		if not Walls.is_wall(data, c) or Walls.hardness(data, c) > cap:
			continue
		r.hit.append(c)
		var total: int = Walls.hits_at(data, c) + hits
		if total + left < Walls.max_hits(data, c):
			r.edits.append(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.kind_at(data, c), total)))
			continue
		r.broken.append(c)
		var ore: int = Walls.ore_at(data, c)
		iron += int(ore == Walls.ORE_IRON)
		var item: StringName = Walls.ORE_ITEMS[ore] if ore != Walls.ORE_NONE else Config.MINED_ROCK_ITEM
		r.edits.append(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0))
		if ore != Walls.ORE_NONE:
			r.edits.append(EditLog.WorldEdit.new(WorldData.Layer.ORE, c, 0))
		if data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE:
			r.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, 0))  # a wall torch falls with its wall
		var crystal: StringName = Element.crystal_in(data, c, ore != Walls.ORE_NONE) if crystals_on else &""  # R89
		for got_item: StringName in ([item] if crystal.is_empty() else [item, crystal]) as Array[StringName]:
			if inv != null and inv.add(got_item, 1) == 0:
				var got: int = r.gained.get(got_item, 0)
				r.gained[got_item] = got + 1
			elif drops_left > 0:
				drops_left -= 1
				var fell: int = r.dropped.get(got_item, 0)
				r.dropped[got_item] = fell + 1
				var center: Vector2i = c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
				r.edits.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), got_item, 1,
					ItemDB.normalize_grade(got_item), center)))
			else:
				r.lost += 1
	BuriedRoom.cave_in(data, r, drops_left)
	if data.collection != null:
		data.collection.did(class_id, &"dig", r.broken.size(), 0, data.map_id)
		data.collection.did(class_id, &"iron", iron)


## Why the ore wall that tile `target` belongs to gives nothing to a player of `class_id` with bag `inv` who tries without a pickaxe (F, a sword, the
## axe; "" = no ore there): the iron is another's to dig whatever he holds.
static func unmined(data: WorldData, class_id: String, inv: Inventory, target: Vector2i) -> String:
	var owner: Vector2i = Walls.owner_of(data, target)
	if owner == Walls.NO_CELL or Walls.ore_at(data, owner) == Walls.ORE_NONE:
		return ""
	if Walls.hardness(data, owner) > hardness_cap(class_id):
		return too_hard(data, owner)
	return WHY_PICK if has_pick(inv) else WHY_NO_PICK


static func has_pick(inv: Inventory) -> bool:
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s != null and Gear.base(s.id) == PICKAXE:
			return true
	return false


## Why wall `owner`, above the swinger's hardness cap, did not break: iron ore (WHY_IRON), a built wall or door (WHY_BUILT:
## taken down, not mined) or what nobody mines (WHY_TOO_HARD: the border, the wall over the stairs).
static func too_hard(data: WorldData, owner: Vector2i) -> String:
	if Walls.is_built(data, owner):
		return WHY_BUILT
	return WHY_IRON if Walls.ore_at(data, owner) == Walls.ORE_IRON else WHY_TOO_HARD
