extends "res://tests/base_test.gd"
## Net pieces in one process (no other processes; tests/test_net_session.gd runs real sessions):
## wire format (round trips, every truncation, random garbage), roster (the real 9-player cap,
## slot reuse), host input gate (order, duplicates, rate limit, smoothing, a host hitch), the host
## deriving each client's facing, client prediction against a simulated host over a delayed lossy
## link, interpolation and the host clock estimate, the world snapshot (every layer, chunks, the
## joiner's checks) and its size and join time for 128x96 and synthetic 512x512 worlds, the edit
## log after a snapshot, the bot script, the CLI flags, the RPC table, and the transports (ENet host
## + join between two SceneMultiplayers, Steam unavailable).

const Runner := preload("res://tests/run_all.gd")
const CombatTest := preload("res://tests/test_combat.gd")
const KindsTest := preload("res://tests/test_kinds.gd")
const EV := NetProtocol.ShotEvent.Kind

const RPC_CHANNELS: Dictionary[String, int] = {
	"_rpc_hello": NetProtocol.CH_CONTROL, "_rpc_world": NetProtocol.CH_CONTROL, "_rpc_welcome": NetProtocol.CH_CONTROL,
	"_rpc_refused": NetProtocol.CH_CONTROL, "_rpc_joined": NetProtocol.CH_CONTROL,
	"_rpc_left": NetProtocol.CH_CONTROL, "_rpc_edit": NetProtocol.CH_CONTROL, "_rpc_inventory": NetProtocol.CH_CONTROL,
	"_rpc_map": NetProtocol.CH_CONTROL,
	"_rpc_keyframe": NetProtocol.CH_CONTROL, "_rpc_go": NetProtocol.CH_CONTROL,
	"_rpc_done": NetProtocol.CH_CONTROL, "_rpc_finish": NetProtocol.CH_CONTROL,
	"_rpc_input": NetProtocol.CH_INPUT, "_rpc_state": NetProtocol.CH_STATE,
	"_rpc_enemies": NetProtocol.CH_ENEMY, "_rpc_enemy_keyframe": NetProtocol.CH_CONTROL, "_rpc_shots": NetProtocol.CH_CONTROL,
	"_rpc_skills": NetProtocol.CH_CONTROL,  # M9c: the owner's skill state
	"_rpc_vespers": NetProtocol.CH_CONTROL,  # M10b: the prayer events (the surface), the zeals (everyone)
	"_rpc_wild": NetProtocol.CH_CREATURE, "_rpc_wild_keyframe": NetProtocol.CH_CONTROL,  # M11c: the creatures in a client's view
	"_rpc_tally": NetProtocol.CH_CONTROL,  # M11c: the world's collection
	"_rpc_sheet": NetProtocol.CH_CONTROL,  # M13b: a joiner's character, before its hello
	"_rpc_style": NetProtocol.CH_CONTROL,  # 2-4a: a joiner's look, before its hello
	"_rpc_sign": NetProtocol.CH_CONTROL, "_rpc_roster": NetProtocol.CH_CONTROL,  # v21: a joiner's name, the room's names
	"_rpc_stash": NetProtocol.CH_CONTROL,  # v21: where a client's death bag fell
	"_rpc_world_rows": NetProtocol.CH_CONTROL,  # format-29 (v29): the collection message (the rows that changed)
	"_rpc_worn": NetProtocol.CH_CONTROL,  # format-29 (v29): a player's worn look
	"_rpc_your_elite": NetProtocol.CH_CONTROL,  # v29: an elite fell that its receiver fought
}
## M10-fix: the RPCs a version refusal needs, at the numbers every build since v9 gives them (Godot numbers a node's RPCs by their
## sorted names): an older or newer client's hello must reach the host's `_rpc_hello` and the host's refusal its `_rpc_refused`, so a
## new RPC must sort after "_rpc_refused" (M10b's "_rpc_prayer" sorted before it: a v11 client got no `refused: version`).
const RPC_STABLE: Dictionary[String, int] = {"_rpc_hello": 6, "_rpc_refused": 13}
## format-29 (docs/design/format.md "접속"): every RPC of protocol v28 in the order Godot numbers them (their sorted names). A new RPC's name
## sorts after the last of these (v29: `_rpc_world_rows`, `_rpc_worn`, `_rpc_your_elite`), so each of them keeps its number.
const RPC_V28: PackedStringArray = ["_rpc_done", "_rpc_edit", "_rpc_enemies", "_rpc_enemy_keyframe", "_rpc_finish", "_rpc_go", "_rpc_hello",
	"_rpc_input", "_rpc_inventory", "_rpc_joined", "_rpc_keyframe", "_rpc_left", "_rpc_map", "_rpc_refused", "_rpc_roster", "_rpc_sheet",
	"_rpc_shots", "_rpc_sign", "_rpc_skills", "_rpc_stash", "_rpc_state", "_rpc_style", "_rpc_tally", "_rpc_vespers", "_rpc_welcome", "_rpc_wild",
	"_rpc_wild_keyframe", "_rpc_world"]
## Only these may be called by clients; everything else only by the host (authority).
const CLIENT_CALLABLE: PackedStringArray = ["_rpc_hello", "_rpc_input", "_rpc_done", "_rpc_sheet", "_rpc_style", "_rpc_sign"]
const UNRELIABLE: PackedStringArray = ["_rpc_input", "_rpc_state", "_rpc_enemies", "_rpc_wild"]


func run() -> Array[String]:
	_check_frame_codes()
	_check_inputs_codec()
	_check_states_codec()
	_check_welcome_codec()
	_check_sheet_codec()  # M13b
	_check_worn_codec()  # format-29
	_check_look_codec()  # 2-4a
	_check_refusal_codec()  # M13b
	_check_inventory_seen()  # M13b
	_check_garbage()
	_check_roster()
	_check_input_gate()
	_check_input_gate_hitch()
	_check_host_facing()
	_check_state_broadcast()
	_check_prediction_basics()
	_check_prediction_over_link()
	_check_interpolation()
	_check_snapshot()
	await _check_edit_log()
	await _check_snapshot_join()
	_check_bot()
	_check_cli()
	_check_rpc_table()
	_check_link_sim()
	await _check_transports()
	return failures


# --- wire format ---------------------------------------------------------------------------------

func _check_frame_codes() -> void:
	var seen: Dictionary[int, bool] = {}
	for flags: int in 4:
		for look: int in range(-1, 4):
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var dash: bool = flags & 1 != 0
					var held: bool = flags & 2 != 0
					var code: int = NetProtocol.frame_code(Vector2i(dx, dy), look, dash, held)
					seen[code] = true
					var f: NetProtocol.InputFrame = NetProtocol.frame_from_code(code, 7)
					check(f != null and f.dir == Vector2i(dx, dy) and f.look == look and f.seq == 7 and f.dash == dash
						and f.interact == held, "code %d round trip" % code)
	check_eq(seen.size(), NetProtocol.STROLL_CODE, "180 distinct codes (9 directions x (no look + 4 looks) x dash x F held)")
	for look: int in range(-1, 4):
		for way: Vector2i in Aim.SECTOR_OFFSETS as Array[Vector2i]:
			var code: int = NetProtocol.frame_code(way, look, false, false, true)
			check(not seen.has(code), "a walk's code %d is its own" % code)
			seen[code] = true
			var f: NetProtocol.InputFrame = NetProtocol.frame_from_code(code, 7)
			check(f != null and f.strolls and f.dir == way and f.look == look and f.seq == 7 and not f.dash and not f.interact, "a walk's code %d round trip" % code)
		check_eq(NetProtocol.frame_code(Vector2i.ZERO, look, false, false, true), NetProtocol.frame_code(Vector2i.ZERO, look), "who stands does not walk")
	check_eq(NetProtocol.frame_code(Vector2i.LEFT, 1, true, false, true), NetProtocol.frame_code(Vector2i.LEFT, 1, true), "nor does who dashes")
	check_eq(NetProtocol.frame_code(Vector2i.LEFT, 1, false, true, true), NetProtocol.frame_code(Vector2i.LEFT, 1, false, true), "nor who holds F: it has no code")
	check_eq(seen.size(), NetProtocol.CODE_COUNT, "and 40 that walk (8 directions x looks)")
	check_eq(NetProtocol.CODE_COUNT, 220, "a frame code is still one byte: direction + look (M2b) + dash + F held (M4b), or a walk")
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			check(NetProtocol.frame_code(Vector2i(dx, dy)) < 9, "without a look a frame is an M1 code (0..8)")
			check(NetProtocol.frame_code(Vector2i(dx, dy), RigData.Dir.NORTH) < 45, "without a dash or F an M2b code (0..44)")
	check(not ("facing" in NetProtocol.InputFrame.new()), "input frames carry no facing of their own (look = aim, or -1)")
	var accepted: int = 0
	for code: int in range(NetProtocol.CODE_COUNT, 256):
		if NetProtocol.frame_from_code(code, 1) != null:
			accepted += 1
	check_eq(accepted, 0, "codes 220..255 are not frames")
	check_eq(NetProtocol.frame_code(Vector2i(5, -9)), NetProtocol.frame_code(Vector2i(1, -1)),
		"a longer direction is clamped to -1..1")


func _check_inputs_codec() -> void:
	var frames: Array[NetProtocol.InputFrame] = []
	for i: int in 5:
		frames.append(NetProtocol.InputFrame.new(1000 + i, Vector2i(i % 3 - 1, 1 - i % 3)))
	var bytes: PackedByteArray = NetProtocol.encode_inputs(frames)
	check_eq(bytes.size(), NetProtocol.INPUT_HEADER + 5, "input packet = 5 B header + 1 B per frame")
	var p: NetProtocol.InputPacket = NetProtocol.decode_inputs(bytes)
	check(p.ok and p.frames.size() == 5 and p.bad_frames == 0, "input packet decodes")
	for i: int in mini(p.frames.size(), 5):
		check(p.frames[i].seq == 1000 + i and p.frames[i].dir == frames[i].dir, "input frame %d round trip" % i)
	var bad: PackedByteArray = bytes.duplicate()
	bad[NetProtocol.INPUT_HEADER + 2] = 240
	bad[NetProtocol.INPUT_HEADER + 3] = NetProtocol.CODE_COUNT
	p = NetProtocol.decode_inputs(bad)
	check(p.ok and p.frames.size() == 3 and p.bad_frames == 2 and p.frames[2].seq == 1004,
		"invalid codes drop those frames only (their seq stays used)")
	check(not NetProtocol.decode_inputs(bytes.slice(0, bytes.size() - 1)).ok, "short input packet")
	var zero: PackedByteArray = bytes.slice(0, NetProtocol.INPUT_HEADER)
	zero[4] = 0
	check(not NetProtocol.decode_inputs(zero).ok, "input packet with no frames")
	var big: PackedByteArray = PackedByteArray()
	big.resize(NetProtocol.INPUT_HEADER + Config.NET_MAX_FRAMES_PER_PACKET + 1)
	big[4] = Config.NET_MAX_FRAMES_PER_PACKET + 1
	check(not NetProtocol.decode_inputs(big).ok, "input packet over the frame limit")
	_check_request_codec()


## M2b: requests ride on frames (one per frame, after the codes), round trip exactly, and every
## malformed request section is refused as a whole.
func _check_request_codec() -> void:
	var frames: Array[NetProtocol.InputFrame] = []
	for i: int in 8:
		frames.append(NetProtocol.InputFrame.new(50 + i, Vector2i(i % 3 - 1, 0)))
	frames[1].look = RigData.Dir.WEST
	frames[1].dash = true
	frames[1].aim = 201
	frames[3].interact = true
	frames[1].op = NetProtocol.Op.USE
	frames[1].map = Config.MAP_DUNGEON  # M3b: tile requests name their map
	frames[1].slot = 3
	frames[1].cell = Vector2i(127, 95)
	frames[2].op = NetProtocol.Op.PICKUP
	frames[2].cell = Vector2i(-1, 6)  # a target tile off the map's west edge (feet in column 0): signed
	frames[4].op = NetProtocol.Op.SELECT
	frames[4].slot = 7
	frames[5].op = NetProtocol.Op.DROP
	frames[5].slot = 23
	frames[5].count = 0
	frames[5].cell = Vector2i(300, 2)
	frames[6].op = NetProtocol.Op.TRAVEL
	frames[6].map = Config.MAP_DUNGEON
	frames[6].cell = Vector2i(37, 14)
	frames[7].op = NetProtocol.Op.GIVE
	frames[7].item_index = WorldItems.GIVE_KIT
	frames[7].count = 9
	frames[7].grade = ItemDB.Grade.FINE
	var bytes: PackedByteArray = NetProtocol.encode_inputs(frames)
	var ops_bytes: int = 1 + (2 + 7) + (2 + 5) + (2 + 1) + (2 + 7) + (2 + 5) + (2 + 3)
	check_eq(bytes.size(), NetProtocol.INPUT_HEADER + 8 + ops_bytes,
		"8 frames + 6 requests = header + 8 B + %d B (M3b: + map; M4b: + a USE's aim)" % ops_bytes)
	var p: NetProtocol.InputPacket = NetProtocol.decode_inputs(bytes)
	var same: bool = p.ok and p.frames.size() == 8
	for i: int in mini(p.frames.size(), 8):
		same = same and p.frames[i].same_request(frames[i]) and p.frames[i].look == frames[i].look and p.frames[i].dir == frames[i].dir \
			and p.frames[i].dash == frames[i].dash and p.frames[i].interact == frames[i].interact
	check(same, "every request round trips with its frame (M4b: dash and F held too)")
	check(p.ok and p.frames[1].aim == 201 and p.frames[1].dash and p.frames[3].interact and not p.frames[2].dash,
		"M4b: a USE's aim, the dash and F held round trip")
	check(p.ok and p.frames[1].map == Config.MAP_DUNGEON and p.frames[6].map == Config.MAP_DUNGEON and p.frames[2].map == Config.MAP_SURFACE
		and p.frames[6].op == NetProtocol.Op.TRAVEL and p.frames[6].cell == Vector2i(37, 14), "M3b: maps and TRAVEL round trip")
	var plain: Array[NetProtocol.InputFrame] = [NetProtocol.InputFrame.new(1, Vector2i(1, 0))]
	check_eq(NetProtocol.encode_inputs(plain).size(), NetProtocol.INPUT_HEADER + 1, "no request: no request section (M1 size)")
	var leaving: Array[NetProtocol.InputFrame] = [NetProtocol.InputFrame.new(1, Vector2i.ZERO)]
	leaving[0].op = NetProtocol.Op.LEAVE
	var leave_bytes: PackedByteArray = NetProtocol.encode_inputs(leaving)
	var leave_back: NetProtocol.InputPacket = NetProtocol.decode_inputs(leave_bytes)
	check(leave_bytes.size() == NetProtocol.INPUT_HEADER + 1 + 1 + 2 and leave_back.ok and leave_back.frames.size() == 1
		and leave_back.frames[0].op == NetProtocol.Op.LEAVE and NetProtocol.OP_NAMES[NetProtocol.Op.LEAVE] == "leave"
		and not NetProtocol.op_has_map(NetProtocol.Op.LEAVE), "M13 review (v15): LEAVE, a request with no fields, round trips (%d B)" %
		leave_bytes.size())
	# Every truncation of the request section is refused.
	var short_ok: int = 0
	for n: int in range(NetProtocol.INPUT_HEADER + 9, bytes.size()):
		if NetProtocol.decode_inputs(bytes.slice(0, n)).ok:
			short_ok += 1
	check_eq(short_ok, 0, "every truncated request section is refused (%d lengths)" % (bytes.size() - NetProtocol.INPUT_HEADER - 9))
	var at: int = NetProtocol.INPUT_HEADER + 8
	var cases: Dictionary[String, PackedByteArray] = {}
	var b: PackedByteArray = bytes.duplicate()
	b[at] = 0
	cases["request count 0"] = b
	b = bytes.duplicate()
	b[at] = 9
	cases["more requests than frames"] = b
	b = bytes.duplicate()
	b[at + 1] = 8
	cases["request on frame 8 of 8"] = b
	b = bytes.duplicate()
	b[at + 1 + 2 + NetProtocol.OP_SIZES[NetProtocol.Op.USE]] = 1  # second request on frame 1 again (indices must rise)
	cases["two requests on one frame"] = b
	b = bytes.duplicate()
	b[at + 2] = NetProtocol.OP_SIZES.size()
	cases["unknown request kind"] = b
	b = bytes.duplicate()
	b[at + 4] = Config.INVENTORY_SLOTS  # use: a slot outside the bag (after its map byte; past the hotbar is the drink key's)
	cases["use slot outside the bag"] = b
	b = bytes.duplicate()
	b[at + 3] = Config.MAP_COUNT  # M3b: use aimed on a map that does not exist
	cases["use on an unknown map"] = b
	b = bytes.duplicate()
	b[bytes.size() - (2 + 3) - (2 + 5) + 2] = 200  # M3b: travel (the request before the give) from map 200
	cases["travel from an unknown map"] = b
	b = bytes.duplicate()
	b.remove_at(at + 1 + 2 + 6)  # M4b: a USE without its aim byte (the M3b size) is refused
	cases["a USE of the old size"] = b
	b = bytes.duplicate()
	b.append(0)
	cases["trailing byte"] = b
	var give_at: int = bytes.size() - 3
	b = bytes.duplicate()
	b[give_at] = ItemDB.count()
	cases["give: unknown item"] = b
	b = bytes.duplicate()
	b[give_at + 2] = ItemDB.GRADE_NAMES.size()
	cases["give: unknown grade"] = b
	for label: String in cases:
		check(not NetProtocol.decode_inputs(cases[label]).ok, "refused: %s" % label)
	# A bad frame code drops that frame and its request, the rest stays.
	var bad: PackedByteArray = bytes.duplicate()
	bad[NetProtocol.INPUT_HEADER + 2] = 240
	p = NetProtocol.decode_inputs(bad)
	check(p.ok and p.frames.size() == 7 and p.bad_frames == 1 and p.frames[1].op == NetProtocol.Op.USE
		and p.frames[2].op == NetProtocol.Op.NONE and p.frames[2].seq == 53, "a bad code drops its frame and request only")


func _check_states_codec() -> void:
	var states: Array[NetProtocol.PlayerState] = []
	for i: int in Config.MAX_PLAYERS:
		var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
		s.slot = i
		s.pos = Vector2(987.0 + i * 0.1, 804.000366 - i)  # not exactly representable in decimal
		s.facing = i % 4
		s.walking = i % 2 == 0
		s.ack = 4000000000 - i
		if i % 3 == 0:
			s.action = RigData.ACTION_ANIMS[i % RigData.ACTION_ANIMS.size()]
			s.action_tick = PlayerSim.action_ticks(s.action) - 1 - i
			s.turn = i / 3 - 1
		s.strolls = i == 2 or i == 4
		s.drinks = s.action == Config.DRINK_ANIM and i == 6
		s.held = ItemDB.id_at(i * 2) if i < 8 else &""
		s.map = i % Config.MAP_COUNT
		states.append(s)
	var bytes: PackedByteArray = NetProtocol.encode_states(123456, states)
	check_eq(bytes.size(), NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE * Config.MAX_PLAYERS,
		"9-player batch = 5 + 9 x 17 B (M2b: + action frames, held item; M3b: + map; M4b: no vitals block at rest)")
	check_eq(NetProtocol.STATE_SIZE, 17, "a state is 17 B (M3b)")
	var b: NetProtocol.StateBatch = NetProtocol.decode_states(bytes)
	check(b.ok and b.tick == 123456 and b.states.size() == Config.MAX_PLAYERS, "state batch decodes")
	var exact: bool = true
	for i: int in mini(b.states.size(), states.size()):
		exact = exact and b.states[i].same_as(states[i])
	check(exact, "every state round trips exactly (float32 positions bit for bit)")
	var bad_slot: PackedByteArray = bytes.duplicate()
	bad_slot[NetProtocol.STATE_HEADER] = Config.MAX_PLAYERS
	check(not NetProtocol.decode_states(bad_slot).ok, "slot >= 9 is rejected")
	var bad_flags: PackedByteArray = bytes.duplicate()
	bad_flags[NetProtocol.STATE_HEADER + 9] = 0x80
	check(not NetProtocol.decode_states(bad_flags).ok, "unknown flag bits are rejected")
	var nan: PackedByteArray = bytes.duplicate()
	nan.encode_float(NetProtocol.STATE_HEADER + 1, NAN)
	check(not NetProtocol.decode_states(nan).ok, "a NaN position is rejected")
	var walk_action: PackedByteArray = bytes.duplicate()
	walk_action[NetProtocol.STATE_HEADER + 9] = RigData.Anim.IDLE << 3
	check(not NetProtocol.decode_states(walk_action).ok, "an action value that is no body action (idle) is rejected")
	var long_action: PackedByteArray = bytes.duplicate()
	long_action[NetProtocol.STATE_HEADER + 14] = PlayerSim.action_ticks(states[0].action)
	check(not NetProtocol.decode_states(long_action).ok, "action frames past the action's end are rejected")
	var idle_tick: PackedByteArray = bytes.duplicate()
	idle_tick[NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE + 14] = 3
	check(not NetProtocol.decode_states(idle_tick).ok, "action frames without an action are rejected")
	idle_tick[NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE + 14] = 1 << NetProtocol.STATE_TURN_AT
	check(not NetProtocol.decode_states(idle_tick).ok, "nor a blow's way without a blow")
	idle_tick[NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE + 14] = NetProtocol.STATE_STROLLS
	check(not NetProtocol.decode_states(idle_tick).ok, "nor a walk of one who stands")
	var no_way: PackedByteArray = bytes.duplicate()
	no_way[NetProtocol.STATE_HEADER + 14] |= 3 << NetProtocol.STATE_TURN_AT
	check(not NetProtocol.decode_states(no_way).ok, "nor one that is no side of the facing")
	check(range(RigData.FRAME_COUNTS.size()).all(func(a: int) -> bool: return PlayerSim.action_ticks(a) <= NetProtocol.STATE_TICK_MASK + 1), "every action's frames fit under it")
	var bad_held: PackedByteArray = bytes.duplicate()
	bad_held[NetProtocol.STATE_HEADER + 15] = ItemDB.count() + 1
	check(not NetProtocol.decode_states(bad_held).ok, "an unknown held item is rejected")
	# v29: the held-item byte is the item's index + 1 and nothing else; 255 is never an item, whatever the table holds.
	check_eq(bytes[NetProtocol.STATE_HEADER + 15], 1, "v29: slot 0 holds item 0: its held-item byte is 1")
	check_eq(bytes[NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE * 7 + 15], 15, "v29: slot 7 holds item 14: 15")
	check(NetProtocol.ITEMS_MAX == 254 and NetProtocol.HELD_NEVER == 255 and ItemDB.count() <= NetProtocol.ITEMS_MAX,
		"v29: at most 254 items (%d now), 255 is none" % ItemDB.count())
	bad_held[NetProtocol.STATE_HEADER + 15] = NetProtocol.HELD_NEVER
	check(not NetProtocol.decode_states(bad_held).ok, "v29: a held-item byte of 255 is rejected")
	var bad_map: PackedByteArray = bytes.duplicate()
	bad_map[NetProtocol.STATE_HEADER + 16] = Config.MAP_COUNT
	check(not NetProtocol.decode_states(bad_map).ok, "M3b: a map id that does not exist is rejected")
	# v29: the map byte: bits 0-3 the map, bits 4-6 spare (set: refused), bit 7 the altar carrier's flag.
	var map_at: int = NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE + 16  # slot 1, on the dungeon
	check(Config.MAP_COUNT <= NetProtocol.STATE_MAP_MASK + 1 and NetProtocol.STATE_MAP_MASK == 0x0F and NetProtocol.STATE_MAP_SPARE == 0x70
		and NetProtocol.CARRYING_FLAG == 0x80, "v29: the maps fit the map byte's four bits beside the spare bits and the carrier's")
	check_eq(bytes[map_at], Config.MAP_DUNGEON, "v29: nobody carries the altar: the map byte is the map")
	for bit: int in [4, 5, 6]:
		var spare: PackedByteArray = bytes.duplicate()
		spare[map_at] |= 1 << bit
		check(not NetProtocol.decode_states(spare).ok, "v29: bit %d of the map byte is spare: a state with it set is rejected" % bit)
	var lifted: PackedByteArray = bytes.duplicate()
	lifted[map_at] |= NetProtocol.CARRYING_FLAG
	var lb: NetProtocol.StateBatch = NetProtocol.decode_states(lifted)
	check(lb.ok and lb.states[1].carrying and lb.states[1].map == Config.MAP_DUNGEON and lb.states[1].held == states[1].held
		and not lb.states[0].carrying, "v29: bit 7 of the map byte says who carries the altar, the map and the held item as they were")
	lifted[map_at] = NetProtocol.CARRYING_FLAG | Config.MAP_COUNT
	check(not NetProtocol.decode_states(lifted).ok, "v29: a carrier on a map that does not exist is rejected")
	states[1].carrying = true
	check_eq(NetProtocol.encode_states(123456, states)[map_at], NetProtocol.CARRYING_FLAG | Config.MAP_DUNGEON, "v29: a carrier's map byte as written")
	states[1].carrying = false
	check(b.ok and b.states[1].map == Config.MAP_DUNGEON and b.states[2].map == Config.MAP_DUNGEON2 and b.states[3].map == Config.MAP_DUNGEON3,
		"M3b: the map round trips (2-4b: the second dungeon too)")
	check(NetProtocol.decode_states(NetProtocol.encode_states(9, [] as Array[NetProtocol.PlayerState])).ok,
		"an empty batch is valid")
	_check_vitals_codec(states)
	var info: NetProtocol.PlayerInfo = NetProtocol.PlayerInfo.new()
	info.class_index = 4
	info.state = states[3]
	var ib: PackedByteArray = NetProtocol.encode_info(info)
	var back: NetProtocol.PlayerInfo = NetProtocol.decode_info(ib)
	check(ib.size() == NetProtocol.INFO_SIZE and back != null and back.class_index == 4 and back.state.same_as(states[3]),
		"player info round trip")
	info.look = NetProtocol.look_code(3, 5)  # 2-4a
	var dressed: PackedByteArray = NetProtocol.encode_info(info)
	var dback: NetProtocol.PlayerInfo = NetProtocol.decode_info(dressed)
	check(dressed.size() == ib.size() and dback != null and dback.look == info.look and dback.state.same_as(states[3]), "2-4a: an info's look round trips")
	for bad: int in [BodyColors.HAIR_PRESETS.size(), BodyColors.OUTFIT_PRESETS.size() << 4]:
		dressed[1] = bad
		check(NetProtocol.decode_info(dressed) == null, "2-4a: a look of a preset there is not (%d) is rejected" % bad)
	ib[0] = Config.CLASSES.size()
	check(NetProtocol.decode_info(ib) == null, "unknown class index is rejected")
	var h: NetProtocol.Hello = NetProtocol.decode_hello(NetProtocol.encode_hello(2))
	check(h.ok and h.version == NetProtocol.VERSION and h.class_index == 2, "hello round trip")
	check(not NetProtocol.decode_hello(PackedByteArray([1, 0])).ok, "short hello")
	for r: int in NetProtocol.REFUSAL_NAMES.size():
		check_eq(NetProtocol.decode_refusal(NetProtocol.encode_refusal(r as NetProtocol.Refusal)),
			NetProtocol.REFUSAL_NAMES[r], "refusal %d" % r)
	check_eq(NetProtocol.decode_refusal(PackedByteArray([99])), "bad_refusal", "unknown refusal")


