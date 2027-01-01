class_name FKey
extends RefCounted
## What a press of F does on the tile a player looks at, decided once for the press itself (Main.pick_up, offline and in a session) and for the
## HUD's words about it (Main.prompt_for), so the two cannot drift apart. What F means held or tapped (a revive, the altar's lift, the prayer)
## is not the press's: Arena.reviver_for, AltarMove.hold_counts, Prayer.tap_does.
## A session's frame still makes its own request of the press (SessionHost.attach_local_op): the same order, and the host decides again.

## OUTSIDE: past the map's edge (the press is taken, and refused). NOTHING: the press is free to be the prayer's tap. STATION (R82 craft-5): a
## crafting station's panel opens on this machine (Crafting.station_aimed; nothing goes to the host until a row is crafted). VILLAGER (R92): one of
## the oak village's people is spoken to, on this machine only (nothing of it goes to the host). BEAST: a captured creature that lives in the light is
## stroked (VillageBeasts), on this machine only too. GRINDSTONE, PINWHEEL: the smith's and the miller's new things (VillageTales): the first the
## host's to give in a session (SessionHost._hone), the second on this machine only. TABLE: the innkeeper's, likewise (Main.read_table). TOMB:
## the second dungeon's tomb, shut (Tomb.press) or empty (Tomb.renew): in a session the host's, asked for as a pick up. AGAIN: by the door of a dead boss's
## room, the vow that broke on it (Vow.lies_open), after all else that F is for but the prayer and the channel.
enum Does { NOTHING, TRAVEL, SEALED, SHOP, CHEST, DOOR, PICK_UP, OUTSIDE, CHANNEL, STATION, VILLAGER, BEAST, GRINDSTONE, PINWHEEL, TOMB, TABLE, LAMP, LANTERN, AGAIN }
## What F does at a villager's new thing (VillageTales.PRESSED), by whose it is.
const THINGS: Dictionary[StringName, Does] = {&"smith": Does.GRINDSTONE, &"miller": Does.PINWHEEL, &"innkeeper": Does.TABLE}


## F by player `p` on tile `c` (its target tile, so in reach): a way to another map, the merchant, a chest, a door, a crafting station (R82), the tomb,
## something to pick up (R82 night-1: on `c`, else on the player's own feet tile, take_cell), R92 one of the people of `folk` (this machine's;
## null: none shown; before them the villagers' things, on `things`: the tiles of those shown, and whose), the paladin's channel (not aimed at the altar: that F is
## the altar's), one of `beasts` or the `hare` to stroke (it goes before the channel while it sits or waits below), else nothing. On the evening of the `lamps` one that is out comes before the people: they stand about
## then, and it has to be lit by night.
static func press(p: Player, c: Vector2i, folk: VillagerFolk = null, beasts: VillageBeasts = null, things: Dictionary[Vector2i, StringName] = {},
		hare: LostHare = null, lamps: LampEvening = null, again: bool = false) -> Does:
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
	if Building.lamp_out(d, c):
		return Does.LANTERN
	if Crafting.station_aimed(d, p.sim_position, c) != null:
		return Does.STATION
	if Tomb.sealed_at(d, c):
		return Does.TOMB
	var lies: String = WorldItems.pickup_check(d, p.sim_position, c)
	if lies.is_empty() or take_cell(p, c) != c:
		return Does.PICK_UP
	if Tomb.spent_at(d, c):
		return Does.TOMB  # after what lies at his feet: its reward does
	if things.has(c) and d.map_id == Config.MAP_SURFACE and not p.carrying_altar and p.prayer_role == Prayer.Role.NONE \
			and not AltarMove.is_altar_cell(d, c):  # in the river village its tile is open: the altar may stand on it
		return THINGS[things[c]]
	if lamp(p, c, lamps) >= 0:
		return Does.LAMP
	if not villager(p, c, folk).is_empty():
		return Does.VILLAGER
	if hare != null and hare.would_come() and strokes_hare(p, c, hare):
		return Does.BEAST  # in a corrupted room too; once it comes after him the channel is first again
	if again and not p.carrying_altar and p.prayer_role == Prayer.Role.NONE:
		return Does.AGAIN
	if p.purify_on and not p.carrying_altar and not AltarMove.is_altar_cell(d, c) \
			and Purify.channel_refusal(d, p.class_id(), p.sim_position).is_empty():
		return Does.CHANNEL
	if beast(p, c, beasts) != null or strokes_hare(p, c, hare):
		return Does.BEAST
	return Does.OUTSIDE if lies != WorldItems.WHY_NOTHING and not Prayer.in_circle(d, p.sim_position) else Does.NOTHING


