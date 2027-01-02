class_name Brew
extends Hammer
## The alchemy table's own blow in time (docs/design/gear.md "젓기", ○): what was brewed glows in its pot as the anvil's metal does (Hammer), and a press while it is
## brightest stirs it. Of every Config.STIR_POTIONS potions stirred so, one herb they were brewed of is left. Nothing is ever lost by it: a press at any other
## moment makes one more, as it did, into the same pot (one_more), a pot left alone only cools, and what was stirred before stays counted.
## By potions and not by stirs, so that one stir of a whole batch is worth as much as one for each of them, and no more.

## What is in it: made since it was last stirred or went cold.
var potions: int = 1
## It was stirred, and a herb is left.
var left: bool = false


func _init(p_recipe: Crafting.Recipe) -> void:
	super(p_recipe, ItemStack.new(p_recipe.output, 1, p_recipe.out_grade))


## Whether `r` is brewed in a pot that can be stirred: of more than one herb, so that none is ever made for nothing.
static func simmers(r: Crafting.Recipe) -> bool:
	return r != null and r.station == Crafting.ALCHEMY and not r.is_repair() and r.inputs.size() == 1 and r.inputs[0].count > 1


func one_more() -> void:
	potions += 1
	ticks = 0


## Left alone it goes cold, and nothing is said of it.
func step() -> bool:
	if blow != Blow.NONE:
		return super()
	ticks += 1
	return ticks < Config.HAMMER_TICKS


## Whether a press now stirs it.
func bright() -> bool:
	return blow == Blow.NONE and judge(ticks) == Blow.HIT


## `potions` more of `r` were stirred in time after `stirred` of them: whether a herb is left of it, which is in `inv` then.
static func leaves(r: Crafting.Recipe, inv: Inventory, stirred: int, potions: int) -> bool:
	var herb: Crafting.Ingredient = r.inputs[0]
	if stirred + potions < Config.STIR_POTIONS or inv.room_for(herb.item, herb.grade) < 1:
		return false
	return inv.add(herb.item, 1, herb.grade) == 0


## How many count towards the next herb then. One is left at most of a stir, however many were in the pot; with no room for it, it waits for the next.
static func counted(stirred: int, potions: int, left: bool) -> int:
	return mini(stirred + potions - (Config.STIR_POTIONS if left else 0), Config.STIR_POTIONS - (1 if left else 0))
