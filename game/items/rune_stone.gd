class_name RuneStone
extends RefCounted
## docs/design/gear.md "룬" (● R116: a rune stone is a thing of its own, anyone sets it; ● 2027-01-02: till the rune master is here, who alone makes them, the
## merchant sells them dear and one at a time): set into a piece of the better gear at the anvil (Crafting.Recipe.stone). It is the piece's own from then on
## (ItemStack.stone, which the bag, the chest and the files carry), beside an elite's talent and an element: it stays through a break, does nothing while the
## piece is broken, and another stone takes its place. No damage and no defence, and nothing on a boss.

## What ItemStack.stone says. The files carry these numbers: append only, ItemStack.STONE_MAX at most.
enum { NONE, STEADY }
const ITEMS: Array[StringName] = [&"", &"rune_steady"]


## Whether `stone` may be in `item` and has a rule: what wears, from silver and the rare armour up.
static func fits(item: StringName, stone: int) -> bool:
	return stone > NONE and stone < ITEMS.size() and Gear.tier(item) >= Config.STONE_TIER and Gear.max_durability(item) > 0


## The one that works in `stack` now (NONE while it is broken).
static func working(stack: ItemStack) -> int:
	return stack.stone if stack != null and not stack.broken() and fits(stack.id, stack.stone) else NONE


## STEADY: whether this use of `stack` goes by without wearing it, which every other one does (ItemStack.spared; the first after a game is loaded does).
static func spares(stack: ItemStack) -> bool:
	stack.spared = working(stack) == STEADY and not stack.spared
	return stack.spared
