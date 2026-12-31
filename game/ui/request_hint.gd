class_name RequestHint
extends RefCounted
## 2-3 text: why the host will refuse a request this machine's player just sent, as this machine's world has it ("" = it looks fine). The
## host decides and its refusal stays its log line (nothing about it goes on the wire); this only lets the HUD say why at once, like the
## shop panel's hint (Main.shop_buy). It runs the rules the host runs (the pure checks of items/ and world/) and changes nothing.
## BUY and SELL have their own hint in Main; a drink, a throw, the snare, holy water and the skills are refused in Player.make_frame
## before anything is sent. What only the host knows (its request budget, a slot another player emptied just now) is not foreseen.

## A blow that another class's alone may land is refused where it lands, so it is not foreseen: every machine draws the refused mark (a rare
## creature's, a pillar's) and shut_out reads it. WHY_PILLAR: the reason in BossFight.blow's log line.
const WHY_PILLAR: String = "miner only"
## PROVISIONAL (not in the docs): how long after its action a blow may still land (the light's and the rocks' way, the host's answer), how far
## past its reach what it met may be by then (a creature runs), and how long a pillar is not spoken of again (shots at the boss meet them often).
const BLOW_TICKS: int = 90
const BLOW_SLACK_PX: float = 48.0
const PILLAR_AGAIN_TICKS: int = 20 * 60


## What a placing rule needs to know of the map besides its tiles (Main fills it only for the requests that look at it: needs_bodies).
class Around:
	extends RefCounted
	var bodies: Array[Vector2] = []  ## Feet of the other players, the heretics and the creatures (the altar put down: Main.altar_bodies).
	var players: Array[Vector2] = []  ## Feet of the other players.
	var heretics: Array[Vector2] = []
	var kept: Array[Vector2] = []  ## Feet of those who may appear round the place a carried altar left (Main._slots_kept).
	var party: Array[Player] = []  ## The players on this map, the local one too.
	var prayer: Prayer = null
	var progress: WorldProgress = null
	var fight: Arena = null  ## The arena of this map as this machine has it (null: none), for whom a blow points at.
	var surface: WorldData = null  ## The altar's map (the upgrade needs the altar standing on it).


## [why, what] of NamesKo.refusal for request `f` of player `p` (["", ""] = nothing to say).
static func refused(p: Player, f: NetProtocol.InputFrame, around: Around) -> PackedStringArray:
	if p == null or p.data == null or not p.vitals.alive():
		return PackedStringArray(["", ""])
	var why: String = ""
	var what: String = ""
	if p.prayer_role == Prayer.Role.PRAYING and Config.PRAYER_REFUSES_REQUESTS \
			and (f.op == NetProtocol.Op.DROP or f.op == NetProtocol.Op.DEMOLISH or f.op == NetProtocol.Op.ARMOR):
		return PackedStringArray([Skills.WHY_PRAYING, ""])  # the host refuses every request but the prayer's own; F and the click are its keys
	match f.op:
		NetProtocol.Op.USE:
			why = _use(p, f, around)
		NetProtocol.Op.PICKUP:
			what = "pickup"
			why = _pickup(p, f.cell)
		NetProtocol.Op.DROP:
			what = "drop"
			why = WorldItems.drop_refusal(p.data, p.sim_position, p.inventory, f.slot if f.slot >= 0 else p.inventory.selected, f.cell)
		NetProtocol.Op.TRAVEL:
			what = "travel"
			why = _travel(p, f.cell)
		NetProtocol.Op.DOOR:
			why = Building.toggle_door(p.data, p.sim_position, f.cell, around.bodies, around.players).why
		NetProtocol.Op.DEMOLISH:
			# An inventory of its own takes the refund (empty: the piece always fits, so nothing is dropped either).
			why = Building.demolish(p.data, p.sim_position, Inventory.new(), f.cell, around.bodies, around.players).why
		NetProtocol.Op.CRAFT:
			what = "recipe"
			if f.blow:
				return PackedStringArray(["", what])  # the one more blow (Hammer): a poor one is no refusal
			var all: Array[Crafting.Recipe] = Crafting.recipes()
			if f.recipe >= 0 and f.recipe < all.size():
				var at: Crafting.StationAt = Crafting.station_of_kind_near(p.data, p.sim_position, all[f.recipe].station)
				why = Crafting.refusal(all[f.recipe], p.class_id(), p.inventory, around.progress, around.surface, Crafting.chests_near(p.data, at))
		NetProtocol.Op.ARMOR:
			why = _armor(p.inventory, f)
		NetProtocol.Op.CHEST:
			why = _chest(p, f)
		NetProtocol.Op.ALTAR_PLACE:
			why = AltarMove.place_refusal(p.data, AltarMove.place_rect(p.sim_position, f.cell), around.bodies, around.heretics, p.sim_position)
		NetProtocol.Op.PRAY:
			why = _pray(p, around)
		NetProtocol.Op.CHANNEL:
			why = p.channel_wait(f.dir)
		NetProtocol.Op.CHOOSE:
			what = "choose"
			why = ""  # the panel it was chosen in has said it (Main.choose_skill)
		NetProtocol.Op.HAND:
			if f.thing:
				why = VillageTales.hone_refusal(around.progress, p.inventory.selected_stack())
			elif NetProtocol.hand_is_share(f):
				why = Belfry.WHY_NONE if around.progress != null and not Belfry.left(around.progress).has(NetProtocol.hand_to(f)) else ""
			elif around.progress != null and around.progress.served.has(NetProtocol.hand_to(f)):
				why = VillagerTalk.WHY_SERVED
	return PackedStringArray([why, what])


