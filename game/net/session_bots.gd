class_name SessionBots
extends RefCounted
## Bot and test flow of the session (net/session.gd): the local action each tick (--bot script or
## the keys), starting the bots (host "go"), clients reporting "done", the host finishing a test
## session (--net-expect) and the clients settling and leaving, marker files and the result JSON
## (--net-out, SessionReport).

## Ticks a client lets pass after "finish" before it writes its result (the other players' drawn
## positions reach the last state).
const FINISH_SETTLE_TICKS: int = 12
## Ticks a leaving client keeps its connection so its last reliable messages go out.
const LEAVE_FLUSH_TICKS: int = 10
const HOST_DRAIN_SEC: float = 5.0

var s: NetSession
var bot: NetBot
var bots_started: bool = false
## Host: peers that finished their bot or left.
var done_peers: Array[int] = []
## Host: "finish" went out; the session ends when everybody left or after HOST_DRAIN_SEC.
var finishing: bool = false
## Client: ticks left before it writes its result and leaves (-1 = not finishing / not leaving).
var finish_wait: int = -1
var leave_wait: int = -1

var _drain_until_ms: int = 0
var _sent_done: bool = false


func _init(p_session: NetSession) -> void:
	s = p_session


func setup(script: String) -> void:
	if not script.is_empty():
		bot = NetBot.new()
		bot.parse(script)


## This tick's local input: the bot's (once started), or the keys, the mouse and the use button. M6b: the skill
## key 1 too; a bot's Tab and crafting row go to Main first (NetSession.bot_ui: the panel, a CRAFT request);
## while a panel holds the keys (Player.ui_locked) the player stands: no move, use, dash, F or skill.
func local_action() -> NetBot.Action:
	var p: Player = s.local.player if s.local != null else null
	var feet: Vector2 = p.sim_position if p != null else Vector2.ZERO
	var a: NetBot.Action = NetBot.Action.new()
	if bot != null:
		if not bots_started:
			a.mouse = feet
			return a
		bot.map_counts = map_counts()
		bot.foes = foe_positions()
		bot.life = p.vitals.life if p != null else Vitals.Life.ALIVE
		bot.downed = downed_here()
		bot.world = p.data if p != null else null  # M5c: waitfield
		bot.others = others_here()  # M7c: waitat
		_prayer_for_bot(p)  # M10b: answer, waitturn, waitprayer
		_creatures_for_bot()  # M11c: aimprey, hunt, waitprey, huntrare, snare
		_boss_for_bot()  # M12c: aimboss, bossfight, waitboss
		bot.day_phase = day_phase()  # 2-4a: waittime
		a = bot.step(feet)
		if a.f_tap:
			s.bot_tap.emit()  # M10b: `pray` = F pressed and let go (Main: its pick up, then the prayer's tap: PRAY)
		if a.collection:
			s.bot_collection.emit()  # M11c: K
		if a.tab or a.craft_row >= 0 or not a.craft.is_empty():
			s.bot_ui.emit(a.tab, a.craft_row, a.craft)
		if a.store_slot >= 0 or a.take_slot >= 0 or a.unequip:
			s.bot_gear.emit(a.store_slot, a.take_slot, a.unequip)  # M7c: Main sends CHEST / ARMOR
		if a.buy_entry >= 0 or a.sell_slot >= 0:
			s.bot_shop.emit(a.buy_entry, a.sell_slot, a.sell_all)  # M8b: Main sends BUY / SELL
		if a.demolish and a.op == null and (p == null or not p.ui_locked):
			a.op = Main.request(NetProtocol.Op.DEMOLISH)  # M7c: right-click (the frame aims it at the target tile)
		if a.choose >= 0 and a.op == null:
			a.op = Main.choose_request(a.choose)
	else:
		a.dir = Player.read_input(p != null and p.prayer_role == Prayer.Role.PRAYING)
		a.mouse = feet
		if p != null and p.controls:
			a.mouse = p.mouse_world()
			a.aiming = p.mouse_aiming()
			a.use_pressed = Input.is_action_just_pressed(&"use_item")
			a.use_held = Input.is_action_pressed(&"use_item")
			a.dash = Input.is_action_just_pressed(&"dash")  # M4b: Space and F held in sessions too
			a.interact = Input.is_action_pressed(&"interact")
			a.skill = Input.is_action_just_pressed(&"skill_1")  # M6b: the potion throw in sessions too
			a.skill_slot = p.aim.read(p)  # M9c: the keys 2 3 R
			a.drink = Input.is_action_just_pressed(&"drink_heal")
			a.far = TorchThrow.wanted(a.dir)
			a.strolls = Player.wants_stroll()
	if p != null and p.ui_locked:
		if a.skill or a.skill_slot >= 0:
			p.refuse_skill_key(a.skill_slot if a.skill_slot >= 0 else Skills.Slot.IDENTITY)  # M9c: the HUD's mark, as offline
		a.skill_slot = -1
		a.dir = Vector2i.ZERO
		a.aiming = false
		a.use_pressed = false
		a.use_held = false
		a.dash = false
		a.interact = false
		a.skill = false
		a.drink = false
	return a


