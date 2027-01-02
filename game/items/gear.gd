class_name Gear
extends RefCounted
## M7a: tier-1 gear and durability (● gameplay-design §3.5 / §3.0 R11 "1티어는 누구나 모루에서", ● §2.6 R12 "장착 장비는
## 유지하되 내구도 손상"; every number and the rules below are PROVISIONAL, README "임시값" M7a). Pure functions on items,
## stacks and inventories, like items/crafting.gd, so offline Main and (M7c) the host share them.
##
## Tier-1 weapons (Config.GEAR_T1_BASE): each is a basic weapon made better. base() names the basic item it stands for:
## combat (Combat.attack_for, the hit frame), mining (a better pickaxe mines as the pickaxe does: mining power
## unchanged), harvesting (the tier-1 sickle harvests as the sickle) and the picture (the base weapon's action; ● R21: no
## new looks) all read the base. What differs: attack_damage() (Config.GEAR_T1_DAMAGE_PCT while not broken) and durability.
## Armour: a top (armor_t1) and a hat, each worn on its part (PARTS; Inventory.armor, Inventory.worn), put on with a click while it is
## selected (equip_refusal / equip); while worn and not broken each takes its Config.ARMOR_DEFENCE off every heretic knife
## hit (after_armor), all together at most Config.ARMOR_MAX_CUT_PCT of it.
## Durability (ItemStack.durability; only the tier-1 gear has it, Config.GEAR_DURABILITY): a weapon loses
## Config.GEAR_WEAR_PER_ATTACK on each attack it lands (wear_weapon: offline Main on the hit frame), each piece worn
## Config.GEAR_WEAR_PER_HIT on each knife hit it takes (Player.take_hit), and what the player had on when it went
## down (all it wore, the weapon in hand) Config.GEAR_DEATH_WEAR_PCT of its full durability on death (wear_on_death). At 0 it is broken: it works as its base item
## (Config.GEAR_BROKEN_UNUSABLE off) or not at all (on). Repair: an anvil recipe per item (Crafting, Config.GEAR_REPAIR_MATERIAL;
## M7-rf, the human's decision: anyone, Config.GEAR_REPAIR_COST_ANYONE of the material, the higher common cost).
## M11b: the rare armour (armor_rare): the same slot and rules, its own defence (Config.ARMOR_DEFENCE) and durability, repaired with
## Config.GEAR_REPAIR_RARE. The collection's all-classes benefit adds to the defence, also with no armour on (after_armor's `extra`).
## 2-3 (● gameplay-design §7 R79): the silver gear (tier 2): the same rules, its own damage (Config.GEAR_DAMAGE_PCT by item: a piece's `tier`
## does not say it, the rare armour is tier 2 too), defence and durability. Who wears the silver armour does not flinch from a corruption pool
## (steady).
## The hats (docs/design/gear.md 1): a part of the defence, and what their wearer does is not broken off (firm_hands, firm_against).

const WHY_NOT_ARMOR: String = "not armour"
const WHY_EMPTY: String = "empty slot"
const WHY_NO_ARMOR: String = "no armour worn"
const WHY_FULL: String = "inventory full"
const WHY_BROKEN: String = "broken"

## format-29 (docs/design/format.md): the parts a piece is worn on, in the order they are saved and sent, by their names in the character's
## file ("armor" is the top, Inventory.armor; the others are Inventory.worn's places). This build has tops and hats. A part's
## number is its place here (ItemDB.ItemDef.part, the ARMOR request's part to take off).
const PARTS: Array[StringName] = [&"armor", &"hat", &"gloves", &"bottom", &"shoes", &"cloak"]
const PART_TOP: int = 0
const PART_HAT: int = 1
const PART_GLOVES: int = 2
const PART_BOTTOM: int = 3
const PART_SHOES: int = 4
const PART_CLOAK: int = 5

