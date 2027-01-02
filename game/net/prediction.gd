class_name Prediction
extends RefCounted
## Client-side prediction of the local player (spike RESULTS §5: over Tailscale the client's own
## character lagged by a round trip when only the host moved it).
##
## Every tick the client steps its own player at once with the rule the host uses (PlayerSim.step:
## movement, the look, M2b body actions) and records the input frame. Frames are numbered (seq) only
## when they matter to the host: while moving and on the first idle tick after moving (the stop), a
## frame carrying a request (use, pick up, select ...), every frame while a body action plays (the
## action is timed in frames on both sides) and a frame whose look turned the player. Standing still
## records nothing, so an idle client sends nothing.
## When a host state for this player arrives (state after frame `ack`), reconcile() starts from it and
## replays the frames the host has not handled yet. Same code, same float32 numbers, same order: the
## replay lands where the prediction already was, and `max_error_px` stays 0. A frame the host never
## applied, or a host that disagrees for any other reason (it refused a use, say), shows up as an
## error or a correction count and the host's state wins. The facing is not sent unless the player
## aims (the look): the host derives it with the same rule (Movement.facing_for), and
## `facing_corrections` counts states whose facing differed from the prediction for that frame;
## `action_corrections` the same for the body action (0 when both sides agree).
##
## M3b, maps: the prediction steps on the data of the map the client has loaded (`data`, `map`; the
## same WorldData the host's edits change, so a wall the host broke stops blocking as soon as its edit
## is here; until then the prediction is blocked where the host is not, the host's state corrects it,
## and the replay from inside that wall walks out of it: Movement ignores what the box already
## overlaps). The client does not predict travel: after F on an entrance it goes on stepping on the
## old map until the host's map entry arrives; switch_map() then takes the host's state on the new map
## and replays the frames the host has not handled yet there. Host states for this player on another
## map than `map` (sent before the entry arrived) are skipped (`other_map`). A use aimed on another
## map (frame.map) is refused by the host ("wrong map"), so a replay does not start its action either.
##
## M4b, vitals: the state is PlayerSim's whole state, its Vitals included (HP, stamina, dash, stagger,
## down / dead; a host state carries them, NetProtocol's vitals block), so a dash, a stagger running out
## and the down and respawn timers are predicted like the movement. A frame is also recorded while F is
## held (and on its release: the host revives with it), on a dash, and on every tick a vitals timer runs
## (Vitals.idle false before or after the step): those frames are the host's clock for this player. A
## respawn (PlayerSim.RESPAWN) puts the prediction at its spawn slot (`spawn_feet`) like the host, when it
## is on the surface; from the dungeon the host sends the surface (switch_map). Damage, a revive and the
## revive's progress are the host's alone: a host state whose HP, life or revive progress differ from the
## prediction is a host event (`event_corrections`, its error in `max_event_error_px`), not a prediction
## error; the other counters stay for what the prediction itself got wrong (`vitals_corrections` for the
## timers, which the host and the prediction step alike).
##
## M6b, potions: the prediction plays a drink or a throw like any action (the frame's USE / THROW), never its
## effect. The effects are part of the Vitals (the effects block): a buff or a poison running down is stepped
## alike here and on the host (its walking speed, its poison ticks), but one put on (a drink's effect frame, a
## splash; or one made longer or stronger) is the host's event (effect_event), like a hit, and so is a heal. So is what a blow dashed through
## gives back (near_miss_event), and the wait of one down with nobody left to raise them, made shorter (alone_event).
##
## M5c: the paladin's purification channel is predicted like an action (a CHANNEL frame starts it, PlayerSim runs it, every
## frame of it is recorded: the host's clock of it; a state carries its ticks and a mismatch is an action correction);
## what it purifies, a crop that grows, the altar lifted or put down are the host's edits, never predicted. The respawn
## follows the altar: at this player's slot around the altar where the client's world has it now (respawn_feet), and not
## while it is carried (the host waits too).

class Pending:
	extends RefCounted
	var frame: NetProtocol.InputFrame
	var after: PlayerSim
	var dash_cost: int = Config.DASH_STAMINA  # of the armour worn here when it was stepped: a replay asks for the same


