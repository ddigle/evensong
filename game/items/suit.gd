class_name Suit
extends RefCounted
## docs/design/gear-late.md: the other set of gear, the weapon of his class and what is worn, that a player last put into a chest. A key in that chest's
## open window (Main.chest_suit) changes it whole for the one he has on. Each piece changes places with the one worn in its stead, in the very slot of
## the chest it lay in: nothing is made, lost or moved on, and the same key again puts all back as it was.
##
## This object is what is remembered: where the chest stands and, for each place of the body, which item lies in which of its slots. It is the player's
## own (the character file's "suit", CharacterSave) and holds no gear: the chest is everyone's, so a slot that has something else in it now is a
## place forgotten (standing), without a word. A place where nothing was worn is remembered with no item and an empty slot, so that the key undoes that too.

const WHY_NOTHING: String = "no set in the chest"
const WHY_FULL: String = Storage.WHY_FULL
## The meal's rule, for the same reason: gear is changed at home, not between two blows (Meal.foes_by: a foe near that is after somebody).
const WHY_FOES: String = "a foe is after someone at the chest"

## The places: the weapon, then Gear.PARTS in their order (the part's number + 1).
const WEAPON: int = 0
const WEAPON_NAME: StringName = &"weapon"
## A chest slot's bits in a request's word of slots (words).
const SLOT_BITS: int = 4

## Where the chest stands: the world (Main._vow_world), the map and its top left tile.
var world: String = ""
var map: int = 0
var cell: Vector2i = Vector2i.ZERO
## By place: the item that lies there (&"" = none, nothing was worn there), and the chest slot.
var ids: Dictionary[int, StringName] = {}
var slots: Dictionary[int, int] = {}


static func places() -> int:
	return Gear.PARTS.size() + 1


static func place_name(place: int) -> StringName:
	return WEAPON_NAME if place == WEAPON else Gear.PARTS[place - 1]


## The place item `id` is worn at by a player of `class_id`: a weapon of another class, a basic weapon, a tool and any other thing have none (-1).
static func place_of(id: StringName, class_id: String) -> int:
	if Gear.max_durability(id) <= 0:
		return -1
	if Gear.is_armor(id):
		return Gear.part_of(id) + 1 if Gear.part_of(id) >= 0 else -1
	return WEAPON if Gear.base(id) == Combat.class_weapon(class_id) else -1


## The slot of `inv` with the weapon that would be changed for `there` (-1: none): the one in hand, else the first of the hotbar, else of the bag. A broken
## one too. One of the very kind that lies there only if he has no other: of two silver swords and an iron one the iron goes back, whatever is in his hand.
static func weapon_slot(inv: Inventory, class_id: String, there: ItemStack = null) -> int:
	var alike: int = -1
	for i: int in [inv.selected] + range(inv.size()):
		var s: ItemStack = inv.stack_at(i)
		if s == null or place_of(s.id, class_id) != WEAPON:
			continue
		if there == null or s.id != there.id:
			return i
		if alike < 0:
			alike = i
	return alike


## What `inv` has at `place` (null: nothing).
static func worn(inv: Inventory, class_id: String, place: int) -> ItemStack:
	return inv.stack_at(weapon_slot(inv, class_id)) if place == WEAPON else inv.piece(place - 1)


func copy() -> Suit:
	var s: Suit = Suit.new()
	s.world = world
	s.map = map
	s.cell = cell
	s.ids = ids.duplicate()
	s.slots = slots.duplicate()
	return s


func is_empty() -> bool:
	return ids.is_empty()


func is_at(p_world: String, p_map: int, p_cell: Vector2i) -> bool:
	return not is_empty() and world == p_world and map == p_map and cell == p_cell


## A piece put into a chest by hand in a session, of which only the host can say where it went: his edits show it in a slot it did not lie in before.
class Stored:
	extends RefCounted
	var place: int = 0
	var piece: ItemStack = null
	var world: String = ""
	var map: int = 0
	var cell: Vector2i = Vector2i.ZERO
	var chest: WorldData.Chest = null
	var before: Array[ItemStack] = []
	## Ticks it is still looked for: a request that was refused or lost brings nothing.
	var left: int = Config.NET_SWAP_WAIT_TICKS

	## The slot it lies in (-1: not there yet).
	func slot() -> int:
		for i: int in chest.slots.size():
			if Storage.same_stack(chest.slots[i], piece) and not Storage.same_stack(before[i], piece):
				return i
		return -1


## Item `id` lies in slot `slot` of the chest at `p_cell` for `place`. In another chest than the last a new set begins: there is one, the last put away.
func remember(p_world: String, p_map: int, p_cell: Vector2i, place: int, id: StringName, slot: int) -> void:
	if not is_at(p_world, p_map, p_cell):
		ids.clear()
		slots.clear()
		world = p_world
		map = p_map
		cell = p_cell
	for other: int in ids.keys():
		if slots[other] == slot:
			forget(other)
	ids[place] = id
	slots[place] = slot