## M13b: a rich character (worn gear with durability in the hotbar and the bag, graded herbs, money, armour, what it has seen, its name).
static func rich_sheet(class_id: String = "archer") -> CharacterSave.Sheet:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "bob-2"
	c.class_id = class_id
	c.selected = 3
	c.stacks[0] = ItemStack.new(&"bow_t1", 1, ItemDB.Grade.NONE, 17)
	c.stacks[0].rune = 6  # format-29 (review): a marked piece goes through every join that brings this character
	c.stacks[0].tempered = 4
	c.stacks[1] = ItemStack.new(&"money", 250, ItemDB.Grade.NONE)
	c.stacks[3] = ItemStack.new(&"wild_healing", 7, ItemDB.Grade.FINE)
	c.stacks[23] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 0)
	c.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 33)
	c.seen = [&"armor_t1", &"bow_t1", &"money", &"sword_t1", &"wild_healing", &"stone_a"]
	c.talents.felled = {Talents.KINDS[0]: 2, Talents.KINDS[2]: 300, &"later": 5}
	return c


## M13b: the sheet (a joiner's character before its hello): a round trip of every class, the largest one fits, and every hostile or broken
## payload refused with a reason: oversize, every truncation, a byte more, another version, a class index past the classes, a selected slot
## past the hotbar, another slot count, an unknown item, a count of 0 or past the stack (255: a negative count written as a byte), a grade
## the item cannot have, durability past full, an empty slot with a count, a non-armour in the armour slot, malformed seen bits, a bad
## name, and 2,000 random payloads (no engine error, none read unless it is a well-formed sheet).
func _check_sheet_codec() -> void:
	for class_id: String in Config.CLASSES:
		var c: CharacterSave.Sheet = rich_sheet(class_id)
		var m: NetProtocol.SheetMsg = NetProtocol.decode_sheet(NetProtocol.encode_sheet(c))
		var back: CharacterSave.Sheet = m.to_sheet() if m.ok else null
		var same: bool = back != null and back.class_id == class_id and back.name == "bob-2" and back.selected == 3
		if back != null:
			for i: int in Config.INVENTORY_SLOTS:
				same = same and Storage.same_stack(c.stacks[i], back.stacks[i])  # format-29 (review): the bow's rune and tempered uses too
			same = same and back.stacks[0] != null and back.stacks[0].rune == 6 and back.stacks[0].tempered == 4
			same = same and back.armor != null and back.armor.id == &"armor_t1" and back.armor.durability == 33 and Storage.same_stack(back.armor, c.armor)
			same = same and back.talents.felled == ({Talents.KINDS[0]: 2, Talents.KINDS[2]: 255} as Dictionary[StringName, int])  # what the host needs of it
			same = same and back.seen.size() == c.seen.size()
			for id: StringName in c.seen:
				same = same and back.seen.has(id)
		check(same, "sheet round trip: a %s (%s)" % [class_id, m.why])
	var good: PackedByteArray = NetProtocol.encode_sheet(rich_sheet())
	note("a rich character on the wire: %d B (at most %d)" % [good.size(), Config.NET_SHEET_MAX_BYTES])
	var biggest: CharacterSave.Sheet = rich_sheet()
	biggest.name = "a".repeat(Config.SAVE_NAME_MAX)
	for i: int in Config.INVENTORY_SLOTS:
		biggest.stacks[i] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 5)
	biggest.seen = ItemDB.ids()
	var big: PackedByteArray = NetProtocol.encode_sheet(biggest)
	check(big.size() <= Config.NET_SHEET_MAX_BYTES and NetProtocol.decode_sheet(big).ok,
		"the largest character (24 worn items, armour, every item seen, a 32-letter name) fits: %d B (format-29: five empty parts and the flags, 16 B more)" % big.size())
	biggest.name = "가".repeat(Config.SAVE_NAME_MAX)  # R83: three bytes a syllable
	var big_ko: PackedByteArray = NetProtocol.encode_sheet(biggest)
	check(big_ko.size() <= Config.NET_SHEET_MAX_BYTES and NetProtocol.decode_sheet(big_ko).ok and big_ko.size() == big.size() + 2 * Config.SAVE_NAME_MAX,
		"the same with a Hangul name of %d syllables fits too: %d B" % [Config.SAVE_NAME_MAX, big_ko.size()])
	note("the largest character on the wire: %d B with a %d-letter name, %d B with a Hangul one (at most %d)" % [big.size(), Config.SAVE_NAME_MAX,
		big_ko.size(), Config.NET_SHEET_MAX_BYTES])
	var cut_ok: bool = true
	for n: int in good.size():
		var m2: NetProtocol.SheetMsg = NetProtocol.decode_sheet(good.slice(0, n))
		cut_ok = cut_ok and not m2.ok and not m2.why.is_empty()
	check(cut_ok, "every truncation of a sheet is refused with a reason")
	var more: PackedByteArray = good.duplicate()
	more.append(0)
	_check_sheet_refused(more, "left over", "a byte more")
	var huge: PackedByteArray = PackedByteArray()
	huge.resize(Config.NET_SHEET_MAX_BYTES + 1)
	_check_sheet_refused(huge, "at most %d" % Config.NET_SHEET_MAX_BYTES, "oversize")
	_check_sheet_refused(NetProtocol.encode_sheet(rich_sheet(), NetProtocol.VERSION - 1), "version %d" % (NetProtocol.VERSION - 1),
		"an older version")
	_check_sheet_refused(NetProtocol.encode_sheet(rich_sheet(), NetProtocol.VERSION + 1), "version", "a newer version")
	_check_sheet_refused(_patched(good, 2, Config.CLASSES.size()), "class index", "a class index past the classes")
	_check_sheet_refused(_patched(good, 2, 255), "class index", "class index 255")
	_check_sheet_refused(_patched(good, 3, Config.HOTBAR_SLOTS), "selected slot", "a selected slot past the hotbar")
	_check_sheet_refused(_patched(good, 4, Config.INVENTORY_SLOTS - 1), "slots", "23 slots")
	_check_sheet_refused(_patched(good, 4, Config.INVENTORY_SLOTS + 1), "slots", "25 slots")
	# The first slot (offset 5): the bow, durability 17 (u16 at 8).
	_check_sheet_refused(_patched(good, 5, ItemDB.count() + 1), "unknown item", "an unknown item")
	_check_sheet_refused(_patched(good, 5, 255), "unknown item", "item byte 255")
	_check_sheet_refused(_patched(good, 6, 0), "count 0", "a count of 0")
	var money_at: int = 5 + NetProtocol.GEAR_SLOT_BYTES  # the bow's 7 bytes (format-29: its inscription and tempered uses after the durability), then the money's 3
	_check_sheet_refused(_patched(good, money_at + 1, 251), "count 251", "money 251 (past the stack)")
	_check_sheet_refused(_patched(good, money_at + 1, 255), "count 255", "a negative count written as a byte (255)")
	_check_sheet_refused(_patched(good, 7, ItemDB.Grade.FINE), "grade", "a grade the bow cannot have")
	var dur: PackedByteArray = good.duplicate()
	dur.encode_u16(8, ItemDB.get_def(&"bow_t1").durability + 1)
	_check_sheet_refused(dur, "durability", "durability past full")
	# format-29: the bow's inscription (offset 10) and tempered uses (11): a round trip, and what no piece can have.
	var cells: CharacterSave.Sheet = rich_sheet()
	cells.stacks[0].rune = ItemStack.RUNE_MAX
	cells.stacks[0].element2 = ItemStack.ELEMENT2_MAX
	cells.stacks[0].stone = ItemStack.STONE_MAX
	cells.stacks[0].tempered = Config.HAMMER_KEEPS
	cells.stacks[23].tempered = 2
	cells.armor.rune = 4
	cells.armor.tempered = 1
	var cells_bytes: PackedByteArray = NetProtocol.encode_sheet(cells)
	var cells_msg: NetProtocol.SheetMsg = NetProtocol.decode_sheet(cells_bytes)
	var cells_back: CharacterSave.Sheet = cells_msg.to_sheet() if cells_msg.ok else null
	var bare: CharacterSave.Sheet = rich_sheet()
	bare.stacks[0].rune = 0
	bare.stacks[0].stone = 0
	bare.stacks[0].tempered = 0
	var bare_bytes: PackedByteArray = NetProtocol.encode_sheet(bare)
	check(cells_bytes.size() == good.size() and cells_bytes[10] == 255 and cells_bytes[11] == Config.HAMMER_KEEPS
		and good[10] == 6 and good[11] == 4 and bare_bytes.size() == good.size() and bare_bytes[10] == 0 and bare_bytes[11] == 0,
		"a piece's cells are two bytes after its durability (the rich character's bow: rune 6, 4 uses), 0 when it has none")
	check(cells_back != null and Storage.same_stack(cells_back.stacks[0], cells.stacks[0]) and Storage.same_stack(cells_back.stacks[23], cells.stacks[23])
		and Storage.same_stack(cells_back.armor, cells.armor) and cells_back.stacks[0].rune == ItemStack.RUNE_MAX and cells_back.stacks[0].element2 == ItemStack.ELEMENT2_MAX
		and cells_back.stacks[0].tempered == Config.HAMMER_KEEPS and cells_back.armor.rune == 4 and not cells_back.stacks[1].marked(),
		"a sheet carries rune 15, second element 3, rune stone 3 and tempered uses, in the bag and on the worn piece (%s)" % cells_msg.why)
	_check_sheet_refused(_patched(good, 11, Config.HAMMER_KEEPS + 1), "tempered", "more tempered uses than the most")
	_check_sheet_refused(_patched(good, money_at + 3 + 1, 5), "empty slot", "an empty slot with a count")
	var sword_in_armour: CharacterSave.Sheet = rich_sheet()
	sword_in_armour.armor = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 9)
	_check_sheet_refused(NetProtocol.encode_sheet(sword_in_armour), "no armour", "a sword in the armour slot")
	var seen_at: int = good.size() - 1 - 1 - rich_sheet().name.length() - 1 - NetProtocol.seen_bytes()  # R82: the HP byte last
	check_eq(good[seen_at], NetProtocol.seen_bytes(), "the seen bits' byte count is where the test expects it")
	_check_sheet_refused(_patched(good, seen_at, NetProtocol.seen_bytes() + 1), "seen", "another seen byte count")
	var past: int = ItemDB.count()
	if past < NetProtocol.seen_bytes() * 8:
		_check_sheet_refused(_patched(good, seen_at + 1 + (past >> 3), good[seen_at + 1 + (past >> 3)] | (1 << (past & 7))), "seen",
			"a seen bit past the items")
	var name_at: int = good.size() - 1 - rich_sheet().name.length()  # the name's first byte (R82: the HP byte last)
	_check_sheet_refused(_patched(good, name_at, 0x21), "name", "a name that is no save name ('!')")
	_check_sheet_refused(_patched(good, name_at, 0xE0), "name", "a broken UTF-8 sequence")
	var ko: CharacterSave.Sheet = rich_sheet()
	ko.name = "안나"  # R83 (v24): a Hangul name, three bytes a syllable
	var ko_back: NetProtocol.SheetMsg = NetProtocol.decode_sheet(NetProtocol.encode_sheet(ko))
	check(ko_back.why.is_empty() and ko_back.name == "안나", "a Hangul name on the wire: %s %s" % [ko_back.name, ko_back.why])
	var name_len_at: int = seen_at + 1 + NetProtocol.seen_bytes()
	_check_sheet_refused(_patched(good, name_len_at, 200), "name is cut short", "a name longer than what came")
	# R82 (p2-base-q2, v23): the saved HP, the last byte: 1..max, and it must be there.
	check_eq(NetProtocol.decode_sheet(good).hp, good[good.size() - 1], "the HP comes last")
	_check_sheet_refused(_patched(good, good.size() - 1, 0), "HP", "HP 0")
	_check_sheet_refused(_patched(good, good.size() - 1, Config.PLAYER_HP_MAX + 1), "HP", "HP past the maximum")
	_check_sheet_refused(good.slice(0, good.size() - 1), "HP is cut short", "no HP byte")
	var hurt: CharacterSave.Sheet = rich_sheet()
	hurt.hp = 37
	check_eq(NetProtocol.decode_sheet(NetProtocol.encode_sheet(hurt)).to_sheet().hp, 37, "a hurt character's HP goes across")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1513
	var read: int = 0
	for i: int in 2000:
		var junk: PackedByteArray = PackedByteArray()
		junk.resize(rng.randi_range(0, 300))
		for j: int in junk.size():
			junk[j] = rng.randi_range(0, 255)
		if i % 2 == 0 and junk.size() >= 2:
			junk.encode_u16(0, NetProtocol.VERSION)  # past the version check: the deeper checks see them
		var m3: NetProtocol.SheetMsg = NetProtocol.decode_sheet(junk)
		if m3.ok:
			read += 1
		elif m3.why.is_empty():
			fail("random sheet %d refused without a reason" % i)
	check_eq(read, 0, "2,000 random payloads: none reads as a character")


func _check_sheet_refused(bytes: PackedByteArray, want: String, what: String) -> void:
	var m: NetProtocol.SheetMsg = NetProtocol.decode_sheet(bytes)
	check(not m.ok and m.why.contains(want), "sheet refused: %s (%s)" % [what, m.why])


static func _patched(bytes: PackedByteArray, at: int, value: int) -> PackedByteArray:
	var out: PackedByteArray = bytes.duplicate()
	out[at] = value
	return out


## format-29 (docs/design/format.md, the row of commit 3): what is worn on the wire. Six slots and a byte of flags where the one armour slot
## was (a joiner's sheet, the inventory message), a u16 worn look in a player info, the worn message, the ARMOR request's two bytes. No item
## of this build is of a part other than the top, so five armours are called a hat, gloves, a bottom, shoes and a cloak for the length of
## the test (ItemDB's defs, put back at the end): on a real wire the five slots are empty and the worn look 0.
const PART_PIECES: Array[StringName] = [&"armor_t2", &"armor_rare", &"armor_t1_fire", &"armor_t1_ice", &"armor_t1_earth"]


static func as_parts(on: bool) -> void:
	for i: int in PART_PIECES.size():
		ItemDB.get_def(PART_PIECES[i]).part = i + 1 if on else Gear.PART_TOP