## M7-fix: Config.GEAR_BROKEN_UNUSABLE as unusable() reads it (tests turn it on to check the host refuses a broken item's
## use, and put it back).
static var broken_unusable: bool = Config.GEAR_BROKEN_UNUSABLE
## M7-fix: Config.GEAR_REPAIR_AT_ANVIL as Crafting reads it (M7-rf: on by default, the human's decision; tests turn it off
## to check the refusal, and put it back).
static var repair_on: bool = Config.GEAR_REPAIR_AT_ANVIL
## PROVISIONAL (docs/design/gear.md, the anvil's hint; the number is not in the docs): see to_repair.
const REPAIR_WORTH_PCT: int = 50


## The basic item `item` stands for (a tier-1 or silver weapon's base weapon; any other item itself).
static func base(item: StringName) -> StringName:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def.base if def != null and not def.base.is_empty() else item


## The item, without its element, whose rows in Config's gear tables `item` goes by: itself, but a thief's blade the sword's (Config.THIEF_GEAR).
static func like(item: StringName) -> StringName:
	var plain: StringName = Element.plain(item)
	return Config.THIEF_GEAR.get(plain, plain)


## The item's tier (0 = the basic items; the tier-1 gear 1; the rare armour and the silver gear 2).
static func tier(item: StringName) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def.tier if def != null else 0


## Whether `item` has durability (its full value; 0 = none).
static func max_durability(item: StringName) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def.durability if def != null else 0


static func is_armor(item: StringName) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def != null and def.is_armor()


## format-29: the part armour `item` is worn on (PARTS' place; -1: no armour, or a part there is none of).
static func part_of(item: StringName) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def.part if def != null and def.is_armor() and def.part >= 0 and def.part < PARTS.size() else -1


## format-29: what the others see of what `inv` wears (a session's player info and the worn message carry it: sixteen bits, any value).
## The bits' meaning is gear's to give with its pieces; until then there is nothing to show.
static func look_of(_inv: Inventory) -> int:
	return 0


## format-29: why `stack` cannot be what is worn on part `part` ("" = it can; null: nothing is worn there): one piece of armour of that part.
static func worn_refusal(stack: ItemStack, part: int) -> String:
	if stack == null:
		return ""
	if not is_armor(stack.id) or stack.count != 1:
		return "%s holds %s, which is no armour" % [PARTS[part], stack.id]
	if part_of(stack.id) != part:
		return "%s holds %s, which is worn as %s" % [PARTS[part], stack.id, PARTS[part_of(stack.id)] if part_of(stack.id) >= 0 else "nothing"]
	return ""


## The damage an attack with `stack` (its item's base attack does `base_damage`) lands: a better weapon's Config.GEAR_DAMAGE_PCT of it while
## not broken (rounded down), else `base_damage`.
static func attack_damage(stack: ItemStack, base_damage: int) -> int:
	if stack == null or stack.broken():
		return base_damage
	var pct: int = Config.GEAR_DAMAGE_PCT.get(like(stack.id), 100)
	return base_damage * pct / 100


## What `inv` wears, the top first (PARTS' order); nothing for a part with nothing on.
static func wearing(inv: Inventory) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for part: int in (PARTS.size() if inv != null else 0):
		if inv.piece(part) != null:
			out.append(inv.piece(part))
	return out


## The piece worn with the least left of it, by its share (the top of two alike; null: nothing worn), of those `first` says yes to if any: the one the
## slot beside the hotbar shows (Hud.slot_piece).
static func frailest(inv: Inventory, first: Callable = Callable()) -> ItemStack:
	var least: ItemStack = null
	var on: Array[ItemStack] = wearing(inv)
	if first.is_valid() and on.any(first):
		on = on.filter(first)
	for s: ItemStack in on:
		if least == null or s.durability * least.max_durability() < least.durability * s.max_durability():
			least = s
	return least


## The defence of all that `inv` wears (a broken piece adds none).
static func defence(inv: Inventory) -> int:
	var d: int = 0
	for s: ItemStack in wearing(inv):
		d += defence_of(s)
	return d


## The piece of `inv`'s armour that is seen and heard to take its part of a blow (Feel.MAIL): the first that defends, the top before the hat. null: none does.
static func takes_blows(inv: Inventory) -> ItemStack:
	for s: ItemStack in wearing(inv):
		if defence_of(s) > 0:
			return s
	return null


