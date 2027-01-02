class_name Inventory
extends RefCounted
## One player's inventory (M2a, local: not sent over the network yet). Slots hold ItemStacks or
## null; the first `hotbar_size` slots are the hotbar (gameplay-design §1 ○: weapons and tools are
## switched on the hotbar, Q / E left / right). Sizes: Config.INVENTORY_SLOTS / HOTBAR_SLOTS
## (PROVISIONAL, not in the docs).
##
## Rules (IMPL):
## - add: fills stacks of the same item and grade first (slot order, so the hotbar first), then the
##   first empty slots; returns what did not fit. Ungraded items ignore the grade, graded ones default
##   to COMMON (ItemDB.normalize_grade).
## - split: moves part of a stack to the first empty slot; nothing happens when the inventory is full.
## - move: onto an empty slot moves, onto the same item and grade merges what fits, otherwise swaps.
## M7a: `armor` = the one armour slot (items/gear.gd: a click with armour selected puts it on, PROVISIONAL README "M7a
## 갑옷"). It is not one of `slots` (the death bag and crafting never see it; M7c: the inventory message carries it after
## the 24 slots).
## add_stack() puts a stack in as it is (its durability kept: the chest, taking armour off).

signal changed

var slots: Array[ItemStack] = []
var hotbar_size: int
## Selected hotbar slot (0..hotbar_size - 1).
var selected: int = 0
## M6a: every item id this inventory has ever been given (add(); any grade): recipes unlock on it
## (Crafting.unlocked, ○ gameplay-design §3.5). Kept when the items leave (it is knowledge). load_state() does not
## touch it: a session client marks what the host's inventories hold (SessionClient.take_inventory, M6b).
var seen: Dictionary[StringName, bool] = {}
## M13 review: every item id that came into this inventory since it entered its world (add, add_stack: picked up, crafted, bought, taken
## from a chest, given, armour taken off). The world's collection reads it ("item" rows, Collection.note_inventory: ● game-concept §4 "월드마다 독립",
## a new world = a new collection). Never saved and never filled from a character file (CharacterSave.Sheet.to_inventory) or the host's
## message (load_state): what a character carried in from another world does not count (`seen`, its knowledge, does: recipes).
var gained: Dictionary[StringName, bool] = {}
## Pieces of it that broke in use since this was last looked at (Gear's three wears). The session's host alone looks (BenchWork.broke): for the others to see. Kept nowhere.
var broke: int = 0
## M7a: the armour worn (null = none).
var armor: ItemStack = null
## format-29 (docs/design/format.md): what is worn on the five other parts (Gear.PARTS from PART_HAT on: hat, gloves, bottom, shoes, cloak;
## null = nothing there; piece, put_on). The hats go on the first (Config.HAT_OF); no item of this build is of one of the other four. The rules
## read all that is worn (Gear.wearing: defence, wear, repair, what a death wears), and the character's file, a joiner's sheet and the inventory
## message carry it.
var worn: Array[ItemStack] = [null, null, null, null, null]
## format-29: the hat is worn but not shown (the character's file "hide_hat", the sheet's and the inventory message's flags; set_hide_hat).
## Nothing draws a hat yet.
var hide_hat: bool = false


func _init(size: int = Config.INVENTORY_SLOTS, hotbar: int = Config.HOTBAR_SLOTS) -> void:
	slots.resize(maxi(size, 1))
	hotbar_size = clampi(hotbar, 1, slots.size())


func size() -> int:
	return slots.size()


## The stack in `slot`, or null (empty or out of range).
func stack_at(slot: int) -> ItemStack:
	if slot < 0 or slot >= slots.size():
		return null
	return slots[slot]


func is_empty_slot(slot: int) -> bool:
	return stack_at(slot) == null


func free_slots() -> int:
	var n: int = 0
	for s: ItemStack in slots:
		if s == null:
			n += 1
	return n