## Whether request `op` looks at the bodies around (the ones Main need not gather otherwise: F and the tools' swings come often).
static func needs_bodies(f: NetProtocol.InputFrame) -> bool:
	return f.op == NetProtocol.Op.DOOR or f.op == NetProtocol.Op.DEMOLISH or f.op == NetProtocol.Op.ALTAR_PLACE \
		or (f.op == NetProtocol.Op.USE and f.anim < 0)


## How far the action player `p` plays can hurt something (px; 0 = it plays none that hurts).
static func blow_reach(p: Player) -> float:
	if p.action_anim < 0:
		return 0.0
	var a: Combat.Attack = Combat.attack_of(p, p.action_item)
	if a != null:
		return a.reach
	if p.action_anim == RigData.Anim.THROW and Potions.is_potion(p.action_item):
		return Config.THROW_RANGE_PX + Config.THROW_SPLASH_RADIUS_PX if Potions.effect_of(p.action_item) == Potions.Effect.POISON else 0.0
	if not Skills.is_skill(p.action_item) or Skills.num_i(p.action_item, "damage") <= 0:
		return 0.0
	return maxf(Skills.num_f(p.action_item, "reach_px"), Skills.num_f(p.action_item, "range_px") + Skills.num_f(p.action_item, "radius_px"))


## [why, what] of NamesKo.refusal when a blow of player `p` that reaches `reach` px met what its class may not hurt: the refused mark shows on a
## rare creature of `herd` or on a pillar of `fight` near enough to be its blow's (["", ""] = none).
static func shut_out(p: Player, herd: Creatures, fight: BossFight, reach: float) -> PackedStringArray:
	var near: float = reach + BLOW_SLACK_PX
	if herd != null and p.class_id() != Config.HUNTER_CLASS:
		for c: CreatureSim in herd.list:
			if c.refused_ticks > 0 and c.rare() and c.pos.distance_to(p.sim_position) <= near:
				return PackedStringArray([Capture.WHY_NOT_ARCHER, "hunt"])
	# A miner whose own blow counts on a pillar hears nothing of a mark someone else's left there.
	var counts: bool = BossFight.miner_blow(p, &"" if Skills.is_skill(p.action_item) else p.action_item)
	if fight != null and fight.data == p.data and not counts and not fight.defeated():
		for q: BossFight.Pillar in fight.pillars:
			if q.refused_ticks > 0 and q.centre().distance_to(p.sim_position) <= near:
				return PackedStringArray([WHY_PILLAR, "pillar"])
	return PackedStringArray(["", ""])


