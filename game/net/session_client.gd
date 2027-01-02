class_name SessionClient
extends RefCounted
## Client flow of the session (net/session.gd holds the shared state and the RPC table): hello,
## the world snapshot and the welcome, refusal, other players joining and leaving, live world
## edits, host states (own player: prediction; others: interpolation), the client tick that sends
## input frames, and drawing the other players each frame.
##
## Late join: the world comes from the host, not from this machine's generator. The chunks
## (WorldSnapshot.Receiver) are checked on the welcome (count, size, md5 of the packed bytes, then
## the world's content hash) and the world is built and drawn from them (GameWorld.load_data). Any
## failure there ends the session with EXIT_WORLD_MISMATCH. The seed and the host's generator hash
## only feed a diagnostic: whether this machine's generator would have made the same world
## (logged as generator=match|differs, never fatal).
##
## M2b: the local player's frames come from Player.make_frame (keys, mouse, use button) with one
## waiting request attached; the prediction steps them at once (body actions included) and the
## host's state wins. The own inventory is the host's (on_inventory), with the hotbar selections not
## yet handled by the host laid on top. Other players are drawn with their action and held item from
## the states. World edits from requests (gatherables picked, drops) arrive like M1's edits.
##
## M3b (maps): the client keeps only the map it is on (NetMember.map_id of its own member). F on the
## entrance or stairs sends a TRAVEL request (not predicted: the player goes on stepping on the old map
## until the host's answer). The host then sends that map's chunks (the join path: WorldSnapshot.Receiver)
## and the map entry: the client checks the map like a joined world (count, size, md5s, world hash, map
## id), loads it into that map's GameWorld (main.tscn: the surface's World or the Dungeon it added),
## moves its own and the other players' nodes there, drops the old map's edit log, switches the
## prediction to the new data from the host's state and replays the frames after it
## (Prediction.switch_map), and tells Main to show that map (local_map_changed). Edits carry their map:
## one for another map than the client's is a malformed message. The other players are drawn only while
## their (interpolated) state is on the client's map; their positions are still followed elsewhere.
##
## M4b (combat): frames carry Space (dash) and F held, a USE its aim; the prediction steps the vitals too
## (dash, stagger, down, dead, respawn on the surface) and takes the host's in every state; a hit, a revive
## and the revive's progress are the host's events (Prediction.event_corrections). The own player and the
## others are drawn with their vitals (hurt / down poses, the hit flash, the HUD's bars). The heretics and
## shots of the client's map come as enemy batches (CH_ENEMY, unreliable, through the link simulation like
## the states; a reliable keyframe after a welcome, a map entry and when they go quiet) and shot events
## (reliable) into a NetCombat (net/net_combat.gd), drawn every frame by a CombatView in the map's world:
## positions a buffer behind like the players, the wind-up at once. Enemy messages for another map than
## the loaded one (an unreliable batch overtaking a map entry) are skipped, never applied.
##
## M6b (potions and crafting): the own player drinks (a USE of a potion) and throws (THROW, the skill key 1) with
## the offline controls; the prediction plays the drink / throw action at once, never its effect: a potion used,
## a heal, a buff or a poison come with the host's inventory and state (the vitals block's effects; a hit or a
## heal by a splash is a host event for the prediction). Thrown bottles come as the host's thrown / broke events
## and fly here like the shots (net/net_combat.gd); a heretic's poison rides on the enemy batches. A crafting
## panel row is a CRAFT request (Main.craft_row, not predicted). The inventory the host sends marks what it holds
## as seen (Inventory.seen), so the recipes unlock here as they do on the host.
##
## M5c (farming, purification, the altar): the own player tills, plants, waters, harvests, pours holy water, channels
## (F with nothing to pick up next to corruption: a CHANNEL request, predicted like an action) and lifts / puts down the
## altar (F held: ALTAR_LIFT; the click while carrying: ALTAR_PLACE) with the offline controls; every result is the host's:
## fields, crops, purified ground and the altar's place come as edits (a corrupted tile made clean flashes here), the
## carried altar in the states (the carrier's mark, this player's own carrying), the respawn at the slot of the altar
## where this world has it.
##
## M7c (stations, gear, the chest, building, doors, trees): the own player places stations and the chest, builds (a USE of a
## piece), takes pieces down (DEMOLISH), opens and closes doors (F: DOOR), puts the armour on and off (ARMOR), moves stacks in
## an open chest panel (CHEST) and chops (the axe's USE) with the offline controls; the axe swing is predicted like any body
## action, nothing it or the requests change is: pieces, doors, stumps and stations come as cell edits, a chest's slots as
## chest slot edits (an open panel reads them), the gear's durability and the armour with the host's inventory. The
## prediction walks this machine's world, built walls and closed doors included (Walls.blocks), as the host does; a door
## never closes and a piece never goes down within Config.BLOCK_CLEARANCE_PX of another player (README "M7c 예측").
##
## M8b (the merchant and his shop): the merchant is a placeable of the world the host sent (his moves are cell edits), the shop's
## stock is part of it (WorldData.shop: the snapshot, shop stock edits). F at him opens the shop panel here (Main), a click is a
## BUY / SELL request; the trade is the host's: the inventory and the stock edits that come back show it (nothing predicted).
## The prediction walks around him like any blocking placeable (Movement on this machine's world).
##
## M9c (the class skills): the own player's skill keys go as SKILL requests (the herbalist's key 1 as THROW) with the cursor, after
## this machine's own look at the refusals (Skills.prepare on its own player: the host's cooldowns and meter as last sent, its
## predicted action, the players as drawn here for the near-cursor pick and the ring under that ally). The prediction plays the
## skill's body action at once, like a USE's; nothing the skill does is predicted (the host lands it). The own cooldowns and meter
## come in the skills message (on_skills) and count down here between messages; the herbalist's herbs with the inventory. The
## skills' shots, bursts, strikes, zones and wards come as shot events, the heretics' stun, slow and taunt as marks in the batches
## (net/net_combat.gd); a ward is drawn over the warded player's head.
##
## M10b (the group prayer and meditation): an F tap at the altar goes as a PRAY request (Main), a participant's key on its turn as
## an ANSWER (NetPrayer.attach_local, before the other requests: its turn's window runs from its event's arrival here); the host's
## prayer events (on_prayer, through the link simulation's delay like a late reliable message) feed the mirror Main draws
## (`prayer_net`: the circle, the lamps, the marks, the local prompt, every player's zeal). While the mirror says this player
## prays its frames do not move it. Nothing the prayer decides is predicted.
##
## M11c (hunting, capture, the collection): the creatures near this player come as batches (CH_CREATURE, unreliable, through the link
## simulation like the enemies; a reliable keyframe after a welcome, an entry to the surface and when they go quiet) into NetCombat, whose
## mirror herd CombatView draws and Capture.target_at reads. A click with the snare goes through Capture.refusal here (as drawn here) and
## then as a CAPTURE request; the prediction plays the throw's body action at once, like a USE's, nothing it does: the creature, the
## snare, the material and the entry are the host's. The rare zone and the collection come in the surface's snapshot; this client keeps
## one Collection for the whole session (on every map's data: its panel reads it): the welcome's snapshot makes it, and the host's
## collection messages set it (format-29: on_world_rows, every row after a welcome or a map entry, then the rows that changed; a map
## entry's snapshot does not: _keep_collection).
##
## M12c (the boss, the pillars, the relic, the altar's tier): the boss comes in the dungeon's enemy batches and its fight's events (an
## attack's telegraph, bolts, burning circles, pillar states, debris) on the shot events into NetCombat's NetBoss, which fills a mirror fight
## the dungeon's CombatView draws (the boss site comes with the dungeon's snapshot); the HUD's boss bar, the bots and the prediction (the
## standing pillars block here as on the host) read the mirror. The relic comes with the host's inventory. The world's progress comes in every
## snapshot and in the world message (on_tally; until format-29 with the collection): this client keeps one WorldProgress for the session on every map's
## data, and when the host's tier goes up it redraws the surface's light and altar (GameWorld.altar_tier_changed) from that number. The altar
## upgrade is a CRAFT like any recipe (nothing predicted).

##
## M13b (saving in sessions): a client with a saved character (NetSession.character) sends it as the sheet just before its hello; the host's
## first inventory message (with what the player has seen) is the character as it counts from then on, and Main writes it from there. A
## refusal says what it carries: class_taken the classes taken (and so the free ones), character why the host would not take it; both go
## to the console in one line for the person at this machine.
##
## 2-4a: this player's colours go just before its hello (the style message), everyone's come with the player infos. The world message says the
## surface's hour at a host tick: NetSession.day runs on from it by the host's time (_run_clock; Main shows it). Tiles the corruption took (edits)
## shimmer and NetSession.spread_crept tells them, a tick's together.

## IMPL (the log only): so many edits between two ticks get a line each (a paladin's whole channel: 29 tiles, two edits each); the rest, the
## altar's raise to tier 2 with its hundreds, share one (_log_unlisted): a line hashes the map, and all of them would stop the screen.
const EDIT_LINES_PER_TICK: int = 60
## Why a session ends on a welcome this build does not read (its size, its version, a dungeon generator this game has not): what the log
## says, and what RoomText tells the reason by.
const BAD_WELCOME: String = "failed: bad welcome"

var s: NetSession
var prediction: Prediction
var clock: Interpolation.RemoteClock = Interpolation.RemoteClock.new()
var receiver: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
var stale_batches: int = 0
## loop 12-23: the skill whose action the prediction started last (&"" = none, or it is past its impact), its slot, its body action and the seq
## of the frame that started it: a host state that ends it before its impact with a fresh hit says "cut" (_hear_cut), as Player.take_hit does
## for a player simulated here.
var _cut_skill: StringName = &""
var _cut_slot: int = -1
var _cut_anim: int = -1
var _cut_seq: int = 0
## Frames that drew a walking player, and how many of them had no newer state to move to.
var interp_samples: int = 0
var interp_starved: int = 0
var refused_reason: String = ""
## M13b: what the refusal carried (class_taken: the classes taken; character: why).
var refused_taken: PackedStringArray = []
var refused_why: String = ""
## Inventories received from the host (M2b).
var inventories: int = 0
## Join: when the transport connected, how long until the world was ready, what came in.
var connected_usec: int = 0
var join_ms: float = -1.0
var world_build_ms: float = -1.0
var snapshot_bytes: int = 0
var snapshot_raw: int = 0
var snapshot_chunks: int = 0
## Diagnostic: the host's generator hash for its seed, and whether this machine's matches it.
var host_generator_hash: String = ""
var generator_match: bool = false
## M3b: map entries received, and the last one's numbers (for the results).
var map_entries: int = 0
var last_entry: Dictionary = {}
## M3b: when the map left last was left: its id, hash and edit count then (the test compares them
## with the host's log).
var left_maps: Array[Dictionary] = []

