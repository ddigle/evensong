class_name Interpolation
extends RefCounted
## Another player's states as received from the host, drawn a little in the past so there is
## always a newer state to move towards (Config.NET_INTERP_DELAY_MS, 2 batch intervals at 20 Hz:
## one lost batch does not stop anybody).
##
## Times are host ticks (float). sample(t) interpolates the position linearly between the states
## around t and takes facing and walking from the older one; before the first state it holds the
## first, after the last it holds the last (no guessing ahead, so a stop is exact).
## After a quiet spell (no batches while nobody moved) the first new state would otherwise be
## stretched over the whole quiet time; push() inserts the previous state again one batch interval
## earlier, so the player starts moving when they really did.
## M2b: a state also says which body action plays and for how many frames (= host ticks) it has, so
## the action's start tick is known: sample(t) shows an action from the tick it started (also when
## that lies between two states) and counts its frames at t, until it ends. The held item comes from
## the older state.
## M3b: a state also says which map the player is on. A state on another map than the ones before it
## (the player went down or up) drops them: positions on two maps are never blended, and the player
## shows on its new map from the first state there (SessionClient draws only those on its own map).
## M4b: a state also carries the player's vitals (null = at rest); the older state's are shown (a hurt or
## down pose, the hit flash, the down and revive bars).
## M5c: a state also carries the purification channel's ticks (shown from the tick it started, counted on like an action,
## until it runs its time) and whether the player carries the altar (the older state's).

const MAX_SNAPS: int = 64

class Snap:
	extends RefCounted
	var tick: float = 0.0
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	var strolls: bool = false
	var action: int = -1
	var action_tick: int = 0
	var drinks: bool = false  # the action is that (PlayerState.drinks)
	var turn: int = 0
	var held: StringName = &""
	var map: int = Config.MAP_SURFACE
	var vitals: Vitals = null
	var channel: int = 0
	var carrying: bool = false

	func copy_at(t: float) -> Snap:
		var s: Snap = Snap.new()
		s.tick = t
		s.pos = pos
		s.facing = facing
		s.walking = walking
		s.strolls = strolls
		s.action = action
		s.action_tick = action_tick
		s.drinks = drinks
		s.turn = turn
		s.held = held
		s.map = map
		s.vitals = vitals
		s.channel = channel
		s.carrying = carrying
		return s

	## The tick this snap's action started (only meaningful with an action).
	func action_start() -> float:
		return tick - action_tick


var snaps: Array[Snap] = []
var interval_ticks: float = float(Config.NET_TICK_RATE) / Config.NET_STATE_HZ


func push(tick: int, state: NetProtocol.PlayerState) -> void:
	var s: Snap = Snap.new()
	s.tick = float(tick)
	s.pos = state.pos
	s.facing = state.facing
	s.walking = state.walking
	s.strolls = state.strolls
	s.action = state.action
	s.action_tick = state.action_tick
	s.drinks = state.drinks
	s.turn = state.turn
	s.held = state.held
	s.map = state.map
	s.vitals = state.vitals.copy() if state.vitals != null else null
	s.channel = state.channel
	s.carrying = state.carrying
	if not snaps.is_empty():
		var last: Snap = snaps.back()
		if s.tick <= last.tick:
			return
		if last.map != s.map:
			snaps.clear()  # another map: nothing to blend with
			snaps.append(s)
			return
		if s.tick - last.tick > 1.5 * interval_ticks:
			var again: Snap = last.copy_at(s.tick - interval_ticks)
			if again.action >= 0:  # the same action, counted on to the copy's tick (or over by then)
				again.action_tick += roundi(again.tick - last.tick)
				if again.action_tick >= PlayerSim.action_ticks(again.action):
					again.action = -1
					again.action_tick = 0
			if again.channel > 0:  # M5c: the same for the channel
				again.channel += roundi(again.tick - last.tick)
				if again.channel >= Config.PURIFY_CHANNEL_TICKS:
					again.channel = 0
			snaps.append(again)
	snaps.append(s)
	while snaps.size() > MAX_SNAPS:
		snaps.pop_front()


func latest() -> Snap:
	return snaps.back() if not snaps.is_empty() else null


## State at host tick `t` (null before anything arrived). Drops states it will not need again.
func sample(t: float) -> Snap:
	if snaps.is_empty():
		return null
	while snaps.size() >= 2 and snaps[1].tick <= t:
		snaps.pop_front()
	var a: Snap = snaps[0]
	var b: Snap = snaps[1] if snaps.size() > 1 else null
	var out: Snap = a.copy_at(t)
	if b != null and t > a.tick:
		var w: float = clampf((t - a.tick) / (b.tick - a.tick), 0.0, 1.0)
		out.pos = a.pos.lerp(b.pos, w)
		out.strolls = b.strolls  # what he goes by from the one to the other is the newer's
	_action_at(a, b, t, out)
	_channel_at(a, b, t, out)
	return out


