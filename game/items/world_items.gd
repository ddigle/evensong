class_name WorldItems
extends RefCounted
## What lies in the world for F to pick up, and the rules for picking up, dropping, using and giving
## (M2b). Pure functions on WorldData + Inventory: they check a request, change the inventory and
## return the world edits it causes; the caller applies, logs and sends those (the host:
## net/session_host.gd; offline: core/main.gd), so the same rules run on the host and alone.
##
## Gatherables live in the VEGETATION layer: value = 1 + index in GATHERABLES (0 = nothing). Picking
## one up clears the cell (an ordinary layer edit). They grow back in the mornings (WildGrowth).
## M5a: a field's crop or wet soil is a VEGETATION value from Config.FIELD_BASE on (items/farming.gd): no gatherable
## (gatherable_for gives &""), but "something grows here" for every rule below that reads VEGETATION != 0.
## Drops are WorldData.drops: any player may pick up any drop and it is theirs (PROVISIONAL, ○
## gameplay-design §5 "드롭은 주운 사람 것"); a drop that does not fit the inventory whole is taken in
## part and the rest stays.
## Grade (● gameplay-design §3.4 / §3.0): a herb the herbalist picks is FINE (상급), anyone else's
## COMMON (일반); other gatherables have no grade (ItemDB).
## Reach (PROVISIONAL, Config.REACH_TILES): pick up, use and drop act on the target tile, one of the
## tiles around the feet tile (not the feet tile itself, ○ gameplay-design §3.2 "인접 타일").
## M3b: going to another map (F on the surface entrance or the dungeon's exit stairs) is travel(): the
## same reach, and the way on that tile names the map (portal_destination). Offline Main and the host
## (net/session_host.gd) both use it; in a session the host moves the player and sends it the map.
## M4a: the death penalty (● gameplay-design §2.6 R12, the partial drop; durability is M7) is
## death_drop(): part of the materials and consumables (every kind but tools) falls in a bag on the
## death spot. The bag is a PLACEABLE_BAG tile (it does not block) holding ordinary drops: the world's
## layers, drops and edits carry it as they are (M4b can send it as it sends the rest). F on a bag tile
## takes every drop on it (anyone may; the bag never goes away by itself: PROVISIONAL, README "임시값").

## Gatherable item ids by VEGETATION value - 1. The wire and the snapshot carry the value, so the
## order only grows at the end.
const GATHERABLES: Array[StringName] = [
	&"wild_healing", &"wild_buff", &"wild_poison", &"herb_clump",
	&"mushroom_a", &"mushroom_b", &"mushroom_c", &"mushroom_d", &"mushroom_ash",
	&"stone_a", &"stone_b", &"stone_c", &"stone_mossy", &"stone_veined", &"stone_mould",
]
## The class whose herbs come out FINE (● gameplay-design §3.4).
const HERB_CLASS: String = "herbalist"
## A give request for this item index gives ItemDB.debug_kit() (F5).
const GIVE_KIT: int = 255

## Why a request was refused (names are what logs and test results count).
const WHY_OUTSIDE: String = "outside the map"
const WHY_REACH: String = "out of reach"
const WHY_NOTHING: String = "nothing there"
## R82 (start-11): a right-click on a chest that still holds something (take_back).
const WHY_CHEST_HOLDS: String = "the chest holds something"
const WHY_FULL: String = "inventory full"
const WHY_EMPTY: String = "empty slot"
const WHY_NOT_TOOL: String = "not a tool"
const WHY_BLOCKED: String = "blocked"
const WHY_TOO_MANY: String = "too many drops"
const WHY_BAD_ITEM: String = "unknown item"
const WHY_BAD_SLOT: String = "no such slot"
const WHY_BAD_COUNT: String = "bad count"
## M3a: a torch needs open floor (no wall or wall face, no placeable, no gatherable).
const WHY_NOT_OPEN: String = "not open floor"
const WHY_NOT_PLACEABLE: String = "not placeable"
## M3b: F (pick up) on an entrance or stairs tile: that is a way, not a thing (the F key travels there;
## a PICKUP request on it is refused).
const WHY_PORTAL: String = "a way to another map"
## M3b: a TRAVEL request on a tile with no way to another map.
const WHY_NOT_PORTAL: String = "no way there"
const WHY_SEALED: String = "sealed"  # 2-3: the second entrance before the altar's tier 1
## M3b: a tile request aimed on another map than the one the player is on (frames made before the
## sender heard it had moved, or a forged map id).
const WHY_WRONG_MAP: String = "wrong map"
## M3b: a TRAVEL while the host is still sending the player the map it went to.
const WHY_LOADING: String = "still loading"
## M4a: a death left nothing to drop / no free tile for the bag near the death spot.
const WHY_NOTHING_TO_DROP: String = "nothing to drop"
const WHY_NO_ROOM: String = "no room for a bag"
## M6a: a blocking placeable (the alchemy table) would cover someone's feet / touch another of its kind
## (M6b: in a session too; M6a's session refused the table, "alchemy table offline only").
const WHY_BODY: String = "someone stands there"
const WHY_TOO_CLOSE: String = "too close to another"
## As WHY_BODY, where nobody is to be seen: the empty place of a dead boss (BossFight.empty_home).
const WHY_BOSS_HOME: String = "a dead boss's place"
## playtest (craft-2): a blocking placeable would cover only the placer's own feet box (no one else's): he has to step back first.
const WHY_SELF: String = "the placer's own feet"
## playtest (craft-2): a footprint tile is the start village's (PLACEABLE_VILLAGE, _FLOOR, _WATER; ● R68: nothing is put there). The same
## refusal as WHY_NOT_OPEN was, with its own words.
const WHY_VILLAGE: String = "village ground"
## M6-fix: a blocking placeable would cover a feet point where players appear without walking there
## (reserved_feet: the arrival below the way in, the altar's spawn slots).
const WHY_RESERVED: String = "where players appear"
## M6-fix: the footprint (tiles) of each placeable that covers more than its own tile (place_rect; any other is
## one tile). M7a: the three stations and the storage chest.
const FOOTPRINT_OF: Dictionary[int, Vector2i] = {WorldData.PLACEABLE_ALCHEMY: Config.ALCHEMY_FOOTPRINT,
	WorldData.PLACEABLE_WORKBENCH: Config.WORKBENCH_FOOTPRINT, WorldData.PLACEABLE_ANVIL: Config.ANVIL_FOOTPRINT,
	WorldData.PLACEABLE_RELIC: Config.RELIC_BENCH_FOOTPRINT, WorldData.PLACEABLE_CHEST: Config.CHEST_FOOTPRINT,
	WorldData.PLACEABLE_CIRCLE: Config.MAGIC_CIRCLE_FOOTPRINT}
