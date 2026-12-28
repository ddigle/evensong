class_name Hammer
extends RefCounted
## The one more blow after a repair at the anvil (docs/design/gear.md "망치질", ○): the metal brightens, and a second press while it is brightest
## keeps the piece from wearing for its next Config.HAMMER_KEEPS uses (ItemStack.tempered). Missed or left alone the repair is what it was.
## Counted in physics ticks, no clock and no picture, so that a host can judge the same blow by the ticks between two requests (not built:
## offline only, Main.craft_row).

enum Blow { NONE, EARLY, HIT, LATE }

var recipe: Crafting.Recipe
var piece: ItemStack
var ticks: int = 0
## How it ended (NONE: still waiting) and how long ago (ticks).
var blow: Blow = Blow.NONE
var since: int = 0


func _init(p_recipe: Crafting.Recipe, p_piece: ItemStack) -> void:
	recipe = p_recipe
	piece = p_piece


## One tick on. Returns whether there is still something to see.
func step() -> bool:
	if blow != Blow.NONE:
		since += 1
		return since < Config.HAMMER_REST_TICKS
	ticks += 1
	if ticks >= Config.HAMMER_TICKS:
		blow = Blow.LATE  # left alone: over as a late press is, so the press just after it is not the next piece's repair
	return true


## What a press `t` ticks after the repair is (NONE: too soon to be meant, a double click).
static func judge(t: int) -> Blow:
	if t < Config.HAMMER_GRACE_TICKS:
		return Blow.NONE
	if t < Config.HAMMER_FROM_TICKS:
		return Blow.EARLY
	return Blow.HIT if t < Config.HAMMER_UNTIL_TICKS else Blow.LATE


## A press now. NONE: it does nothing (too soon, or the blow is done).
func strike() -> Blow:
	if blow != Blow.NONE:
		return Blow.NONE
	blow = judge(ticks)
	return blow


## How bright the metal is, 0..1: rising to the moment, full all through it, then fading.
func glow() -> float:
	if ticks < Config.HAMMER_FROM_TICKS:
		return 0.8 * ticks / Config.HAMMER_FROM_TICKS
	if ticks < Config.HAMMER_UNTIL_TICKS:
		return 1.0
	return 0.6 * maxf(Config.HAMMER_TICKS - ticks, 0.0) / (Config.HAMMER_TICKS - Config.HAMMER_UNTIL_TICKS)