func _check_worn_codec() -> void:
	var none: Array[ItemStack] = [null, null, null, null, null]
	var plain: PackedByteArray = NetProtocol.encode_sheet(rich_sheet())
	var seen_at: int = plain.size() - 1 - 1 - rich_sheet().name.length() - 1 - NetProtocol.seen_bytes()
	var felled_at: int = seen_at - Talents.KINDS.size()
	check_eq(plain.slice(felled_at, seen_at), PackedByteArray([2, 0, 255]), "a sheet: how many elites of each of the talents' kinds, 255 at most")
	var worn_at: int = felled_at - 1 - 5 * NetProtocol.INVENTORY_SLOT_BYTES - NetProtocol.GEAR_SLOT_BYTES
	check_eq([plain[worn_at], plain.slice(worn_at + NetProtocol.GEAR_SLOT_BYTES, felled_at)],
		[ItemDB.index_of(&"armor_t1") + 1, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])],
		"a sheet: the top where the armour slot was, then five empty slots (3 B each) and the flags, 0")
	as_parts(true)
	for id: StringName in PART_PIECES:
		check(Gear.max_durability(id) > 0, "setup: %s wears (a slot of %d B)" % [id, NetProtocol.GEAR_SLOT_BYTES])
	var c: CharacterSave.Sheet = rich_sheet()
	for i: int in PART_PIECES.size():
		c.worn[i] = ItemStack.new(PART_PIECES[i], 1, ItemDB.Grade.NONE, 10 + i)
	c.worn[0].rune = 5
	c.worn[4].tempered = 2
	c.hide_hat = true
	var bytes: PackedByteArray = NetProtocol.encode_sheet(c)
	check_eq(bytes.size(), plain.size() + 5 * (NetProtocol.GEAR_SLOT_BYTES - NetProtocol.INVENTORY_SLOT_BYTES), "five pieces that wear: 4 B more each")
	var flags_at: int = worn_at + 6 * NetProtocol.GEAR_SLOT_BYTES
	check_eq([bytes[flags_at], NetProtocol.WORN_HIDE_HAT], [1, 1], "the flags after the six slots: bit 0, the hat is not shown")
	var m: NetProtocol.SheetMsg = NetProtocol.decode_sheet(bytes)
	var back: CharacterSave.Sheet = m.to_sheet() if m.ok else CharacterSave.Sheet.new()
	var same: bool = m.ok and Storage.same_stack(back.armor, c.armor) and back.hide_hat
	for i: int in PART_PIECES.size():
		same = same and Storage.same_stack(back.worn[i], c.worn[i]) and back.worn[i] != c.worn[i]
	check(same and back.worn[0].rune == 5 and back.worn[4].tempered == 2, "a sheet carries all six parts, each piece's cells, and the hidden hat (%s)" % m.why)
	c.hide_hat = false
	var shown: NetProtocol.SheetMsg = NetProtocol.decode_sheet(NetProtocol.encode_sheet(c))
	check(shown.ok and not shown.hide_hat and not shown.to_sheet().hide_hat, "and a hat that is shown")
	c.hide_hat = true
	# The largest sheet: every slot and every part a piece that wears, every item seen, the longest name.
	var biggest: CharacterSave.Sheet = rich_sheet()
	biggest.name = "가".repeat(Config.SAVE_NAME_MAX)
	for i: int in Config.INVENTORY_SLOTS:
		biggest.stacks[i] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 5)
	for i: int in PART_PIECES.size():
		biggest.worn[i] = ItemStack.new(PART_PIECES[i], 1, ItemDB.Grade.NONE, 5)
	biggest.seen = ItemDB.ids()
	var big: PackedByteArray = NetProtocol.encode_sheet(biggest)
	check(big.size() <= Config.NET_SHEET_MAX_BYTES and NetProtocol.decode_sheet(big).ok and big.size() > 320,
		"the largest character with six worn pieces fits the new limit and is past the old 320: %d B of %d" % [big.size(), Config.NET_SHEET_MAX_BYTES])
	check_eq(Config.NET_SHEET_MAX_BYTES, 512, "the limit")
	note("format-29: the largest character on the wire, six worn pieces: %d B (at most %d); with %d items it would be %d B" % [big.size(),
		Config.NET_SHEET_MAX_BYTES, NetProtocol.ITEMS_MAX, big.size() - NetProtocol.seen_bytes() + ceili(NetProtocol.ITEMS_MAX / 8.0)])
	# What no sheet may say.
	var cut_ok: bool = true
	for n: int in bytes.size():
		var cut: NetProtocol.SheetMsg = NetProtocol.decode_sheet(bytes.slice(0, n))
		cut_ok = cut_ok and not cut.ok and not cut.why.is_empty()
	check(cut_ok, "every truncation of it is refused with a reason")
	for flags: int in [2, 3, 0x80, 0xff]:
		_check_sheet_refused(_patched(bytes, flags_at, flags), "worn flags %d" % flags, "flags %d (only bit 0 is this game's)" % flags)
	var swapped: CharacterSave.Sheet = rich_sheet()
	swapped.worn[0] = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 9)
	_check_sheet_refused(NetProtocol.encode_sheet(swapped), "hat holds armor_t1, which is worn as armor", "a top where the hat goes")
	swapped.worn[0] = null
	swapped.worn[3] = ItemStack.new(PART_PIECES[0], 1, ItemDB.Grade.NONE, 9)
	_check_sheet_refused(NetProtocol.encode_sheet(swapped), "shoes holds armor_t2, which is worn as hat", "a hat where the shoes go")
	swapped.worn[3] = null
	swapped.armor = ItemStack.new(PART_PIECES[4], 1, ItemDB.Grade.NONE, 9)
	_check_sheet_refused(NetProtocol.encode_sheet(swapped), "armor holds armor_t1_earth, which is worn as cloak", "a cloak where the top goes")
	swapped.armor = null
	swapped.worn[2] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 9)
	_check_sheet_refused(NetProtocol.encode_sheet(swapped), "bottom holds sword_t1, which is no armour", "a sword as a bottom")
	swapped.worn[2] = ItemStack.new(&"stone_a", 3, ItemDB.Grade.NONE)
	_check_sheet_refused(NetProtocol.encode_sheet(swapped), "bottom holds stone_a, which is no armour", "three stones as a bottom")
	_check_sheet_refused(_patched(bytes, worn_at + NetProtocol.GEAR_SLOT_BYTES + 6, Config.HAMMER_KEEPS + 1), "hat: ", "a hat tempered too often: the slot's own refusal, named by its part")
	# The inventory message: the same six slots and flags after the bag's.
	var inv: Inventory = Inventory.new()
	c.to_inventory(inv)
	var told: PackedByteArray = NetProtocol.encode_inventory(inv, 77)
	var state: NetProtocol.InventoryState = NetProtocol.decode_inventory(told)
	var took: bool = state.ok and Storage.same_stack(state.armor, c.armor) and state.hide_hat
	var mine: Inventory = Inventory.new()
	mine.worn[1] = ItemStack.new(&"armor_t1", 1, 0)
	if state.ok:
		SessionClient.take_inventory(mine, state, state.selected)
	for i: int in PART_PIECES.size():
		took = took and Storage.same_stack(state.worn[i], c.worn[i]) and Storage.same_stack(mine.worn[i], c.worn[i]) and mine.worn[i] != state.worn[i] \
			and mine.has_seen(PART_PIECES[i])
	check(took and mine.hide_hat and Storage.same_stack(mine.armor, c.armor), "the inventory message carries them and a client takes them: every part, the hidden hat, each had")
	var bare: Inventory = Inventory.new()
	var bare_bytes: PackedByteArray = NetProtocol.encode_inventory(bare, 0)
	check_eq(bare_bytes.size(), NetProtocol.INVENTORY_HEADER + NetProtocol.INVENTORY_SLOT_BYTES * (Config.INVENTORY_SLOTS + Gear.PARTS.size()) + 1 + 1 + NetProtocol.seen_bytes(),
		"an empty inventory: 6 B + 3 B x (24 slots + 6 parts) + the flags + the seen bits")
	var bare_state: NetProtocol.InventoryState = NetProtocol.decode_inventory(bare_bytes)
	check(bare_state.ok and bare_state.armor == null and bare_state.worn == none and not bare_state.hide_hat, "it reads: nothing worn, the hat shown")
	var inv_flags_at: int = bare_bytes.size() - 1 - NetProtocol.seen_bytes() - 1
	for flags: int in [2, 0x80]:
		check(not NetProtocol.decode_inventory(_patched(bare_bytes, inv_flags_at, flags)).ok, "inventory refused: worn flags %d" % flags)
	check(NetProtocol.decode_inventory(_patched(bare_bytes, inv_flags_at, 1)).hide_hat, "(flags 1 there is the hidden hat)")
	var wrong: Inventory = Inventory.new()
	wrong.worn[0] = ItemStack.new(&"armor_t1", 1, 0)
	check(not NetProtocol.decode_inventory(NetProtocol.encode_inventory(wrong, 0)).ok, "inventory refused: a top where the hat goes")
	wrong.worn[0] = null
	wrong.armor = ItemStack.new(PART_PIECES[0], 1, 0)
	check(not NetProtocol.decode_inventory(NetProtocol.encode_inventory(wrong, 0)).ok, "inventory refused: a hat where the top goes")
	wrong.armor = ItemStack.new(&"armor_t1", 2, 0)
	check(not NetProtocol.decode_inventory(NetProtocol.encode_inventory(wrong, 0)).ok, "inventory refused: two tops in the one place")
	var short_ok: int = 0
	for n: int in told.size():
		short_ok += int(NetProtocol.decode_inventory(told.slice(0, n)).ok)
	check_eq(short_ok, 0, "every truncated inventory with six worn pieces is refused")
	as_parts(false)
	check(not NetProtocol.decode_sheet(bytes).ok and NetProtocol.decode_sheet(bytes).why == "hat holds armor_t2, which is worn as armor"
		and not NetProtocol.decode_inventory(told).ok, "with the items as they are no sheet and no inventory message can hold a hat: every armour is a top")
	# A player info: a u16 worn look after the look; any value is taken (its bits are gear's to name).
	var info: NetProtocol.PlayerInfo = NetProtocol.PlayerInfo.new()
	info.class_index = 2
	info.look = NetProtocol.look_code(1, 2)
	info.state.slot = 3
	var zero: PackedByteArray = NetProtocol.encode_info(info)
	check_eq([NetProtocol.INFO_SIZE, NetProtocol.INFO_WORN_AT, NetProtocol.INFO_STATE_AT, zero.size(), zero.decode_u16(NetProtocol.INFO_WORN_AT)], [21, 2, 4, 21, 0],
		"a player info is 21 B: class, look, u16 worn look, state; nothing worn to show is 0")
	for look: int in [1, 0xBEEF, 0xFFFF]:
		info.worn = look
		var ib: PackedByteArray = NetProtocol.encode_info(info)
		var got: NetProtocol.PlayerInfo = NetProtocol.decode_info(ib)
		check(ib.size() == zero.size() and ib.decode_u16(NetProtocol.INFO_WORN_AT) == look and ib.slice(NetProtocol.INFO_STATE_AT) == zero.slice(NetProtocol.INFO_STATE_AT)
			and ib.slice(0, 2) == zero.slice(0, 2) and got != null and got.worn == look and got.look == info.look and got.class_index == 2 and got.state.slot == 3,
			"worn look 0x%04x round trips, nothing else moved" % look)
	var w: NetProtocol.Welcome = _welcome_sample()
	w.players[1].worn = 0x1234
	var wb: NetProtocol.Welcome = NetProtocol.decode_welcome(NetProtocol.encode_welcome(w))
	check(wb.ok and wb.players.size() == 2 and wb.players[0].worn == 0 and wb.players[1].worn == 0x1234, "a welcome's player infos carry it")
	# The worn message.
	check_eq(NetProtocol.WORN_SIZE, 3, "the worn message: u8 slot, u16 worn look")
	for row: Vector2i in [Vector2i(0, 0), Vector2i(Config.MAX_PLAYERS - 1, 0xFFFF), Vector2i(4, 0x0102)]:
		var wm: PackedByteArray = NetProtocol.encode_worn(row.x, row.y)
		check_eq([wm.size(), NetProtocol.decode_worn(wm)], [3, row], "worn %s round trips" % row)
	check_eq(NetProtocol.encode_worn(4, 0x0102), PackedByteArray([4, 2, 1]), "as written: the slot, the look's low byte first")
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 2]), PackedByteArray([1, 2, 3, 4]), NetProtocol.encode_worn(Config.MAX_PLAYERS, 1),
			NetProtocol.encode_worn(255, 1)]:
		check_eq(NetProtocol.decode_worn(bad), Vector2i(-1, 0), "a worn message of %d B / slot %s is none" % [bad.size(), bad[0] if not bad.is_empty() else -1])
	# The ARMOR request: two bytes, what and its value.
	check_eq([NetProtocol.OP_SIZES[NetProtocol.Op.ARMOR], NetProtocol.ARMOR_OFF, NetProtocol.ARMOR_HAT], [2, 255, 254], "ARMOR: 2 B; 255 takes off, 254 is the hat")
	var good: Array[Vector2i] = [Vector2i(0, 0), Vector2i(Config.HOTBAR_SLOTS, 0), Vector2i(Config.INVENTORY_SLOTS - 1, 0)]
	for part: int in Gear.PARTS.size():
		good.append(Vector2i(NetProtocol.ARMOR_OFF, part))
	good.append_array([Vector2i(NetProtocol.ARMOR_HAT, 0), Vector2i(NetProtocol.ARMOR_HAT, 1)])
	for row: Vector2i in good:
		var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.ARMOR, row.x, row.y)
		f.seq = 10
		var fb: PackedByteArray = NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame])
		var p: NetProtocol.InputPacket = NetProtocol.decode_inputs(fb)
		check(fb.size() == NetProtocol.INPUT_HEADER + 1 + 1 + 2 + 2 and fb[fb.size() - 2] == row.x and fb[fb.size() - 1] == row.y and p.ok and p.frames.size() == 1
			and p.frames[0].op == NetProtocol.Op.ARMOR and p.frames[0].slot == row.x and p.frames[0].count == row.y and p.frames[0].same_request(f),
			"ARMOR what=%d value=%d round trips (%s)" % [row.x, row.y, f.describe_op()])
	# The SWAP request: a slot of the bag past the hotbar, then the hotbar's in hand; neither may be the other's.
	check_eq([NetProtocol.Op.SWAP, NetProtocol.OP_SIZES[NetProtocol.Op.SWAP], NetProtocol.op_has_map(NetProtocol.Op.SWAP)], [25, 2, false], "SWAP: request 25, 2 B, no map")
	for row: Array in [[Config.HOTBAR_SLOTS, 0, true], [Config.INVENTORY_SLOTS - 1, Config.HOTBAR_SLOTS - 1, true], [Config.HOTBAR_SLOTS - 1, 0, false],
			[Config.INVENTORY_SLOTS, 0, false], [255, 0, false], [Config.HOTBAR_SLOTS, Config.HOTBAR_SLOTS, false], [Config.HOTBAR_SLOTS, 255, false]]:
		var bag: int = row[0]
		var hand: int = row[1]
		var sf: NetProtocol.InputFrame = Main.request(NetProtocol.Op.SWAP, bag, hand)
		sf.seq = 10
		var sb: PackedByteArray = NetProtocol.encode_inputs([sf] as Array[NetProtocol.InputFrame])
		var sp: NetProtocol.InputPacket = NetProtocol.decode_inputs(sb)
		check_eq([sb.slice(sb.size() - 3), sp.ok], [PackedByteArray([25, bag, hand]), row[2]], "%s: its bytes, and whether it is a request" % sf.describe_op())
		check(not sp.ok or (sp.frames[0].same_request(sf) and not sp.frames[0].same_request(Main.request(NetProtocol.Op.SWAP, bag, hand ^ 1))),
			"%s round trips, and another hand is another request" % sf.describe_op())
	# The STOW request: a tile of the chest, then a bit for each slot of the bag past the hotbar that is to be put away; none is no request.
	check_eq([NetProtocol.Op.STOW, NetProtocol.OP_SIZES[NetProtocol.Op.STOW], NetProtocol.op_has_map(NetProtocol.Op.STOW), Config.INVENTORY_SLOTS - Config.HOTBAR_SLOTS],
		[26, 7, true, 16], "STOW: request 26, 7 B with its map; a bit for each of the 16 slots")
	for slots: int in [1, 0x8000, 0xA005, 0xFFFF, 0]:
		var tf: NetProtocol.InputFrame = Main.request(NetProtocol.Op.STOW, 0, slots)
		tf.seq = 10
		tf.map = Config.MAP_DUNGEON
		tf.cell = Vector2i(-2, 300)
		var tb: PackedByteArray = NetProtocol.encode_inputs([tf] as Array[NetProtocol.InputFrame])
		var tp: NetProtocol.InputPacket = NetProtocol.decode_inputs(tb)
		check_eq([tb.slice(tb.size() - 8), tp.ok], [PackedByteArray([26, Config.MAP_DUNGEON, 0xFE, 0xFF, 0x2C, 1, slots & 0xFF, slots >> 8]), slots != 0],
			"%s: its bytes, and whether it is a request" % tf.describe_op())
		check(not tp.ok or (tp.frames[0].same_request(tf) and tp.frames[0].count == slots and tp.frames[0].cell == tf.cell and tp.frames[0].map == tf.map
			and not tp.frames[0].same_request(Main.request(NetProtocol.Op.STOW, 0, slots))), "%s round trips, and another chest is another request" % tf.describe_op())
	# The FILL request: a tile of the chest, the hotbar slot the thing had (255 none), the item and how many are to be on him.
	check_eq([NetProtocol.Op.FILL, NetProtocol.OP_SIZES[NetProtocol.Op.FILL], NetProtocol.op_has_map(NetProtocol.Op.FILL)], [29, 9, true], "FILL: request 29, 9 B with its map")
	var heal: int = ItemDB.index_of(&"potion_healing")
	for row: Array in [[0, heal, 3, true], [NetProtocol.NO_SLOT, 0, Loadout.MOST, true], [Config.HOTBAR_SLOTS - 1, ItemDB.count() - 1, 1, true], [Config.HOTBAR_SLOTS, heal, 3, false],
			[0, ItemDB.count(), 3, false], [0, 255, 3, false], [0, heal, 0, false], [0, heal, Loadout.MOST + 1, false]]:
		var where: int = row[0]
		var many: int = row[2]
		var ff: NetProtocol.InputFrame = Main.request(NetProtocol.Op.FILL, where, many)
		ff.seq = 10
		ff.map = Config.MAP_DUNGEON
		ff.cell = Vector2i(-2, 300)
		ff.item_index = row[1]
		var fb: PackedByteArray = NetProtocol.encode_inputs([ff] as Array[NetProtocol.InputFrame])
		var fp: NetProtocol.InputPacket = NetProtocol.decode_inputs(fb)
		check_eq([fb.slice(fb.size() - 10), fp.ok], [PackedByteArray([29, Config.MAP_DUNGEON, 0xFE, 0xFF, 0x2C, 1, row[0], row[1], many & 0xFF, many >> 8]), row[3]],
			"%s: its bytes, and whether it is a request" % ff.describe_op())
		var other: NetProtocol.InputFrame = Main.request(NetProtocol.Op.FILL, where, many)
		other.map = ff.map
		other.cell = ff.cell
		other.item_index = heal + 1
		check(not fp.ok or (fp.frames[0].same_request(ff) and not fp.frames[0].same_request(other)), "%s round trips, and another thing is another request" % ff.describe_op())
	# The SUIT request: a tile of the chest, a bit for each place of the body to change (none is no request), four bits for the chest slot of each, a bit for each seen empty.
	check_eq([NetProtocol.Op.SUIT, NetProtocol.OP_SIZES[NetProtocol.Op.SUIT], NetProtocol.op_has_map(NetProtocol.Op.SUIT), Suit.places(), Config.CHEST_SLOTS], [27, 11, true, 7, 1 << Suit.SLOT_BITS],
		"SUIT: request 27, 11 B with its map; seven places, sixteen slots")
	check(NetProtocol.SUIT_BARE_AT == Suit.places() * Suit.SLOT_BITS and Suit.bare(0) == 1 << NetProtocol.SUIT_BARE_AT, "a slot seen empty: its bit over the slots")
	for row: Array in [[0b1, 0x3, true], [0b111, 0xF50, true], [0x7F, 0xFFFFFFF, true], [0b110, 0x20 | Suit.bare(2), true], [0x7F, 0x7FFFFFFFF, true],
			[0, 0x3, false], [0x80, 0x3, false], [0b1, 0x3 | Suit.bare(7), false]]:
		var places: int = row[0]
		var slot_words: int = row[1]
		var uf: NetProtocol.InputFrame = Main.request(NetProtocol.Op.SUIT, places, slot_words)
		uf.seq = 10
		uf.map = Config.MAP_DUNGEON
		uf.cell = Vector2i(-2, 300)
		var ub: PackedByteArray = NetProtocol.encode_inputs([uf] as Array[NetProtocol.InputFrame])
		var up: NetProtocol.InputPacket = NetProtocol.decode_inputs(ub)
		check_eq([ub.slice(ub.size() - 12, ub.size() - 5), ub.decode_u32(ub.size() - 5), ub[-1], up.ok],
			[PackedByteArray([27, Config.MAP_DUNGEON, 0xFE, 0xFF, 0x2C, 1, uf.slot]), uf.count & 0xFFFFFFF, uf.count >> 28, row[2]],
			"%s: its bytes, and whether it is a request" % uf.describe_op())
		check(not up.ok or (up.frames[0].same_request(uf) and up.frames[0].slot == uf.slot and up.frames[0].count == uf.count and up.frames[0].cell == uf.cell and up.frames[0].map == uf.map
			and not up.frames[0].same_request(Main.request(NetProtocol.Op.SUIT, uf.slot, uf.count))), "%s round trips, and another chest is another request" % uf.describe_op())
	var other: NetProtocol.InputFrame = Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, Gear.PART_HAT)
	check(not other.same_request(Main.request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, Gear.PART_TOP)), "the part tells two requests to take off apart")
	for row: Vector2i in [Vector2i(Config.INVENTORY_SLOTS, 0), Vector2i(100, 0), Vector2i(253, 0), Vector2i(0, 1), Vector2i(Config.INVENTORY_SLOTS - 1, 255),
			Vector2i(NetProtocol.ARMOR_OFF, Gear.PARTS.size()), Vector2i(NetProtocol.ARMOR_OFF, 255), Vector2i(NetProtocol.ARMOR_HAT, 2), Vector2i(NetProtocol.ARMOR_HAT, 255)]:
		var f: NetProtocol.InputFrame = Main.request(NetProtocol.Op.ARMOR, row.x, row.y)
		f.seq = 10
		var p: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame]))
		check(not p.ok or p.frames.is_empty() or p.frames[0].op != NetProtocol.Op.ARMOR, "ARMOR what=%d value=%d is no request" % [row.x, row.y])


## M13b: the refusal's payload: one byte for every reason but two (a version refusal stays what any build reads), the classes taken for
## class_taken (and the free ones in its line), the reason for character (cut, printable), and malformed ones read as bad_refusal.
func _check_refusal_codec() -> void:
	check_eq(NetProtocol.encode_refusal(NetProtocol.Refusal.VERSION).size(), 1, "a version refusal is still 1 byte")
	var taken: PackedStringArray = ["paladin", "cleric"]
	var r: NetProtocol.RefusalMsg = NetProtocol.decode_refusal_msg(NetProtocol.encode_refusal(NetProtocol.Refusal.CLASS_TAKEN, taken))
	check(r.ok and r.name == "class_taken" and r.taken == taken, "class_taken carries the classes taken (%s)" % r.describe())
	check_eq(r.describe(), "class_taken (taken: paladin, cleric; free: miner, archer, herbalist)", "and its line names the free ones")
	var w: NetProtocol.RefusalMsg = NetProtocol.decode_refusal_msg(NetProtocol.encode_refusal(NetProtocol.Refusal.CHARACTER, [],
		"slot 3: unknown item 99"))
	check(w.ok and w.name == "character" and w.why == "slot 3: unknown item 99", "character carries its reason")
	var long: NetProtocol.RefusalMsg = NetProtocol.decode_refusal_msg(NetProtocol.encode_refusal(NetProtocol.Refusal.CHARACTER, [],
		"x".repeat(500) + "é"))
	check(long.ok and long.why.length() == Config.NET_REFUSAL_WHY_MAX, "a long reason is cut to %d" % Config.NET_REFUSAL_WHY_MAX)
	var accented: NetProtocol.RefusalMsg = NetProtocol.decode_refusal_msg(NetProtocol.encode_refusal(NetProtocol.Refusal.CHARACTER, [],
		"café"))
	check(accented.ok and accented.why == "caf?", "a non-ASCII letter becomes '?' (%s)" % accented.why)
	for bad: PackedByteArray in [PackedByteArray([NetProtocol.Refusal.CLASS_TAKEN]), PackedByteArray([NetProtocol.Refusal.CLASS_TAKEN, 1]),
			PackedByteArray([NetProtocol.Refusal.CLASS_TAKEN, 0xFF, 0]), PackedByteArray([NetProtocol.Refusal.CHARACTER]),
			PackedByteArray([NetProtocol.Refusal.CHARACTER, 3, 65]), PackedByteArray([NetProtocol.Refusal.CHARACTER, 1, 7]),
			PackedByteArray([NetProtocol.Refusal.VERSION, 0]), PackedByteArray([NetProtocol.Refusal.FULL, 1, 2]), PackedByteArray([])]:
		check_eq(NetProtocol.decode_refusal(bad), "bad_refusal", "a malformed refusal %s" % str(bad))


## M13b: the inventory message carries what the player has ever held (the seen bits) and a client takes it: the character it writes is the
## host's. Malformed seen bits make the message malformed.
func _check_inventory_seen() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"money", 5)
	inv.add(&"stone_a", 3)
	inv.remove(1, 3)  # the stone left, its knowledge stays
	inv.seen[&"armor_t1"] = true
	var payload: PackedByteArray = NetProtocol.encode_inventory(inv, 42)
	var st: NetProtocol.InventoryState = NetProtocol.decode_inventory(payload)
	check(st.ok and st.seen.has(&"stone_a") and st.seen.has(&"armor_t1") and st.seen.has(&"money") and st.seen.size() == 3,
		"the inventory message carries the seen items %s" % str(st.seen))
	var mine: Inventory = Inventory.new()
	SessionClient.take_inventory(mine, st, 0)
	check(mine.has_seen(&"stone_a") and mine.has_seen(&"armor_t1") and mine.seen.size() == 3, "a client takes them")
	var bad: PackedByteArray = payload.duplicate()
	bad[payload.size() - 1 - NetProtocol.seen_bytes()] = NetProtocol.seen_bytes() - 1
	check(not NetProtocol.decode_inventory(bad).ok, "another seen byte count: malformed")
	var short: PackedByteArray = payload.slice(0, payload.size() - 1)
	check(not NetProtocol.decode_inventory(short).ok, "seen bits cut short: malformed")
	note("an inventory message with 2 stacks: %d B (the seen bits add %d)" % [payload.size(), 1 + NetProtocol.seen_bytes()])


