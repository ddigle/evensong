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
## IMPL: what a file may say: so many of one thing, so many things of one trip.
const MOST: int = 999
const ITEMS_MAX: int = 32
## A place that is none of the hotbar's.
const NO_SLOT: int = -1

## The trips, the last one first: item -> Vector2i(how many, its slot of the hotbar or NO_SLOT), in the bag's order. Names of a later build's items among them.
var trips: Array[Dictionary] = []


## What fill did: how many of which item came out, what he is short of still, and whether some stayed in the chest for want of room.
class Filled:
	extends RefCounted
	var items: Dictionary[StringName, int] = {}
	var short: Dictionary[StringName, int] = {}
	var full: bool = false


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


## What of it is not on him: item -> how many, every grade of it counted alike.
func short_of(inv: Inventory) -> Dictionary[StringName, int]:
	var want: Dictionary[StringName, int] = wanted()
	var out: Dictionary[StringName, int] = {}
	for id: StringName in want:
		if counts(id) and inv.count_of(id) < want[id]:
			out[id] = want[id] - inv.count_of(id)
	return out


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
					var n: int = _give(inv, s, done.short[id], slot_of(id))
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
	return done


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