var data: WorldData
## M3b: the map `data` is (the client's loaded map).
var map: int = Config.MAP_SURFACE
## The predicted state now.
var sim: PlayerSim = PlayerSim.new()
var next_seq: int = 1
var pending: Array[Pending] = []
## The newest hotbar selection sent (null = none): an inventory from before it can still arrive after the state that acknowledged it.
var last_select: NetProtocol.InputFrame = null

## Last host state for this player and its ack.
var base_seq: int = 0
var base: PlayerSim = PlayerSim.new()

var step_events: int = 0  # PlayerSim's events of the newest step_frame (not of a replay)
var frames: int = 0
var reconciles: int = 0
var corrections: int = 0
var max_error_px: float = 0.0
var facing_corrections: int = 0
var action_corrections: int = 0
var stale: int = 0
var dropped_unsent: int = 0
## M3b: map switches, and host states skipped because they were on another map.
var switches: int = 0
var other_map: int = 0
## M4b: where this player respawns (its spawn slot on the surface), host events taken (a hit, a revive;
## M6b: a potion's effect) and their largest position error, timer mismatches without one (M6-fix: including the
## states the host made stepping a quiet client itself), respawns.
var spawn_feet: Vector2 = Vector2.ZERO
## M5c: this player's spawn slot (Config.SPAWN_SLOTS; -1 = respawn at spawn_feet): the respawn follows the altar.
var spawn_slot: int = -1
var event_corrections: int = 0
var max_event_error_px: float = 0.0
var vitals_corrections: int = 0
var respawns: int = 0
## The last vitals mismatch without a host event (logged by the client: it should never happen).
var last_vitals_mismatch: String = ""
## M7-fix: replays that moved the shown position (sim.pos before and after replaying the pending frames on a host state)
## although the state was no host event, and the largest such move in px. The other counters compare the host's state with
## the prediction of that frame, and the prediction of a frame is replayed with the world as it is now (_replay rewrites
## every pending frame's `after`): a world edit that arrived (a door closed, a wall put up) changes the replayed frames
## and so what the player sees, while the next state matches the replayed prediction (no correction). These see it.
var replay_jumps: int = 0
var max_replay_jump_px: float = 0.0
## Snares thrown here that the host did not let go (the animal had run off there), and the most such a state was off: this machine stood still for the throw
## and the host walked on with the frames he held a key in, up to the state that says so (one goes out every third tick: 0, 1 or 2 steps by where in the
## three the click fell). Not in corrections and max_error_px. The newest state's error, whatever it was for: 0 once he is where the host has him.
var refused_snares: int = 0
var max_refused_px: float = 0.0
var last_error_px: float = 0.0

var _last_dir: Vector2i = Vector2i.ZERO
var _last_interact: bool = false

var pos: Vector2:
	get:
		return sim.pos
var facing: int:
	get:
		return sim.facing
var walking: bool:
	get:
		return sim.walking


func setup(p_data: WorldData, p_pos: Vector2, p_facing: int, ack: int) -> void:
	data = p_data
	map = p_data.map_id
	sim = PlayerSim.new()
	sim.pos = p_pos
	sim.facing = p_facing
	base = sim.copy()
	base_seq = ack
	next_seq = ack + 1
	pending.clear()
	last_select = null


## One local tick with a direction only (M1). Returns the recorded frame, or null (idle).
func step(dir: Vector2i) -> NetProtocol.InputFrame:
	return step_frame(NetProtocol.InputFrame.new(0, dir))


