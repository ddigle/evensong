extends "res://tests/test_net_fields.gd"
## M7c: the workbench chain, gear, the storage chest, building, doors and trees in sessions, in one process: the real
## SessionHost and SessionClient flows on the rig of tests/test_net_combat.gd (the host's messages captured and delivered in
## order, the clients' packets back, an optional fixed one-way delay). tests/test_net_house.gd and test_net_stock.gd run real
## sessions.
##   - the wire (protocol v8): DEMOLISH, DOOR, ARMOR and CHEST round trips, sizes, every truncation, every field out of
##     range; the inventory with durability and the armour slot; the chest slot edit (round trip, refusals, where it may
##     apply); the snapshot's chests (round trip = the same world hash, every malformed chest refused)
##   - the host against a malicious client: building out of reach, outside the map, on a spot where players appear, on
##     another player or next to one (M7c clearance), on another map, while down, spam; taking down a dungeon wall,
##     nothing, out of reach, spam; a door out of reach, closing it on someone near; putting on armour it does not have,
##     taking it off with none worn or a full inventory; a repair without its material or with nothing worn; a craft far
##     from the station; the chest from too far, a tile that is no chest, an empty slot, a full chest; chopping without
##     an axe, out of reach, spam
##   - flows: two players build a room (the host most of it, the client two walls through the wire) and both walk in
##     through the door; a door does not close on a player near it and closes on one farther away, who then walks into
##     it exactly as the host has it; a heretic outside the closed room never gets in; two clients take from one chest
##     in one tick (nothing doubles, nothing is lost) and a late joiner gets the chest's contents; a client crafts a
##     tier-1 sword at the host's anvil, it wears on attacks and on the client's death, and the client's inventory holds
##     the host's durability throughout; a client chops a tree to a stump both see, a late joiner gets the stump, the
##     walls, the doors and the chest; four players with a delay build, chop and use the chest and agree
##   - two clients craft at one anvil out of the chest beside it: what left it is a chest slot edit on every machine; both after the last of it
##     in one tick, the second is refused with nothing taken; a potion of the fine grade takes no common herb out of a chest
##   - traffic: building, a door, a chest session (README "측정")
##   - M7-rf (protocol v9, the human's decision: floor pieces on the floor side): a floor piece is an ordinary cell edit on
##     layer 6 (11 B); the bot's waitfloor; a client lays floor pieces, the host builds a wall and a door on them, a late
##     joiner gets both in its snapshot, the client's right-click takes the wall down first (the floor piece stays) and then
##     the floor piece, the host's the door and then its floor piece, every world and inventory as the host has them
##   - M7-rf review: DEMOLISH carries the piece its sender saw on top (6 B; out of range refused); the host refuses another
##     ("the top piece changed"); two clients clicking one wall on a floor piece in one tick, and one client clicking a door
##     again before its first click came back, never take the floor piece unseen; the bot's waitfloor at run time (the rig's
##     bots read their machine's world); a hello of version 8 or 10 is refused

## Seed 1 (README "M7c"): the room south of the light (outside it: the heretic test), its walls, the door in the bottom row.
const ROOM_LEFT: int = 60
const ROOM_RIGHT: int = 65
const ROOM_TOP: int = 57
const ROOM_BOTTOM: int = 61
const DOOR_CELL: Vector2i = Vector2i(61, 61)
## The two walls the client builds (bottom right), and from where.
const CLIENT_WALLS: Array[Vector2i] = [Vector2i(64, 61), Vector2i(65, 61)]
const CLIENT_STANDS: Array[Vector2i] = [Vector2i(63, 62), Vector2i(66, 62)]
## Inside the room: the far corner (beyond Config.BLOCK_CLEARANCE_PX of the doorway) and the tile above the door.
const INSIDE_FAR: Vector2i = Vector2i(64, 59)
const INSIDE_DOOR: Vector2i = Vector2i(61, 60)
## Outside below the door: next to its face (within the clearance) and farther away.
const OUTSIDE_NEAR: Vector2i = Vector2i(61, 63)
const OUTSIDE_FAR: Vector2i = Vector2i(61, 66)
## The chest in the light (north of the altar, test_storage.gd's spot) and where a player opens it from.
const CHEST_AT: Vector2i = Vector2i(63, 44)
const CHEST_FEET: Vector2i = Vector2i(63, 43)
## The tree a client chops (20 tiles east of the altar) and where it stands.
const TREE: Vector2i = Vector2i(83, 52)
const TREE_FEET: Vector2i = Vector2i(83, 53)


func run() -> Array[String]:
	_check_m7_codec()
	_check_inventory_codec_v8()
	_check_chest_edit_codec()
	_check_snapshot_chests()
	_check_floor_codec()
	await _check_build_requests()
	await _check_gear_requests()
	await _check_chest_requests()
	await _check_chop_requests()
	await _check_room_flow()
	await _check_door_opens_on_pusher()
	await _check_clearance_needed()
	await _check_chest_flow()
	await _check_stow_requests()
	await _check_stow_flow()
	await _check_fill_requests()
	await _check_fill_flow()
	await _check_suit_requests()
	await _check_suit_flow()
	await _check_craft_from_chest()
	await _check_work_told()
	await _check_craft_from_two()
	await _check_made_in_one()
	await _check_made_by_the_saw()
	await _check_gear_flow()
	await _check_worn_flow()  # format-29
	await _check_swap_flow()
	await _check_chop_flow()
	await _check_four_builders()
	await _check_floor_flow()
	await _check_demolish_race()
	await _check_version_refused()
	await _measure_build_traffic()
	return failures


# --- helpers -----------------------------------------------------------------------------------------------------------

## M7-fix: the client's shown position never jumped on a replay (Prediction.replay_jumps: the counters check_prediction
## reads compare the host with a prediction already replayed on the edited world, so an edit-caused pull-back passes them).
func check_no_jump(label: String, c: Client) -> void:
	var p: Prediction = c.s.client.prediction
	check(p.replay_jumps == 0, "%s: the shown position never jumped on a replay (%d jumps, largest %.2f px)" % [label,
		p.replay_jumps, p.max_replay_jump_px])


## Every cell of the room's walls (the door left out), row by row.
static func room_walls() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(ROOM_LEFT, ROOM_RIGHT + 1):
		out.append(Vector2i(x, ROOM_TOP))
	for y: int in range(ROOM_TOP + 1, ROOM_BOTTOM):
		out.append(Vector2i(ROOM_LEFT, y))
		out.append(Vector2i(ROOM_RIGHT, y))
	for x2: int in range(ROOM_LEFT, ROOM_RIGHT + 1):
		if Vector2i(x2, ROOM_BOTTOM) != DOOR_CELL:
			out.append(Vector2i(x2, ROOM_BOTTOM))
	return out


## A feet tile next to tile `c` from which `piece` may go down on `data` (Building.refusal with `others`), or (-1, -1).
## The tiles below (south) are tried last: a wall's face is there.
static func stand_for(data: WorldData, piece: StringName, c: Vector2i, others: Array[Vector2] = []) -> Vector2i:
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1),
			Vector2i(1, 1), Vector2i(0, 1)]:
		var f: Vector2i = c + d
		if not data.in_bounds(f) or not Movement.can_stand(data, feet_in(f)):
			continue
		if Building.refusal(data, feet_in(f), piece, c, 99, [] as Array[Vector2], [] as Array[Vector2], others).is_empty():
			return f
	return Vector2i(-1, -1)


## The host's own player builds `piece` on tile `c`: teleported to a tile next to it (stand_for) with that piece selected,
## one click aimed at it. Returns whether the piece went down.
func host_builds(r: Rig, piece: StringName, c: Vector2i) -> bool:
	var hp: Player = r.s.local.player
	var others: Array[Vector2] = r.host.others_on(Config.MAP_SURFACE, hp)
	var f: Vector2i = stand_for(r.surface.data, piece, c, others)
	if f.x < 0:
		return false
	hp.teleport(feet_in(f))
	var slot: int = slot_of(hp.inventory, piece)
	if hp.inventory.selected != slot:
		press(r, _select(slot))
	var before: int = r.host.builds_done
	press(r, click_at(centre_of(c)))
	_tick(r, Config.NET_OP_INTERVAL_TICKS)  # the host's own requests pay the budget too
	return r.host.builds_done == before + 1


## Client `c`'s bot runs `script` (NetBot) until it finishes (at most `limit` ticks), the rig ticking meanwhile (the host's
## own input: `host_script` when given, idle otherwise). Returns the ticks it took.
func bot_run(r: Rig, c: Client, script: String, limit: int = 900, host_script: String = "") -> int:
	var bot: NetBot = NetBot.new()
	var why: String = bot.parse(script)
	check(why.is_empty(), "bot script parses (%s)" % why)
	var hbot: NetBot = null
	if not host_script.is_empty():
		hbot = NetBot.new()
		hbot.parse(host_script)
	var t: int = 0
	while t < limit and (not bot.finished or (hbot != null and not hbot.finished)):
		bot.world = c.s.local.player.data  # M7-rf review: what waitfloor / waitwall read (SessionBots does the same)
		if hbot != null:
			hbot.world = r.s.local.player.data
		c.action = bot.step(c.s.local.player.sim_position) if not bot.finished else null
		r.action = hbot.step(r.s.local.player.sim_position) if hbot != null and not hbot.finished else null
		_tick(r)
		t += 1
	c.action = null
	r.action = null
	return t


## The host's own player runs `script` (NetBot) to its end (at most `limit` ticks).
func host_run(r: Rig, script: String, limit: int = 900) -> int:
	var bot: NetBot = NetBot.new()
	var why: String = bot.parse(script)
	check(why.is_empty(), "host bot script parses (%s)" % why)
	var t: int = 0
	while t < limit and not bot.finished:
		bot.world = r.s.local.player.data  # M7-rf review: what waitfloor / waitwall read
		r.action = bot.step(r.s.local.player.sim_position)
		_tick(r)
		t += 1
	r.action = null
	return t


## M7-rf: a right-click aimed at tile `c` (a DEMOLISH request, as Main makes it from the bot's wreck), for the host's own
## player or a client.
static func wreck_at(c: Vector2i) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.op = Main.request(NetProtocol.Op.DEMOLISH)
	a.mouse = centre_of(c)
	a.aiming = true
	return a


## F aimed at tile `c` (a pick up request: a door's F, the chest's panel), for the host's own player or a client.
static func f_at(c: Vector2i) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = centre_of(c)
	a.aiming = true
	a.op = NetProtocol.InputFrame.new()
	a.op.op = NetProtocol.Op.PICKUP
	return a


## A request frame for member `m` straight into the host: op `op` on the surface aimed at tile `c`.
static func req(op: int, c: Vector2i = Vector2i.ZERO, slot: int = 0) -> NetProtocol.InputFrame:
	return _op(op, Config.MAP_SURFACE, c, slot)


static func chest_req(c: Vector2i, take_it: bool, slot: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = req(NetProtocol.Op.CHEST, c, slot)
	f.chest_take = take_it
	return f


## A CHEST request on a client's action this tick (the panel's click: SessionHost.attach_local_op puts it on the frame).
static func chest_click(key: Vector2i, take_it: bool, slot: int) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.op = chest_req(key, take_it, slot)
	return a


## What chest `key` of `data` holds (WorldData.Chest.describe; "" for none).
static func _chest_text(data: WorldData, key: Vector2i) -> String:
	return data.chests[key].describe() if data.chests.has(key) else ""


## Whether every client's world (surface) equals the host's.
static func worlds_agree(r: Rig) -> bool:
	for c: Client in r.clients:
		if c.s.active and c.s.local != null and c.s.local.map_id == Config.MAP_SURFACE \
				and c.surface.data.content_hash() != r.surface.data.content_hash():
			return false
	return true


## The host's world with the whole room standing (straight edits, past the rules: a late joiner's or a later check's
## starting point), the door closed or open.
func put_room(r: Rig, door_open: bool) -> void:
	for c: Vector2i in room_walls():
		r.host.apply_world_edit(Building.edit_for(Building.STONE_WALL, c))
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, DOOR_CELL,
		Walls.pack(Walls.KIND_DOOR_OPEN if door_open else Walls.KIND_DOOR, 0)))


# --- the wire (protocol v8) --------------------------------------------------------------------------------------------

func _check_m7_codec() -> void:
	check_eq(NetProtocol.VERSION, WIRE_VERSION, "the protocol version")
	check(NetProtocol.CODE_COUNT <= 256, "the frame is still one byte")
	var cases: Array[NetProtocol.InputFrame] = []
	var d: NetProtocol.InputFrame = _op(NetProtocol.Op.DEMOLISH, Config.MAP_DUNGEON, Vector2i(-3, 700))
	d.piece = Building.piece_code(Building.LANTERN)  # M7-rf review: the piece the sender saw on top (the last code)
	var door: NetProtocol.InputFrame = _op(NetProtocol.Op.DOOR, Config.MAP_SURFACE, Vector2i(61, 61))
	var on: NetProtocol.InputFrame = _op(NetProtocol.Op.ARMOR, Config.MAP_SURFACE, Vector2i.ZERO, Config.HOTBAR_SLOTS - 1)
	var off: NetProtocol.InputFrame = _op(NetProtocol.Op.ARMOR, Config.MAP_SURFACE, Vector2i.ZERO, NetProtocol.ARMOR_OFF)
	var store: NetProtocol.InputFrame = chest_req(Vector2i(63, 44), false, Config.INVENTORY_SLOTS - 1)
	var take: NetProtocol.InputFrame = chest_req(Vector2i(65, 44), true, Config.CHEST_SLOTS - 1)
	cases.append_array([d, door, on, off, store, take])
	var sizes: Array[int] = [6, 5, 2, 2, 7, 7]  # M7-rf review: DEMOLISH 5 -> 6 (the piece seen); format-29: ARMOR 1 -> 2 (what, value)
	for i: int in cases.size():
		var f: NetProtocol.InputFrame = cases[i]
		f.seq = 10
		var bytes: PackedByteArray = NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame])
		check_eq(bytes.size(), NetProtocol.INPUT_HEADER + 1 + 1 + 2 + sizes[i], "%s: %d B of fields" % [f.describe_op(), sizes[i]])
		var p: NetProtocol.InputPacket = NetProtocol.decode_inputs(bytes)
		check(p.ok and p.frames.size() == 1 and p.frames[0].same_request(f), "%s round trips (%s)" % [f.describe_op(),
			p.frames[0].describe_op() if p.ok and not p.frames.is_empty() else "refused"])
		var short_ok: int = 0
		for n: int in range(NetProtocol.INPUT_HEADER + 2, bytes.size()):  # + 1 alone is a valid frame without its request
			if NetProtocol.decode_inputs(bytes.slice(0, n)).ok:
				short_ok += 1
		check_eq(short_ok, 0, "%s: every truncation refused" % f.describe_op())
	check(not NetProtocol.op_has_map(NetProtocol.Op.ARMOR) and NetProtocol.op_has_map(NetProtocol.Op.CHEST)
		and NetProtocol.op_has_map(NetProtocol.Op.DOOR) and NetProtocol.op_has_map(NetProtocol.Op.DEMOLISH),
		"DEMOLISH, DOOR and CHEST name their map; ARMOR does not")
	# M7-rf review: the piece seen is part of the request (two DEMOLISH frames that differ only in it are not the same).
	var d2: NetProtocol.InputFrame = _op(NetProtocol.Op.DEMOLISH, Config.MAP_DUNGEON, Vector2i(-3, 700))
	d2.piece = Building.piece_code(Building.STONE_FLOOR)
	check(not d2.same_request(d) and d2.describe_op().ends_with("saw=stone_floor"), "the piece seen tells two DEMOLISH apart (%s)" % (
		d2.describe_op()))
	check_eq(Building.PIECE_CODES.size(), 5, "piece codes: none, stone wall, door, stone floor, lantern")
	# Out of range: the map, the armour slot, the chest move byte, the slots.
	var bad: Dictionary[String, PackedByteArray] = {}
	var b: PackedByteArray = NetProtocol.encode_inputs([door] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2] = Config.MAP_COUNT
	bad["DOOR on map %d" % Config.MAP_COUNT] = b
	b = NetProtocol.encode_inputs([on] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2] = Config.INVENTORY_SLOTS
	bad["ARMOR slot %d (format-29: outside the bag, not 255 or 254; a bag slot past the hotbar is one now)" % Config.INVENTORY_SLOTS] = b
	b = NetProtocol.encode_inputs([on] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2 + 1] = 1
	bad["ARMOR from a slot with a value (format-29: 0 there)"] = b
	b = NetProtocol.encode_inputs([store] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2 + 5] = 4  # R83: 2 and 3 are the half moves
	bad["CHEST move 4"] = b
	b = NetProtocol.encode_inputs([store] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2 + 6] = Config.INVENTORY_SLOTS
	bad["CHEST store from inventory slot %d" % Config.INVENTORY_SLOTS] = b
	b = NetProtocol.encode_inputs([take] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2 + 6] = Config.CHEST_SLOTS
	bad["CHEST take chest slot %d" % Config.CHEST_SLOTS] = b
	b = NetProtocol.encode_inputs([door] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 1] = NetProtocol.OP_SIZES.size()
	bad["an op past CHEST"] = b
	b = NetProtocol.encode_inputs([d] as Array[NetProtocol.InputFrame])
	b[NetProtocol.INPUT_HEADER + 1 + 1 + 2 + 5] = Building.PIECE_CODES.size()
	bad["DEMOLISH having seen piece %d (none of Building.PIECE_CODES)" % Building.PIECE_CODES.size()] = b
	for label: String in bad:
		check(not NetProtocol.decode_inputs(bad[label]).ok, "refused: %s" % label)


func _check_inventory_codec_v8() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	inv.add(&"stone_a", 40)
	inv.add(&"bow_t1", 1)
	inv.add(&"armor_t1", 1)
	inv.stack_at(0).durability = 77
	inv.stack_at(2).durability = 0
	Gear.equip(inv, 3)  # the armour on (the slot is empty again)
	inv.armor.durability = 61
	# format-29: a piece's inscription (a rune, a second element) and tempered uses ride after its durability.
	inv.stack_at(0).rune = ItemStack.RUNE_MAX
	inv.stack_at(0).element2 = ItemStack.ELEMENT2_MAX
	inv.stack_at(0).stone = ItemStack.STONE_MAX
	inv.stack_at(0).tempered = Config.HAMMER_KEEPS
	inv.armor.rune = 2
	inv.armor.tempered = 1
	inv.select(2)
	var bytes: PackedByteArray = NetProtocol.encode_inventory(inv, 12345)
	check_eq(NetProtocol.GEAR_SLOT_BYTES, 7, "a slot that wears is 7 B: item, count, grade, durability (2), inscription, tempered uses")
	check_eq(bytes.size(), NetProtocol.INVENTORY_HEADER + 3 * (Config.INVENTORY_SLOTS + 6) + 4 * 3 + 1 + 1 + NetProtocol.seen_bytes(),
		"inventory = 6 + 3 B x (24 slots + format-29: six worn parts, the armour the first) + 4 B (durability; format-29: inscription, tempered uses) for each of the sword, the bow and the armour + format-29: the worn flags + (M13b) the seen bits")
	var back: NetProtocol.InventoryState = NetProtocol.decode_inventory(bytes)
	check(back.ok and back.ack == 12345 and back.selected == 2, "the inventory decodes")
	if back.ok:
		check(back.stacks[0].id == &"sword_t1" and back.stacks[0].durability == 77 and back.stacks[2].durability == 0
			and back.stacks[1].count == 40 and back.stacks[1].durability == 0, "durability rides with each gear stack (77, 0)")
		check(back.armor != null and back.armor.id == &"armor_t1" and back.armor.durability == 61, "the armour worn and its 61")
		check(back.stacks[0].rune == ItemStack.RUNE_MAX and back.stacks[0].element2 == ItemStack.ELEMENT2_MAX and back.stacks[0].stone == ItemStack.STONE_MAX and back.stacks[0].tempered == Config.HAMMER_KEEPS
			and not back.stacks[1].marked() and not back.stacks[2].marked() and back.armor.rune == 2 and back.armor.element2 == 0 and back.armor.stone == 0 and back.armor.tempered == 1,
			"format-29: rune 15, second element 3, rune stone 3 and tempered uses ride with the sword, the armour's too; the bow has none (%s | %s)" % [back.stacks[0], back.armor])
		var mine: Inventory = Inventory.new()
		SessionClient.take_inventory(mine, back, back.selected)
		check(mine.describe() == inv.describe() and Gear.describe(mine.armor) == Gear.describe(inv.armor) and Storage.same_stack(mine.armor, inv.armor)
			and Storage.same_stack(mine.stack_at(0), inv.stack_at(0)), "a client takes it whole (%s | %s)" % [mine.describe(), mine.armor])
	var empty: Inventory = Inventory.new()
	check_eq(NetProtocol.encode_inventory(empty, 0).size(), NetProtocol.INVENTORY_HEADER + 3 * (Config.INVENTORY_SLOTS + 6) + 1 + 1 + NetProtocol.seen_bytes(),
		"an empty inventory: no durability bytes (M13b: the seen bits; format-29: six worn parts and their flags)")
	var short_ok: int = 0
	for n: int in bytes.size():
		if NetProtocol.decode_inventory(bytes.slice(0, n)).ok:
			short_ok += 1
	check_eq(short_ok, 0, "every truncated inventory is refused")
	var cases: Dictionary[String, PackedByteArray] = {}
	var b: PackedByteArray = bytes.duplicate()
	b.encode_u16(NetProtocol.INVENTORY_HEADER + 3, Gear.max_durability(&"sword_t1") + 1)
	cases["a sword with more than its full durability"] = b
	b = bytes.duplicate()
	b.append(0)
	cases["a byte after the armour slot"] = b
	# format-29: the sword's inscription is the byte after its durability (header + 5), its tempered uses the next.
	b = bytes.duplicate()
	b[NetProtocol.INVENTORY_HEADER + 6] = Config.HAMMER_KEEPS + 1
	cases["a sword tempered %d times over" % (Config.HAMMER_KEEPS + 1)] = b
	b = bytes.duplicate()
	b[NetProtocol.INVENTORY_HEADER + 6] = 255
	cases["a sword tempered 255 times over"] = b
	var stone_armour: Inventory = Inventory.new()
	stone_armour.armor = ItemStack.new(&"stone_a", 3, ItemDB.Grade.NONE)
	cases["stones in the armour slot"] = NetProtocol.encode_inventory(stone_armour, 0)
	for label: String in cases:
		check(not NetProtocol.decode_inventory(cases[label]).ok, "inventory refused: %s" % label)


