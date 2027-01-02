class_name Storage
extends RefCounted
## M7a: the shared storage chest (○ gameplay-design §5 "공유 창고: 제단 옆. 개인 인벤토리는 각자"; PROVISIONAL README "임시값"
## M7a 공유 창고). Pure functions on WorldData + Inventory, like items/world_items.gd.
##
## The chest is a placeable (WorldData.PLACEABLE_CHEST, Config.CHEST_FOOTPRINT, it blocks) put down like the alchemy table
## (WorldItems.place: open floor, nobody's feet, not where players appear, not touching another chest) and, with
## Config.CHEST_ONLY_IN_LIGHT, only with its whole footprint inside the altar's light (in_light: the field rule) or inside the start
## village (place_ok). It stays where it is when the altar moves; nothing takes it away again (like the stations). Its contents are the map's
## (WorldData.chests by footprint), Config.CHEST_SLOTS slots, stacks keeping their durability.
## F aimed at a chest tile in reach opens it (Main: the chest panel next to the inventory); while open the player stands.
## A click on an inventory slot stores that stack, a click on a chest slot takes it (store / take): onto stacks of the
## same item and grade first (items with durability never stack), then the first empty slots; what does not fit stays
## where it was (a partial move); nothing fits = refused, nothing changes. Walking away is impossible while it is open;
## going down, another map or the chest gone closes it (still_at).

const WHY_NO_CHEST: String = "no chest there"
const WHY_LIGHT: String = "outside the light"
## loop 12-23: the same with a start village on the map (its free grass takes a chest too), and a chest on the village's own ground.
const WHY_HOME: String = "outside the light and the village"
const WHY_PAVED: String = "a village path or house"
const WHY_CHEST_FULL: String = "chest full"
const WHY_FULL: String = "inventory full"
const WHY_EMPTY: String = "empty slot"
const WHY_NOTHING_ALIKE: String = "nothing alike in the bag"
const WHY_ALIKE_FULL: String = "chests with its like full"
const WHY_LEFT: String = "what is alike is to stay"
const WHY_ON_BAR: String = "what is alike lies on the hotbar"
const WHY_STAYS_ANYWAY: String = "never put away at once"
const WHY_REACH: String = "out of reach"


## What a move did: how many of which item went over (0 = refused, `why` says why). M7c: the chest slot edits it made
## (transfer(): the host sends them to the map).
class Moved:
	extends RefCounted
	var why: String = ""
	var item: StringName = &""
	var count: int = 0
	var left: int = 0
	var edits: Array[EditLog.WorldEdit] = []

	func ok() -> bool:
		return why.is_empty()


## Whether footprint `rect` lies wholly in the altar's light on `data` (every tile's four corners in the safe zone,
## Farming.in_light; no altar = no light).
static func in_light(data: WorldData, rect: Rect2i) -> bool:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if not Farming.in_light(data, Vector2i(x, y)):
				return false
	return true


## Where a chest may go (Config.CHEST_ONLY_IN_LIGHT): footprint `rect` wholly in the light, or wholly inside the start village (its paths
## and plaza take nothing all the same: WorldItems.place needs empty tiles).
static func place_ok(data: WorldData, rect: Rect2i) -> bool:
	return in_light(data, rect) or (Village.present(data) and Village.rect(data).encloses(rect))


## Why a chest may not go down on `rect` by that rule ("" = it may).
static func place_refusal(data: WorldData, rect: Rect2i) -> String:
	if place_ok(data, rect):
		return ""
	return WHY_HOME if Village.present(data) else WHY_LIGHT


## The chest footprint F on tile `c` opens for feet at `feet` (an empty rect when `c` is no chest tile or not in reach).
static func chest_for(data: WorldData, feet: Vector2, c: Vector2i) -> Rect2i:
	if data == null or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_CHEST:
		return Rect2i()
	if not WorldItems.in_reach(feet, c):
		return Rect2i()
	return data.footprint_at(c)


## Whether the chest on footprint `rect` is still there and feet `feet` within Config.STATION_REACH_TILES of it.
static func still_at(data: WorldData, feet: Vector2, rect: Rect2i) -> bool:
	if data == null or not rect.has_area() or data.get_value(WorldData.Layer.PLACEABLE, rect.position) != WorldData.PLACEABLE_CHEST:
		return false
	if data.footprint_at(rect.position) != rect:
		return false
	return Crafting.tiles_to(Aim.feet_cell(feet), rect) <= Config.STATION_REACH_TILES