## One local tick: `frame` (look, request; a USE resolved into `anim` by the caller) is stepped at
## once. Returns it numbered when it was recorded (see the class comment), or null. `dash_cost`: Player.dash_cost, by the bag the host last sent (an
## armour changed on its way there: the next state sets the stamina right).
func step_frame(frame: NetProtocol.InputFrame, dash_cost: int = Config.DASH_STAMINA) -> NetProtocol.InputFrame:
	var was_acting: bool = sim.action >= 0 or sim.channel_tick > 0
	var facing_before: int = sim.facing
	var idle_before: bool = sim.vit.idle()
	frame.strolls = NetProtocol.told_strolls(frame)
	step_events = sim.step(data, frame.dir, frame.look, frame.anim, frame.cell, Config.NET_TICK, frame.dash, frame.interact,
		frame.aim, channel_on_map(frame), dash_cost, frame.cuts, frame.strolls)
	if frame.op == NetProtocol.Op.AIM:
		sim.turn_arrow(frame.item, frame.aim)
	_after_step(step_events)
	# M5c: every frame of a purification channel too (they are the host's clock of it, like an action's).
	var recorded: bool = frame.dir != Vector2i.ZERO or _last_dir != Vector2i.ZERO or frame.op != NetProtocol.Op.NONE \
		or was_acting or sim.action >= 0 or sim.channel_tick > 0 or sim.facing != facing_before or frame.dash \
		or frame.interact or _last_interact or not idle_before or not sim.vit.idle()
	_last_dir = frame.dir
	_last_interact = frame.interact
	if not recorded:
		return null
	frame.seq = next_seq
	var p: Pending = Pending.new()
	p.frame = frame
	p.after = sim.copy()
	p.dash_cost = dash_cost
	next_seq += 1
	pending.append(p)
	if frame.op == NetProtocol.Op.SELECT:
		last_select = frame
	frames += 1
	# A host that stops acknowledging (gone, or far behind) must not grow this without end.
	while pending.size() > 4 * Config.NET_MAX_FRAMES_PER_PACKET:
		pending.pop_front()
		dropped_unsent += 1
	return frame


func has_unacked() -> bool:
	return not pending.is_empty()


## The newest unacknowledged frames (at most one packet), oldest first, consecutive.
func frames_to_send() -> Array[NetProtocol.InputFrame]:
	var out: Array[NetProtocol.InputFrame] = []
	var first: int = maxi(0, pending.size() - Config.NET_MAX_FRAMES_PER_PACKET)
	for i: int in range(first, pending.size()):
		out.append(pending[i].frame)
	return out


## Unacknowledged frames carrying a request of kind `op` with a seq above `after_seq`, oldest first
## (the client re-applies its pending hotbar selections on top of an inventory from the host).
func pending_ops(op: int, after_seq: int) -> Array[NetProtocol.InputFrame]:
	var out: Array[NetProtocol.InputFrame] = []
	for p: Pending in pending:
		if p.frame.op == op and p.frame.seq > after_seq:
			out.append(p.frame)
	return out