func _check_chest_edit_codec() -> void:
	var put: ItemStack = ItemStack.new(&"sword_t1", 1, 0, 33)
	put.rune = 9  # format-29: the slot's last two bytes: the inscription (a rune, a second element) and the tempered uses
	put.element2 = 2
	put.stone = 1
	put.tempered = 4
	var e: EditLog.WorldEdit = EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 15, put)
	var bytes: PackedByteArray = EditLog.encode_one(e, 9, Config.MAP_SURFACE)
	check_eq(bytes.size(), 18, "a chest slot edit is 18 B (format-29: 16 before the two bytes of a piece's cells)")
	check(EditLog.STACK_BYTES == 7 and bytes[EditLog.HEADER_SIZE + 11] == (9 | 2 << 4 | 1 << 6) and bytes[EditLog.HEADER_SIZE + 12] == 4,
		"a chest slot is 7 B; the inscription byte is rune | element << 4 | rune stone << 6, the tempered uses after it")
	var back: Array = EditLog.decode_one(bytes)
	var be: EditLog.WorldEdit = back[1]
	var idx: int = back[0]
	check(idx == 9 and be != null and be.kind == EditLog.Kind.CHEST and be.cell == Vector2i(62, 44) and be.value == 15
		and be.stack != null and be.stack.id == &"sword_t1" and be.stack.durability == 33, "the chest slot edit round trips")
	check(be != null and be.stack != null and be.stack.rune == 9 and be.stack.element2 == 2 and be.stack.stone == 1 and be.stack.tempered == 4 and Storage.same_stack(be.stack, put),
		"with its rune, second element, rune stone and tempered uses")
	var plain_edit: PackedByteArray = EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 15, ItemStack.new(&"sword_t1", 1, 0, 33)), 9, Config.MAP_SURFACE)
	check(plain_edit.size() == 18 and plain_edit[EditLog.HEADER_SIZE + 11] == 0 and plain_edit[EditLog.HEADER_SIZE + 12] == 0, "a piece with none: both bytes 0")
	var empty_e: Array = EditLog.decode_one(EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(1, 2), 0, null), 0))
	var ee: EditLog.WorldEdit = empty_e[1]
	var eidx: int = empty_e[0]
	check(eidx == 0 and ee != null and ee.stack == null, "an emptied slot round trips")
	var cases: Dictionary[String, PackedByteArray] = {}
	var b: PackedByteArray = bytes.duplicate()
	b[EditLog.HEADER_SIZE + 5] = Config.CHEST_SLOTS
	cases["slot %d" % Config.CHEST_SLOTS] = b
	b = bytes.duplicate()
	b.encode_u16(EditLog.HEADER_SIZE + 9, 121)
	cases["durability 121 on a sword"] = b
	b = bytes.duplicate()
	b[EditLog.HEADER_SIZE + 7] = 2
	cases["two swords in one slot"] = b
	b = bytes.duplicate()
	b[EditLog.HEADER_SIZE + 6] = ItemDB.count() + 1
	cases["an unknown item"] = b
	b = bytes.duplicate()
	b.append(0)
	cases["one byte too many"] = b
	b = EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(1, 2), 0, ItemStack.new(&"stone_a", 5, 0)), 0)
	b.encode_u16(EditLog.HEADER_SIZE + 9, 4)
	cases["durability on stones"] = b
	b = bytes.duplicate()
	b[EditLog.HEADER_SIZE + 12] = Config.HAMMER_KEEPS + 1
	cases["%d tempered uses (the most is %d)" % [Config.HAMMER_KEEPS + 1, Config.HAMMER_KEEPS]] = b
	for at: int in [11, 12]:
		b = EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(1, 2), 0, ItemStack.new(&"stone_a", 5, 0)), 0)
		b[EditLog.HEADER_SIZE + at] = 1
		cases["%s on stones" % ("an inscription" if at == 11 else "tempered uses")] = b
		b = EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(1, 2), 0, null), 0)
		b[EditLog.HEADER_SIZE + at] = 1
		cases["%s in an emptied slot" % ("an inscription" if at == 11 else "tempered uses")] = b
	check_eq(bytes.slice(0, bytes.size() - 2).size(), 16, "the edit of the builds before format-29 was two bytes shorter")
	cases["a chest slot edit of 16 B (the old size)"] = bytes.slice(0, bytes.size() - 2)
	for label: String in cases:
		var got: Array = EditLog.decode_one(cases[label])
		check_eq(got[0], -1, "chest slot edit refused: %s" % label)
	# Where it applies: a chest's top-left tile only.
	var data: WorldData = SurfaceGen.generate(SEED, Config.MAP_SIZE)
	data.put_placeable(Rect2i(62, 44, 3, 1), WorldData.PLACEABLE_CHEST)
	var st: ItemStack = ItemStack.new(&"stone_a", 30, ItemDB.Grade.NONE)
	check(not EditLog.apply_to_data(data, EditLog.WorldEdit.chest_slot(Vector2i(63, 44), 0, st)), "not on the chest's middle tile")
	check(not EditLog.apply_to_data(data, EditLog.WorldEdit.chest_slot(Vector2i(60, 44), 0, st)), "not on a tile with no chest")
	var hash_before: String = data.content_hash()
	check(EditLog.apply_to_data(data, EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 3, st)), "on its top-left tile")
	check(data.chest_at(Vector2i(62, 44)).slots[3] != null and data.chest_at(Vector2i(62, 44)).slots[3].count == 30
		and data.content_hash() != hash_before, "the slot holds 30 stones and the world hash covers it")
	check(EditLog.apply_to_data(data, EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 3, st)), "again: absolute, the same")
	check(EditLog.apply_to_data(data, EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 3, null)) and data.content_hash() == hash_before,
		"emptied: the hash of a world whose chests hold nothing")


func _check_snapshot_chests() -> void:
	var data: WorldData = SurfaceGen.generate(SEED, Config.MAP_SIZE)
	data.put_placeable(Rect2i(62, 44, 3, 1), WorldData.PLACEABLE_CHEST)
	data.put_placeable(Rect2i(66, 44, 3, 1), WorldData.PLACEABLE_CHEST)
	data.put_placeable(Rect2i(60, 52, 3, 1), WorldData.PLACEABLE_CHEST)  # an empty one: not carried
	data.chest_at(Vector2i(62, 44)).slots[0] = ItemStack.new(&"stone_a", 99, ItemDB.Grade.NONE)
	data.chest_at(Vector2i(62, 44)).slots[15] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 17)
	var plain_hash: String = data.content_hash()
	data.chest_at(Vector2i(62, 44)).slots[15].rune = ItemStack.RUNE_MAX  # format-29: a piece's cells in a chest
	data.chest_at(Vector2i(62, 44)).slots[15].element2 = ItemStack.ELEMENT2_MAX
	data.chest_at(Vector2i(62, 44)).slots[15].tempered = Config.HAMMER_KEEPS
	check(data.content_hash() != plain_hash, "format-29: a rune, a second element and tempered uses in a chest are in the world hash")
	data.chest_at(Vector2i(66, 44)).slots[4] = ItemStack.new(&"wild_healing", 3, ItemDB.Grade.FINE)
	data.chest_at(Vector2i(60, 52))
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(data)
	var cells: int = data.size.x * data.size.y
	check_eq(raw.size(), WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * cells + 2 + 2 + 2 * WorldSnapshot.CHEST_BYTES + 1 + 1 + 1 + 1 + 1,
		"the raw snapshot carries the two chests that hold something (%d B each; M8b: + the shop byte, 0 = none; M11c: + no zone, no collection; M12c: + no progress, no boss site)" % WorldSnapshot.CHEST_BYTES)
	var back: WorldData = WorldSnapshot.decode_raw(raw)
	check(back != null and back.content_hash() == data.content_hash(), "round trip: the same world hash (contents, durability)")
	if back != null:
		check(back.chests.size() == 2 and back.chest_at(Vector2i(62, 44)).slots[15].durability == 17,
			"two chests back, the armour's 17 kept")
		check(Storage.same_stack(back.chest_at(Vector2i(62, 44)).slots[15], data.chest_at(Vector2i(62, 44)).slots[15])
			and back.chest_at(Vector2i(62, 44)).slots[15].rune == ItemStack.RUNE_MAX and back.chest_at(Vector2i(62, 44)).slots[15].tempered == Config.HAMMER_KEEPS
			and not back.chest_at(Vector2i(62, 44)).slots[0].marked(), "format-29: and its rune, second element and tempered uses")
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(data)
	var un: WorldData = WorldSnapshot.unpack(packed.bytes, packed.raw_size)
	check(un != null and un.content_hash() == data.content_hash(), "packed and unpacked: the same")
	var at: int = WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * cells + 2
	var cases: Dictionary[String, PackedByteArray] = {}
	var b: PackedByteArray = raw.duplicate()
	b.encode_u16(at + 2, 63)
	cases["a chest key on the chest's middle tile"] = b
	b = raw.duplicate()
	b.encode_u16(at + 2 + WorldSnapshot.CHEST_BYTES, 62)
	cases["the same chest twice"] = b
	b = raw.duplicate()
	b.encode_u16(at + 2, 40)
	cases["a key with no chest"] = b
	b = raw.duplicate()
	b[at + 2 + 4 + 1] = 100
	cases["100 stones in a slot"] = b
	var armour_at: int = at + 2 + 4 + EditLog.STACK_BYTES * 15  # format-29: the first chest's last slot (the armour): 7 B, the cells its last two
	check(raw[armour_at] == ItemDB.index_of(&"armor_t1") + 1 and raw[armour_at + 5] == (ItemStack.RUNE_MAX | ItemStack.ELEMENT2_MAX << 4)
		and raw[armour_at + 6] == Config.HAMMER_KEEPS and raw[at + 2 + 4 + 5] == 0 and raw[at + 2 + 4 + 6] == 0, "the armour's cells are where the test expects them")
	b = raw.duplicate()
	b[armour_at + 6] = Config.HAMMER_KEEPS + 1
	cases["%d tempered uses" % (Config.HAMMER_KEEPS + 1)] = b
	b = raw.duplicate()
	b[at + 2 + 4 + 5] = 1
	cases["an inscription on stones"] = b
	b = raw.duplicate()
	b[at + 2 + 4 + 6] = 1
	cases["tempered uses on stones"] = b
	b = raw.duplicate()
	for i: int in WorldSnapshot.CHEST_BYTES - 4:
		b[at + 2 + WorldSnapshot.CHEST_BYTES + 4 + i] = 0
	cases["an empty chest carried"] = b
	b = raw.duplicate()
	b.encode_u16(at, 3)
	cases["a count beyond the bytes"] = b
	b = raw.slice(0, raw.size() - 1)
	cases["one byte short"] = b
	for label: String in cases:
		check(WorldSnapshot.decode_raw(cases[label]) == null, "snapshot refused: %s" % label)


## M7-rf: a floor piece laid or taken up is a cell edit on WorldData.Layer.FLOOR_PIECE (code 6): 11 B like every cell edit,
## round trip, applied under a wall (the wall's byte untouched); the bot waits for one with waitfloor (waitwall's "floor" is
## gone: no wall kind is a floor piece now).
func _check_floor_codec() -> void:
	var e: EditLog.WorldEdit = Building.edit_for(Building.STONE_FLOOR, Vector2i(64, 56))
	var bytes: PackedByteArray = EditLog.encode_one(e, 3, Config.MAP_SURFACE)
	check_eq(bytes.size(), 11, "a floor piece edit is an 11 B cell edit")
	check_eq(bytes[EditLog.HEADER_SIZE], 6, "its code: layer 6 (FLOOR_PIECE)")
	var got: Array = EditLog.decode_one(bytes)
	var ge: EditLog.WorldEdit = got[1]
	var gi: int = got[0]
	check(gi == 3 and ge != null and ge.kind == EditLog.Kind.CELL and ge.layer == WorldData.Layer.FLOOR_PIECE
		and ge.cell == Vector2i(64, 56) and ge.value == WorldData.FLOOR_PIECE_STONE, "it round trips (%s)" % (
		ge.describe() if ge != null else "refused"))
	check(ge != null and ge.describe().begins_with("floor_piece 64,56=1"), "described as the floor piece layer")
	var data: WorldData = SurfaceGen.generate(SEED, Config.MAP_SIZE)
	data.set_value(WorldData.Layer.WALL, Vector2i(64, 56), Walls.pack(Walls.KIND_STONE, 0))
	check(EditLog.apply_to_data(data, ge) and data.has_floor_piece(Vector2i(64, 56))
		and Walls.kind_at(data, Vector2i(64, 56)) == Walls.KIND_STONE, "applied under a standing wall: both there")
	var bot: NetBot = NetBot.new()
	check_eq(bot.parse("waitfloor:64,56,stone;waitfloor:64,56,none,30"), "", "the bot's waitfloor parses")
	# M7-rf review: and waits at run time (NetBot reads its machine's world): no floor piece yet, it stands; laid, it goes on
	# to the next, which stands until it is taken up.
	var wait: NetBot = NetBot.new()
	wait.parse("waitfloor:65,56,stone,600;waitfloor:65,56,none,600")
	wait.world = data
	for i: int in 5:
		wait.step()
	var stood: int = wait.index
	EditLog.apply_to_data(data, Building.edit_for(Building.STONE_FLOOR, Vector2i(65, 56)))
	wait.step()
	var went: int = wait.index
	for i2: int in 5:
		wait.step()
	var stood2: int = wait.index
	EditLog.apply_to_data(data, EditLog.WorldEdit.new(WorldData.Layer.FLOOR_PIECE, Vector2i(65, 56), WorldData.FLOOR_PIECE_NONE))
	wait.step()
	check([stood, went, stood2, wait.finished] == [0, 1, 1, true],
		"waitfloor waits for the floor piece, then for none (index %d -> %d -> %d, finished %s)" % [stood, went, stood2,
		wait.finished])
	check(not NetBot.new().parse("waitwall:64,56,floor").is_empty(), "waitwall has no floor kind now")
	check(not NetBot.new().parse("waitfloor:64,56,wood").is_empty(), "nor waitfloor an unknown piece")


# --- the host against a malicious client -------------------------------------------------------------------------------

func _check_build_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var c: Client = await _join_quiet(r, 101, "miner", feet_in(Vector2i(66, 54)))
	var b: Client = await _join_quiet(r, 102, "archer", feet_in(Vector2i(70, 54)))
	var m: NetMember = hm(r, c)
	var mb: NetMember = hm(r, b)
	m.player.inventory.clear()
	give(m, &"stone_wall", 40)
	give(m, &"door", 4)
	var here: Vector2i = Aim.feet_cell(m.player.sim_position)
	var edits: int = r.s.log_for(Config.MAP_SURFACE).size()
	# Out of reach: 2, 3 and 40 tiles off; outside the map.
	for far: Vector2i in [here + Vector2i(0, -2), here + Vector2i(3, 0), here + Vector2i(40, 0), Vector2i(-1, 3)]:
		refill(m)
		run_one(r, m, req(NetProtocol.Op.USE, far, 0))
	check_eq(m.refused(WorldItems.WHY_REACH), 3, "a wall 2, 3 and 40 tiles away: out of reach (the host measures from its player)")
	check_eq(m.refused(WorldItems.WHY_OUTSIDE) + m.refused(WorldItems.WHY_REACH), 4, "and one off the map is refused too")
	# On a spot where players appear: a spawn slot (61,50), the entrance's arrival (73,48).
	for spot: Vector2i in [Vector2i(61, 50), Vector2i(73, 48)]:
		m.player.teleport(feet_in(spot + Vector2i(1, -1)))
		refill(m)
		run_one(r, m, req(NetProtocol.Op.USE, spot, 0))
	check_eq(m.refused(WorldItems.WHY_RESERVED), 2, "a wall on a spawn slot and on the entrance's arrival point: where players appear")
	# On another player, next to one (M7c clearance), clear of it.
	m.player.teleport(feet_in(Vector2i(66, 54)))
	mb.player.teleport(feet_in(Vector2i(67, 56)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Vector2i(67, 55), 0))
	check_eq(m.refused(WorldItems.WHY_BODY), 1, "a wall whose face covers the archer's feet: someone stands there")
	mb.player.teleport(feet_in(Vector2i(68, 57)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Vector2i(67, 55), 0))
	check_eq(m.refused(Building.WHY_NEAR), 1, "the archer a tile off the face: someone is too close (M7c)")
	mb.player.teleport(feet_in(Vector2i(70, 58)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Vector2i(67, 55), 0))
	check_eq(Walls.kind_at(data, Vector2i(67, 55)), Walls.KIND_STONE, "%d px clear of the archer: built" % roundi(Config.BLOCK_CLEARANCE_PX))
	check_eq(m.player.inventory.count_of(&"stone_wall"), 40 - Config.BUILD_COST_OUTSIDE_LIGHT, "for %d outside the light" % (
		Config.BUILD_COST_OUTSIDE_LIGHT))
	check_eq(r.s.log_for(Config.MAP_SURFACE).size(), edits + 1, "one edit only (every refusal changed nothing)")
	# Another map, while down.
	refill(m)
	var wrong: NetProtocol.InputFrame = req(NetProtocol.Op.USE, Vector2i(65, 55), 0)
	wrong.map = Config.MAP_DUNGEON
	run_one(r, m, wrong)
	check_eq(m.refused(WorldItems.WHY_WRONG_MAP), 1, "a wall aimed on the dungeon: wrong map")
	# Spam: ten in one tick: four pay the budget, six are "rate".
	var rate_before: int = m.refused("rate")
	for t: int in Config.NET_OP_BURST * Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	var reach_before: int = m.refused(WorldItems.WHY_REACH)
	for i: int in 10:
		m.player.begin_tick()
		r.host.run_frame(m, req(NetProtocol.Op.USE, here + Vector2i(5, 0), 0))
	check_eq(m.refused("rate") - rate_before, 10 - Config.NET_OP_BURST, "ten builds in one tick: %d rate" % (10 - Config.NET_OP_BURST))
	check_eq(m.refused(WorldItems.WHY_REACH) - reach_before, Config.NET_OP_BURST, "the %d on the budget checked (out of reach)" % (
		Config.NET_OP_BURST))
	# Demolish: a dungeon wall (mined, not taken down), nothing, out of reach, the wall it built.
	var dm: Client = await _join_quiet(r, 103, "cleric", feet_in(Vector2i(70, 50)))
	var md: NetMember = hm(r, dm)
	r.host.move_to_map(md, Config.MAP_DUNGEON)
	var dd: WorldData = r.dungeon.data
	var rock: Vector2i = Vector2i(-1, -1)
	var arrive: Vector2i = Aim.feet_cell(md.player.sim_position)
	for y: int in range(arrive.y - 1, 0, -1):
		if Walls.is_natural(dd, Vector2i(arrive.x - 3, y)):
			rock = Vector2i(arrive.x - 3, y)
			break
	md.player.teleport(feet_in(rock + Vector2i(1, 1)))
	refill(md)
	var dw: NetProtocol.InputFrame = req(NetProtocol.Op.DEMOLISH, rock)
	dw.map = Config.MAP_DUNGEON
	run_one(r, md, dw)
	check_eq(md.refused(Building.WHY_NATURAL), 1, "right-click on a dungeon wall %s: a dungeon wall is mined" % rock)
	check(Walls.is_natural(dd, rock), "the dungeon wall stands")
	# Audit 12-11 #13: a piece built in the dungeon (Config.BUILD_IN_DUNGEON; SessionHost._build's reserved feet are the surface's only).
	give(md, &"stone_floor", 4)
	var spot: Vector2i = Vector2i(-1, -1)
	var stand: Vector2i = Vector2i(-1, -1)
	for dx: int in range(2, 9):
		var f: Vector2i = stand_for(dd, Building.STONE_FLOOR, arrive + Vector2i(dx, 0))
		if f.x >= 0 and spot.x < 0:
			spot = arrive + Vector2i(dx, 0)
			stand = f
	md.player.teleport(feet_in(stand))
	refill(md)
	var built: int = r.host.builds_done
	var dedits: int = r.s.log_for(Config.MAP_DUNGEON).size()
	run_one(r, md, _op(NetProtocol.Op.USE, Config.MAP_DUNGEON, spot, slot_of(md.player.inventory, &"stone_floor")))
	check(spot.x >= 0 and r.host.builds_done == built + 1 and r.s.log_for(Config.MAP_DUNGEON).size() == dedits + 1
		and md.player.inventory.count_of(&"stone_floor") < 4, "a floor piece built in the dungeon at %s (refusals %s)" % [spot, md.ops_refused])
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DEMOLISH, Aim.feet_cell(m.player.sim_position) + Vector2i(-1, 0)))
	check_eq(m.refused(Building.WHY_NOT_BUILT), 1, "right-click on bare grass: nothing built there")
	# M7-fix: exact counts (the reach refusals above already made ">= n" true) and the wrong map.
	var reach_d: int = m.refused(WorldItems.WHY_REACH)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DEMOLISH, Vector2i(67, 55) + Vector2i(3, 0)))
	check_eq(m.refused(WorldItems.WHY_REACH) - reach_d, 1, "right-click 3 tiles off: out of reach (from the host's player)")
	var wrong_d: int = m.refused(WorldItems.WHY_WRONG_MAP)
	var dmap: NetProtocol.InputFrame = req(NetProtocol.Op.DEMOLISH, Vector2i(67, 55))
	dmap.map = Config.MAP_DUNGEON
	refill(m)
	run_one(r, m, dmap)
	check(m.refused(WorldItems.WHY_WRONG_MAP) - wrong_d == 1 and Walls.kind_at(data, Vector2i(67, 55)) == Walls.KIND_STONE,
		"a right-click aimed on the dungeon: wrong map, the wall stands")
	# M7-rf review: a DEMOLISH names the piece its sender saw on top; any other is refused, the wall stands.
	var changed_d: int = m.refused(Building.WHY_TOP_CHANGED)
	for seen: int in [0, Building.piece_code(Building.DOOR), Building.piece_code(Building.STONE_FLOOR),
			Building.piece_code(Building.LANTERN)]:
		var dseen: NetProtocol.InputFrame = req(NetProtocol.Op.DEMOLISH, Vector2i(67, 55))
		dseen.piece = seen
		refill(m)
		run_one(r, m, dseen)
	check(m.refused(Building.WHY_TOP_CHANGED) - changed_d == 4 and Walls.kind_at(data, Vector2i(67, 55)) == Walls.KIND_STONE,
		"a right-click that saw nothing, a door, a floor piece or a lantern there: the top piece changed, the wall stands")
	var dwall: NetProtocol.InputFrame = req(NetProtocol.Op.DEMOLISH, Vector2i(67, 55))
	dwall.piece = Building.piece_code(Building.STONE_WALL)
	refill(m)
	run_one(r, m, dwall)
	check(Walls.kind_at(data, Vector2i(67, 55)) == Walls.KIND_NONE and m.player.inventory.count_of(&"stone_wall") >= 39,
		"its own wall taken down (it saw the wall), one piece back")
	# Doors: out of reach, closing on someone near (M7c), closing with them farther.
	refill(m)
	m.player.teleport(feet_in(Vector2i(66, 54)))
	run_one(r, m, req(NetProtocol.Op.USE, Vector2i(67, 53), slot_of(m.player.inventory, &"door")))
	check(Walls.is_door(data, Vector2i(67, 53)), "a door built at (67,53) (refusals %s)" % m.ops_refused)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DOOR, Vector2i(67, 53)))
	check(Walls.is_open_door(data, Vector2i(67, 53)), "F opened it")
	mb.player.teleport(feet_in(Vector2i(67, 55)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DOOR, Vector2i(67, 53)))
	check(m.refused(Building.WHY_NEAR) == 2 and Walls.is_open_door(data, Vector2i(67, 53)),
		"the archer a tile below the doorway: closing refused, someone is too close (M7c)")
	mb.player.teleport(feet_in(Vector2i(67, 54)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DOOR, Vector2i(67, 53)))
	check(m.refused(Building.WHY_DOORWAY) == 1 and Walls.is_open_door(data, Vector2i(67, 53)), "in the doorway: someone stands in the doorway")
	mb.player.teleport(feet_in(Vector2i(70, 58)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DOOR, Vector2i(67, 53)))
	check(Walls.is_door(data, Vector2i(67, 53)) and not Walls.is_open_door(data, Vector2i(67, 53)), "farther away: it closes")
	var reach_f: int = m.refused(WorldItems.WHY_REACH)
	m.player.teleport(feet_in(Vector2i(67, 56)))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DOOR, Vector2i(67, 53)))
	check(m.refused(WorldItems.WHY_REACH) - reach_f == 1 and not Walls.is_open_door(data, Vector2i(67, 53)),
		"F on a door 3 tiles off: out of reach (from the host's player), still closed")
	m.player.teleport(feet_in(Vector2i(66, 54)))
	# R124: the same request at a lantern that was put out lights it, for everybody.
	var lantern: Vector2i = Vector2i(65, 54)
	var stood: int = data.get_value(WorldData.Layer.PLACEABLE, lantern)
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lantern, WorldData.PLACEABLE_LANTERN_OUT), Config.MAP_SURFACE)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DOOR, lantern))
	check(stood == WorldData.PLACEABLE_NONE and data.get_value(WorldData.Layer.PLACEABLE, lantern) == WorldData.PLACEABLE_LANTERN, "F lit the lantern that was out")
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lantern, WorldData.PLACEABLE_NONE), Config.MAP_SURFACE)
	var wrong_f: int = m.refused(WorldItems.WHY_WRONG_MAP)
	var fmap: NetProtocol.InputFrame = req(NetProtocol.Op.DOOR, Vector2i(67, 53))
	fmap.map = Config.MAP_DUNGEON
	refill(m)
	run_one(r, m, fmap)
	check(m.refused(WorldItems.WHY_WRONG_MAP) - wrong_f == 1 and not Walls.is_open_door(data, Vector2i(67, 53)),
		"F on a door aimed on the dungeon: wrong map, still closed")
	# M7-fix: a wall on a live heretic's feet (bodies_but: the heretics too) and on the spawn slots around where a carried
	# altar was picked up (carried_reserved_feet) is refused on the host.
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = arena.spawn_heretic(feet_in(Vector2i(68, 58)))
	m.player.teleport(feet_in(Vector2i(67, 58)))
	var body_before: int = m.refused(WorldItems.WHY_BODY)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Vector2i(68, 57), 0))
	check(m.refused(WorldItems.WHY_BODY) - body_before == 1 and Walls.kind_at(data, Vector2i(68, 57)) == Walls.KIND_NONE,
		"a wall whose face covers a live heretic's feet: someone stands there")
	h.hp = 0
	arena.heretics.erase(h)
	r.host.altar_home = data.altar_rect
	var home_slot: Vector2i = Walls.NO_CELL
	for sf: Vector2 in AltarMove.slot_feet(data.altar_rect):
		var taken: bool = false
		for q: Player in r.host.players_on(Config.MAP_SURFACE):
			taken = taken or Aim.feet_cell(q.sim_position).distance_to(Aim.feet_cell(sf)) < 3.0
		if not taken and home_slot == Walls.NO_CELL:
			home_slot = Aim.feet_cell(sf)
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(data):
		r.host.apply_world_edit(e, Config.MAP_SURFACE)
	check(not r.host.carried_reserved_feet().is_empty(), "the altar carried: its home's spawn slots are kept clear")
	m.player.teleport(feet_in(home_slot + Vector2i(1, -1)))
	var res_before: int = m.refused(WorldItems.WHY_RESERVED)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, home_slot, 0))
	check(m.refused(WorldItems.WHY_RESERVED) - res_before == 1 and Walls.kind_at(data, home_slot) == Walls.KIND_NONE,
		"a wall on a spawn slot of the carried altar's home %s: where players appear (%s)" % [home_slot, m.ops_refused])
	for e2: EditLog.WorldEdit in AltarMove.place_edits(r.host.altar_home):
		r.host.apply_world_edit(e2, Config.MAP_SURFACE)
	r.host.altar_home = Rect2i()
	m.player.teleport(feet_in(Vector2i(66, 54)))
	# Carrying the altar: a right-click is refused (offline Main.demolish refuses it too).
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Vector2i(65, 55), 0))
	m.player.set_carrying_altar(true)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.DEMOLISH, Vector2i(65, 55)))
	check(m.refused(AltarMove.WHY_CARRYING) == 1, "carrying the altar: right-click refused, carrying the altar (%s)" % m.ops_refused)
	m.player.set_carrying_altar(false)
	# While down: a build, a door, a right-click are "down".
	m.player.take_hit(Config.PLAYER_HP_MAX)
	var down_before: int = m.refused(SessionHost.WHY_DOWN)
	for op: int in [NetProtocol.Op.USE, NetProtocol.Op.DOOR, NetProtocol.Op.DEMOLISH]:
		refill(m)
		run_one(r, m, req(op, Vector2i(67, 53), 0))
	check_eq(m.refused(SessionHost.WHY_DOWN) - down_before, 3, "down: build, door and right-click refused")
	_tick(r, 3)
	check(worlds_agree(r), "every client's world = the host's")
	_free_rig(r)