func forget(place: int) -> void:
	ids.erase(place)
	slots.erase(place)


## Whether `chest` still has what is remembered of `place`.
func stands(chest: WorldData.Chest, place: int) -> bool:
	if not ids.has(place) or slots[place] >= chest.slots.size():
		return false
	var there: ItemStack = chest.slots[slots[place]]
	return there == null if ids[place].is_empty() else there != null and there.id == ids[place]


## The pieces of the set that lie in `chest`, by place. Empty: there is no set to change into.
func pieces(chest: WorldData.Chest) -> Dictionary[int, ItemStack]:
	var out: Dictionary[int, ItemStack] = {}
	for place: int in places():
		if stands(chest, place) and not ids[place].is_empty():
			out[place] = chest.slots[slots[place]]
	return out


## Forgets the places `chest` has something else for, and slot `but`, where a piece has just been put. If nothing is left then but places where nothing was
## worn, it is no set: what is put away next would be changed together with them, and strip him.
func prune(chest: WorldData.Chest, but: int = -1) -> void:
	for place: int in ids.keys():
		if slots[place] == but or not stands(chest, place):
			forget(place)
	if ids.values().all(func(id: StringName) -> bool: return id.is_empty()):
		ids.clear()
		slots.clear()


## What is changed into next where two sorts of coat or more lie in `chest` besides the one he wears: the coats go round (by tier, then ItemDB's order, then the
## talent cut into them: _sort; two of a sort are one, the least worn; a bare one is none beside the same coat with a talent that works), each with the weapon and
## the hat that go with it, of those there and on him: an iron coat's are iron, any other's the best. What fits as well stays on him; of two that lie there the one
## he took off last (`last`: what he put away there, or null). Null: fewer coats, and `last` is all there is to change into, unless its own coat is gone and
## another lies there. For one who plays alone: here the whole chest is his. `plain`: an iron coat first, if he wears another.
static func in_turn(chest: WorldData.Chest, inv: Inventory, class_id: String, last: Suit = null, plain: bool = false) -> Suit:
	const COAT: int = Gear.PART_TOP + 1
	var on: ItemStack = worn(inv, class_id, COAT)
	var coats: Dictionary[int, int] = {}  # by sort: the slot of the least worn
	var cut: Array[int] = []  # the sorts with a talent or a rune stone that works, his own too
	if on != null and (Talents.working(on) != Talents.NONE or RuneStone.working(on) != RuneStone.NONE):
		cut.append(_sort(on))
	for i: int in chest.slots.size():
		var s: ItemStack = chest.slots[i]
		if s == null or place_of(s.id, class_id) != COAT or on != null and _sort(s) == _sort(on):
			continue
		if Talents.working(s) != Talents.NONE or RuneStone.working(s) != RuneStone.NONE:
			cut.append(_sort(s))
		if not coats.has(_sort(s)) or s.durability > chest.slots[coats[_sort(s)]].durability:
			coats[_sort(s)] = i
	for sort: int in cut:
		coats.erase(sort - sort % SORTS)
		if sort % SORTS >= OF_STONE:
			coats.erase(sort - sort % SORTS + sort % SORTS % OF_STONE)  # the same without the stone
	if coats.size() < 2 and (coats.is_empty() or last == null or last.stands(chest, COAT)):
		return null
	var order: Array[int] = coats.keys()
	order.sort()
	var next: int = order[0]
	if on != null and not (plain and Gear.tier(on.id) >= 2 and Gear.tier(chest.slots[coats[next]].id) < 2):
		for sort: int in order:
			if sort > _sort(on):
				next = sort
				break
	var out: Suit = Suit.new()
	out.ids[COAT] = chest.slots[coats[next]].id
	out.slots[COAT] = coats[next]
	var iron: bool = Gear.tier(out.ids[COAT]) < 2
	for place: int in places():
		if place == COAT:
			continue
		var best: int = _goes(worn(inv, class_id, place), iron)
		var lay: int = last.slots[place] if last != null and last.stands(chest, place) else -1
		for i: int in ([lay] if lay >= 0 else []) + range(chest.slots.size()):
			var s: ItemStack = chest.slots[i]
			if s != null and place_of(s.id, class_id) == place and _goes(s, iron) > best:
				best = _goes(s, iron)
				out.ids[place] = s.id
				out.slots[place] = i
	return out


## Coats of one sort are as good as each other: the same item with the same talent cut into it and the same rune stone. In the order they go round; a multiple of SORTS is a bare one.
const OF_STONE: int = Talents.LAST + 1
const SORTS: int = OF_STONE * (ItemStack.STONE_MAX + 1)


static func _sort(s: ItemStack) -> int:
	return (Gear.tier(s.id) * ItemDB.ids().size() + ItemDB.ids().find(s.id)) * SORTS + (s.rune if Talents.fits(s.id, s.rune) else Talents.NONE) \
		+ OF_STONE * (s.stone if RuneStone.fits(s.id, s.stone) else RuneStone.NONE)