## M4b: the vitals block (flag bit 7, 16 B): only when the vitals are not at rest, every field round trips,
## every field out of its range, an at-rest block and every truncation are refused; a batch, an info, a
## welcome and a map entry carry it; the enemy batch and the shot events round trip and refuse garbage.
func _check_vitals_codec(states: Array[NetProtocol.PlayerState]) -> void:
	var v: Vitals = Vitals.new()
	v.hp = 37
	v.stamina = 12
	v.stamina_wait = 9
	v.regen_tick = 1
	v.dash_ticks = 4
	v.dash_dir = Vector2i(-1, 1)
	v.dash_turns = 2
	v.dash_cooldown = 33
	v.hurt_ticks = 7
	v.invuln_ticks = 21
	v.flash_ticks = 2
	v.life = Vitals.Life.DOWN
	v.life_ticks = 1799
	v.revive_ticks = 299
	v.give_up_ticks = 59
	states[2].vitals = v
	states[5].vitals = Vitals.new()  # at rest: sent without a block
	var bytes: PackedByteArray = NetProtocol.encode_states(77, states)
	check_eq(bytes.size(), NetProtocol.STATE_HEADER + NetProtocol.STATE_SIZE * Config.MAX_PLAYERS + NetProtocol.VITALS_SIZE,
		"one player's vitals = one 16 B block more (an at-rest one sends none)")
	var b: NetProtocol.StateBatch = NetProtocol.decode_states(bytes)
	check(b.ok and b.states.size() == Config.MAX_PLAYERS and b.states[2].vitals != null and b.states[2].vitals.same_wire(v)
		and b.states[5].vitals == null and b.states[3].vitals == null, "the vitals block round trips, field for field")
	check(b.ok and b.states[2].same_as(states[2]) and b.states[5].same_as(states[5]), "same_as counts the vitals (at rest = none)")
	var at: int = NetProtocol.STATE_HEADER + 2 * NetProtocol.STATE_SIZE + NetProtocol.STATE_SIZE
	var limits: Dictionary[int, int] = {0: Config.PLAYER_HP_MAX + 1, 1: Config.STAMINA_MAX + 1, 2: 3,
		3: Config.STAMINA_REGEN_DELAY_TICKS + 1, 4: Config.STAMINA_REGEN_TICKS, 5: Config.DASH_TICKS + 1, 6: 27,
		7: Config.DASH_COOLDOWN_TICKS + Config.DASH_TICKS + 1, 8: Config.HURT_TICKS + 1, 9: Config.HURT_INVULN_TICKS + 1,
		10: Config.HIT_FLASH_TICKS + 1, 11: Config.GIVE_UP_HOLD_TICKS + 1}
	var refused: int = 0
	for field: int in limits:
		var bad: PackedByteArray = bytes.duplicate()
		bad[at + field] = limits[field]
		if not NetProtocol.decode_states(bad).ok:
			refused += 1
	check_eq(refused, limits.size(), "every vitals field past its Config limit is refused (%d fields)" % limits.size())
	var rest: PackedByteArray = bytes.duplicate()
	for i: int in NetProtocol.VITALS_SIZE:
		rest[at + i] = 0
	rest[at] = Config.PLAYER_HP_MAX
	rest[at + 1] = Config.STAMINA_MAX
	rest[at + 6] = 4  # no dash direction
	check(not NetProtocol.decode_states(rest).ok, "an at-rest vitals block (never sent) is refused")
	var short_ok: int = 0
	for n: int in range(NetProtocol.STATE_HEADER, bytes.size()):
		if NetProtocol.decode_states(bytes.slice(0, n)).ok:
			short_ok += 1
	check_eq(short_ok, 0, "every truncated batch with a vitals block is refused")
	var info: NetProtocol.PlayerInfo = NetProtocol.PlayerInfo.new()
	info.class_index = 1
	info.state = states[2]
	var ib: PackedByteArray = NetProtocol.encode_info(info)
	var back: NetProtocol.PlayerInfo = NetProtocol.decode_info(ib)
	check(ib.size() == NetProtocol.INFO_SIZE + NetProtocol.VITALS_SIZE and back != null and back.state.same_as(states[2])
		and NetProtocol.info_size_at(ib, 0) == ib.size(), "an info with vitals is 35 B and round trips")
	var e: NetProtocol.MapEntry = NetProtocol.MapEntry.new()
	e.map = Config.MAP_DUNGEON
	e.packed_size = 300
	e.chunk_count = 1
	e.state = states[2]
	e.state.map = Config.MAP_DUNGEON
	var eb: PackedByteArray = NetProtocol.encode_map_entry(e)
	var eback: NetProtocol.MapEntry = NetProtocol.decode_map_entry(eb)
	check(eb.size() == NetProtocol.MAP_ENTRY_SIZE + NetProtocol.VITALS_SIZE and eback.ok and eback.state.same_as(e.state),
		"a map entry carries the entering player's vitals")
	check(not NetProtocol.decode_map_entry(eb.slice(0, eb.size() - 1)).ok, "a map entry one byte short is refused")
	states[2].vitals = null
	states[5].vitals = null
	states[2].map = 2 % Config.MAP_COUNT
	# Constants that must fit the block's fields (a PROVISIONAL change past them needs a wider field).
	check(Config.PLAYER_HP_MAX <= 255 and Config.STAMINA_MAX <= 255 and Config.DASH_COOLDOWN_TICKS + Config.DASH_TICKS <= 255
		and Config.HURT_INVULN_TICKS <= 255 and Config.STAMINA_REGEN_DELAY_TICKS <= 255 and Config.GIVE_UP_HOLD_TICKS <= 255
		and Config.DOWN_TICKS <= 65535 and Config.REVIVE_TICKS <= 65535 and Config.HERETIC_HP <= 255
		and Config.SHRINE_HP <= 65535, "the vitals, enemy and shrine values fit their wire fields")
	_check_enemy_codec()
	_check_enemy_kinds_codec()  # 2-4a
	_check_shot_codec()
	_check_foe_events_codec()  # 2-4a
	_check_foe_event_ticks()  # 2-4a


func _check_enemy_codec() -> void:
	var list: Array[NetProtocol.EnemyState] = []
	for i: int in 6:
		var h: HereticSim = HereticSim.new()
		h.id = 1000000 + i * 7
		h.pos = Vector2(100.37 + i, 200.000366 - i)
		h.facing = i % 4
		h.walking = i % 2 == 0
		h.state = i % HereticSim.STATE_NAMES.size()
		h.state_ticks = 5 + i if NetProtocol.timed_state(h.state) else 0
		h.hp = Config.HERETIC_HP - i
		h.flash_ticks = i % (Config.HIT_FLASH_TICKS + 1)
		list.append(NetProtocol.enemy_of(h, 70000 + i))
	var bytes: PackedByteArray = NetProtocol.encode_enemies(70005, Config.MAP_DUNGEON, 77, list)
	check_eq(bytes.size(), NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE * 6, "enemy batch = 8 B + 19 B per heretic")
	check_eq([NetProtocol.ENEMY_HEADER, NetProtocol.ENEMY_SIZE, NetProtocol.ENEMY_KIND_AT], [8, 19, 18], "format-29: 19 B a heretic, its kind the last")
	var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
	var same: bool = b.ok and b.enemies.size() == 6 and b.tick == 70005 and b.map == Config.MAP_DUNGEON and b.shrine_hp == 77
	for i: int in mini(b.enemies.size(), 6):
		same = same and b.enemies[i].same_as(list[i])
	check(same, "an enemy batch round trips exactly (float32 positions, the state start's low 16 bits)")
	check(list[2].since == (70002 - 7) & 0xFFFF and list[0].since == 0, "a timed state sends when it started, an untimed one 0")
	var cases: Dictionary[String, PackedByteArray] = {}
	var c: PackedByteArray = bytes.duplicate()
	c[4] = Config.MAP_COUNT
	cases["unknown map"] = c
	c = bytes.duplicate()
	c.encode_u16(5, Config.SHRINE_HP + 1)
	cases["shrine HP past its maximum"] = c
	c = bytes.duplicate()
	c[NetProtocol.ENEMY_HEADER + 12] = 7 << 3
	cases["unknown state"] = c
	c = bytes.duplicate()
	c[NetProtocol.ENEMY_HEADER + 15] = Config.HERETIC_HP + 1
	cases["HP past its maximum"] = c
	c = bytes.duplicate()
	c[NetProtocol.ENEMY_HEADER + 16] = Config.HIT_FLASH_TICKS + 1
	cases["flash past its length"] = c
	c = bytes.duplicate()
	c.encode_float(NetProtocol.ENEMY_HEADER + 4, NAN)
	cases["a NaN position"] = c
	c = bytes.duplicate()
	c.encode_u32(NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE, list[0].id)
	cases["one id twice"] = c
	c = bytes.duplicate()
	c.encode_u16(NetProtocol.ENEMY_HEADER + 13, 9)  # an idle heretic (untimed) with a state start
	cases["a state start on an untimed state"] = c
	c = bytes.duplicate()
	c[7] = 7
	cases["count past the bytes"] = c
	for label: String in cases:
		check(not NetProtocol.decode_enemies(cases[label]).ok, "enemy batch refused: %s" % label)
	var short_ok: int = 0
	for n: int in bytes.size():
		if NetProtocol.decode_enemies(bytes.slice(0, n)).ok:
			short_ok += 1
	check_eq(short_ok, 0, "every truncated enemy batch is refused")
	check(NetProtocol.decode_enemies(NetProtocol.encode_enemies(1, 0, 0, [] as Array[NetProtocol.EnemyState])).ok,
		"an empty enemy batch (none left) is valid")


## 2-4a (v18): every kind idle, attacking and dead, ordinary and elite: its bytes, its tail, the round trip and what is refused.
func _check_enemy_kinds_codec() -> void:
	check(HereticSim.KINDS.size() <= 256, "format-29: the kinds fit their byte")
	check_eq([NetProtocol.MARK_TRICK, NetProtocol.MARK_PRAYING, NetProtocol.MARK_TORCH], [0x08, 0x10, 0x20], "format-29: the marks byte's bits 3-5, where the kind was")
	check_eq(NetProtocol.MARKS_SKILL | NetProtocol.MARK_TRICK | NetProtocol.MARK_PRAYING | NetProtocol.MARK_TORCH | NetProtocol.MARK_ELITE | NetProtocol.MARK_SHIELDED,
		0xFF, "and every bit of it is one of those")
	check_eq(HereticSim.KINDS.size(), Config.HERETIC_KINDS.size(), "KINDS has every kind")
	var order: Array = Config.HERETIC_KINDS.keys()
	var tails: Dictionary[StringName, int] = {&"crossbow": 2, &"flagellant": 2, &"hound": 2, &"root": 2, &"firebomb": 4, &"horned": 4, &"shadow": 4, &"scorcher": 4}
	for i: int in HereticSim.KINDS.size():
		check_eq(str(order[i]), str(HereticSim.KINDS[i]), "%s: its place in KINDS is its row's" % HereticSim.KINDS[i])
	_check_codec_of(HereticSim.KINDS.slice(0, 6), tails)  # all of them at once are more than one batch holds (ENEMY_BATCH_MAX)
	_check_codec_of(HereticSim.KINDS.slice(6), tails)
	_check_enemy_kind_byte()
	_check_kind_refusals()


func _check_codec_of(kinds: Array[StringName], tails: Dictionary[StringName, int]) -> void:
	var list: Array[NetProtocol.EnemyState] = []
	var want: int = NetProtocol.ENEMY_HEADER
	for i: int in kinds.size():
		var k: StringName = kinds[i]
		for elite: bool in [false, true]:
			check(HereticSim.max_hp_of(k, elite) <= 255, "%s: its HP fits its byte" % k)
			for state: int in [HereticSim.State.IDLE, HereticSim.State.ATTACK, HereticSim.State.DEAD]:
				var h: HereticSim = HereticSim.new()
				h.kind = k
				h.elite = elite
				h.id = 500 + list.size()
				h.pos = Vector2(300.25 + i, 400.5)
				h.state = state
				h.state_ticks = 3 if NetProtocol.timed_state(state) else 0
				h.hp = h.max_hp() if state != HereticSim.State.DEAD else 0
				h.shield = 6
				h.heal_ticks = 4
				h.stun_ticks = 2
				h.attack_dir = Vector2.RIGHT.rotated(0.7 * i - 2.0)
				h.attack_at = Vector2(1000.0625, 64.5 + i)
				h.burst_in = 9 if state == HereticSim.State.DEAD and k == HereticSim.BLOATED else 0
				var e: NetProtocol.EnemyState = NetProtocol.enemy_of(h, 900)
				var up: bool = state != HereticSim.State.DEAD
				check(e.kind == k and e.elite == elite and e.shielded == up and e.healed == up and e.stunned == up
					and e.bursting == (h.burst_in > 0), "%s %s: what it sends" % [k, HereticSim.STATE_NAMES[state]])
				var tail: int = tails.get(k, 0) if state == HereticSim.State.ATTACK else 0
				check_eq(NetProtocol.enemy_tail(k, state), tail, "%s %s: its tail" % [k, HereticSim.STATE_NAMES[state]])
				want += NetProtocol.ENEMY_SIZE + tail
				list.append(e)
	var bytes: PackedByteArray = NetProtocol.encode_enemies(900, Config.MAP_SURFACE, 0, list)
	check_eq(bytes.size(), want, "19 B a heretic and its tail")
	var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
	var same: bool = b.ok and b.enemies.size() == list.size()
	for i: int in mini(b.enemies.size(), list.size()):
		same = same and b.enemies[i].same_as(list[i])
		if list[i].tail() == NetProtocol.ENEMY_TAIL_ANGLE:
			check(absf(angle_difference(b.enemies[i].angle, list[i].angle)) < 0.0001, "%s: the angle it aims along" % list[i].kind)
		elif list[i].tail() == NetProtocol.ENEMY_TAIL_SPOT:
			check_eq(b.enemies[i].spot, list[i].spot, "%s: the spot it throws at" % list[i].kind)
	check(same, "every kind idle, attacking and dead, ordinary and elite, round trips")
	var short_ok: int = 0
	for n: int in bytes.size():
		if NetProtocol.decode_enemies(bytes.slice(0, n)).ok:
			short_ok += 1
	check_eq(short_ok, 0, "every truncated batch of the kinds is refused")
	var more: PackedByteArray = bytes.duplicate()
	more.append(0)
	check(not NetProtocol.decode_enemies(more).ok, "a byte more is refused")


## The refusals that read the kind.
func _check_kind_refusals() -> void:
	for k: StringName in HereticSim.KINDS:
		for elite: bool in [false, true]:
			var one: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
			one.kind = k
			one.elite = elite
			one.hp = HereticSim.max_hp_of(k, elite)
			check(_one_enemy_ok(one), "%s: its whole HP passes" % k)
			one.hp += 1
			check(not _one_enemy_ok(one), "%s%s: HP past its kind's is refused" % [k, " elite" if elite else ""])
			var dead: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
			dead.kind = k
			dead.elite = elite
			dead.state = HereticSim.State.DEAD
			dead.hp = 0
			check(_one_enemy_ok(dead), "%s: a corpse keeps its kind and its elite bit" % k)
			dead.shielded = true
			check(not _one_enemy_ok(dead), "%s: a corpse with a shield is refused" % k)
			dead.shielded = false
			dead.bursting = true
			check_eq(_one_enemy_ok(dead), k == HereticSim.BLOATED, "%s: only a bloated one's body bursts" % k)


## format-29: the record's bytes written out by hand (an elite root, slowed, attacking: its kind in the 19th byte, nothing of it in the marks
## byte, its tail after the kind), each kind by its place in HereticSim.KINDS, and what the two bytes refuse: a kind the table has not, a
## trick or a prayer in the marks byte (bits 3-5: where the kind was until v28) of one that has none.
func _check_enemy_kind_byte() -> void:
	var e: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
	e.id = 0x01020304
	e.pos = Vector2(2.0, -1.0)
	e.facing = 1
	e.walking = true
	e.state = HereticSim.State.ATTACK
	e.since = 0x1234
	e.hp = 5
	e.flash = 2
	e.kind = HereticSim.ROOT
	e.elite = true
	e.slowed = true
	e.angle = PI / 2.0
	var hand: PackedByteArray = PackedByteArray([0x0D, 0x0C, 0x0B, 0x0A, 1, 7, 0, 1,
		0x04, 0x03, 0x02, 0x01, 0, 0, 0, 0x40, 0, 0, 0x80, 0xBF, 1 | 4 | (HereticSim.State.ATTACK << 3), 0x34, 0x12, 5, 2,
		NetProtocol.MARK_SLOWED | NetProtocol.MARK_ELITE, 7, 0x00, 0x40])
	var bytes: PackedByteArray = NetProtocol.encode_enemies(0x0A0B0C0D, Config.MAP_DUNGEON, 7, [e] as Array[NetProtocol.EnemyState])
	check_eq(bytes, hand, "format-29: an elite root's record, these 19 bytes after the header and its angle after them")
	var back: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(hand)
	check(back.ok and back.enemies.size() == 1 and back.enemies[0].same_as(e) and back.enemies[0].kind == HereticSim.ROOT and back.enemies[0].elite
		and back.enemies[0].slowed and not back.enemies[0].stunned, "and those bytes read as that")
	var kind_at: int = NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_KIND_AT
	var marks_at: int = NetProtocol.ENEMY_HEADER + 17
	for i: int in HereticSim.KINDS.size():
		var one: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
		one.kind = HereticSim.KINDS[i]
		one.hp = 1
		var b: PackedByteArray = NetProtocol.encode_enemies(1, Config.MAP_SURFACE, 0, [one] as Array[NetProtocol.EnemyState])
		check_eq([b[kind_at], b[marks_at]], [i, 0], "%s: its kind's byte is its place in KINDS, and the marks byte has nothing of it" % one.kind)
		var read: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(b)
		check(read.ok and read.enemies[0].kind == one.kind, "%s: read back as its kind" % one.kind)
		var other: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
		other.kind = HereticSim.KINDS[(i + 1) % HereticSim.KINDS.size()]
		other.hp = 1
		check(not one.same_as(other), "%s: another kind is another record" % one.kind)
	_check_load(kind_at, marks_at)
	_check_keeper(kind_at, marks_at)
	_check_held(kind_at, marks_at)
	var knife: NetProtocol.EnemyState = NetProtocol.EnemyState.new()
	knife.hp = 1
	var plain: PackedByteArray = NetProtocol.encode_enemies(1, Config.MAP_SURFACE, 0, [knife] as Array[NetProtocol.EnemyState])
	for k: int in [HereticSim.KINDS.size(), HereticSim.KINDS.size() + 1, 32, 255]:
		var unknown: PackedByteArray = plain.duplicate()
		unknown[kind_at] = k
		check(not NetProtocol.decode_enemies(unknown).ok, "format-29: kind %d, none of the table's, is refused" % k)
	for bit: int in [0x08, 0x10, 0x18, 0x38]:
		var spare: PackedByteArray = plain.duplicate()
		spare[marks_at] = bit
		check(not NetProtocol.decode_enemies(spare).ok, "format-29: a trick or a prayer of a plain knife (%d) is refused" % bit)
	var lit: PackedByteArray = plain.duplicate()
	lit[marks_at] = NetProtocol.MARK_TORCH
	var bearer: HereticSim = HereticSim.new()
	bearer.torch = true
	check(NetProtocol.decode_enemies(lit).enemies[0].torch and not NetProtocol.decode_enemies(plain).enemies[0].torch
		and NetProtocol.enemy_of(bearer, 1).marks() == NetProtocol.MARK_TORCH and not NetProtocol.enemy_of(bearer, 1).same_as(knife), "a procession's torch is the bit left")
	_check_enemy_tricks()
	var marked: PackedByteArray = plain.duplicate()
	marked[marks_at] = NetProtocol.MARKS_SKILL | NetProtocol.MARK_ELITE | NetProtocol.MARK_SHIELDED
	check(NetProtocol.decode_enemies(marked).ok, "(every bit with a meaning is taken)")
	# v28's record (18 B, the kind in the marks byte) is no record of now: one of them is a byte short, and two are refused by what they say.
	var v28: PackedByteArray = plain.slice(0, plain.size() - 1)
	v28[marks_at] = 7 << 3
	check(not NetProtocol.decode_enemies(v28).ok, "format-29: v28's 18 B record is refused")


## The named elites' trick and a priest's prayer (NetProtocol.EnemyState.more): what is sent of each, by hand, there and back, and what cannot be.
func _check_enemy_tricks() -> void:
	var at: int = NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_SIZE
	for kind: StringName in HereticSim.KINDS:
		var h: HereticSim = HereticSim.new()
		h.make(kind, true)
		h.id = 7
		h.trick = true
		h.oath = kind == HereticSim.FLAGELLANT
		h.ring = kind == HereticSim.FIREBOMB
		h.cast_kind = HereticSim.Cast.RAISE
		h.attack_at = Vector2(33.0, 20.5)
		h.attack_dir = Vector2.RIGHT
		h.sink_in = 40 if kind == HereticSim.ROOT else 0
		h.state = HereticSim.State.CHASE if kind == HereticSim.ROOT else HereticSim.State.ATTACK
		var bytes: PackedByteArray = _sent(h)
		var does: bool = kind in [HereticSim.FLAGELLANT, HereticSim.FIREBOMB, HereticSim.PRIEST, HereticSim.ROOT]
		var tail: int = NetProtocol.enemy_tail(kind, h.state)
		var hand: PackedByteArray = [int(does)]
		if kind == HereticSim.ROOT:
			hand.append_array([40, 0x10, 0x02, 0x48, 0x01])
		check_eq(bytes.slice(at + tail), hand, "%s: its trick's bytes after its own tail" % kind)
		check((bytes[NetProtocol.ENEMY_HEADER + 17] & NetProtocol.MARK_TRICK) != 0, "%s: the mark" % kind)
		var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
		check(b.ok and b.enemies[0].same_as(NetProtocol.enemy_of(h, 500)) and b.enemies[0].trick and b.enemies[0].does == does and not b.enemies[0].spent, "%s: there and back" % kind)
		for n: int in range(at, bytes.size()):
			check(not NetProtocol.decode_enemies(bytes.slice(0, n)).ok, "%s: cut short at %d" % [kind, n])
		var wrong: PackedByteArray = bytes.duplicate()
		wrong[at + tail] = 4
		check(not NetProtocol.decode_enemies(wrong).ok, "%s: a trick's bit that is none" % kind)
		wrong = bytes.duplicate()
		wrong[at + tail] |= NetProtocol.TRICK_SPENT
		check_eq(NetProtocol.decode_enemies(wrong).ok, kind == HereticSim.PRIEST, "%s: only a priest has raised one" % kind)
		wrong = bytes.duplicate()
		wrong[NetProtocol.ENEMY_HEADER + 17] &= ~NetProtocol.MARK_ELITE
		check(not NetProtocol.decode_enemies(wrong).ok, "%s: an ordinary one has no trick" % kind)
		if not does and kind != HereticSim.ROOT:
			wrong = bytes.duplicate()
			wrong[at + tail] = NetProtocol.TRICK_DOES
			check(not NetProtocol.decode_enemies(wrong).ok, "%s: nothing to be at" % kind)
		h.state = HereticSim.State.DEAD
		h.hp = 0
		check(not NetProtocol.enemy_of(h, 500).does and NetProtocol.decode_enemies(_sent(h)).ok, "%s: dead, it is at nothing" % kind)
		h.trick = false
		check_eq(_sent(h).size(), at, "%s: with the kind's first trick not a byte more" % kind)
	var root: HereticSim = HereticSim.new()
	root.make(HereticSim.ROOT, true)
	root.trick = true
	root.sink_in = 40
	root.spent = true  # a file's marks may say so of any
	root.state = HereticSim.State.ATTACK
	check(NetProtocol.decode_enemies(_sent(root)).ok, "what cannot be is not sent: a guest would refuse everybody with it")
	root.spent = false
	root.state = HereticSim.State.CHASE
	var under: PackedByteArray = _sent(root)
	for left: int in [0, 61, 255]:
		under[at + 1] = left
		check(not NetProtocol.decode_enemies(under).ok, "a root %d ticks under the ground" % left)
	var priest: HereticSim = HereticSim.new()
	priest.make(HereticSim.PRIEST, false)
	priest.prayer = 0x0102
	var prays: PackedByteArray = _sent(priest)
	check_eq(prays.slice(at), PackedByteArray([0xF2, 0x00]), "a prayer: the tick it began on (500 - 258), an ordinary priest's too")
	var heard: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(prays)
	check(heard.ok and heard.enemies[0].praying and heard.enemies[0].prays_since == 242 and heard.enemies[0].same_as(NetProtocol.enemy_of(priest, 500)), "there and back")
	check(not NetProtocol.decode_enemies(prays.slice(0, prays.size() - 1)).ok, "cut short")
	priest.trick = true
	priest.elite = true
	priest.spent = true
	check_eq(_sent(priest).slice(at), PackedByteArray([NetProtocol.TRICK_SPENT, 0xF2, 0x00]), "a named one's: his trick first")
	priest.state = HereticSim.State.DEAD
	priest.hp = 0
	check(not NetProtocol.enemy_of(priest, 500).praying, "dead he prays no more")
	prays[NetProtocol.ENEMY_HEADER + NetProtocol.ENEMY_KIND_AT] = 0
	check(not NetProtocol.decode_enemies(prays).ok, "a knife does not pray")
	for field: StringName in [&"does", &"spent", &"trick", &"praying", &"prays_since", &"up_in"]:
		var one: NetProtocol.EnemyState = NetProtocol.enemy_of(root, 500)
		var value: Variant = one.get(field)
		one.set(field, not value if value is bool else value + 1)
		check(not one.same_as(NetProtocol.enemy_of(root, 500)), "another %s is another record" % field)