## How many of `stack` fit into `slots` (same item and grade stacks with room, then empty slots).
static func room_in(slots: Array[ItemStack], stack: ItemStack) -> int:
	if stack == null or stack.def() == null:
		return 0
	var n: int = 0
	for s: ItemStack in slots:
		if s == null:
			n += stack.max_count()
		elif stack.max_durability() <= 0 and s.same_kind(stack.id, stack.grade):
			n += s.room()
	return n


## `n` of `stack` as the stack a move into or out of a chest makes: all that is the piece's own (ItemStack.part: grade, durability,
## inscription, tempered uses). format-29 (고른 것 3, gear.md "망치질"): a chest's cell has the room, so the uses a hammer gave stay with the
## piece through a chest as through the bag and a save (before, a chest made the stack anew and they were gone).
static func moved(stack: ItemStack, n: int) -> ItemStack:
	return stack.part(n)


## Puts `count` of `stack` into `slots` (merging first, durability kept). Returns how many went in.
static func put_in(slots: Array[ItemStack], stack: ItemStack, count: int) -> int:
	var left: int = count
	if stack.max_durability() <= 0:
		for s: ItemStack in slots:
			if left == 0:
				break
			if s != null and s.same_kind(stack.id, stack.grade) and s.room() > 0:
				var n: int = mini(left, s.room())
				s.count += n
				left -= n
	for i: int in slots.size():
		if left == 0:
			break
		if slots[i] == null:
			var n2: int = mini(left, stack.max_count())
			slots[i] = moved(stack, n2)
			left -= n2
	return count - left


## Stores inventory slot `slot` of `inv` in `chest` (as much as fits; the rest stays in the slot).
## R83 (together-8): `half` moves half the stack (rounded up) at most.
static func store(chest: WorldData.Chest, inv: Inventory, slot: int, half: bool = false) -> Moved:
	var m: Moved = Moved.new()
	if chest == null:
		m.why = WHY_NO_CHEST
		return m
	var s: ItemStack = inv.stack_at(slot)
	if s == null:
		m.why = WHY_EMPTY
		return m
	var n: int = mini(half_of(s.count) if half else s.count, room_in(chest.slots, s))
	if n < 1:
		m.why = WHY_CHEST_FULL
		return m
	put_in(chest.slots, s, n)
	m.item = s.id
	m.count = n
	m.left = s.count - n
	inv.remove(slot, n)
	return m


## M7c: a CHEST request (the host; offline Main moves with store / take): the chest with a tile at `c` on `data` (no chest
## there: WHY_NO_CHEST), feet `feet` at it (still_at: within Config.STATION_REACH_TILES of its footprint, the rule that
## keeps its panel open; else WHY_REACH), then store inventory slot `slot` of `inv` (`take` false) or take chest slot `slot`
## (`take` true). The chest changes in place and the outcome carries one chest slot edit per slot that changed (absolute:
## applying them again changes nothing), for the map's log and its players.
static func transfer(data: WorldData, feet: Vector2, inv: Inventory, c: Vector2i, take_it: bool, slot: int, half: bool = false) -> Moved:
	var m: Moved = Moved.new()
	if data == null or not data.in_bounds(c) or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_CHEST:
		m.why = WHY_NO_CHEST
		return m
	var rect: Rect2i = data.footprint_at(c)
	if not still_at(data, feet, rect):
		m.why = WHY_REACH
		return m
	var chest: WorldData.Chest = data.chest_at(rect.position)
	var before: Array[ItemStack] = copy_slots(chest)
	m = take(chest, inv, slot, half) if take_it else store(chest, inv, slot, half)
	if m.ok():
		m.edits = slot_edits(rect.position, before, chest)
	return m


## R83: half of a stack of `count`, rounded up (a stack of one moves whole).
static func half_of(count: int) -> int:
	return (count + 1) / 2


## M7c: a copy of `chest`'s slots.
static func copy_slots(chest: WorldData.Chest) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for st: ItemStack in chest.slots:
		out.append(st.copy() if st != null else null)
	return out


## M7c: the chest slot edits (EditLog.WorldEdit.chest_slot) that turn slots `before` into `chest`'s slots now, in slot order.
static func slot_edits(key: Vector2i, before: Array[ItemStack], chest: WorldData.Chest) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for i: int in chest.slots.size():
		var was: ItemStack = before[i] if i < before.size() else null
		if not same_stack(was, chest.slots[i]):
			out.append(EditLog.WorldEdit.chest_slot(key, i, chest.slots[i]))
	return out