## How well `s` goes with an iron coat, or with a better one: its tier first with iron (a vow may ask for nothing else), that it is whole first with any other.
static func _goes(s: ItemStack, iron: bool) -> int:
	if s == null:
		return -1
	return int(Gear.tier(s.id) < 2) * 2 + int(not s.broken()) if iron else int(not s.broken()) * 10 + Gear.tier(s.id)


## The places a change asks for, as a request has them (NetProtocol.Op.SUIT): a bit for each. 0: no set there.
func mask(chest: WorldData.Chest) -> int:
	var out: int = 0
	if not pieces(chest).is_empty():
		for place: int in ids:
			if stands(chest, place):
				out |= 1 << place
	return out


## And the chest slot of each of those, SLOT_BITS for each place; over them a bit for each whose slot is empty as he sees it (bare).
func words(asked: int) -> int:
	var out: int = 0
	for place: int in ids:
		if asked & (1 << place):
			out |= slots[place] << (place * SLOT_BITS)
			if ids[place].is_empty():
				out |= bare(place)
	return out


static func bare(place: int) -> int:
	return 1 << (places() * SLOT_BITS + place)


## What a change did (`why` empty), by place: the item that was worn (&"" = none), and the chest slots that changed.
class Changed:
	extends RefCounted
	var why: String = ""
	var off: Dictionary[int, StringName] = {}
	var edits: Array[EditLog.WorldEdit] = []

	func ok() -> bool:
		return why.is_empty()


## Changes the pieces `asked` names between `inv` and `chest`. A slot that is empty takes what is worn off; one with a thing for another place, and a place with
## nothing on either side, is passed over, and so is a slot that is not as he saw it (`where`: words): the piece he wanted is gone, or somebody's lies there.
## All or nothing in one case: a weapon to take and none to give for it needs a free slot of the bag.
static func change(chest: WorldData.Chest, inv: Inventory, class_id: String, asked: int, where: int) -> Changed:
	var out: Changed = Changed.new()
	var turns: Dictionary[int, int] = {}  # place -> chest slot
	for place: int in places():
		var slot: int = where >> (place * SLOT_BITS) & ((1 << SLOT_BITS) - 1)
		if not asked & (1 << place) or slot >= chest.slots.size() or turns.values().has(slot):
			continue
		var there: ItemStack = chest.slots[slot]
		if (there == null) != (where & bare(place) != 0):
			continue
		if there != null and place_of(there.id, class_id) == place or there == null and worn(inv, class_id, place) != null:
			turns[place] = slot
	if turns.is_empty():
		out.why = WHY_NOTHING
		return out
	var hold: int = weapon_slot(inv, class_id, chest.slots[turns[WEAPON]]) if turns.has(WEAPON) else -1
	if turns.has(WEAPON) and hold < 0:
		hold = inv.selected if inv.is_empty_slot(inv.selected) else inv.slots.find(null)
		if hold < 0:
			out.why = WHY_FULL
			return out
	for place: int in turns:
		var there: ItemStack = chest.slots[turns[place]]
		var mine: ItemStack = inv.slots[hold] if place == WEAPON else inv.piece(place - 1)
		if place == WEAPON:
			inv.slots[hold] = there
			if there != null:
				inv.seen[there.id] = true
			inv.changed.emit()
		else:
			inv.put_on(place - 1, there)
		chest.slots[turns[place]] = mine
		out.off[place] = mine.id if mine != null else &""
	return out


## Why player `p` cannot change now ("" = he can): the click's that puts armour on (Main.wear_slot, SessionHost._armor), and the foes.
static func refusal(p: Player) -> String:
	if not p.vitals.alive():
		return SessionHost.WHY_DOWN
	if p.carrying_altar:
		return AltarMove.WHY_CARRYING
	if p.to_sim().busy_next():
		return SessionHost.WHY_BUSY
	return WHY_FOES if p.meal.foes else ""


## A SUIT request (the host; offline Main changes with change): Storage.transfer's checks of the chest and the reach, then change, with an edit for each
## chest slot that changed.
static func change_at(data: WorldData, feet: Vector2, inv: Inventory, class_id: String, c: Vector2i, asked: int, where: int) -> Changed:
	var out: Changed = Changed.new()
	if data == null or not data.in_bounds(c) or data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_CHEST:
		out.why = Storage.WHY_NO_CHEST
		return out
	var rect: Rect2i = data.footprint_at(c)
	if not Storage.still_at(data, feet, rect):
		out.why = Storage.WHY_REACH
		return out
	var chest: WorldData.Chest = data.chest_at(rect.position)
	var before: Array[ItemStack] = Storage.copy_slots(chest)
	out = change(chest, inv, class_id, asked, where)
	out.edits = Storage.slot_edits(rect.position, before, chest)
	return out


## After a change: what was worn (`off`, by place) lies in the slots now.
func turned(off: Dictionary[int, StringName]) -> void:
	for place: int in off:
		if slots.has(place):
			ids[place] = off[place]