## The defence armour `worn` gives (0 for none, or when it is broken).
static func defence_of(worn: ItemStack) -> int:
	if worn == null or worn.broken():
		return 0
	var d: int = Config.ARMOR_DEFENCE.get(Element.plain(worn.id), 0)
	return d


## 2-3 (● R79): whether who wears `inv`'s armour does not flinch from a corruption pool's pulse (Config.STEADY_ARMOR, not broken).
static func steady(inv: Inventory) -> bool:
	return inv != null and steady_piece(inv.armor)


## Whether armour `worn` is one of those (and not broken).
static func steady_piece(worn: ItemStack) -> bool:
	return worn != null and not worn.broken() and Config.STEADY_ARMOR.has(Element.plain(worn.id))


## Whether hat `worn` keeps what its wearer does with the hands from being broken off by a blow (Config.HATS_HANDS, not broken).
static func firm_hands(worn: ItemStack) -> bool:
	return worn != null and not worn.broken() and Config.HATS_HANDS.has(Element.plain(worn.id))


## Whether hat `worn` keeps whatever its wearer does from being broken off by what flies at him (Config.HATS_SHOT, not broken).
static func firm_shot(worn: ItemStack) -> bool:
	return worn != null and not worn.broken() and Config.HATS_SHOT.has(Element.plain(worn.id))


## Whether a hit that comes as `how` breaks off nothing of what the wearer of `inv` does (`hands`: something with the hands, Player.hands_busy).
static func firm_against(inv: Inventory, how: Element.Hit, hands: bool) -> bool:
	var hat: ItemStack = inv.piece(PART_HAT) if inv != null else null
	return hands and firm_hands(hat) or how == Element.Hit.SHOT and firm_shot(hat)


## Whether piece `worn` is one that holds against burning ground (Config.FIRE_ARMOR, not broken).
static func fire_piece(worn: ItemStack) -> bool:
	return worn != null and not worn.broken() and Config.FIRE_ARMOR.has(Element.plain(worn.id))


## Whether burning ground stops nothing of the wearer of `inv`: of who does something (`busy`, Player.busy) by his hat, of who walks by his coat.
static func stands_fire(inv: Inventory, busy: bool) -> bool:
	return inv != null and fire_piece(inv.piece(PART_HAT) if busy else inv.armor)


## The stamina a dash takes with `worn` on (● R116, Config.DASH_ARMOR; Config.DASH_STAMINA with none, another or a broken one).
static func dash_cost(worn: ItemStack) -> int:
	if worn == null or worn.broken():
		return Config.DASH_STAMINA
	var cost: int = Config.DASH_ARMOR.get(Element.plain(worn.id), Config.DASH_STAMINA)
	return cost


## A heretic's hit of `amount` on a player wearing `inv`'s armour: less the defence, at most Config.ARMOR_MAX_CUT_PCT of it
## (an unarmoured hit is unchanged). M11b: `extra` = defence the world adds (Collection.defence_bonus), with or without armour.
static func after_armor(amount: int, inv: Inventory, extra: int = 0) -> int:
	var d: int = defence(inv) + extra
	if d <= 0 or amount <= 0:
		return amount
	return amount - mini(d, amount * Config.ARMOR_MAX_CUT_PCT / 100)


## Takes `points` of durability off `stack` (none below 0; items without durability are untouched). Returns whether it
## broke now (R89: an element on it goes: it is its plain item from here).
static func wear(stack: ItemStack, points: int) -> bool:
	if stack == null or stack.max_durability() <= 0 or points <= 0 or stack.durability <= 0:
		return false
	stack.durability = maxi(stack.durability - points, 0)
	if stack.durability > 0:
		return false
	stack.id = Element.plain(stack.id)  # R89 (● gameplay-design §3.0, R91: an enchant lasts until the gear breaks): the element is gone with the break; repaired in time it stays
	return true


## The wear of one use of `stack`: a tempered one spends a use of that instead (Hammer), and every other one of a steady piece's costs nothing (RuneStone). A death's wear is not a use.
## Returns whether it broke now.
static func use_wear(stack: ItemStack, points: int) -> bool:
	if stack.tempered > 0 and stack.durability > 0:
		stack.tempered -= 1
		return false
	return not RuneStone.spares(stack) and wear(stack, points)