## M3b: players on another map than the joiner's when it was welcomed, and edits of another map
## (malformed).
var others_on_welcome: int = 0
var wrong_map_edits: int = 0
## M6b: the players whose welcome state had a buff or a poison running (slot: Vitals.describe), for the results.
var effects_on_welcome: Dictionary = {}
## M4b: the combat of the loaded map and its view; enemy and shot messages received by map (a client
## only ever gets its own map's: tests check the other count stays 0); malformed ones.
var combat: NetCombat
var combat_view: CombatView
var enemy_msgs: Dictionary[int, int] = {}
var shot_msgs: Dictionary[int, int] = {}
var bad_combat: int = 0
## M5c: tiles flashed as purified (from the host's edits).
var purify_flashes: int = 0
## M9c: skills messages taken, the last one's host tick, malformed ones; the moving / up flags the own copy runs on, the host tick
## the copy stands for, and the newest host tick heard of (a state batch, an enemy batch, a skills message) with this client's
## tick when it came: the copy runs on to that host tick plus the client ticks since (not one step a client tick: two processes'
## clocks drift apart, and a copy ahead of the host would show a cooldown over that the host still counts).
var skills_msgs: int = 0
var skills_tick: int = -1
var bad_skills: int = 0
var skills_moving: bool = false
var skills_alive: bool = true
var skills_copy_tick: int = 0
var heard_tick: int = -1
var heard_at: int = 0
## How many of this machine's own ticks nothing has come from the host's (NetTransport.word_came), not even an answer to a ping: his game stands still, or
## the line is cut. Ticks, not time: while this game itself stood still it counted none. And the most there were, and how often he was told (waits).
var silent_ticks: int = 0
var silent_peak: int = 0
var waits_told: int = 0
## M10b: the host's prayer as this client has it (NetPrayer), prayer messages taken and malformed ones.
var prayer_net: NetPrayer = NetPrayer.new()
var prayer_msgs: int = 0
var bad_prayer: int = 0
## M11c: the world's collection as this client has it (the host's; one object for the session), collection messages taken and malformed
## ones, creature messages taken.
var collection: Collection
var _told: Dictionary[StringName, bool] = {}  # _tell_collection
var tally_msgs: int = 0
var bad_tally: int = 0
## format-29: the collection messages taken and the malformed ones (tally_msgs and bad_tally are the world message's).
var rows_msgs: int = 0
var bad_rows: int = 0
var wild_msgs: int = 0
## M12c: the world's progress as this client has it (the host's; one object for the session), and the tier changes it took.
var progress: WorldProgress
var tier_changes: int = 0
## 2-4a: the surface's hour as the last world message had it (null: none came yet).
var hour: NetProtocol.WorldState = null
## The hour message whose day's cells are in the progress (_run_day; null: none yet).
var _day_from: NetProtocol.WorldState = null
## How much came up wild on the surface since Main last looked (Morning.look), by family, the healing herbs by the first dungeon's entrance apart
## (Morning.BY_ENTRANCE): only a morning's edits put any there.
var sprung: Dictionary[StringName, int] = {}
## The hour message the clock last ran from (null: none yet) and the clock it showed then (unwrapped: _run_clock's hold).
var _clock_hour: NetProtocol.WorldState = null
var _clock_shown: int = 0
## 2-4a: the tiles the corruption took since the last tick, and how many in all; the process frame the world was hashed in last for an edit's
## log line, and the edits in that frame (altar2's raise sends hundreds at once).
var crept: Array[Vector2i] = []
var crept_tiles: int = 0
## 2-4a: the surface's seed-made ash zones (SurfaceGen.ash_zones_of: each surface the host sends is asked for them; made once a session).
var _ash_centres: Array[Vector3i] = []
var _ash_first: Dictionary[Vector2i, bool] = {}
## 2-4a: the small shrines' HP when the host was lost (NetCombat.ash_hp: Main._go_offline_combat plays on with them).
var ash_hp: Dictionary[Vector2i, int] = {}
## M13 review (begin_leave): leaving (a LEAVE request queued or sent), its frame's seq (0 = not numbered yet), ticks since it began, and
## how it ended ("confirmed": the host's inventory message for it came; "unconfirmed": Config.NET_LEAVE_WAIT_TICKS ran out; "host gone").
var leaving: bool = false
var leave_seq: int = 0
var leave_ticks: int = 0
var leave_end: String = ""
## The SWAP, STOW, SUIT and FILL requests sent and the tick each went, until the host's inventory message that acknowledges it comes (done or refused, there is
## one: SessionHost._swap, _stow, _suit, _fill, _refuse_op) or Config.NET_SWAP_WAIT_TICKS passed (its frame was lost for good).
var swaps: Dictionary[NetProtocol.InputFrame, int] = {}

var _last_state_tick: int = -1
var _edits_since_tick: int = 0


func _init(p_session: NetSession) -> void:
	s = p_session


func on_opened() -> void:
	connected_usec = Time.get_ticks_usec()
	s.log_event("connected", "to=%s:%d" % [s.options.join_address, s.options.port])
	if s.character != null:
		# M13b: the saved character first (the same reliable channel: the host has it when the hello comes); a new one sends none.
		var sheet: PackedByteArray = NetProtocol.encode_sheet(s.character)
		s.send_sheet(sheet)
		s.log_event("character", "name=%s %s sheet_bytes=%d" % [s.character.name, s.character.describe(), sheet.size()])
	s.send_style(NetProtocol.encode_style(s.local_look()))  # 2-4a: before the hello too
	s.know_deeds()
	s.send_sign(NetProtocol.encode_sign(s.options.character_name, NetProtocol.deed_byte(s.own_deed)))  # v21: the character's name ("" none), before the hello too
	s.send_hello(NetProtocol.encode_hello(NetProtocol.class_index(s.local_class())))


## Before a tick: the link simulation, and the connect timeout. False when the session ended.
func before_tick(now: int, start_ms: int) -> bool:
	s.link.poll(now)
	if not s.active and now - start_ms > int(Config.NET_CONNECT_TIMEOUT_SEC * 1000.0):
		if receiver.chunks == 0:
			s.end_session("failed: not admitted within %.0f s" % Config.NET_CONNECT_TIMEOUT_SEC, NetSession.EXIT_FAILED)
		else:  # admitted, but the world is too big or the link too slow for the timeout
			s.end_session("failed: world not complete within %.0f s (%d chunks, %d B so far)" % [
				Config.NET_CONNECT_TIMEOUT_SEC, receiver.chunks, receiver.bytes.size()], NetSession.EXIT_FAILED)
		return false
	return true


func on_server_disconnected() -> void:
	if s.bots.finish_wait >= 0 or s.bots.leave_wait >= 0:
		return
	if leaving:
		_end_leave("host gone")  # the host went before it confirmed: the character as the host last sent it
		return
	s.end_session("lost the host", NetSession.EXIT_FAILED)


## M13 review (README "M13b 나가기", Config.NET_LEAVE_WAIT_TICKS): leaving the host so that this machine's character file holds what the
## host holds. Every request this client sent runs on the host first: the local requests not sent yet are dropped (they never happened),
## a LEAVE request goes out in the next frame (frames run on the host in order: SessionHost._leave), and the session ends ("left": Main
## writes the character) once the host's inventory message acknowledges that frame (on_inventory) or after Config.NET_LEAVE_WAIT_TICKS
## (logged: what was in flight may then differ between the world file and the character). Meanwhile the player stands. Returns false when
## there is no host to leave yet (not admitted, no inventory from it: the caller ends at once; nothing of the character is written).
func begin_leave(why: String) -> bool:
	if leaving:
		return true
	if not s.active or s.over or s.local == null or inventories == 0:
		return false
	leaving = true
	leave_ticks = 0
	s.local_ops.clear()
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	f.op = NetProtocol.Op.LEAVE
	s.local_ops.append(f)
	s.log_event("leaving", "slot=%d why=%s" % [s.local.slot, why])
	return true


## M13 review: the leave is over (`how`: confirmed, unconfirmed, host gone): the session ends as "left" (Main writes the character).
func _end_leave(how: String) -> void:
	if not leave_end.is_empty():
		return
	leave_end = how
	s.log_event("left_host", "how=%s seq=%d ticks=%d" % [how, leave_seq, leave_ticks])
	s.end_session("left", NetSession.EXIT_OK)


# --- joining ---------------------------------------------------------------------------------

## A chunk of the world (before the welcome) or, M3b, of the map this player went to (before its map
## entry).
func on_world_chunk(payload: PackedByteArray) -> void:
	if s.over:
		return
	if not receiver.add(payload):
		_world_failed("bad world chunk: %s" % receiver.error)