## How many of `id` at `grade` would still fit.
func room_for(id: StringName, grade: int = -1) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	if def == null:
		return 0
	var g: int = ItemDB.normalize_grade(id, grade)
	var n: int = 0
	for s: ItemStack in slots:
		if s == null:
			n += def.stack_max
		elif s.same_kind(id, g):
			n += s.room()
	return n


## Adds `count` of `id`; returns how many did not fit (unknown items: all of them).
func add(id: StringName, count: int, grade: int = -1) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	if def == null:
		return maxi(count, 0)
	if count <= 0:
		return 0
	var g: int = ItemDB.normalize_grade(id, grade)
	var left: int = count
	for s: ItemStack in slots:
		if left == 0:
			break
		if s != null and s.same_kind(id, g) and s.room() > 0:
			var n: int = mini(left, s.room())
			s.count += n
			left -= n
	for i: int in slots.size():
		if left == 0:
			break
		if slots[i] == null:
			var n: int = mini(left, def.stack_max)
			slots[i] = ItemStack.new(id, n, g)
			left -= n
	if left != count:
		seen[id] = true
		gained[id] = true
		changed.emit()
	return left


## M7a: adds a copy of `stack` keeping its durability (and grade; format-29: all that is a piece's own, ItemStack.part): onto stacks of the
## same item and grade first (items with durability never stack), then the first empty slots. Returns how many did not fit.
func add_stack(stack: ItemStack) -> int:
	if stack == null or stack.def() == null or stack.count <= 0:
		return 0 if stack == null else maxi(stack.count, 0)
	var left: int = stack.count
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
			slots[i] = stack.part(n2)
			left -= n2
	if left != stack.count:
		seen[stack.id] = true
		gained[stack.id] = true
		changed.emit()
	return left


## M7a: how many of `stack` (its item, grade and durability) would still fit.
func room_for_stack(stack: ItemStack) -> int:
	if stack == null or stack.def() == null:
		return 0
	if stack.max_durability() <= 0:
		return room_for(stack.id, stack.grade)
	return free_slots() * stack.max_count()


## M7a: puts armour `stack` on its own part (null: takes the top's off; the one there, if any, is returned; null = none). Emits changed.
func wear(stack: ItemStack) -> ItemStack:
	return put_on(Gear.part_of(stack.id) if stack != null else Gear.PART_TOP, stack)


## format-29: what is worn on part `part` (Gear.PARTS' place; null: nothing, or no such part).
func piece(part: int) -> ItemStack:
	if part == Gear.PART_TOP:
		return armor
	return worn[part - 1] if part >= 1 and part <= worn.size() else null


## format-29: puts `stack` on part `part` (the one there, if any, is returned; null = none; no such part: nothing happens, null). Whether
## it is a piece of that part is the caller's to know (Gear.worn_refusal). Emits changed.
func put_on(part: int, stack: ItemStack) -> ItemStack:
	if part < 0 or part > worn.size():
		return null
	var old: ItemStack = piece(part)
	if part == Gear.PART_TOP:
		armor = stack
	else:
		worn[part - 1] = stack
	if stack != null:
		seen[stack.id] = true
	changed.emit()
	return old


## R89: a stack here became item `id` (an enchant): had, like an added one. Emits changed.
func note_seen(id: StringName) -> void:
	seen[id] = true
	changed.emit()


## Item `id` was made here and goes into something else at once (Crafting.Tray): known and had, as if it had lain in a slot.
func note_made(id: StringName) -> void:
	seen[id] = true
	gained[id] = true


## M6a: whether item `id` was ever added (seen).
func has_seen(id: StringName) -> bool:
	return seen.has(id)


## Removes up to `count` from `slot`; returns how many were removed.
func remove(slot: int, count: int) -> int:
	var s: ItemStack = stack_at(slot)
	if s == null or count <= 0:
		return 0
	var n: int = mini(count, s.count)
	s.count -= n
	if s.count == 0:
		slots[slot] = null
	changed.emit()
	return n