func _check_gear_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var c: Client = await _join_quiet(r, 101, "miner", feet_in(Vector2i(63, 52)))
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	# Armour it does not have: an empty slot, a slot of stones, none worn to take off.
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, 0))
	give(m, &"stone_a", 5)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, 0))
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, NetProtocol.ARMOR_OFF))
	check(m.refused(Gear.WHY_EMPTY) == 1 and m.refused(Gear.WHY_NOT_ARMOR) == 1 and m.refused(Gear.WHY_NO_ARMOR) == 1,
		"armour from an empty slot, stones as armour, taking off none: refused (%s)" % m.ops_refused)
	check(m.player.inventory.armor == null, "nothing worn")
	# Put on, take off with a full inventory (refused), with room.
	give(m, &"armor_t1", 1)
	var slot: int = slot_of(m.player.inventory, &"armor_t1")
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, slot))
	check(m.player.inventory.armor != null and m.player.inventory.armor.id == &"armor_t1", "the armour on")
	for i: int in m.player.inventory.size():
		if m.player.inventory.stack_at(i) == null:
			m.player.inventory.slots[i] = ItemStack.new(&"stone_b", 1, ItemDB.Grade.NONE)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, NetProtocol.ARMOR_OFF))
	check(m.refused(Gear.WHY_FULL) == 1 and m.player.inventory.armor != null, "taking it off into a full inventory: refused")
	m.player.inventory.remove(5, 1)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, NetProtocol.ARMOR_OFF))
	check(m.player.inventory.armor == null and m.player.inventory.count_of(&"armor_t1") == 1, "with room: off, in slot 5")
	# Spam: ten ARMOR in one tick, four on the budget.
	var rate_before: int = m.refused("rate")
	for t: int in Config.NET_OP_BURST * Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	for i: int in 10:
		m.player.begin_tick()
		r.host.run_frame(m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, 5 if i % 2 == 0 else NetProtocol.ARMOR_OFF))
	check_eq(m.refused("rate") - rate_before, 10 - Config.NET_OP_BURST, "ten ARMOR in one tick: %d rate" % (10 - Config.NET_OP_BURST))
	# Down: taking it off works, putting it on is refused (offline the click puts it on only when free).
	if m.player.inventory.armor == null:
		refill(m)
		run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, slot_of(m.player.inventory, &"armor_t1")))
	m.player.take_hit(Config.PLAYER_HP_MAX)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, NetProtocol.ARMOR_OFF))
	var down_before: int = m.refused(SessionHost.WHY_DOWN)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, slot_of(m.player.inventory, &"armor_t1")))
	check(m.player.inventory.armor == null and m.refused(SessionHost.WHY_DOWN) == down_before + 1,
		"down: taking it off works, putting it on is refused (down)")
	m.player.revive_now()
	# M7-fix: putting it on while an action plays (busy) or while carrying the altar is refused on the host (offline the
	# click puts it on only when free too).
	m.player.inventory.clear()
	give(m, &"sword", 1)
	give(m, &"armor_t1", 1)
	var arm: int = slot_of(m.player.inventory, &"armor_t1")
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Aim.feet_cell(m.player.sim_position) + Vector2i(1, 0),
		slot_of(m.player.inventory, &"sword")))
	var busy_before: int = m.refused(SessionHost.WHY_BUSY)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, arm))
	check(m.player.action_anim >= 0 and m.player.inventory.armor == null and m.refused(SessionHost.WHY_BUSY) == busy_before + 1,
		"armour on while a sword swing plays: busy, not worn")
	run_empty(r, m, PlayerSim.action_ticks(RigData.Anim.SWORD))
	m.player.set_carrying_altar(true)
	var carry_before: int = m.refused(AltarMove.WHY_CARRYING)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, arm))
	check(m.player.inventory.armor == null and m.refused(AltarMove.WHY_CARRYING) == carry_before + 1,
		"armour on while carrying the altar: refused, not worn")
	m.player.set_carrying_altar(false)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.ARMOR, Vector2i.ZERO, arm))
	check(m.player.inventory.armor != null, "free again: worn")
	# Repairs at an anvil the host placed. M7-rf (the human's decision): Config.GEAR_REPAIR_AT_ANVIL is on and anyone repairs
	# at the higher common cost, two ingots (Config.GEAR_REPAIR_COST_ANYONE). The switch turned off for one check (put back):
	# refused. Then no material, nothing worn, one ingot (missing inputs), far from the anvil, then done for two.
	check(Gear.repair_on and Config.GEAR_REPAIR_AT_ANVIL, "repair at the anvil is on (M7-rf, the human's decision)")
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(62, 51), WorldData.PLACEABLE_ANVIL))
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(63, 51), WorldData.PLACEABLE_ANVIL))
	m.player.inventory.clear()
	give(m, &"sword_t1", 1)
	give(m, &"ingot_iron", 2)
	m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability = 40
	m.player.teleport(feet_in(Vector2i(63, 52)))
	Gear.repair_on = false
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"repair_sword_t1"))
	check(m.refused(Crafting.WHY_NO_REPAIR) == 1 and m.player.inventory.count_of(&"ingot_iron") == 2
		and m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability == 40,
		"repair switched off: refused at the anvil, the sword and the ingots as they were")
	Gear.repair_on = Config.GEAR_REPAIR_AT_ANVIL
	m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability = 40
	m.player.inventory.remove(slot_of(m.player.inventory, &"ingot_iron"), 2)  # seen, not held
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"repair_sword_t1"))
	check(m.refused(Crafting.WHY_MISSING) == 1 and m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability == 40,
		"a repair with no iron ingot: missing inputs, the sword as it was")
	m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability = 120
	give(m, &"ingot_iron", 2)
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"repair_sword_t1"))
	check(m.refused(Crafting.WHY_NOTHING_TO_REPAIR) == 1 and m.player.inventory.count_of(&"ingot_iron") == 2,
		"a repair with nothing worn: nothing to repair, the ingots kept")
	m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability = 40
	m.player.inventory.remove(slot_of(m.player.inventory, &"ingot_iron"), 1)
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"repair_sword_t1"))
	check(m.refused(Crafting.WHY_MISSING) == 2 and m.player.inventory.count_of(&"ingot_iron") == 1
		and m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability == 40,
		"a repair with one iron ingot (the cost is two): missing inputs, the sword and the ingot as they were")
	give(m, &"ingot_iron", 1)
	m.player.teleport(feet_in(Vector2i(63, 56)))
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"repair_sword_t1"))
	check_eq(m.refused(Crafting.WHY_NO_STATION), 1, "a repair 5 tiles from the anvil: no station")
	m.player.teleport(feet_in(Vector2i(63, 52)))
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"repair_sword_t1"))
	check(m.player.inventory.stack_at(slot_of(m.player.inventory, &"sword_t1")).durability == 120
		and m.player.inventory.count_of(&"ingot_iron") == 0, "at the anvil: repaired to 120 for the two ingots")
	# M7-fix: Config.GEAR_BROKEN_UNUSABLE is the host's rule too (turned on for this check through Gear.broken_unusable, put
	# back): a broken tier-1 sword's USE is refused on the host; off, it swings as the basic sword.
	var bs: int = slot_of(m.player.inventory, &"sword_t1")
	m.player.inventory.stack_at(bs).durability = 0
	Gear.broken_unusable = true
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Aim.feet_cell(m.player.sim_position) + Vector2i(1, 0), bs))
	check(m.refused(Gear.WHY_BROKEN) == 1 and m.player.action_anim < 0, "broken unusable on: the broken sword's swing refused (broken)")
	Gear.broken_unusable = Config.GEAR_BROKEN_UNUSABLE
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, Aim.feet_cell(m.player.sim_position) + Vector2i(1, 0), bs))
	check(m.player.action_anim >= 0 and m.refused(Gear.WHY_BROKEN) == 1, "off (Config): it swings, as the basic sword")
	run_empty(r, m, PlayerSim.action_ticks(RigData.Anim.SWORD))
	# A hand recipe needs no station (the axe from two stones, anywhere).
	give(m, &"stone_a", 2)
	m.player.teleport(feet_in(Vector2i(70, 60)))
	refill(m)
	run_one(r, m, _craft(Config.MAP_SURFACE, &"axe"))
	check_eq(m.player.inventory.count_of(&"axe"), 1, "the axe by hand, far from any station")
	_free_rig(r)


func _check_chest_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var c: Client = await _join_quiet(r, 101, "miner", feet_in(CHEST_FEET))
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	give(m, &"storage_chest", 1)
	refill(m)
	run_one(r, m, req(NetProtocol.Op.USE, CHEST_AT, 0))
	var key: Vector2i = CHEST_AT + Vector2i(-1, 0)
	check(data.get_value(WorldData.Layer.PLACEABLE, CHEST_AT) == WorldData.PLACEABLE_CHEST and data.footprint_at(CHEST_AT).position == key,
		"the host placed the client's chest in the light (refusals %s)" % m.ops_refused)
	give(m, &"stone_a", 99)
	give(m, &"stone_a", 50)
	var stones: int = m.player.inventory.count_of(&"stone_a")
	# A tile with no chest; an empty slot; from too far.
	refill(m)
	run_one(r, m, chest_req(CHEST_AT + Vector2i(0, -1), false, 0))
	check_eq(m.refused(Storage.WHY_NO_CHEST), 1, "a CHEST request on a tile with no chest: no chest there")
	refill(m)
	run_one(r, m, chest_req(CHEST_AT, true, 0))
	check_eq(m.refused(Storage.WHY_EMPTY), 1, "taking an empty chest slot: empty slot")
	refill(m)
	run_one(r, m, chest_req(CHEST_AT, false, slot_of(m.player.inventory, &"stone_a")))
	check(data.chest_at(key).slots[0] != null and data.chest_at(key).slots[0].count == 99, "stored 99 stones")
	m.player.teleport(feet_in(CHEST_FEET + Vector2i(0, -2)))
	refill(m)
	run_one(r, m, chest_req(CHEST_AT, true, 0))
	check(m.refused(Storage.WHY_REACH) == 1 and data.chest_at(key).slots[0].count == 99,
		"taking from 3 tiles off the chest (%d is the reach): out of reach, the chest unchanged" % Config.STATION_REACH_TILES)
	m.player.teleport(feet_in(CHEST_FEET))
	# Another map, while down; a full chest.
	refill(m)
	var wrong: NetProtocol.InputFrame = chest_req(CHEST_AT, true, 0)
	wrong.map = Config.MAP_DUNGEON
	run_one(r, m, wrong)
	check_eq(m.refused(WorldItems.WHY_WRONG_MAP), 1, "a CHEST request naming the dungeon: wrong map")
	for i: int in Config.CHEST_SLOTS:
		data.chest_at(key).slots[i] = ItemStack.new(&"stone_b", 99, ItemDB.Grade.NONE)
	refill(m)
	run_one(r, m, chest_req(CHEST_AT, false, slot_of(m.player.inventory, &"stone_a")))
	check_eq(m.refused(Storage.WHY_CHEST_FULL), 1, "storing into a full chest: chest full")
	check_eq(m.player.inventory.count_of(&"stone_a") + 99, stones, "the stones the full chest refused stayed in the inventory")
	# Spam.
	var rate_before: int = m.refused("rate")
	for t: int in Config.NET_OP_BURST * Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	for i: int in 10:
		m.player.begin_tick()
		r.host.run_frame(m, chest_req(CHEST_AT, true, i % Config.CHEST_SLOTS))
	check_eq(m.refused("rate") - rate_before, 10 - Config.NET_OP_BURST, "ten CHEST in one tick: %d rate" % (10 - Config.NET_OP_BURST))
	_free_rig(r)


func _check_chop_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	check_eq(data.get_value(WorldData.Layer.PLACEABLE, TREE), WorldData.PLACEABLE_TREE, "seed 1 has a tree at (83,52)")
	var c: Client = await _join_quiet(r, 101, "herbalist", feet_in(TREE_FEET))
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	give(m, &"pickaxe", 1)
	give(m, &"axe", 1)
	# Without an axe: the pickaxe swings at the trunk (an attack swing: no wall), nothing is chopped.
	run_one(r, m, req(NetProtocol.Op.USE, TREE, 0))
	run_empty(r, m, PlayerSim.action_ticks(RigData.Anim.PICKAXE))
	var chops: int = m.ops_done.get("chop", 0)
	check(data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_TREE and r.host.forest_of(0).hits.size() == 0
		and chops == 0, "a pickaxe swing at the tree chops nothing")
	# Out of reach: the axe's use 3 tiles off is refused; aimed beside the tree it swings at nothing.
	run_one(r, m, req(NetProtocol.Op.USE, TREE + Vector2i(3, 0), 1))
	check_eq(m.refused(WorldItems.WHY_REACH), 1, "an axe use 3 tiles off: out of reach")
	run_one(r, m, req(NetProtocol.Op.USE, TREE_FEET + Vector2i(1, 0), 1))
	run_empty(r, m, PlayerSim.action_ticks(RigData.Anim.AXE))
	check_eq(missed(m, Forest.WHY_NO_TREE), 1, "an axe swing at the grass beside it: no tree there")
	# Spam: an axe USE on every frame of one swing starts one swing; the tree takes one hit.
	var busy_before: int = m.refused("busy")
	var ticks: int = PlayerSim.action_ticks(RigData.Anim.AXE)
	for i: int in ticks:
		run_one(r, m, req(NetProtocol.Op.USE, TREE, 1))
	check_eq(m.refused("busy") - busy_before, ticks - 1, "%d axe uses in one swing: %d busy" % [ticks, ticks - 1])
	check_eq(r.host.forest_of(0).hits.get(TREE, 0), 1, "the tree took one hit")
	check(c.surface.data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_TREE, "the client still sees the tree")
	_free_rig(r)


# --- flows ---------------------------------------------------------------------------------------------------------------