## The load of the day is the kind byte's highest bit: a knife's, up and no elite; on any other the batch is refused.
func _check_load(kind_at: int, marks_at: int) -> void:
	var h: HereticSim = HereticSim.new()
	h.make(HereticSim.KNIFE, false)
	h.hp = 1  # every kind may have it
	var bare: PackedByteArray = _sent(h)
	h.laden = true
	var bytes: PackedByteArray = _sent(h)
	check_eq([bytes.size(), bytes[kind_at], bytes[marks_at]], [bare.size(), 0x80 | HereticSim.KINDS.find(HereticSim.KNIFE), 0], "his load is bit 7 of the kind's byte, nothing more is sent")
	var back: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
	check(back.ok and back.enemies[0].laden and back.enemies[0].kind == HereticSim.KNIFE and back.enemies[0].same_as(NetProtocol.enemy_of(h, 500)), "there and back")
	check(not back.enemies[0].same_as(NetProtocol.decode_enemies(bare).enemies[0]), "without it it is another record")
	h.flees = true
	check_eq(_sent(h)[marks_at], NetProtocol.MARK_TAUNTED, "running with it he has the mark of the taunted")
	for i: int in 128:
		var other: PackedByteArray = bytes.duplicate()
		other[kind_at] = 0x80 | i
		check(NetProtocol.decode_enemies(other).ok == (i == HereticSim.KINDS.find(HereticSim.KNIFE)), "a load on kind %d" % i)
		other[kind_at] = i
		check(NetProtocol.decode_enemies(other).ok == (i & 0x3F < HereticSim.KINDS.size()), "kind %d without one" % i)
	bytes[marks_at] = NetProtocol.MARK_ELITE
	check(not NetProtocol.decode_enemies(bytes).ok, "a load on an elite")
	h.state = HereticSim.State.DEAD
	h.hp = 0
	var fell: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_sent(h))
	check(fell.ok and not fell.enemies[0].laden and not fell.enemies[0].taunted, "dead he has none, nor the mark")
	var dead: PackedByteArray = _sent(h)
	dead[kind_at] = 0x80
	check(not NetProtocol.decode_enemies(dead).ok, "a load on a dead one")


## A talent that holds one is its bit 5: of any kind, beside the load and the shrine, on a stunned one only; any other refuses the batch.
func _check_held(kind_at: int, marks_at: int) -> void:
	for i: int in HereticSim.KINDS.size():
		var h: HereticSim = HereticSim.new()
		h.make(HereticSim.KINDS[i], false)
		h.hp = 1
		h.stun_ticks = 9
		var bare: PackedByteArray = _sent(h)
		h.by_talent = true
		var bytes: PackedByteArray = _sent(h)
		var back: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
		check(bytes.size() == bare.size() and bytes[kind_at] == 0x20 | i and bytes[marks_at] == NetProtocol.MARK_STUNNED and back.ok and back.enemies[0].held
			and back.enemies[0].kind == HereticSim.KINDS[i] and back.enemies[0].same_as(NetProtocol.enemy_of(h, 500)), "a %s held by a talent, there and back" % HereticSim.KINDS[i])
		check(not back.enemies[0].same_as(NetProtocol.decode_enemies(bare).enemies[0]), "stunned by a skill it is another record")
		h.stun_ticks = 0
		check_eq(_sent(h)[kind_at], i, "over: no more of it, though it is not forgotten there")
		bytes[marks_at] = 0
		check(not NetProtocol.decode_enemies(bytes).ok, "held, and not stunned: refused")
		h.stun_ticks = 9
		h.keeper = true
		var both: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(_sent(h))
		check(both.ok and both.enemies[0].held and both.enemies[0].keeper, "a shrine's keeper too")
		h.state = HereticSim.State.DEAD
		h.hp = 0
		check(NetProtocol.decode_enemies(_sent(h)).ok and _sent(h)[kind_at] == i, "dead: nor that")


## A shrine's keeper is its bit 6: up, no elite, without a load, not in the second dungeon, which has none; any other refuses the batch.
func _check_keeper(kind_at: int, marks_at: int) -> void:
	for i: int in HereticSim.KINDS.size():
		var h: HereticSim = HereticSim.new()
		h.make(HereticSim.KINDS[i], false)
		h.hp = 1
		h.keeper = true
		var bytes: PackedByteArray = _sent(h)
		var back: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(bytes)
		check(bytes[kind_at] == 0x40 | i and back.ok and back.enemies[0].keeper and not back.enemies[0].laden and back.enemies[0].kind == HereticSim.KINDS[i] \
			and back.enemies[0].same_as(NetProtocol.enemy_of(h, 500)), "a %s keeps a shrine, there and back" % HereticSim.KINDS[i])
		h.keeper = false
		check(not back.enemies[0].same_as(NetProtocol.enemy_of(h, 500)), "without one it is another record")
		h.keeper = true
		check(NetProtocol.decode_enemies(_sent(h, Config.MAP_DUNGEON)).ok and not NetProtocol.decode_enemies(_sent(h, Config.MAP_DUNGEON2)).ok, "one keeps the first dungeon's, nobody one farther down")
		var elite: PackedByteArray = bytes.duplicate()
		elite[marks_at] = NetProtocol.MARK_ELITE
		check(not NetProtocol.decode_enemies(elite).ok, "no elite keeps one")
		h.state = HereticSim.State.DEAD
		h.hp = 0
		var fell: PackedByteArray = _sent(h)
		check(NetProtocol.decode_enemies(fell).ok and fell[kind_at] == i, "nor who is dead")
		fell[kind_at] = 0x40 | i
		check(not NetProtocol.decode_enemies(fell).ok, "and a batch that says so is refused")


## Heretic `h` alone in a batch at tick 500.
static func _sent(h: HereticSim, map: int = Config.MAP_SURFACE) -> PackedByteArray:
	return NetProtocol.encode_enemies(500, map, 0, [NetProtocol.enemy_of(h, 500)] as Array[NetProtocol.EnemyState])


static func _one_enemy_ok(e: NetProtocol.EnemyState) -> bool:
	return NetProtocol.decode_enemies(NetProtocol.encode_enemies(1, Config.MAP_SURFACE, 0, [e] as Array[NetProtocol.EnemyState])).ok


func _check_shot_codec() -> void:
	var events: Array[NetProtocol.ShotEvent] = []
	var s: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	s.kind = NetProtocol.ShotEvent.Kind.SPAWN
	s.id = 4000000001
	s.item = &"bow"
	s.owner = 3
	s.aim = 200
	s.tick = 123456
	s.pos = Vector2(512.37, 300.000366)
	events.append(s)
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.END
	e.id = 4000000001
	e.tick = 123470
	e.pos = Vector2(600.5, 280.25)
	e.why = NetProtocol.SHOT_STOPS.find("heretic")
	events.append(e)
	var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, events)
	check_eq(bytes.size(), 2 + NetProtocol.SHOT_SPAWN_SIZE + NetProtocol.SHOT_END_SIZE, "shot events = 2 B + 20 B let go + 18 B stopped")
	var back: NetProtocol.ShotEvents = NetProtocol.decode_shots(bytes)
	check(back.ok and back.map == Config.MAP_DUNGEON and back.events.size() == 2 and back.events[0].same_as(s)
		and back.events[1].same_as(e), "shot events round trip exactly")
	var cases: Dictionary[String, PackedByteArray] = {}
	var c: PackedByteArray = bytes.duplicate()
	c[0] = Config.MAP_COUNT
	cases["unknown map"] = c
	c = bytes.duplicate()
	c[2] = 2
	cases["unknown kind"] = c
	for item: int in [ItemDB.index_of(&"sword"), ItemDB.count()] as Array[int]:
		c = bytes.duplicate()
		c[2 + 5] = item
		var rest: NetProtocol.ShotEvents = NetProtocol.decode_shots(c)
		check(rest.ok and rest.strange == 1 and rest.events.size() == 1 and rest.events[0].same_as(e), "item %d shoots nothing: that event alone is left out" % item)
	c = bytes.duplicate()
	c[bytes.size() - 1] = NetProtocol.SHOT_STOPS.size()
	cases["unknown stop reason"] = c
	c = bytes.duplicate()
	c.encode_float(2 + 11, NAN)
	cases["a NaN position"] = c
	c = bytes.duplicate()
	c.append(0)
	cases["trailing byte"] = c
	for label: String in cases:
		check(not NetProtocol.decode_shots(cases[label]).ok, "shot events refused: %s" % label)
	var short_ok: int = 0
	for n: int in bytes.size():
		if NetProtocol.decode_shots(bytes.slice(0, n)).ok:
			short_ok += 1
	check_eq(short_ok, 0, "every truncated shot message is refused")


static func _foe(kind: int, sub: int = 0, why: int = 0) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = kind
	e.id = 4000000007 if kind != NetProtocol.ShotEvent.Kind.ASH_SHRINE else 0
	e.tick = 3000000001
	e.sub = sub
	e.why = why
	if kind != NetProtocol.ShotEvent.Kind.GROUND_END and kind != NetProtocol.ShotEvent.Kind.ASH_SHRINE:
		e.pos = Vector2(512.37, 300.000366)
	return e


## 2-4a (v18): one of each of the heretics' events, of every sub and why.
static func _foe_samples() -> Array[NetProtocol.ShotEvent]:
	var out: Array[NetProtocol.ShotEvent] = []
	for sub: int in NetProtocol.FoeShot.size():
		var bolt: NetProtocol.ShotEvent = _foe(EV.FOE_BOLT, sub)
		bolt.angle = NetProtocol.wire_angle(40000 + sub)
		out.append(bolt)
	for why: int in NetProtocol.FOE_BOLT_STOPS.size():
		var end: NetProtocol.ShotEvent = _foe(EV.FOE_BOLT_END, 0, why)
		if NetProtocol.FOE_BOLT_STOPS[why] == "struck":
			end.owner = Config.MAX_PLAYERS - 1  # whose swing it was
		out.append(end)
	var bomb: NetProtocol.ShotEvent = _foe(EV.FOE_BOMB)
	bomb.target = bomb.pos + Vector2(0.0, Config.THROW_RANGE_PX)
	out.append(bomb)
	for why: int in NetProtocol.FOE_BOMB_STOPS.size():
		out.append(_foe(EV.FOE_BOMB_END, 0, why))
	for sub: int in NetProtocol.Ground.size():
		var ground: NetProtocol.ShotEvent = _foe(EV.GROUND, sub)
		ground.radius = 20.0
		ground.ticks = NetProtocol.GROUND_TICKS_MAX if sub == 0 else 1
		out.append(ground)
	out.append(_foe(EV.GROUND_END))
	var shrine: NetProtocol.ShotEvent = _foe(EV.ASH_SHRINE)
	shrine.cell = Vector2i(127, 95)
	shrine.hp = Config.ASH_SHRINE_HP
	out.append(shrine)
	return out


func _foe_ok(e: NetProtocol.ShotEvent, map: int = Config.MAP_SURFACE) -> bool:
	return NetProtocol.decode_shots(NetProtocol.encode_shots(map, [e] as Array[NetProtocol.ShotEvent])).ok


func _check_foe_events_codec() -> void:
	check(EV.FOE_BOLT == 16 and EV.ASH_SHRINE == 22 and EV.RISE == 23 and EV.CAST == 24 and EV.NEAR_MISS == 26 and EV.FIGHT == 27 and EV.NOTE == 28 and EV.size() == 29,
		"the heretics' events are 16 to 22 (2-4c: the saint's RISE 23 after them, then the choice skills' two, a near miss, a fight won and a word)")
	check(NetProtocol.FOE_EVENT_NAMES.size() == 7 and NetProtocol.FOE_EVENT_SIZES.size() == 7, "a name and a size for each")
	var all: Array[NetProtocol.ShotEvent] = _foe_samples()
	var want: int = 2
	for e: NetProtocol.ShotEvent in all:
		var one: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, [e] as Array[NetProtocol.ShotEvent])
		var size: int = NetProtocol.FOE_EVENT_SIZES[e.kind - EV.FOE_BOLT]
		want += size
		check_eq(one.size(), 2 + size, "%s: its bytes" % e.foe_name())
		var back: NetProtocol.ShotEvents = NetProtocol.decode_shots(one)
		check(back.ok and back.events.size() == 1 and back.events[0].same_as(e), "%s: round trip" % e.foe_name())
		var short_ok: int = 0
		for n: int in one.size():
			if NetProtocol.decode_shots(one.slice(0, n)).ok:
				short_ok += 1
		check_eq(short_ok, 0, "%s: cut anywhere it is refused" % e.foe_name())
	var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, all)
	var b: NetProtocol.ShotEvents = NetProtocol.decode_shots(bytes)
	check(b.ok and b.events.size() == all.size() and bytes.size() == want, "all of them in one message")
	for i: int in b.events.size():
		check(b.events[i].same_as(all[i]), "%s: in the message" % all[i].foe_name())
	bytes.append(0)
	check(not NetProtocol.decode_shots(bytes).ok, "a trailing byte is refused")
	bytes = NetProtocol.encode_shots(Config.MAP_SURFACE, [_foe(EV.GROUND_END)] as Array[NetProtocol.ShotEvent])
	bytes[2] = EV.size()
	check(not NetProtocol.decode_shots(bytes).ok, "an unknown kind (%d) is refused" % EV.size())
	# Out of range.
	check(not _foe_ok(_foe(EV.FOE_BOLT, NetProtocol.FoeShot.size())), "a shot that is neither a bolt nor a spit is refused")
	check(not _foe_ok(_foe(EV.FOE_BOLT_END, 0, NetProtocol.FOE_BOLT_STOPS.size())), "an unknown end of a bolt is refused")
	check(not _foe_ok(_foe(EV.FOE_BOMB_END, 0, NetProtocol.FOE_BOMB_STOPS.size())), "an unknown end of a bottle is refused")
	for kind: int in [EV.FOE_BOLT, EV.FOE_BOLT_END, EV.FOE_BOMB, EV.FOE_BOMB_END, EV.GROUND]:
		var nan: NetProtocol.ShotEvent = _foe(kind)
		nan.radius = 20.0
		nan.ticks = 60
		nan.target = nan.pos
		check(_foe_ok(nan), "%s: passes" % nan.foe_name())
		nan.pos.y = NAN
		check(not _foe_ok(nan), "%s: a NaN position is refused" % nan.foe_name())
	var bomb: NetProtocol.ShotEvent = _foe(EV.FOE_BOMB)
	bomb.target = Vector2(INF, 0.0)
	check(not _foe_ok(bomb), "a bottle thrown at infinity is refused")
	bomb.target = bomb.pos + Vector2(Config.THROW_RANGE_PX + NetProtocol.FLASK_RANGE_SLACK_PX + 1.0, 0.0)
	check(not _foe_ok(bomb), "a bottle thrown past the reach is refused")
	for row: Array in [[0.0, 60, 0], [20.0, 0, 0], [20.0, NetProtocol.GROUND_TICKS_MAX + 1, 0], [20.0, 60, NetProtocol.Ground.size()]]:
		var ground_sub: int = row[2]
		var ground: NetProtocol.ShotEvent = _foe(EV.GROUND, ground_sub)
		ground.radius = row[0]
		ground.ticks = row[1]
		check(not _foe_ok(ground), "a ground of radius %s, %s ticks, sub %s is refused" % row)
	var shrine: NetProtocol.ShotEvent = _foe(EV.ASH_SHRINE)
	shrine.hp = 1
	check(_foe_ok(shrine) and not _foe_ok(shrine, Config.MAP_DUNGEON), "a small shrine only on the surface")
	for hp: int in [0, Config.ASH_SHRINE_HP + 1]:
		shrine.hp = hp
		check(not _foe_ok(shrine), "a small shrine of %d HP is refused" % hp)
	# Every ground the game can make fits.
	for k: StringName in HereticSim.KINDS:
		for key: String in ["fire_ticks", "pool_ticks"]:
			check(HereticSim.kind_num(k, key) <= NetProtocol.GROUND_TICKS_MAX, "%s: its %s fit" % [k, key])
	check(Config.ASH_SHRINE_HP <= 255, "a small shrine's HP fits its byte")


## 2-4a: what the makers promise about ticks (NetProtocol "Tick = ..."), on an arena stepped as a host steps it: after host tick t a thing made
## on tick T has taken t - T + 1 steps; a ground of n ticks is gone after tick T + n - 1, a fire and a pool alike.
func _check_foe_event_ticks() -> void:
	var d: WorldData = CombatTest.open_world(Vector2i(40, 20))
	var a: Arena = KindsTest.kind_arena(d)
	var none: Array[Player] = []
	var at: Vector2 = CombatTest.feet(Vector2i(10, 10))
	var h: HereticSim = a.spawn_heretic(at, HereticSim.CROSSBOW)
	var thrower: HereticSim = a.spawn_heretic(at, HereticSim.FIREBOMB)
	const MADE: int = 5000
	a.now = MADE
	var shot: BossFight.Bolt = a._bolt_of(h, Vector2.RIGHT.rotated(0.2))
	a.bolts.append(shot)
	a._throw_bomb(thrower, at + Vector2(64.0, 0.0))
	a.add_pool(at + Vector2(0.0, 48.0), 20.0, 30, 10, 1)
	var bomb: Arena.Flask = a.bombs[0]
	var bolt_at: NetProtocol.ShotEvent = NetProtocol.foe_bolt_of(shot, NetProtocol.FoeShot.BOLT)
	var bomb_at: NetProtocol.ShotEvent = NetProtocol.foe_bomb_of(bomb)
	var pool_at: NetProtocol.ShotEvent = NetProtocol.ground_of(a.pools[0], NetProtocol.Ground.POOL)
	check(bolt_at.tick == MADE and bomb_at.tick == MADE and pool_at.tick == MADE and pool_at.ticks == 30, "made on tick %d" % MADE)
	check(_foe_ok(bolt_at) and _foe_ok(bomb_at) and _foe_ok(pool_at), "what an arena makes passes the decoder")
	var fire_at: NetProtocol.ShotEvent = null
	var fire_gone: int = -1
	var pool_gone: int = -1
	var straight: bool = true
	var walk: Vector2 = bomb_at.pos
	var lobbed: bool = true
	for t: int in range(MADE, MADE + 600):
		a.now = t
		a.step(none)
		if not shot.done:
			var steps: int = t - bolt_at.tick + 1
			straight = straight and shot.pos.distance_to(bolt_at.pos + Vector2.from_angle(bolt_at.angle) * shot.speed / Config.NET_TICK_RATE * steps) < 0.1
		if fire_at == null:
			var points: PackedVector2Array = Arena.flask_points(walk, bomb_at.target)
			if not points.is_empty():
				walk = points[points.size() - 1]
			lobbed = lobbed and walk.distance_to(bomb.pos) < 0.1
		if not a.fires.is_empty() and fire_at == null:
			fire_at = NetProtocol.ground_of(a.fires[0], NetProtocol.Ground.FIRE)
			var end: NetProtocol.ShotEvent = NetProtocol.foe_bomb_end_of(bomb, t, false)
			check(fire_at.tick == t and end.tick == t and _foe_ok(fire_at) and _foe_ok(end) and NetProtocol.FOE_BOMB_STOPS[end.why] == "burst",
				"the bottle breaks and the ground burns on one tick")
		if pool_gone < 0 and a.pools.is_empty():
			pool_gone = t
		if fire_at != null and fire_gone < 0 and a.fires.is_empty():
			fire_gone = t
	check(straight, "a bolt after tick t: t - tick + 1 steps from its start")
	check(lobbed, "a bottle the same, along Arena.flask_points")
	check_eq(pool_gone, pool_at.tick + pool_at.ticks - 1, "a pool is gone after tick + ticks - 1")
	if check(fire_at != null, "the bottle burst"):
		check_eq(fire_gone, fire_at.tick + fire_at.ticks - 1, "a fire is gone after tick + ticks - 1")
	check(shot.done and NetProtocol.FOE_BOLT_STOPS.has(shot.stopped_by), "the bolt ended for a reason the wire knows (%s)" % shot.stopped_by)
	shot.stopped_by = ""
	check_eq(NetProtocol.FOE_BOLT_STOPS[NetProtocol.foe_bolt_end_of(shot, 1).why], "gone", "one taken away is gone")


## 2-4a: the look byte and the style message: every preset pair, what is no look, and that no bad style is more than the drawn colours.
func _check_look_codec() -> void:
	check(BodyColors.HAIR_PRESETS.size() <= 16 and BodyColors.OUTFIT_PRESETS.size() <= 16, "the presets fit four bits each")
	var kept: bool = true
	for hair: int in BodyColors.HAIR_PRESETS.size():
		for outfit: int in BodyColors.OUTFIT_PRESETS.size():
			var look: int = NetProtocol.look_code(hair, outfit)
			var back: int = NetProtocol.decode_style(NetProtocol.encode_style(look))
			kept = kept and back == look and NetProtocol.look_hair(back) == hair and NetProtocol.look_outfit(back) == outfit
	check(kept, "every look round trips")
	check_eq(NetProtocol.look_code(0, 0), 0, "0 = the drawn colours")
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 1]), PackedByteArray([BodyColors.HAIR_PRESETS.size()]),
			PackedByteArray([BodyColors.OUTFIT_PRESETS.size() << 4]), PackedByteArray([255])]:
		check_eq(NetProtocol.decode_style(bad), 0, "style %s: the drawn colours" % str(bad))


func _welcome_sample() -> NetProtocol.Welcome:
	var w: NetProtocol.Welcome = NetProtocol.Welcome.new()
	w.slot = 3
	w.max_players = 4
	w.tick = 77
	w.bots_started = true
	w.edit_position = 2
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(SurfaceGen.generate(Config.DEFAULT_SEED))
	w.raw_size = packed.raw_size
	w.packed_size = packed.bytes.size()
	w.chunk_count = packed.chunk_count()
	w.packed_md5 = packed.packed_md5
	w.world_md5 = packed.world_md5
	w.generator_md5 = "00112233445566778899aabbccddeeff".hex_decode()
	for slot: int in [0, 3]:
		var info: NetProtocol.PlayerInfo = NetProtocol.PlayerInfo.new()
		info.class_index = slot % 5
		info.state.slot = slot
		info.state.pos = Vector2(100.25 * slot, 7.5)
		w.players.append(info)
	return w


func _check_welcome_codec() -> void:
	var w: NetProtocol.Welcome = _welcome_sample()
	var bytes: PackedByteArray = NetProtocol.encode_welcome(w)
	check_eq(bytes.size(), 75 + 1 + 2 * NetProtocol.INFO_SIZE, "welcome = 75 B + players (format-29: the dungeons' generator after the generator md5, then the flags)")
	check_eq([NetProtocol.WELCOME_FIXED, NetProtocol.WELCOME_DUNGEON_GEN_AT, NetProtocol.WELCOME_FLAGS_AT, WorldSave.DUNGEON_GEN], [75, 73, 74, 0],
		"its fixed part, where the generator's number and the flags are, this game's number")
	var back: NetProtocol.Welcome = NetProtocol.decode_welcome(bytes)
	check(back.ok, "welcome decodes")
	# format-29: the dungeons' generator (the world file's DGEN). This game's number is taken; any other refuses the welcome, as the file is refused.
	check(back.dungeon_gen == WorldSave.DUNGEON_GEN and bytes[NetProtocol.WELCOME_DUNGEON_GEN_AT] == WorldSave.DUNGEON_GEN and bytes[72] == 0xff,
		"the welcome names this game's generator, in the byte after the generator md5's last")
	for gen: int in [1, 2, 0x80, 255]:
		var other: PackedByteArray = bytes.duplicate()
		other[NetProtocol.WELCOME_DUNGEON_GEN_AT] = gen
		var other_read: NetProtocol.Welcome = NetProtocol.decode_welcome(other)
		check(not other_read.ok and other_read.dungeon_gen == gen, "format-29: a welcome naming generator %d, which this game has not, is refused" % gen)
		w.dungeon_gen = gen
		check_eq(NetProtocol.encode_welcome(w), other, "(a welcome made with generator %d: that byte and no other)" % gen)
	w.dungeon_gen = WorldSave.DUNGEON_GEN
	check_eq(NetProtocol.encode_welcome(w), bytes, "(and with this game's again: the first bytes)")
	# the choice skills' flag: off it is a 0, on that byte and no other, and a flag this build has not refuses the welcome
	check(not back.choice_on and bytes[NetProtocol.WELCOME_FLAGS_AT] == 0, "the choice skills do not play: no flag")
	w.choice_on = true
	var flagged: PackedByteArray = bytes.duplicate()
	flagged[NetProtocol.WELCOME_FLAGS_AT] = NetProtocol.WELCOME_FLAG_CHOICE
	check(NetProtocol.encode_welcome(w) == flagged and NetProtocol.decode_welcome(flagged).ok and NetProtocol.decode_welcome(flagged).choice_on, "they play: its flag")
	w.choice_on = false
	check(not back.turned, "and the ground lies as it is")
	w.turned = true
	flagged[NetProtocol.WELCOME_FLAGS_AT] = NetProtocol.WELCOME_FLAG_TURNED
	check(NetProtocol.encode_welcome(w) == flagged and NetProtocol.decode_welcome(flagged).ok and NetProtocol.decode_welcome(flagged).turned
		and not NetProtocol.decode_welcome(flagged).choice_on, "turned under the camera: its flag")
	w.turned = false
	for flag: int in [4, 5, 0x80]:
		flagged[NetProtocol.WELCOME_FLAGS_AT] = flag
		check(not NetProtocol.decode_welcome(flagged).ok, "flags of %d: refused" % flag)
	check(back.slot == 3 and back.max_players == 4 and back.tick == 77 and back.bots_started and back.edit_position == 2,
		"welcome fields")
	check(back.raw_size == w.raw_size and back.packed_size == w.packed_size and back.chunk_count == w.chunk_count
		and back.packed_md5 == w.packed_md5 and back.world_md5 == w.world_md5, "welcome snapshot fields")
	check(back.generator_md5.hex_encode() == "00112233445566778899aabbccddeeff", "welcome diagnostic field (generator md5)")
	check(back.players.size() == 2 and back.players[1].state.same_as(w.players[1].state), "welcome players")
	var all_short_fail: bool = true
	for n: int in bytes.size():
		if NetProtocol.decode_welcome(bytes.slice(0, n)).ok:
			all_short_fail = false
	check(all_short_fail, "every truncation of a welcome is rejected (%d lengths)" % bytes.size())
	var longer: PackedByteArray = bytes.duplicate()
	longer.append(0)
	check(not NetProtocol.decode_welcome(longer).ok, "a welcome with trailing bytes is rejected")
	var chunks: int = w.chunk_count
	w.chunk_count = 0
	check(not NetProtocol.decode_welcome(NetProtocol.encode_welcome(w)).ok, "no chunks")
	w.chunk_count = w.packed_size + 1
	check(not NetProtocol.decode_welcome(NetProtocol.encode_welcome(w)).ok, "more chunks than packed bytes")
	w.chunk_count = chunks
	w.packed_size = 0
	check(not NetProtocol.decode_welcome(NetProtocol.encode_welcome(w)).ok, "an empty snapshot")