## 2-4a: the surface's phase (DayClock.Phase) as this machine knows it for waittime; -1 none: no clock, or a client before the host's first world
## message (its clock still has the morning it was made with).
func day_phase() -> int:
	if s.day == null or s.client != null and s.client.hour == null:
		return -1
	return s.day.phase()


## M10b: the prayer as this machine has it, for the bot (answer:auto, waitturn, waitprayer): the host's own (its player's window is
## the host's: the turn's window tick this frame is judged at), a client's mirror (its window runs from its turn's event's arrival:
## the frame built this tick is that many ticks into it).
func _prayer_for_bot(p: Player) -> void:
	bot.prayer_phase = Prayer.Phase.IDLE
	bot.prayer_member = false
	bot.prayer_dir = -1
	bot.prayer_window = 0
	if p == null:
		return
	var id: int = p.get_instance_id()
	if s.host != null and s.host.prayer != null:
		var pr: Prayer = s.host.prayer
		bot.prayer_phase = pr.phase
		bot.prayer_member = pr.is_member(id)
		bot.prayer_dir = pr.prompt_for(id) if pr.turn_ticks < Config.PRAYER_ANSWER_WINDOW_TICKS else -1
		bot.prayer_window = pr.turn_ticks + 1 if bot.prayer_dir >= 0 else 0
	elif s.client != null:
		var np: NetPrayer = s.client.prayer_net
		bot.prayer_phase = np.mirror.phase
		bot.prayer_member = np.mirror.is_member(id)
		bot.prayer_dir = np.mirror.directions[np.my_turn] if np.window_open(s.tick) else -1
		bot.prayer_window = s.tick - np.seen_at if bot.prayer_dir >= 0 else 0


## M11c: the creatures on the local player's map as this machine has them (the host: its herd; a client: as it draws them), for the bot.
func _creatures_for_bot() -> void:
	bot.prey.clear()
	bot.rare.clear()
	bot.rare_ready.clear()
	if s.host != null:
		bot.rare_refused = s.host.hunt_refused
	elif s.client != null and s.client.combat != null:
		bot.rare_refused = s.client.combat.creature_marks.get("refused", 0)
	var herd: Creatures = s.host.herd_on(s.local_map()) if s.host != null else (s.client._mirror_herd() if s.client != null else null)
	if herd == null:
		return
	for c: CreatureSim in herd.list:
		if c.alive():
			bot.prey.append(Creatures.aim_point(c))
			if c.rare():
				bot.rare.append(Creatures.aim_point(c))
				bot.rare_ready.append(c.can_be_taken())


## M12c: the boss on the local player's map as this machine has it (the host: its fight; a client: its mirror, as drawn here), for the bot.
func _boss_for_bot() -> void:
	var f: BossFight = boss_here()
	bot.boss_state = Main.boss_state_of(f)
	bot.boss_aim = f.aim_point() if f != null and f.sim != null and f.sim.alive() else null


## M12c: the boss fight of the local player's map as this machine has it (null: none there, or a client has heard nothing of it yet: NetCombat.known).
func boss_here() -> BossFight:
	var a: Arena = arena_here()
	return a.boss if a != null and (s.host != null or s.client.combat.known) else null


## The local player's map as this machine fights or draws it: the host's arena, a client's mirror (null: none yet).
func arena_here() -> Arena:
	if s.host != null:
		return s.host.arenas.get(s.local_map(), null)
	if s.client != null and s.client.combat != null and s.client.combat.map == s.local_map():
		return s.client.combat.arena
	return null


## M11c: the live creatures' feet on the local player's map as this machine has them (Main's build ghost).
func creature_feet() -> Array[Vector2]:
	if s.host != null:
		return s.host.creature_feet(s.local_map())
	if s.client != null and s.client.combat != null:
		return s.client.combat.creature_feet()
	return [] as Array[Vector2]


## M7c: the other players' feet on the local player's map, as this machine has them (bot "waitat").
func others_here() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for slot: int in s.members:
		var m: NetMember = s.members[slot]
		if m != s.local and m.map_id == s.local_map() and m.player != null:
			out.append(m.player.sim_position)
	return out


## M4b: where the players on the local player's map that are down lie, as this machine shows them.
func downed_here() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for slot: int in s.members:
		var m: NetMember = s.members[slot]
		if m.map_id == s.local_map() and m.player != null and m.player.vitals.life == Vitals.Life.DOWN:
			out.append(m.player.sim_position)
	return out


## M4b: the live heretics of the local player's map as this machine has them (the host: its arena; a
## client: as it draws them).
func foe_positions() -> Array[Vector2]:
	if s.host != null:
		return s.host.foe_positions()
	if s.client != null and s.client.combat != null:
		return s.client.combat.foe_positions()
	return [] as Array[Vector2]