## A click with the stack in hand: a piece, a seed or a placeable goes down; the tools' swings land later on the same tile (the feet are
## locked meanwhile), so what they will meet there is known now.
static func _use(p: Player, f: NetProtocol.InputFrame, around: Around) -> String:
	var st: ItemStack = p.inventory.stack_at(f.slot)
	if st == null:
		return ""
	if f.anim < 0:
		var piece: StringName = Building.piece_in(p.inventory, f.slot)
		if not piece.is_empty():
			return Building.refusal(p.data, p.sim_position, piece, f.cell, p.inventory.count_of(piece), around.bodies, around.kept,
				around.players)
		var seed_kind: int = Farming.seed_kind_in(p.inventory, f.slot)
		if seed_kind != Farming.KIND_NONE:
			return Farming.plant_refusal(p.data, p.sim_position, p.class_id(), seed_kind, f.cell)
		if WorldItems.placeable_in(p.inventory, f.slot) == WorldData.PLACEABLE_NONE:
			return ""
		var own: Inventory = Inventory.new()  # place() takes the stack out of the inventory it is given
		own.slots[f.slot] = st.copy()
		return WorldItems.place(p.data, p.sim_position, own, f.slot, f.cell, around.bodies, around.kept, around.players).why
	if Gear.base(st.id) == Forest.AXE:
		var no_chop: String = Forest.chop_refusal(p.data, p.sim_position, st.id, f.cell)
		return no_chop if no_chop == Forest.WHY_VILLAGE else ""  # a swing at open ground is only a swing (as offline: Main.chop_impact)
	if st.id == Farming.HOE:
		return Farming.till_refusal(p.data, p.sim_position, f.cell)
	if st.id == Farming.WATERING_CAN:
		return Farming.water_refusal(p.data, p.sim_position, f.cell)
	if Arena.harvests(around.fight, p, st.id, f.cell, f.aim):
		return Farming.harvest_refusal(p.data, p.sim_position, f.cell)
	if Combat.is_mining_swing(p.data, st.id, f.cell) \
			and Walls.hardness(p.data, Walls.owner_of(p.data, f.cell)) > Mining.hardness_cap(p.class_id()) \
			and (around.fight == null or not around.fight.pick_points_at(p, st.id, f.aim)):
		return Mining.too_hard(p.data, Walls.owner_of(p.data, f.cell))  # playtest2 dungeon1-3: iron names the merchant
	return ""


## F with something on the tile that does not fit, or with nothing there (Main keeps quiet where that F means something else).
static func _pickup(p: Player, c: Vector2i) -> String:
	var why: String = WorldItems.pickup_check(p.data, p.sim_position, c)
	if not why.is_empty():
		return "" if why == WorldItems.WHY_NOTHING and (Tomb.sealed_at(p.data, c) or Tomb.spent_at(p.data, c)) else why
	var plant: StringName = WorldItems.plant_to_take(p.data, p.class_id(), p.inventory, c)
	if p.data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_BAG and not plant.is_empty():
		return "" if p.inventory.room_for(plant, WorldItems.pick_grade(plant, p.class_id())) > 0 else WorldItems.WHY_FULL
	var d: WorldData.Drop = WorldItems.drop_to_take(p.data, p.inventory, c)
	return "" if d == null or p.inventory.room_for(d.item, d.grade) > 0 else WorldItems.WHY_FULL


static func _travel(p: Player, c: Vector2i) -> String:
	if p.carrying_altar:
		return AltarMove.WHY_CARRYING
	var why: Array[String] = []
	var to: int = WorldItems.travel(p.data, p.sim_position, c, why)
	return why[0] if to < 0 and not why.is_empty() else ""


## format-29: the frame's slot is any of the bag, its count the part to take off; showing or hiding the hat is never refused.
static func _armor(inv: Inventory, f: NetProtocol.InputFrame) -> String:
	if f.slot == NetProtocol.ARMOR_HAT:
		return ""
	if f.slot != NetProtocol.ARMOR_OFF:
		return Gear.equip_refusal(inv, f.slot, true)
	if inv.piece(f.count) == null:
		return Gear.WHY_NO_ARMOR
	return "" if inv.free_slots() > 0 else Gear.WHY_FULL


static func _chest(p: Player, f: NetProtocol.InputFrame) -> String:
	var chest: WorldData.Chest = p.data.chest_at(f.cell)
	if chest == null:
		return Storage.WHY_NO_CHEST
	if f.chest_take:
		var kept: ItemStack = chest.slots[f.slot] if f.slot >= 0 and f.slot < chest.slots.size() else null
		if kept == null:
			return Storage.WHY_EMPTY
		return "" if p.inventory.room_for_stack(kept) > 0 else Storage.WHY_FULL
	var mine: ItemStack = p.inventory.stack_at(f.slot)
	if mine == null:
		return Storage.WHY_EMPTY
	return "" if Storage.room_in(chest.slots, mine) > 0 else Storage.WHY_CHEST_FULL


## The prayer's tap in Prayer.tap's order (a client: on its mirror of the host's prayer; which heretics are in a fight only the host knows).
static func _pray(p: Player, around: Around) -> String:
	var pr: Prayer = around.prayer
	if pr == null or pr.data != p.data:
		return Prayer.tap_refusal(p.data, p, around.party)
	var none: Array[HereticSim] = []
	match pr.tap_does(p, around.party):
		"join":
			return pr.join_refusal(p, around.party)
		"start":
			return pr.start_refusal(p, around.party, none)
		"meditate":
			return pr.meditate_refusal(p, around.party, none)
	return ""