## Two players build the room (the host most walls by clicks, the client two through the wire), the host puts the door in
## from inside, opens it and walks out; both walk in through the door. Then the door does not close on the client near it,
## closes on it farther away, and the client walks into the closed door exactly as the host has it. A heretic outside the
## closed room never gets in or hurts anyone. With a 3-tick one-way delay.
func _check_room_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var data: WorldData = r.surface.data
	var hp: Player = r.s.local.player
	hp.inventory.clear()
	give(r.s.local, &"stone_wall", 60)
	give(r.s.local, &"door", 2)
	var c: Client = _join(r, 101, "miner", feet_in(Vector2i(66, 65)), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	give(m, &"stone_wall", 10)
	_tick(r, 2 * r.delay + 2)
	var cinv: Inventory = c.s.local.player.inventory
	check_eq(cinv.count_of(&"stone_wall"), 10, "the client holds its walls (the host's inventory)")
	# The client's two walls: walk, aim, click (the frame's USE goes to the host).
	var wall_slot: int = slot_of(cinv, &"stone_wall") + 1
	# The east one first from below-right, then around (row 63) to below-left of the other: a wall's face blocks the row.
	var pause: int = 2 * r.delay + 4
	var script: String = ("select:%d;walkto:%d,%d;aimat:%d,%d;use:1;wait:%d;walkto:66,63;walkto:63,63;walkto:%d,%d;" +
		"aimat:%d,%d;use:1;wait:%d;walkto:63,63;walkto:68,66") % [wall_slot, CLIENT_STANDS[1].x, CLIENT_STANDS[1].y,
		CLIENT_WALLS[1].x, CLIENT_WALLS[1].y, pause, CLIENT_STANDS[0].x, CLIENT_STANDS[0].y, CLIENT_WALLS[0].x, CLIENT_WALLS[0].y, pause]
	bot_run(r, c, script, 1200)
	for w: Vector2i in CLIENT_WALLS:
		check_eq(Walls.kind_at(data, w), Walls.KIND_STONE, "the client's wall at %s stands on the host" % w)
	check_eq(m.ops_done.get("build", 0), 2, "two builds by the client")
	# The host builds the rest from outside, the door from inside.
	var host_built: int = 0
	for w2: Vector2i in room_walls():
		if Walls.is_wall(data, w2):
			continue
		if host_builds(r, Building.STONE_WALL, w2):
			host_built += 1
	check_eq(host_built, room_walls().size() - CLIENT_WALLS.size(), "the host built the other %d walls" % (
		room_walls().size() - CLIENT_WALLS.size()))
	hp.teleport(feet_in(INSIDE_DOOR))
	press(r, _select(slot_of(hp.inventory, &"door")))
	press(r, click_at(centre_of(DOOR_CELL)))
	check(Walls.is_door(data, DOOR_CELL) and not Walls.is_open_door(data, DOOR_CELL), "the host put the door in from inside")
	_tick(r, 2 * r.delay + 2)
	check(worlds_agree(r), "the client's world = the host's: the room with its door")
	check_eq(c.surface.builds.verify().get("mismatches", -1), 0, "the client draws the room = its data")
	# The host opens it, walks out; both walk in through the doorway.
	press(r, f_at(DOOR_CELL))
	check(Walls.is_open_door(data, DOOR_CELL), "F from inside opened it (a DOOR request)")
	host_run(r, "walkto:61,63;walkto:63,64")
	check_eq(Aim.feet_cell(hp.sim_position), Vector2i(63, 64), "the host walked out through the doorway")
	_tick(r, 2 * r.delay + 2)
	bot_run(r, c, "walkto:%d,%d;walkto:%d,%d;walkto:%d,%d" % [OUTSIDE_NEAR.x, OUTSIDE_NEAR.y, INSIDE_DOOR.x, INSIDE_DOOR.y,
		INSIDE_FAR.x, INSIDE_FAR.y], 900)
	host_run(r, "walkto:61,63;walkto:61,60;walkto:62,60")
	_tick(r, 2 * r.delay + 4)
	check(Aim.feet_cell(m.player.sim_position) == INSIDE_FAR and Aim.feet_cell(c.s.local.player.sim_position) == INSIDE_FAR,
		"the client walked in through the door (host %s, predicted %s)" % [Aim.feet_cell(m.player.sim_position),
		Aim.feet_cell(c.s.local.player.sim_position)])
	check_eq(Aim.feet_cell(hp.sim_position), Vector2i(62, 60), "the host walked in too")
	check_prediction("room: walking in", c)
	check_no_jump("room: building and walking in", c)
	# The door does not close on the client near it; it closes once the client is farther; the client walks into it.
	bot_run(r, c, "walkto:%d,%d;walkto:%d,%d;walkto:%d,%d" % [INSIDE_DOOR.x, INSIDE_DOOR.y, OUTSIDE_NEAR.x, OUTSIDE_NEAR.y,
		OUTSIDE_NEAR.x, OUTSIDE_NEAR.y], 600)
	press(r, f_at(DOOR_CELL))
	check(Walls.is_open_door(data, DOOR_CELL) and r.s.local.refused(Building.WHY_NEAR) == 1,
		"the client right below the doorway: the door does not close (someone is too close)")
	bot_run(r, c, "walkto:%d,%d" % [OUTSIDE_FAR.x, OUTSIDE_FAR.y], 300)
	_tick(r, 2 * r.delay + 2)
	press(r, f_at(DOOR_CELL))
	check(Walls.is_door(data, DOOR_CELL) and not Walls.is_open_door(data, DOOR_CELL), "the client farther away: it closes")
	var corrections_before: int = c.s.client.prediction.corrections
	bot_run(r, c, "walkto:%d,%d,150" % [INSIDE_DOOR.x, INSIDE_DOOR.y], 160)
	_tick(r, 2 * r.delay + 4)
	var blocked_at: Vector2 = m.player.sim_position
	var edge: float = (DOOR_CELL.y + 2) * Config.TILE + Config.FEET_HEIGHT
	check(blocked_at.y >= edge - 0.01 and blocked_at.y <= edge + Config.WALK_SPEED / Config.NET_TICK_RATE + 0.01,
		"the client walked into the closed door: stopped at its face's lower edge (feet y %.2f, edge %.0f)" % [blocked_at.y, edge])
	check(c.s.local.player.sim_position == blocked_at, "its prediction stopped exactly there too (%s / host %s)" % [
		c.s.local.player.sim_position, blocked_at])
	check_eq(c.s.client.prediction.corrections - corrections_before, 0, "not pulled back: no correction (the rule, README \"M7c 예측\")")
	check_prediction("room: the door closed on it", c)
	check_no_jump("room: the door closed on it, walked into it", c)
	# The host opens (the client waits for the edit: README "M7c 예측", a door opening on someone pushing at it is the other
	# check), the client comes in to the far corner, the host closes again; a heretic outside never gets in.
	press(r, f_at(DOOR_CELL))
	_tick(r, 2 * r.delay + 2)
	bot_run(r, c, "walkto:%d,%d;walkto:%d,%d" % [INSIDE_DOOR.x, INSIDE_DOOR.y, INSIDE_FAR.x, INSIDE_FAR.y], 400)
	_tick(r, 2 * r.delay + 2)
	press(r, f_at(DOOR_CELL))
	check(Walls.is_door(data, DOOR_CELL) and not Walls.is_open_door(data, DOOR_CELL), "both inside, the door closed")
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = arena.spawn_heretic(feet_in(Vector2i(70, 63)))
	var hurt_before: int = r.s.local.combat_count("hurt") + m.combat_count("hurt")
	var inside: Rect2 = Rect2(Vector2(ROOM_LEFT + 1, ROOM_TOP + 1) * Config.TILE, Vector2(ROOM_RIGHT - ROOM_LEFT - 1,
		ROOM_BOTTOM - ROOM_TOP - 1) * Config.TILE)
	var got_in: bool = false
	var nearest: float = INF
	for t: int in 600:
		_tick(r)
		if inside.has_point(h.pos):
			got_in = true
		nearest = minf(nearest, h.pos.distance_to(m.player.sim_position))
	check(not got_in and h.alive(), "the heretic outside the closed room never got in (closest %.0f px to the client)" % nearest)
	check_eq(r.s.local.combat_count("hurt") + m.combat_count("hurt") - hurt_before, 0, "nobody inside was hurt in 600 ticks")
	var last: NetProtocol.EnemyBatch = c.batches.back() if not c.batches.is_empty() else null
	check(last != null and last.enemies.size() == 1 and not inside.has_point(last.enemies[0].pos),
		"the client's last enemy batch has the heretic, outside the room")
	check(worlds_agree(r), "worlds agree at the end")
	check_prediction("room: the heretic outside", c)
	check_no_jump("room: the heretic outside", c)
	_free_rig(r)


## A client pushing north against the closed door when the host opens it (one-way delay 3 ticks): the host lets the frames
## it gets after the opening through while the client's prediction had them blocked until the edit came, so the next states
## pull the client forward once: at most the walk of a round trip plus the input buffering (README "M7c 예측": no rule
## keeps a door shut for someone at it; a door never closes on anyone near, that one is the rule). Measured here.
## M7-fix: measured as the player sees it (Prediction.replay_jumps / max_replay_jump_px, the replay's move of the shown
## position) and also every tick (the largest step beyond one walking step).
func _check_door_opens_on_pusher() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	put_room(r, false)
	r.s.local.player.teleport(feet_in(INSIDE_DOOR))
	var c: Client = _join(r, 101, "miner", feet_in(OUTSIDE_FAR), false)
	_tick(r, 2 * r.delay + 2)
	var push: NetBot.Action = NetBot.Action.new()
	push.dir = Vector2i(0, -1)
	c.action = push
	_tick(r, 80)
	var p: Prediction = c.s.client.prediction
	var corr: int = p.corrections
	var jumps: int = p.replay_jumps
	check_eq(jumps, 0, "pushing at the closed door: no replay jump yet")
	var at_door: Vector2 = hm(r, c).player.sim_position
	r.action = f_at(DOOR_CELL)
	_tick(r)
	r.action = null
	var step_px: float = Config.WALK_SPEED / Config.NET_TICK_RATE
	var last: float = p.pos.y
	var seen: float = 0.0
	for i: int in 40:
		_tick(r)
		seen = maxf(seen, last - p.pos.y - step_px)
		last = p.pos.y
	c.action = null
	_tick(r, 2 * r.delay + 4)
	var bound: float = step_px * (2 * r.delay + 3) + 0.01
	note(("a door opening on a client pushing at it (one-way %d ticks): %d corrections, largest error so far %.2f px; " +
		"shown: %d replay jumps, largest %.2f px; per tick beyond one step %.2f px (bound %.1f)") % [r.delay,
		p.corrections - corr, p.max_error_px, p.replay_jumps - jumps, p.max_replay_jump_px, seen, bound])
	check(at_door.y < (DOOR_CELL.y + 3) * Config.TILE and hm(r, c).player.sim_position.y < (DOOR_CELL.y) * Config.TILE + 4.0,
		"it pushed at the door, then walked through once it opened (%s -> %s)" % [at_door, hm(r, c).player.sim_position])
	check(p.corrections - corr <= 2 and p.max_error_px <= bound,
		"pulled forward at most twice and at most %.1f px (%d, %.2f px)" % [bound, p.corrections - corr, p.max_error_px])
	check(p.replay_jumps - jumps >= 1 and p.replay_jumps - jumps <= 2 and p.max_replay_jump_px <= bound and seen <= bound,
		"as shown: jumped forward once or twice, at most %.1f px (%d, %.2f px; per tick %.2f px)" % [bound,
		p.replay_jumps - jumps, p.max_replay_jump_px, seen])
	check_eq(c.s.local.player.sim_position, hm(r, c).player.sim_position, "and then where the host has it")
	_free_rig(r)


## M7-fix: the clearance (Config.BLOCK_CLEARANCE_PX, README "M7c 막기 여유") is what keeps a closing door from pulling a
## walker back, and replay_jumps sees it when it is missing: with Building.clearance_px 0 (put back after) the host closes the
## open door on a client walking north into it when the host's copy of it is under 3 px short of the doorway (one-way 3
## ticks). The client's prediction was already in the doorway: the edit's replay pulls it back (several px), while the
## corrections and the position error stay small (the replayed prediction matches the next states).
func _check_clearance_needed() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	put_room(r, true)
	r.s.local.player.teleport(feet_in(INSIDE_DOOR))
	var c: Client = _join(r, 101, "miner", feet_in(OUTSIDE_FAR), false)
	var m: NetMember = hm(r, c)
	_tick(r, 2 * r.delay + 2)
	var p: Prediction = c.s.client.prediction
	var push: NetBot.Action = NetBot.Action.new()
	push.dir = Vector2i(0, -1)
	c.action = push
	var edge: float = (DOOR_CELL.y + 2) * Config.TILE + Config.FEET_HEIGHT
	Building.clearance_px = 0.0
	var closed: bool = false
	var corr: int = p.corrections
	for i: int in 240:
		var gap: float = m.player.sim_position.y - edge
		if not closed and gap >= 0.0 and gap < 3.0:
			r.action = f_at(DOOR_CELL)
			_tick(r)
			r.action = null
			closed = Walls.is_door(r.surface.data, DOOR_CELL) and not Walls.is_open_door(r.surface.data, DOOR_CELL)
			continue
		_tick(r)
	Building.clearance_px = Config.BLOCK_CLEARANCE_PX
	c.action = null
	_tick(r, 2 * r.delay + 4)
	note("clearance 0, the door closed on a walker (one-way %d ticks): corrections %d, max error %.2f px; shown: %d replay jumps, largest %.2f px" % [
		r.delay, p.corrections - corr, p.max_error_px, p.replay_jumps, p.max_replay_jump_px])
	check(closed, "with the clearance 0 the host closed the door with the client just short of the doorway")
	check(p.replay_jumps >= 1 and p.max_replay_jump_px > 2.0,
		"the replay pulled the shown position back (%d jumps, largest %.2f px): replay_jumps sees what the rule prevents" % [
		p.replay_jumps, p.max_replay_jump_px])
	check_eq(c.s.local.player.sim_position, m.player.sim_position, "and the client ends where the host has it")
	check_eq(Building.clearance_px, Config.BLOCK_CLEARANCE_PX, "the clearance put back")
	_free_rig(r)


## A chest the host placed with 99 stones in slot 0: two clients take slot 0 in the same tick (the lower slot gets it all
## but what does not fit, the other the rest: nothing doubles, nothing is lost); both store and take through the panel's
## requests; a late joiner gets the chest's contents in its snapshot.
func _check_chest_flow() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var hp: Player = r.s.local.player
	hp.inventory.clear()
	give(r.s.local, &"storage_chest", 1)
	hp.inventory.select(slot_of(hp.inventory, &"storage_chest"))
	hp.teleport(feet_in(CHEST_FEET))
	press(r, click_at(centre_of(CHEST_AT)))
	var key: Vector2i = data.footprint_at(CHEST_AT).position
	check_eq(data.get_value(WorldData.Layer.PLACEABLE, CHEST_AT), WorldData.PLACEABLE_CHEST, "the host placed the chest")
	hp.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(CHEST_FEET + Vector2i(-2, 0)), false)
	var b: Client = _join(r, 102, "archer", feet_in(CHEST_FEET + Vector2i(2, 0)), false)
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	check(ma.slot < mb.slot, "the miner has the lower slot (%d, %d)" % [ma.slot, mb.slot])
	ma.player.inventory.clear()
	mb.player.inventory.clear()
	for i: int in Config.INVENTORY_SLOTS - 1:
		ma.player.inventory.slots[i] = ItemStack.new(&"stone_b", 99, ItemDB.Grade.NONE)  # one free slot only
	ma.player.inventory.add(&"stone_a", 69)  # the free slot holds 69: room for 30 more
	ma.inventory_dirty = true
	mb.inventory_dirty = true
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(key, 0, ItemStack.new(&"stone_a", 99, ItemDB.Grade.NONE)))
	_tick(r, 3)
	check(a.surface.data.chest_at(key).slots[0] != null and b.surface.data.chest_at(key).slots[0].count == 99,
		"both clients see 99 stones in the chest (a chest slot edit)")
	var looks: Player = a.s.local.player
	var aimed: int = looks.aim_sector
	looks.aim_sector = Aim.Sector.SOUTH_EAST  # from two tiles beside CHEST_FEET: the chest's near end
	check_eq(Main.peek_for(looks), {&"stone_a": 99} as Dictionary[StringName, int], "and aimed at it says so to a client")
	looks.aim_sector = aimed
	var total_before: int = data.chest_at(key).slots[0].count + ma.player.inventory.count_of(&"stone_a") \
		+ mb.player.inventory.count_of(&"stone_a")
	# Same tick: both take slot 0 (the archer's packet reaches the host first: the host still runs slot order).
	b.action = chest_click(key, true, 0)
	a.action = chest_click(key, true, 0)
	r.clients.reverse()
	_tick(r)
	r.clients.reverse()
	a.action = null
	b.action = null
	_tick(r, 3)
	var left: ItemStack = data.chest_at(key).slots[0]
	check_eq(ma.player.inventory.count_of(&"stone_a"), 99, "the miner (lower slot) took what fitted: 30 more (69 -> 99)")
	check_eq(mb.player.inventory.count_of(&"stone_a"), 69, "the archer took the 69 left in the same tick")
	check(left == null, "the chest slot is empty")
	var total_after: int = (left.count if left != null else 0) + ma.player.inventory.count_of(&"stone_a") \
		+ mb.player.inventory.count_of(&"stone_a")
	check_eq(total_after, total_before, "nothing doubled, nothing lost (%d stones)" % total_before)
	check(a.s.local.player.inventory.describe() == ma.player.inventory.describe()
		and b.s.local.player.inventory.describe() == mb.player.inventory.describe(), "each client's inventory = the host's copy")
	check(worlds_agree(r), "both clients' chests = the host's")
	# Same tick, one stack, both have room: one gets it, the other is refused (empty slot).
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(key, 5, ItemStack.new(&"ingot_iron", 7, ItemDB.Grade.NONE)))
	_tick(r, 3)
	a.action = chest_click(key, true, 5)
	b.action = chest_click(key, true, 5)
	ma.player.inventory.remove(0, 99)
	_tick(r)
	a.action = null
	b.action = null
	_tick(r, 3)
	check(ma.player.inventory.count_of(&"ingot_iron") == 7 and mb.player.inventory.count_of(&"ingot_iron") == 0
		and mb.refused(Storage.WHY_EMPTY) == 1, "seven ingots: the lower slot took them, the other found the slot empty")
	# Stores through the wire: the archer stores its stones, the miner a worn tier-1 sword (its durability goes in).
	ma.player.inventory.remove(1, 99)  # room for the sword
	ma.player.inventory.add(&"sword_t1", 1)
	var sword: int = slot_of(ma.player.inventory, &"sword_t1")
	ma.player.inventory.stack_at(sword).durability = 55
	# format-29 (review): the piece is a marked one (nothing in the game cuts a rune yet): its cells go with it through the inventory message,
	# the CHEST request, the chest slot edit, a late joiner's snapshot and back out of the chest.
	ma.player.inventory.stack_at(sword).rune = 9
	ma.player.inventory.stack_at(sword).element2 = 2
	ma.player.inventory.stack_at(sword).tempered = 7
	var piece: ItemStack = ma.player.inventory.stack_at(sword).copy()
	ma.inventory_dirty = true
	_tick(r, 3)
	check(Storage.same_stack(a.s.local.player.inventory.stack_at(sword), piece) and a.s.local.player.inventory.stack_at(sword).rune == 9,
		"format-29: the client holds the piece with its rune, second element and tempered uses (%s)" % a.s.local.player.inventory.stack_at(sword))
	press(r, null, a, chest_click(key, false, sword))
	press(r, null, b, chest_click(key, false, slot_of(b.s.local.player.inventory, &"stone_a")))
	_tick(r, 4)
	var held: String = data.chests[key].describe()
	check(held.contains("sword_t1 x1 [55/120]") and held.contains("stone_a x69"), "the chest holds the worn sword and the stones (%s)" % held)
	check(worlds_agree(r), "the clients' chests = the host's (%s)" % _chest_text(a.surface.data, key))
	var lies: int = -1
	for i: int in data.chests[key].slots.size():
		if data.chests[key].slots[i] != null and data.chests[key].slots[i].id == &"sword_t1":
			lies = i
	if check(lies >= 0 and ma.player.inventory.stack_at(sword) == null, "format-29: the piece left the bag for a chest slot (%d)" % lies):
		var on_host: ItemStack = data.chests[key].slots[lies]
		check(Storage.same_stack(on_host, piece) and on_host.rune == 9 and on_host.element2 == 2 and on_host.tempered == 7 and on_host.durability == 55,
			"format-29: stored through a CHEST request it lies in the host's chest with rune 9, element 2, 7 tempered uses (%s)" % on_host)
		check(Storage.same_stack(a.surface.data.chest_at(key).slots[lies], piece) and Storage.same_stack(b.surface.data.chest_at(key).slots[lies], piece)
			and a.surface.data.content_hash() == data.content_hash() and b.surface.data.content_hash() == data.content_hash(),
			"format-29: and in both clients' chests (the chest slot edit carries the cells); the three worlds hash the same (%s)" % a.surface.data.chest_at(key).slots[lies])
	# A late joiner: the chest's contents in its snapshot.
	var late: Client = _join(r, 103, "cleric", feet_in(Vector2i(58, 50)), false)
	check(late.s.active and late.surface.data.content_hash() == data.content_hash(), "the late joiner has the host's world")
	check_eq(_chest_text(late.surface.data, key), held, "with the chest's contents")
	check(lies >= 0 and Storage.same_stack(late.surface.data.chest_at(key).slots[maxi(lies, 0)], piece),
		"format-29: the late joiner's snapshot has the piece with its cells (%s)" % _chest_text(late.surface.data, key))
	# Quality 12-11 (review): at the chest beside a downed friend Main sends no PICKUP (test_storage), so the client's F held there is only the
	# revive: the host gets up in Config.REVIVE_TICKS, the client's chest panel is never wanted and the chest is as it was. The same client's
	# PICKUP at the chest (no one down) does want it.
	var wanted: Array[int] = [0]
	a.s.chest_wanted.connect(func(_rect: Rect2i) -> void: wanted[0] += 1)
	ma.player.teleport(feet_in(CHEST_FEET))  # where F opens it (test_storage's spot), on both machines
	a.s.local.player.teleport(feet_in(CHEST_FEET))
	_tick(r, Config.HURT_INVULN_TICKS + 5)
	hp.teleport(feet_in(CHEST_FEET) + Vector2(10, 0))
	hp.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 3 + ceili(SessionClient.interp_delay_ticks()))
	# What Main.players_on / _downed_beside read on the client: the session's other members as this machine draws them every frame
	# (SessionClient.draw_others, at the rig's host time as test_net_potions does, Interpolation's delay behind): shown, down, near.
	a.s.client.clock.known = true
	a.s.client.clock.offset = float(r.s.tick) - Interpolation.RemoteClock.now_ticks()
	a.s.client.draw_others()
	var mirror: NetMember = a.s.members.get(r.s.local.slot)
	check(mirror != null and mirror != a.s.local and mirror.player.visible and mirror.player.vitals.life == Vitals.Life.DOWN
		and mirror.map_id == a.s.local.map_id
		and mirror.player.sim_position.distance_to(a.s.local.player.sim_position) <= Config.REVIVE_REACH_PX,
		"the client draws the host down beside it (what Main._downed_beside reads there): %s" % (
		"none" if mirror == null else "local=%s visible=%s life=%d map=%d/%d gap=%.1f" % [mirror == a.s.local, mirror.player.visible,
		mirror.player.vitals.life, mirror.map_id, a.s.local.map_id, mirror.player.sim_position.distance_to(a.s.local.player.sim_position)]))
	var hold: NetBot.Action = holding_f()
	hold.mouse = centre_of(CHEST_AT)
	hold.aiming = true
	a.action = hold
	var revive_ticks: int = 0
	while hp.vitals.life == Vitals.Life.DOWN and revive_ticks < Config.REVIVE_TICKS + 10:
		_tick(r)
		revive_ticks += 1
	a.action = null
	_tick(r, 3)
	check(hp.vitals.alive() and absi(revive_ticks - Config.REVIVE_TICKS) <= 2 and wanted[0] == 0,
		"F held at the chest beside the downed host: revived in %d ticks (%d), no chest panel wanted (%d)" % [revive_ticks, Config.REVIVE_TICKS,
		wanted[0]])
	check_eq(data.chests[key].describe(), held, "the chest is as it was")
	a.action = f_at(CHEST_AT)
	_tick(r)
	a.action = null
	_tick(r, 2)
	check_eq(wanted[0], 1, "a PICKUP at the chest with no one down wants its panel")
	# format-29 (review): taken back out, it is the one piece with its cells, in the host's copy of the bag and in the client's.
	press(r, null, a, chest_click(key, true, maxi(lies, 0)))
	_tick(r, 4)
	var got: int = slot_of(ma.player.inventory, &"sword_t1")
	check(got >= 0 and Storage.same_stack(ma.player.inventory.stack_at(got), piece) and Storage.same_stack(a.s.local.player.inventory.stack_at(got), piece)
		and ma.player.inventory.count_of(&"sword_t1") == 1 and data.chests[key].slots[maxi(lies, 0)] == null,
		"format-29: taken back it is the one piece with its cells on both sides (%s | %s)" % [ma.player.inventory.stack_at(maxi(got, 0)),
		a.s.local.player.inventory.stack_at(maxi(got, 0))])
	check(worlds_agree(r) and late.surface.data.content_hash() == data.content_hash() and data.chests[key].describe().contains("stone_a x69"),
		"format-29: and every world hashes as the host's again, the stones still in the chest")
	_free_rig(r)