## Admitted: build the world from the snapshot, check it, create the players.
func on_welcome(payload: PackedByteArray) -> void:
	if s.local != null or s.over:
		return
	var w: NetProtocol.Welcome = NetProtocol.decode_welcome(payload)
	if not w.ok or w.version != NetProtocol.VERSION:
		s.end_session(BAD_WELCOME, NetSession.EXIT_FAILED)
		return
	others_on_welcome = 0
	for info: NetProtocol.PlayerInfo in w.players:
		if info.state.slot != w.slot and info.state.map != Config.MAP_SURFACE:
			others_on_welcome += 1
	var t0: int = Time.get_ticks_usec()
	var data: WorldData = receiver.finish(w.chunk_count, w.packed_size, w.packed_md5, w.raw_size, w.world_md5,
		Config.MAP_SURFACE)
	if data == null:
		_world_failed(receiver.error)
		return
	_keep_progress(data)  # M12c: before the world is built (its light reads the tier)
	MapCam.asked = w.turned  # the host's, whatever this machine would have: he judges by it, and what is built reads it
	Combat.look_from(data)
	s.world.load_data(data)
	s.worlds[Config.MAP_SURFACE] = s.world
	s.world.show_rare_zone()  # M11c: from the snapshot, never from this machine's generator
	_keep_collection(data)
	world_build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	snapshot_bytes = w.packed_size
	snapshot_raw = w.raw_size
	snapshot_chunks = w.chunk_count
	receiver = WorldSnapshot.Receiver.new()
	s.edit_logs.clear()
	s.edit_log = EditLog.new()
	s.edit_log.base = w.edit_position
	# Diagnostic only: would this machine's generator have made the host's seed world? (The seed
	# comes with the snapshot.)
	var made: WorldData = SurfaceGen.generate(data.world_seed, data.size, Village.kind_of(data))
	s.generator_hash = made.content_hash()
	_ash_centres = made.ash_centres  # 2-4a
	data.ash_centres = _ash_centres
	_ash_first = made.ash_first
	data.ash_first = _ash_first
	host_generator_hash = w.generator_md5.hex_encode()
	generator_match = s.generator_hash == host_generator_hash
	QuietRooms.marks(data.world_seed, DungeonSet.under(data).sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)  # now, unseen: a moment's work (DayMark.asked)
	QuietRooms.of(data.world_seed, DungeonSet.under(data).sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)  # and 40 ms (DayVow.has_rooms, DayFights.find_rooms)
	for info: NetProtocol.PlayerInfo in w.players:
		var m: NetMember = _member_of(info)
		_came_in(m, info.state)
		if info.state.slot == w.slot:
			s.local = m
		else:
			_as_remote(m, info.state)
			m.interp.push(w.tick, info.state)
	if s.local == null or s.local.map_id != Config.MAP_SURFACE:
		s.end_session("failed: welcome without my player on the surface", NetSession.EXIT_FAILED)
		return
	_show_others()
	s.local.player.potions_on = true  # M6b: drinking and throwing in a session (the host decides the effect)
	s.local.player.skills_on = true  # M9c: the skill keys (the host decides), the HUD's skill row (the host's skills message)
	s.choice_on = w.choice_on
	s.local.player.skills.choice = &""
	_fill_choice()
	var me_player: Player = s.local.player
	me_player.party_provider = func() -> Array[Player]: return SessionHost.players_with(s, me_player)  # the near-cursor pick here
	s.local.player.farming_on = true  # M5c: farming, purifying and carrying the altar too (the host decides the result)
	s.local.player.purify_on = true
	s.local.player.capture_on = true  # M11c: the snare's click (the host decides)
	s.local.player.herd_provider = _mirror_herd
	prediction = Prediction.new()
	var me: NetProtocol.PlayerState = s.local.state()
	prediction.setup(s.world.data, me.pos, me.facing, 0)
	prediction.spawn_feet = s.world.spawn_point(w.slot)
	prediction.spawn_slot = w.slot  # M5c: the respawn follows the altar (Prediction.respawn_feet)
	for info: NetProtocol.PlayerInfo in w.players:
		if info.state.slot == w.slot and info.state.vitals != null:
			prediction.sim.vit = info.state.vitals.copy()
			prediction.base.vit = info.state.vitals.copy()
	_combat_on(Config.MAP_SURFACE, s.world)
	prayer_net.setup(data)  # M10b: the prayer's snapshot follows the welcome
	prayer_net.welcomed_at = w.tick  # M10-fix: older events of this slot are its former player's
	clock.observe(w.tick, Interpolation.RemoteClock.now_ticks())
	_last_state_tick = w.tick
	_swings_told = w.tick
	skills_copy_tick = w.tick  # M9c: the own skill state's copy starts at the welcome's host tick
	_heard(w.tick)
	s.active = true
	join_ms = (Time.get_ticks_usec() - connected_usec) / 1000.0
	var fields: Dictionary = SessionReport.fields_of(data)  # M5c: what the snapshot brought of the fields and the altar
	var crops: Dictionary = fields["crops"]
	var built: Dictionary = SessionReport.builds_of(data)  # M7c: and of the built pieces, doors, stumps, stations, chests (M7-rf: floors)
	s.log_event("welcome", ("slot=%d class=%s players=%d max=%d seed=%d edits=%d world=%s world_bytes=%d raw=%d " +
		"chunks=%d build_ms=%.1f join_ms=%.1f gatherables=%d drops=%d elsewhere=%d altar=%s tilled=%d crops=%d withered=%d " +
		"corrupted=%d walls=%d doors=%d open_doors=%d floors=%d stumps=%d stations=%d chests=%d chest_items=%d merchant=%s " +
		"shop=%s generator=%s") % [w.slot,
		s.local.class_id,
		s.members.size(), w.max_players, data.world_seed, s.edit_log.size(), data.content_hash().left(12), w.packed_size,
		w.raw_size, w.chunk_count, world_build_ms, join_ms, WorldItems.gatherable_cells(data).size(), data.drops.size(),
		others_on_welcome, "%d,%d" % [data.altar_rect.position.x, data.altar_rect.position.y] if data.altar_rect.has_area() else "none",
		fields["tilled"], crops.size(), fields["withered"], Purify.corrupted_count(data), built["walls"], built["doors"],
		built["open_doors"], built["floors"], built["stumps"], built["workbenches"] + built["anvils"] + built["relic_benches"], built["chest_count"],
		_chest_items(data), SessionReport.merchant_of(data), _stock_line(data), "match" if generator_match else "differs (local %s, host %s)" % [s.generator_hash.left(12), host_generator_hash.left(12)]])
	for info2: NetProtocol.PlayerInfo in w.players:
		if info2.state.vitals != null and info2.state.vitals.has_effects():
			effects_on_welcome[str(info2.state.slot)] = info2.state.vitals.describe()
	if not effects_on_welcome.is_empty():
		s.log_event("welcome_effects", JSON.stringify(effects_on_welcome))
	s.local_player_ready.emit(s.local.player)
	s.bots.mark("welcome")
	if w.bots_started:
		s.bots.start_bots()


## M3b: the host moved this player to another map and sent that map (its chunks came first): check
## and load it, move the players' nodes there, switch the prediction, show it.
func on_map_entry(payload: PackedByteArray) -> void:
	if not s.active or s.local == null or s.over:
		return
	var e: NetProtocol.MapEntry = NetProtocol.decode_map_entry(payload)
	if not e.ok or e.state.slot != s.local.slot:
		s.bad_messages += 1
		_world_failed("bad map entry")
		return
	var w: GameWorld = s.world_of(e.map)
	if w == null:
		_world_failed("no world for map %d" % e.map)
		return
	var t0: int = Time.get_ticks_usec()
	var data: WorldData = receiver.finish(e.chunk_count, e.packed_size, e.packed_md5, e.raw_size, e.world_md5, e.map)
	var error: String = receiver.error
	receiver = WorldSnapshot.Receiver.new()
	if data == null:
		_world_failed("map %d: %s" % [e.map, error])
		return
	var old: int = s.local.map_id
	var old_world: GameWorld = s.world_of(old)
	if old_world != null and old_world.data != null:
		left_maps.append({"map": old, "hash": old_world.data.content_hash(), "edits": s.log_for(old).size()})
		if left_maps.size() > Config.NET_STREAM_RECORDS_MAX:
			left_maps.pop_front()  # test results only (M3-fix: a client travelling all session long)
		s.log_event("map_left", "map=%s edits=%d world=%s" % [Config.MAP_NAMES[old], s.log_for(old).size(),
			old_world.data.content_hash().left(12)])
	_keep_progress(data)  # M12c: before the world is built
	w.load_data(data)
	_keep_collection(data)  # M11c
	crept.clear()
	if e.map == Config.MAP_SURFACE:
		w.show_rare_zone()
		data.ash_centres = _ash_centres  # 2-4a
		data.ash_first = _ash_first
		if w.lighting != null:
			w.lighting.daylight_shown = -1.0  # its torches are new ones: shown the hour again (Main._show_daylight)
	s.edit_logs.erase(old)
	s.edit_logs.erase(e.map)
	s.log_for(e.map).base = e.edit_position
	s.local.map_id = e.map
	NetSession.move_player_node(s.local, w)
	s.local.player.set_world(data, e.state.pos)
	for slot: int in s.members:
		if s.members[slot] != s.local:
			NetSession.move_player_node(s.members[slot], w)
			s.members[slot].player.data = data  # theirs too: who is on this map with me is an ally to pick, his light and his steps are the map's
	prediction.switch_map(data, e.map, e.state)
	_show_predicted(false)
	_show_others()
	_combat_on(e.map, w)
	prayer_net.clear(s)  # M10b: the surface's prayer is shown again from its snapshot (after an entry to the surface)
	if e.map == Config.MAP_SURFACE:
		prayer_net.setup(data)
	map_entries += 1
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	last_entry = {"map": e.map, "bytes": e.packed_size, "raw": e.raw_size, "chunks": e.chunk_count,
		"edit_position": e.edit_position, "build_ms": ms}
	s.log_event("map", ("entered map=%s world=%s bytes=%d raw=%d chunks=%d edits=%d drops=%d torches=%d cracked=%d merchant=%s " +
		"shop=%s build_ms=%.1f boss=%s progress=%s") % [Config.MAP_NAMES[e.map], data.content_hash().left(12), e.packed_size, e.raw_size,
		e.chunk_count, e.edit_position, data.drops.size(), data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH),
		_cracked(data), SessionReport.merchant_of(data), _stock_line(data), ms,
		data.boss_site.describe().replace(" ", "|") if data.boss_site != null else "none", progress.describe().replace(" ", "|")])
	s.local_map_changed.emit(e.map)


## M8b: the shop's stock of `data` as one word (the counts left in Shop.offers() order, "/" between: "3/3/2/10/5/1/1/1/1/1/1/3/4"),
## "none" without a shop.
static func _stock_line(data: WorldData) -> String:
	if data.shop == null:
		return "none"
	var parts: PackedStringArray = []
	for b: int in data.shop.stock_bytes():
		parts.append(str(b))
	return "/".join(parts)


## M7c: the items lying in every chest of `data` (the stacks' counts summed).
static func _chest_items(data: WorldData) -> int:
	var n: int = 0
	for key: Vector2i in data.chests:
		for st: ItemStack in data.chests[key].slots:
			if st != null:
				n += st.count
	return n


static func _cracked(data: WorldData) -> int:
	var n: int = 0
	for c: Vector2i in Walls.wall_cells(data):
		if Walls.hits_at(data, c) > 0:
			n += 1
	return n


## The other players: shown where their state is on this client's map, hidden elsewhere.
func _show_others() -> void:
	for slot: int in s.members:
		var m: NetMember = s.members[slot]
		if m != s.local:
			m.player.visible = m.map_id == s.local.map_id


func _world_failed(why: String) -> void:
	s.log_event("world_mismatch", why)
	s.end_session("world mismatch: %s" % why, NetSession.EXIT_WORLD_MISMATCH)


## M13b: a class_taken refusal says which classes are taken (and so which are free: another character of a free class can join), a
## character refusal why the host would not take the character; both go to the console as one line for the person at this machine.
func on_refused(payload: PackedByteArray) -> void:
	if s.over:
		return
	var r: NetProtocol.RefusalMsg = NetProtocol.decode_refusal_msg(payload)
	refused_reason = r.name
	refused_taken = r.taken
	refused_why = r.why
	if r.name == "class_taken":
		s.log_event("refused_class", "this character's class (%s) is already played in this session; taken: %s; pick a character of a free class: %s" % [
			s.local_class(), ", ".join(r.taken), r.describe().get_slice("free: ", 1).trim_suffix(")")])
	elif r.name == "character":
		s.log_event("refused_character", "the host did not take your character: %s" % r.why)
	s.end_session("refused: %s" % r.describe(), NetSession.EXIT_REFUSED)


## The member a player info (a welcome's, a joined's) tells of, added to the session: its class, where it stands, its colours and
## (format-29) what it is seen to wear.
func _member_of(info: NetProtocol.PlayerInfo) -> NetMember:
	var m: NetMember = s.add_member(info.state.slot, 0, NetProtocol.class_name_of(info.class_index), info.state.pos,
		info.state.facing, info.state.map, info.look)
	m.worn_look = info.worn
	return m


## format-29: a player's worn look changed (the worn message). One of another size, or of a player who is not here, is counted and dropped.
func on_worn(payload: PackedByteArray) -> void:
	if not s.active:
		return
	var w: Vector2i = NetProtocol.decode_worn(payload)
	if w.x < 0 or not s.members.has(w.x):
		s.bad_messages += 1
		return
	s.members[w.x].worn_look = w.y


