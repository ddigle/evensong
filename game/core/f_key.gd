class_name FKey
extends RefCounted
## What a press of F does on the tile a player looks at, decided once for the press itself (Main.pick_up, offline and in a session) and for the
## HUD's words about it (Main.prompt_for), so the two cannot drift apart. What F means held or tapped (a revive, the altar's lift, the prayer)
## is not the press's: Arena.reviver_for, AltarMove.hold_counts, Prayer.tap_does.
## A session's frame still makes its own request of the press (SessionHost.attach_local_op): the same order, and the host decides again.

## OUTSIDE: past the map's edge (the press is taken, and refused). NOTHING: the press is free to be the prayer's tap. STATION (R82 craft-5): a
## crafting station's panel opens on this machine (Crafting.station_aimed; nothing goes to the host until a row is crafted).
enum Does { NOTHING, TRAVEL, SEALED, SHOP, CHEST, DOOR, PICK_UP, OUTSIDE, CHANNEL, STATION }


## F by player `p` on tile `c` (its target tile, so in reach): a way to another map, the merchant, a chest, a door, a crafting station (R82),
## something to pick up (R82 night-1: on `c`, else on the player's own feet tile, take_cell), the paladin's channel (not aimed at the altar:
## that F is the altar's), else nothing.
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
	if Crafting.station_aimed(d, p.sim_position, c) != null:
		return Does.STATION
	var lies: String = WorldItems.pickup_check(d, p.sim_position, c)
	if lies.is_empty() or take_cell(p, c) != c:
		return Does.PICK_UP
	if lies != WorldItems.WHY_NOTHING:
		return Does.OUTSIDE
	if p.purify_on and not p.carrying_altar and not AltarMove.is_altar_cell(d, c) \
			and Purify.channel_refusal(d, p.class_id(), p.sim_position).is_empty():
		return Does.CHANNEL
	return Does.NOTHING


## R82 (night-1, 사람이 정함): the tile F by player `p` aimed at tile `c` picks up from: `c`, but where nothing lies there (WHY_NOTHING) and
## something does on the player's own feet tile (a drop, a death bag, a gatherable: standing on the loot), that tile. Only for a press that
## reaches the pick up (press's order: not a way, the merchant, a chest, a door or a station).
static func take_cell(p: Player, c: Vector2i) -> Vector2i:
	var d: WorldData = p.data
	if d == null or WorldItems.pickup_check(d, p.sim_position, c) != WorldItems.WHY_NOTHING:
		return c
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	return feet if WorldItems.pickup_check(d, p.sim_position, feet).is_empty() else c