## A SWAP request on a client's queue (Main.click_slot's: asked once until it is answered). Returns whether it was asked.
static func swap_click(c: Client, bag: int) -> bool:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.SWAP, bag, c.s.local.player.inventory.selected)
	if c.s.swap_waits(f):
		return false
	c.s.local_budget = NetMember.OP_BUDGET_MAX  # the rig runs no NetSession._physics_process, which fills it
	c.s.queue_op(f)
	return true


## v29: a slot of the bag changes places with the one in hand (SWAP), three ticks of delay each way: nothing moves here before the host's
## answer, a second click before it asks nothing, what moves is the very piece; the hand's slot is the one it was clicked with. The host's
## rule is the click's offline: only the downed are refused (Main.click_slot), and a refusal is answered too.
func _check_swap_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", feet_in(Vector2i(63, 52)), false)
	var m: NetMember = hm(r, c)
	var hinv: Inventory = m.player.inventory
	var cinv: Inventory = c.s.local.player.inventory
	var round_trip: int = 2 * r.delay + 4
	var at: int = Config.HOTBAR_SLOTS + 2
	hinv.clear()
	hinv.add(&"stone_a", 5)
	hinv.slots[at] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 44)
	hinv.slots[at].rune = 5
	hinv.slots[at].tempered = 2
	hinv.slots[at + 1] = ItemStack.new(&"axe", 1, ItemDB.Grade.NONE)
	m.inventory_dirty = true
	c.s.queue_op(Main.request(NetProtocol.Op.SELECT, 0))
	_tick(r, round_trip)
	check(cinv.selected == 0 and cinv.stack_at(at) != null and cinv.stack_at(at).durability == 44, "setup: stones in hand, a worn sword in the bag")
	var text: String = cinv.describe()
	check(swap_click(c, at), "a click asks")
	check(not swap_click(c, at), "a second one while the first waits for a frame does not")
	_tick(r, r.delay + 1)
	check(cinv.describe() == text and not swap_click(c, at), "on its way: nothing is foreseen here, and the same click asks nothing")
	_tick(r, round_trip)
	check(hinv.stack_at(0) != null and hinv.stack_at(0).id == &"sword_t1" and hinv.count_of(&"stone_a") == 5 and hinv.stack_at(at).id == &"stone_a",
		"the host: the sword in hand, the stones in its place (%s)" % hinv.describe())
	check(cinv.describe() == hinv.describe() and cinv.stack_at(0).durability == 44 and cinv.stack_at(0).rune == 5 and cinv.stack_at(0).tempered == 2,
		"and the client's, the same piece with its cells (%s)" % cinv.describe())
	check_eq([m.ops_done.get("swap", 0), c.s.client.swaps.size()], [1, 0], "once, however often its frame was sent, and nothing waits any more")
	check(swap_click(c, at), "answered, the same click is a new one")
	_tick(r, round_trip)
	check(cinv.stack_at(0).id == &"stone_a" and cinv.stack_at(at).id == &"sword_t1" and hinv.describe() == cinv.describe(), "and puts them back, on both")
	# Two different slots before any answer: both run, in order; the wheel after a click does not take it to another slot.
	check(swap_click(c, at), "setup: a click")
	_tick(r, 2)
	check(c.s.local_ops.is_empty() and c.s.client.swaps.size() == 1 and swap_click(c, at + 1), "a click on another slot while the first is on its way is not held up")
	c.s.queue_op(Main.request(NetProtocol.Op.SELECT, 3))
	_tick(r, round_trip + 2 * Config.NET_OP_INTERVAL_TICKS)
	check(cinv.stack_at(0).id == &"axe" and cinv.stack_at(at).id == &"stone_a" and cinv.stack_at(at + 1).id == &"sword_t1" and cinv.selected == 3
		and hinv.describe() == cinv.describe(), "both, in the slot that was in hand (%s)" % cinv.describe())
	# An empty slot takes what is in hand; the host runs it with the hand the request names whatever it has selected.
	refill(m)
	run_one(r, m, _swap_req(Config.INVENTORY_SLOTS - 1, 0))
	check(hinv.selected == 3 and hinv.stack_at(0) == null and hinv.stack_at(Config.INVENTORY_SLOTS - 1).id == &"axe", "onto an empty slot: put there, the hotbar's slot named")
	# As offline: neither an action, the altar in the arms nor a prayer keeps it; down is refused, and answered.
	var done: int = m.ops_done.get("swap", 0)
	m.player.action_anim = RigData.Anim.SWORD
	m.player.action_tick = 0
	refill(m)
	run_one(r, m, _swap_req(at, 0))
	m.player.action_anim = -1
	m.player.carrying_altar = true
	refill(m)
	run_one(r, m, _swap_req(at, 0))
	m.player.carrying_altar = false
	m.player.prayer_role = Prayer.Role.PRAYING
	refill(m)
	run_one(r, m, _swap_req(at, 0))
	m.player.prayer_role = Prayer.Role.NONE
	check_eq(m.ops_done.get("swap", 0), done + 3, "mid-swing, carrying the altar, praying: done as offline (%s)" % m.ops_refused)
	_tick(r, round_trip)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	text = hinv.describe()
	check(swap_click(c, at), "setup: clicked before the client knows it is down")
	var down: int = m.refused(SessionHost.WHY_DOWN)
	_tick(r, round_trip)
	check(m.refused(SessionHost.WHY_DOWN) == down + 1 and hinv.describe() == text and cinv.describe() == text and c.s.client.swaps.is_empty(),
		"down: refused, nothing moved, and the client waits no more")
	m.player.revive_now()
	# More than the budget in one tick; a request that is lost for good closes the slot only for a while.
	for t: int in Config.NET_OP_BURST * Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	var rate: int = m.refused("rate")
	for i: int in 10:
		m.player.begin_tick()
		r.host.run_frame(m, _swap_req(at, 0))
	check_eq(m.refused("rate") - rate, 10 - Config.NET_OP_BURST, "ten in one tick: %d rate" % (10 - Config.NET_OP_BURST))
	_tick(r, round_trip)
	var lost: NetProtocol.InputFrame = Main.request(NetProtocol.Op.SWAP, at, cinv.selected)
	lost.seq = 1 << 30
	c.s.client.swaps[lost] = c.s.tick
	check(not swap_click(c, at), "one sent and never answered: the slot waits")
	_tick(r, Config.NET_SWAP_WAIT_TICKS + 1)
	check(swap_click(c, at), "and not for good")
	# The host's own: the same request, run on its next frame.
	var own: Inventory = r.s.local.player.inventory
	own.clear()
	own.select(0)
	own.add(&"stone_a", 5)
	own.slots[at] = ItemStack.new(&"axe", 1, ItemDB.Grade.NONE)
	var mine: NetProtocol.InputFrame = Main.request(NetProtocol.Op.SWAP, at, own.selected)
	r.s.queue_op(mine)
	check(r.s.swap_waits(Main.request(NetProtocol.Op.SWAP, at, own.selected)), "the host's own click waits for its frame")
	r.s.queue_op(Main.request(NetProtocol.Op.SELECT, 5))
	_tick(r, 2 * Config.NET_OP_INTERVAL_TICKS)
	check(own.stack_at(0) != null and own.stack_at(0).id == &"axe" and own.stack_at(at).id == &"stone_a" and own.selected == 5 and not r.s.swap_waits(mine),
		"then it is done, in the slot it was clicked with though the wheel turned since (%s)" % own.describe())
	_free_rig(r)


static func _swap_req(bag: int, hand: int) -> NetProtocol.InputFrame:
	return Main.request(NetProtocol.Op.SWAP, bag, hand)


## format-29 (docs/design/format.md, the row of commit 3): a client wears armour out of the bag's last slot (the ARMOR request names any
## slot of the bag), hides and shows its hat (ARMOR_HAT) and wears a hat on its own part and takes it off by that part: at each
## step the client's inventory is the host's. Then the worn look. Nothing in play changes one (Gear.look_of is 0), so looks are
## put on the members by hand: the host tells everyone what it reckons (0) with the worn message, and a joined's info brings the look it names.
func _check_worn_flow() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", feet_in(Vector2i(63, 52)), false)
	var m: NetMember = hm(r, c)
	var hinv: Inventory = m.player.inventory
	var cinv: Inventory = c.s.local.player.inventory
	var last: int = Config.INVENTORY_SLOTS - 1
	hinv.clear()
	hinv.slots[last] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 44)
	m.inventory_dirty = true
	_tick(r, 3)
	check(cinv.stack_at(last) != null and cinv.armor == null and last >= cinv.hotbar_size, "setup: the client holds armour in the bag's last slot")
	var on: NetBot.Action = NetBot.Action.new()
	on.op = Main.request(NetProtocol.Op.ARMOR, last)
	press(r, null, c, on)
	_tick(r, 3)
	check(hinv.armor != null and hinv.armor.durability == 44 and hinv.stack_at(last) == null and cinv.armor != null and cinv.armor.durability == 44
		and cinv.stack_at(last) == null, "armour in the bag's last slot goes on (ARMOR names any slot), on both")
	var done: int = m.ops_done.get("armor_hat", 0)
	for hide: int in [1, 0]:
		var hat: NetBot.Action = NetBot.Action.new()
		hat.op = Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_HAT, hide)
		press(r, null, c, hat)
		_tick(r, 3)
		check_eq([hinv.hide_hat, cinv.hide_hat, hinv.armor != null and cinv.armor != null], [hide == 1, hide == 1, true],
			"the hat %s (ARMOR_HAT), on both; nothing else moved" % ("hidden" if hide == 1 else "shown again"))
	check_eq(m.ops_done.get("armor_hat", 0), done + 2, "both counted")
	hinv.slots[12] = ItemStack.new(&"hat_t2", 1, ItemDB.Grade.NONE, 31)
	m.inventory_dirty = true
	_tick(r, 3)
	var wear: NetBot.Action = NetBot.Action.new()
	wear.op = Main.request(NetProtocol.Op.ARMOR, 12)
	press(r, null, c, wear)
	_tick(r, 3)
	check(hinv.piece(Gear.PART_HAT) != null and hinv.piece(Gear.PART_HAT).durability == 31 and hinv.armor != null and hinv.stack_at(12) == null
		and cinv.piece(Gear.PART_HAT) != null and cinv.piece(Gear.PART_HAT).durability == 31 and cinv.armor != null and cinv.armor.durability == 44
		and cinv.stack_at(12) == null, "a hat goes on its own part, the top still on, on both")
	var none_before: int = m.refused(Gear.WHY_NO_ARMOR)
	var gloves: NetBot.Action = NetBot.Action.new()
	gloves.op = Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, Gear.PART_GLOVES)
	press(r, null, c, gloves)
	_tick(r, 3)
	check(m.refused(Gear.WHY_NO_ARMOR) == none_before + 1 and hinv.piece(Gear.PART_HAT) != null and hinv.armor != null, "taking off gloves it does not wear: refused, nothing moved")
	var off: NetBot.Action = NetBot.Action.new()
	off.op = Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, Gear.PART_HAT)
	press(r, null, c, off)
	_tick(r, 3)
	check(hinv.piece(Gear.PART_HAT) == null and cinv.piece(Gear.PART_HAT) == null and cinv.count_of(&"hat_t2") == 1 and cinv.armor != null
		and hinv.armor != null, "taken off by its part: into the bag, the top still on, on both")
	# The worn look.
	var host_slot: int = r.s.local.slot
	check_eq([m.worn_look, r.s.local.worn_look, c.s.members[m.slot].worn_look, c.s.members[host_slot].worn_look, Gear.look_of(hinv)], [0, 0, 0, 0, 0],
		"nothing to show of what anyone wears: every worn look is 0, on the host and as the client has it")
	var bad_before: int = c.s.bad_messages
	m.worn_look = 0x1234
	r.s.local.worn_look = 0xBEEF
	c.s.members[m.slot].worn_look = 7
	c.s.members[host_slot].worn_look = 7
	check_eq([m.info().worn, r.s.local.info().worn], [0x1234, 0xBEEF], "(by hand: a member's info names the look it has)")
	_tick(r, 3)
	check_eq([m.worn_look, r.s.local.worn_look, c.s.members[m.slot].worn_look, c.s.members[host_slot].worn_look], [0, 0, 0, 0],
		"a look that is not what the host reckons: it tells everyone its own (the worn message), the client's own player's and the host's")
	_tick(r, 3)
	check_eq(c.s.bad_messages, bad_before, "none of it a bad message")
	c.s.client.on_worn(NetProtocol.encode_worn(host_slot, 0x0A0B))
	check_eq(c.s.members[host_slot].worn_look, 0x0A0B, "a worn message is taken as it says (any look: its bits are gear's to name)")
	for bad: PackedByteArray in [PackedByteArray([host_slot, 1]), NetProtocol.encode_worn(Config.MAX_PLAYERS - 1, 5), NetProtocol.encode_worn(Config.MAX_PLAYERS, 5)]:
		c.s.client.on_worn(bad)
	check_eq([c.s.bad_messages, c.s.members[host_slot].worn_look, c.s.members.has(Config.MAX_PLAYERS - 1)], [bad_before + 3, 0x0A0B, false],
		"one cut short, one of a player who is not here, one of a slot there is none of: counted and dropped")
	var info: NetProtocol.PlayerInfo = NetProtocol.PlayerInfo.new()
	info.class_index = 1
	info.worn = 0xC0DE
	info.state.slot = Config.MAX_PLAYERS - 1
	info.state.pos = feet_in(Vector2i(66, 52))
	c.s.client.on_joined(NetProtocol.encode_info(info))
	check(c.s.members.has(info.state.slot) and c.s.members[info.state.slot].worn_look == 0xC0DE, "a joined's info brings the look it names")
	_free_rig(r)


static func craft_click(id: StringName) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.op = Main.craft_request(Crafting.index_of(id))
	return a


static func _fill(r: Rig, key: Vector2i, stacks: Array[ItemStack]) -> void:
	for i: int in Config.CHEST_SLOTS:
		r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(key, i, stacks[i] if i < stacks.size() else null))


## What one makes at a station is told to the others on that map once in a while (BenchWork): where it stands, whose, which, a blow in time and the first silver
## always. Another map hears nothing.
func _check_work_told() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	data.put_placeable(Rect2i(Vector2i(62, 51), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(Vector2i(62, 52)), false)
	var b: Client = _join(r, 102, "herbalist", feet_in(Vector2i(63, 52)), false)
	var ma: NetMember = hm(r, a)
	var foot: Vector2 = Vector2(62 * Config.TILE + Config.ANVIL_FOOTPRINT.x * Config.TILE / 2.0, (51 + Config.ANVIL_FOOTPRINT.y) * Config.TILE)
	var host: Arena = r.host.arenas[Config.MAP_SURFACE]
	ma.player.inventory.clear()
	for id: StringName in [&"ingot_iron", &"planks", &"ingot_silver"] as Array[StringName]:
		ma.player.inventory.add(id, 20)
	ma.inventory_dirty = true
	_tick(r, 3)
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 2)
	check_eq(_told_work(host, foot), "HEATED craft_anvil", "a sword made, told at the anvil's foot (%s)" % ma.ops_refused)
	_tick(r, 3)
	var there: Array = b.s.client.combat.bursts.values().filter(func(one: NetCombat.BurstTrack) -> bool: return one.kind == Arena.BurstKind.WORKED)
	var one: NetCombat.BurstTrack = there[0] if there.size() == 1 else null
	check(one != null and one.pos == foot and one.owner == ma.slot and one.aim == BenchWork.HEARD.find(BenchWork.ANVIL), "the other's machine has it, and whose (%d)" % there.size())
	_tick(r, Config.SKILL_BURST_TICKS)
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 2)
	check(ma.player.inventory.count_of(&"sword_t1") == 2 and _told_work(host, foot) == "HEATED ", "the next, right after it: told for its light alone (%s, %s)" % [_told_work(host, foot), ma.ops_refused])
	_tick(r, BenchWork.GAP_TICKS)
	press(r, null, a, craft_click(&"armor_t2"))
	_tick(r, 2)
	check_eq(_told_work(host, foot), "FIRST craft_anvil", "his first silver (%s)" % ma.ops_refused)
	_tick(r, (Config.HAMMER_FROM_TICKS + Config.HAMMER_UNTIL_TICKS) / 2)
	var blow: NetBot.Action = NetBot.Action.new()
	blow.op = Main.craft_request(Crafting.index_of(&"armor_t2"), true)
	press(r, null, a, blow)
	_tick(r, 2)
	check(_told_work(host, foot).contains("STRUCK craft_anvil"), "the blow in time (%s, %s)" % [_told_work(host, foot), ma.ops_refused])
	# What he wears gives out at a hit: told where he stands, once.
	_tick(r, Config.SKILL_BURST_TICKS)
	ma.player.inventory.armor = ItemStack.new(&"armor_t1", 1, 0, 1)
	check(ma.player.take_hit(3, true) != 0, "setup: hit")
	_tick(r, 1)
	check_eq(_told_work(host, ma.player.sim_position), "BROKE gear_break", "his armour broke")
	_tick(r, 3)
	var broke: Array = b.s.client.combat.bursts.values().filter(func(t: NetCombat.BurstTrack) -> bool: return t.kind == Arena.BurstKind.WORKED and roundi(t.radius) == BenchWork.Did.BROKE)
	var gone: NetCombat.BurstTrack = broke[0] if broke.size() == 1 else null
	check(gone != null and gone.owner == ma.slot, "the other's machine has that too (%d)" % broke.size())


## What is told of the work at the station with its foot at `foot` in arena `a` now.
static func _told_work(a: Arena, foot: Vector2) -> String:
	var out: PackedStringArray = []
	for b: Arena.Burst in a.bursts:
		if b.kind == Arena.BurstKind.WORKED and b.pos == foot:
			out.append("%s %s" % [BenchWork.Did.find_key(roundi(b.radius)), BenchWork.HEARD[b.aim]])
	return ", ".join(out)