## M7c: both empty, or the same item, count, grade and durability (format-29: inscription and tempered uses).
static func same_stack(a: ItemStack, b: ItemStack) -> bool:
	if a == null or b == null:
		return a == b
	return a.id == b.id and a.count == b.count and a.grade == b.grade and a.durability == b.durability \
		and a.rune == b.rune and a.element2 == b.element2 and a.stone == b.stone and a.tempered == b.tempered


## IMPL (stow): the kinds of item it puts away. Not tools, gear, potions, food, money or relics: those are carried to be used.
const STOWED: Array[ItemDB.Kind] = [ItemDB.Kind.MATERIAL, ItemDB.Kind.GATHERABLE, ItemDB.Kind.SEED, ItemDB.Kind.BUILD]


## Whether stow puts stack `s` away where it finds its like: what a player may say is to stay (ChestPanel.stays).
static func stowable(s: ItemStack) -> bool:
	return s != null and s.max_durability() <= 0 and STOWED.has(s.def().kind)


## What stow did: how many of which item went over, in the bag's order, whether any went into another chest than the first, whether some
## stayed for want of room, and whether some with its like in a chest was left because it is to stay.
class Stowed:
	extends RefCounted
	var items: Dictionary[StringName, int] = {}
	var beside: bool = false
	var full: bool = false
	var left: bool = false
	## In a session (stow_at): why nothing was looked at ("" = it was), and the chest slot edits of what went over.
	var why: String = ""
	var edits: Array[EditLog.WorldEdit] = []


## IMPL (stow_mask, stow's `only`): every slot past the hotbar.
const EVERY_SLOT: int = 0xFFFF


## Puts every stack of `inv` past the hotbar that is of a STOWED kind into those of `chests` that already hold the same item, the first of them
## first (Crafting.chests_about); what fits in none of them stays where it is. Nothing starts a new sort in a chest (docs/design/gear.md, ○). An item named in `stays` stays,
## every stack and grade of it; so does what lies in a slot `only` has no bit for (bit 0: the first slot past the hotbar).
static func stow(inv: Inventory, chests: Array[WorldData.Chest], stays: Array[StringName] = [], only: int = EVERY_SLOT) -> Stowed:
	var done: Stowed = Stowed.new()
	var short: bool = false
	for slot: int in range(inv.hotbar_size, inv.size()):
		var s: ItemStack = inv.stack_at(slot)
		if not stowable(s) or only & (1 << (slot - inv.hotbar_size)) == 0:
			continue
		for chest: WorldData.Chest in chests:
			if not chest.slots.any(func(o: ItemStack) -> bool: return o != null and o.id == s.id):
				continue
			if stays.has(s.id):
				done.left = true
				break
			var n: int = put_in(chest.slots, s, s.count)
			done.full = n < s.count  # the next that holds it may take the rest
			if n > 0:
				done.items[s.id] = done.items.get(s.id, 0) + n
				inv.remove(slot, n)
				done.beside = done.beside or chest != chests[0]
			if not done.full:
				break
		short = short or done.full
		done.full = false
	done.full = short
	return done


## Whether the hotbar holds something with its like in one of `chests`: stow leaves it there.
static func alike_on_bar(inv: Inventory, chests: Array[WorldData.Chest]) -> bool:
	return range(inv.hotbar_size).any(func(i: int) -> bool:
		var s: ItemStack = inv.stack_at(i)
		return stowable(s) and chests.any(func(c: WorldData.Chest) -> bool: return c.slots.any(func(o: ItemStack) -> bool: return o != null and o.id == s.id)))


## The slots a session's host is asked to put away (NetProtocol.Op.STOW; stow's `only`): those with something that goes and is not in `stays`. What is
## to stay is thus never named to the host, and a thing that came into an empty slot meanwhile is not asked for.
static func stow_mask(inv: Inventory, stays: Array[StringName]) -> int:
	var out: int = 0
	for slot: int in range(inv.hotbar_size, inv.size()):
		var s: ItemStack = inv.stack_at(slot)
		if stowable(s) and not stays.has(s.id):
			out |= 1 << (slot - inv.hotbar_size)
	return out


## What stow would do, with nothing moved: a session's guest says from it why nothing goes, without asking the host.
static func stow_look(inv: Inventory, chests: Array[WorldData.Chest], stays: Array[StringName]) -> Stowed:
	return stow(bag_twin(inv), twins(chests), stays)