## M7a: a worn item (less than full durability) is not dropped with the debug drop (a drop keeps no durability: picking it
## up would repair it).
const WHY_WORN: String = "worn gear stays"
## A ground item has no cell for what is cut into a piece (format-29).
const WHY_CUT_IN: String = "a piece with a talent or a rune stone stays"
## M4a: how far (tiles, rings around the death tile) the bag looks for a free tile.
const BAG_SEARCH_TILES: int = 3
## Most of one item a single give request carries (its count is one byte on the wire); a bigger
## debug give from a client goes out as several requests (Main.give_requests).
const GIVE_COUNT_MAX: int = 255


## What a request did: ok, or why not; the world edits to apply (in order) and what moved.
class Outcome:
	extends RefCounted
	var why: String = ""
	var edits: Array[EditLog.WorldEdit] = []
	var item: StringName = &""
	var count: int = 0
	var grade: int = 0
	## M5a: the pick up took a gatherable (it grew there), not a drop (offline, a wild herb then gives a seed).
	var gathered: bool = false

	func ok() -> bool:
		return why.is_empty()

	static func refused(reason: String) -> Outcome:
		var o: Outcome = Outcome.new()
		o.why = reason
		return o


## VEGETATION value of gatherable `id` (0 if it is not one).
static func value_of(id: StringName) -> int:
	return GATHERABLES.find(id) + 1


## The gatherable a VEGETATION value stands for (&"" for 0 or an unknown value).
static func gatherable_for(value: int) -> StringName:
	return GATHERABLES[value - 1] if value >= 1 and value <= GATHERABLES.size() else &""


## The gatherable on tile `c` (&"" for none).
static func gatherable_at(data: WorldData, c: Vector2i) -> StringName:
	return gatherable_for(data.get_value(WorldData.Layer.VEGETATION, c))


## Every gatherable tile, row by row.
static func gatherable_cells(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var plants: PackedByteArray = data.layers[WorldData.Layer.VEGETATION]
	for i: int in plants.size():
		if plants[i] != 0 and not gatherable_for(plants[i]).is_empty():
			out.append(Vector2i(i % data.size.x, i / data.size.x))
	return out


## Grade of `id` picked by a player of `class_id` (● §3.4: the herbalist's herbs are FINE).
static func pick_grade(id: StringName, class_id: String) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	if def == null or not def.graded:
		return ItemDB.Grade.NONE
	return ItemDB.Grade.FINE if class_id == HERB_CLASS else ItemDB.Grade.COMMON


## Whether tile `c` is a target tile for feet at `feet`: within Config.REACH_TILES of the feet tile
## (Aim.feet_cell, Chebyshev) and not the feet tile itself.
static func in_reach(feet: Vector2, c: Vector2i) -> bool:
	var d: Vector2i = (c - Aim.feet_cell(feet)).abs()
	var n: int = maxi(d.x, d.y)
	return n >= 1 and n <= Config.REACH_TILES


## R82 (start-11, 사람이 정함): a right-click (Building.demolish, offline and the host's DEMOLISH) on a placed station (Crafting.STATION_OF), an
## empty storage chest or a floor torch on tile `c` puts it back into `inv` (one item; what does not fit lies at the feet, like a piece's
## refund). null = nothing of those there (demolish goes on with its own refusals); WHY_CHEST_HOLDS = a chest with something in it.
static func take_back(data: WorldData, feet: Vector2, inv: Inventory, c: Vector2i) -> Outcome:
	if not Config.TAKE_BACK_PLACED or not data.in_bounds(c):
		return null
	var value: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	if Crafting.station_kind(value).is_empty() and value != WorldData.PLACEABLE_CHEST and value != WorldData.PLACEABLE_TORCH:
		return null
	var item: StringName = item_placing(value)
	if item.is_empty():
		return null
	# A torch is one tile and may touch other torches (footprint_at would take the whole row, and whatever stands in its rectangle).
	var rect: Rect2i = Rect2i(c, Vector2i.ONE) if value == WorldData.PLACEABLE_TORCH else data.footprint_at(c)
	if value == WorldData.PLACEABLE_CHEST and data.chests.has(rect.position) and not data.chests[rect.position].is_empty():
		return Outcome.refused(WHY_CHEST_HOLDS)
	var o: Outcome = Outcome.new()
	o.item = item
	o.count = 1
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, y), Village.under(data, Vector2i(x, y))))
	hand_back(data, feet, inv, item, o)
	return o


