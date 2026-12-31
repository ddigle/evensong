class_name Loadout
extends RefCounted
## What he takes along into a dungeon to use up there: how many of each potion, meal, torch and the like he had on him the last times he went down from
## the surface (went_down). At a chest with nothing more to put away, its key takes out of it and of those about it what he is short of that (fill;
## Main.chest_stow). Kept in the character file ("loadout", CharacterSave). docs/design/gear.md, ○. No node: tests call it directly.

## IMPL: what counts: what is drunk, eaten, thrown or poured, and the torch. Not raw meat: the hunt's, for the kitchen.
const KINDS: Array[ItemDB.Kind] = [ItemDB.Kind.POTION, ItemDB.Kind.CONSUMABLE, ItemDB.Kind.FOOD]
const TORCH: StringName = &"torch"
const RAW: Array[StringName] = [&"meat"]
## PROVISIONAL: he takes along the middle one of what he had of a thing on so many trips (of two the greater): neither one trip with a great deal nor one with
## nothing changes it.
const TRIPS: int = 3
## Why nothing comes out (Main.chest_stow).
const WHY_HAS: String = "as much on him as ever"
## Why a session's host gives nothing (fill_at): it is none of the things one takes along; no chest there has it.
const WHY_NOT_ALONG: String = "not a thing to take along"
const WHY_NONE: String = "none of it in the chests"
## IMPL: what a file may say: so many of one thing, so many things of one trip.
const MOST: int = 999
const ITEMS_MAX: int = 32
## A place that is none of the hotbar's.
const NO_SLOT: int = -1

## The trips, the last one first: item -> Vector2i(how many, its slot of the hotbar or NO_SLOT), in the bag's order. Names of a later build's items among them.
var trips: Array[Dictionary] = []


## What fill did: how many of which item came out, what he is short of still, and whether some stayed in the chest for want of room. For a session's host
## (fill_at): an edit for each chest slot that changed, and why nothing came out.
class Filled:
	extends RefCounted
	var items: Dictionary[StringName, int] = {}
	var short: Dictionary[StringName, int] = {}
	var full: bool = false
	var edits: Array[EditLog.WorldEdit] = []
	var why: String = ""


static func counts(id: StringName) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	return def != null and (KINDS.has(def.kind) and not RAW.has(id) or id == TORCH)


func copy() -> Loadout:
	var out: Loadout = Loadout.new()
	out.trips = trips.duplicate(true)
	return out


## He goes down with `inv` on him. With nothing of it: no trip to go by.
func went_down(inv: Inventory) -> void:
	var trip: Dictionary[StringName, Vector2i] = {}
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s == null or not counts(s.id):
			continue
		var had: Vector2i = trip.get(s.id, Vector2i(0, i if i < inv.hotbar_size else NO_SLOT))
		trip[s.id] = Vector2i(mini(had.x + s.count, MOST), had.y)
	if not trip.is_empty():
		trips.push_front(trip)
		trips.resize(mini(trips.size(), TRIPS))


## What he takes along: item -> how many, the last trip's things first.
func wanted() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for trip: Dictionary in trips:
		for id: StringName in trip:
			if out.has(id):
				continue
			var each: Array[int] = []
			for other: Dictionary in trips:
				var had: Vector2i = other.get(id, Vector2i.ZERO)
				each.append(had.x)
			each.sort()
			out[id] = each[each.size() / 2]
	return out


## The hotbar's slot `id` had on the last trip it was there, or NO_SLOT.
func slot_of(id: StringName) -> int:
	for trip: Dictionary in trips:
		var had: Vector2i = trip.get(id, Vector2i(0, NO_SLOT))
		if had.y != NO_SLOT:
			return had.y
	return NO_SLOT


## What of it is not on him, nor in `chests`: item -> how many, every grade of it counted alike.
func short_of(inv: Inventory, chests: Array[WorldData.Chest] = []) -> Dictionary[StringName, int]:
	var want: Dictionary[StringName, int] = wanted()
	var out: Dictionary[StringName, int] = {}
	for id: StringName in want:
		var has: int = inv.count_of(id)
		for chest: WorldData.Chest in chests:
			for s: ItemStack in chest.slots:
				has += s.count if s != null and s.id == id else 0
		if counts(id) and has < want[id]:
			out[id] = want[id] - has
	return out


## The healing potion he takes along as a rule, and not one of the kind on him (empty: he has some, or takes none): said before he goes down.
func out_of(inv: Inventory) -> StringName:
	if inv.slots.any(func(s: ItemStack) -> bool: return s != null and Potions.effect_of(s.id) == Potions.Effect.HEAL):
		return &""
	var want: Dictionary[StringName, int] = wanted()
	for id: StringName in want:
		if want[id] > 0 and Potions.effect_of(id) == Potions.Effect.HEAL:
			return id
	return &""