## Whether `inv` holds the very stack `piece` (what is worn too).
static func holds(inv: Inventory, piece: ItemStack) -> bool:
	return piece != null and (wearing(inv).has(piece) or inv.slots.has(piece))


## The uses the pieces `item` of `inv` do not wear for, together (ItemStack.tempered).
static func tempered_uses(inv: Inventory, item: StringName) -> int:
	var n: int = 0
	for s: ItemStack in all_of(inv):
		n += s.tempered if s != null and s.id == item else 0
	return n


## All of `inv`: its slots (a null for an empty one), then what is worn.
static func all_of(inv: Inventory) -> Array[ItemStack]:
	return inv.slots + wearing(inv)


## M7c: the stack an action played with `item` from hotbar slot `slot` of `inv` plays (null when the slot no longer holds
## that item): its tier-1 damage and its wear (offline Main._attack and the host's SessionHost._attack).
static func playing_stack(inv: Inventory, slot: int, item: StringName) -> ItemStack:
	var stack: ItemStack = inv.stack_at(slot)
	return stack if stack != null and stack.id == item else null


## A weapon's use wear: the stack in `slot` of `inv` (if it still holds `item`) loses Config.GEAR_WEAR_PER_ATTACK. Returns
## the stack worn (null = nothing wore: no durability, or the item left the slot).
static func wear_weapon(inv: Inventory, slot: int, item: StringName) -> ItemStack:
	var s: ItemStack = inv.stack_at(slot)
	if s == null or s.id != item or s.max_durability() <= 0:
		return null
	inv.broke += int(use_wear(s, Config.GEAR_WEAR_PER_ATTACK))
	inv.changed.emit()
	return s


## The wear of each piece worn for a hit it took (Config.GEAR_WEAR_PER_HIT). Returns whether any wore.
static func wear_armor(inv: Inventory) -> bool:
	var wore: bool = false
	for s: ItemStack in wearing(inv):
		if s.durability > 0:
			inv.broke += int(use_wear(s, Config.GEAR_WEAR_PER_HIT))
			wore = true
	if wore:
		inv.changed.emit()
	return wore


## What a player of `class_id` with `inv` has on now (what a death wears, ● §2.6 "장착 장비"): all it wears and the weapon or tool in hand. With
## anything else in hand (a torch, a potion, a broken piece) the weapon it fights with instead (_weapon_by): a change of slot at the last moment
## saves nothing.
static func in_use(inv: Inventory, class_id: String) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var hand: ItemStack = inv.stack_at(inv.selected)
	if hand == null or hand.durability <= 0 or is_armor(hand.id):
		hand = _weapon_by(inv, class_id)
	if hand != null:
		out.append(hand)
	out.append_array(wearing(inv))
	return out


## The weapon a player of `class_id` fights with, as Main.weapon_slot finds it (the hotbar's: its class's first, else the first), of those that
## can still wear: the basic weapon every class starts with does not stand in for a better one. None in the hotbar: the same in the bag, whose
## weapons the skills use too (put away it is no safer). Null: none.
static func _weapon_by(inv: Inventory, class_id: String) -> ItemStack:
	var own: StringName = Combat.class_weapon(class_id)
	for part: Array[ItemStack] in [inv.slots.slice(0, inv.hotbar_size), inv.slots.slice(inv.hotbar_size)] as Array[Array]:
		var first: ItemStack = null
		for s: ItemStack in part:
			if s == null or s.durability <= 0 or Combat.attack_for(s.id) == null:
				continue
			if base(s.id) == own:
				return s
			if first == null:
				first = s
		if first != null:
			return first
	return null


## The death wear (● §2.6 "장착 장비는 유지하되 내구도 손상"): each of `gear`, what the player had on when it went down (Player.down_gear), loses
## Config.GEAR_DEATH_WEAR_PCT of its full durability (rounded up) and stays where it is in `inv`; spares in the bag do not wear. Returns how
## many items wore.
static func wear_on_death(inv: Inventory, gear: Array[ItemStack]) -> int:
	var n: int = 0
	for s: ItemStack in gear:
		if s == null or s.max_durability() <= 0 or s.durability <= 0:
			continue
		inv.broke += int(wear(s, death_wear_points(s.id)))
		n += 1
	if n > 0:
		inv.changed.emit()
	return n


