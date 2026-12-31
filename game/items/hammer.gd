class_name Hammer
extends RefCounted
## The one more blow on a piece of gear mended or made at the anvil (docs/design/gear.md "망치질", ○): the metal brightens, and a second press while it is
## brightest keeps the piece from wearing for its next Config.HAMMER_KEEPS uses (ItemStack.tempered). Missed or left alone the piece is what it was.
## Counted in physics ticks, no clock and no picture. In a session the metal is hot from the request on (Main.craft_row) and the machine that shows
## it judges the press, as a prayer's window is the one its machine shows (● R45): only a hit is sent, and the host, which counts the ticks between
## the two requests as they come, takes it within what a link can move them by (allows, SessionHost._strike).

enum Blow { NONE, EARLY, HIT, LATE }

## Why a host takes no blow (its log's words: the sender is told nothing, no uses come).
const LOG_COLD: String = "nothing hot"
const LOG_MISSED: String = "not in its moment"

var recipe: Crafting.Recipe
var piece: ItemStack
var ticks: int = 0
## How it ended (NONE: still waiting) and how long ago (ticks).
var blow: Blow = Blow.NONE
var since: int = 0


func _init(p_recipe: Crafting.Recipe, p_piece: ItemStack) -> void:
	recipe = p_recipe
	piece = p_piece


## Whether what `r` mends or makes is hot on the anvil for a moment.
static func heats(r: Crafting.Recipe) -> bool:
	return r.is_repair() or r.station == Crafting.ANVIL and not r.enchants() and Gear.repair_on and Gear.max_durability(r.output) > 0


## One tick on. Returns whether there is still something to see.
func step() -> bool:
	if blow != Blow.NONE:
		since += 1
		return since < Config.HAMMER_REST_TICKS
	ticks += 1
	if ticks >= Config.HAMMER_TICKS:
		blow = Blow.LATE  # left alone: over as a late press is, so the press just after it is not the next piece's repair
	return true


## What a press `t` ticks after that is (NONE: too soon to be meant, a double click).
static func judge(t: int) -> Blow:
	if t < Config.HAMMER_GRACE_TICKS:
		return Blow.NONE
	if t < Config.HAMMER_FROM_TICKS:
		return Blow.EARLY
	return Blow.HIT if t < Config.HAMMER_UNTIL_TICKS else Blow.LATE


## Whether a host takes a blow that came `t` of its ticks after it did the work. The way there is as long for both requests, so only what
## differs between the two (a link's jitter, a packet sent again) moves `t` from the ticks the sender counted.
static func allows(t: int) -> bool:
	return t >= Config.HAMMER_FROM_TICKS - Config.HAMMER_LAG_TICKS and t < Config.HAMMER_UNTIL_TICKS + Config.HAMMER_LAG_TICKS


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