## Whether `chests` hold any of what he is short of that he has room for.
func can_fill(inv: Inventory, chests: Array[WorldData.Chest]) -> bool:
	for id: StringName in short_of(inv):
		for chest: WorldData.Chest in chests:
			if chest.slots.any(func(s: ItemStack) -> bool: return s != null and s.id == id and inv.room_for_stack(s) > 0):
				return true
	return false


## Takes what `inv` is short of out of `chests`: of each thing the grade he has on him first, then the better, the first chest first. What had a slot of the
## hotbar goes back into it while it is empty.
func fill(inv: Inventory, chests: Array[WorldData.Chest]) -> Filled:
	var done: Filled = Filled.new()
	done.short = short_of(inv)
	for id: StringName in done.short.keys():
		_take(inv, chests, id, slot_of(id), done)
	return done


## What fill would do, with nothing moved: a session's player asks its host for what this finds (Main.chest_stow).
func look(inv: Inventory, chests: Array[WorldData.Chest]) -> Filled:
	return fill(Storage.bag_twin(inv), Storage.twins(chests))


## A FILL request (the host): Storage.stow_at's checks of the chest and the reach, then so much of `id` out of it and those about it that `inv` holds `n`
## of it. How many he takes along is his to say; whether they lie there and he has room for them is not.
static func fill_at(data: WorldData, feet: Vector2, inv: Inventory, c: Vector2i, id: StringName, n: int, slot: int) -> Filled:
	var done: Filled = Filled.new()
	if data == null or not data.in_bounds(c) or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_CHEST:
		done.why = Storage.WHY_NO_CHEST
	elif not Storage.still_at(data, feet, data.footprint_at(c)):
		done.why = Storage.WHY_REACH
	elif not counts(id):
		done.why = WHY_NOT_ALONG
	elif inv.count_of(id) >= n:
		done.why = WHY_HAS
	if not done.why.is_empty():
		return done
	var chests: Array[WorldData.Chest] = Crafting.chests_about(data, data.footprint_at(c))
	var before: Array[Array] = []
	for chest: WorldData.Chest in chests:
		before.append(Storage.copy_slots(chest))
	done.short[id] = n - inv.count_of(id)
	_take(inv, chests, id, slot, done)
	if done.items.is_empty():
		done.why = Storage.WHY_FULL if done.full else WHY_NONE
	for i: int in chests.size():
		var was: Array[ItemStack] = before[i]
		var key: Vector2i = data.chests.find_key(chests[i])
		done.edits.append_array(Storage.slot_edits(key, was, chests[i]))
	return done


## What `done` says `inv` is short of `id`, out of `chests` as far as they have it, and into `done`.
static func _take(inv: Inventory, chests: Array[WorldData.Chest], id: StringName, slot: int, done: Filled) -> void:
	var has: int = -1
	for i: int in inv.size():
		if has < 0 and inv.stack_at(i) != null and inv.stack_at(i).id == id:
			has = inv.stack_at(i).grade
	var grades: Array[int] = [ItemDB.Grade.FINE, ItemDB.Grade.COMMON, ItemDB.Grade.NONE]
	if has >= 0:
		grades.erase(has)
		grades.push_front(has)
	for grade: int in grades:
		for chest: WorldData.Chest in chests:
			for k: int in chest.slots.size():
				var s: ItemStack = chest.slots[k]
				if s == null or not s.same_kind(id, grade) or not done.short.has(id):
					continue
				var n: int = _give(inv, s, done.short[id], slot)
				done.full = done.full or n < mini(s.count, done.short[id])
				if n == 0:
					continue
				done.items[id] = done.items.get(id, 0) + n
				done.short[id] -= n
				if done.short[id] == 0:
					done.short.erase(id)
				s.count -= n
				if s.count == 0:
					chest.slots[k] = null


## Up to `most` of `s` into `inv`, `slot` first while it is empty. Returns how many went in.
static func _give(inv: Inventory, s: ItemStack, most: int, slot: int) -> int:
	var n: int = mini(mini(most, s.count), inv.room_for_stack(s))
	if n <= 0:
		return 0
	var home: int = 0
	if slot >= 0 and slot < inv.hotbar_size and inv.is_empty_slot(slot):
		home = mini(n, s.max_count())
		inv.slots[slot] = Storage.moved(s, home)
		inv.note_seen(s.id)
		inv.changed.emit()
	return n - (inv.add_stack(Storage.moved(s, n - home)) if n > home else 0)