## One `item` into `inv`; it does not fit (or there is none): it lies at the feet (`feet`), an edit of `o`.
static func hand_back(data: WorldData, feet: Vector2, inv: Inventory, item: StringName, o: Outcome) -> void:
	if (inv == null or inv.add(item, 1) > 0) and data.drops.size() < Config.MAX_DROPS:
		var tile: Vector2i = Building.refund_tile(data, feet)
		var centre: Vector2i = tile * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
		o.edits.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), item, 1, ItemDB.normalize_grade(item), centre)))


## The item that puts placeable `value` down (ItemDef.place), &"" for none.
static func item_placing(value: int) -> StringName:
	for i: int in ItemDB.count():
		var def: ItemDB.ItemDef = ItemDB.get_def(ItemDB.id_at(i))
		if def != null and def.place == value:
			return def.id
	return &""


## R82 (night-1): what F may pick up from: in_reach's ring, and the feet tile itself (FKey.take_cell: standing on the loot).
static func in_pick_reach(feet: Vector2, c: Vector2i) -> bool:
	return in_reach(feet, c) or c == Aim.feet_cell(feet)


## F on tile `c`: the gatherable there, else the lowest-id drop there that fits (drop_to_take), into `inv`. M4a: on a death bag
## tile, every drop there (as much as fits; the bag goes when it is empty).
static func pickup(data: WorldData, feet: Vector2, class_id: String, inv: Inventory, c: Vector2i) -> Outcome:
	if not data.in_bounds(c):
		return Outcome.refused(WHY_OUTSIDE)
	if not in_pick_reach(feet, c):
		return Outcome.refused(WHY_REACH)
	if is_portal(data, c):
		return Outcome.refused(WHY_PORTAL)
	if data.get_value(WorldData.Layer.PLACEABLE, c) in WorldData.BAGS:
		return open_bag(data, inv, c)
	var o: Outcome = Outcome.new()
	var plant: StringName = plant_to_take(data, class_id, inv, c)
	if not plant.is_empty():
		var grade: int = pick_grade(plant, class_id)
		if inv.room_for(plant, grade) < 1:
			return Outcome.refused(WHY_FULL)
		inv.add(plant, 1, grade)
		o.item = plant
		o.count = 1
		o.grade = grade
		o.gathered = true
		if data.collection != null and Farming.herb_kind(plant) != Farming.KIND_NONE:
			data.collection.did(class_id, &"gather")
		o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
		return o
	var d: WorldData.Drop = drop_to_take(data, inv, c)
	if d == null:
		return Outcome.refused(WHY_NOTHING)
	var n: int = mini(d.count, inv.room_for(d.item, d.grade))
	if n < 1:
		return Outcome.refused(WHY_FULL)
	inv.add(d.item, n, d.grade)
	o.item = d.item
	o.count = n
	o.grade = d.grade
	if n == d.count:
		o.edits.append(EditLog.WorldEdit.drop_remove(d.id))
	else:
		var rest: WorldData.Drop = d.copy()
		rest.count -= n
		o.edits.append(EditLog.WorldEdit.drop_put(rest))
	return o


## What F picks of what grows on tile `c`: &"" = nothing, or `inv` has no room for it but has some for a drop that lies there (the plant kept it from him).
static func plant_to_take(data: WorldData, class_id: String, inv: Inventory, c: Vector2i) -> StringName:
	var plant: StringName = gatherable_at(data, c)
	if plant.is_empty() or inv.room_for(plant, pick_grade(plant, class_id)) > 0:
		return plant
	var d: WorldData.Drop = drop_to_take(data, inv, c)
	return &"" if d != null and inv.room_for(d.item, d.grade) > 0 else plant


## The drop F takes of those on tile `c`: the first (lowest id) `inv` has room for, else the first (a full inventory's refusal); null = none.
static func drop_to_take(data: WorldData, inv: Inventory, c: Vector2i) -> WorldData.Drop:
	var here: Array[WorldData.Drop] = data.drops_at(c)
	for d: WorldData.Drop in here:
		if inv.room_for(d.item, d.grade) > 0:
			return d
	return here[0] if not here.is_empty() else null