## R82 (night-1, 사람이 정함): the tile F by player `p` aimed at tile `c` picks up from: `c`, but where nothing lies there (WHY_NOTHING, or past the map's edge) and
## something does on the player's own feet tile (a drop, a death bag, a gatherable: standing on the loot), that tile. Only for a press that
## reaches the pick up (press's order: not a way, the merchant, a chest, a door or a station).
static func take_cell(p: Player, c: Vector2i) -> Vector2i:
	var d: WorldData = p.data
	if d == null or Tomb.sealed_at(d, c) or not WorldItems.pickup_check(d, p.sim_position, c) in [WorldItems.WHY_NOTHING, WorldItems.WHY_OUTSIDE]:
		return c
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	return feet if WorldItems.pickup_check(d, p.sim_position, feet).is_empty() else c


## R92: whom of `folk` F by player `p` aimed at tile `c` speaks to (&"": nobody): the nearest within Config.VILLAGER_TALK_PX in the half he looks to
## (they walk about, so no one tile). Never aimed at the altar (at dusk they stand round it: that F lifts it or prays), nor while carrying it,
## praying or meditating (that F leaves the prayer). In the prayer's circle never one who dances by (Feast: they would take the prayer's F in turn).
static func villager(p: Player, c: Vector2i, folk: VillagerFolk) -> StringName:
	var d: WorldData = p.data
	if folk == null or d == null or d.map_id != Config.MAP_SURFACE or p.carrying_altar or p.prayer_role != Prayer.Role.NONE \
			or AltarMove.is_altar_cell(d, c):
		return &""
	return folk.near(p.sim_position, Vector2(Aim.SECTOR_OFFSETS[posmod(p.aim_sector, 8)]), not Prayer.in_circle(d, p.sim_position))


## Which of the village's `lamps` F by player `p` aimed at tile `c` lights (-1: none), by villager()'s rule.
static func lamp(p: Player, c: Vector2i, lamps: LampEvening) -> int:
	var d: WorldData = p.data
	if lamps == null or lamps.wanted().is_empty() or d == null or d.map_id != Config.MAP_SURFACE or p.carrying_altar or p.prayer_role != Prayer.Role.NONE \
			or AltarMove.is_altar_cell(d, c):
		return -1
	return lamps.near(p.sim_position, Vector2(Aim.SECTOR_OFFSETS[posmod(p.aim_sector, 8)]))


## Which of `beasts` F by player `p` aimed at tile `c` strokes (null: none): one that stands beside him on the side he looks to, by villager()'s rule.
static func beast(p: Player, c: Vector2i, beasts: VillageBeasts) -> VillageBeasts.Beast:
	var d: WorldData = p.data
	if beasts == null or d == null or d.map_id != Config.MAP_SURFACE or p.carrying_altar or p.prayer_role != Prayer.Role.NONE \
			or AltarMove.is_altar_cell(d, c) or Prayer.in_circle(d, p.sim_position):
		return null
	return beasts.near(p.sim_position, Vector2(Aim.SECTOR_OFFSETS[posmod(p.aim_sector, 8)]))


## Whether F by player `p` aimed at tile `c` strokes the `hare` (LostHare; null: none), in the first dungeon or in the village, by beast()'s rule.
static func strokes_hare(p: Player, c: Vector2i, hare: LostHare) -> bool:
	var d: WorldData = p.data
	if hare == null or d == null or p.carrying_altar or p.prayer_role != Prayer.Role.NONE or AltarMove.is_altar_cell(d, c) or Prayer.in_circle(d, p.sim_position):
		return false
	return hare.near(p.sim_position, Vector2(Aim.SECTOR_OFFSETS[posmod(p.aim_sector, 8)]))