## The points one death takes off item `item` (Config.GEAR_DEATH_WEAR_PCT of its full durability, rounded up).
static func death_wear_points(item: StringName) -> int:
	return ceili(float(max_durability(item) * Config.GEAR_DEATH_WEAR_PCT) / 100.0)


## Whether `stack` may not be used now (broken while Config.GEAR_BROKEN_UNUSABLE).
static func unusable(stack: ItemStack) -> bool:
	return broken_unusable and stack != null and stack.broken()


## Why hotbar slot `slot` of `inv` cannot be put on ("" = it can): armour, in the hotbar.
## `bag`: any slot of the bag does (Main.wear_slot).
static func equip_refusal(inv: Inventory, slot: int, bag: bool = false) -> String:
	var s: ItemStack = inv.stack_at(slot)
	if slot < 0 or slot >= (inv.size() if bag else inv.hotbar_size) or s == null:
		return WHY_EMPTY
	if not is_armor(s.id):
		return WHY_NOT_ARMOR
	return ""


## Puts on the armour in `slot` (the piece worn before, if any, takes its place in that slot). Returns why not ("" = done).
## format-29: on the part it is worn on (part_of).
static func equip(inv: Inventory, slot: int, bag: bool = false) -> String:
	var why: String = equip_refusal(inv, slot, bag)
	if not why.is_empty():
		return why
	var s: ItemStack = inv.stack_at(slot)
	inv.slots[slot] = inv.put_on(part_of(s.id), s)  # the old piece (or nothing) where the new one was
	return ""


## Takes the worn armour off into the first empty slot. Returns why not ("" = done). format-29: `part`: the piece of that part (PARTS).
static func unequip(inv: Inventory, part: int = PART_TOP) -> String:
	if inv.piece(part) == null:
		return WHY_NO_ARMOR
	var to: int = inv.slots.find(null)
	if to < 0:
		return WHY_FULL
	inv.slots[to] = inv.put_on(part, null)
	return ""


## The most worn stack of `item` in `inv` (what is worn included; the lowest durability, then the first slot), or
## null when none of it is worn. Repair restores it. R89: with an element on it or not.
static func most_worn(inv: Inventory, item: StringName) -> ItemStack:
	var best: ItemStack = null
	for s: ItemStack in all_of(inv):
		if s != null and Element.plain(s.id) == item and s.worn() and (best == null or s.durability < best.durability):
			best = s
	return best


## Whether `item` is silver gear (with an element on it or not; the rare armour is not), or the third dungeon's, forged of it, which does all that the
## silver did: what silver mends.
static func is_silver(item: StringName) -> bool:
	return Config.GEAR_REPAIR_SILVER.has(like(item)) or Config.GEAR_REPAIR_HAT.get(Element.plain(item), &"") == &"ingot_silver" or is_third(item)


## Whether it is the third dungeon's (docs/design/gear-third.md).
static func is_third(item: StringName) -> bool:
	return Config.GEAR_REPAIR_THIRD.has(like(item))


## Whether a plain blow with `stack` puts out fire (Config.QUELL_PX): the third dungeon's weapon, not broken.
static func quells(stack: ItemStack) -> bool:
	return stack != null and not stack.broken() and is_third(stack.id) and part_of(stack.id) < 0


## Whether silver gear `item`, about to be made, is the first silver the holder of `inv` has (in the bag or on; what lies in a chest is not
## looked at, and nothing is kept of it: Main.craft_row's moment).
static func first_silver(inv: Inventory, item: StringName) -> bool:
	if inv == null or not is_silver(item):
		return false
	for s: ItemStack in all_of(inv):
		if s != null and is_silver(s.id):
			return false
	return true


## The same of the third dungeon's, for each part of him: its weapon, its top and its hat each do another thing about fire, and each is told of (NamesKo.third_does).
static func first_third(inv: Inventory, item: StringName) -> bool:
	return inv != null and is_third(item) and not all_of(inv).any(func(s: ItemStack) -> bool: return s != null and is_third(s.id) and part_of(s.id) == part_of(item))