## Random bytes into every decoder: never an engine error (the runner would fail the file), almost
## never accepted.
func _check_garbage() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261022
	var accepted: int = 0
	var worlds: int = 0
	var unpack_refusals: int = 0
	for i: int in 2000:
		var n: int = rng.randi_range(0, 80)
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(n)
		for j: int in n:
			bytes[j] = rng.randi_range(0, 255)
		if NetProtocol.decode_inputs(bytes).ok:
			accepted += 1
		NetProtocol.decode_states(bytes)
		NetProtocol.decode_welcome(bytes)
		NetProtocol.decode_info(bytes)
		NetProtocol.decode_hello(bytes)
		NetProtocol.decode_refusal(bytes)
		NetProtocol.decode_inventory(bytes)
		NetProtocol.decode_sign(bytes)  # v21
		NetProtocol.decode_roster(bytes)
		NetProtocol.decode_stash(bytes)
		EditLog.decode_one(bytes)
		if WorldSnapshot.decode_raw(bytes) != null:
			worlds += 1
		if WorldSnapshot.unpack(bytes, WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * rng.randi_range(1, 16)) != null:
			worlds += 1
		# As a one-chunk snapshot whose welcome matches its size and md5 (as a broken host would send):
		# the joiner must get past those checks and refuse the bytes when it unpacks them.
		var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
		var chunk: PackedByteArray = PackedByteArray([0, 0, 0, 0])  # chunk index 0, then the random bytes
		chunk.append_array(bytes)
		if rx.add(chunk):
			var raw_size: int = WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * rng.randi_range(1, 16)
			var w: WorldData = rx.finish(1, rx.bytes.size(), WorldSnapshot.md5(rx.bytes), raw_size, PackedByteArray())
			if w != null or rx.error.begins_with("world hash"):
				worlds += 1  # unpacked and decoded into a world (only the world hash stopped it)
			elif rx.error.begins_with("cannot unpack"):
				unpack_refusals += 1
	check(accepted < 20, "random bytes almost never pass as input packets (%d of 2000)" % accepted)
	check_eq(worlds, 0, "random bytes never pass as a world")
	check(unpack_refusals > 1500, "random chunks reach the unpacking step and are refused there (%d)" % unpack_refusals)


# --- host side -----------------------------------------------------------------------------------

func _check_roster() -> void:
	check_eq(Config.MAX_PLAYERS, 9, "● 9 players")
	check(Config.SPAWN_SLOTS.size() >= Config.MAX_PLAYERS, "a spawn slot for every player")
	var r: Roster = Roster.new(Config.MAX_PLAYERS, true)  # M13b: nine players need duplicate classes (the test flag)
	check_eq(r.max_players, 9, "default cap = Config.MAX_PLAYERS")
	check(r.allow_duplicates and not r.unique_classes(), "the 9-player structure: duplicates allowed by the test flag")
	check_eq(r.admit(1, "paladin"), 0, "host gets slot 0")
	for i: int in 8:
		check_eq(r.admit(100 + i, Config.CLASSES[i % Config.CLASSES.size()]), i + 1, "client %d gets slot %d" % [i, i + 1])
	check(r.is_full() and r.count() == 9, "nine players = full")
	check_eq(r.refusal_for("miner"), NetProtocol.Refusal.FULL, "a tenth player is refused as full")
	check_eq(r.admit(200, "miner"), -1, "a tenth player gets no slot")
	check_eq(r.count(), 9, "still nine")
	check_eq(r.release(103), 4, "leaving frees slot 4")
	check_eq(r.release(103), -1, "leaving twice frees nothing")
	check_eq(r.admit(201, "archer"), 4, "the next joiner reuses slot 4 (lowest free)")
	check_eq(r.peer_at(4), 201, "slot 4 -> new peer")
	check_eq(r.admit(201, "archer"), -1, "a peer cannot join twice")
	r.release(100)
	r.release(105)
	check_eq(r.admit(202, "cleric"), 1, "lowest free slot first (1 before 6)")
	check_eq(r.admit(203, "cleric"), 6, "then 6")
	var slots: Array[int] = []
	for peer: int in r.peers():
		slots.append(r.slot_of(peer))
	check_eq(slots, [0, 1, 2, 3, 4, 5, 6, 7, 8] as Array[int], "peers() by slot, all slots used once")
	check_eq(Roster.new(20).max_players, 9, "a cap above 9 is clamped to 9")
	check_eq(Roster.new(0).max_players, 1, "a cap below 1 is clamped to 1")
	var small: Roster = Roster.new(2)
	small.admit(1, "paladin")
	check_eq(small.refusal_for("wizard"), NetProtocol.Refusal.CLASS, "an unknown class is refused (wizard is not a slice class)")
	check(Config.NET_UNIQUE_CLASSES and small.unique_classes() and not small.allow_duplicates, "● R54: one player per class by default")
	check_eq(small.refusal_for("paladin"), NetProtocol.Refusal.CLASS_TAKEN, "the host's own class is taken")
	check_eq(small.admit(2, "paladin"), -1, "same class twice is refused")
	check_eq(small.taken_classes(), PackedStringArray(["paladin"]), "the classes taken")
	check_eq(small.refusal_for("miner"), NetProtocol.Refusal.NONE, "another class may join")
	check_eq(small.admit(2, "miner"), 1, "it does")
	check_eq(small.refusal_for("archer"), NetProtocol.Refusal.FULL, "a small test cap refuses like the real one (full before taken)")
	check_eq(small.refusal_for("miner"), NetProtocol.Refusal.FULL, "full is said first even for a taken class")
	# M13b (● R54): the rule with room left: every class once, a sixth player of any class is refused as taken, a leaver frees its class.
	var rule: Roster = Roster.new()
	for i: int in Config.CLASSES.size():
		check_eq(rule.admit(10 + i, Config.CLASSES[i]), i, "class %s joins" % Config.CLASSES[i])
	for c: String in Config.CLASSES:
		check_eq(rule.refusal_for(c), NetProtocol.Refusal.CLASS_TAKEN, "a second %s is refused as taken" % c)
	check_eq(rule.taken_classes(), Config.CLASSES, "every class is taken, in Config.CLASSES order")
	check_eq(rule.release(12), 2, "the third class leaves")
	check_eq(rule.refusal_for(Config.CLASSES[2]), NetProtocol.Refusal.NONE, "its class is free again")
	check(not rule.taken_classes().has(Config.CLASSES[2]), "and not in the taken list")
	check_eq(rule.admit(30, Config.CLASSES[2]), 2, "another player of that class takes it (the slot too)")
	check_eq(rule.admit(31, Config.CLASSES[2]), -1, "and holds it")
	var dup: Roster = Roster.new(Config.MAX_PLAYERS, true)
	dup.admit(1, "paladin")
	check_eq(dup.admit(2, "paladin"), 1, "--test-duplicate-classes: two paladins")


func _packet(first: int, dirs: Array[Vector2i]) -> NetProtocol.InputPacket:
	var frames: Array[NetProtocol.InputFrame] = []
	for i: int in dirs.size():
		frames.append(NetProtocol.InputFrame.new(first + i, dirs[i]))
	return NetProtocol.decode_inputs(NetProtocol.encode_inputs(frames))


func _check_input_gate() -> void:
	var g: InputGate = InputGate.new()
	var right: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 0)]
	g.receive(_packet(1, right))
	g.receive(_packet(1, right))  # the same frames again (the client repeats unacknowledged ones)
	check_eq(g.duplicates, 2, "repeated frames are ignored")
	check_eq(g.take().size(), 1, "one frame per tick while the queue is short (smooth)")
	check_eq(g.take().size(), 1, "and the next")
	check_eq(g.take().size(), 0, "nothing left")
	check_eq(g.last_seq, 2, "ack = last handled frame")
	# Falling behind: more than NET_INPUT_JITTER_FRAMES waiting -> catch up in one tick.
	var many: Array[Vector2i] = []
	for i: int in 10:
		many.append(Vector2i(0, 1))
	g.receive(_packet(3, many))
	check_eq(Config.NET_INPUT_CATCH_UP_FRAMES, 4, "catch-up: at most 4 frames per tick")
	check_eq(g.take().size(), Config.NET_INPUT_CATCH_UP_FRAMES, "catches up, at most NET_INPUT_CATCH_UP_FRAMES in a tick")
	check_eq(g.take().size(), 10 - Config.NET_INPUT_CATCH_UP_FRAMES - Config.NET_INPUT_JITTER_FRAMES,
		"then down to the jitter buffer")
	check_eq(g.waiting.size(), Config.NET_INPUT_JITTER_FRAMES, "%d frames stay as the jitter buffer" %
		Config.NET_INPUT_JITTER_FRAMES)
	# Rate limit: a client sending far more frames than ticks.
	var r: InputGate = InputGate.new()
	var applied: int = 0
	var seq: int = 1
	for t: int in 120:
		var burst: Array[Vector2i] = []
		for i: int in 8:
			burst.append(Vector2i(1, 1))
		r.receive(_packet(seq, burst))
		seq += 8
		applied += r.take().size()
	check(applied <= 120 + Config.NET_INPUT_BURST, "rate limit: %d frames in 120 ticks (<= ticks + burst %d)" % [
		applied, 120 + Config.NET_INPUT_BURST])
	check(r.rate_limited_ticks > 0 and r.overflow > 0, "rate limiting and the queue bound kicked in (%d, %d)" % [
		r.rate_limited_ticks, r.overflow])
	# Real time is the limit, not the number of take() calls: catch-up ticks with no time between them
	# give no tokens, and a long gap gives at most MAX_REFILL_TICKS.
	var z: InputGate = InputGate.new()
	var zapplied: int = 0
	seq = 1
	for t: int in 60:
		var burst: Array[Vector2i] = []
		for i: int in 8:
			burst.append(Vector2i(1, 0))
		z.receive(_packet(seq, burst))
		seq += 8
		for k: int in 4:
			zapplied += z.take(0.25).size()  # four takes in one tick of real time
	check(zapplied <= 60 + Config.NET_INPUT_BURST, "takes without real time give no extra frames (%d in 60 ticks)" % zapplied)
	var idle: InputGate = InputGate.new()
	idle.tokens = 0.0
	idle.take(1000.0)
	check_eq(idle.tokens, float(Config.NET_INPUT_BURST), "a long gap with nothing waiting saves at most the burst")
	check_eq(idle.hitch_credit, float(InputGate.MAX_REFILL_TICKS - Config.NET_INPUT_BURST),
		"what the cap cut off of that one refill is held as hitch credit")
	for i: int in roundi(InputGate.HITCH_CREDIT_TICKS) - 1:
		idle.take(1.0)
	check_eq(idle.hitch_credit, float(InputGate.MAX_REFILL_TICKS - Config.NET_INPUT_BURST), "it lasts while steady ticks pass")
	idle.take(1.0)
	check_eq(idle.hitch_credit, 0.0, "and is gone after HITCH_CREDIT_TICKS of real time")
	# A host at 30 fps (two physics ticks a frame: elapsed 2, then 0) never lets an idle client save
	# more than one tick of credit: a newer hitch replaces the credit, it does not add up.
	var slow: InputGate = InputGate.new()
	var most_credit: float = 0.0
	for t: int in 600:
		slow.take(2.0 if t % 2 == 0 else 0.0)
		most_credit = maxf(most_credit, slow.hitch_credit)
	check(most_credit <= 1.0 and slow.tokens <= float(Config.NET_INPUT_BURST),
		"a host at 30 fps: an idle client's credit stays <= 1 tick (%.1f), tokens at the burst" % most_credit)
	# The clock the session feeds take() with (InputGate.ticks_between on Time.get_ticks_usec()).
	check(absf(InputGate.ticks_between(0, 16667) - 1.0) < 0.001, "a 60 Hz frame is one tick of real time")
	check_eq(InputGate.ticks_between(5000000, 6000000), 60.0, "a second is 60 ticks")
	check_eq(InputGate.ticks_between(42, 42), 0.0, "a catch-up tick at the same moment is none")
	check_eq(InputGate.ticks_between(100, 50), 0.0, "never negative")
	# A cheating client (two frames every tick) against a host fed by that clock at 60 Hz: no faster
	# than real time + the burst, and the refill follows the clock.
	var c: InputGate = InputGate.new()
	var usec: int = 7000000
	var last_usec: int = usec
	var capplied: int = 0
	seq = 1
	for t: int in 600:
		usec += 16667
		c.receive(_packet(seq, [Vector2i(0, 1), Vector2i(0, 1)] as Array[Vector2i]))
		seq += 2
		capplied += c.take(InputGate.ticks_between(last_usec, usec)).size()
		last_usec = usec
	check(capplied <= 600 + Config.NET_INPUT_BURST and capplied >= 600,
		"two frames a tick on a 60 Hz clock: %d applied in 600 ticks (real time + burst %d)" % [capplied,
		600 + Config.NET_INPUT_BURST])
	check(absf(c.refilled - 600.0) < 1.0 and c.takes == 600, "the refill follows the clock (%.2f ticks in 600 takes)" %
		c.refilled)
	# Gaps, bad packets, unknown codes.
	var q: InputGate = InputGate.new()
	q.receive(_packet(5, [Vector2i(1, 0)] as Array[Vector2i]))
	q.take()
	check_eq(q.gaps, 1, "a gap in seq is counted (frames 1..4 never came)")
	q.receive(NetProtocol.decode_inputs(PackedByteArray([1, 2])))
	check_eq(q.bad_packets, 1, "a malformed packet is counted and dropped")
	check_eq(q.last_seq, 5, "a malformed packet changes nothing")


## Host hitch: the host misses a second of ticks (a long frame) while a client walks on, sending at
## real-time pace. Then Godot runs catch-up ticks at once (the first one measures all the lost
## time, the others about none) and polls the network after them, as after every physics step.
## Two cases: the hitch inside a physics tick (the poll that follows it already queued the frames
## sent meanwhile, so they wait before the catch-up ticks) and the hitch anywhere else in the frame
## (rendering, _process, an RPC handler, the OS): the catch-up ticks see an almost empty queue and
## the frames arrive with the poll after them (the order the session test's host stall has). In both
## the queue must drain back to the jitter target, at most NET_INPUT_CATCH_UP_FRAMES per tick,
## never rate limited, every frame once and in order.
func _check_input_gate_hitch() -> void:
	var hitch_ticks: int = 60
	for queued_first: bool in [true, false]:
		var label: String = "hitch inside a physics tick" if queued_first else "hitch outside the physics ticks (polled after them)"
		var r: HitchRun = _hitch_run(hitch_ticks, queued_first)
		check(r.peak >= hitch_ticks - 2, "%s: the hitch really queued the client's frames (%d)" % [label, r.peak])
		check(r.late <= Config.NET_INPUT_JITTER_FRAMES + 2,
			"%s: the queue drains back to the jitter target (at most %d waiting 30 ticks on, target %d)" % [label, r.late,
			Config.NET_INPUT_JITTER_FRAMES])
		check_eq(r.limited, 0, "%s: never rate limited" % label)
		check(r.most_per_tick <= Config.NET_INPUT_CATCH_UP_FRAMES,
			"%s: at most %d frames in one tick (%d)" % [label, Config.NET_INPUT_CATCH_UP_FRAMES, r.most_per_tick])
		check(r.in_order, "%s: every frame applied once, in order" % label)
		note("host hitch %d ticks, %s: queue peak %d frames, 30 ticks later at most %d, %d ticks catching up, credit used %.1f" % [
			hitch_ticks, label, r.peak, r.late, r.catching_up, r.credit_used])
	# A client that stood still through the hitch and then sends a flood: the credit only ever holds
	# real time the host lost, so it can move no further than real time + the burst allow.
	var g: InputGate = InputGate.new()
	g.take(float(hitch_ticks + 1))
	var flood: Array[Vector2i] = []
	for i: int in 8:
		flood.append(Vector2i(1, 0))
	var moved: int = 0
	var fseq: int = 1
	for t: int in 40:
		g.receive(_packet(fseq, flood))
		fseq += 8
		moved += g.take(1.0).size()
	check(moved <= hitch_ticks + 1 + 40 + Config.NET_INPUT_BURST and moved > 40 + Config.NET_INPUT_BURST,
		"an idle client flooding after a hitch: %d frames in 40 ticks, uses the lost time but not more (<= %d + %d)" % [
		moved, hitch_ticks + 1 + 40, Config.NET_INPUT_BURST])


## One run of the hitch model: a client walking from tick 0 (a frame per tick, a packet every 2nd
## tick), the host stuck for `hitch_ticks` from tick 120, then 8 catch-up ticks (Godot's default
## max physics steps per frame). `queued_first`: the stuck packets reach the gate before the
## catch-up ticks instead of after them. Each tick the host takes, then polls (receives).
class HitchRun:
	extends RefCounted
	var peak: int = 0
	var late: int = 0
	var limited: int = 0
	var most_per_tick: int = 0
	var catching_up: int = 0
	var credit_used: float = 0.0
	var in_order: bool = false


func _hitch_run(hitch_ticks: int, queued_first: bool) -> HitchRun:
	var g: InputGate = InputGate.new()
	var inbox: Array[NetProtocol.InputPacket] = []
	var seq: int = 1
	var hitch_from: int = 120
	var catch_up: int = 8
	var late: int = 0
	var most: int = 0
	var catching_up: int = 0
	var walk: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 0)]
	for t: int in 600:
		if t % 2 == 1:
			inbox.append(_packet(seq, walk))
			seq += 2
		if t >= hitch_from and t < hitch_from + hitch_ticks:
			continue  # the host is stuck; the packets wait in its socket
		var elapsed: Array[float] = [1.0]
		if t == hitch_from + hitch_ticks:
			elapsed = [float(hitch_ticks + 1)]
			for i: int in catch_up - 1:
				elapsed.append(0.0)
			if queued_first:
				for p: NetProtocol.InputPacket in inbox:
					g.receive(p)
				inbox.clear()
		for e: float in elapsed:
			var n: int = g.take(e).size()
			most = maxi(most, n)
			if n > 1:
				catching_up += 1
		for p: NetProtocol.InputPacket in inbox:  # the poll after the physics ticks
			g.receive(p)
		inbox.clear()
		if t > hitch_from + hitch_ticks + 30:
			late = maxi(late, g.waiting.size())
	var r: HitchRun = HitchRun.new()
	r.peak = g.waiting_peak
	r.late = late
	r.limited = g.rate_limited_ticks
	r.most_per_tick = most
	r.catching_up = catching_up
	r.credit_used = g.credit_used
	r.in_order = g.gaps == 0 and g.overflow == 0 and g.applied == seq - 1 - g.waiting.size()
	return r


## The host derives a client's facing from the directions alone (Player.apply_input, the rule the
## client's prediction uses): over diagonals, turns and stops both agree frame by frame, and a state
## whose facing differs from the prediction is counted.
func _check_host_facing() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var start: Vector2 = data.altar_center_px() + Vector2(Config.SPAWN_SLOTS[1])
	var client: Prediction = Prediction.new()
	client.setup(data, start, Config.SPAWN_FACING, 0)
	var host: Player = Player.new()
	host.local_input = false
	host.setup(data, "cleric", start, Config.SPAWN_FACING)
	var gate: InputGate = InputGate.new()
	var ways: Array[Vector2i] = [Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
		Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i.ZERO, Vector2i(-1, 1), Vector2i(1, -1), Vector2i(0, 1)]
	var frames: int = 0
	var disagree: int = 0
	var facings: Dictionary[int, bool] = {}
	for i: int in 240:
		var frame: NetProtocol.InputFrame = client.step(ways[(i / 7) % ways.size()])
		if frame == null:
			continue
		gate.receive(NetProtocol.decode_inputs(NetProtocol.encode_inputs([frame] as Array[NetProtocol.InputFrame])))
		for f: NetProtocol.InputFrame in gate.take():
			host.apply_input(f.dir, Config.NET_TICK)
			frames += 1
		facings[host.facing] = true
		if host.facing != client.facing or host.sim_position != client.pos:
			disagree += 1
	check(frames > 200 and facings.size() == 4, "the walk used every facing (%d frames)" % frames)
	check_eq(disagree, 0, "host facing (derived) = client facing (predicted) after every frame")
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	s.pos = host.sim_position
	s.facing = host.facing
	s.ack = gate.last_seq
	client.reconcile(s)
	check_eq(client.facing_corrections, 0, "reconciling with the host's state: no facing correction")
	s.facing = (host.facing + 1) % 4  # a host that turned the player some other way
	client.reconcile(s)
	check_eq(client.facing_corrections, 1, "a state whose facing differs from the prediction is counted")
	host.free()


## Batch while something changes, one reliable keyframe after, then nothing.
func _check_state_broadcast() -> void:
	var b: StateBroadcast = StateBroadcast.new()
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	var states: Array[NetProtocol.PlayerState] = [s]
	var sends: Array[int] = []
	for t: int in range(3, 60, 3):
		if t <= 15:
			s.pos.x += 1.2 * 3  # walking until tick 15
			s.walking = true
			b.note_activity(t)
		else:
			s.walking = false
		sends.append(b.decide(t, states))
	var want: Array[int] = [1, 1, 1, 1, 1, 1, 2]
	for i: int in range(7, sends.size()):
		want.append(0)
	check_eq(sends, want, "batches while moving + the stop, one keyframe, then quiet")
	check(b.batches == 6 and b.keyframes == 1 and b.quiet_violations == 0 and not b.dirty, "broadcast counters")
	check_eq(NetProtocol.decode_states(b.payload).states[0].pos, s.pos, "keyframe carries the last state")
	s.facing = RigData.Dir.NORTH  # a change long after anyone moved: sent, and counted
	check_eq(b.decide(99, states), StateBroadcast.Send.BATCH, "any change is sent")
	check_eq(b.quiet_violations, 1, "a change without activity is a quiet violation")