## Two clients at one anvil, the chest beside it: SessionHost._craft takes what the bag lacks out of the chest.
func _check_craft_from_chest() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var key: Vector2i = Vector2i(65, 51)
	data.put_placeable(Rect2i(Vector2i(62, 51), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	data.put_placeable(Rect2i(Vector2i(60, 54), Config.ALCHEMY_FOOTPRINT), WorldData.PLACEABLE_ALCHEMY)
	data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(Vector2i(62, 52)), false)
	var b: Client = _join(r, 102, "herbalist", feet_in(Vector2i(63, 52)), false)
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	check(ma.slot < mb.slot, "the miner has the lower slot")
	var sword: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	var iron: int = sword.inputs[0].count
	var planks: int = sword.inputs[1].count
	for m: NetMember in [ma, mb] as Array[NetMember]:
		m.player.inventory.clear()
		for i: Crafting.Ingredient in sword.inputs:
			m.player.inventory.seen[i.item] = true
		m.inventory_dirty = true
	# One each, a third of the iron in the miner's bag: his first, and only the rest from the chest.
	give(ma, &"ingot_iron", 1)
	_fill(r, key, [ItemStack.new(&"ingot_iron", 2 * iron, ItemDB.Grade.NONE), ItemStack.new(&"planks", 2 * planks, ItemDB.Grade.NONE)] as Array[ItemStack])
	_tick(r, 3)
	var drawn: Array[int] = [r.surface.chest_edits, a.surface.chest_edits, b.surface.chest_edits]
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	check(ma.player.inventory.count_of(&"sword_t1") == 1 and ma.player.inventory.count_of(&"ingot_iron") == 0, "the miner made one, his own iron first (%s)" % ma.ops_refused)
	check_eq(_chest_text(data, key).contains("ingot_iron x%d" % (iron + 1)), true, "the rest came from the chest (%s)" % _chest_text(data, key))
	check(r.surface.chest_edits > drawn[0] and a.surface.chest_edits > drawn[1] and b.surface.chest_edits > drawn[2],
		"an open panel draws again on every machine, the host's too (Main._redraw_chest)")
	check(worlds_agree(r), "every chest = the host's (%s)" % _chest_text(b.surface.data, key))
	press(r, null, b, craft_click(&"sword_t1"))
	_tick(r, 3)
	check_eq(mb.player.inventory.count_of(&"sword_t1"), 1, "the herbalist made one of the chest's alone (%s)" % mb.ops_refused)
	check(worlds_agree(r), "and the chests agree")
	# One sword's worth left, both ask in one tick (the herbalist's packet comes first: the host runs slot order).
	_fill(r, key, [ItemStack.new(&"ingot_iron", iron, ItemDB.Grade.NONE), ItemStack.new(&"planks", 2 * planks, ItemDB.Grade.NONE)] as Array[ItemStack])
	give(mb, &"stone_a", 7)
	_tick(r, 3)
	var before: String = mb.player.inventory.describe()
	a.action = craft_click(&"sword_t1")
	b.action = craft_click(&"sword_t1")
	r.clients.reverse()
	_tick(r)
	r.clients.reverse()
	a.action = null
	b.action = null
	_tick(r, 3)
	check_eq(ma.player.inventory.count_of(&"sword_t1"), 2, "the miner has the last of the iron")
	check_eq(mb.refused(Crafting.WHY_MISSING), 1, "the herbalist, in the same tick, is refused: missing (%s)" % mb.ops_refused)
	check_eq(mb.player.inventory.describe(), before, "with nothing taken from the bag")
	check_eq(_chest_text(data, key).contains("planks x%d" % planks), true, "nor from the chest: planks for one are left (%s)" % _chest_text(data, key))
	check(not _chest_text(data, key).contains("ingot_iron"), "and no iron")
	check(worlds_agree(r), "the chests agree")
	check(a.s.local.player.inventory.describe() == ma.player.inventory.describe()
		and b.s.local.player.inventory.describe() == mb.player.inventory.describe(), "each client's inventory = the host's copy")
	# Grades: a fine potion takes no common herb.
	var herbs: Crafting.Ingredient = Crafting.recipe(&"potion_healing_fine").inputs[0]
	mb.player.inventory.seen[herbs.item] = true
	mb.player.teleport(feet_in(Vector2i(61, 55)))
	_fill(r, key, [ItemStack.new(herbs.item, 9, ItemDB.Grade.COMMON)] as Array[ItemStack])
	refill(mb)
	run_one(r, mb, craft_click(&"potion_healing_fine").op)
	check(mb.refused(Crafting.WHY_MISSING) == 2 and data.chest_at(key).slots[0].count == 9, "common herbs in the chest: no fine potion (%s)" % mb.ops_refused)
	_fill(r, key, [ItemStack.new(herbs.item, 9, ItemDB.Grade.COMMON), ItemStack.new(herbs.item, 9, ItemDB.Grade.FINE)] as Array[ItemStack])
	refill(mb)
	run_one(r, mb, craft_click(&"potion_healing_fine").op)
	check(mb.player.inventory.count_of(&"potion_healing") == 1 and data.chest_at(key).slots[0].count == 9
		and data.chest_at(key).slots[1].count == 9 - herbs.count, "fine ones: made of those alone (%s, %s)" % [_chest_text(data, key), mb.ops_refused])
	_tick(r, 3)
	check(worlds_agree(r), "the chests agree at the end")
	_check_ore_alone(r, a, ma, key)
	_free_rig(r)


## A guest with ore in his bag who never had a bar (Crafting.knows): his window and the host say the same of every row, and the sword is made of the ore.
func _check_ore_alone(r: Rig, a: Client, ma: NetMember, key: Vector2i) -> void:
	var sword: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	_fill(r, key, [] as Array[ItemStack])
	var mine: Inventory = a.s.local.player.inventory
	for inv: Inventory in [ma.player.inventory, mine] as Array[Inventory]:
		inv.clear()
		inv.seen.clear()
	give(ma, &"ore_iron", sword.inputs[0].count)
	give(ma, &"planks", sword.inputs[1].count)
	_tick(r, 3)
	check(mine.describe() == ma.player.inventory.describe() and not mine.has_seen(&"ingot_iron") and not ma.player.inventory.has_seen(&"ingot_iron"), "setup: ore, and no bar yet (%s)" % mine.describe())
	check(Crafting.shown_recipes(Crafting.ANVIL, mine).has(sword), "the guest's anvil lists the sword")
	for one: Crafting.Recipe in Crafting.recipes():
		check_eq(Crafting.refusal(one, "miner", mine), Crafting.refusal(one, "miner", ma.player.inventory), "%s: the guest's window says what the host would" % one.id)
	press(r, null, a, craft_click(sword.id))
	_tick(r, 3)
	check(ma.player.inventory.count_of(sword.id) == 1 and mine.count_of(sword.id) == 1 and ma.player.inventory.count_of(&"ore_iron") == 0, "made of the ore (%s)" % ma.ops_refused)


## Two chests with the same in them, neither enough alone, and a third past Config.CRAFT_CHEST_TILES with plenty: one craft empties the nearer of
## its iron and takes the rest from the other, each chest's edits its own on every machine; the third is never touched.
func _check_craft_from_two() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var near: Vector2i = Vector2i(65, 51)
	var other: Vector2i = Vector2i(66, 53)
	var far: Vector2i = Vector2i(62, 46)
	var anvil: Rect2i = Rect2i(Vector2i(62, 51), Config.ANVIL_FOOTPRINT)
	data.put_placeable(anvil, WorldData.PLACEABLE_ANVIL)
	for key: Vector2i in [near, other, far] as Array[Vector2i]:
		data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(Vector2i(62, 52)), false)
	var ma: NetMember = hm(r, a)
	var sword: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	var iron: int = sword.inputs[0].count
	var planks: int = sword.inputs[1].count
	ma.player.inventory.clear()
	for i: Crafting.Ingredient in sword.inputs:
		ma.player.inventory.seen[i.item] = true
	ma.inventory_dirty = true
	var some: Array[ItemStack] = [ItemStack.new(&"ingot_iron", iron - 1, ItemDB.Grade.NONE), ItemStack.new(&"planks", planks, ItemDB.Grade.NONE)]
	_fill(r, near, some)
	_fill(r, other, some)
	_fill(r, far, [ItemStack.new(&"ingot_iron", 9 * iron, ItemDB.Grade.NONE), ItemStack.new(&"planks", 9 * planks, ItemDB.Grade.NONE)] as Array[ItemStack])
	_tick(r, 3)
	var at: Crafting.StationAt = Crafting.station_of_kind_near(data, ma.player.sim_position, Crafting.ANVIL)
	var reached: Array[WorldData.Chest] = Crafting.chests_near(data, at)
	if not check(iron > 1 and iron <= 2 * (iron - 1) and Crafting.tiles_to(far, anvil) == Config.CRAFT_CHEST_TILES + 1 and reached.size() == 2
			and _chest_text(data, far).contains("ingot_iron x%d" % (9 * iron)) and reached[0] == data.chests[near] and reached[1] == data.chests[other], "setup: two in reach, the third a tile too far (%d)" % reached.size()):
		_free_rig(r)
		return
	var plenty: String = _chest_text(data, far)
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	check_eq(ma.player.inventory.count_of(&"sword_t1"), 1, "made of the two chests' iron (%s)" % ma.ops_refused)
	for w: WorldData in [data, a.surface.data] as Array[WorldData]:
		var who: String = "the host" if w == data else "the client"
		check(w.chests[near].slots[0] == null and w.chests[near].slots[1] == null, "%s: the nearer has none left (%s)" % [who, _chest_text(w, near)])
		var rest: ItemStack = w.chests[other].slots[0]
		check((rest.count if rest != null else 0) == 2 * (iron - 1) - iron and w.chests[other].slots[1] != null
			and w.chests[other].slots[1].count == planks, "%s: the other gave the rest of the iron and no planks (%s)" % [who, _chest_text(w, other)])
	check(worlds_agree(r), "the worlds agree")
	# Now only the far one has enough: the host says so.
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	check(ma.player.inventory.count_of(&"sword_t1") == 1 and ma.refused(Crafting.WHY_MISSING) == 1, "a tile too far: missing (%s)" % ma.ops_refused)
	check(_chest_text(data, far) == plenty and worlds_agree(r), "and nothing taken from it")
	_free_rig(r)


## docs/design/gear.md 발굴 "광석을 들고 바로": one request, and the host makes what the sword is short of and the sword, or none of it: a friend had the
## ore out of the chest before the request came. Pressed on, one sword of the ore for one.
func _check_made_in_one() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var near: Vector2i = Vector2i(65, 51)
	data.put_placeable(Rect2i(Vector2i(62, 51), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	data.put_placeable(Rect2i(near, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(Vector2i(62, 52)), false)
	var ma: NetMember = hm(r, a)
	var inv: Inventory = ma.player.inventory
	var sword: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	inv.clear()
	for i: Crafting.Ingredient in sword.inputs:
		inv.seen[i.item] = true
		a.s.local.player.inventory.seen[i.item] = true  # of its own character
	for who: Inventory in [inv, a.s.local.player.inventory] as Array[Inventory]:
		who.seen[&"ore_iron"] = true
	inv.add(&"planks", 1)
	ma.inventory_dirty = true
	_fill(r, near, [ItemStack.new(&"ore_iron", 2, ItemDB.Grade.NONE)] as Array[ItemStack])
	_tick(r, 3)
	if not check(a.s.local.player.inventory.count_of(&"planks") == 1 and not Crafting.steps(sword, "miner", a.s.local.player.inventory, null, a.surface.data, [a.surface.data.chests[near]]).is_empty(),
			"setup: the client's card says it can be made of the chest's ore (%s, %s, %s)" % [Crafting.refusal(sword, "miner", a.s.local.player.inventory, null, a.surface.data, [a.surface.data.chests[near]]),
			a.s.local.player.inventory.describe(), _chest_text(a.surface.data, near)]):
		_free_rig(r)
		return
	# The friend's hand was the faster by one ore.
	_fill(r, near, [ItemStack.new(&"ore_iron", 1, ItemDB.Grade.NONE)] as Array[ItemStack])
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	check(ma.refused(Crafting.WHY_MISSING) == 1 and inv.count_of(&"planks") == 1 and inv.count_of(&"ingot_iron") == 0 and inv.count_of(&"sword_t1") == 0, "one ore gone: none of it made (%s)" % ma.ops_refused)
	check(data.chests[near].slots[0] != null and data.chests[near].slots[0].count == 1 and worlds_agree(r), "and the other ore still in the chest (%s)" % _chest_text(data, near))
	# No room for the sword, a plank being left in the last slot: as little.
	inv.add(&"planks", 1)
	_fill(r, near, [ItemStack.new(&"ore_iron", 4, ItemDB.Grade.NONE)] as Array[ItemStack])
	for i: int in inv.size():
		if inv.slots[i] == null:
			inv.slots[i] = ItemStack.new(&"axe", 1, ItemDB.Grade.NONE)
	ma.inventory_dirty = true
	_tick(r, 3)
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	check(ma.refused(Crafting.WHY_NO_ROOM) == 1 and inv.count_of(&"planks") == 2 and data.chests[near].slots[0].count == 4, "no room: nothing taken (%s)" % ma.ops_refused)
	inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"planks")].count = 1  # its slot goes free; the bars need none
	ma.inventory_dirty = true
	_tick(r, 3)
	# Now it goes, and the same press again finds no planks.
	for again: bool in [false, true]:
		press(r, null, a, craft_click(&"sword_t1"))
		_tick(r, 3)
		check(inv.count_of(&"sword_t1") == 1 and inv.count_of(&"ingot_iron") == 0 and data.chests[near].slots[0].count == 2, "one sword of two ore, pressed %s (%s)" % ["twice" if again else "once", _chest_text(data, near)])
	check(ma.refused(Crafting.WHY_MISSING) == 2 and a.s.local.player.inventory.count_of(&"sword_t1") == 1 and worlds_agree(r), "the client has it, and the worlds agree (%s)" % ma.ops_refused)
	_free_rig(r)


## docs/design/gear.md 발굴 "곁의 것도 먼저": a workbench beside the anvil, and a log for the sword's plank. The host looks for it where the anvil is, as the
## client did: gone by then, the plank is missing.
func _check_made_by_the_saw() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var anvil: Rect2i = Rect2i(Vector2i(62, 51), Config.ANVIL_FOOTPRINT)
	var bench: Rect2i = Rect2i(Vector2i(65, 51), Config.WORKBENCH_FOOTPRINT)
	data.put_placeable(anvil, WorldData.PLACEABLE_ANVIL)
	data.put_placeable(bench, WorldData.PLACEABLE_WORKBENCH)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(Vector2i(62, 52)), false)
	var ma: NetMember = hm(r, a)
	var inv: Inventory = ma.player.inventory
	var sword: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	inv.clear()
	for who: Inventory in [inv, a.s.local.player.inventory] as Array[Inventory]:
		for id: StringName in [&"ingot_iron", &"planks", &"log"] as Array[StringName]:
			who.seen[id] = true
	inv.add(&"ingot_iron", 4)
	inv.add(&"log", 2)
	ma.inventory_dirty = true
	_tick(r, 3)
	var there: Array[WorldData.Chest] = Crafting.chests_near(a.surface.data, Crafting.station_of_kind_near(a.surface.data, a.s.local.player.sim_position, Crafting.ANVIL))
	check(there.size() == 1 and not Crafting.steps(sword, "miner", a.s.local.player.inventory, null, a.surface.data, there).is_empty(), "setup: the client's card offers it (%d)" % there.size())
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	for who: Inventory in [inv, a.s.local.player.inventory] as Array[Inventory]:
		check_eq([who.count_of(&"sword_t1"), who.count_of(&"planks"), who.count_of(&"log"), who.count_of(&"ingot_iron")], [1, 1, 1, 2], "one sword, a plank of the two left (%s)" % ma.ops_refused)
	check(worlds_agree(r), "the worlds agree: nothing was written of the workbench")
	data.put_placeable(bench, WorldData.PLACEABLE_NONE)
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"planks"), 1)
	ma.inventory_dirty = true
	_tick(r, 3)
	press(r, null, a, craft_click(&"sword_t1"))
	_tick(r, 3)
	check(ma.refused(Crafting.WHY_MISSING) == 1 and inv.count_of(&"log") == 1 and inv.count_of(&"ingot_iron") == 2, "the workbench gone: short of a plank, nothing spent (%s)" % ma.ops_refused)
	_free_rig(r)


## The put-down key at an open chest: the slots `inv` is to have put away, what `stays` left out (Main.chest_stow's request).
static func stow_req(c: Vector2i, inv: Inventory, stays: Array[StringName] = []) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.STOW, 0, Storage.stow_mask(inv, stays))
	f.map = Config.MAP_SURFACE
	f.cell = c
	return f


## How many STOW requests of member `m` the host has done.
static func stowed(m: NetMember) -> int:
	var n: int = m.ops_done.get("stow", 0)
	return n


static func stow_press(c: Vector2i, inv: Inventory, stays: Array[StringName] = []) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.op = stow_req(c, inv, stays)
	return a


## STOW, straight into the host: only the slots named, only what goes at once, only beside its like; every refusal leaves bag and chests as they were.
func _check_stow_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var c: Client = await _join_quiet(r, 101, "miner", feet_in(CHEST_FEET))
	var m: NetMember = hm(r, c)
	var inv: Inventory = m.player.inventory
	var key: Vector2i = CHEST_AT + Vector2i(-1, 0)
	data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	inv.clear()
	var bag: int = inv.hotbar_size
	inv.slots[0] = ItemStack.new(&"stone_a", 5, 0)
	inv.slots[bag] = ItemStack.new(&"stone_a", 6, 0)
	inv.slots[bag + 1] = ItemStack.new(&"planks", 7, 0)
	inv.slots[bag + 2] = ItemStack.new(&"stone_a", 8, 0)
	inv.slots[bag + 3] = ItemStack.new(&"sword_t1", 1, 0)
	inv.slots[bag + 4] = ItemStack.new(&"hide_fine", 9, 0)
	check_eq([Storage.stow_mask(inv, []), Storage.stow_mask(inv, [&"stone_a"] as Array[StringName])], [0b10111, 0b10010], "the slots asked for: not the sword's, not what is to stay")
	var was: String = inv.describe()
	var alike: Array[StringName] = [&"stone_a", &"planks", &"hide_fine", &"sword_t1"]
	for row: Array in [["an empty chest", CHEST_AT, CHEST_FEET, Storage.WHY_NOTHING_ALIKE], ["no chest there", CHEST_AT + Vector2i(0, -1), CHEST_FEET, Storage.WHY_NO_CHEST],
			["too far", CHEST_AT, CHEST_FEET + Vector2i(0, -2), Storage.WHY_REACH], ["a full one", CHEST_AT, CHEST_FEET, Storage.WHY_ALIKE_FULL]]:
		var at: Vector2i = row[1]
		var from: Vector2i = row[2]
		var why: String = row[3]
		if why != Storage.WHY_NOTHING_ALIKE:
			for i: int in Config.CHEST_SLOTS:
				data.chest_at(key).slots[i] = ItemStack.new(alike[i % alike.size()], 1, 0)
				data.chest_at(key).slots[i].count = data.chest_at(key).slots[i].max_count()
		var held: String = _chest_text(data, key)
		m.player.teleport(feet_in(from))
		refill(m)
		run_one(r, m, stow_req(at, inv))
		check(m.refused(why) == 1 and inv.describe() == was and _chest_text(data, key) == held, "%s: refused (%s), nothing moved" % [row[0], m.ops_refused])
	m.player.teleport(feet_in(CHEST_FEET))
	data.chest_at(key).slots.fill(null)
	data.chest_at(key).slots[3] = ItemStack.new(&"stone_a", 1, 0)
	data.chest_at(key).slots[4] = ItemStack.new(&"planks", 1, 0)
	data.chest_at(key).slots[5] = ItemStack.new(&"sword_t1", 1, 0)
	var log: int = r.s.log_for(Config.MAP_SURFACE).size()
	var f: NetProtocol.InputFrame = stow_req(CHEST_AT, inv)
	f.count = 0b1101  # the first stones, the second, and the sword a changed sender might name
	refill(m)
	run_one(r, m, f)
	check(inv.slots[bag] == null and inv.slots[bag + 2] == null and inv.slots[0].count == 5 and data.chest_at(key).slots[3].count == 15, "the stones named are in, the hotbar's not (%s)" % _chest_text(data, key))
	check(inv.slots[bag + 1].count == 7 and data.chest_at(key).slots[4].count == 1, "the planks have their like there and were not named: they stay")
	check(inv.slots[bag + 3] != null and inv.slots[bag + 4].count == 9, "a sword named stays all the same")
	check_eq([r.s.log_for(Config.MAP_SURFACE).size() - log, stowed(m)], [1, 1], "one chest slot changed: one edit")
	# Carrying on: down, praying and the rate are every request's.
	var rate_before: int = m.refused("rate")
	refill(m)
	for i: int in Config.NET_OP_BURST + 3:
		m.player.begin_tick()
		r.host.run_frame(m, stow_req(CHEST_AT, inv))
	check_eq(m.refused("rate") - rate_before, 3, "past the burst: rate")
	_free_rig(r)


## Over the link, two at one chest (a second stands beside it): both press in one tick with room for one of them, one of the two with something to stay.
func _check_stow_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var data: WorldData = r.surface.data
	var near: Vector2i = CHEST_AT + Vector2i(-1, 0)
	var beside: Vector2i = near + Vector2i(Config.CHEST_FOOTPRINT.x + 1, 0)
	for key: Vector2i in [near, beside] as Array[Vector2i]:
		data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(CHEST_FEET + Vector2i(-1, 0)), false)
	var b: Client = _join(r, 102, "archer", feet_in(CHEST_FEET), false)
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	check(ma.slot < mb.slot, "the miner has the lower slot")
	var bag: int = ma.player.inventory.hotbar_size
	for m: NetMember in [ma, mb] as Array[NetMember]:
		m.player.inventory.clear()
		m.player.inventory.slots[bag] = ItemStack.new(&"stone_a", 60, 0)
		m.player.inventory.slots[bag + 1] = ItemStack.new(&"planks", 20, 0)
		m.player.inventory.slots[bag + 2] = ItemStack.new(&"ingot_iron", 4, 0)
		m.inventory_dirty = true
	# The nearer: 39 of 99 stones, all else full of what nobody carries. The other: a plank. Iron nowhere.
	var full: Array[ItemStack] = []
	full.resize(Config.CHEST_SLOTS)
	for i: int in Config.CHEST_SLOTS:
		full[i] = ItemStack.new(&"sword_t1", 1, 0)
	full[0] = ItemStack.new(&"stone_a", 39, 0)
	_fill(r, near, full)
	_fill(r, beside, [ItemStack.new(&"planks", 1, 0)] as Array[ItemStack])
	_tick(r, 12)
	check(worlds_agree(r) and _chest_text(b.surface.data, near).contains("stone_a x39"), "setup: both see the chests")
	var before: Dictionary[String, int] = r.bytes_by_kind.duplicate()
	b.action = stow_press(near, b.s.local.player.inventory, [&"planks"] as Array[StringName])
	a.action = stow_press(near, a.s.local.player.inventory)
	var for_a: NetProtocol.InputFrame = a.action.op
	var for_b: NetProtocol.InputFrame = b.action.op
	r.clients.reverse()
	_tick(r)
	r.clients.reverse()
	a.action = null
	b.action = null
	check(a.s.swap_waits(for_a) and b.s.swap_waits(for_b), "both wait for the answer")
	_tick(r, 12)
	check(not a.s.swap_waits(for_a) and not b.s.swap_waits(for_b), "both have it a round trip later, the refused one too")
	check(stowed(ma) == 1 and ma.player.inventory.slots[bag] == null and ma.player.inventory.slots[bag + 1] == null, "the miner's stones and planks are in (%s)" % ma.player.inventory.describe())
	check(stowed(mb) == 0 and mb.refused(Storage.WHY_ALIKE_FULL) == 1 and mb.player.inventory.count_of(&"stone_a") == 60, "the archer, in the same tick, finds the stones' slot full: refused, his 60 kept (%s)" % mb.ops_refused)
	check(mb.player.inventory.count_of(&"planks") == 20 and data.chests[beside].slots[0].count == 21, "his planks were to stay: not named, not moved (%s)" % _chest_text(data, beside))
	check(ma.player.inventory.count_of(&"ingot_iron") == 4 and mb.player.inventory.count_of(&"ingot_iron") == 4, "iron has no like there: it stays")
	check(data.chests[near].slots[0].count == 99, "99 stones: nothing lost, nothing made")
	check(worlds_agree(r) and a.s.local.player.inventory.describe() == ma.player.inventory.describe() and b.s.local.player.inventory.describe() == mb.player.inventory.describe(),
		"every machine has the same chests, and each its own bag")
	var spent: PackedStringArray = []
	for kind: String in ["edit", "inventory"]:
		var had: int = before.get(kind, 0)
		spent.append("%s %d B" % [kind, r.bytes_by_kind.get(kind, 0) - had])
	note("two STOW, one taken: %s to two clients" % ", ".join(spent))
	# Half the room: what fits goes, the rest stays in his bag.
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(near, 0, ItemStack.new(&"stone_a", 70, 0)))
	_tick(r, 8)
	press(r, null, b, stow_press(near, b.s.local.player.inventory, [&"planks"] as Array[StringName]))
	_tick(r, 12)
	check(stowed(mb) == 1 and mb.player.inventory.count_of(&"stone_a") == 31 and data.chests[near].slots[0].count == 99 and worlds_agree(r), "29 fitted, 31 stay (%s)" % mb.player.inventory.describe())
	# What came into an empty slot of the bag after the press is not named: it stays.
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(near, 0, ItemStack.new(&"stone_a", 1, 0)))
	_tick(r, 8)
	var asked: NetBot.Action = stow_press(near, b.s.local.player.inventory)
	mb.player.inventory.slots[bag + 5] = ItemStack.new(&"planks", 3, 0)
	press(r, null, b, asked)
	_tick(r, 12)
	check(mb.player.inventory.slots[bag + 1] == null and mb.player.inventory.slots[bag + 5] != null and mb.player.inventory.slots[bag + 5].count == 3, "planks picked up on the way of the request: they stay (%s)" % mb.player.inventory.describe())
	_free_rig(r)


## The same key with nothing to put away: `n` of `id` are to be on him, `slot` the hotbar slot it had (Main._ask_fill's request).
static func fill_req(c: Vector2i, id: StringName, n: int, slot: int = NetProtocol.NO_SLOT) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.FILL, slot, n)
	f.map = Config.MAP_SURFACE
	f.cell = c
	f.item_index = ItemDB.index_of(id)
	return f


static func filled(m: NetMember) -> int:
	return m.ops_done.get("fill", 0)