## Whether making `item` has the moment of a first one (Main._first_made).
static func first_made(inv: Inventory, item: StringName) -> bool:
	return first_silver(inv, item) or first_third(inv, item)


## How many pieces of `inv` (what is worn included) are worth a repair (the prompt beside an anvil): at REPAIR_WORTH_PCT of their durability
## or under. A repair costs the same however little is gone, so a scratched one is not told of.
static func to_repair(inv: Inventory) -> int:
	return due(inv).size()


## Those pieces, the one with the least left of what it had first.
static func due(inv: Inventory) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if inv == null or not repair_on:
		return out
	for s: ItemStack in all_of(inv):
		if s != null and s.worn() and s.durability * 100 <= s.max_durability() * REPAIR_WORTH_PCT:
			var at: int = out.find_custom(func(o: ItemStack) -> bool: return s.durability * o.max_durability() < o.durability * s.max_durability())
			out.insert(at if at >= 0 else out.size(), s)
	return out


## The weapon of `class_id`'s own that lies broken in `inv` while no whole one that wears is there to go on with (spare: the first ones do no more than a
## broken one): the best of several. Null: none.
static func broken_weapon(inv: Inventory, class_id: String) -> ItemStack:
	var own: StringName = Combat.class_weapon(class_id)
	var best: ItemStack = null
	for s: ItemStack in inv.slots:
		if s == null or s.max_durability() <= 0 or base(s.id) != own:
			continue
		if not s.broken():
			return null
		if best == null or tier(s.id) > tier(best.id):
			best = s
	return best


## What `stack` would take the place of for the holder of `inv`, a player of `class_id` ("": not known): for an armour the piece worn on its part; for a weapon
## the one of its kind they fight with (_fights_with), with none the best of the others carried (damage, then what is left of it). Null: nothing
## does, or `stack` is that piece itself. The cards (InfoCard.compare) and the arrows (betters) both go by it.
static func rival(inv: Inventory, stack: ItemStack, class_id: String = "") -> ItemStack:
	if inv == null or stack == null:
		return null
	if is_armor(stack.id):
		var on: ItemStack = inv.piece(part_of(stack.id))
		return on if on != stack else null
	var kind: StringName = base(stack.id)
	if Combat.attack_for(kind) == null:
		return null
	var mine: ItemStack = _fights_with(inv, kind, class_id)
	if mine != null:
		return mine if mine != stack else null
	var best: ItemStack = null
	for s: ItemStack in inv.slots:
		if s == null or s == stack or base(s.id) != kind:
			continue
		if best == null or attack_damage(s, 100) > attack_damage(best, 100) \
				or attack_damage(s, 100) == attack_damage(best, 100) and s.durability > best.durability:
			best = s
	return best


## The weapon of `kind` the holder of `inv` fights with: the one in hand; with another thing in hand and `kind` their class's, the one X takes (the
## hotbar's first: Main.weapon_slot). Null: none. `but`: as if that one were not there.
static func _fights_with(inv: Inventory, kind: StringName, class_id: String, but: ItemStack = null) -> ItemStack:
	var hand: ItemStack = inv.stack_at(inv.selected)
	if hand != null and hand != but and base(hand.id) == kind:
		return hand
	if kind != Combat.class_weapon(class_id):
		return null
	for i: int in inv.hotbar_size:
		var s: ItemStack = inv.stack_at(i)
		if s != null and s != but and base(s.id) == kind:
			return s
	return null


## Whether `stack` would do more for a player of `class_id` than what they fight with or wear now (rival; a broken piece counts as it works): an
## armour (of two with one defence, that which does something of its own where the other does not: silver over iron), or a weapon of their class. No
## matter of durability left. With nothing to set it beside, anything that is not broken.
static func betters(inv: Inventory, stack: ItemStack, class_id: String) -> bool:
	if inv == null or stack == null:
		return false
	var mine: ItemStack = rival(inv, stack, class_id)
	if is_armor(stack.id):
		if inv.piece(part_of(stack.id)) == stack:
			return false
		return _outdoes(stack, mine)
	var kind: StringName = base(stack.id)
	if kind != Combat.class_weapon(class_id):
		return false
	if mine == null:
		return not stack.broken() and stack != _fights_with(inv, kind, class_id)
	return _outdoes(stack, mine)


