class_name FKey
extends RefCounted
## What a press of F does on the tile a player looks at, decided once for the press itself (Main.pick_up, offline and in a session) and for the
## HUD's words about it (Main.prompt_for), so the two cannot drift apart. What F means held or tapped (a revive, the altar's lift, the prayer)
## is not the press's: Arena.reviver_for, AltarMove.hold_counts, Prayer.tap_does.
## A session's frame still makes its own request of the press (SessionHost.attach_local_op): the same order, and the host decides again.

## OUTSIDE: past the map's edge (the press is taken, and refused). NOTHING: the press is free to be the prayer's tap.
enum Does { NOTHING, TRAVEL, SEALED, SHOP, CHEST, DOOR, PICK_UP, OUTSIDE, CHANNEL }


## F by player `p` on tile `c` (its target tile, so in reach): a way to another map, the merchant, a chest, a door, something to pick up, the
## paladin's channel (not aimed at the altar: that F is the altar's), else nothing.
static func press(p: Player, c: Vector2i) -> Does:
	var d: WorldData = p.data
	if d == null:
		return Does.NOTHING
	if WorldItems.is_portal(d, c):
		var why: Array[String] = []
		WorldItems.travel(d, p.sim_position, c, why)
		return Does.SEALED if why.has(WorldItems.WHY_SEALED) else Does.TRAVEL
	if d.shop != null and Merchant.at(d, p.sim_position, c):
		return Does.SHOP
	if Storage.chest_for(d, p.sim_position, c).has_area():
		return Does.CHEST
	if Building.door_cell(d, c) != Walls.NO_CELL:
		return Does.DOOR
	var lies: String = WorldItems.pickup_check(d, p.sim_position, c)
	if lies.is_empty():
		return Does.PICK_UP
	if lies != WorldItems.WHY_NOTHING:
		return Does.OUTSIDE
	if p.purify_on and not p.carrying_altar and not AltarMove.is_altar_cell(d, c) \
			and Purify.channel_refusal(d, p.class_id(), p.sim_position).is_empty():
		return Does.CHANNEL
	return Does.NOTHING