func start_bots() -> void:
	if bots_started:
		return
	bots_started = true
	if s.role == NetSession.Role.HOST:
		for peer: int in s.host.remote_peers():
			s.send_go(peer)
		for m: NetMember in s.members.values():
			s.host.set_test_resource(m)
	s.log_event("go", "players=%d" % s.members.size())


## Client: the host started the bots.
func on_go() -> void:
	if s.active:
		start_bots()


## Host: a client's bot finished its script.
func on_done(peer_id: int) -> void:
	if s.host.roster.has(peer_id) and not done_peers.has(peer_id):
		done_peers.append(peer_id)
		s.log_event("done", "peer=%d slot=%d done=%d" % [peer_id, s.host.roster.slot_of(peer_id), done_peers.size()])


## Host: a player who left will not finish a bot any more.
func note_gone(peer_id: int) -> void:
	if not done_peers.has(peer_id):
		done_peers.append(peer_id)


## Host, end of each tick: finish the test session when it is ready, end it once drained.
func host_after_tick(now: int) -> void:
	if finishing:
		if s.host.roster.count() <= 1 or now >= _drain_until_ms:
			s.end_session("finished", NetSession.EXIT_OK)
	elif _ready_to_finish():
		_host_finish(now)


func _ready_to_finish() -> bool:
	if s.options.net_expect < 0 or not bots_started or s.host.broadcast.dirty or not s.host.combat_quiet():
		return false
	if bot != null and not bot.finished:
		return false
	var refused_total: int = 0
	for key: String in s.host.refusals:
		refused_total += s.host.refusals[key]
	if done_peers.size() < s.options.net_expect or refused_total < s.options.net_expect_refused:
		return false
	for slot: int in s.members:
		if s.members[slot].gate != null and not s.members[slot].gate.waiting.is_empty():
			return false
	return s.host.settled()


func _host_finish(now: int) -> void:
	finishing = true
	_drain_until_ms = now + int(HOST_DRAIN_SEC * 1000.0)
	for peer: int in s.host.remote_peers():
		s.send_finish(peer)
	var maps: PackedStringArray = []
	for map: int in s.worlds:
		if s.worlds[map].data != null:
			maps.append("%s edits=%d world=%s" % [Config.MAP_NAMES[map], s.log_for(map).size(),
				s.worlds[map].data.content_hash().left(12)])
	s.log_event("finish", "players=%d %s" % [s.members.size(), ", ".join(maps)])
	write_result("finished")


## Client: the host is done; settle, write the result, leave.
func on_finish() -> void:
	if s.active and finish_wait < 0:
		finish_wait = FINISH_SETTLE_TICKS


## Client, end of each tick: report "done", leave, or finish.
func client_after_tick(action: NetBot.Action) -> void:
	# Done = the bot finished and the host has handled every frame (its final state includes them).
	if bot != null and bots_started and bot.finished and not _sent_done and not s.client.prediction.has_unacked():
		_sent_done = true
		s.send_done()
	if action.close:
		s.bot_close.emit()  # M13 review, test only: Main.request_close (the window's close button)
	if action.leave and leave_wait < 0 and not s.client.leaving and not s.client.begin_leave("bot"):
		# M13 review: an admitted client leaves by the LEAVE request (SessionClient.begin_leave: the host's last inventory first); one the
		# host sent nothing yet has nothing of its own to settle and goes the old way.
		leave_wait = LEAVE_FLUSH_TICKS
		s.log_event("leaving", "slot=%d" % s.local.slot)
	if leave_wait >= 0:
		leave_wait -= 1
		if leave_wait < 0:
			s.end_session("left", NetSession.EXIT_OK)
			return
	if finish_wait >= 0:
		finish_wait -= 1
		if finish_wait < 0:
			s.end_session("finished", NetSession.EXIT_OK)


## Host: clients that finished their bot or left.
func done_count() -> int:
	return done_peers.size()


func write_result(reason: String) -> void:
	if s.options == null or s.options.net_out.is_empty():
		return
	if not SessionReport.write_json(s.options.net_out, s.instance_name(), s.result(reason)):
		printerr("EVENSONG_NET cannot write %s" % s.options.net_out.path_join(s.instance_name() + ".json"))


## M3b: how many players are on each map, as this machine knows it (the host: its members; a client:
## its own map and the others' latest states). Bot "waitmap" waits on it.
func map_counts() -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for slot: int in s.members:
		var map: int = s.members[slot].map_id
		var n: int = out.get(map, 0)
		out[map] = n + 1
	return out


## Logs `marker` and writes the marker file (--net-out). M3b: its text is a JSON snapshot of what this
## machine sees then: the tick, its map and per slot that player's map and whether it is drawn here.
func mark(marker: String) -> void:
	s.log_event("mark", marker)
	if s.options != null and not s.options.net_out.is_empty():
		SessionReport.write_marker(s.options.net_out, s.instance_name(), marker, JSON.stringify(SessionReport.seen(s)))