## M5c: what F on tile `c` would meet without taking anything ("" = something to pick up there: a gatherable, a drop, a
## bag; else pickup()'s refusal before the inventory: outside the map, out of reach, a way to another map, nothing there).
## A session's F with WHY_NOTHING next to corruption starts the paladin's channel instead (offline Main.pick_up's rule).
static func pickup_check(data: WorldData, feet: Vector2, c: Vector2i) -> String:
	if not data.in_bounds(c):
		return WHY_OUTSIDE
	if not in_pick_reach(feet, c):
		return WHY_REACH
	if is_portal(data, c):
		return WHY_PORTAL
	if data.get_value(WorldData.Layer.PLACEABLE, c) in WorldData.BAGS or not gatherable_at(data, c).is_empty() \
			or not data.drops_at(c).is_empty():
		return ""
	return WHY_NOTHING


## M4a: F on the death bag on tile `c`: every drop there into `inv` (lowest id first, each as much as
## fits; the rest stays). The bag tile clears when nothing is left. `item` / `count` = the first item
## taken and how many items in all.
static func open_bag(data: WorldData, inv: Inventory, c: Vector2i) -> Outcome:
	var o: Outcome = Outcome.new()
	var here: Array[WorldData.Drop] = data.drops_at(c)
	var left: int = here.size()
	for d: WorldData.Drop in here:
		var n: int = mini(d.count, inv.room_for(d.item, d.grade))
		if n < 1:
			continue
		inv.add(d.item, n, d.grade)
		if o.item.is_empty():
			o.item = d.item
			o.grade = d.grade
		o.count += n
		if n == d.count:
			o.edits.append(EditLog.WorldEdit.drop_remove(d.id))
			left -= 1
		else:
			var rest: WorldData.Drop = d.copy()
			rest.count -= n
			o.edits.append(EditLog.WorldEdit.drop_put(rest))
	if left == 0:
		o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, Village.under(data, c)))  # 2-2c: the village floor back
	elif o.count == 0:
		return Outcome.refused(WHY_FULL)
	return o


## M4a: a free tile for a death bag: on the map, nothing blocking, no placeable, no gatherable, no drop. M7b: nor an open door
## or its doorway (a wall still: closing it would cover the bag). Nor the rubble of a pillar that stands again when the boss's fight starts over.
static func bag_spot_ok(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and not Movement.is_blocked(data, c) and not Walls.is_wall(data, c) \
		and not Walls.is_face(data, c) and Village.open_for(data.get_value(WorldData.Layer.PLACEABLE, c)) \
		and data.get_value(WorldData.Layer.VEGETATION, c) == 0 and data.drops_at(c).is_empty() and not BossFight.pillar_ground(data, c)


## M4a: the tile the bag of a player dying with feet at `feet` lies on: the feet tile, else the nearest
## free tile within BAG_SEARCH_TILES rings (row by row in a ring), else Walls.NO_CELL.
static func bag_cell(data: WorldData, feet: Vector2) -> Vector2i:
	var f: Vector2i = Aim.feet_cell(feet)
	for r: int in BAG_SEARCH_TILES + 1:
		for y: int in range(f.y - r, f.y + r + 1):
			for x: int in range(f.x - r, f.x + r + 1):
				if maxi(absi(x - f.x), absi(y - f.y)) == r and bag_spot_ok(data, Vector2i(x, y)):
					return Vector2i(x, y)
	return Walls.NO_CELL


## M4a, the death penalty (● gameplay-design §2.6: "인벤토리의 재료·소모품 중 일부가 죽은 자리에 가방으로
## 떨어지고 되찾을 수 있다"; tools, i.e. every weapon and tool, stay): takes part of `inv`'s non-tool stacks
## by `rule` (Config.DEATH_DROP_RULE: half of every stack rounded down (R81), or every stack of
## Config.DEATH_DROP_RANDOM_KINDS item kinds picked with `seed`) and returns the edits that put them in
## a bag on the death tile (bag_cell): the bag tile first, then one drop per stack at the tile's centre.
## At most Config.MAX_DROPS drops lie on a map: R81 (사람이 정함, "오래된 것부터 지움, 죽음 가방은 늘 만들어짐") the oldest
## plain drops (oldest_plain_drops: no relic, none in a bag) go first to make room (drop-remove edits before the bag); what
## still does not fit stays in the inventory, and when not one fits there is no bag at all (M4-fix: refused, nothing lost).
static func death_drop(data: WorldData, feet: Vector2, inv: Inventory, rule: int = Config.DEATH_DROP_RULE,
		seed_value: int = 0) -> Outcome:
	var want: Dictionary[int, int] = death_drop_counts(inv, rule, seed_value)
	if want.is_empty():
		return Outcome.refused(WHY_NOTHING_TO_DROP)
	var short: int = data.drops.size() + want.size() - Config.MAX_DROPS
	var displaced: Array[int] = oldest_plain_drops(data, short) if short > 0 else ([] as Array[int])
	if data.drops.size() - displaced.size() >= Config.MAX_DROPS:
		return Outcome.refused(WHY_TOO_MANY)  # M4-fix: not even one drop fits: no empty bag, nothing lost
	var c: Vector2i = bag_cell(data, feet)
	if c == Walls.NO_CELL:
		return Outcome.refused(WHY_NO_ROOM)
	var o: Outcome = Outcome.new()
	for gone: int in displaced:
		o.edits.append(EditLog.WorldEdit.drop_remove(gone))
	o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_BAG))
	var center: Vector2i = c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
	var room: int = Config.MAX_DROPS - data.drops.size() + displaced.size()
	var slots: Array[int] = []
	slots.assign(want.keys())
	slots.sort()
	for slot: int in slots:
		if room <= 0:
			break
		var stack: ItemStack = inv.stack_at(slot)
		var n: int = want[slot]
		o.edits.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), stack.id, n, stack.grade, center)))
		room -= 1
		if o.item.is_empty():
			o.item = stack.id
			o.grade = stack.grade
		o.count += n
		inv.remove(slot, n)
	return o