## FILL, straight into the host: so much that he has as many as he asked for, of what one takes along alone; every refusal leaves bag and chests as they were.
func _check_fill_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var c: Client = await _join_quiet(r, 101, "miner", feet_in(CHEST_FEET))
	var m: NetMember = hm(r, c)
	var inv: Inventory = m.player.inventory
	var key: Vector2i = CHEST_AT + Vector2i(-1, 0)
	data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	var there: Array[ItemStack] = data.chest_at(key).slots
	var potion: StringName = &"potion_healing"
	var good: int = ItemDB.Grade.COMMON
	there[3] = ItemStack.new(potion, 9, good)
	there[4] = ItemStack.new(&"ingot_silver", 9, 0)
	there[5] = ItemStack.new(&"meat", 9, 0)
	inv.clear()
	inv.slots[2] = ItemStack.new(potion, 2, good)
	for row: Array in [["enough on him", potion, 2, CHEST_AT, CHEST_FEET, Loadout.WHY_HAS], ["silver", &"ingot_silver", 5, CHEST_AT, CHEST_FEET, Loadout.WHY_NOT_ALONG],
			["raw meat", &"meat", 5, CHEST_AT, CHEST_FEET, Loadout.WHY_NOT_ALONG], ["no torch there", &"torch", 5, CHEST_AT, CHEST_FEET, Loadout.WHY_NONE],
			["no chest there", potion, 5, CHEST_AT + Vector2i(0, -1), CHEST_FEET, Storage.WHY_NO_CHEST], ["too far", potion, 5, CHEST_AT, CHEST_FEET + Vector2i(0, -2), Storage.WHY_REACH],
			["a full bag", potion, 99, CHEST_AT, CHEST_FEET, Storage.WHY_FULL]]:
		var id: StringName = row[1]
		var n: int = row[2]
		var at: Vector2i = row[3]
		var from: Vector2i = row[4]
		var why: String = row[5]
		if why == Storage.WHY_FULL:
			for i: int in inv.size():
				inv.slots[i] = ItemStack.new(&"sword_t1", 1, 0)
			inv.slots[2] = ItemStack.new(potion, Config.STACK_POTION, good)
		var was: String = inv.describe()
		var held: String = _chest_text(data, key)
		var had: int = m.refused(why)
		m.player.teleport(feet_in(from))
		refill(m)
		m.inventory_dirty = false
		run_one(r, m, fill_req(at, id, n))
		check(m.refused(why) == had + 1 and inv.describe() == was and _chest_text(data, key) == held and m.inventory_dirty, "%s: refused (%s), nothing moved, answered" % [row[0], m.ops_refused])
	m.player.teleport(feet_in(CHEST_FEET))
	inv.clear()
	inv.slots[2] = ItemStack.new(potion, 2, good)
	var log: int = r.s.log_for(Config.MAP_SURFACE).size()
	refill(m)
	run_one(r, m, fill_req(CHEST_AT, potion, 5, 0))
	run_one(r, m, fill_req(CHEST_AT, potion, 5, 0))
	check(inv.count_of(potion) == 5 and there[3].count == 6, "five on him; asked twice: no more than that (%s, %s)" % [inv.describe(), _chest_text(data, key)])
	check(inv.slots[0] != null and inv.slots[0].count == 3 and inv.slots[2].count == 2, "in the slot he named, which was empty")
	check_eq([r.s.log_for(Config.MAP_SURFACE).size() - log, filled(m)], [1, 1], "one chest slot changed: one edit, one done")
	inv.slots[0] = ItemStack.new(&"torch", 1, 0)
	run_one(r, m, fill_req(CHEST_AT, potion, 7, 0))
	check(inv.slots[0].id == &"torch" and inv.slots[2].count == 7, "something else in it by then: it stays, they go beside their like")
	var rate_before: int = m.refused("rate")
	refill(m)
	for i: int in Config.NET_OP_BURST + 3:
		m.player.begin_tick()
		r.host.run_frame(m, fill_req(CHEST_AT, potion, 1))
	check_eq(m.refused("rate") - rate_before, 3, "past the burst: rate")
	_free_rig(r)


## Over the link, two at one chest: both ask in one tick for the same potions, of which there are enough for one and a half.
func _check_fill_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var data: WorldData = r.surface.data
	var near: Vector2i = CHEST_AT + Vector2i(-1, 0)
	data.put_placeable(Rect2i(near, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(CHEST_FEET + Vector2i(-1, 0)), false)
	var b: Client = _join(r, 102, "archer", feet_in(CHEST_FEET), false)
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	var potion: StringName = &"potion_healing"
	var good: int = ItemDB.Grade.COMMON
	for m: NetMember in [ma, mb] as Array[NetMember]:
		m.player.inventory.clear()
		m.inventory_dirty = true
	_fill(r, near, [ItemStack.new(potion, 6, good), ItemStack.new(&"torch", 5, 0)] as Array[ItemStack])
	_tick(r, 12)
	check(worlds_agree(r) and _chest_text(b.surface.data, near).contains("potion_healing x6"), "setup: both see the chest")
	for n: int in [4, 5, 6] as Array[int]:  # of six: one has his four, the other two; of the last one; of none
		if n == 5:
			r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(near, 0, ItemStack.new(potion, 1, good)))
			_tick(r, 8)
		a.action = suit_press(fill_req(near, potion, n, 1))
		b.action = suit_press(fill_req(near, potion, n, 1))
		var for_a: NetProtocol.InputFrame = a.action.op
		var for_b: NetProtocol.InputFrame = b.action.op
		r.clients.reverse()
		_tick(r)
		r.clients.reverse()
		a.action = null
		b.action = null
		check(a.s.swap_waits(for_a) and b.s.swap_waits(for_b), "both wait for the answer")
		_tick(r, 12)
		check(not a.s.swap_waits(for_a) and not b.s.swap_waits(for_b), "both have it a round trip later")
		if n == 4:
			check_eq([ma.player.inventory.count_of(potion), mb.player.inventory.count_of(potion), data.chests[near].slots[0]], [4, 2, null], "the first has his four, the second the two that are left")
		elif n == 5:
			check_eq([ma.player.inventory.count_of(potion), mb.player.inventory.count_of(potion), data.chests[near].slots[0], ma.refused(Loadout.WHY_NONE), mb.refused(Loadout.WHY_NONE)],
				[5, 2, null, 0, 1], "the last potion, both in one tick: one has it, the other is refused, seven in all")
		else:
			check_eq([ma.player.inventory.count_of(potion), mb.player.inventory.count_of(potion), ma.refused(Loadout.WHY_NONE), mb.refused(Loadout.WHY_NONE)], [5, 2, 1, 2], "none left: both refused, seven in all still")
		check(worlds_agree(r) and a.s.local.player.inventory.describe() == ma.player.inventory.describe() and b.s.local.player.inventory.describe() == mb.player.inventory.describe(),
			"every machine has the same chest, and each its own bag")
	check(ma.player.inventory.slots[1] != null and ma.player.inventory.slots[1].count == 5, "in the slot he named")
	# Several things of one press, one request each.
	for f: NetProtocol.InputFrame in [fill_req(near, &"torch", 3), fill_req(near, potion, 4)] as Array[NetProtocol.InputFrame]:
		b.s.queue_op(f)
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(near, 0, ItemStack.new(potion, 9, good)))
	_tick(r, 16)
	check(mb.player.inventory.count_of(&"torch") == 3 and mb.player.inventory.count_of(potion) == 4 and worlds_agree(r), "torches and potions of one press (%s)" % mb.player.inventory.describe())
	# More things than the host takes at once: they wait their turn here, none is refused for coming too fast.
	var six: Array[StringName] = [&"potion_buff", &"holy_water", &"snare", &"roast_meat", &"mushroom_soup", &"dust_fire"]
	var asked: Array[NetProtocol.InputFrame] = []
	for i: int in six.size():
		r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(near, 2 + i, ItemStack.new(six[i], 5, ItemDB.normalize_grade(six[i], -1))))
	_tick(r, 60)
	var done: int = filled(mb)
	for id: StringName in six:
		asked.append(fill_req(near, id, 2))
		b.s.queue_op(asked[-1])
	_tick(r, 2)
	check(asked.any(b.s.swap_waits), "they are on their way")
	for i: int in 90:
		if not asked.any(b.s.swap_waits):
			break
		b.s.local_budget = mini(b.s.local_budget + 1, NetMember.OP_BUDGET_MAX)  # (as NetSession's own tick, which the rig does not run)
		_tick(r)
	check(filled(mb) - done == 6 and mb.refused("rate") == 0 and six.all(func(id: StringName) -> bool: return b.s.local.player.inventory.count_of(id) == 2),
		"six things of one press: all here when none waits any more (%s, %s)" % [b.s.local.player.inventory.describe(), mb.ops_refused])
	_free_rig(r)


static func suit_req(c: Vector2i, places: int, slots: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.SUIT, places, slots)
	f.map = Config.MAP_SURFACE
	f.cell = c
	return f


static func suit_press(f: NetProtocol.InputFrame) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.op = f
	return a


static func suited(m: NetMember) -> int:
	return m.ops_done.get("suit", 0)


static func _piece(id: StringName, durability: int) -> ItemStack:
	var s: ItemStack = ItemStack.new(id, 1, 0)
	s.durability = durability
	return s


## SUIT, straight into the host: what may be worn where is his to say; every refusal leaves the member and the chest as they were and is answered.
func _check_suit_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	var c: Client = await _join_quiet(r, 101, "miner", feet_in(CHEST_FEET))
	var m: NetMember = hm(r, c)
	var p: Player = m.player
	var inv: Inventory = p.inventory
	var key: Vector2i = CHEST_AT + Vector2i(-1, 0)
	data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	inv.clear()
	var own: StringName = StringName("%s_t1" % Combat.class_weapon("miner"))
	inv.slots[1] = _piece(own, 20)
	inv.put_on(Gear.PART_TOP, _piece(&"armor_t2", 90))
	var there: Array[ItemStack] = data.chest_at(key).slots
	there[2] = _piece(StringName("%s_t2" % Combat.class_weapon("miner")), 70)
	there[4] = _piece(&"armor_t1", 33)
	there[6] = _piece(&"sword_t1", 44)
	var was: String = inv.describe()
	var held: String = _chest_text(data, key)
	var both: int = 2 | 4 << 4
	for row: Array in [["down", SessionHost.WHY_DOWN], ["with the altar", AltarMove.WHY_CARRYING], ["a foe after somebody near", Suit.WHY_FOES], ["no chest there", Storage.WHY_NO_CHEST],
			["too far", Storage.WHY_REACH], ["another class's sword", Suit.WHY_NOTHING]]:
		var why: String = row[1]
		var f: NetProtocol.InputFrame = suit_req(CHEST_AT, 0b11, both)
		var life: Vitals.Life = p.vitals.life
		match why:
			SessionHost.WHY_DOWN:
				p.vitals.life = Vitals.Life.DOWN
			AltarMove.WHY_CARRYING:
				p.carrying_altar = true
			Suit.WHY_FOES:
				p.meal.foes = true
			Storage.WHY_NO_CHEST:
				f.cell += Vector2i(0, -1)
			Storage.WHY_REACH:
				p.teleport(feet_in(CHEST_FEET + Vector2i(0, -2)))
			Suit.WHY_NOTHING:
				f = suit_req(CHEST_AT, 0b1, 6)
		refill(m)
		m.inventory_dirty = false
		r.host._suit(m, f)
		check(m.refused(why) == 1 and m.inventory_dirty and inv.describe() == was and _chest_text(data, key) == held, "%s: refused (%s), nothing changed, and answered" % [row[0], m.ops_refused])
		p.vitals.life = life
		p.carrying_altar = false
		p.meal.foes = false
		p.teleport(feet_in(CHEST_FEET))
	var log: int = r.s.log_for(Config.MAP_SURFACE).size()
	refill(m)
	run_one(r, m, suit_req(CHEST_AT, 0b11, both))
	check(suited(m) == 1 and inv.slots[1].durability == 70 and inv.armor.durability == 33 and there[2].id == own and there[2].durability == 20 and there[4].id == &"armor_t2",
		"both changed, each as worn as it was (%s, %s)" % [Gear.describe_worn(inv), _chest_text(data, key)])
	check_eq(r.s.log_for(Config.MAP_SURFACE).size() - log, 2, "an edit for each slot")
	refill(m)
	run_one(r, m, suit_req(CHEST_AT, 0b11, both))
	check(inv.describe() == was and _chest_text(data, key) == held, "once more: as it was")
	# A slot that is not as he saw it: a friend had the coat first, or put one there. What did stay goes.
	var coat: ItemStack = there[4]
	there[4] = null
	refill(m)
	run_one(r, m, suit_req(CHEST_AT, 0b11, both))
	check(suited(m) == 3 and inv.slots[1].durability == 70 and inv.armor.id == &"armor_t2" and there[4] == null, "the coat was gone: the weapon alone, his own coat stays on (%s)" % Gear.describe_worn(inv))
	refill(m)
	there[4] = coat
	r.host._suit(m, suit_req(CHEST_AT, 0b10, 4 << 4 | Suit.bare(1)))
	check(inv.armor.id == &"armor_t2" and there[4] == coat and m.refused(Suit.WHY_NOTHING) == 2, "a coat lies where he saw none: it is not his to put on")
	_free_rig(r)


## Over the link: a guest's key, there and back; every machine has the same chest and he the bag his host has. A foe after him near: refused, and the wait ends.
func _check_suit_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var data: WorldData = r.surface.data
	var key: Vector2i = CHEST_AT + Vector2i(-1, 0)
	data.put_placeable(Rect2i(key, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	r.s.local.player.teleport(feet_in(Vector2i(58, 47)))
	var a: Client = _join(r, 101, "miner", feet_in(CHEST_FEET + Vector2i(-1, 0)), false)
	var b: Client = _join(r, 102, "archer", feet_in(CHEST_FEET), false)
	var m: NetMember = hm(r, b)
	m.player.inventory.clear()
	m.player.inventory.slots[3] = _piece(&"bow_t2", 100)
	m.player.inventory.put_on(Gear.PART_TOP, _piece(&"armor_t2", 91))
	m.inventory_dirty = true
	var full: Array[ItemStack] = []
	full.resize(Config.CHEST_SLOTS)
	full[7] = _piece(&"bow_t1", 0)
	full[8] = _piece(&"armor_t1", 12)
	full[9] = _piece(&"hat_t1", 55)
	_fill(r, key, full)
	_tick(r, 12)
	var suit: Suit = Suit.new()
	for place: int in 3:
		suit.remember("w", 0, key, place, full[7 + place].id, 7 + place)
	var chest: WorldData.Chest = b.surface.data.chests[key]
	var ask: NetProtocol.InputFrame = suit_req(key, suit.mask(chest), suit.words(suit.mask(chest)))
	var before: String = m.player.inventory.describe()
	var held: String = _chest_text(data, key)
	check(ask.slot == 0b111 and worlds_agree(r), "setup: he sees the three pieces there")
	for round: int in 2:
		if round == 1:
			suit.turned({0: &"bow_t2", 1: &"armor_t2", 2: &""})
			ask = suit_req(key, suit.mask(chest), suit.words(suit.mask(chest)))
		press(r, null, b, suit_press(ask))
		check(b.s.swap_waits(ask), "he waits for the answer")
		_tick(r, 12)
		var mine: Inventory = b.s.local.player.inventory
		check(not b.s.swap_waits(ask) and suited(m) == round + 1, "answered")
		check(mine.describe() == m.player.inventory.describe() and Gear.describe_worn(mine) == Gear.describe_worn(m.player.inventory) and worlds_agree(r), "his bag is his host's, the chest everyone's")
		if round == 0:
			check(mine.slots[3].id == &"bow_t1" and mine.slots[3].broken() and mine.armor.durability == 12 and mine.piece(Gear.PART_HAT).durability == 55
				and a.surface.data.chests[key].slots[8].durability == 91 and a.surface.data.chests[key].slots[9] == null, "all three on; the friend sees his silver there, and the hat's slot empty")
	check(m.player.inventory.describe() == before and _chest_text(data, key) == held, "and back, the hat off again")
	m.player.meal.foes = true
	m.player.meal._looks_in = 1000
	press(r, null, b, suit_press(ask))
	_tick(r, 12)
	check(m.refused(Suit.WHY_FOES) == 1 and not b.s.swap_waits(ask) and m.player.inventory.describe() == before, "a foe after him: refused, and he waits no more")
	_free_rig(r)


## A client crafts a tier-1 sword at the anvil the host placed (a CRAFT of the chain), puts armour on (ARMOR), fights a
## heretic (the sword wears per attack, the armour per knife) and dies (the death wear): at every inventory the host sends
## its durability is the host's.
func _check_gear_flow() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var data: WorldData = r.surface.data
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(62, 51), WorldData.PLACEABLE_ANVIL))
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(63, 51), WorldData.PLACEABLE_ANVIL))
	var c: Client = _join(r, 101, "paladin", feet_in(Vector2i(63, 52)), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	give(m, &"ingot_iron", 5)
	give(m, &"planks", 2)
	give(m, &"armor_t1", 1)
	_tick(r, 3)
	var cinv: Inventory = c.s.local.player.inventory
	var craft: NetBot.Action = NetBot.Action.new()
	craft.op = Main.craft_request(Crafting.index_of(&"sword_t1"))
	press(r, null, c, craft)
	_tick(r, 3)
	check_eq(cinv.count_of(&"sword_t1"), 1, "the client crafted a tier-1 sword at the host's anvil (a CRAFT)")
	var sword_slot: int = slot_of(cinv, &"sword_t1")
	check_eq(cinv.stack_at(sword_slot).durability, 120, "new: full durability")
	var on: NetBot.Action = NetBot.Action.new()
	on.op = Main.request(NetProtocol.Op.ARMOR, slot_of(cinv, &"armor_t1"))
	press(r, null, c, on)
	_tick(r, 3)
	check(cinv.armor != null and cinv.armor.id == &"armor_t1" and m.player.inventory.armor != null, "the armour on (ARMOR), on both")
	# Fight a heretic outside the light: attacks wear the sword, knives the armour.
	press(r, null, c, _select(sword_slot))
	var f: Vector2 = spot(r)
	var h: HereticSim = r.host.arenas[Config.MAP_SURFACE].spawn_heretic(f)
	var walk: int = bot_run(r, c, "walkto:%d,%d" % [Aim.feet_cell(f).x, Aim.feet_cell(f).y - 2], 400)
	check(walk < 400, "the client walked to the heretic")
	var mism: int = 0
	var inventories: int = c.s.client.inventories
	var ticks: int = 0
	while h.alive() and ticks < 900:
		c.action = swing_at(_drawn_foe(r, c, h.id, h.pos))
		_tick(r)
		ticks += 1
		if c.s.client.inventories != inventories:
			inventories = c.s.client.inventories
			if Gear.describe(cinv.stack_at(sword_slot)) != Gear.describe(m.player.inventory.stack_at(sword_slot)) \
					and r.delay == 0:
				mism += 1
	c.action = null
	_tick(r, 4)
	var attacks: int = m.combat_count("attacks")
	var hurt: int = m.combat_count("hurt")
	check(not h.alive() and attacks > 0, "the heretic died (%d attacks)" % attacks)
	check_eq(m.player.inventory.stack_at(sword_slot).durability, 120 - attacks, "the host's sword wore one per attack")
	check_eq(cinv.stack_at(sword_slot).durability, 120 - attacks, "and the client's inventory says the same")
	check_eq(m.player.inventory.armor.durability, 100 - hurt, "the armour wore one per knife (%d)" % hurt)
	check_eq(cinv.armor.durability, 100 - hurt, "and the client's says the same")
	check_eq(mism, 0, "every inventory the client got carried the host's durability")
	# Death on the client's machine: down, give up (F held), the bag, the death wear. A stone in hand by then, and spares: only what it fought
	# with and the armour on it wear.
	for spare: StringName in [&"bow_t1", &"sword_t1", &"armor_t1", &"stone_a"]:
		give(m, spare, 1)
	_tick(r, 3)
	press(r, null, c, _select(slot_of(cinv, &"stone_a")))
	_tick(r, 3)
	check_eq(m.player.inventory.selected, slot_of(cinv, &"stone_a"), "a stone in hand, on the host too")
	m.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 3)  # its machine shows it down: F pressed before that is no give-up (Player.make_frame)
	c.action = holding_f()
	var t2: int = 0
	while m.player.vitals.life != Vitals.Life.DEAD and t2 < 200:
		_tick(r)
		t2 += 1
	c.action = null
	_tick(r, 4)
	var sword_after: int = 120 - attacks - Gear.death_wear_points(&"sword_t1")
	check_eq(m.player.vitals.life, Vitals.Life.DEAD, "the client gave up: dead")
	check_eq(m.player.inventory.stack_at(sword_slot).durability, sword_after, "the death wore the sword by %d on the host" % (
		Gear.death_wear_points(&"sword_t1")))
	check_eq(cinv.stack_at(sword_slot).durability, sword_after, "the client's inventory holds the host's %d" % sword_after)
	check_eq(cinv.armor.durability, 100 - hurt - Gear.death_wear_points(&"armor_t1"), "the armour too")
	for inv: Inventory in [m.player.inventory, cinv] as Array[Inventory]:
		var whole: int = 0
		for i: int in inv.size():
			var s: ItemStack = inv.stack_at(i)
			whole += int(s != null and i != sword_slot and s.max_durability() > 0 and not s.worn())
		check_eq(whole, 3, "the spares (a bow, a sword, an armour) did not wear")
	check(data.get_value(WorldData.Layer.PLACEABLE, Aim.feet_cell(m.player.sim_position)) == WorldData.PLACEABLE_BAG
		or not data.drops.is_empty(), "a bag fell with part of the materials")
	_free_rig(r)


