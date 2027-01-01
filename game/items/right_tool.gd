class_name RightTool
extends RefCounted
## The tool that what he aims at asks for (● R124, one exception to R58's X = the weapon <-> the last tool): X with the weapon in hand, aimed at a tree, an ore or a
## ripe crop, takes that tool in hand; X again goes back to the weapon as ever (Main.swap_hotbar). Only what a click there would do: the tile in reach, a wall not
## above his class's hardness. Plain rock asks for none (○: in a narrow way every X would be a pickaxe, not the torch), nor does an ore he cannot see: X tells no
## secret. With none in the hotbar X is as ever; what is missing is said in a line (NamesKo.no_tool, ○) only when that would do nothing. View only: it selects a slot.

enum Lack { NONE, BAG, BROKEN }  ## he has none; one in the bag; broken ones only


## The tool (Gear.base) that a click of a player of `class_id` with feet at `feet` on tile `c` wants; empty: none.
static func wanted(d: WorldData, feet: Vector2, class_id: String, c: Vector2i) -> StringName:
	if d == null or not d.in_bounds(c) or not WorldItems.in_reach(feet, c):
		return &""
	if Forest.is_tree(d, c):
		return Forest.AXE
	if Farming.harvest_refusal(d, feet, c).is_empty():
		return Farming.SICKLE
	var wall: Vector2i = Walls.owner_of(d, c)
	return Mining.PICKAXE if wall != Walls.NO_CELL and shows(d, wall) and Walls.hardness(d, wall) <= Mining.hardness_cap(class_id) else &""


## Whether the tool `held` (null: an empty hand) kept going while he walks has nothing to do on tile `c` (○, docs/design/life.md 6, as HeldBlow for a blow): then its next swing waits and he
## walks on. A swing holds the feet and the button began the next in the same tick, so a row of a field ended at its first tile. Only the axe, the hoe and the
## can: of a wet tile the can has had its say, though a click may wet it again. Asked where HeldBlow is, as the frame is made: no rule and no wire knows.
static func idle(d: WorldData, feet: Vector2, held: ItemStack, c: Vector2i) -> bool:
	if d == null or held == null:
		return false
	match Gear.base(held.id):
		Forest.AXE:
			return not Forest.chop_refusal(d, feet, held.id, c).is_empty()
		&"hoe":
			return not Farming.till_refusal(d, feet, c).is_empty()
		&"watering_can":
			var f: Farming.Field = Farming.field_at(d, c)
			return f != null and f.wet or not Farming.water_refusal(d, feet, c).is_empty()
	return false


## Whether rock `wall` shows that there is something to dig: an ore or the cracks of a blow, with open ground on one of its four sides (DeepVeins draws no other).
static func shows(d: WorldData, wall: Vector2i) -> bool:
	if Walls.ore_at(d, wall) == Walls.ORE_NONE and Walls.hits_at(d, wall) == 0:
		return false
	for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
		if d.in_bounds(wall + way) and not Walls.is_wall(d, wall + way):
			return true
	return false


## The hotbar slot of the best whole `tool` (Gear.base; the first of equals), -1: none. No such work wears it, so the best costs nothing.
static func slot_of(inv: Inventory, tool: StringName) -> int:
	var best: int = -1
	for i: int in inv.hotbar_size:
		var s: ItemStack = inv.stack_at(i)
		if s != null and Gear.base(s.id) == tool and not s.broken() and (best < 0 or Gear.tier(s.id) > Gear.tier(inv.stack_at(best).id)):
			best = i
	return best


## Why slot_of finds none.
static func lack(inv: Inventory, tool: StringName) -> Lack:
	var out: Lack = Lack.NONE
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s == null or Gear.base(s.id) != tool:
			continue
		if not s.broken():
			return Lack.BAG
		out = Lack.BROKEN
	return out