## Whether a new `id`, an armour or a weapon, would do more than every piece of its part or kind that is in `inv`, worn or not (a broken one does nothing).
static func outdoes_all(inv: Inventory, id: StringName) -> bool:
	var made: ItemStack = ItemStack.new(id, 1, 0)
	return not all_of(inv).any(func(s: ItemStack) -> bool:
		return s != null and not s.broken() and is_armor(s.id) == is_armor(id) \
			and (part_of(s.id) == part_of(id) if is_armor(id) else base(s.id) == base(id)) and not _outdoes(made, s))


static func _outdoes(stack: ItemStack, mine: ItemStack) -> bool:
	if is_armor(stack.id):
		return defence_of(stack) > defence_of(mine) or defence_of(stack) == defence_of(mine) and has_trait(stack) and not has_trait(mine)
	return attack_damage(stack, 100) > attack_damage(mine, 100)


## What a player of `class_id` had on or fought with before `piece` came into `inv`: a new weapon may lie before the old one on the hotbar, and be the one X
## takes already.
static func before(inv: Inventory, piece: ItemStack, class_id: String) -> ItemStack:
	if is_armor(piece.id):
		return inv.piece(part_of(piece.id))
	return _fights_with(inv, base(piece.id), class_id, piece)


## Whether `piece`, fresh from the anvil, is to be put on or into the hand at once (Main._take_up): it does more for a player of `class_id` than what he had
## (before) and he loses nothing by it. What he has stays when it has an element or an inscription `piece` has not, and under a vow (`vow`: the one he fights
## under), which `piece` must not break either. A name it goes by is no reason: the better one goes by it too (Vow.names_it).
static func to_take_up(inv: Inventory, piece: ItemStack, class_id: String, vow: StringName = &"") -> bool:
	if Vow.breaks_worn(vow, class_id, piece) or Vow.breaks_carried(vow, class_id, piece) or not is_armor(piece.id) and base(piece.id) != Combat.class_weapon(class_id):
		return false
	var old: ItemStack = before(inv, piece, class_id)
	if old != null:
		return _outdoes(piece, old) and vow.is_empty() and dash_cost(piece) <= dash_cost(old) \
			and (Element.of(old.id).is_empty() or Element.of(old.id) == Element.of(piece.id)) and old.inscription() in [0, piece.inscription()]
	return is_armor(piece.id) or not inv.slots.any(func(s: ItemStack) -> bool:
		return s != null and s != piece and base(s.id) == base(piece.id) and not _outdoes(piece, s))