## v29: an elite the local player fought fell. One of another size or kind is counted and dropped.
func on_your_elite(payload: PackedByteArray) -> void:
	if not s.active:
		return
	var kind: StringName = NetProtocol.decode_your_elite(payload)
	if kind.is_empty():
		s.bad_messages += 1
		return
	s.elite_counted.emit(kind)


func on_joined(payload: PackedByteArray) -> void:
	if not s.active or s.bots.finish_wait >= 0:
		return
	var info: NetProtocol.PlayerInfo = NetProtocol.decode_info(payload)
	if info == null or payload.size() != NetProtocol.info_size_at(payload, 0) or s.members.has(info.state.slot):
		s.bad_messages += 1
		return
	var m: NetMember = _member_of(info)
	_came_in(m, info.state)
	_as_remote(m, info.state)
	m.interp.push(maxi(_last_state_tick, 0), info.state)
	if combat != null:
		combat.forget_player(m.slot)  # M9 review: nothing a former holder of the slot left (a ward, a ring following it)
	var name: String = s.names.get(m.slot, "")
	s.log_event("joined", "slot=%d class=%s players=%d name=%s" % [m.slot, m.class_id, s.members.size(), name])
	s.room_changed.emit(true, name, m.class_id)  # playtest together-7 (the roster came just before)


## Playtest together-7 (v21): everyone's names (to a joiner after its welcome, to the others before a joined). One that does not read is
## counted and dropped.
func on_roster(payload: PackedByteArray) -> void:
	if s.over:
		return
	var r: NetProtocol.RosterMsg = NetProtocol.decode_roster(payload)
	if not r.ok:
		s.bad_messages += 1
		return
	s.names = r.names
	s.deeds = r.deeds
	var parts: PackedStringArray = []
	for slot: int in s.names:
		parts.append("%d:%s" % [slot, s.names[slot]])
	s.log_event("roster", "names=%s" % ",".join(parts))
	if s.active:
		s.say_deeds(r.fresh)