## R81 (사람이 정함, "오래된 것부터 지움"): the ids of up to `n` drops on the map, oldest (least id) first, that may go to make
## room: no relic (the boss never comes back) and none lying in a death bag (on a PLACEABLE_BAG tile); none in `taken`. The crystals somebody laid by a
## lamp for their colour (CrystalLight.by_lamp) come after all the others, however old: that lamp would lose it without a word.
static func oldest_plain_drops(data: WorldData, n: int, taken: Dictionary[int, bool] = {}) -> Array[int]:
	var ids: Array[int] = []
	var by_lamps: Array[int] = []
	if n <= 0:
		return ids
	for id: int in data.drops:
		var d: WorldData.Drop = data.drops[id]
		if taken.has(id) or ItemDB.get_def(d.item) == null or ItemDB.get_def(d.item).kind == ItemDB.Kind.RELIC:
			continue
		if data.get_value(WorldData.Layer.PLACEABLE, d.pos / Config.TILE) in WorldData.BAGS:
			continue
		if CrystalLight.by_lamp(data, d):
			by_lamps.append(id)
		else:
			ids.append(id)
	ids.sort()
	by_lamps.sort()
	ids.append_array(by_lamps)
	return ids.slice(0, n)


## M4a: how many of each inventory slot a death drops (slot -> count, only non-tool stacks), by `rule`.
static func death_drop_counts(inv: Inventory, rule: int, seed_value: int) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	var kinds: Array[StringName] = []
	for slot: int in inv.size():
		var stack: ItemStack = inv.stack_at(slot)
		# M7a: armour stays too (gear, ● §2.6 "장착 장비는 유지"), like the tools and weapons
		# M12a: the boss's relic stays too (○ gameplay-design §2.6 "장착·퀘스트 아이템 제외", Config.BOSS_RELIC)
		if stack == null or stack.def() == null or stack.def().is_tool() or stack.def().is_armor() or stack.def().is_relic():
			continue
		if rule == Config.DEATH_DROP_HALF:
			if stack.count / 2 > 0:
				out[slot] = stack.count / 2  # R81 (사람이 정함): half rounded down, so a stack of one stays
		elif not kinds.has(stack.id):
			kinds.append(stack.id)
	if rule == Config.DEATH_DROP_HALF:
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var picked: Array[StringName] = []
	while not kinds.is_empty() and picked.size() < Config.DEATH_DROP_RANDOM_KINDS:
		var k: StringName = kinds.pop_at(rng.randi_range(0, kinds.size() - 1))
		picked.append(k)
	for slot: int in inv.size():
		var stack: ItemStack = inv.stack_at(slot)
		if stack != null and picked.has(stack.id):
			out[slot] = stack.count
	return out


## Debug drop: `count` (0 = all) of the stack in `slot` onto tile `c`, at its centre. Not onto a
## placeable, nor (M3-fix) into a wall or onto a wall's face tile (Walls.blocks, like place()).
static func drop(data: WorldData, feet: Vector2, inv: Inventory, slot: int, count: int, c: Vector2i) -> Outcome:
	var why: String = drop_refusal(data, feet, inv, slot, c)
	if not why.is_empty():
		return Outcome.refused(why)
	var stack: ItemStack = inv.stack_at(slot)
	var n: int = stack.count if count <= 0 else mini(count, stack.count)
	var o: Outcome = Outcome.new()
	o.item = stack.id
	o.count = n
	o.grade = stack.grade
	inv.remove(slot, n)
	var center: Vector2i = c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
	o.edits.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), o.item, n, o.grade, center)))
	return o