## The changes of place (a slot of the bag, one of the hotbar: Inventory.swap_with_hand, a session's SWAP) that bring weapon `piece` of `inv` to where the
## one he fights with is and that one into the bag; with none, to the hotbar's first empty slot. Empty: there is no room for it, or nothing to do.
static func hand_steps(inv: Inventory, piece: ItemStack, class_id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var from: int = inv.slots.find(piece)
	var old: ItemStack = before(inv, piece, class_id)
	var to: int = inv.slots.find(old) if old != null else inv.slots.find(null)
	if from < 0 or to < 0 or to >= inv.hotbar_size or old == null and from < inv.hotbar_size:
		return out
	if from >= inv.hotbar_size:
		out.append(Vector2i(from, to))
		return out
	var spare: int = inv.slots.find(null, inv.hotbar_size)  # both on the hotbar: by way of the bag, where the old one stays
	if spare >= 0:
		out.append(Vector2i(spare, from))
		out.append(Vector2i(spare, to))
	return out


## The best of what lies in `inv` to go on with now that piece `id` (with an element or not) broke in the hand or on the body of a player of `class_id`: the same
## weapon, or armour of the same part, that is not broken and wears at all (the first ones do no more than a broken one), and does not break `vow`, the one he
## fights under. Null: none, or what he has in hand or on is a whole one.
static func spare(inv: Inventory, id: StringName, class_id: String, vow: StringName = &"") -> ItemStack:
	var on: ItemStack = inv.piece(part_of(id)) if is_armor(id) else inv.stack_at(inv.selected)
	if _stands_in(on, id):
		return null
	var best: ItemStack = null
	for s: ItemStack in inv.slots:
		if not _stands_in(s, id) or Vow.breaks_carried(vow, class_id, s) or Vow.breaks_worn(vow, class_id, s):
			continue
		if best == null or _outdoes(s, best) or not _outdoes(best, s) and s.durability > best.durability:
			best = s
	return best


static func _stands_in(s: ItemStack, id: StringName) -> bool:
	if s == null or s.max_durability() <= 0 or s.broken():
		return false
	return part_of(s.id) == part_of(id) and (is_armor(id) or base(s.id) == base(id))


## Whether piece `worn` does something beside its defence now (a top: steady_piece, dash_cost; a hat: firm_hands).
static func has_trait(worn: ItemStack) -> bool:
	return steady_piece(worn) or dash_cost(worn) < Config.DASH_STAMINA or firm_hands(worn)


## The slots of `inv` with gear that betters what a player of `class_id` wears or fights with.
static func bettering(inv: Inventory, class_id: String) -> Array[int]:
	var out: Array[int] = []
	if inv != null:
		for i: int in inv.size():
			if betters(inv, inv.stack_at(i), class_id):
				out.append(i)
	return out


## Whether `better` takes the place of `worse`: the same weapon, or armour of the same part, of a higher tier. An element goes up with its player so
## (Crafting's moves), never to one as good: a worn-out piece would hand it to its like for ever (● R91: an enchant lasts until the gear breaks).
static func follows(better: StringName, worse: StringName) -> bool:
	var same: bool = part_of(better) == part_of(worse) if is_armor(better) else not is_armor(worse) and base(better) == base(worse)
	return same and tier(better) > tier(worse)


## R89: the piece of `ids` (a plain item and its elements but one) an enchant changes: the one in hand, else the worn one, else the first;
## a broken one only when there is no other (Crafting.refusal then says why not). `rune`: one that has this cut in already is passed over (Talents), and of
## what lies in the bag one with no talent comes first: nothing goes. `stone`: the same of a rune stone.
static func to_enchant(inv: Inventory, ids: Array[StringName], rune: int = 0, stone: int = RuneStone.NONE) -> ItemStack:
	var all: Array[ItemStack] = [inv.stack_at(inv.selected)]
	all.append_array(wearing(inv))
	if rune > 0:
		all.append_array(inv.slots.filter(func(s: ItemStack) -> bool: return s != null and not Talents.fits(s.id, s.rune)))
	if stone > RuneStone.NONE:
		all.append_array(inv.slots.filter(func(s: ItemStack) -> bool: return s != null and s.stone == RuneStone.NONE))
	all.append_array(inv.slots)
	var broken_one: ItemStack = null
	for s: ItemStack in all:
		if s == null or not ids.has(s.id) or rune > 0 and s.rune == rune or stone > RuneStone.NONE and s.stone == stone:
			continue
		if not s.broken():
			return s
		if broken_one == null:
			broken_one = s
	return broken_one


## Whether an enchant that takes one of `ids` has a choice to make: of two whole ones or more, worn or in the bag (`rune`, `stone`: as to_enchant's).
static func two_to_enchant(inv: Inventory, ids: Array[StringName], rune: int = 0, stone: int = RuneStone.NONE) -> bool:
	return (wearing(inv) + inv.slots).filter(func(s: ItemStack) -> bool:
		return s != null and ids.has(s.id) and not s.broken() and (rune == 0 or s.rune != rune) and (stone == RuneStone.NONE or s.stone != stone)).size() > 1


## What `inv` wears in one line for logs.
static func describe_worn(inv: Inventory) -> String:
	return "none" if wearing(inv).is_empty() else ", ".join(wearing(inv).map(describe))


## One line for logs: "<item> <left>/<full>".
static func describe(stack: ItemStack) -> String:
	if stack == null:
		return "none"
	return "%s %d/%d" % [stack.id, stack.durability, stack.max_durability()]