# --- client side ---------------------------------------------------------------------------------

func _check_prediction_basics() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var start: Vector2 = data.altar_center_px() + Vector2(Config.SPAWN_SLOTS[0]) - Vector2(30, 0)
	var p: Prediction = Prediction.new()
	p.setup(data, start, RigData.Dir.SOUTH, 0)
	check(p.step(Vector2i.ZERO) == null, "standing still records nothing")
	var f: NetProtocol.InputFrame = p.step(Vector2i(1, 0))
	check(f != null and f.seq == 1 and p.facing == RigData.Dir.EAST, "a move records frame 1, facing east")
	check_eq(p.pos, Movement.step(data, start, Vector2i(1, 0), Config.NET_TICK), "moves at once (no round trip)")
	p.step(Vector2i(1, 0))
	var stop: NetProtocol.InputFrame = p.step(Vector2i.ZERO)
	check(stop != null and stop.dir == Vector2i.ZERO and stop.seq == 3, "the first idle tick records the stop")
	check(p.step(Vector2i.ZERO) == null, "later idle ticks record nothing")
	check_eq(p.frames_to_send().size(), 3, "three unacknowledged frames to send")
	# The host handled frame 1 exactly like the client: no error, frames 2-3 replayed.
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	s.pos = Movement.step(data, start, Vector2i(1, 0), Config.NET_TICK)
	s.facing = RigData.Dir.EAST
	s.ack = 1
	var before: Vector2 = p.pos
	check_eq(p.reconcile(s), 0.0, "agreeing host: error 0")
	check_eq(p.pos, before, "replay lands where the prediction was")
	check_eq(p.facing, RigData.Dir.EAST, "replay derives the facing like the host")
	check_eq(p.pending.size(), 2, "acknowledged frame dropped")
	# A host that disagrees (put the player 5 px south): the host wins, the error is measured.
	s.ack = 3
	s.pos = before + Vector2(0, 5)
	check_between(p.reconcile(s), 4.999, 5.001, "a disagreeing host shows as a 5 px error")
	check_eq(p.pos, before + Vector2(0, 5), "the client takes the host's position")
	check_eq(p.corrections, 1, "one correction")
	check_eq(p.facing_corrections, 0, "same facing on both sides")
	s.ack = 2
	check_eq(p.reconcile(s), -1.0, "an older state is ignored")


## Client and host in one loop, linked by queues with a delay and seeded loss both ways (the same
## shape as the session: frames repeated until acked, states every 3rd tick, the host stepping a
## Player with apply_input, which derives the facing). The client's prediction must never disagree
## with the host, in position or facing.
func _check_prediction_over_link() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var start: Vector2 = data.altar_center_px() + Vector2(Config.SPAWN_SLOTS[1])
	for link_case: Array in [[0, 0.0], [5, 0.0], [9, 0.25]]:
		var delay: int = link_case[0]
		var loss: float = link_case[1]
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7 + delay
		var client: Prediction = Prediction.new()
		client.setup(data, start, RigData.Dir.SOUTH, 0)
		var gate: InputGate = InputGate.new()
		var host: Player = Player.new()
		host.local_input = false
		host.setup(data, "archer", start, RigData.Dir.SOUTH)
		var to_host: Array[Array] = []    # [due tick, bytes]
		var to_client: Array[Array] = []
		var script: Array[Vector2i] = []
		for i: int in 400:
			# Walks into the altar footprint and along the map: collisions and slides included.
			script.append([Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, -1), Vector2i.ZERO][(i / 37) % 5])
		for t: int in 600:
			var dir: Vector2i = script[t] if t < script.size() else Vector2i.ZERO
			var frame: NetProtocol.InputFrame = client.step(dir)
			if client.has_unacked() and (t % 2 == 0 or (frame != null and client.pending.size() == 1)):
				if rng.randf() >= loss:
					to_host.append([t + delay, NetProtocol.encode_inputs(client.frames_to_send())])
			while not to_host.is_empty() and _due(to_host) <= t:
				var item: Array = to_host.pop_front()
				var bytes: PackedByteArray = item[1]
				gate.receive(NetProtocol.decode_inputs(bytes))
			for f: NetProtocol.InputFrame in gate.take():
				host.apply_input(f.dir, Config.NET_TICK)
			if t % 3 == 0:
				var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
				s.pos = host.sim_position
				s.facing = host.facing
				s.ack = gate.last_seq
				var batch: PackedByteArray = NetProtocol.encode_states(t, [s] as Array[NetProtocol.PlayerState])
				if rng.randf() >= loss:
					to_client.append([t + delay, batch])
			while not to_client.is_empty() and _due(to_client) <= t:
				var item: Array = to_client.pop_front()
				var bytes: PackedByteArray = item[1]
				client.reconcile(NetProtocol.decode_states(bytes).states[0])
		var label: String = "delay %d ticks, loss %d%%" % [delay, roundi(loss * 100.0)]
		check_eq(client.max_error_px, 0.0, "prediction never disagrees with the host (%s)" % label)
		check_eq(client.facing_corrections, 0, "the host's derived facing never disagrees with the prediction (%s)" % label)
		check_eq(client.pos, host.sim_position, "client and host end on the same float32 position (%s)" % label)
		check_eq(client.facing, host.facing, "and the same facing (%s)" % label)
		check(not client.has_unacked() and gate.gaps == 0, "every frame reached the host (%s)" % label)
		check(client.reconciles > 50 and client.frames > 300, "the case really ran (%d reconciles)" % client.reconciles)
		note("prediction over a %s link: %d frames, %d reconciles, max error %.3f px, %d facing corrections, %d duplicate frames at the host" % [
			label, client.frames, client.reconciles, client.max_error_px, client.facing_corrections, gate.duplicates])
		host.free()


static func _due(queue: Array[Array]) -> int:
	var due: int = queue[0][0]
	return due


func _check_interpolation() -> void:
	var it: Interpolation = Interpolation.new()
	check(it.sample(5.0) == null, "nothing before the first state")
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	s.pos = Vector2(100, 100)
	s.facing = RigData.Dir.EAST
	it.push(30, s)
	check_eq(it.sample(10.0).pos, Vector2(100, 100), "before the first state: hold it")
	s.pos = Vector2(130, 100)
	s.walking = true
	it.push(33, s)
	check_eq(it.sample(31.5).pos, Vector2(115, 100), "halfway between two states")
	check(not it.sample(31.5).walking, "facing / walking from the older state")
	check_eq(it.sample(99.0).pos, Vector2(130, 100), "after the last state: hold it (no guessing ahead)")
	# After a quiet spell the old state is repeated one interval before the new one.
	var q: Interpolation = Interpolation.new()
	s.pos = Vector2(0, 0)
	q.push(100, s)
	s.pos = Vector2(10, 0)
	q.push(400, s)
	check_eq(q.sample(300.0).pos, Vector2(0, 0), "still standing during the quiet spell")
	check_eq(q.sample(398.5).pos, Vector2(5, 0), "moves only in the last interval")
	s.pos = Vector2(99, 0)
	q.push(350, s)
	check_eq(q.latest().pos, Vector2(10, 0), "an older state does not overwrite a newer one")
	# Host clock estimate: the least delayed batch wins, and the estimate creeps down slowly.
	var c: Interpolation.RemoteClock = Interpolation.RemoteClock.new()
	c.observe(1000, 10.0)   # delayed 0 -> offset 990
	c.observe(1003, 14.0)   # delayed 1 tick -> 989, keep 990 (minus decay)
	check_between(c.host_tick_at(14.0), 1003.9, 1004.0, "clock keeps the least delayed estimate")
	c.observe(1100, 100.0)
	check_between(c.host_tick_at(100.0), 1089.0, 1100.0, "and follows a later one")
	_check_clock_after_hitch()


## The host's clock on a client when the host loses ticks (a hitch) or a batch is only late: batches every 3 ticks.
func _check_clock_after_hitch() -> void:
	var delay: float = SessionClient.interp_delay_ticks()
	var c: Interpolation.RemoteClock = Interpolation.RemoteClock.new()
	for i: int in 20:
		c.observe(1000 + 3 * i, 3.0 * i)
	check_between(c.host_tick_at(60.0), 1059.9, 1060.1, "hitch: the estimate before it")
	# One batch 10 ticks late, then in time again; then nothing for 24 ticks and the 8 batches of it at once.
	c.observe(1060, 70.0)
	c.observe(1072, 72.0)
	for i: int in 8:
		c.observe(1075 + 3 * i, 99.0)
	c.observe(1099, 99.0)
	check_between(c.host_tick_at(99.0), 1098.9, 1099.1, "hitch: late or bunched batches alone leave the estimate where it was")
	# The host loses 34 ticks for good: every batch from now on is 34 ticks late against the estimate.
	var starved: int = 0
	var steps: int = c.resyncs
	for i: int in 20:
		var local: float = 141.0 + 3.0 * i
		c.observe(1107 + 3 * i, local)
		for frame: int in 3:
			if c.host_tick_at(local + frame) - delay > 1107 + 3 * i:
				starved += 1
	check_eq(c.resyncs - steps, 1, "hitch: the host lost ticks: one step down")
	check(starved <= 6, "hitch: only until a buffer of batches came late (%d of 60 frames drawn past the newest batch)" % starved)
	check_between(c.host_tick_at(198.0), 1163.9, 1164.1, "hitch: then the estimate is the host's tick again")


# --- world snapshot ------------------------------------------------------------------------------

## Every cell of every layer random (floor: random terrains; M7-rf: floor pieces random among the known ones, none or stone,
## as the snapshot refuses any other): the incompressible upper bound. The bytes come from Crypto (native, not seeded):
## random data packs to the same size every run.
static func _random_world(size: Vector2i) -> WorldData:
	var data: WorldData = WorldData.new(size)
	var cells: int = size.x * size.y
	var crypto: Crypto = Crypto.new()
	for layer: int in WorldData.LAYER_COUNT:
		var grid: PackedByteArray = crypto.generate_random_bytes(cells)
		if layer == WorldData.Layer.FLOOR:
			for i: int in cells:
				grid[i] = grid[i] % Terrain.COUNT
		elif layer == WorldData.Layer.FLOOR_PIECE:
			for i2: int in cells:
				grid[i2] = grid[i2] % WorldData.FLOOR_PIECE_NAMES.size()
		data.layers[layer] = grid
	data.altar_rect = Rect2i((size - Config.ALTAR_FOOTPRINT) / 2, Config.ALTAR_FOOTPRINT)
	return data


## A plausible bigger world: the generator's surface (altar, soil, ash zones) at `size`, plus walls
## in noise blobs away from the altar, ore in some wall cells, vegetation on some grass, i.e. all six
## layers in use the way later stages will use them.
static func _synthetic_world(size: Vector2i, world_seed: int) -> WorldData:
	var data: WorldData = SurfaceGen.generate(world_seed, size)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = 0.05
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world_seed
	var walls: PackedByteArray = data.layers[WorldData.Layer.WALL]
	var ore: PackedByteArray = data.layers[WorldData.Layer.ORE]
	var plants: PackedByteArray = data.layers[WorldData.Layer.VEGETATION]
	var floor_grid: PackedByteArray = data.layers[WorldData.Layer.FLOOR]
	var keep_clear: Rect2i = data.altar_rect.grow(12)
	for y: int in size.y:
		for x: int in size.x:
			var i: int = y * size.x + x
			var n: float = noise.get_noise_2d(x, y)
			if n > 0.3 and not keep_clear.has_point(Vector2i(x, y)):
				walls[i] = 1 + int(n * 4.0)
				if rng.randf() < 0.04:
					ore[i] = rng.randi_range(1, 4)
			elif floor_grid[i] == Terrain.GRASS and n < -0.2 and rng.randf() < 0.3:
				plants[i] = rng.randi_range(1, 6)
	data.layers[WorldData.Layer.WALL] = walls
	data.layers[WorldData.Layer.ORE] = ore
	data.layers[WorldData.Layer.VEGETATION] = plants
	return data


## Feeds every chunk of `packed` to a new receiver and finishes it; returns the world or null.
static func _receive_all(packed: WorldSnapshot.Packed) -> WorldData:
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		if not rx.add(packed.chunk(i)):
			return null
	return rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size, packed.world_md5)


## The world snapshot: all seven layers (M7-rf: the floor pieces too) round trip exactly, the chunks are bounded and in
## order, and the joiner refuses anything that does not add up (Receiver.finish, decode_raw).
func _check_snapshot() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6
	for layer: int in [WorldData.Layer.WALL, WorldData.Layer.ORE, WorldData.Layer.VEGETATION]:
		for i: int in 300:  # M1 leaves these empty: fill some so the round trip covers all seven
			data.set_value(layer, Vector2i(rng.randi_range(0, data.size.x - 1), rng.randi_range(0, data.size.y - 1)),
				rng.randi_range(1, 255))
	for i2: int in 300:  # M7-rf: floor pieces (stone; the snapshot refuses unknown pieces)
		data.set_value(WorldData.Layer.FLOOR_PIECE, Vector2i(rng.randi_range(0, data.size.x - 1),
			rng.randi_range(0, data.size.y - 1)), WorldData.FLOOR_PIECE_STONE)
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(data)
	check_eq(raw.size(), WorldSnapshot.HEADER_SIZE + WorldData.LAYER_COUNT * data.size.x * data.size.y + 2 + 2 + 1 + 1 + 1 + 1 + 1,
		"raw snapshot = header + seven layers (M7-rf) + drop count (0) + chest count (0, M7c) + shop offer count (0: no shop, M8b) + no zone, no collection (M11c) + no progress, no boss site (M12c)")
	var back: WorldData = WorldSnapshot.decode_raw(raw)
	if check(back != null, "raw snapshot decodes"):
		var same: bool = back.size == data.size and back.world_seed == data.world_seed and back.altar_rect == data.altar_rect
		for layer: int in WorldData.LAYER_COUNT:
			same = same and back.layers[layer] == data.layers[layer]
		check(same and back.floor_piece_count() == data.floor_piece_count() and data.floor_piece_count() > 250,
			"size, seed, altar and all seven layers round trip (%d floor pieces)" % data.floor_piece_count())
		check_eq(back.content_hash(), data.content_hash(), "same content hash")
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(data)
	check(packed.bytes.size() < raw.size() / 10, "zstd packs it (%d of %d bytes)" % [packed.bytes.size(), raw.size()])
	var got: WorldData = _receive_all(packed)
	check(got != null and got.content_hash() == data.content_hash(), "chunks -> the same world")
	# Several chunks: bounded, in order.
	var big: WorldSnapshot.Packed = WorldSnapshot.encode(_random_world(Vector2i(48, 40)))
	var largest: int = 0
	for i: int in big.chunk_count():
		largest = maxi(largest, big.chunk(i).size())
	check(big.chunk_count() >= 5, "a random world needs several chunks (%d)" % big.chunk_count())
	check_eq(largest, WorldSnapshot.CHUNK_HEADER + Config.NET_SNAPSHOT_CHUNK_BYTES, "chunks are at most %d B + index" %
		Config.NET_SNAPSHOT_CHUNK_BYTES)
	var big_world: WorldData = _receive_all(big)
	check(big_world != null and big_world.content_hash() == big.world_md5.hex_encode(), "a multi-chunk snapshot arrives whole")
	# The host's pacing (WorldSnapshot.Sender): every chunk once, in order, at most a tick's budget at a time.
	var sender: WorldSnapshot.Sender = WorldSnapshot.Sender.new(big)
	var per_tick: Array[int] = []
	var paced: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	var all_added: bool = true
	while not sender.done() and per_tick.size() < 100:
		var batch: Array[PackedByteArray] = sender.take(4)
		per_tick.append(batch.size())
		for c: PackedByteArray in batch:
			all_added = paced.add(c) and all_added
	var want_ticks: Array[int] = []
	for i: int in ceili(big.chunk_count() / 4.0):
		want_ticks.append(mini(4, big.chunk_count() - 4 * i))
	check_eq(per_tick, want_ticks, "sender: %d chunks at most 4 per tick" % big.chunk_count())
	check(all_added and sender.take(4).is_empty(), "sender: in order, then nothing more")
	var paced_world: WorldData = paced.finish(big.chunk_count(), big.bytes.size(), big.packed_md5, big.raw_size, big.world_md5)
	check(paced_world != null, "sender: the paced chunks make the world (%s)" % paced.error)
	# Smaller chunks (the test hook a session host can use): more of them, the same world.
	WorldSnapshot.chunk_bytes = 32
	var small: WorldSnapshot.Packed = WorldSnapshot.encode(data)
	WorldSnapshot.chunk_bytes = Config.NET_SNAPSHOT_CHUNK_BYTES
	check(small.chunk_size == 32 and small.chunk_count() == ceili(small.bytes.size() / 32.0) and small.chunk_count() > 8,
		"32-byte chunks: %d of them" % small.chunk_count())
	var small_world: WorldData = _receive_all(small)
	check(small_world != null and small_world.content_hash() == data.content_hash(), "small chunks make the same world")
	# The joiner's checks.
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	check(not rx.add(big.chunk(1)) and rx.error.contains("expected 0"), "a chunk out of order is refused (%s)" % rx.error)
	check(not rx.add(PackedByteArray([0, 0, 0, 0])), "an empty chunk is refused")
	var oversized: PackedByteArray = big.chunk(0)
	oversized.append(0)
	check(not rx.add(oversized), "a chunk over the size bound is refused")
	rx = WorldSnapshot.Receiver.new()
	for i: int in big.chunk_count() - 1:
		rx.add(big.chunk(i))
	check(rx.finish(big.chunk_count(), big.bytes.size(), big.packed_md5, big.raw_size, big.world_md5) == null,
		"a missing chunk is noticed (%s)" % rx.error)
	rx = WorldSnapshot.Receiver.new()
	for i: int in big.chunk_count():
		var c: PackedByteArray = big.chunk(i)
		if i == 2:
			c[WorldSnapshot.CHUNK_HEADER + 10] ^= 0x40
		rx.add(c)
	check(rx.finish(big.chunk_count(), big.bytes.size(), big.packed_md5, big.raw_size, big.world_md5) == null
		and rx.error.contains("md5"), "a changed byte fails the md5 (%s)" % rx.error)
	rx = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		rx.add(packed.chunk(i))
	check(rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size, big.world_md5) == null
		and rx.error.contains("world hash"), "a world that is not the one the host hashed is refused (%s)" % rx.error)
	check(rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size + 1, packed.world_md5) == null,
		"a wrong raw size is refused (%s)" % rx.error)
	# decode_raw refuses what is not a world.
	check(WorldSnapshot.decode_raw(raw.slice(0, raw.size() - 1)) == null, "truncated raw snapshot")
	var bad: PackedByteArray = raw.duplicate()
	bad.encode_u8(20, 5)
	check(WorldSnapshot.decode_raw(bad) == null, "wrong layer count")
	bad = raw.duplicate()
	bad.encode_u16(12, data.size.x - 1)
	check(WorldSnapshot.decode_raw(bad) == null, "altar outside the map")
	bad = raw.duplicate()
	bad[WorldSnapshot.HEADER_SIZE + 7] = Terrain.COUNT
	check(WorldSnapshot.decode_raw(bad) == null, "a floor value that is no terrain")
	bad = raw.duplicate()
	bad[WorldSnapshot.HEADER_SIZE + WorldData.Layer.FLOOR_PIECE * data.size.x * data.size.y + 9] = 2
	check(WorldSnapshot.decode_raw(bad) == null, "a floor piece value that is no floor piece (M7-rf)")
	bad = raw.duplicate()
	bad.encode_u8(20, 6)
	check(WorldSnapshot.decode_raw(bad) == null, "a version 8 snapshot's six layers (M7-rf: seven)")
	bad = raw.duplicate()
	bad.encode_u16(0, 0)
	check(WorldSnapshot.decode_raw(bad) == null, "an empty map")
	# Size bounds: the biggest world a joiner takes still streams inside the connect timeout.
	var wide: WorldData = WorldData.new(Vector2i(WorldSnapshot.MAX_SIDE + 1, 1))
	check(WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(wide)) == null, "a world wider than MAX_SIDE (%d) is refused" %
		WorldSnapshot.MAX_SIDE)
	var max_ticks: int = ceili(ceilf(float(WorldSnapshot.MAX_PACKED) / Config.NET_SNAPSHOT_CHUNK_BYTES) /
		Config.NET_SNAPSHOT_CHUNKS_PER_TICK)
	check(max_ticks * Config.NET_TICK < 0.5 * Config.NET_CONNECT_TIMEOUT_SEC,
		"the largest snapshot (%d B) streams in %.1f s, well inside the %.0f s connect timeout" % [WorldSnapshot.MAX_PACKED,
		max_ticks * Config.NET_TICK, Config.NET_CONNECT_TIMEOUT_SEC])
	var flood: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	var full_chunk: PackedByteArray = PackedByteArray()
	full_chunk.resize(WorldSnapshot.CHUNK_HEADER + Config.NET_SNAPSHOT_CHUNK_BYTES)
	var taken: int = 0
	while taken < 10000:
		full_chunk.encode_u32(0, taken)
		if not flood.add(full_chunk):
			break
		taken += 1
	check(flood.bytes.size() <= WorldSnapshot.MAX_PACKED and taken == WorldSnapshot.MAX_PACKED / Config.NET_SNAPSHOT_CHUNK_BYTES,
		"a joiner stops taking chunks at MAX_PACKED (%d chunks, %d B: %s)" % [taken, flood.bytes.size(), flood.error])


# --- world edits ---------------------------------------------------------------------------------