## A client chops a tree to a stump (five swings, predicted like any action, the stump an edit both see); the host and a
## late joiner see the stump; the logs are in the client's inventory; the stump grows back on the host's forest and the
## client sees that edit too.
func _check_chop_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 2
	await await_frames(1)
	var data: WorldData = r.surface.data
	var c: Client = _join(r, 101, "herbalist", feet_in(TREE_FEET), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	give(m, &"axe", 1)
	_tick(r, 2 * r.delay + 2)
	var cinv: Inventory = c.s.local.player.inventory
	press(r, null, c, _select(slot_of(cinv, &"axe")))
	var swing: NetBot.Action = NetBot.Action.new()
	swing.mouse = centre_of(TREE)
	swing.aiming = true
	swing.use_held = true
	c.action = swing
	var ticks: int = tick_until(r, func() -> bool: return data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_STUMP,
		Config.TREE_CHOP_HITS * PlayerSim.action_ticks(RigData.Anim.AXE) + 60)
	c.action = null
	_tick(r, PlayerSim.action_ticks(RigData.Anim.AXE) + 2 * r.delay + 4)
	check_eq(data.get_value(WorldData.Layer.PLACEABLE, TREE), WorldData.PLACEABLE_STUMP, "the client's axe felled the tree on the host (%d ticks)" % ticks)
	check_eq(c.surface.data.get_value(WorldData.Layer.PLACEABLE, TREE), WorldData.PLACEABLE_STUMP, "the client sees the stump")
	check_eq(m.ops_done.get("chop", 0), Config.TREE_CHOP_HITS, "five chops")
	check_eq(cinv.count_of(&"log"), Config.TREE_LOGS, "the logs reached the client's inventory")
	var axes: int = m.actions_seen.get("axe", 0)
	check(axes >= Config.TREE_CHOP_HITS, "the host played the axe swings")
	check_eq(c.s.client.prediction.action_corrections, 0, "the client predicted every swing (no action correction)")
	check_prediction("chop", c)
	check_eq(c.surface.fixtures.verify().get("mismatches", -1), 0, "the client draws the stump = its data")
	var late: Client = _join(r, 102, "cleric", feet_in(Vector2i(80, 54)), false)
	check_eq(late.surface.data.get_value(WorldData.Layer.PLACEABLE, TREE), WorldData.PLACEABLE_STUMP, "a late joiner gets the stump")
	var f: Forest = r.host.forest_of(Config.MAP_SURFACE)
	var left: int = f.regrow.get(TREE, -1)
	check(left > 0 and left < Config.TREE_REGROW_TICKS, "the host's forest counts the stump down (%d ticks left)" % left)
	f.regrow[TREE] = 2
	_tick(r, 2 + 2 * r.delay + 2)
	check(data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_TREE
		and c.surface.data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_TREE
		and late.surface.data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_TREE,
		"it grew back on the host and both clients saw the edit")
	# The same tree with the silver axe: the host fells it at the third swing.
	m.player.inventory.clear()
	give(m, &"axe_t2", 1)
	_tick(r, 2 * r.delay + 2)
	press(r, null, c, _select(slot_of(cinv, &"axe_t2")))
	c.action = swing
	tick_until(r, func() -> bool: return data.get_value(WorldData.Layer.PLACEABLE, TREE) == WorldData.PLACEABLE_STUMP,
		Config.TREE_CHOP_HITS * PlayerSim.action_ticks(RigData.Anim.AXE) + 60)
	c.action = null
	_tick(r, PlayerSim.action_ticks(RigData.Anim.AXE) + 2 * r.delay + 4)
	check_eq([m.ops_done.get("chop", 0), cinv.count_of(&"log"), c.surface.data.get_value(WorldData.Layer.PLACEABLE, TREE)],
		[2 * Config.TREE_CHOP_HITS - Config.SILVER_AXE_LEFT_HITS, Config.TREE_LOGS, WorldData.PLACEABLE_STUMP], "three chops of the silver axe, the logs, the stump there too")
	check_eq(c.s.client.prediction.action_corrections, 0, "and predicted as well")
	check(worlds_agree(r), "worlds agree")
	_free_rig(r)


## Four players with a 3-tick one-way delay: the host builds a wall row, the archer chops the tree, the miner and the cleric
## use the chest at once; every world, position and inventory agrees and the predictions got only the host's events wrong.
func _check_four_builders() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var data: WorldData = r.surface.data
	var hp: Player = r.s.local.player
	hp.inventory.clear()
	give(r.s.local, &"stone_wall", 20)
	give(r.s.local, &"storage_chest", 1)
	hp.inventory.select(slot_of(hp.inventory, &"storage_chest"))
	hp.teleport(feet_in(CHEST_FEET))
	press(r, click_at(centre_of(CHEST_AT)))
	var key: Vector2i = data.footprint_at(CHEST_AT).position
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(key, 0, ItemStack.new(&"planks", 40, ItemDB.Grade.NONE)))
	r.host.apply_world_edit(EditLog.WorldEdit.chest_slot(key, 1, ItemStack.new(&"stone_a", 40, ItemDB.Grade.NONE)))
	var archer: Client = _join(r, 101, "archer", feet_in(TREE_FEET), false)
	var miner: Client = _join(r, 102, "miner", feet_in(CHEST_FEET + Vector2i(-2, 0)), false)
	var cleric: Client = _join(r, 103, "cleric", feet_in(CHEST_FEET + Vector2i(2, 0)), false)
	give(hm(r, archer), &"axe", 1)
	_tick(r, 2 * r.delay + 2)
	press(r, null, archer, _select(slot_of(archer.s.local.player.inventory, &"axe")))
	var swing: NetBot.Action = NetBot.Action.new()
	swing.mouse = centre_of(TREE)
	swing.aiming = true
	swing.use_held = true
	archer.action = swing
	miner.action = chest_click(key, true, 0)
	cleric.action = chest_click(key, true, 1)
	_tick(r)
	miner.action = null
	cleric.action = null
	# The host builds a row of walls south of the light meanwhile (its own clicks).
	hp.inventory.select(slot_of(hp.inventory, &"stone_wall"))
	for x: int in range(56, 61):
		host_builds(r, Building.STONE_WALL, Vector2i(x, 60))
	_tick(r, Config.TREE_CHOP_HITS * PlayerSim.action_ticks(RigData.Anim.AXE) + 10)
	archer.action = null
	_tick(r, 2 * r.delay + 30)
	check_eq(data.get_value(WorldData.Layer.PLACEABLE, TREE), WorldData.PLACEABLE_STUMP, "four: the archer felled the tree")
	check(hm(r, miner).player.inventory.count_of(&"planks") == 40 and hm(r, cleric).player.inventory.count_of(&"stone_a") == 40,
		"four: the miner took the planks, the cleric the stones, in one tick")
	check_eq(r.host.builds_done, 5, "four: the host built five walls")
	check(worlds_agree(r), "four: every world = the host's")
	for c: Client in [archer, miner, cleric]:
		check_eq(c.s.local.player.inventory.describe(), hm(r, c).player.inventory.describe(), "four: %s's inventory = the host's" % c.s.local.class_id)
		check_eq(c.s.local.player.sim_position, hm(r, c).player.sim_position, "four: %s stands where the host has it" % c.s.local.class_id)
		check_prediction("four: %s" % c.s.local.class_id, c)
	_free_rig(r)


## M7-rf (the human's decision, protocol v9): floor pieces in a session. A client lays two floor pieces (USE through the
## wire, outside the light: two each), steps back; the host builds a wall on one and a door on the other (its clicks); both
## worlds and drawings agree. A late joiner gets the walls on their floor pieces in its snapshot. The client's right-click
## (DEMOLISH) on the wall takes the wall down first, the floor piece stays, its stone wall back; again: the floor piece up.
## The host's right-click on the door the same. Every world, drawing and inventory as the host has them; one-way delay 2.
func _check_floor_flow() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 2
	await await_frames(1)
	var data: WorldData = r.surface.data
	var hp: Player = r.s.local.player
	hp.inventory.clear()
	give(r.s.local, &"stone_wall", 10)
	give(r.s.local, &"door", 2)
	var a: Vector2i = Vector2i(68, 57)
	var b: Vector2i = Vector2i(70, 57)
	var c: Client = _join(r, 101, "miner", feet_in(Vector2i(69, 53)), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	give(m, &"stone_floor", 8)
	_tick(r, 2 * r.delay + 2)
	var cinv: Inventory = c.s.local.player.inventory
	var pause: int = 2 * r.delay + 4
	# M7-rf review: the client's bot waits for each of its floor pieces to come back from the host (waitfloor at run time).
	var took: int = bot_run(r, c, ("select:%d;walkto:69,56;aimat:%d,%d;use:1;waitfloor:%d,%d,stone,120;aimat:%d,%d;use:1;" +
		"waitfloor:%d,%d,stone,120;walkto:69,52") % [slot_of(cinv, &"stone_floor") + 1, a.x, a.y, a.x, a.y, b.x, b.y, b.x, b.y], 900)
	check(took < 200, "the client's bot saw both floor pieces come back (waitfloor; %d ticks, a wait times out at 120)" % took)
	_tick(r, pause)
	check(data.has_floor_piece(a) and data.has_floor_piece(b) and m.player.inventory.count_of(&"stone_floor") == 4,
		"the client laid two floor pieces through the wire (two each outside the light)")
	check(c.surface.data.has_floor_piece(a) and c.surface.data.has_floor_piece(b), "the client sees them (FLOOR_PIECE edits)")
	check(host_builds(r, Building.STONE_WALL, a), "the host built a wall on the client's floor piece")
	check(host_builds(r, Building.DOOR, b), "and a door on the other")
	hp.teleport(feet_in(Vector2i(66, 53)))
	_tick(r, 2 * r.delay + 2)
	for w: WorldData in [data, c.surface.data]:
		check(Walls.kind_at(w, a) == Walls.KIND_STONE and w.has_floor_piece(a) and Walls.is_door(w, b) and w.has_floor_piece(b),
			"%s: the wall and the door each stand on a floor piece" % ("host" if w == data else "client"))
	check(worlds_agree(r), "the client's world = the host's")
	check_eq(c.surface.builds.verify(), {"built": 2, "mismatches": 0} as Dictionary[String, int], "the client draws them = its data")
	# A late joiner: the walls on their floor pieces in the snapshot.
	var late: Client = _join(r, 102, "archer", feet_in(Vector2i(60, 50)), false)
	check(late.s.active and late.surface.data.content_hash() == data.content_hash(), "the late joiner has the host's world")
	check(late.surface.data.has_floor_piece(a) and Walls.kind_at(late.surface.data, a) == Walls.KIND_STONE
		and late.surface.data.has_floor_piece(b) and Walls.is_door(late.surface.data, b) and late.surface.data.floor_piece_count() == 2,
		"its snapshot: the wall and the door on their floor pieces")
	check_eq(late.surface.builds.verify(), {"built": 2, "mismatches": 0} as Dictionary[String, int], "and draws them")
	# The client's right-click on the wall: the wall first, then the floor piece (its own piece back each time).
	var stones_before: int = m.player.inventory.count_of(&"stone_wall")
	bot_run(r, c, "walkto:67,56", 600)
	_tick(r, pause)
	press(r, null, c, wreck_at(a))
	_tick(r, pause)
	for w2: WorldData in [data, c.surface.data, late.surface.data]:
		check(Walls.kind_at(w2, a) == Walls.KIND_NONE and w2.has_floor_piece(a), "a right-click: the wall down, the floor piece stays")
	check_eq(m.player.inventory.count_of(&"stone_wall") - stones_before, Config.BUILD_REFUND, "the client got its stone wall back")
	check(worlds_agree(r), "every world = the host's after the wall came down")
	_tick(r, Config.NET_OP_INTERVAL_TICKS)
	press(r, null, c, wreck_at(a))
	_tick(r, pause)
	check(not data.has_floor_piece(a) and not c.surface.data.has_floor_piece(a) and not late.surface.data.has_floor_piece(a),
		"again: the floor piece up on every machine")
	check_eq(m.player.inventory.count_of(&"stone_floor"), 4 + Config.BUILD_REFUND, "the client got its stone floor back")
	check_eq(m.ops_done.get("demolish", 0), 2, "two DEMOLISH requests done")
	# The host's right-click on the door: the door, then its floor piece.
	var doors_before: int = hp.inventory.count_of(&"door")
	hp.teleport(feet_in(b + Vector2i(1, -1)))
	press(r, wreck_at(b))
	_tick(r, pause)
	check(not Walls.is_door(data, b) and data.has_floor_piece(b) and not Walls.is_door(c.surface.data, b)
		and c.surface.data.has_floor_piece(b) and hp.inventory.count_of(&"door") == doors_before + Config.BUILD_REFUND,
		"the host's right-click: the door down (its door back), the floor piece stays, the client sees it")
	_tick(r, Config.NET_OP_INTERVAL_TICKS)
	press(r, wreck_at(b))
	_tick(r, pause)
	check(not data.has_floor_piece(b) and not c.surface.data.has_floor_piece(b) and hp.inventory.count_of(&"stone_floor") == 1,
		"again: the floor piece up (a stone floor back)")
	check(worlds_agree(r) and late.surface.data.content_hash() == data.content_hash(), "every world = the host's at the end")
	for cl: Client in [c, late]:
		check_eq(cl.surface.builds.verify(), {"built": 0, "mismatches": 0} as Dictionary[String, int],
			"%s draws nothing built" % cl.s.local.class_id)
	check_eq(c.s.local.player.inventory.describe(), m.player.inventory.describe(), "the client's inventory = the host's")
	check_prediction("floor pieces", c)
	check_no_jump("floor pieces", c)
	_free_rig(r)


## M7-rf review (IMPL README "M7-rf 철거 요청의 본 조각"): a DEMOLISH names the piece its sender saw on top, so two right-clicks
## on one wall standing on a floor piece never take the floor piece unseen. Two clients click the same wall in one tick: one
## gets the wall, the other's is refused (the top piece changed), the floor piece stays. One client with a 200 ms round trip
## clicks a door again before its first click came back: the same; a click once the edit is there takes the floor piece. Every
## world and inventory as the host has them.
func _check_demolish_race() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 2
	await await_frames(1)
	var data: WorldData = r.surface.data
	var w: Vector2i = Vector2i(68, 57)
	r.host.apply_world_edit(Building.edit_for(Building.STONE_FLOOR, w))
	r.host.apply_world_edit(Building.edit_for(Building.STONE_WALL, w))
	var a: Client = _join(r, 101, "miner", feet_in(w + Vector2i(-1, 0)), false)
	var b: Client = _join(r, 102, "archer", feet_in(w + Vector2i(1, 0)), false)
	_tick(r, 2 * r.delay + 2)
	check(a.surface.data.has_floor_piece(w) and Walls.is_built(a.surface.data, w) and Walls.is_built(b.surface.data, w),
		"both clients see the wall on its floor piece")
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	var walls0: int = ma.player.inventory.count_of(&"stone_wall") + mb.player.inventory.count_of(&"stone_wall")
	var floors0: int = ma.player.inventory.count_of(&"stone_floor") + mb.player.inventory.count_of(&"stone_floor")
	a.action = wreck_at(w)
	b.action = wreck_at(w)
	_tick(r)
	a.action = null
	b.action = null
	_tick(r, 2 * r.delay + 4)
	var walls_back: int = ma.player.inventory.count_of(&"stone_wall") + mb.player.inventory.count_of(&"stone_wall") - walls0
	var floors_back: int = ma.player.inventory.count_of(&"stone_floor") + mb.player.inventory.count_of(&"stone_floor") - floors0
	var changed: int = ma.refused(Building.WHY_TOP_CHANGED) + mb.refused(Building.WHY_TOP_CHANGED)
	check(not Walls.is_built(data, w) and data.has_floor_piece(w) and walls_back == Config.BUILD_REFUND and floors_back == 0
		and changed == 1, "two right-clicks on the wall in one tick: the wall down once, the other refused (the top piece " +
		"changed), the floor piece stays (walls back %d, floors back %d, refused %d)" % [walls_back, floors_back, changed])
	check(worlds_agree(r), "both clients' worlds = the host's")
	_free_rig(r)
	# One client, one-way delay 6: a second click on a door before the first click's edit came back.
	var r2: Rig = _rig("paladin")
	r2.delay = 6
	await await_frames(1)
	var data2: WorldData = r2.surface.data
	var dc: Vector2i = Vector2i(70, 57)
	r2.host.apply_world_edit(Building.edit_for(Building.STONE_FLOOR, dc))
	r2.host.apply_world_edit(Building.edit_for(Building.DOOR, dc))
	var c: Client = _join(r2, 101, "miner", feet_in(dc + Vector2i(-1, 0)), false)
	_tick(r2, 2 * r2.delay + 2)
	var m: NetMember = hm(r2, c)
	var doors0: int = m.player.inventory.count_of(&"door")
	var floors1: int = m.player.inventory.count_of(&"stone_floor")
	press(r2, null, c, wreck_at(dc))
	_tick(r2, Config.NET_OP_INTERVAL_TICKS + 1)
	var saw_door: bool = Walls.is_door(c.surface.data, dc)
	press(r2, null, c, wreck_at(dc))
	_tick(r2, 2 * r2.delay + 4)
	check(saw_door and not Walls.is_door(data2, dc) and data2.has_floor_piece(dc) and m.refused(Building.WHY_TOP_CHANGED) == 1
		and m.player.inventory.count_of(&"door") - doors0 == Config.BUILD_REFUND and m.player.inventory.count_of(&"stone_floor") == floors1,
		"a second click while it still saw the door (%s): refused, the floor piece stays, one door back (refusals %s)" % [
		saw_door, m.ops_refused])
	press(r2, null, c, wreck_at(dc))
	_tick(r2, 2 * r2.delay + 4)
	check(not data2.has_floor_piece(dc) and m.player.inventory.count_of(&"stone_floor") - floors1 == Config.BUILD_REFUND,
		"a click once the door's edit was there: the floor piece up (a stone floor back)")
	check(worlds_agree(r2) and c.s.local.player.inventory.describe() == m.player.inventory.describe(),
		"the client's world and inventory = the host's")
	check_prediction("demolish race", c)
	_free_rig(r2)


## M7-rf review: a hello of another protocol version (8 = M7c, 10) is refused with `version`: no member, no world stream, one
## refused message to that peer and nothing else (README "M7-rf": a version 8 peer would misread the floor piece layer).
func _check_version_refused() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var peer: int = 150
	for v: int in [NetProtocol.VERSION - 1, NetProtocol.VERSION + 1]:
		var before: int = r.host.refusals.get("version", 0)
		r.host.on_hello(peer, NetProtocol.encode_hello(NetProtocol.class_index("miner"), v))
		var to_peer: Array[Array] = r.s.take_for(peer)
		var refused: int = 0
		for msg: Array in to_peer:
			var payload: PackedByteArray = msg[2]
			if str(msg[1]) == "refused" and NetProtocol.decode_refusal(payload) == "version":
				refused += 1
		var after: int = r.host.refusals.get("version", 0)
		check(after - before == 1 and member_of_peer(r, peer) == null and not r.host.streams.has(peer) and refused == 1
			and to_peer.size() == 1, "a hello of version %d: refused (version), no member, no stream, one message (%d)" % [v,
			to_peer.size()])
		peer += 1  # a new peer for the next try (a refused peer's second hello is a bad message)
	_free_rig(r)


# --- traffic ---------------------------------------------------------------------------------------------------------------

## ENet payload bytes to two clients (one process, host -> clients): a piece built, a door toggled, a piece taken down; a
## chest session (two clients storing and taking a stack every 20 ticks for 4 s).
func _measure_build_traffic() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 1
	await await_frames(1)
	var data: WorldData = r.surface.data
	var hp: Player = r.s.local.player
	hp.inventory.clear()
	give(r.s.local, &"stone_wall", 10)
	give(r.s.local, &"door", 2)
	give(r.s.local, &"storage_chest", 1)
	var a: Client = _join(r, 101, "miner", feet_in(CHEST_FEET + Vector2i(-2, 0)), false)
	var b: Client = _join(r, 102, "archer", feet_in(CHEST_FEET + Vector2i(2, 0)), false)
	_tick(r, 60)
	var lines: PackedStringArray = []
	var before: Dictionary[String, int] = r.bytes_by_kind.duplicate()
	var edits_before: int = r.s.log_for(Config.MAP_SURFACE).size()
	hp.teleport(feet_in(Vector2i(66, 54)))
	hp.inventory.select(slot_of(hp.inventory, &"stone_wall"))
	press(r, click_at(centre_of(Vector2i(67, 55))))
	_tick(r, 59)
	var one_wall: float = _rate_since(r, before, 60, lines, "one wall built (1 s window)")
	var wall_bytes: int = 0
	for k: String in r.bytes_by_kind:
		var was: int = before.get(k, 0)
		wall_bytes += r.bytes_by_kind[k] - was
	before = r.bytes_by_kind.duplicate()
	hp.inventory.select(slot_of(hp.inventory, &"door"))
	press(r, click_at(centre_of(Vector2i(67, 53))))
	press(r, f_at(Vector2i(67, 53)))
	press(r, f_at(Vector2i(67, 53)))
	_tick(r, 57)
	var door_rate: float = _rate_since(r, before, 60, lines, "a door built, opened and closed (1 s window)")
	before = r.bytes_by_kind.duplicate()
	press(r, NetBot.Action.new())
	var wreck: NetBot.Action = NetBot.Action.new()
	wreck.op = Main.request(NetProtocol.Op.DEMOLISH)
	wreck.mouse = centre_of(Vector2i(67, 55))
	wreck.aiming = true
	press(r, wreck)
	_tick(r, 58)
	var wreck_rate: float = _rate_since(r, before, 60, lines, "a wall taken down (1 s window)")
	var edits: int = r.s.log_for(Config.MAP_SURFACE).size() - edits_before
	check(edits == 5 and one_wall > 0.0 and one_wall < 300.0 and door_rate < 400.0 and wreck_rate < 300.0,
		"building costs a few edits and one inventory: %d edits, a wall %.0f B/s, door %.0f B/s, wreck %.0f B/s" % [edits,
		one_wall, door_rate, wreck_rate])
	note("one wall built = %d B to two clients (11 B edit each + the builder's own inventory)" % wall_bytes)
	# The chest session.
	hp.inventory.select(slot_of(hp.inventory, &"storage_chest"))
	hp.teleport(feet_in(CHEST_FEET))
	press(r, click_at(centre_of(CHEST_AT)))
	hp.teleport(feet_in(Vector2i(58, 47)))
	var key: Vector2i = data.footprint_at(CHEST_AT).position
	give(hm(r, a), &"stone_a", 60)
	give(hm(r, b), &"planks", 30)
	_tick(r, 30)
	before = r.bytes_by_kind.duplicate()
	var moves: int = 0
	for i: int in 12:
		var store: bool = i % 2 == 0
		press(r, null, a, chest_click(key, not store, 0 if not store else slot_of(a.s.local.player.inventory, &"stone_a")))
		_tick(r, 9)
		b.action = chest_click(key, not store, 1 if not store else slot_of(b.s.local.player.inventory, &"planks"))
		_tick(r)
		b.action = null
		_tick(r, 9)
		moves += 2
	var chest_rate: float = _rate_since(r, before, 12 * 20, lines, "two players storing and taking (%d moves in 4 s)" % moves)
	var own: int = 0
	for k2: String in ["edit", "inventory"]:
		var was2: int = before.get(k2, 0)
		own += r.bytes_by_kind.get(k2, 0) - was2
	var own_rate: float = own * float(Config.NET_TICK_RATE) / (12 * 20)
	# format-29: 800 -> 900 B/s. A move sends the mover its inventory, which carries five more worn slots and their flags (16 B: 96 B/s of the
	# 894 here; the rest is as it was, 798). The hats: 124 items, so the inventory's list of what was seen takes a byte more (6 B/s: 900).
	# The third dungeon's gear: 159 items, four bytes more of it (924).
	check(r.host.chest_moves >= moves - 2 and own_rate < 930.0 and chest_rate < 3000.0,
		"a chest session: %.0f B/s to two clients for %d moves, of which the chest's own (edits + inventories) %.0f B/s" % [
		chest_rate, r.host.chest_moves, own_rate])
	note("one chest slot edit = %d B (+ 2 B RPC); a move changes 1..2 slots and sends the mover its inventory (%d B)" % [
		EditLog.HEADER_SIZE + 1 + EditLog.CHEST_EDIT_SIZE, NetProtocol.encode_inventory(hm(r, a).player.inventory, 0).size()])
	check(worlds_agree(r), "traffic: worlds agree")
	note("M7c traffic, one process, ENet payload bytes host -> two clients: %s" % "; ".join(lines))
	_free_rig(r)