## Applies the host's state for this player. Returns the prediction error in px (how far the
## predicted position after frame `ack` was from the host's), or -1 for a stale state.
func reconcile(state: NetProtocol.PlayerState) -> float:
	if state.map != map:
		other_map += 1
		return -1.0
	if state.ack < base_seq:
		stale += 1
		return -1.0
	var host: PlayerSim = _sim_of(state)
	var predicted: PlayerSim = base
	var snared: bool = pending.any(func(p: Pending) -> bool: return p.frame.seq <= state.ack and p.frame.op == NetProtocol.Op.CAPTURE)
	if state.ack > base_seq:
		predicted = host  # a frame we no longer hold: nothing to compare
		for p: Pending in pending:
			if p.frame.seq == state.ack:
				predicted = p.after
				break
	var error: float = predicted.pos.distance_to(state.pos)
	reconciles += 1
	last_error_px = error
	# M4b: a hit, a revive (or its progress) is the host's event. M6-fix: the host stepping this player itself (a
	# quiet client, SessionHost "host_steps") is not told apart here: a state it made counts as a vitals correction
	# when its timers ran ahead of the prediction's (README "M6b 예측", known issues).
	var event: bool = predicted.vit.hp != host.vit.hp or predicted.vit.life != host.vit.life \
		or predicted.vit.revive_ticks != host.vit.revive_ticks or effect_event(predicted.vit, host.vit) \
		or near_miss_event(predicted.vit, host.vit) or alone_event(predicted.vit, host.vit)
	if event:
		if error > 0.0 or predicted.facing != state.facing or predicted.action != state.action \
				or predicted.action_tick != state.action_tick or predicted.channel_tick != state.channel \
				or not predicted.vit.same_wire(host.vit):
			event_corrections += 1
		max_event_error_px = maxf(max_event_error_px, error)
		error = 0.0
	elif snared and predicted.action == Config.CAPTURE_ANIM and state.action != predicted.action:
		refused_snares += 1
		action_corrections += 1
		max_refused_px = maxf(max_refused_px, error)
		error = 0.0
	else:
		if error > 0.0:
			corrections += 1
		if predicted.facing != state.facing:
			facing_corrections += 1
		if predicted.action != state.action or predicted.action_tick != state.action_tick \
				or predicted.channel_tick != state.channel:
			action_corrections += 1  # M5c: the purification channel counts as an action here
		if not predicted.vit.same_wire(host.vit):
			vitals_corrections += 1
			last_vitals_mismatch = "ack %d: predicted %s flash %d / host %s flash %d" % [state.ack, predicted.vit.describe(),
				predicted.vit.flash_ticks, host.vit.describe(), host.vit.flash_ticks]
	# The target tile and the aim are not replicated: keep the predicted ones for the same action.
	var aimed: PlayerSim = predicted if predicted.action == host.action else sim
	host.action_cell = aimed.action_cell
	host.action_aim = aimed.action_aim
	max_error_px = maxf(max_error_px, error)
	base_seq = state.ack
	base = host
	while not pending.is_empty() and pending[0].frame.seq <= state.ack:
		pending.pop_front()
	# Replay what the host has not handled yet, from the host's state, with the rule the host applies
	# to each frame.
	var shown: Vector2 = sim.pos
	_replay(host)
	var jump: float = shown.distance_to(sim.pos)
	if not event and jump > REPLAY_JUMP_EPSILON_PX:
		replay_jumps += 1
		max_replay_jump_px = maxf(max_replay_jump_px, jump)
	return error


## M7-fix: a replay that moves the shown position less than this is no jump (float32 steps replayed alike land exactly).
const REPLAY_JUMP_EPSILON_PX: float = 0.001


## M6b: the host put an effect on this player that the prediction does not have (a potion: a buff or a poison
## that is new, longer or stronger). One running out is stepped alike on both sides, so a buff or a poison the
## prediction holds longer than the host is the prediction's mistake (a vitals correction), not an event.
static func effect_event(pred: Vitals, host: Vitals) -> bool:
	return host.buff_ticks > pred.buff_ticks or host.buff_pct > pred.buff_pct or host.poison_ticks > pred.poison_ticks \
		or host.poison_damage > pred.poison_damage


## A blow passed this player in their dash (Arena.near_miss, the host's to judge): the host has them at more stamina than the prediction, by just
## what that gives, and at nothing else otherwise. Only while the dash's own wait keeps stamina from coming back: past it a difference is the
## regeneration out of step, the prediction's mistake.
static func near_miss_event(pred: Vitals, host: Vitals) -> bool:
	if host.stamina - pred.stamina != Config.NEAR_MISS_STAMINA or Config.NEAR_MISS_STAMINA <= 0 or pred.stamina_wait <= 0:
		return false
	var without: Vitals = host.copy()
	without.stamina = pred.stamina
	return without.same_wire(pred)


## Nobody is up on the map any more to raise this player, who is down: the host made the wait shorter (Vitals.hurry_alone), and nothing else differs.
static func alone_event(pred: Vitals, host: Vitals) -> bool:
	var from: int = Config.DOWN_TICKS - Config.DOWN_TICKS_ALONE
	if host.life != Vitals.Life.DOWN or pred.life_ticks >= from or host.life_ticks < from:
		return false
	var without: Vitals = host.copy()
	without.life_ticks = pred.life_ticks
	return without.same_wire(pred)


