class_name Whence
extends RefCounted
## Where what a recipe is short of is to be had, for the player at a station (docs/design/gear.md 발굴 "모자란 것은 어디서 나나"): his recipe's card says it in
## place of "not enough" (InfoCard.of_recipe), in the words the material's own card has (NamesKo.whence). Never a way that is not open to him now: iron is
## the miner's to dig, the second dungeon opens with the altar's first raise, and the merchant may have sold what he had.

## As its own card says, from the merchant now, from him later, or down where no way leads yet.
enum By { ITSELF, MERCHANT, MERCHANT_LATER, SEALED }
## Of the second dungeon alone (the merchant has the silver once its saint is dead).
const DEEP: Array[StringName] = [&"ore_silver", Config.SAINT_RELIC]
const HUNTER: String = "archer"

var class_id: String = ""
var progress: WorldProgress = null
## The merchant's stock (null: he is not there) and the world's collection, which shortens how long it takes to come back.
var shop: Shop = null
var world: Collection = null
## A guest's machine has the stock and not the clock.
var clock_known: bool = true
## Another player of this game is the miner.
var digger: bool = false


## What he has to get first for `r`: of its inputs the first that is short, or what that is made of when there is too little of this (a bar's ore, a
## plank's log). Null: nothing is short, or no more than a piece to work on.
func needed(r: Crafting.Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> Crafting.Ingredient:
	chests = Crafting.stores(r, chests)  # as what may be made is counted (Crafting.refusal)
	for i: Crafting.Ingredient in Crafting.held_up_by(r, inv, chests):
		if i.stays:
			continue
		var one: Crafting.Ingredient = _his(i)
		for by: Crafting.Recipe in Crafting.recipes():
			if by.output != one.item or by.is_repair() or by.enchants() or by.inputs.size() != 1:
				continue
			var raw: Crafting.Ingredient = by.inputs[0]
			var times: int = ceili(float(i.count - Crafting.have_input(inv, i, chests)) / by.out_count)
			if Crafting.have_input(inv, raw, chests) < times * raw.count:
				return raw
		return one
	return null


## Of an input that several things do for, the one he gets by hunting: the archer's hides are fine ones, another's are not.
func _his(i: Crafting.Ingredient) -> Crafting.Ingredient:
	for id: StringName in [&"hide_fine", &"hide_worn"] as Array[StringName]:
		if i.others.size() > 0 and i.items().has(id) and (id == &"hide_fine") == (class_id == HUNTER):
			return Crafting.Ingredient.new(id, i.count, i.grade)
	return i


func by(id: StringName, inv: Inventory) -> By:
	if DEEP.has(id) and progress != null and progress.altar_tier < Config.ENTRANCE2_TIER:
		return By.SEALED
	var digs: bool = Mining.has_pick(inv) and (id != &"ore_iron" or Mining.is_miner(class_id))
	if not String(id).begins_with("ore_") or digs or shop == null or not Shop.sells_now(id, progress):
		return By.ITSELF
	if shop.left_of(id) > 0:
		return By.MERCHANT
	return By.ITSELF if digger else By.MERCHANT_LATER


## Minutes till the merchant has it again (-1: not known here).
func minutes() -> int:
	var ticks: int = shop.back_in(world) if shop != null and clock_known else -1
	return ceili(ticks / (60.0 * Config.NET_TICK_RATE)) if ticks >= 0 else -1


## The lines for `r`, the one to say first, then a shorter one for a card with less room: that the merchant has it (none: there is nothing to say).
## Not of a vow, paid for in coin: its card has its terms to tell, more of them where there are several players (CraftingPanel.card).
func says(r: Crafting.Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> PackedStringArray:
	var out: PackedStringArray = []
	var i: Crafting.Ingredient = needed(r, inv, chests) if r.vow.is_empty() else null
	if i == null:
		return out
	var how: By = by(i.item, inv)
	out.append(NamesKo.whence(i, how, minutes()))
	if how == By.ITSELF and shop != null and Shop.sells_now(i.item, progress) and shop.left_of(i.item) > 0:
		out.append(NamesKo.whence(i, By.MERCHANT, 0))
	return out