## M5c: the channel shown at `t`, like an action: the newer state's if it had started by then, else the older state's
## counted on while it still runs (a channel lasts Config.PURIFY_CHANNEL_TICKS), else none.
static func _channel_at(a: Snap, b: Snap, t: float, out: Snap) -> void:
	out.channel = 0
	if b != null and b.channel > 0 and t >= b.tick - b.channel:
		out.channel = clampi(floori(t - (b.tick - b.channel)), 1, Config.PURIFY_CHANNEL_TICKS - 1)
		return
	if a.channel > 0:
		var n: int = floori(t - (a.tick - a.channel))
		if n >= 1 and n < Config.PURIFY_CHANNEL_TICKS:
			out.channel = n


## The action shown at `t`: the newer state's if it had started by then, else the older state's
## while it still runs (counted on from the older state), else none.
static func _action_at(a: Snap, b: Snap, t: float, out: Snap) -> void:
	out.action = -1
	out.action_tick = 0
	out.drinks = false
	if b != null and b.action >= 0 and t >= b.action_start():
		out.action = b.action
		out.drinks = b.drinks
		out.action_tick = clampi(floori(t - b.action_start()), 0, PlayerSim.action_ticks(b.action) - 1)
		out.facing = b.facing  # its own from its first frame on: the older state's is of what he did before
		out.turn = b.turn
		return
	if a.action >= 0:
		var n: int = floori(t - a.action_start())
		if n >= 0 and n < PlayerSim.action_ticks(a.action):
			out.action = a.action
			out.drinks = a.drinks
			out.action_tick = n


## Estimate of the host's tick from the client's clock, from the batch stamps. The local side is
## wall time in ticks (now_ticks), not the client's physics tick count: a client process that
## stalls and then catches up several physics ticks at once would otherwise push the estimate ahead
## and draw past the newest state (seen with 10 processes on one machine).
## offset = host tick - local time when a batch arrives = true offset - network delay; the largest
## recent value is the least delayed. It decays very slowly so a clock drift
## cannot pin it, and the next batch above it resets it.
## A host that hitches loses ticks for good (Godot runs at most 8 physics ticks a frame), and a route can get slower: every
## batch from then on comes late against the estimate, and the decay (7 ticks a minute) would leave every other player and
## enemy drawn past its newest state, in 20 Hz steps, for minutes (measured: 5 s after a 0.7 s host hitch, 75 of 75 frames).
## So when the batches of a whole buffer (Config.NET_INTERP_DELAY_MS of host time) all came later than the buffer can hide
## (late_ticks), the estimate steps down to the least late of them. One late batch changes nothing (the next one in
## time ends the row), and a bunch after a gap in the network ends where it was (a batch above the estimate raises it at
## once, before anything is drawn).
class RemoteClock:
	extends RefCounted
	const DECAY_PER_TICK: float = 0.002
	var offset: float = 0.0
	var known: bool = false
	## Steps down so far (results).
	var resyncs: int = 0
	var _last_local: float = 0.0
	## The batches in a row that came too late: the first one's host tick (-1 = none) and the best offset among them.
	var _late_from: int = -1
	var _late_best: float = 0.0

	func observe(host_tick: int, local_tick: float) -> void:
		var sample: float = float(host_tick) - local_tick
		if not known:
			offset = sample
			known = true
		else:
			offset = maxf(sample, offset - DECAY_PER_TICK * maxf(local_tick - _last_local, 0.0))
			_step_down(host_tick, sample)
		_last_local = local_tick

	func _step_down(host_tick: int, sample: float) -> void:
		if offset - sample <= late_ticks():
			_late_from = -1
			return
		if _late_from < 0:
			_late_from = host_tick
			_late_best = sample
		_late_best = maxf(_late_best, sample)
		if host_tick - _late_from >= SessionClient.interp_delay_ticks():
			offset = _late_best
			_late_from = -1
			resyncs += 1

	## How late a batch may come before a player is drawn past it: the buffer less the wait for the batch after it.
	static func late_ticks() -> float:
		return SessionClient.interp_delay_ticks() - float(Config.NET_TICK_RATE) / Config.NET_STATE_HZ

	func host_tick_at(local_tick: float) -> float:
		return local_tick + offset

	## This machine's monotonic clock in ticks.
	static func now_ticks() -> float:
		return Time.get_ticks_usec() * Config.NET_TICK_RATE / 1000000.0