## Why drop would refuse the stack in `slot` onto tile `c` ("" = it goes down); changes nothing (RequestHint asks it too).
static func drop_refusal(data: WorldData, feet: Vector2, inv: Inventory, slot: int, c: Vector2i) -> String:
	if slot < 0 or slot >= inv.size():
		return WHY_BAD_SLOT
	var stack: ItemStack = inv.stack_at(slot)
	if stack == null:
		return WHY_EMPTY
	if not data.in_bounds(c):
		return WHY_OUTSIDE
	if not in_reach(feet, c):
		return WHY_REACH
	# 2-2c: an item may lie on the village floor (it is not put up there)
	if not Village.open_for(data.get_value(WorldData.Layer.PLACEABLE, c)) or Walls.blocks(data, c) \
			or Walls.is_wall(data, c) or Walls.is_face(data, c) or data.blockers.has(c):
		return WHY_BLOCKED  # M7b: nor an open door or its doorway; M12c-fix: nor a standing pillar (WorldData.blockers)
	if data.drops.size() >= Config.MAX_DROPS:
		return WHY_TOO_MANY
	return WHY_CUT_IN if stack.inscription() != 0 else WHY_WORN if stack.worn() else ""  # M7a


## "Use" with hotbar slot `slot` toward tile `c`: the body action it plays (RigData anim), or -1 and
## `why` set. No world effect yet (mining and farming are later stages).
static func use_action(feet: Vector2, inv: Inventory, slot: int, c: Vector2i, out_why: Array[String] = []) -> int:
	var why: String = ""
	var anim: int = -1
	if slot < 0 or slot >= inv.hotbar_size:
		why = WHY_BAD_SLOT
	elif inv.stack_at(slot) == null:
		why = WHY_EMPTY
	else:
		var def: ItemDB.ItemDef = inv.stack_at(slot).def()
		if def == null or def.action < 0:
			why = WHY_NOT_TOOL
		elif not in_reach(feet, c):
			why = WHY_REACH
		else:
			anim = def.action
	if not why.is_empty():
		out_why.append(why)
	return anim


## M3a: whether tile `c` is a way between maps (the surface entrance or the dungeon's exit stairs).
static func is_portal(data: WorldData, c: Vector2i) -> bool:
	var p: int = data.get_value(WorldData.Layer.PLACEABLE, c)
	return p == WorldData.PLACEABLE_ENTRANCE or p == WorldData.PLACEABLE_EXIT or p == WorldData.PLACEABLE_ENTRANCE2 or p == WorldData.PLACEABLE_ENTRANCE3


## M3b: the map the way on tile `c` leads to (the entrance down to the dungeon, the exit stairs up to
## the surface), -1 for no way.
static func portal_destination(data: WorldData, c: Vector2i) -> int:
	match data.get_value(WorldData.Layer.PLACEABLE, c):
		WorldData.PLACEABLE_ENTRANCE:
			return Config.MAP_DUNGEON
		WorldData.PLACEABLE_ENTRANCE2:
			return Config.MAP_DUNGEON2  # 2-3 (2-4b: in sessions too)
		WorldData.PLACEABLE_ENTRANCE3:
			return Config.MAP_DUNGEON3
		WorldData.PLACEABLE_EXIT:
			return Config.MAP_SURFACE
	return -1


## M3b: F on tile `c` to go to another map: the map it leads to, or -1 and `why` set (outside the map,
## out of reach (PROVISIONAL Config.REACH_TILES: the entrance / stairs must be next to the feet), no
## way there).
static func travel(data: WorldData, feet: Vector2, c: Vector2i, out_why: Array[String] = []) -> int:
	if not data.in_bounds(c):
		out_why.append(WHY_OUTSIDE)
		return -1
	if not in_reach(feet, c):
		out_why.append(WHY_REACH)
		return -1
	var to: int = portal_destination(data, c)
	if to < 0:
		out_why.append(WHY_NOT_PORTAL)
	elif not data.open_to(to):
		out_why.append(WHY_SEALED)  # 2-3 (● R75): sealed until the altar's tier 1 (the third's: Config.ENTRANCE3_TIER)
		return -1
	return to


## M3a: the placeable the stack in `slot` puts down (WorldData.PLACEABLE_NONE: not a placeable item).
static func placeable_in(inv: Inventory, slot: int) -> int:
	if slot < 0 or slot >= inv.size() or inv.stack_at(slot) == null:
		return WorldData.PLACEABLE_NONE
	var def: ItemDB.ItemDef = inv.stack_at(slot).def()
	return def.place if def != null else WorldData.PLACEABLE_NONE


## M6-fix: the footprint size (tiles) of placeable `value` (FOOTPRINT_OF, else one tile).
static func footprint_of(value: int) -> Vector2i:
	return FOOTPRINT_OF.get(value, Vector2i.ONE)


## M6a: the footprint placeable `value` covers when put down on target tile `c`: `c` is the middle of its bottom
## row (the alchemy table's, Config.ALCHEMY_FOOTPRINT; a one-tile placeable is the tile itself).
static func place_rect(value: int, c: Vector2i) -> Rect2i:
	var fp: Vector2i = footprint_of(value)
	return Rect2i(Vector2i(c.x - fp.x / 2, c.y - fp.y + 1), fp)


## playtest (craft-2): the footprint placeable `value` covers when a player with feet `feet` puts it down on target tile `c` (place uses
## it): place_rect, except that a footprint wider than one tile aimed level with the feet row (east or west of the feet tile) starts at
## `c` and runs away from the feet (east: from c.x on; west: ending at c.x). Centred there it always covered the placer's own feet tile.
static func place_rect_from(value: int, c: Vector2i, feet: Vector2) -> Rect2i:
	var rect: Rect2i = place_rect(value, c)
	var f: Vector2i = Aim.feet_cell(feet)
	if rect.size.x <= 1 or c.y != f.y or c.x == f.x:
		return rect
	rect.position.x = c.x if c.x > f.x else c.x - rect.size.x + 1
	return rect