## Playtest night-6 (v21): where this player's death bag fell (as it died; Main's dead screen and respawn note). One that does not read is
## counted and dropped.
func on_stash(payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	var m: NetProtocol.StashMsg = NetProtocol.decode_stash(payload, DungeonSet.under(s.world_of(Config.MAP_SURFACE).data))
	if not m.ok:
		s.bad_messages += 1
		return
	s.log_event("stash", "map=%d at=%d,%d" % [m.map, m.cell.x, m.cell.y])
	s.death_bag.emit(m.map, m.cell)


## A player seen for the first time has the HP it has: nothing struck it just now (Player.entered).
static func _came_in(m: NetMember, state: NetProtocol.PlayerState) -> void:
	m.player.vitals = state.vitals_or_full()
	m.player.entered()


## Another player: drawn from received states (Interpolation), holding what they say.
func _as_remote(m: NetMember, state: NetProtocol.PlayerState) -> void:
	m.interp = Interpolation.new()
	m.player.held_from_state = true
	m.player.state_held = state.held


func on_left(payload: PackedByteArray) -> void:
	# After "finish" the player list is frozen: clients that already left must stay in the result.
	if not s.active or s.bots.finish_wait >= 0:
		return
	if payload.size() != 1 or not s.members.has(payload[0]) or s.members[payload[0]] == s.local:
		s.bad_messages += 1
		return
	var class_id: String = s.members[payload[0]].class_id
	var name: String = s.names.get(payload[0], "")
	s.remove_member(payload[0])
	s.names.erase(payload[0])
	s.deeds.erase(payload[0])
	if combat != null:
		combat.forget_player(payload[0])  # M9 review: its ward and what followed it go with it
	prayer_net.forget(payload[0])  # M10b: its zeal and its meditation
	s.log_event("left", "slot=%d players=%d name=%s" % [payload[0], s.members.size(), name])
	s.room_changed.emit(false, name, class_id)  # playtest together-7


## A numbered edit of the map this client is on (M3b: an edit of another map is malformed: the host
## sends a map's edits only to the players on it, and only after their map entry).
func on_edit(payload: PackedByteArray) -> void:
	if not s.active:
		return
	var decoded: Array = EditLog.decode_one(payload)
	var index: int = decoded[0]
	if index < 0:
		s.bad_messages += 1
		return
	var edit: EditLog.WorldEdit = decoded[1]
	var map: int = decoded[2]
	var w: GameWorld = s.world_of(map)
	if map != s.local_map() or w == null or w.data == null:
		s.bad_messages += 1
		wrong_map_edits += 1
		return
	var log: EditLog = s.log_for(map)
	if index != log.size():
		s.bad_messages += 1
	# M5c: a corrupted tile made clean is purified ground: it flashes here as on the host (world/purify_view.gd).
	var corrupted: bool = edit.kind == EditLog.Kind.CELL and edit.layer == WorldData.Layer.CORRUPTION and Purify.is_corrupted(w.data, edit.cell)
	var purifies: bool = corrupted and edit.value == 0
	var creeps: bool = map == Config.MAP_SURFACE and edit.kind == EditLog.Kind.CELL and edit.layer == WorldData.Layer.CORRUPTION \
		and edit.value != 0 and not corrupted
	var altar: Rect2i = w.data.altar_rect
	if w.cave != null:
		w.cave.batch_frame()  # loop 12-23: a miner's strike is up to nine walls, one message each
	if w.apply_edit(edit):
		log.skip()  # audit 12-11 #64: counted, not kept
		s.note_edit(edit, map)
		if w.data.altar_rect != altar and combat != null and combat.arena != null and combat.arena.data == w.data:
			combat.arena.safe = SafeZone.for_world(w.data)  # lifted or put down: the bolts and charges drawn here stop at its light now
		if map == Config.MAP_SURFACE and edit.kind == EditLog.Kind.CELL and edit.layer == WorldData.Layer.VEGETATION \
				and not WorldItems.gatherable_for(edit.value).is_empty():
			var kin: StringName = WildGrowth.family(WorldItems.gatherable_for(edit.value))
			if WildGrowth.is_by_entrance(w.data, edit.cell, edit.value):
				kin = Morning.BY_ENTRANCE
			elif Reclaimed.is_kind(WorldItems.gatherable_for(edit.value)) and Reclaimed.ground_of(w.data, edit.cell) != Walls.NO_CELL:
				kin = Reclaimed.GREW
				var by: Vector2i = Reclaimed.ground_of(w.data, edit.cell)
				sprung[Reclaimed.AT] = by.y * w.data.size.x + by.x
			sprung[kin] = sprung.get(kin, 0) + 1
		if creeps:
			crept.append(edit.cell)  # 2-4a: the spread's: shown with the tick's others (_show_crept)
			crept_tiles += 1
		if purifies and w.purify_view != null:
			w.purify_view.flash([edit.cell] as Array[Vector2i])
			purify_flashes += 1
	else:
		s.bad_messages += 1
	_edits_since_tick += 1
	if _edits_since_tick <= EDIT_LINES_PER_TICK:
		s.log_event("edit", "%s index=%d map=%d world=%s" % [edit.describe(), index, map, s.edit_hash_text(w.data)])


## Every tick: the edits past EDIT_LINES_PER_TICK since the last one as one line, with the map this client is on as they left it.
func _log_unlisted() -> void:
	var unlisted: int = _edits_since_tick - EDIT_LINES_PER_TICK
	_edits_since_tick = 0
	var w: GameWorld = s.world_of(s.local_map())
	if unlisted > 0 and w != null and w.data != null:
		s.log_event("edits", "unlisted=%d map=%d index=%d world=%s" % [unlisted, s.local_map(), s.log_for(s.local_map()).size() - 1,
			w.data.content_hash().left(12)])


## 2-4a: the tiles the corruption took since the last tick shimmer (the offline spread's, Main.step_spread), and Main hears of them.
func _show_crept() -> void:
	if crept.is_empty():
		return
	var cells: Array[Vector2i] = crept
	crept = []
	var w: GameWorld = s.view_world()
	if w != null and w.purify_view != null:
		w.purify_view.creep(cells)
	s.spread_crept.emit(cells)


## 2-4a: the surface's clock by the host's time now (NetSession.day: Main's, drawn by it), from the last world message's hour. Review (12-11):
## host_now() steps back a tick or two when a state batch comes late (heard after this client ran past its tick), which near a phase's edge
## showed the phase twice (Main says the evening twice): a step back of at most Config.NET_CLOCK_HOLD_TICKS holds the clock where it was until the
## host's time passes it. Review (12-12): a new hour message too (the host sends one at each phase's edge, so the late batch's frame can bring
## it), the step measured round the day (the dawn's end wraps the host's clock to 0); a longer step back is taken, and a pinned clock as it is.
func _run_clock() -> void:
	if hour == null:
		return
	_run_day()
	if s.day == null:
		return
	s.day.pinned = hour.pinned
	var at: int = hour.clock + (0 if hour.pinned else host_now() - hour.tick)
	var back: int = posmod(_clock_shown - at, DayClock.cycle())
	if _clock_hour != null and not hour.pinned and back > 0 and back <= Config.NET_CLOCK_HOLD_TICKS:
		at = _clock_shown
	_clock_hour = hour
	_clock_shown = at
	s.day.set_ticks(at)


## The day of the world, into this client's copy of the progress (what the sky, the villagers and the merchant go by here): the one last told and
## the dawns since, by the host's time, so that it changes as the clock turns over and not with a message that is on its way. It never goes back
## (host_now does by a tick or two). What the host told of that day (who was served, the money spent) is taken once it is that day here.
func _run_day() -> void:
	if progress == null:
		return
	progress.people = s.members.size()
	var now: int = day_at(hour, host_now())
	if now > progress.day:
		progress.begin_day(now)
	if hour == _day_from or hour.day != progress.day:
		return
	_day_from = hour
	progress.day_tier = hour.day_tier
	progress.served.clear()
	for i: int in VillagerTalk.IDS.size():
		if (hour.served & (1 << i)) != 0:
			progress.served.append(VillagerTalk.IDS[i])
	progress.bought.clear()
	for i: int in hour.bought.size():
		if hour.bought[i] > 0:
			progress.bought[Config.SHOP_LANES.keys()[i]] = hour.bought[i]
	progress.revision += 1


## When the pilgrim of day `p_day` set out, as the host told it (0: he has not; Pilgrim.follow).
func pilgrim_from(p_day: int) -> int:
	return hour.set_out if hour != null and hour.day == p_day else 0


## The evening of lamps of day `p_day` as the host told of it (0: none; LampEvening.word).
func lamps_on(p_day: int) -> int:
	return hour.lamps if hour != null and hour.day == p_day else 0


## The day it is at the host's tick `now` when message `told` said the hour at its own tick (a clock that stands still brings none).
static func day_at(told: NetProtocol.WorldState, now: int) -> int:
	var gone: int = 0 if told.pinned else now - told.tick
	return clampi(told.day + floori((told.clock + gone) / float(DayClock.cycle())), 1, WorldProgress.DAY_MAX)


## The own inventory as the host has it after frame `ack`; hotbar selections the host has not handled
## yet (frames after `ack`, and requests not sent yet) stay selected.
func on_inventory(payload: PackedByteArray) -> void:
	if not s.active or s.local == null:
		return
	if s.options.test_lag_inventory:
		# M13 review, test only (--test-lag-inventory with --net-lag): the host's inventory messages come half the round trip late too,
		# in order (LinkSim.delay, a reliable message's way), so a test can leave with a request's answer still on its way.
		s.link.delay(_take_inventory_message.bind(payload), Time.get_ticks_msec())
		return
	_take_inventory_message(payload)


func _take_inventory_message(payload: PackedByteArray) -> void:
	if not s.active or s.local == null:
		return
	var inv: NetProtocol.InventoryState = NetProtocol.decode_inventory(payload)
	if not inv.ok:
		s.bad_messages += 1
		return
	inventories += 1
	var mine: Inventory = s.local.player.inventory
	var selected: int = inv.selected
	if prediction.last_select != null and prediction.last_select.seq > inv.ack:
		selected = prediction.last_select.slot  # loop 12-24: also one a state acknowledged first (this message was lost and sent again)
	for q: NetProtocol.InputFrame in s.local_ops:
		if q.op == NetProtocol.Op.SELECT:
			selected = q.slot
	var had: Dictionary[StringName, int] = _bottles_held()
	take_inventory(mine, inv, selected)
	_count_bottles(had)
	for asked: NetProtocol.InputFrame in swaps.keys():
		if asked.seq <= inv.ack:
			swaps.erase(asked)
	if leaving and leave_seq > 0 and inv.ack >= leave_seq:
		_end_leave("confirmed")  # M13 review: the host ran the LEAVE frame (and every request before it): this is the character


## The bottles and dishes the own player began to drink, throw or pour and has not been told the end of: [which, till what tick the host's bag may still
## say so], the oldest first. A slow line has the next begun before the last is answered.
var _bottles: Array[Array] = []


## How many of each he holds, before the host's bag is taken over.
func _bottles_held() -> Dictionary[StringName, int]:
	_bottles = _bottles.filter(func(b: Array) -> bool: return b[1] >= s.tick)
	var out: Dictionary[StringName, int] = {}
	for b: Array in _bottles:
		var id: StringName = b[0]
		out[id] = s.local.player.inventory.count_of(id)
	return out


## He held `had` before this message: as many fewer, as many has he used (Player.bottles_used, what a vow asks). A use the host refused takes none.
func _count_bottles(had: Dictionary[StringName, int]) -> void:
	for id: StringName in had:
		for n: int in had[id] - s.local.player.inventory.count_of(id):
			var at: int = _bottles.find_custom(func(b: Array) -> bool: return b[0] == id)
			if at < 0:
				break
			_bottles.remove_at(at)
			s.local.player.bottles_used += 1


## Whether SWAP, STOW, SUIT or FILL request `f` was sent and is not answered yet (NetSession.swap_waits).
func swap_waits(f: NetProtocol.InputFrame) -> bool:
	for asked: NetProtocol.InputFrame in swaps:
		if asked.same_request(f) and s.tick - swaps[asked] < Config.NET_SWAP_WAIT_TICKS:
			return true
	return false


## The host's inventory `inv` into `mine` with hotbar slot `selected`. M6b: what it holds counts as had here (the
## recipes' unlock, Inventory.seen) before the load tells the crafting panel to read it again. M7c: the stacks keep the
## host's durability, and the armour worn is the host's. format-29: and what is worn on the five other parts, and whether the hat is hidden.
static func take_inventory(mine: Inventory, inv: NetProtocol.InventoryState, selected: int) -> void:
	for st: ItemStack in inv.stacks:
		if st != null:
			mine.seen[st.id] = true
	if inv.armor != null:
		mine.seen[inv.armor.id] = true
	for id: StringName in inv.seen:
		mine.seen[id] = true  # M13b: the host's (what the character file keeps)
	mine.armor = inv.armor.copy() if inv.armor != null else null
	for i: int in mine.worn.size():
		mine.worn[i] = inv.worn[i].copy() if i < inv.worn.size() and inv.worn[i] != null else null
		if mine.worn[i] != null:
			mine.seen[mine.worn[i].id] = true
	mine.hide_hat = inv.hide_hat
	mine.load_state(inv.stacks, selected)


# --- movement --------------------------------------------------------------------------------

func on_state(payload: PackedByteArray) -> void:
	if not s.active:
		return
	s.link.pass_through(_apply_states.bind(payload), Time.get_ticks_msec())


## Reliable, and as late as the rest: one that came sooner would set the clock ahead (RemoteClock), and every friend's picture would skip ticks and go back.
func on_keyframe(payload: PackedByteArray) -> void:
	if not s.active:
		return
	s.link.delay(_apply_states.bind(payload), Time.get_ticks_msec())


func _apply_states(payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	var batch: NetProtocol.StateBatch = NetProtocol.decode_states(payload)
	if not batch.ok:
		s.bad_messages += 1
		return
	if batch.tick <= _last_state_tick:
		stale_batches += 1
		return
	_last_state_tick = batch.tick
	clock.observe(batch.tick, Interpolation.RemoteClock.now_ticks())
	_heard(batch.tick)
	for st: NetProtocol.PlayerState in batch.states:
		if st.slot == s.local.slot:
			# M3b: a state on another map than the loaded one (the host moved this player, its map entry
			# is still on the way) is skipped by the prediction.
			var off: int = prediction.vitals_corrections
			if prediction.reconcile(st) >= 0.0:
				_show_predicted(false)
				_hear_cut(st)
				_tell_swings(batch.tick, st.ack)
				if combat != null:
					combat.handled(st.ack, batch.tick, _struck_with(st))
				_tell_lead(batch.tick, st.ack)
			if prediction.vitals_corrections > off:
				s.log_event("vitals_correction", prediction.last_vitals_mismatch)
			if st.map == s.local.map_id and s.local.player.carrying_altar != st.carrying:
				s.local.player.set_carrying_altar(st.carrying)  # M5c: the host says this player carries the altar (or not)
		elif s.members.has(st.slot) and s.members[st.slot].interp != null:
			s.members[st.slot].interp.push(batch.tick, st)
			s.members[st.slot].map_id = st.map


## With which of this player's frames the blow he reels from or lies down by landed, by host state `st` of him (-1: he does neither).
static func _struck_with(st: NetProtocol.PlayerState) -> int:
	if st.vitals == null:
		return -1
	if st.vitals.life == Vitals.Life.DOWN:
		return st.ack - st.vitals.life_ticks
	return st.ack - (Config.HURT_TICKS - st.vitals.hurt_ticks) if st.vitals.hurt_ticks > 0 else -1


## Host state `st` of the local player: the skill it started (_cut_skill) is over there. With a fresh hit that landed before the skill's impact
## frame it was cut (nothing spent), and the skill line says so.
func _hear_cut(st: NetProtocol.PlayerState) -> void:
	if _cut_skill.is_empty() or st.ack < _cut_seq:
		return
	var impact: int = Player.impact_tick_of(_cut_skill, _cut_anim)
	if st.action == _cut_anim:
		if st.action_tick >= impact:
			_cut_skill = &""  # it landed
		return
	var hurt: int = st.vitals.hurt_ticks if st.vitals != null else 0
	var ran: int = st.ack - _cut_seq - (Config.HURT_TICKS - hurt)  # its ticks when the hit landed
	if hurt > 0 and st.vitals.life == Vitals.Life.ALIVE and ran >= 0 and ran < impact:
		s.local.player._refuse_skill(_cut_slot, _cut_skill, Skills.WHY_CUT)
	_cut_skill = &""


## Audit 12-11 #52: a hotbar selection whose frame just fell out of the frames a packet carries (Config.NET_MAX_FRAMES_PER_PACKET: a long
## upstream dropout) unacknowledged would be lost for good (an accepted SELECT is not answered, and the host's next inventory message would
## put the hotbar back): the current selection is asked again, unless a newer one is pending or waiting. A frame passes that place once.
func _select_again(frame: NetProtocol.InputFrame) -> void:
	if frame == null or leaving:
		return
	var i: int = prediction.pending.size() - Config.NET_MAX_FRAMES_PER_PACKET - 1
	if i < 0:
		return
	var old: NetProtocol.InputFrame = prediction.pending[i].frame
	if old.op != NetProtocol.Op.SELECT or not prediction.pending_ops(NetProtocol.Op.SELECT, old.seq).is_empty():
		return
	for q: NetProtocol.InputFrame in s.local_ops:
		if q.op == NetProtocol.Op.SELECT:
			return
	var again: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	again.op = NetProtocol.Op.SELECT
	again.slot = s.local.player.inventory.selected
	s.queue_op(again)
	s.log_event("select_again", "slot=%d seq=%d" % [again.slot, old.seq])


## The own player as predicted (`tick`: this tick's step, drawn from the tick's start).
func _show_predicted(tick: bool) -> void:
	var me: Player = s.local.player
	var st: PlayerSim = prediction.sim
	if st.vit.alive() and not me.vitals.alive():
		me.felled_by = &""  # up again: the next fall may be seen before what it was by is heard (on_shots)
	me.show_state(st.pos, st.facing, st.walking, tick, st.action, st.action_tick, st.vit, st.channel_tick)
	me.action_cell = st.action_cell
	me.action_aim = st.action_aim
	me.channel_cell = st.channel_cell
	me.refresh_aim()


## This player's swings by hand that came down here, by their frames, until the host has handled those as far as this machine knows; and the host tick
## of the last state that told how far it had.
var _swings: Dictionary[int, NetCombat.OwnBlow] = {}
var _swings_told: int = 0
var _swings_ack: int = 0  # his last frame it had handled by then
## The walls his pickaxe or his slam came down on, by tile: when (this machine's ticks). PROVISIONAL: what falls there within DUG_TICKS fell to him.
var _dug: Dictionary[Vector2i, int] = {}
const DUG_TICKS: int = 60


func _note_swing(me: Player, frame: NetProtocol.InputFrame) -> void:
	if frame == null or me.action_anim < 0 or me.action_tick != Player.impact_tick_of(me.action_item, me.action_anim):
		return
	var meets: int = combat.meets(me, clock.host_tick_at(Interpolation.RemoteClock.now_ticks()), prediction.pending.size()) if combat != null else -1
	if meets >= 0:
		Feel.foreseen(me, meets)
	if Skills.is_skill(me.action_item):
		if me.action_item == Skills.GROUND_SLAM and Collection.boon(me):
			for c: Vector2i in Mining.quaked(me.data, me.sim_position, Config.COLLECTION_QUAKE_PX):
				_dug[c] = s.tick
		return
	if me.action_anim == RigData.Anim.PICKAXE:
		for c: Vector2i in Mining.struck(me.data, me.sim_position, me.class_id(), me.action_cell):
			_dug[c] = s.tick
	var a: Combat.Attack = Combat.attack_of(me, me.action_item)
	var bites: bool = combat != null and Talents.bites_for(me) > 0
	if a != null and a.kind == Combat.Kind.MELEE:
		_swings[frame.seq] = NetCombat.OwnBlow.by_hand(me.sim_position, Combat.aim_vector(me.action_aim), a)
		_swings[frame.seq].slip = combat.slipped_at if bites else -1
		_swings[frame.seq].tick = _swings_told + frame.seq - _swings_ack
	elif a != null and bites:
		_spend_slip(me)  # what is let go takes it along


## docs/design/gear-late.md "가": the ticks his next blow bites yet (Talents.slipped; the light before his hand), as the host will have it when it comes to
## what he does now: the host says when a blow passed through him (NEAR_MISS), and his frame of this tick is handled at its tick `s.tick + _lead`, the most of
## the last LEADS its states told. So on an even line no light is left that would not bite; it goes out a few ticks early. A swing takes it once it is seen to
## have met somebody.
const LEADS: int = 6
var _lead: int = 0
var _leads: Array[int] = []
var _made: Dictionary[int, int] = {}  # his frames the host has not told of yet, by number: this machine's tick


func _count_slip(me: Player, frame: NetProtocol.InputFrame) -> void:
	if frame != null:
		_made[frame.seq] = s.tick
	if me.talents == null:
		return
	if combat == null or _leads.is_empty():  # nothing he did has been told of yet: how far the host is ahead is not known
		me.talents.slipped = 0
		return
	if combat.slipped_at >= 0 and combat.bit_slip == combat.slipped_at:
		_spend_slip(me)
	me.talents.slipped = maxi(combat.slipped_at + Config.TALENT_SLIP_TICKS - s.tick - _lead, 0) if combat.slipped_at >= 0 else 0


## How many ticks older than the host will be when it comes to what he does now are the foes this machine shows (HeldBlow.late); 0: not known yet.
func _behind() -> int:
	return clampi(s.tick + _lead - ceili(combat.drawn_at()), 0, Config.NET_TICK_RATE) if combat != null and not _leads.is_empty() else 0


func _spend_slip(me: Player) -> void:
	combat.slipped_at = -1
	me.talents.spend()


func _tell_lead(tick: int, ack: int) -> void:
	if _made.has(ack):
		_leads.append(tick - _made[ack])
		_leads = _leads.slice(-LEADS)
		_lead = _leads.max()
	for seq: int in _made.keys():
		if seq <= ack:
			_made.erase(seq)


## Whether the wall at tile `c`, which takes a blow now, was struck by this player.
func dug(c: Vector2i) -> bool:
	var at: int = _dug.get(c, -DUG_TICKS - 1)
	return s.tick - at <= DUG_TICKS


## The host had handled this player's frames up to `ack` at its tick `tick`: when it saw his swings come down (he acts: a frame a tick. Frames that came late run several in one:
## a swing the state before did not know came down after it).
func _tell_swings(tick: int, ack: int) -> void:
	for seq: int in _swings.keys():
		if seq > ack:
			_swings[seq].tick = tick + seq - ack
			continue
		if combat != null:
			combat.struck_by_hand(_swings[seq], maxi(tick - (ack - seq), _swings_told + 1))
		_swings.erase(seq)
	_swings_told = tick
	_swings_ack = ack


## R89: the earth dust shows its ore on the machine of the one who uses it (Main._on_action_impact): the predicted action's effect frame, once.
## A use the host refused has ended by then (reconciled).
var _dust_anim: int = -1


func _feel_dust(me: Player, f: NetProtocol.InputFrame) -> void:
	var st: PlayerSim = prediction.sim
	if f.anim >= 0 and f.item == Dust.EARTH and st.action == f.anim and st.action_tick == 0:
		_dust_anim = f.anim
	if _dust_anim < 0:
		return
	if st.action != _dust_anim:
		_dust_anim = -1
	elif st.action_tick >= Purify.impact_tick():
		_dust_anim = -1
		me.action_impact.emit(Dust.EARTH, st.action, st.action_cell)


## His own torch leaves his hand here at once (view only): the host's edit puts it there, or nothing does (TorchThrow.Flight.over).
var _throws_torch: bool = false


func _feel_torch(me: Player, f: NetProtocol.InputFrame) -> void:
	var st: PlayerSim = prediction.sim
	if f.anim >= 0 and st.action == f.anim and st.action_tick == 0:
		_throws_torch = f.op == NetProtocol.Op.THROW and f.item == TorchThrow.TORCH
	if not _throws_torch:
		return
	if st.action != RigData.Anim.THROW:
		_throws_torch = false
	elif st.action_tick >= Player.impact_tick_of(TorchThrow.TORCH, st.action):
		_throws_torch = false
		if TorchThrow.refusal(me.data, me.sim_position, st.action_cell).is_empty():
			s.torch_let_go.emit(me.data.map_id, Combat.body_point(me.sim_position), st.action_cell, true, 0)


## And his own arrow or light the bow or the staff, his bottle his hand (NetCombat.let_go).
var _throws_to: Vector2 = Vector2.ZERO
var _throws_after: int = NetProtocol.NO_SLOT


func _feel_shot(me: Player, frame: NetProtocol.InputFrame) -> void:
	if frame == null:
		return
	if frame.op == NetProtocol.Op.THROW:
		_throws_to = frame.throw_to
		_throws_after = frame.pick
	if combat != null and me.action_anim >= 0 and me.action_tick == Player.impact_tick_of(me.action_item, me.action_anim):
		combat.let_go(me, me.action_item, me.action_aim, frame.seq, _throws_to, _throws_after)


## Whether the guest is to be told that he waits for the host's answer (HostWait): in the session, and nothing has come for so long.
func waits() -> bool:
	return heard_tick >= 0 and not leaving and silent_ticks >= Config.NET_WAIT_TICKS


## Every tick: whether anything `came` from the host's machine since the last one.
func count_silence(came: bool) -> void:
	var waited: bool = waits()
	silent_ticks = 0 if came else silent_ticks + 1
	silent_peak = maxi(silent_peak, silent_ticks)
	if waits() and not waited:
		waits_told += 1
		s.log_event("host", "silent for %d ticks" % silent_ticks)
	elif waited and not waits():
		s.log_event("host", "answers again")


func tick(action: NetBot.Action) -> void:
	_log_unlisted()
	var me: Player = s.local.player
	if leaving:
		# M13 review (begin_leave): the player stands and asks nothing new; only the LEAVE frame (and the frames before it) go out.
		leave_ticks += 1
		if leave_ticks > Config.NET_LEAVE_WAIT_TICKS:
			_end_leave("unconfirmed")
			return
		var still: NetBot.Action = NetBot.Action.new()
		still.mouse = action.mouse
		action = still
	# M9c: the own skill state as the host last sent it, run on here by its rule up to the host's time as heard (the host runs the
	# same copy, _send_skills).
	_run_skills_copy(me)
	me.meal.follow(me, host_now())
	me.meal.look(me, s.bots.arena_here())
	prayer_net.tick(s, host_now())  # M10b: the prayer's ages, the meditations, every player's zeal
	_run_clock()  # 2-4a
	_show_crept()
	me.throws_far = action.far
	me.strolls = action.strolls
	me.held_blow.late = _behind()  # for this frame alone: who leaves and plays on by himself is not late
	var f: NetProtocol.InputFrame = me.make_frame(action.dir, action.mouse, action.aiming, action.use_pressed,
		action.use_held, action.dash, action.interact, action.skill, action.skill_slot, action.drink)  # M9c: the keys 2 3 R too
	me.held_blow.late = 0
	SessionHost.note_pick(s, f)  # M9 review: the ally this machine's ring showed goes with a SKILL / THROW
	prayer_net.attach_local(me, f, s.tick)  # M10b: praying, no move; a key in its window = the ANSWER
	SessionHost.attach_local_op(s, me, f, action)
	if f.op != NetProtocol.Op.NONE:
		s.request_made.emit(f)  # 2-3
	me.tell_draw(f)
	if f.cuts:
		me.owe()
	var frame: NetProtocol.InputFrame = prediction.step_frame(f, me.dash_cost())
	me.strolls = f.strolls  # as far as the host is told: his picture goes as he does
	_select_again(frame)
	if frame != null and frame.op == NetProtocol.Op.LEAVE:
		leave_seq = frame.seq  # M13 review: the host's inventory message acknowledging this frame ends the leave (on_inventory)
	elif frame != null and frame.op in [NetProtocol.Op.SWAP, NetProtocol.Op.STOW, NetProtocol.Op.SUIT, NetProtocol.Op.FILL]:
		swaps[frame] = s.tick
	var begun: bool = f.anim >= 0 and prediction.sim.action == f.anim and prediction.sim.action_tick == 0
	if begun:
		me.plays(f)
	_show_predicted(true)
	me.pay_owed()
	me.look_on(f)
	_feel_dust(me, f)
	_feel_torch(me, f)
	_feel_shot(me, frame)
	_count_slip(me, frame)
	_note_swing(me, frame)
	if prediction.step_events & PlayerSim.CHANNEL_DONE:
		me.channel_done.emit(prediction.sim.channel_cell)  # before the host's edits come: Main says so when nothing is left to cleanse here
	if f.op != NetProtocol.Op.NONE:
		s.request_ticks = 3
	if begun:
		if Potions.is_drink(f.item) or Purify.is_holy_water(f.item):
			_bottles.append([f.item, s.tick + PlayerSim.action_ticks(f.anim) + Config.NET_SWAP_WAIT_TICKS])
		_cut_skill = f.skill if frame != null else &""
		_cut_slot = f.skill_slot
		_cut_anim = f.anim
		_cut_seq = frame.seq if frame != null else 0
		if not f.skill.is_empty():
			me.skill_started.emit(f.skill_slot, f.skill)  # loop 12-24: its name over the skill row, as alone and at the host
		s.local.count_action(f.anim)
		s.log_event("action", "slot=%d item=%s action=%s target=%d,%d predicted" % [s.local.slot, f.item,
			RigData.ANIM_NAMES[f.anim], f.cell.x, f.cell.y])
	var interval: int = Config.NET_TICK_RATE / Config.NET_INPUT_HZ
	# Send every 2nd tick while frames are unacknowledged, and at once when a move starts.
	if prediction.has_unacked() and (s.tick % interval == 0 or (frame != null and prediction.pending.size() == 1)):
		s.link.pass_through(s.send_input.bind(NetProtocol.encode_inputs(prediction.frames_to_send())),
			Time.get_ticks_msec())
	if action.edit != null:
		s.log_event("bot", "edit ignored: only the host edits the world")
	if action.heretic != null:
		s.log_event("bot", "heretic ignored: only the host has the heretics")
	if not action.mark.is_empty():
		s.bots.mark(action.mark)
	if action.stall_ms > 0:
		s.stall_after_tick(action.stall_ms)
	s.bots.client_after_tick(action)


## IMPL: how far past the drawn moment a cast's effect still belongs to the action drawn (a skill lands on its own frame, a little after the weapon's).
const CAST_AHEAD_TICKS: int = 12


## Every frame: the other players 100 ms behind the host (Interpolation), at `now` by this machine's own ticks.
func draw_others(now: float = Interpolation.RemoteClock.now_ticks()) -> void:
	var t: float = clock.host_tick_at(now) - interp_delay_ticks()
	for slot: int in s.members:
		var m: NetMember = s.members[slot]
		if m.interp == null:
			continue
		var newest: Interpolation.Snap = m.interp.latest()
		var here: bool = newest != null and newest.map == s.local.map_id
		if here and newest.walking:
			interp_samples += 1
			if t > newest.tick:
				interp_starved += 1  # drawing past the newest state of a walking player: buffer ran dry
		var smp: Interpolation.Snap = m.interp.sample(t)
		if smp != null:
			# M3b: drawn only on this client's map; elsewhere followed (positions) but hidden.
			m.player.visible = smp.map == s.local.map_id
			m.player.state_held = smp.held
			var cast: int = combat.cast_at(slot, t - smp.action_tick, t + CAST_AHEAD_TICKS) if smp.action >= 0 and combat != null else -1
			m.player.shown_casts = cast >= 0
			m.player.shown_land = smp.action_tick + cast - floori(t) if cast >= 0 else -1
			m.player.look_told(smp)
			m.player.strolls = smp.strolls
			m.player.told_drinks = smp.drinks
			m.player.show_state(smp.pos, smp.facing, smp.walking, false, smp.action, smp.action_tick, smp.vitals, smp.channel)
			if m.player.carrying_altar != smp.carrying:
				m.player.set_carrying_altar(smp.carrying)  # M5c: the altar over its head
			if m.player.visible:
				m.note_action(smp.action, smp.action_tick, t)
	_draw_combat(t + interp_delay_ticks(), now)


# --- combat (M4b) ----------------------------------------------------------------------------------

## The combat of map `map` (world `w`) from now on: a fresh NetCombat (the host's keyframe follows) and
## its view in that world.
func _combat_on(map: int, w: GameWorld) -> void:
	if combat == null:
		combat = NetCombat.new()
	combat.reset(map, w.data)
	_swings.clear()
	combat.untold = _swings
	_dug.clear()
	Feel.guess = combat.struck_from
	Feel.guess_how = combat.struck_how
	Feel.digs = dug
	_keep_calls()  # format-29
	combat.local_slot = s.local.slot if s.local != null else -1
	if combat_view != null and is_instance_valid(combat_view):
		combat_view.clear()
		combat_view.get_parent().remove_child(combat_view)
		combat_view.free()
	combat_view = CombatView.new()
	combat_view.name = &"Combat"
	w.add_child(combat_view)
	combat_view.setup(combat.arena, w.entities)


## After losing the host (continue_offline): the host's heretics and shots are gone from the picture.
func drop_combat() -> void:
	if combat_view != null and is_instance_valid(combat_view):
		combat_view.clear()
		combat_view.get_parent().remove_child(combat_view)
		combat_view.free()
	combat_view = null
	if combat != null:
		combat.clear_pools()  # 2-4a: the pools went with them, and the shrines stand as they were
		ash_hp = combat.ash_hp
	combat = null
	Feel.guess = Callable()
	Feel.guess_how = Callable()
	Feel.digs = Callable()


## IMPL: the tick the combat was last drawn at, and the most ticks one drawing counts after a long stall.
const DRAWN_STEPS_MAX: int = 30
var _drawn_tick: int = 0


## Every frame: the heretics, shots and shrine of this client's map at host time `t_fresh` (net/net_combat.gd), `now` by its own ticks.
func _draw_combat(t_fresh: float, now: float = Interpolation.RemoteClock.now_ticks()) -> void:
	if combat == null or combat_view == null or not is_instance_valid(combat_view):
		return
	var players: Array[Player] = []
	var positions: Dictionary[int, Vector2] = {}  # M9c: a burst or zone that follows a player is drawn around it
	combat.bodies.clear()
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m.map_id == s.local.map_id and m.player.visible:
			players.append(m.player)
			positions[slot] = m.player.sim_position
			combat.bodies[slot] = m.player.get_instance_id()
	combat.sample(t_fresh, interp_delay_ticks(), positions, now)
	for slot: int in combat.passed:
		if combat.bodies.has(slot):
			s.members[slot].player.show_near_miss()
	combat.passed.clear()
	for b: NetCombat.SwattedBolt in combat.swatted:
		if combat.bodies.has(b.slot):
			s.members[b.slot].player.show_swat(b.at)
	combat.swatted.clear()
	# M9c: the wards over the players' heads (this player's at t_fresh like its own picture, the others' at t_draw).
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m.player.vitals.life == Vitals.Life.DEAD:
			combat.end_ward(slot)
		var w: Vector2i = combat.ward_at(slot, t_fresh if m == s.local else t_fresh - interp_delay_ticks())
		m.player.show_ward(w.x, w.y)
	CombatView.steps = clampi(s.tick - _drawn_tick, 0, DRAWN_STEPS_MAX)
	_drawn_tick = s.tick
	combat_view.sync(players)
	CombatView.steps = 1


## An enemy batch (unreliable: through the link simulation like the states).
func on_enemies(payload: PackedByteArray) -> void:
	if not s.active:
		return
	s.link.pass_through(_apply_enemies.bind(payload, false), Time.get_ticks_msec())


## As late as the rest too (on_keyframe).
func on_enemy_keyframe(payload: PackedByteArray) -> void:
	if not s.active:
		return
	s.link.delay(_apply_enemies.bind(payload, true), Time.get_ticks_msec())


func _apply_enemies(payload: PackedByteArray, keyframe: bool) -> void:
	if not s.active or s.over or combat == null:
		return
	var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(payload)
	if not b.ok:
		bad_combat += 1
		s.bad_messages += 1
		return
	var n: int = enemy_msgs.get(b.map, 0)
	enemy_msgs[b.map] = n + 1
	clock.observe(b.tick, Interpolation.RemoteClock.now_ticks())
	_heard(b.tick)
	combat.on_batch(b, payload, keyframe)


func on_shots(payload: PackedByteArray) -> void:
	if not s.active or s.over or combat == null:
		return
	var e: NetProtocol.ShotEvents = NetProtocol.decode_shots(payload)
	if not e.ok:
		bad_combat += 1
		s.bad_messages += 1
		return
	var n: int = shot_msgs.get(e.map, 0)
	shot_msgs[e.map] = n + 1
	combat.on_shots(e)
	if combat.won != null and s.local != null:
		s.fight_won.emit(FightRecord.told(combat.won, s.local.player.get_instance_id()), BossSim.WHO[combat.won.sub])
	combat.won = null
	if combat.won_tomb != null and s.local != null:
		s.tomb_won.emit(FightRecord.told(combat.won_tomb, s.local.player.get_instance_id()))
	combat.won_tomb = null
	for t: NetProtocol.ShotEvent in combat.torches:
		if s.local != null and t.owner != s.local.slot:  # his own flies since he let it go (_feel_torch)
			s.torch_let_go.emit(combat.map, t.pos, Aim.cell_of(t.target), false, ceili(interp_delay_ticks()))
	combat.torches.clear()
	for note: NetProtocol.ShotEvent in combat.told:
		if note.sub == NetProtocol.Note.FELLED:
			if s.local != null and s.local.slot == note.count:
				s.local.player.felled_by = SessionHost.felled_name(note.cell.x)
			continue
		s.told.emit(note.sub, note.cell, note.count, note.id)
	combat.told.clear()


## M9c: the own skill state as the host has it (cooldowns, the class meter; the HUD's skill row and this machine's refusals read
## it). A malformed one is counted and dropped.
func on_skills(payload: PackedByteArray) -> void:
	if not s.active or s.local == null or s.over:
		return
	var k: NetProtocol.SkillsState = NetProtocol.decode_skills(payload)
	if not k.ok:
		bad_skills += 1
		s.bad_messages += 1
		return
	skills_msgs += 1
	skills_tick = k.tick
	s.local.player.skills.take_clock(k.state)
	skills_moving = k.moving
	skills_alive = k.alive
	skills_copy_tick = k.tick
	_heard(k.tick)


## M10b: the host's prayer events (through the link simulation's delay: never lost, late like a reliable message on a bad link).
func on_prayer(payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	s.link.delay(_apply_prayer.bind(payload), Time.get_ticks_msec())


func _apply_prayer(payload: PackedByteArray) -> void:
	if not s.active or s.over or s.local == null:
		return
	var p: NetProtocol.PrayerEvents = NetProtocol.decode_prayer(payload)
	if not p.ok:
		bad_prayer += 1
		s.bad_messages += 1
		return
	prayer_msgs += 1
	var newest: int = -1
	for e: NetProtocol.PrayerEvent in p.events:
		newest = maxi(newest, e.tick)
	if newest >= 0:
		_heard(newest)
	prayer_net.apply(s, p.events, s.tick, s.local_map() == Config.MAP_SURFACE)
	var kinds: PackedStringArray = []
	for e2: NetProtocol.PrayerEvent in p.events:
		kinds.append(NetProtocol.PRAYER_KIND_NAMES[e2.kind])
	var m: Prayer = prayer_net.mirror
	s.log_event("prayer", "events=%s phase=%s members=%d turn=%d lamps=%s zeal=%d" % [",".join(kinds), Prayer.PHASE_NAMES[m.phase],
		m.members.size(), m.turn, NetPrayer.lamps_word(m.lamps), prayer_net.zeal.size()])


## M11c: the creature batch of this client's view (unreliable: through the link simulation like the enemies).
func on_wild(payload: PackedByteArray) -> void:
	if not s.active:
		return
	s.link.pass_through(_apply_wild.bind(payload, false), Time.get_ticks_msec())


func on_wild_keyframe(payload: PackedByteArray) -> void:
	if not s.active:
		return
	s.link.delay(_apply_wild.bind(payload, true), Time.get_ticks_msec())


func _apply_wild(payload: PackedByteArray, keyframe: bool) -> void:
	if not s.active or s.over or combat == null:
		return
	var b: NetProtocol.CreatureBatch = NetProtocol.decode_creatures(payload)
	if not b.ok:
		bad_combat += 1
		s.bad_messages += 1
		return
	wild_msgs += 1
	clock.observe(b.tick, Interpolation.RemoteClock.now_ticks())
	_heard(b.tick)
	combat.on_creatures(b, keyframe)


## The herd this client draws (null on a map with none): Player.herd_provider.
func _mirror_herd() -> Creatures:
	return combat.arena.herd if combat != null and combat.arena != null else null


## World `data` just came from the host: this session's one Collection stays on it. The welcome's snapshot makes it; a map entry's is not
## taken (review of format-29's commit 4), like the progress below and for the same reason: it was packed when the stream started, and the
## collection messages kept reaching this client meanwhile (SessionHost.remote_peers leaves out only who has not been welcomed), so the copy
## is never older than it and taking it could only set the copy back. After the welcome and after every entry the host sends the message
## that names every row (SessionHost.send_collection_snapshot, in _welcome and _enter_map right after the welcome or the entry, reliable and
## in order on the same channel: nothing of the host's can come between), which sets the copy to the host's whatever it was.
func _keep_collection(data: WorldData) -> void:
	if collection == null:
		collection = data.collection if data.collection != null else Collection.new()
		collection.take_fresh()  # what came with the welcome's snapshot is no news; the message after it tells what is
		collection.counts_here = false
	if data.map_id == Config.MAP_SURFACE:
		collection.look_at(data)
	data.collection = collection


## M12c: world `data` just came from the host: this session's one WorldProgress stays on it. The welcome's snapshot sets it; a map entry's
## does not (its snapshot was packed when the stream started, while world messages kept reaching this client: the copy is newer; the world
## message after the entry says it again).
func _keep_progress(data: WorldData) -> void:
	if progress == null:
		progress = data.progress if data.progress != null else WorldProgress.new()
	data.progress = progress
	if s.world != null and s.world.data != null:
		s.world.data.progress = progress  # the surface's world kept while this client is below (its light reads the tier)


## format-29: what world message `c` says of the villagers' favours and the pilgrim road, into this client's copy of the progress
## (WorldProgress.tales, road). The day and what goes with it: _run_day.
func _keep_tales(c: NetProtocol.WorldState) -> void:
	progress.road = c.road
	progress.paid = c.paid.duplicate()  # format-29: the classes that paid for each boss's call, and which stand called back (the relic bench); _run_day moves
	progress.heard_calls = c.called  # the revision for every message
	for i: int in VillagerTalk.IDS.size():
		if c.tale_at(i) > 0:
			progress.tales[VillagerTalk.IDS[i]] = c.tale_at(i)
		else:
			progress.tales.erase(VillagerTalk.IDS[i])
	if c.hare:
		progress.tales[LostHare.KEY] = 1
	else:
		progress.tales.erase(LostHare.KEY)
	LampHelp.follow(progress, c.help)
	Belfry.follow(progress, c.tale_at(VillagerTalk.IDS.size()))


## format-29: the mirror fight of the map this client is on was called back or not as the host's last world message says (`hour`). After a
## world message and after the mirror is made (_combat_on), whichever comes last.
func _keep_calls() -> void:
	if hour == null or combat == null or combat.boss == null:
		return
	combat.boss.on_called(hour.called_at(WorldProgress.boss_on(combat.map)))


## loop 12-24: says each entry this machine has not told of yet, once (the message after a map entry names every row again: none of them is
## said twice). What the first message after the welcome brings, the world had already.
func _tell_collection() -> void:
	var news: Array[StringName] = []
	for row: int in Collection.all_rows():
		var id: StringName = Collection.row_at(row)["id"]
		if collection.has(id) and not _told.has(id):
			_told[id] = true
			news.append(id)
	if rows_msgs > 1:
		for i: int in news.size():
			s.collection_grew.emit(news[i], collection.count_with(news, i))


## format-29: the collection message: the world's collection as the host has it now (its kills and chosen skills, and the rows the message
## names; every row right after a welcome or a map entry). A malformed message is counted and dropped.
func on_world_rows(payload: PackedByteArray) -> void:
	if not s.active or s.over or collection == null:
		return
	var c: NetProtocol.RowsState = NetProtocol.decode_rows(payload)
	if not c.ok:
		bad_rows += 1
		s.bad_messages += 1
		return
	rows_msgs += 1
	var mine: int = Config.CLASSES.find(s.local.class_id) if s.local != null else -1
	var was: int = collection.chosen_at(mine)
	var door: int = s.local.player.skills.door if s.local != null else -1
	collection.take_rows(c.kills, c.chosen, c.rows, c.registered, c.counts)
	var at: int = collection.count()
	var fresh: Array[StringName] = collection.take_fresh()
	if not fresh.is_empty():
		s.log_event("collection", "entries=%s count=%d/%d kills=%d" % [",".join(fresh), at, collection.there_are(), c.kills])
	_tell_collection()
	_fill_choice()
	if s.local != null and rows_msgs > 1:
		if collection.chosen_at(mine) != was:  # his first choice may be the skill that was there already
			s.choice_filled.emit(s.local.player.skills.choice)
		s.tell_choices(door, s.local.player.skills.door, was == 0 and collection.chosen_at(mine) != 0)


## Key 3 of the local player is what its class chose in the host's world, once its page has opened one there (the host fills its own copy by the
## same rule: SessionHost._fill_choice).
func _fill_choice() -> void:
	if s.local != null:
		Skills.fill_choice(s.local.player, collection, s.choice_on)


## M12c: the world message: the world's progress (a new tier redraws the surface's light and altar from the host's number) and, 2-4a, the
## hour. A malformed message is counted and dropped. Until format-29 it carried the collection too (M11c: that is on_world_rows now, and
## nothing here asks for the collection any more).
func on_tally(payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	var c: NetProtocol.WorldState = NetProtocol.decode_world(payload)
	if not c.ok:
		bad_tally += 1
		s.bad_messages += 1
		return
	tally_msgs += 1
	if hour == null or c.tick >= hour.tick:
		hour = c  # 2-4a: the surface's clock
		_run_clock()
	_keep_calls()
	if progress == null:
		return
	_keep_tales(c)
	if c.third_defeated != progress.boss3_defeated:
		progress.boss3_defeated = c.third_defeated  # format-29
		progress.revision += 1
		s.log_event("progress", "boss3_defeated=%s" % c.third_defeated)
	if c.defeated != progress.boss_defeated:
		progress.boss_defeated = c.defeated
		progress.revision += 1
		s.log_event("progress", "boss_defeated=%s" % c.defeated)
	if c.saint_defeated != progress.boss2_defeated:
		progress.boss2_defeated = c.saint_defeated  # 2-4a: the second entrance's corruption stops (CorruptionSpread.active)
		progress.revision += 1
		s.log_event("progress", "boss2_defeated=%s" % c.saint_defeated)
	if c.tier != progress.altar_tier:
		var raised: bool = c.tier > progress.altar_tier
		progress.altar_tier = c.tier
		progress.revision += 1
		tier_changes += 1
		if s.world != null and s.world.data != null:
			s.world.altar_tier_changed()  # the light, the safe zone, the altar's picture: the host's tier
			if raised:
				s.world.show_altar_raise()  # 2-3: someone raised it just now (a joiner gets the tier with the map, not here)
		if combat != null and combat.arena != null:
			combat.arena.sync_world()  # the mirror's light rule (the build ghost, the bots)
		s.log_event("altar", "tier=%d radius_tiles=%d radius_px=%d light_px=%d" % [c.tier, Config.ALTAR_TIER_RADIUS_TILES[c.tier],
			roundi(WorldProgress.radius_px(s.world.data)), _light_width()])


## M11c results: the collection and the rare zone as this client has them, the creatures it was told of. format-29 (review): and the
## collection's counts and chosen skills (Collection.describe_counts, describe_chosen), which the entries' words do not say.
func hunt_result() -> Dictionary:
	var zone: RareZone = s.world.data.rare_zone if s.world != null and s.world.data != null else null
	return {"collection": collection.describe() if collection != null else "none", "msgs": rows_msgs, "bad": bad_rows,
		"counts": collection.describe_counts() if collection != null else "none",
		"chosen": collection.describe_chosen() if collection != null else "none",
		"wild_msgs": wild_msgs, "zone": zone.describe() if zone != null else "none"}


## M12c: the surface altar light's texture width here (texels: the radius this machine draws).
func _light_width() -> int:
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.lighting == null or w.lighting.altar_light == null or w.lighting.altar_light.actor_light == null \
			or w.lighting.altar_light.actor_light.texture == null:
		return 0
	return w.lighting.altar_light.actor_light.texture.get_width()


## M12c results: the world's progress, the boss as this client draws it (the dungeon) and what came of the fight here.
func boss_result() -> Dictionary:
	var out: Dictionary = {"progress": progress.describe() if progress != null else "none", "tier_changes": tier_changes,
		"radius_px": roundi(WorldProgress.radius_px(s.world.data)) if s.world != null and s.world.data != null else -1,
		"light_px": _light_width(), "altar_picture": SessionHost.altar_picture(s.world_of(Config.MAP_SURFACE)),
		"ring_lit": SessionHost.ring_lit(s.world_of(Config.MAP_SURFACE))}
	if combat != null and combat.boss != null:
		out.merge(combat.boss.to_dict())
	return out


## M10b: the host tick as this client knows it now (the newest heard plus this client's ticks since).
func host_now() -> int:
	return heard_tick + (s.tick - heard_at) if heard_tick >= 0 else skills_copy_tick


## M10b results: the prayer as this client has it.
func prayer_result() -> Dictionary:
	var out: Dictionary = prayer_net.to_dict()
	out["msgs"] = prayer_msgs
	out["bad"] = bad_prayer
	out["host_now"] = host_now()
	return out


## M9c: a message from host tick `host_tick` came now (the newest one sets the time the skill copy runs to).
func _heard(host_tick: int) -> void:
	if host_tick > heard_tick:
		heard_tick = host_tick
		heard_at = s.tick


## M9c: runs player `me`'s skill copy (SkillState.tick with the last message's flags) up to the host tick heard last plus this
## client's ticks since, at most Config.NET_SKILLS_COPY_STEPS steps a tick (a long hitch catches up over the next ticks); a copy
## ahead of that waits.
func _run_skills_copy(me: Player) -> void:
	var target: int = heard_tick + (s.tick - heard_at) if heard_tick >= 0 else skills_copy_tick + 1
	var steps: int = 0
	while skills_copy_tick < target and steps < Config.NET_SKILLS_COPY_STEPS:
		me.skills.tick(s.local.class_id, skills_moving, skills_alive)
		skills_copy_tick += 1
		steps += 1


## M9c results: the skills messages taken and the own skill state as this machine has it now.
func skills_result() -> Dictionary:
	var st: SkillState = s.local.player.skills if s.local != null else SkillState.new()
	return {"msgs": skills_msgs, "tick": skills_tick, "bad": bad_skills, "meter": st.resource,
		"res": Skills.resource_of(s.local.player) if s.local != null else 0, "cd": Array(st.cooldowns), "copy_tick": skills_copy_tick}


## Enemy batches / shot messages received for map `map` (tests).
func enemy_msgs_on(map: int) -> int:
	var n: int = enemy_msgs.get(map, 0)
	return n


func shot_msgs_on(map: int) -> int:
	var n: int = shot_msgs.get(map, 0)
	return n


func combat_result() -> Dictionary:
	var out: Dictionary = combat.to_dict() if combat != null else {}
	var em: Dictionary = {}
	for map: int in enemy_msgs:
		em[str(map)] = enemy_msgs[map]
	var sm: Dictionary = {}
	for map: int in shot_msgs:
		sm[str(map)] = shot_msgs[map]
	out["enemy_msgs"] = em
	out["shot_msgs"] = sm
	out["bad"] = bad_combat
	return out


static func interp_delay_ticks() -> float:
	return Config.NET_INTERP_DELAY_MS * Config.NET_TICK_RATE / 1000.0