func _check_edit_log() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var center: Vector2i = data.altar_rect.get_center()
	var grass_cell: Vector2i = center + Vector2i(0, 5)
	if data.terrain_at(grass_cell) != Terrain.GRASS:
		grass_cell = center + Vector2i(5, 0)
	var ash_cell: Vector2i = Vector2i(-1, -1)
	for i: int in data.size.x * data.size.y:
		if data.layers[WorldData.Layer.FLOOR][i] == Terrain.ASH:
			ash_cell = Vector2i(i % data.size.x, i / data.size.x)
			break
	var till: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.FLOOR, grass_cell, Terrain.SOIL)
	check_eq(EditLog.check(data, till), "", "tilling grass by the altar is allowed")
	check_ne(EditLog.check(data, EditLog.WorldEdit.new(WorldData.Layer.FLOOR, Vector2i(-1, 3), Terrain.SOIL)), "",
		"outside the map is refused")
	check_ne(EditLog.check(data, EditLog.WorldEdit.new(WorldData.Layer.FLOOR, grass_cell, Terrain.ASH)), "",
		"writing ash is refused (fixed zones)")
	check_ne(EditLog.check(data, EditLog.WorldEdit.new(WorldData.Layer.FLOOR, ash_cell, Terrain.GRASS)), "",
		"clearing ash is refused (purifying is not M1)")
	check_ne(EditLog.check(data, EditLog.WorldEdit.new(WorldData.Layer.FLOOR, grass_cell, Terrain.GRASS)), "",
		"no change is refused")
	check_ne(EditLog.check(data, EditLog.WorldEdit.new(WorldData.Layer.WALL, grass_cell, 1)), "",
		"non-floor edits do not exist in M1")
	var beside_ash: Vector2i = Vector2i(-1, -1)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var c: Vector2i = ash_cell + Vector2i(dx, dy)
			if data.in_bounds(c) and data.terrain_at(c) == Terrain.GRASS:
				beside_ash = c
	if check(beside_ash.x >= 0, "a grass cell beside ash"):
		check_ne(EditLog.check(data, EditLog.WorldEdit.new(WorldData.Layer.FLOOR, beside_ash, Terrain.SOIL)), "",
			"soil next to ash is refused (no art for it)")
	# Host world with edits; a late joiner gets it as a snapshot (edits included) and the log position.
	var host: GameWorld = _new_world()
	var joiner: GameWorld = _new_world()
	await await_frames(1)
	var log: EditLog = EditLog.new()
	var cells: Array[Vector2i] = [grass_cell, grass_cell + Vector2i(1, 0), grass_cell + Vector2i(1, 0)]
	var values: Array[int] = [Terrain.SOIL, Terrain.SOIL, Terrain.GRASS]
	for i: int in cells.size():
		var e: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.FLOOR, cells[i], values[i])
		if check_eq(EditLog.check(host.data, e), "", "host edit %d allowed" % i):
			host.apply_edit(e)
			log.append(e)
	var generated: String = joiner.data.content_hash()
	var received: WorldData = _receive_all(WorldSnapshot.encode(host.data))
	if not check(received != null, "snapshot of the edited host world arrives"):
		return
	joiner.load_data(received)
	var joiner_log: EditLog = EditLog.new()
	joiner_log.base = log.size()
	check_eq(joiner.data.content_hash(), host.data.content_hash(), "snapshot = the host's world")
	check_ne(joiner.data.content_hash(), generated, "the edits are in it")
	check(joiner_log.size() == 3 and joiner_log.edit_at(2) == null and log.edit_at(2) != null,
		"the joiner's log starts at the snapshot's position (3) and holds none of the old edits")
	# A live edit after the snapshot: index = the joiner's log position; applying twice is harmless.
	var later: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.FLOOR, grass_cell + Vector2i(0, 1), Terrain.SOIL)
	if check_eq(EditLog.check(host.data, later), "", "a later host edit is allowed"):
		host.apply_edit(later)
		log.append(later)
		var one: Array = EditLog.decode_one(EditLog.encode_one(later, log.size() - 1))
		var index: int = one[0]
		var edit: EditLog.WorldEdit = one[1]
		check_eq(index, joiner_log.size(), "the live edit's index is the joiner's next")
		joiner.apply_edit(edit)
		joiner.apply_edit(edit)  # absolute edits: the second time changes nothing
		joiner_log.append(edit)
	check_eq(joiner.data.content_hash(), host.data.content_hash(), "snapshot + live edit = the host's world")
	var v: Dictionary[String, int] = joiner.ground.verify()
	check(v["mismatches"] == 0 and v["missing"] == 0 and v["fallbacks"] == 0, "joiner's ground drawn from the received data %s" % v)
	check_eq(joiner.ground.view_hash(), host.ground.view_hash(), "same picture on both")
	check(joiner.altar != null and joiner.altar.footprint_px.position == data.altar_rect.position * Config.TILE,
		"the altar stands on the received footprint")
	# The test-only generator perturbation (--test-perturb-generator) really makes another world.
	SurfaceGen.test_perturb = true
	var perturbed: String = SurfaceGen.generate(Config.DEFAULT_SEED).content_hash()
	SurfaceGen.test_perturb = false
	check_ne(perturbed, SurfaceGen.generate(Config.DEFAULT_SEED).content_hash(), "the perturbed generator makes a different world")
	var short: Array = EditLog.decode_one(PackedByteArray([1, 2, 3]))
	var short_index: int = short[0]
	check_eq(short_index, -1, "malformed edit message")
	check(not joiner.apply_edit(EditLog.WorldEdit.new(9, grass_cell, 1)), "an edit on an unknown layer is not applied")


func _new_world() -> GameWorld:
	var packed: PackedScene = load("res://scenes/world.tscn") as PackedScene
	var w: GameWorld = packed.instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	return w


## Snapshot size and join time for the M1 map, a synthetic 512x512 world and a random 512x512 one
## (upper bound): encode on the host, the chunks over a real ENet connection in this process paced
## like the host (NET_SNAPSHOT_CHUNKS_PER_TICK per physics tick), the joiner's checks + decode, and
## drawing the world (GameWorld.load_data). The random world's transfer is the pacing (ticks), not
## sent, to keep the test short.
func _check_snapshot_join() -> void:
	var port: int = Runner.free_port(Runner.port_first, Runner.port_last)
	if not check(port > 0, "a free test port for the snapshot transfer"):
		return
	var server: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var client: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var joined: Array[int] = []
	server.peer_connected.connect(func(id: int) -> void: joined.append(id))
	check_eq(server.create_server(port, 1), OK, "snapshot transfer: host on port %d" % port)
	check_eq(client.create_client("127.0.0.1", port), OK, "snapshot transfer: client")
	var t0: int = Time.get_ticks_msec()
	while (joined.is_empty() or client.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED) \
			and Time.get_ticks_msec() - t0 < 5000:
		server.poll()
		client.poll()
		await tree.physics_frame
	if not check(not joined.is_empty(), "snapshot transfer: connected"):
		server.close()
		client.close()
		return
	server.set_target_peer(joined[0])
	server.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	var view: GameWorld = _new_world()
	var cases: Array[Array] = [
		["128x96 M1 map (seed 1)", SurfaceGen.generate(Config.DEFAULT_SEED), true],
		["512x512 synthetic (all six layers in use, no floor pieces)", _synthetic_world(Vector2i(512, 512), 5), true],
		["512x512 random (upper bound)", _random_world(Vector2i(512, 512)), false],
	]
	for c: Array in cases:
		var label: String = c[0]
		var data: WorldData = c[1]
		var send: bool = c[2]
		var packed: WorldSnapshot.Packed = WorldSnapshot.encode(data)
		var ticks: int = ceili(float(packed.chunk_count()) / Config.NET_SNAPSHOT_CHUNKS_PER_TICK)
		var transfer_ms: float = ticks * 1000.0 / Config.NET_TICK_RATE
		var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
		if send:
			# Paced like the host: a batch of chunks at every tick of real time (1/60 s).
			var t_send: int = Time.get_ticks_usec()
			var next_tick_usec: int = t_send
			var next: int = 0
			while rx.chunks < packed.chunk_count() and Time.get_ticks_usec() - t_send < 10000000:
				if Time.get_ticks_usec() >= next_tick_usec:
					next_tick_usec += 1000000 / Config.NET_TICK_RATE
					for i: int in Config.NET_SNAPSHOT_CHUNKS_PER_TICK:
						if next < packed.chunk_count():
							server.put_packet(packed.chunk(next))
							next += 1
				server.poll()
				client.poll()
				while client.get_available_packet_count() > 0:
					rx.add(client.get_packet())
				if rx.chunks < packed.chunk_count():
					await tree.process_frame
			transfer_ms = (Time.get_ticks_usec() - t_send) / 1000.0
		else:
			for i: int in packed.chunk_count():
				rx.add(packed.chunk(i))
		var t_check: int = Time.get_ticks_usec()
		var got: WorldData = rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size,
			packed.world_md5)
		var check_ms: float = (Time.get_ticks_usec() - t_check) / 1000.0
		if not check(got != null and got.content_hash() == data.content_hash(), "%s: arrives whole (%s)" % [label, rx.error]):
			continue
		var t_draw: int = Time.get_ticks_usec()
		if send:
			view.load_data(got)
		var draw_ms: float = (Time.get_ticks_usec() - t_draw) / 1000.0
		if send:
			var v: Dictionary[String, int] = view.ground.verify()
			check(v["missing"] == 0 and v["mismatches"] == 0, "%s: drawn from the received data %s" % [label, v])
		check_eq(packed.chunk_size, Config.NET_SNAPSHOT_CHUNK_BYTES, "%s: cut into %d B chunks (the default again after the 32 B test)" % [
			label, Config.NET_SNAPSHOT_CHUNK_BYTES])
		var join_ms: float = packed.encode_usec / 1000.0 + transfer_ms + check_ms + draw_ms
		note("snapshot %s: raw %d B -> packed %d B (%.1f%%) in %d chunks = %d ticks; encode %.1f ms, transfer %.0f ms%s, check + decode %.1f ms, draw %s; join about %.0f ms" % [
			label, packed.raw_size, packed.bytes.size(), 100.0 * packed.bytes.size() / packed.raw_size, packed.chunk_count(),
			ticks, packed.encode_usec / 1000.0, transfer_ms, " (ENet localhost)" if send else " (pacing only)", check_ms,
			"%.0f ms" % draw_ms if send else "(not drawn)", join_ms])
	server.close()
	client.close()


# --- bot, CLI, RPC table -------------------------------------------------------------------------

func _check_bot() -> void:
	var b: NetBot = NetBot.new()
	check_eq(b.parse("move:1,0,3;wait:2;edit:62,50,soil;mark:edited;move:-1,1,1;leave"), "", "bot script parses")
	check_eq(b.duration_ticks(), 6, "script duration")
	var dirs: Array[Vector2i] = []
	var edits: int = 0
	var marks: PackedStringArray = []
	var leaves: int = 0
	for i: int in 20:
		var a: NetBot.Action = b.step()
		dirs.append(a.dir)
		if a.edit != null:
			edits += 1
			check(a.edit.cell == Vector2i(62, 50) and a.edit.terrain == Terrain.SOIL, "edit command")
		if not a.mark.is_empty():
			marks.append(a.mark)
		if a.leave:
			leaves += 1
	check_eq(dirs.slice(0, 9), [Vector2i(1, 0), Vector2i(1, 0), Vector2i(1, 0), Vector2i.ZERO, Vector2i.ZERO,
		Vector2i.ZERO, Vector2i.ZERO, Vector2i(-1, 1), Vector2i.ZERO] as Array[Vector2i], "ticks of the script")
	check(edits == 1 and marks == PackedStringArray(["edited"]) and leaves == 1 and b.finished, "one edit, mark, leave")
	for bad: String in ["move:2,0,5", "move:1,0", "wait:-1", "edit:1,2,ash", "edit:1,2", "mark:", "jump:1", "leave:1",
			"stall:0", "stall:%d" % (NetBot.MAX_STALL_MS + 1), "stall"]:
		check_ne(NetBot.new().parse(bad), "", "bad bot script '%s' is an error" % bad)
	var st: NetBot = NetBot.new()
	check_eq(st.parse("wait:1;stall:700;wait:1"), "", "test stall parses")
	var stalls: Array[int] = []
	for i: int in 4:
		stalls.append(st.step().stall_ms)
	check_eq(stalls, [0, 700, 0, 0] as Array[int], "the stall is one tick's action")


func _check_cli() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--host=24625", "--transport=steam", "--max-players=4",
		"--bot=move:1,0,10", "--net-out=C:/x", "--net-name=c1", "--net-start=2", "--net-expect=3",
		"--net-expect-refused=1", "--net-timeout=30", "--net-lag=80", "--net-loss=12.5", "--keep-running",
		"--test-perturb-generator", "--test-snapshot-chunk-bytes=32"]))
	check_eq(o.errors.size(), 0, "session flags parse (%s)" % str(o.errors))
	check(o.host and o.port == 24625 and o.transport == "steam" and o.max_players == 4 and o.bot == "move:1,0,10",
		"session flags values")
	check(o.net_out == "C:/x" and o.net_name == "c1" and o.net_start == 2 and o.net_expect == 3
		and o.net_expect_refused == 1 and o.net_timeout == 30.0 and o.net_lag == 80 and o.net_loss == 12.5
		and o.keep_running and o.test_perturb_generator and o.test_snapshot_chunk_bytes == 32,
		"session test flag values")
	var defaults: CliOptions = CliOptions.parse(PackedStringArray([]))
	check(CliOptions.parse(PackedStringArray(["--test-no-spread"])).test_no_spread and not defaults.test_no_spread, "--test-no-spread")  # 2-4a
	check(defaults.transport == "enet" and defaults.max_players == 9 and defaults.net_expect == -1
		and defaults.net_start == 0 and not defaults.test_perturb_generator, "session defaults")
	for argv: PackedStringArray in [PackedStringArray(["--transport=tcp"]), PackedStringArray(["--max-players=10"]),
			PackedStringArray(["--max-players=0"]), PackedStringArray(["--bot=fly:1"]), PackedStringArray(["--bot="]),
			PackedStringArray(["--net-name=a/b"]), PackedStringArray(["--net-expect=x"]),
			PackedStringArray(["--net-timeout=0"]), PackedStringArray(["--net-loss=101"]), PackedStringArray(["--net-lag=-5"]),
			PackedStringArray(["--test-snapshot-chunk-bytes=0"]), PackedStringArray(["--test-snapshot-chunk-bytes=1025"]),
			PackedStringArray(["--test-shrine-hp=%d" % (Config.SHRINE_HP + 1)]), PackedStringArray(["--test-shrine-hp=0"])]:
		check_eq(CliOptions.parse(argv).errors.size(), 1, "%s is one error" % " ".join(argv))
	# M4-fix: up to Config.SHRINE_HP (a client refuses an enemy batch with more).
	check_eq(CliOptions.parse(PackedStringArray(["--test-shrine-hp=%d" % Config.SHRINE_HP])).test_shrine_hp, Config.SHRINE_HP,
		"--test-shrine-hp up to SHRINE_HP")


## Which RPCs clients may call (only hello, input, done), channel and reliability of each.
func _check_rpc_table() -> void:
	var script: GDScript = load("res://net/session.gd") as GDScript
	var config: Variant = script.get_rpc_config()
	if not check(config is Dictionary, "session has an RPC table"):
		return
	var table: Dictionary = config
	check_eq(table.size(), RPC_CHANNELS.size(), "number of RPCs")
	for method: String in RPC_CHANNELS:
		if not check(table.has(method), "RPC %s exists" % method):
			continue
		var c: Dictionary = table[method]
		var mode: int = c.get("rpc_mode", -1)
		var transfer: int = c.get("transfer_mode", -1)
		var channel: int = c.get("channel", -1)
		var call_local: bool = c.get("call_local", true)
		check_eq(mode, MultiplayerAPI.RPC_MODE_ANY_PEER if CLIENT_CALLABLE.has(method) else MultiplayerAPI.RPC_MODE_AUTHORITY,
			"%s: who may call it" % method)
		check_eq(transfer, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED if UNRELIABLE.has(method)
			else MultiplayerPeer.TRANSFER_MODE_RELIABLE, "%s: reliability" % method)
		check_eq(channel, RPC_CHANNELS[method], "%s: channel" % method)
		check(not call_local, "%s: not called locally" % method)
	# M10-fix: the sorted numbers the hello and the refusal keep across versions (see RPC_STABLE).
	var names: Array = table.keys()
	names.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
	for method: String in RPC_STABLE:
		check_eq(names.find(method), RPC_STABLE[method], "%s keeps its RPC number across versions (sorted names)" % method)
	# format-29: the first RPCs since v28 came. Every older one is where it was, the new ones after them.
	check_eq(RPC_V28.size(), 28, "protocol v28 had 28 RPCs")
	var sorted: PackedStringArray = []
	for n: Variant in names:
		sorted.append(str(n))
	check_eq(sorted.slice(0, RPC_V28.size()), RPC_V28, "every RPC of v28 keeps its number")
	check_eq(sorted.slice(RPC_V28.size()), PackedStringArray(["_rpc_world_rows", "_rpc_worn", "_rpc_your_elite"]), "and v29's come after them")


## M10-fix: the link simulation's reliable path (LinkSim.delay, the prayer messages): late by half the round trip; with the loss
## chance sent again a round trip and RESEND_MARGIN_MS later (doubling), in order, never lost (at most RESEND_MAX resends); the
## unreliable path's drops do not depend on it (its own generator).
func _check_link_sim() -> void:
	var got: Array[int] = []
	var plain: LinkSim = LinkSim.new()
	plain.delay(func() -> void: got.append(1), 0)
	check_eq(got, [1] as Array[int], "an inactive link: at once")
	var lossless: LinkSim = LinkSim.new(120, 0.0, 3)
	lossless.delay(func() -> void: got.append(2), 1000)
	lossless.poll(1059)
	check_eq(got.size(), 1, "120 ms round trip: not before 60 ms")
	lossless.poll(1060)
	check_eq(got, [1, 2] as Array[int], "then it comes")
	var lossy: LinkSim = LinkSim.new(120, 30.0, 5)
	var order: Array[int] = []
	for i: int in 200:
		var k: int = i
		lossy.delay(func() -> void: order.append(k), i * 16)
	lossy.poll(1 << 30)
	var in_order: bool = order.size() == 200
	for j: int in order.size():
		in_order = in_order and order[j] == j
	check(in_order, "30 % loss: all 200 reliable messages arrive, in order")
	check(lossy.resent > 30 and lossy.held_max_ms >= 120 + LinkSim.RESEND_MARGIN_MS,
		"30 %% loss: %d resent, one held back %d ms (a resend: a round trip and the margin)" % [lossy.resent, lossy.held_max_ms])
	var a: LinkSim = LinkSim.new(120, 30.0, 9)
	var b: LinkSim = LinkSim.new(120, 30.0, 9)
	for i2: int in 50:
		a.delay(func() -> void: pass, 0)
	for i3: int in 100:
		a.pass_through(func() -> void: pass, 0)
		b.pass_through(func() -> void: pass, 0)
	check_eq(a.dropped, b.dropped, "the unreliable drops are the same with or without reliable messages (%d)" % b.dropped)
	var arrived: Array[bool] = [false]
	var full: LinkSim = LinkSim.new(100, 100.0, 1)
	full.delay(func() -> void: arrived[0] = true, 0)
	full.poll(1 << 30)
	check(arrived[0] and full.resent == LinkSim.RESEND_MAX, "100 %% loss: it still arrives after %d resends" % LinkSim.RESEND_MAX)
	check_eq(full.to_dict().get("resent", -1), LinkSim.RESEND_MAX, "the results say so")


## A game that loads a map answers nothing for seconds: neither end is taken for dead (Config.NET_ENET_TIMEOUT; by ENet's own the host let the client go at 5.07 s).
func _check_stands_still(host_api: SceneMultiplayer, client_api: SceneMultiplayer) -> void:
	var lost: PackedStringArray = []
	var on_host: Callable = func(_id: int) -> void: lost.append("host")
	var on_client: Callable = func() -> void: lost.append("client")
	host_api.peer_disconnected.connect(on_host)
	client_api.server_disconnected.connect(on_client)
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6500 and lost.is_empty():
		host_api.poll()  # ENet asks the silent one by itself, twice a second
		if Time.get_ticks_msec() - t0 > 6000:
			client_api.poll()
		await await_frames(1)
	check(lost.is_empty() and host_api.get_peers().size() == 1 and client_api.get_peers() == PackedInt32Array([1]), "the client stood still for 6 s: still connected (lost: %s)" % str(lost))
	host_api.peer_disconnected.disconnect(on_host)
	client_api.server_disconnected.disconnect(on_client)


# --- transports ----------------------------------------------------------------------------------

func _check_transports() -> void:
	check(Transports.make("tcp") == null, "unknown transport -> null")
	var enet: NetTransport = Transports.make("enet")
	check(enet is EnetTransport and enet.is_available(), "ENet transport available")
	# Steam placeholder: reports unavailable by signal, later, never inside the call.
	var steam: NetTransport = Transports.make("steam")
	check(steam is SteamTransport, "Steam transport exists")
	check_eq(steam.is_available(), ClassDB.class_exists(&"SteamMultiplayerPeer") and Engine.has_singleton("Steam"),
		"Steam availability follows GodotSteam")
	var reasons: PackedStringArray = []
	steam.open_failed.connect(func(r: String) -> void: reasons.append(r))
	var api0: SceneMultiplayer = SceneMultiplayer.new()
	steam.host(api0)
	check(reasons.is_empty(), "the result is not emitted inside host()")
	await await_frames(1)
	check(reasons.size() == 1 and reasons[0].begins_with("unavailable"), "Steam host -> open_failed unavailable (%s)" % str(reasons))
	steam.join(api0)
	await await_frames(2)
	check_eq(reasons.size(), 2, "each call reports once")

	# ENet host + join between two SceneMultiplayers in this process.
	var port: int = Runner.free_port(Runner.port_last, Runner.port_first)
	if not check(port > 0, "a free test port"):
		return
	var host_api: SceneMultiplayer = SceneMultiplayer.new()
	var client_api: SceneMultiplayer = SceneMultiplayer.new()
	var host_t: NetTransport = Transports.make("enet")
	var client_t: NetTransport = Transports.make("enet")
	var events: PackedStringArray = []
	host_t.opened.connect(func() -> void: events.append("host opened"))
	host_t.open_failed.connect(func(r: String) -> void: events.append("host failed " + r))
	client_t.opened.connect(func() -> void: events.append("client opened"))
	client_t.open_failed.connect(func(r: String) -> void: events.append("client failed " + r))
	var ho: NetTransport.Options = NetTransport.Options.new()
	ho.port = port
	host_t.configure(ho)
	var co: NetTransport.Options = NetTransport.Options.new()
	co.address = "127.0.0.1"
	co.port = port
	client_t.configure(co)
	host_t.host(host_api)
	client_t.join(client_api)
	var t0: int = Time.get_ticks_msec()
	while events.size() < 2 and Time.get_ticks_msec() - t0 < 5000:
		host_api.poll()
		client_api.poll()
		await await_frames(1)
	check(events.has("host opened") and events.has("client opened"), "ENet host and join report opened (%s)" % str(events))
	check_eq(client_api.get_peers(), PackedInt32Array([1]), "client sees the host as peer 1")
	note("ENet localhost join: %d ms" % (Time.get_ticks_msec() - t0))
	# ENet's packet throttle never lowers on either end (Config.NET_ENET_THROTTLE). The host sees the
	# connection a poll after the client does (when the client's acknowledgement arrives).
	while host_api.get_peers().is_empty() and Time.get_ticks_msec() - t0 < 5000:
		host_api.poll()
		client_api.poll()
		await await_frames(1)
	var host_enet: ENetMultiplayerPeer = host_t.get_peer() as ENetMultiplayerPeer
	var client_enet: ENetMultiplayerPeer = client_t.get_peer() as ENetMultiplayerPeer
	var ends: Array[ENetPacketPeer] = [null, null]
	if host_enet != null and host_api.get_peers().size() == 1:
		ends[0] = host_enet.get_peer(host_api.get_peers()[0])
	if client_enet != null:
		ends[1] = client_enet.get_peer(1)
	var seen: PackedStringArray = []
	for e: ENetPacketPeer in ends:
		if e == null:
			seen.append("none")
		else:
			seen.append(str(Vector3i(int(e.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_INTERVAL)),
				int(e.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_ACCELERATION)),
				int(e.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE_DECELERATION)))))
	check_eq(Config.NET_ENET_THROTTLE.z, 0, "ENet throttle deceleration 0: it never drops state batches")
	var want: String = str(Config.NET_ENET_THROTTLE)
	check_eq(seen, PackedStringArray([want, want]),
		"both ends of the connection (host's, client's, host peers %s): ENet throttle %s (never lowers)" % [
		host_api.get_peers(), want])
	var s: NetTransport.Stats = host_t.pop_stats()
	check(s.sent_bytes > 0 and s.sent_packets > 0 and s.received_bytes > 0, "ENet reports traffic")
	await _check_stands_still(host_api, client_api)
	# A second host on the same port fails by signal (ENet logs an engine error for it too).
	allow_error("Couldn't create an ENet host")
	var busy: NetTransport = Transports.make("enet")
	var busy_reasons: PackedStringArray = []
	busy.open_failed.connect(func(r: String) -> void: busy_reasons.append(r))
	busy.configure(ho)
	busy.host(SceneMultiplayer.new())
	await await_frames(1)
	check(busy_reasons.size() == 1 and busy_reasons[0].contains("%d" % port), "busy port -> open_failed (%s)" % str(busy_reasons))
	client_t.close()
	host_t.close()
	host_t.close()
	check(host_t.get_peer() == null and host_api.multiplayer_peer is OfflineMultiplayerPeer, "close() leaves an offline peer")
	var empty: NetTransport = Transports.make("enet")
	var empty_reasons: PackedStringArray = []
	empty.open_failed.connect(func(r: String) -> void: empty_reasons.append(r))
	empty.join(SceneMultiplayer.new())
	await await_frames(1)
	check_eq(empty_reasons.size(), 1, "join without an address fails by signal")