## playtest (craft-2): why footprint tile `t` itself takes nothing ("" = open floor): off the map, the start village's ground, a wall, a
## wall face or a door, a placeable, something growing, a drop (only under a footprint wider than one tile: `multi`), a standing pillar.
static func tile_refusal(data: WorldData, t: Vector2i, multi: bool) -> String:
	if not data.in_bounds(t):
		return WHY_OUTSIDE
	var p: int = data.get_value(WorldData.Layer.PLACEABLE, t)
	if p == WorldData.PLACEABLE_VILLAGE or p == WorldData.PLACEABLE_VILLAGE_FLOOR or p == WorldData.PLACEABLE_VILLAGE_WATER \
			or p == WorldData.PLACEABLE_ICE:
		return WHY_VILLAGE
	# M7b: an open door is still a wall (and its face tile its doorway): nothing goes on them.
	if Walls.blocks(data, t) or Walls.is_wall(data, t) or Walls.is_face(data, t) or p != WorldData.PLACEABLE_NONE \
			or data.get_value(WorldData.Layer.VEGETATION, t) != 0 or (multi and not data.drops_at(t).is_empty()) \
			or data.blockers.has(t):  # M12c-fix (review): nor on a standing pillar's tile
		return WHY_NOT_OPEN
	return ""


## M6-fix (PROVISIONAL README "M6-fix 조제대가 비워 두는 자리"): the feet points on map `data` where players appear
## without walking there, which a blocking placeable may not cover (nothing can take one away again, and a player
## put inside one could only walk out on some sides): the arrival point below the way in (the surface entrance, the
## dungeon's exit stairs: DungeonGen.arrival_below, where travel from the other map puts a player) and, on a map with
## the altar, every Config.SPAWN_SLOTS place around it (joining and respawning; GameWorld.spawn_point; 2-2c: Village.slot_offsets). While
## the altar is away from the start village's plaza its slots there stay reserved too: they are the plaza's only ones, and a station on one
## would keep the altar from ever coming back.
static func reserved_feet(data: WorldData) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: int in [WorldData.PLACEABLE_EXIT, WorldData.PLACEABLE_ENTRANCE, WorldData.PLACEABLE_ENTRANCE2, WorldData.PLACEABLE_ENTRANCE3]:
		for way: Rect2i in data.footprints(p):
			out.append(DungeonGen.arrival_below(way))
	if data.altar_rect.has_area():
		var centre: Vector2 = data.altar_center_px()
		for o: Vector2i in Village.slot_offsets(data, data.altar_rect):
			out.append(centre + Vector2(o))
	if Village.present(data) and data.altar_rect != Village.altar_home(data):
		out.append_array(AltarMove.slot_feet(Village.altar_home(data), data))
	return out


## M3a: "use" with a placeable (the torch) in hotbar slot `slot` on tile `c`: one of it from the
## stack onto the tile (PROVISIONAL rule: in reach, open floor: no wall, no wall face, no placeable,
## no gatherable; drops may lie there).
## M6a: a placeable that covers more than its tile (the alchemy table, place_rect) needs every tile of its
## footprint on the map and open floor with no drop (they could not be picked up under it); one that blocks
## walking (WorldData.placeable_blocks) may not cover the placer's feet box nor any of `bodies` (other feet:
## players, heretics) and may not touch another of its kind (WorldData.footprint_at would merge them).
## M6-fix: nor a feet box at a point where players appear (reserved_feet: arrivals and the altar's spawn slots).
## M5-fix: `reserved_extra` = more such points the caller knows of (the host: the spawn slots around where a carried
## altar was picked up, where joiners appear meanwhile: SessionHost.carried_reserved_feet). M7b: a blocking one may not wall
## those points in either (Building.seals); M7-fix: nor the feet of `others` (the other players), nor the placer (nothing takes a station
## away again: in a notch between two houses he would stay for good).
## playtest (craft-2): the footprint is place_rect_from (aimed east or west of the feet a wide one runs away from them); a blocking one over
## no one's feet but the placer's own is WHY_SELF; the start village's ground is WHY_VILLAGE. place_refusal says the same without a stack
## (the build ghost's dry run).
static func place(data: WorldData, feet: Vector2, inv: Inventory, slot: int, c: Vector2i,
		bodies: Array[Vector2] = [], reserved_extra: Array[Vector2] = [], others: Array[Vector2] = []) -> Outcome:
	if slot < 0 or slot >= inv.hotbar_size:
		return Outcome.refused(WHY_BAD_SLOT)
	var stack: ItemStack = inv.stack_at(slot)
	if stack == null:
		return Outcome.refused(WHY_EMPTY)
	var value: int = placeable_in(inv, slot)
	if value == WorldData.PLACEABLE_NONE:
		return Outcome.refused(WHY_NOT_PLACEABLE)
	var why: String = place_refusal(data, feet, value, c, bodies, reserved_extra, others)
	if not why.is_empty():
		return Outcome.refused(why)
	var rect: Rect2i = place_rect_from(value, c, feet)
	var o: Outcome = Outcome.new()
	o.item = stack.id
	o.count = 1
	inv.remove(slot, 1)
	for y3: int in range(rect.position.y, rect.end.y):
		for x3: int in range(rect.position.x, rect.end.x):
			o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x3, y3), value))
	return o