## M3b: the host moved this player to map `p_map` (data `p_data`) and says where it stands there after
## frame `state.ack`: take that state and replay the frames after it on the new map (a map change is
## not a prediction error, so nothing is counted but the switch).
func switch_map(p_data: WorldData, p_map: int, state: NetProtocol.PlayerState) -> void:
	data = p_data
	map = p_map
	switches += 1
	var host: PlayerSim = _sim_of(state)
	host.action_cell = sim.action_cell
	host.action_aim = sim.action_aim
	base_seq = maxi(base_seq, state.ack)
	base = host
	while not pending.is_empty() and pending[0].frame.seq <= state.ack:
		pending.pop_front()
	_replay(host)


## Replays the unacknowledged frames from `from` with the rule the host applies to each frame (a use
## aimed on another map starts nothing: the host refuses it).
func _replay(from: PlayerSim) -> void:
	sim = from.copy()
	for p: Pending in pending:
		var events: int = sim.step(data, p.frame.dir, p.frame.look, anim_on_map(p.frame), p.frame.cell, Config.NET_TICK,
			p.frame.dash, p.frame.interact, p.frame.aim, channel_on_map(p.frame), p.dash_cost, p.frame.cuts, p.frame.strolls)
		if p.frame.op == NetProtocol.Op.AIM:
			sim.turn_arrow(p.frame.item, p.frame.aim)
		_after_step(events, false)
		p.after = sim.copy()


## M4b: what the host does after a step that the prediction does too: the respawn at the spawn slot (on
## the surface; from another map the host sends the surface and switch_map takes over). M5c: at the spawn slot of the
## altar where the client's world has it now (it moves), and not while it is carried (the host waits too).
func _after_step(events: int, count: bool = true) -> void:
	if events & PlayerSim.RESPAWN and map == Config.MAP_SURFACE and data != null and data.altar_rect.has_area():
		sim.respawn(respawn_feet())
		if count:
			respawns += 1


## M5c: where this player respawns: its spawn slot around the altar as the client's world has it (GameWorld.spawn_point's
## rule), or `spawn_feet` when no slot was set (tests that set the feet themselves).
func respawn_feet() -> Vector2:
	if spawn_slot < 0 or data == null or not data.altar_rect.has_area():
		return spawn_feet
	var slots: Array[Vector2i] = Village.slot_offsets(data, data.altar_rect)  # 2-2c: as GameWorld.spawn_point
	return data.altar_center_px() + Vector2(slots[spawn_slot % slots.size()])


## M5c: whether frame `f` starts the purification channel on this map (a CHANNEL aimed on another map is refused by the
## host, like a use).
func channel_on_map(f: NetProtocol.InputFrame) -> bool:
	return f.channel and not (NetProtocol.op_has_map(f.op) and f.map != map)


## The action frame `f` starts on this map: its own, unless it is a request aimed on another map.
func anim_on_map(f: NetProtocol.InputFrame) -> int:
	if NetProtocol.op_has_map(f.op) and f.map != map:
		return -1
	return f.anim


static func _sim_of(state: NetProtocol.PlayerState) -> PlayerSim:
	var host: PlayerSim = PlayerSim.new()
	host.pos = state.pos
	host.facing = state.facing
	host.walking = state.walking
	host.action = state.action
	host.action_tick = state.action_tick
	host.vit = state.vitals_or_full()
	host.channel_tick = state.channel  # M5c: around the feet tile (a channel never moves)
	if state.channel > 0:
		host.channel_cell = Aim.feet_cell(state.pos)
	return host


func to_dict() -> Dictionary:
	return {
		"frames": frames, "reconciles": reconciles, "corrections": corrections, "max_error_px": max_error_px,
		"facing_corrections": facing_corrections, "action_corrections": action_corrections,
		"stale": stale, "pending": pending.size(), "dropped_unsent": dropped_unsent, "next_seq": next_seq,
		"map": map, "switches": switches, "other_map": other_map,
		"event_corrections": event_corrections, "max_event_error_px": max_event_error_px,
		"vitals_corrections": vitals_corrections, "respawns": respawns,
		"replay_jumps": replay_jumps, "max_replay_jump_px": max_replay_jump_px,
		"refused_snares": refused_snares, "max_refused_px": max_refused_px, "last_error_px": last_error_px,
	}