## A bag and chests that hold the same, to try something out on.
static func bag_twin(inv: Inventory) -> Inventory:
	var bag: Inventory = Inventory.new(inv.size(), inv.hotbar_size)
	for i: int in inv.size():
		bag.slots[i] = inv.slots[i].copy() if inv.slots[i] != null else null
	return bag


static func twins(chests: Array[WorldData.Chest]) -> Array[WorldData.Chest]:
	var there: Array[WorldData.Chest] = []
	for c: WorldData.Chest in chests:
		var twin: WorldData.Chest = WorldData.Chest.new(c.slots.size())
		twin.slots = copy_slots(c)
		there.append(twin)
	return there


## A STOW request (the host): transfer's checks of the chest and the reach, then stow of the slots `only` names into that chest and those about it
## (Crafting.chests_about), with an edit for each chest slot that changed. Nothing moved: `items` is empty.
static func stow_at(data: WorldData, feet: Vector2, inv: Inventory, c: Vector2i, only: int) -> Stowed:
	var none: Stowed = Stowed.new()
	if data == null or not data.in_bounds(c) or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_CHEST:
		none.why = WHY_NO_CHEST
		return none
	var rect: Rect2i = data.footprint_at(c)
	if not still_at(data, feet, rect):
		none.why = WHY_REACH
		return none
	var chests: Array[WorldData.Chest] = Crafting.chests_about(data, rect)
	var before: Array[Array] = []
	for chest: WorldData.Chest in chests:
		before.append(copy_slots(chest))
	var m: Stowed = stow(inv, chests, [], only)
	for i: int in chests.size():
		var was: Array[ItemStack] = before[i]
		var key: Vector2i = data.chests.find_key(chests[i])
		m.edits.append_array(slot_edits(key, was, chests[i]))
	return m


## The `n` items `chest` holds most of, every stack and grade of one together, the most first (as many: in the order they lie). None
## of a chest not there (null). What does for `needs` (Crafting.short_of: the kept recipe's) comes before the most, with how much of it does: one
## item for each need in their order, then the others that do.
static func most_of(chest: WorldData.Chest, n: int, needs: Array[Crafting.Ingredient] = []) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	if chest == null:
		return out
	var does: Array[Dictionary] = []
	for i: Crafting.Ingredient in needs:
		does.append(_counted(chest, [i] as Array[Crafting.Ingredient]))
	for one_each: bool in [true, false]:
		for counts: Dictionary[StringName, int] in does:
			if not one_each or not counts.keys().any(func(id: StringName) -> bool: return out.has(id)):
				_add_most(out, counts, mini(n, out.size() + 1) if one_each else n)
	_add_most(out, _counted(chest), n)
	return out


## How much of each item `chest` holds, in the order they lie; with `needs`, of what does for one of them.
static func _counted(chest: WorldData.Chest, needs: Array[Crafting.Ingredient] = []) -> Dictionary[StringName, int]:
	var all: Dictionary[StringName, int] = {}
	for s: ItemStack in chest.slots:
		if s != null and (needs.is_empty() or Crafting.does_any(s, needs, true)):
			all[s.id] = all.get(s.id, 0) + s.count
	return all


## The most of `counts` not in `out` yet, till that has `n`.
static func _add_most(out: Dictionary[StringName, int], counts: Dictionary[StringName, int], n: int) -> void:
	var lie: Array[StringName] = counts.keys()
	var ids: Array[StringName] = lie.duplicate()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return counts[a] > counts[b] or (counts[a] == counts[b] and lie.find(a) < lie.find(b)))
	for id: StringName in ids:
		if out.size() < n and not out.has(id):
			out[id] = counts[id]


## Takes chest slot `chest_slot` of `chest` into `inv` (as much as fits; the rest stays in the chest).
## R83: `half` as store's.
static func take(chest: WorldData.Chest, inv: Inventory, chest_slot: int, half: bool = false) -> Moved:
	var m: Moved = Moved.new()
	if chest == null:
		m.why = WHY_NO_CHEST
		return m
	var s: ItemStack = chest.slots[chest_slot] if chest_slot >= 0 and chest_slot < chest.slots.size() else null
	if s == null:
		m.why = WHY_EMPTY
		return m
	var n: int = mini(half_of(s.count) if half else s.count, inv.room_for_stack(s))
	if n < 1:
		m.why = WHY_FULL
		return m
	var part: ItemStack = moved(s, n)
	var left: int = inv.add_stack(part)
	assert(left == 0, "room_for_stack checked the room")
	m.item = s.id
	m.count = n
	s.count -= n
	m.left = s.count
	if s.count == 0:
		chest.slots[chest_slot] = null
	return m