## Moves `amount` (1 .. count - 1) of the stack in `slot` to the first empty slot. Returns that
## slot, or -1 (nothing changed: empty slot, bad amount, no empty slot).
func split(slot: int, amount: int) -> int:
	var s: ItemStack = stack_at(slot)
	if s == null or amount < 1 or amount >= s.count:
		return -1
	var to: int = slots.find(null)
	if to < 0:
		return -1
	s.count -= amount
	slots[to] = s.part(amount)  # all that is the stack's own (durability, inscription, tempered uses), not a new one's
	changed.emit()
	return to


## Splits off half (rounded down) of the stack in `slot`.
func split_half(slot: int) -> int:
	var s: ItemStack = stack_at(slot)
	return split(slot, s.count / 2) if s != null else -1


## Moves the stack in `from` onto `to` (see the class comment). False if nothing changed.
func move(from: int, to: int) -> bool:
	var a: ItemStack = stack_at(from)
	if a == null or from == to or to < 0 or to >= slots.size():
		return false
	var b: ItemStack = slots[to]
	if b == null:
		slots[to] = a
		slots[from] = null
	elif b.same_kind(a.id, a.grade):
		var n: int = mini(a.count, b.room())
		if n == 0:
			return false
		b.count += n
		a.count -= n
		if a.count == 0:
			slots[from] = null
	else:
		slots[to] = a
		slots[from] = b
	changed.emit()
	return true


## A click on bag slot `slot` (Main.click_slot): its stack and the one in hand change places. The same item first fills up the stack in hand
## (move); when that has no room they change places too (a new pickaxe for the broken one in hand). False if nothing changed.
## `hand` = the hotbar slot in hand when it was clicked (-1 = the one in hand now): a session's host runs it later (the SWAP request).
func swap_with_hand(slot: int, hand: int = -1) -> bool:
	hand = selected if hand < 0 else hand
	var there: ItemStack = stack_at(slot)
	if there == null:
		return move(hand, slot)
	if slot == hand:
		return false
	if not move(slot, hand):
		slots[slot] = slots[hand]
		slots[hand] = there
		changed.emit()
	return true


## Total count of `id` (any grade when `grade` is -1).
func count_of(id: StringName, grade: int = -1) -> int:
	var n: int = 0
	for s: ItemStack in slots:
		if s != null and s.id == id and (grade < 0 or s.grade == grade):
			n += s.count
	return n


## format-29: the hat shown or not (nothing else of it changes). Emits changed.
func set_hide_hat(hide: bool) -> void:
	hide_hat = hide
	changed.emit()


func clear() -> void:
	for i: int in slots.size():
		slots[i] = null
	armor = null
	worn.fill(null)
	changed.emit()


## Selects hotbar slot `slot` (ignored outside the hotbar).
func select(slot: int) -> void:
	if slot < 0 or slot >= hotbar_size or slot == selected:
		return
	selected = slot
	changed.emit()


## Moves the selection by `step` slots, wrapping around the hotbar (Q = -1, E = +1).
func select_offset(step: int) -> void:
	select(posmod(selected + step, hotbar_size))


func selected_stack() -> ItemStack:
	return stack_at(selected)


## Body action of the selected item (RigData anim), or -1.
func selected_action() -> int:
	var s: ItemStack = selected_stack()
	if s == null:
		return -1
	var d: ItemDB.ItemDef = s.def()
	return d.action if d != null else -1


## Takes every slot and the selection from elsewhere (a client: its inventory as the host sent it,
## M2b). Stacks are copied; slots beyond `stacks` become empty.
func load_state(stacks: Array[ItemStack], p_selected: int) -> void:
	for i: int in slots.size():
		var st: ItemStack = stacks[i] if i < stacks.size() else null
		slots[i] = st.copy() if st != null else null
	selected = clampi(p_selected, 0, hotbar_size - 1)
	changed.emit()


## One line per used slot, for logs and tests.
func describe() -> String:
	var parts: PackedStringArray = []
	for i: int in slots.size():
		if slots[i] != null:
			parts.append("%d:%s" % [i, str(slots[i])])
	return ", ".join(parts)