## playtest (craft-2): why placeable `value` may not go down on target tile `c` for a player with feet `feet` ("" = it may): place's rules
## (see place) without taking anything from an inventory, for place itself and the build ghost (Main._show_build_ghost).
static func place_refusal(data: WorldData, feet: Vector2, value: int, c: Vector2i, bodies: Array[Vector2] = [],
		reserved_extra: Array[Vector2] = [], others: Array[Vector2] = []) -> String:
	if not data.in_bounds(c):
		return WHY_OUTSIDE
	if not in_reach(feet, c):
		return WHY_REACH
	var rect: Rect2i = place_rect_from(value, c, feet)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if not data.in_bounds(Vector2i(x, y)):
				return WHY_OUTSIDE
	if value == WorldData.PLACEABLE_CHEST and Config.CHEST_ONLY_IN_LIGHT and not Storage.place_ok(data, rect):
		return Storage.place_refusal(data, rect)  # M7a: the shared storage stands in the altar's light or the start village
	for y1: int in range(rect.position.y, rect.end.y):
		for x1: int in range(rect.position.x, rect.end.x):
			var tile_why: String = tile_refusal(data, Vector2i(x1, y1), rect.size != Vector2i.ONE)
			if not tile_why.is_empty():
				# A chest told to go outside the village would only be refused there: its place is the grass in between.
				return Storage.WHY_PAVED if tile_why == WHY_VILLAGE and value == WorldData.PLACEABLE_CHEST else tile_why
	if WorldData.placeable_blocks(value):
		for y2: int in range(rect.position.y, rect.end.y):
			for x2: int in range(rect.position.x, rect.end.x):
				if BossFight.pillar_ground(data, Vector2i(x2, y2)):
					return WHY_NOT_OPEN  # a pillar's rubble takes a torch, nothing that stands in the way: the pillar comes back
		var px: Rect2 = Rect2(Vector2(rect.position * Config.TILE), Vector2(rect.size * Config.TILE))
		var all: Array[Vector2] = bodies.duplicate()
		all.append_array(BossFight.feet_on(data))  # audit 2: nor on a living boss (its feet, its home)
		for b: Vector2 in all:
			if px.intersects(Movement.feet_box(b)):
				return WHY_BOSS_HOME if BossFight.empty_home(data, px) else WHY_BODY
		if px.intersects(Movement.feet_box(feet)):
			return WHY_SELF  # playtest (craft-2): only the placer's own feet: a step back does it
		var spots: Array[Vector2] = reserved_feet(data)
		spots.append_array(reserved_extra)
		for r: Vector2 in spots:
			if px.intersects(Movement.feet_box(r)):
				return WHY_RESERVED
		# M7b: nor wall a spot where players appear in (Building.seals, PROVISIONAL Config.BUILD_SEAL_REACH_TILES). M7-fix:
		# nor another player (`others`: their feet, as Building.refusal; PROVISIONAL README "M7-fix 다른 사람 가두기").
		var cells: Array[Vector2i] = []
		for y4: int in range(rect.position.y, rect.end.y):
			for x4: int in range(rect.position.x, rect.end.x):
				cells.append(Vector2i(x4, y4))
		var walkers: Array[Vector2] = spots.duplicate()
		walkers.append_array(others)
		walkers.append(feet)
		if Building.seals(data, cells, walkers):
			return Building.WHY_SEALS
		for y2: int in range(rect.position.y - 1, rect.end.y + 1):
			for x2: int in range(rect.position.x - 1, rect.end.x + 1):
				if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x2, y2)) == value:
					return WHY_TOO_CLOSE
	return ""


## Debug give: `count` of item `index` (GIVE_KIT = the debug kit) at `grade` (-1 = default).
static func give(inv: Inventory, index: int, count: int, grade: int) -> Outcome:
	var o: Outcome = Outcome.new()
	if index == GIVE_KIT:
		for entry: Array in ItemDB.debug_kit():
			var id: StringName = entry[0]
			var n: int = entry[1]
			var g: int = entry[2] if entry.size() > 2 else -1
			inv.add(id, n, g)
			o.count += n
		o.item = &"debug_kit"
		return o
	var item: StringName = ItemDB.id_at(index)
	if item.is_empty():
		return Outcome.refused(WHY_BAD_ITEM)
	if count < 1:
		return Outcome.refused(WHY_BAD_COUNT)
	var g2: int = ItemDB.normalize_grade(item, grade)
	o.item = item
	o.grade = g2
	o.count = count - inv.add(item, count, g2)
	if o.count == 0:
		return Outcome.refused(WHY_FULL)
	return o
