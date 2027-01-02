class_name NetCombat
extends RefCounted
## M4b, a session client: the combat of the map this client is on, as the host sends it (the host owns it:
## net/session_host.gd steps one Arena per map). Kept as tracks and drawn through a mirror Arena
## (Arena.mirror, never stepped) that a CombatView draws like offline.
##
## - Enemy batches (NetProtocol.EnemyBatch: every heretic of the map and the shrine's HP at a host tick,
##   unreliable while anything changes, a reliable keyframe after, and one right after a welcome / map
##   entry) become a track per heretic. A heretic missing from a batch is gone from that tick on.
## - Shot events (reliable): a shot let go (where, when, weapon, aim) and where and when it stopped. The
##   client flies it itself between the two along the same aim vector at the weapon's speed.
##
## Drawing time (PROVISIONAL rule, README "M4b 적 그리기"): like the other players (net/interpolation.gd),
## positions are drawn Config.NET_INTERP_DELAY_MS behind the newest host time this client knows (t_fresh =
## RemoteClock.host_tick_at(now), t_draw = t_fresh - the delay): heretics' positions, HP, hurt and death
## frames, and the shots of other players. Two things are drawn at t_fresh instead, without the delay:
## a heretic's attack (the wind-up, the knife raised = the telegraph: Config.NET_ENEMY_WINDUP_FRESH, so a
## player sees it as early as the wire allows and can still dodge) and this client's own shots (from the
## moment he lets them go: let_go). An attack the delayed sample is still in when
## it is over at t_fresh shows the heretic chasing (the state after an attack).
##
## M6b: thrown potions come like the shots (the host's thrown / broke events, reliable) and fly here on the
## host's own steps (Arena.flask_points from where it left the hand toward where it lands): drawn until the tick
## it broke, then its splash at the broke event's point for Config.SPLASH_SHOW_TICKS; this client's own bottles
## at t_fresh, the others' at t_draw (like the shots). A heretic's poison is a flag in the enemy batch (its mark).
##
## M9c: the skills. A skill's shot (the piercing arrow, the fan's arrows) comes like a weapon's and flies at its skill's speed and
## reach (the piercing arrow drawn with its tail). Bursts, strikes and zones come as events with the host tick they showed age 0:
## drawn with the host's age at the drawing time (this client's own, and those following this client's player, at t_fresh; the
## others at t_draw), a burst or a zone that follows a player around that player as drawn here; a strike until its delay is up
## (its landing is a burst event, its hits come with the batches), a zone until its duration is up or its early end. A ward over a
## player until its time is up (the shield, Player._sync_view). A heretic's stun, slow and taunt are marks in the batch.
##
## M11c: the creatures near this player (NetProtocol.CreatureBatch: a track per creature, drawn at t_draw like the heretics) fill the mirror
## arena's herd (surface only), which CombatView draws, Capture.target_at picks from and the bots aim at. One missing from a batch is gone
## or out of this client's view. Its HP, flash and marks are the host's; a click this machine refused shows the refused mark at once
## (mark_refused).
##
## M12c: on a map whose snapshot brought a boss site (the dungeon) the mirror arena holds a mirror fight (BossFight.mirror) that `boss`
## (net/net_boss.gd) fills from the batches' boss block and the fight's events; CombatView draws it, the HUD's bar and the bots read it.
##
## 2-4a: the heretic kinds (protocol v18; HereticKindsView draws the mirror's like offline). A knife is drawn as above. What warns a player of
## the others is drawn at t_fresh too: the aim and the landing spot (the batch's tail), a swelling body alive or dead, and everything they
## throw and leave, flown and aged here on the host's own steps from its events (FoeShotTrack, BombTrack, GroundTrack: a thing made on host
## tick T has taken t - T + 1 steps after tick t), until its end event or its time is up. The bursts that end one of them (FRESH_BURSTS) too.
## A charge (FoeTrack.run_pos): the body runs at t_fresh from the newest batch along its locked aim at the kind's speed, as far as the host's
## own steps allow (Movement.can_stand, the light, charge_px). When the host says it is over the body stands at that batch's place until
## t_draw gets there (FoeTrack.body_time), or it would jump back the delay's worth of run; the same for an attack cut off by a stun or a
## death. What the run went too far by the time the word came (a player hit and that batch lost) is taken back slowly (FoeSlip).
## The surface's small shrines (ASH_SHRINE) are the sources of a mirror CorruptionSpread, never stepped; their HP is kept for playing on alone.

## M9c: a strike on its way (Arena.Strike: it lands at tick + delay).
class StrikeTrack:
	extends OwnTrack
	var id: int = 0
	var kind: int = 0
	var owner: int = NetProtocol.NO_SLOT
	var tick: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var delay: int = 0

	func age(t: float, now: float) -> int:
		return mini(aged(t, tick, now), delay - 1)

	func over(t: float, now: float) -> bool:
		return never_came(now) if not told else floori(t) - tick >= delay


## What a guest lets go leaves his hand here at once (let_go), not when the host's word of it is here, a way there and back later: it goes at OWN_PACE of its
## speed until the host's has caught up with it, and is that one from there on, so it meets what it meets when it did. View only. PROVISIONAL: at half, an arrow
## is the host's own after 55 px at 200 ms, 22 px at 50 ms. The steps a shot is looked at by for what stops it; how many ticks after the host told of the frame
## that let it go it is waited for in sight (his shot's word is resent when it is lost, a state is not: it may come after), and at most.
const OWN_PACE: float = 0.5
const OWN_LOOK: float = 0.5
const OWN_WAIT_TICKS: int = 15
const OWN_KEEP_AT_MOST: int = 120
## PROVISIONAL (by count, six heretics about him 200 ms away): it only goes on, and makes up no faster than at so many times its speed for what it was behind. The
## host's time as this machine takes it goes to and fro by as much as 6 ticks (RemoteClock), and it went with that, 21 px back.
const OWN_HASTE: float = 2.0
var _own_id: int = 0  # below nought: those the host has not told of yet are among the others by such a one, and are shown by it to the end
var _own_now: float = 0.0  # what they go by: this machine's own ticks (sample)


class OwnTrack:
	extends RefCounted
	var item: StringName = &""
	## When he saw it leave (_own_now; INF: he did not), under which id it is shown (0: the host's), by which of his frames he let it go and with which he had
	## begun to, whether the host has told of it, and until when it is seen without. How many ticks of its way it is seen to have made, and when that was.
	var since: float = INF
	var shown_id: int = 0
	var seq: int = 0
	var begun: int = 0
	var told: bool = true
	var due: float = INF
	## The host's tick by which it had handled that frame: one it lets go later is another (-1: not yet).
	var done_at: int = -1
	var went: float = 0.0
	var went_at: float = 0.0

	func ahead(now: float) -> float:
		return (now - since) * OWN_PACE

	## On to `to` (ticks of its way) by `now`.
	func goes(to: float, now: float) -> float:
		went = clampf(to, went, went + maxf(now - went_at, 0.0) * OWN_HASTE)
		went_at = now
		return went

	## How old (ticks) what stays a while, begun at the host's tick `began`, is seen at its time `t`, `now` by _own_now: his own from when his hand came down, at
	## OWN_PACE until the host's is as old, so it strikes and ends when that does; it never goes back, whatever that time does. One the host has not leaves as it
	## came, back to nought and out of sight below that.
	func aged(t: float, began: int, now: float) -> int:
		var real: int = floori(t) - began
		if since == INF:
			return real
		if unseen(now):
			return floori(went - (now - due) * OWN_HASTE)
		return floori(goes(maxf(real if told else 0, ahead(now)), now))

	func is_now(was: OwnTrack) -> void:
		since = was.since
		shown_id = was.shown_id
		went = was.went
		went_at = was.went_at

	## No longer seen, for want of the host's word; should that still come, it is this one all the same (NetCombat._known).
	func unseen(now: float) -> bool:
		return not told and now >= due

	func never_came(now: float) -> bool:
		return not told and now - since > OWN_KEEP_AT_MOST


## M9c: a skill's burst as the host's event tells it (Arena.Burst at its age, drawn by CombatView).
class BurstTrack:
	extends OwnTrack
	var id: int = 0
	var kind: int = 0
	var owner: int = NetProtocol.NO_SLOT
	var follow: int = NetProtocol.NO_SLOT
	var tick: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var aim: int = 0
	var arc_deg: float = 360.0
	## A standing zone's heal (_on_beat), told when it comes: the zone's track is gone before its last one is.
	var pulse: bool = false
	## What it is of when it is no skill cast there (NetProtocol.BURST_BLOW, BURST_WALLED).
	var after: int = 0

	func of_kind() -> StringName:
		return StringName(str(kind))

	## How many ticks old it is seen at host time `t`, `now` by _own_now: his own goes on from when his hand came down.
	func age(t: float, now: float) -> int:
		return floori(t) - tick if since == INF else floori(now - since)

	func over(t: float, now: float) -> bool:
		return never_came(now) if not told else age(t, now) >= Config.SKILL_BURST_TICKS


## M9c: a healing zone (Arena.Zone: until tick + duration, or its early end).
class ZoneTrack:
	extends OwnTrack
	var id: int = 0
	var kind: int = 0
	var owner: int = NetProtocol.NO_SLOT
	var follow: int = NetProtocol.NO_SLOT
	var tick: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var duration: int = 0
	var end_tick: int = -1

	func over(t: float, now: float) -> bool:
		return never_came(now) if not told else floori(t) - tick >= duration or end_tick >= 0 and floori(t) >= end_tick

## M6b: one thrown potion as the host's events tell it. `path` = where it is after each host tick from the tick it
## left the hand (Arena.flask_points, the host's own steps), up to the tick it lands on its target.
class FlaskTrack:
	extends OwnTrack
	## IMPL (named in M6-fix): ticks of path beyond the ticks a whole range takes (float slack), and how long a
	## bottle without its broke event stays before the client forgets it (1 s).
	const FLASK_PATH_SPARE_TICKS: int = 2
	const FLASK_WAIT_BROKE_TICKS: int = Config.NET_TICK_RATE
	var id: int = 0
	var owner: int = 255
	## M9 review: the slot of the ally a healing or buff bottle follows (NetProtocol.NO_SLOT = none): its path is built again
	## toward that player as drawn here while it flies (NetCombat.sample), like the host's bottle follows the ally (Arena).
	var follow: int = 255
	## Whether its thrown event came (a late client may get only the splash).
	var thrown: bool = false
	var tick: int = 0
	var origin: Vector2 = Vector2.ZERO
	var target: Vector2 = Vector2.ZERO
	var path: PackedVector2Array = PackedVector2Array()
	## The broke event: its host tick (-1 = not yet) and the splash point.
	var end_tick: int = -1
	var end_pos: Vector2 = Vector2.ZERO

	## The flight's points tick by tick, the host's steps without its walls (the broke event cuts it): at most the
	## ticks a whole range takes plus FLASK_PATH_SPARE_TICKS (it stops on the tick it lands). 2-4a: `walls` (a firebomb's bottle,
	## BombTrack): the map whose walls break it here too (Arena._step_bomb).
	func build_path(walls: WorldData = null) -> void:
		path.clear()
		var at: Vector2 = origin
		for i: int in ceili(Config.THROW_RANGE_PX / (Config.THROW_SPEED / Config.NET_TICK_RATE)) + FLASK_PATH_SPARE_TICKS:
			var arrive: bool = Arena.flask_arrives(at, target)
			for to: Vector2 in Arena.flask_points(at, target):
				if walls != null and not Combat.line_clear(walls, at, to):
					arrive = true  # it breaks where it was
					break
				at = to
			path.append(at)
			if arrive:
				break

	## The last path index it is still in the air (the next tick it lands or breaks).
	func last_flying() -> int:
		var n: int = path.size() - 2
		if end_tick >= 0:
			n = mini(n, end_tick - tick - 1)
		return n

	## Where the bottle is at host time `t` (after tick floor(t)'s step, between ticks on the way), or Vector2.INF
	## when it is not in the air.
	func pos_at(t: float) -> Vector2:
		return on_way(t - tick) if thrown and t >= tick else Vector2.INF

	func on_way(k: float) -> Vector2:
		var last: int = last_flying()
		var i: int = floori(k)
		if i > last or path.is_empty():
			return Vector2.INF
		if i < last:
			return path[i].lerp(path[i + 1], k - i)
		return path[i]

	## Where it is drawn then, `now` by _own_now: one he saw leave his hand is there from then on (OwnTrack).
	func seen_at(t: float, now: float) -> Vector2:
		if since == INF:
			return pos_at(t)
		if unseen(now):
			return Vector2.INF
		var last: int = last_flying()
		var k: float = t - tick if told else 0.0
		return on_way(goes(maxf(k, minf(ahead(now), last)), now) if k <= last else k)

	## The splash's age at host time `t` (-1 = no splash shown then).
	func splash_age(t: float) -> int:
		if end_tick < 0:
			return -1
		var age: int = floori(t) - end_tick
		return age if age >= 0 and age < Config.SPLASH_SHOW_TICKS else -1

	## Gone for good by host time `t`: its splash shown; without a broke event (it cannot be lost: reliable, but a
	## map change may cut it off), FLASK_WAIT_BROKE_TICKS after its flight and splash would have ended.
	func over(t: float, now: float = 0.0) -> bool:
		if not told:
			return never_came(now)
		if end_tick >= 0:
			return floori(t) - end_tick >= Config.SPLASH_SHOW_TICKS
		return t - tick > path.size() + Config.SPLASH_SHOW_TICKS + FLASK_WAIT_BROKE_TICKS


## 2-4a: a firebomb's bottle (Arena.bombs): a thrown potion's flight, its walls known here too. The fire it leaves is a GroundTrack.
class BombTrack:
	extends FlaskTrack

	## Gone for good by host time `t`: it broke (its event, or here: it landed or hit a wall).
	func over(t: float, _now: float = 0.0) -> bool:
		return floori(t) - tick > last_flying()


## 2-4a: a crossbow's bolt or a root's spit (Arena.bolts, spits). `bolt` is the one object the view keeps while it is drawn (its `done` says
## it ended somewhere, so a spit's splash shows there).
class FoeShotTrack:
	extends RefCounted
	var sub: int = NetProtocol.FoeShot.BOLT
	var tick: int = 0
	var bolt: BossFight.Bolt = BossFight.Bolt.new()
	## The host's own flight without its players (Arena._step_bolt), stepped as far as it was asked for: where it is after each host tick from
	## `tick` on; done once a wall, the light or its range stops it.
	var sim: BossFight.Bolt = BossFight.Bolt.new()
	var path: PackedVector2Array = PackedVector2Array()
	## And whether it goes slowly there (Talents.SPITS). The host's words that it begins to or ceases to, those not flown to yet.
	var slow: PackedByteArray = PackedByteArray()
	var turns: Array[NetProtocol.ShotEvent] = []
	## The host's word of its end: the tick (-1 = not yet), where, and whether it stopped there ("gone": it just is no more).
	var end_tick: int = -1
	var end_pos: Vector2 = Vector2.ZERO
	var stopped: bool = false
	var why: String = ""  # Bolt.stopped_by
	var struck_by: int = 0  # "struck": his slot

	func setup(e: NetProtocol.ShotEvent) -> void:
		sub = e.sub % NetProtocol.FoeShot.SLOW_BOLT
		tick = e.tick
		sim.dragged = e.sub >= NetProtocol.FoeShot.SLOW_BOLT
		var kind: StringName = HereticSim.CROSSBOW if sub == NetProtocol.FoeShot.BOLT else HereticSim.ROOT
		for b: BossFight.Bolt in [bolt, sim]:
			b.id = e.id
			b.born = e.tick
			b.origin = e.pos
			b.pos = e.pos
			b.angle = e.angle
			b.dir = Vector2.from_angle(e.angle)
			b.speed = HereticSim.kind_num(kind, "bolt_speed")
			b.left = _left(0.0)

	## The ticks it has yet to fly, `gone` px from where it was let go.
	func _left(gone: float) -> int:
		var kind: StringName = HereticSim.CROSSBOW if sub == NetProtocol.FoeShot.BOLT else HereticSim.ROOT
		return ceili((HereticSim.kind_num(kind, "bolt_range_px") - gone) / maxf(sim.speed, 1.0) * Config.NET_TICK_RATE)

	## The host's word that it goes on another way from `e.tick` on: what was flown ahead of that is flown again.
	func turn(e: NetProtocol.ShotEvent) -> void:
		var at: int = e.tick - tick
		if at < 0:
			return
		turns.append(e)
		if path.size() > at:
			path.resize(at)
			slow.resize(at)
		if path.size() == at:
			_take_turn()

	func _take_turn() -> void:
		var e: NetProtocol.ShotEvent = turns.pop_front()
		sim.pos = e.pos
		sim.dragged = e.sub >= NetProtocol.FoeShot.SLOW_BOLT
		sim.owed = 0.0
		sim.left = _left(sim.origin.distance_to(e.pos))
		sim.done = false
		sim.stopped_by = ""

	## Puts `bolt` where it is at host time `t` in `world` (the mirror arena: its walls and light). False: not in the air then (`bolt.done`: it
	## stopped, at bolt.pos).
	func fly(t: float, world: Arena) -> bool:
		if t < tick:
			return false
		var i: int = floori(t) - tick
		var nobody: Array[Player] = []
		while path.size() <= i + 1 and not sim.done:
			if not turns.is_empty() and tick + path.size() >= turns[0].tick:
				_take_turn()
			world._step_bolt(sim, nobody)
			path.append(sim.pos)
			slow.append(int(sim.dragged))
		if end_tick >= 0 and t >= end_tick:
			bolt.pos = end_pos
			bolt.done = stopped
			bolt.stopped_by = why
			return false
		if sim.done and i >= path.size() - 1:
			bolt.pos = sim.pos
			bolt.done = true
			bolt.stopped_by = sim.stopped_by
			return false
		bolt.dragged = slow[i] == 1
		bolt.pos = path[i].lerp(end_pos if end_tick == tick + i + 1 else path[i + 1], t - floorf(t))
		return true


## 2-4a: burning ground or a corruption pool (Arena.fires, pools).
class GroundTrack:
	extends RefCounted
	var id: int = 0
	var sub: int = NetProtocol.Ground.FIRE
	var tick: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var ticks: int = 0
	## The tick it went early (put out, cleansed, cleared; -1 = it did not).
	var end_tick: int = -1
	var quelled: bool = false

	func over(t: int) -> bool:
		return t >= tick + ticks - 1 or (end_tick >= 0 and t >= end_tick)

	## As the host's arena has it after tick `t` (a pool starts at age 1 and counts to one more: Arena.add_pool).
	func at(t: int) -> Arena.Fire:
		var g: Arena.Fire = Arena.Fire.new()
		var pool: int = 1 if sub != NetProtocol.Ground.FIRE else 0
		g.id = id
		g.pos = pos
		g.radius = radius
		g.born = tick
		g.age = t - tick + 1 + pool
		g.ticks = ticks + pool
		g.quelled = quelled
		g.rise = Config.BREATH_RISE_TICKS if sub == NetProtocol.Ground.BREATH else 0
		return g

## One received heretic state at a host tick (its timed state's start as a whole host tick).
class FoeSnap:
	extends RefCounted
	var tick: int = 0
	var e: NetProtocol.EnemyState
	var since: int = 0


## 2-4a: one attack of a heretic as its batches tell it: those in a row with one start tick (an elite's second charge has its own).
class FoeAttack:
	extends RefCounted
	var since: int = 0
	## How many it started before (its charge's sound plays once each: HereticKindsView).
	var nth: int = 0
	## The first and the newest batch in it, and the first one after it (null: under way as far as this client knows).
	var first: FoeSnap
	var last: FoeSnap
	var end: FoeSnap = null
	## A charge's line from first.pos along its aim: nothing stops it up to `free` px; `blocked`: something does right after.
	var free: float = 0.0
	var blocked: bool = false


## 2-4a: how far off the host's word a body was drawn when the word came, from host time `from` on (until then: what `before` says).
class FoeSlip:
	extends RefCounted
	## IMPL: how fast (px per tick) it comes back, and the most it does so (farther off it jumps).
	const PX_PER_TICK: float = 0.5
	const MAX_PX: float = 48.0
	var off: Vector2 = Vector2.ZERO
	var from: float = 0.0
	var before: FoeSlip = null

	func at(t: float) -> Vector2:
		if t < from:
			return before.at(t) if before != null else Vector2.ZERO
		return off.limit_length(maxf(off.length() - (t - from) * PX_PER_TICK, 0.0))


## PROVISIONAL (_own_blows): how far from where his shot ended the foe it met is drawn (px: the push of it, a step, the states' distance), from where one flew by (it may
## have gone through) and out of the arc he struck by hand (farther: more of a friend's blows are taken for his; less: more of his are missed); what that lost to it shows
## with the first state after it, a tick early or late at most; how long one is kept; what stops a shot by being hurt; and which bursts are blows on a place.
const OWN_BLOW_PX: float = 20.0
const OWN_PASS_PX: float = 12.0
const OWN_HAND_PX: float = 14.0
const OWN_BLOW_TICKS: int = 1
const OWN_KEEP_TICKS: int = 12
## IMPL: a batch comes every third tick; a foe moves no farther in that time.
const GUARDED_SEEN_TICKS: int = 6
const GUARDED_SEEN_PX: float = 8.0
const OWN_STOPS: PackedStringArray = ["heretic", "creature", "boss"]
const OWN_BURSTS: Dictionary[int, HereticSim.Struck] = {Arena.BurstKind.HOLY: HereticSim.Struck.AFAR_SKILL, Arena.BurstKind.RAIN: HereticSim.Struck.SIGNATURE,
	Arena.BurstKind.ROCKS: HereticSim.Struck.SIGNATURE, Arena.BurstKind.SLAM: HereticSim.Struck.HAND_SKILL, Arena.BurstKind.CRUSH: HereticSim.Struck.HAND_SKILL,
	Arena.BurstKind.HEAVY: HereticSim.Struck.HAND_SKILL, Arena.BurstKind.SWEEP: HereticSim.Struck.HAND_SKILL}


class FoeTrack:
	extends RefCounted
	## IMPL (2-4a): the attacks kept (an elite's two charges and the ones before).
	const ATTACKS_KEPT: int = 4
	var id: int = 0
	var snaps: Array[FoeSnap] = []
	## The host tick of the first batch it was missing from (-1 = still there).
	var gone_at: int = -1
	## 2-4a: its kind and elite mark as a bare heretic (their numbers), its attacks (oldest first), where the body was drawn last (INF: not yet)
	## and the last slip (null: none).
	var as_kind: HereticSim = HereticSim.new()
	var attacks: Array[FoeAttack] = []
	var drawn: Vector2 = Vector2.INF
	var slip: FoeSlip = null
	## perf [10]: the heretic NetCombat.sample draws for it, filled again in place every frame (null: not drawn yet).
	var sim: HereticSim = null
	## The HP and the ticks of its flash it was drawn with last.
	var hp_drawn: int = -1
	var flash_drawn: int = 0
	var state_drawn: int = 0  # the host tick of the state its HP is drawn by
	var spoiled: int = -1  # the `since` of the attack this player struck too early (_spoil); -1: none

	## Batch state `s` is its newest.
	func add(s: FoeSnap) -> void:
		snaps.append(s)
		while snaps.size() > 64:
			snaps.pop_front()
		as_kind.kind = s.e.kind
		as_kind.elite = s.e.elite
		as_kind.trick = s.e.trick
		var at: FoeAttack = attacks.back() if not attacks.is_empty() else null
		var attacking: bool = s.e.state == HereticSim.State.ATTACK
		if at != null and at.end == null:
			if attacking and s.since == at.since:
				at.last = s
				return
			at.end = s
		if attacking:
			var next: FoeAttack = FoeAttack.new()
			next.since = s.since
			next.nth = at.nth + 1 if at != null else 0
			next.first = s
			next.last = s
			attacks.append(next)
			while attacks.size() > ATTACKS_KEPT:
				attacks.pop_front()

	func knife() -> bool:
		return as_kind.kind == HereticSim.KNIFE

	## The last attack the host was in by host time `t` (over by then or not), or null.
	func attack_at(t: float) -> FoeAttack:
		for i: int in range(attacks.size() - 1, -1, -1):
			if attacks[i].first.tick <= t:
				return attacks[i]
		return null

	## The host time the body is drawn at when the drawing time is still behind it (-INF: never; a knife's always): the end of a charge or of an
	## attack that was cut off (a stun, a death, a bloated one's burst); `t_fresh` for a dead bloated one (it swells and bursts).
	func body_time(t_fresh: float) -> float:
		if knife() or snaps.is_empty():
			return -INF
		var n: FoeSnap = snaps.back()
		if as_kind.kind == HereticSim.BLOATED and n.e.state == HereticSim.State.DEAD and n.tick <= t_fresh:
			return t_fresh
		for i: int in range(attacks.size() - 1, -1, -1):
			var at: FoeAttack = attacks[i]
			if at.end != null and at.end.tick <= t_fresh:
				var whole: bool = not as_kind.charges() and at.end.tick >= at.since + as_kind.attack_len()
				return -INF if whole else float(at.end.tick)
		return -INF

	## How long attack `at` crouches (a named flagellant's oath: shorter).
	func crouch(at: FoeAttack) -> int:
		as_kind.oath = as_kind.kind == HereticSim.FLAGELLANT and at.last.e.does
		return as_kind.telegraph()

	## Its charge runs at `t` as far as this client knows: past the crouch, no word of its end by then.
	func running(at: FoeAttack, t: float) -> bool:
		return as_kind.charges() and at != null and t >= at.since + crouch(at) and (at.end == null or at.end.tick > t)

	## The body is drawn ahead of t_draw (a knife's never).
	func ahead(t_draw: float, t_fresh: float) -> bool:
		return body_time(t_fresh) > t_draw or running(attack_at(t_fresh), t_fresh)

	## Where charge `at` has the body at host time `t`: from its newest batch along its aim at the kind's speed (slowed: by the sweep, the only
	## slow there is), as far as the host's steps go in `world` (Arena._charge; null: no walls).
	func run_pos(at: FoeAttack, t: float, world: Arena) -> Vector2:
		var s: FoeSnap = at.last
		var dir: Vector2 = Vector2.from_angle(s.e.angle)
		var speed: float = as_kind.num("charge_speed") / Config.NET_TICK_RATE
		if s.e.slowed:
			speed *= 1.0 - Skills.num_f(Skills.SWEEP, "slow_pct") / 100.0
		var run_from: float = at.since + crouch(at)
		var known: float = maxf(s.tick, run_from)
		var off: float = (s.e.pos - at.first.e.pos).dot(dir)
		var gone: float = off if at.first.tick <= run_from else (known - run_from) * speed
		var on: float = (maxf(t, run_from) - known) * speed
		if on <= 0.0:
			return s.e.pos + dir * maxf(on, -maxf(gone, 0.0))
		on = minf(on, maxf(as_kind.num("charge_px") - gone, 0.0))
		if at.end != null:
			on = minf(on, maxf((at.end.e.pos - s.e.pos).dot(dir), 0.0))
		return s.e.pos + dir * (_free_to(at, dir, off, off + on, world) - off)

	## How far (px from first.pos, at most `want`) charge `at`'s line is free, every px of it looked at once; a batch past a stop (a door opened)
	## starts it anew there.
	func _free_to(at: FoeAttack, dir: Vector2, off: float, want: float, world: Arena) -> float:
		if world == null:
			return want
		if off > at.free:
			at.free = off
			at.blocked = false
		while not at.blocked and at.free < want:
			var next: Vector2 = at.first.e.pos + dir * (at.free + 1.0)
			if Movement.can_stand(world.data, next) and (Config.HERETIC_ENTERS_LIGHT or Combat.box_outside_light(world.data, world.safe, next)):
				at.free += 1.0
			else:
				at.blocked = true
		return minf(want, at.free)


## M11c: one received creature state at a host tick, and its track.
class CreatureSnap:
	extends RefCounted
	var tick: int = 0
	var e: NetProtocol.CreatureState


class CreatureTrack:
	extends RefCounted
	var id: int = 0
	var snaps: Array[CreatureSnap] = []
	## The host tick of the first batch it was missing from (-1 = still there).
	var gone_at: int = -1
	## The host tick it was first seen dead at (-1 = alive): how far its corpse is.
	var dead_at: int = -1
	## perf [10]: the creature NetCombat.sample draws for it, filled again in place every frame (null: not drawn yet).
	var sim: CreatureSim = null
	var hp_drawn: int = -1
	var state_drawn: int = 0
	var refused_drawn: bool = false


## A choice skill's cast as the host told of it: the one the mirror arena shows, of whom and since when.
class CastTrack:
	extends OwnTrack
	var cast: ChoiceCasts.Cast
	var owner: int = NetProtocol.NO_SLOT
	var tick: int = 0
	var seen: bool = false
	## His own: how many of its spots came down at the host's (_own_blows).
	var struck: int = 0

	func over(t: float, now: float) -> bool:
		return never_came(now) if not told else floori(t) - tick >= cast.over_at()


class ShotTrack:
	extends OwnTrack
	var id: int = 0
	var kind: int = Combat.Kind.ARROW
	## M9c: the piercing arrow (drawn with its tail).
	var pierce: bool = false
	var owner: int = 255
	var tick: int = 0
	var origin: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var speed: float = 0.0
	var life: int = 0
	var end_tick: int = -1
	var end_pos: Vector2 = Vector2.ZERO
	## 2-3 (SfxEars, Stuck3D): what stopped it (Arena.Shot.stopped_by) and the shot last drawn for it, which is told too, and where.
	var why: String = ""
	var drawn: Arena.Shot
	var free: float = 0.0  # one he saw leave: how many steps there are before what stops it here

	func ended(t: int, at: Vector2, p_why: String) -> void:
		end_tick = t
		end_pos = at
		why = p_why
		if drawn != null:
			drawn.stopped_by = why
			drawn.pos = at

	## Where the shot is at host tick `t` (after tick t's step, like the host's), or Vector2.INF when it is
	## not in the air then (not let go yet, or stopped).
	func pos_at(t: float) -> Vector2:
		var steps: float = t - tick + 1.0
		if steps < 0.0:
			return Vector2.INF
		if end_tick >= 0:
			if t >= end_tick:
				return Vector2.INF
			if t > end_tick - 1:
				return raw(end_tick - tick).lerp(end_pos, t - (end_tick - 1))
		elif steps > life + 1:
			return Vector2.INF
		return raw(steps)

	func raw(steps: float) -> Vector2:
		return origin + dir * (speed / Config.NET_TICK_RATE) * clampf(steps, 0.0, float(life))

	## Where it is drawn at host tick `t`, `now` by _own_now, in mirror `a`: at the host's place for it, or where it is ahead of that, no further than what stands
	## there. INF: not at all, nor where it is past the place at which it met something there.
	func seen_at(t: float, now: float, a: Arena) -> Vector2:
		if since == INF:
			return pos_at(t)
		if told and end_tick >= 0 and t >= end_tick or unseen(now):
			return Vector2.INF
		var real: float = t - tick + 1.0 if told else 0.0
		var on: float = ahead(now)
		while free < on and free < life and on > real:
			var from: Vector2 = raw(free)
			var to: Vector2 = raw(free + OWN_LOOK)
			if not pierce and a._figure_at(to) != Vector2.INF or Combat.cells_on_line(from, to).any(func(c: Vector2i) -> bool: return Combat.stops(a.data, c, from, to)):
				break
			free += OWN_LOOK
		var p: Vector2 = raw(goes(maxf(real, minf(on, free)), now))
		return Vector2.INF if end_tick >= 0 and p.distance_to(origin) > end_pos.distance_to(origin) + 0.01 else p

	## Gone for good by host tick `t`.
	func over(t: float, now: float = 0.0) -> bool:
		if not told:
			return never_came(now)
		return (end_tick >= 0 and t >= end_tick) or t - tick + 1.0 > life + 1


var map: int = -1
var data: WorldData
## What CombatView draws (filled by sample()).
var arena: Arena
var foes: Dictionary[int, FoeTrack] = {}
var shots: Dictionary[int, ShotTrack] = {}
## M6b: thrown potions by id; flask events taken, the heretics seen poisoned (ids), for the results.
var flasks: Dictionary[int, FlaskTrack] = {}
var flask_events: int = 0
var poisoned_seen: Dictionary[int, bool] = {}
## M9c: the bursts, strikes and zones by id, the wards by player slot ([tick, ticks, pct]); counters for the results: skill events
## by kind name, bursts by Arena.BurstKind name, the heretics seen stunned / slowed / taunted (ids), the slots seen warded.
var bursts: Dictionary[int, BurstTrack] = {}
var strikes: Dictionary[int, StrikeTrack] = {}
var zones: Dictionary[int, ZoneTrack] = {}
var wards: Dictionary[int, PackedInt32Array] = {}
var skill_events: Dictionary[String, int] = {}
var bursts_seen: Dictionary[String, int] = {}
var marks_seen: Dictionary[String, Dictionary] = {"stunned": {}, "slowed": {}, "taunted": {}}
var warded_seen: Dictionary[int, bool] = {}
## 2-4a: the bursts that end something drawn at t_fresh, or hurt when they show: at t_fresh whoever made them.
const FRESH_BURSTS: Array[int] = [Arena.BurstKind.SHIELD_BREAK, Arena.BurstKind.FIRE_OUT, Arena.BurstKind.DAZE, Arena.BurstKind.POOL_CLEAN,
	Arena.BurstKind.BODY_BURST, Arena.BurstKind.GULP, Arena.BurstKind.BREATH, Arena.BurstKind.GUARDED, Arena.BurstKind.WORKED]
## 2-4a: what the heretics threw and left, by id (their own ids, not the players' shots'): bolts and spits, bottles, burning ground and pools.
var foe_shots: Dictionary[int, FoeShotTrack] = {}
var bombs: Dictionary[int, BombTrack] = {}
var grounds: Dictionary[int, GroundTrack] = {}
## 2-4a: the surface's small shrines hit and still standing: tile -> HP left, and the tick of the last hit seen (its flash: a hit from before
## this client came up there has none). The HPs stay while this client is down below, for playing on alone (Main._go_offline_combat).
var ash_hp: Dictionary[Vector2i, int] = {}
var ash_hit: Dictionary[Vector2i, int] = {}
## 2-4a: how many of the heretics' events came, by name (NetProtocol.FOE_EVENT_NAMES); the heretic kinds seen ("elite <kind>": an elite).
var fx_seen: Dictionary[String, int] = {}
var foe_kinds: Dictionary[String, bool] = {}
## The shrine's HP by host tick ([tick, hp] pairs, oldest first) and the tick of its last drop.
var shrine: Array[Vector2i] = []
var _altar: Rect2i = Rect2i()  # where it stands, or stood
var shrine_hit_tick: int = -1000000
var local_slot: int = -1
var last_tick: int = -1
## The newest batch's body (without the tick): what the host's arena looked like then (tests hash it).
var last_body: PackedByteArray = PackedByteArray()
var last_batch: NetProtocol.EnemyBatch
## Counters (results): batches and keyframes taken, stale ones, ones for another map, shot events taken,
## and the HP each heretic was seen with, in order (consecutive repeats dropped; tests compare it with the
## host's hits).
var batches: int = 0
var keyframes: int = 0
var stale: int = 0
var other_map: int = 0
var shot_events: int = 0
var foe_hp: Dictionary[int, Array] = {}
## M11c: the creatures by id, the newest batch's tick and its creatures, batches / keyframes / stale ones taken, the HP each was seen with
## (consecutive repeats dropped), the kinds seen, and until when (host time) a refused click's mark shows here.
var creatures: Dictionary[int, CreatureTrack] = {}
var creature_tick: int = -1
var creature_last: NetProtocol.CreatureBatch
## Where deer took fright together (DeerHerd) since Main last asked (px; INF: nowhere): one sound for all of them.
var deer_ran: Vector2 = Vector2.INF
var creature_batches: int = 0
var creature_keyframes: int = 0
var creature_stale: int = 0
var creature_hp: Dictionary[int, Array] = {}
var kinds_seen: Dictionary[String, bool] = {}
## The batches that showed each mark on a creature ("refused", "stunned", "slowed", "poisoned", "held").
var creature_marks: Dictionary[String, int] = {}
var _refused_until: Dictionary[int, float] = {}
## The choice skills' casts by id, and whom the local player's stars would fall on (NetProtocol.CastFoe, id -> the tick he hit it).
var casts_on: Dictionary[int, CastTrack] = {}
var marks: Dictionary[Vector2i, int] = {}
## The players on this map by slot as this machine has them (node instance ids; SessionClient, every frame).
var bodies: Dictionary[int, int] = {}
## The slots of those who are seen dashing through a blow now (sample; SessionClient shows it and clears them), and [slot, tick] of the ones told.
var passed: Array[int] = []
var _near: Array[Vector2i] = []
## The host tick this player last dashed through a blow at (-1: not here, or the bite it gave is spent), and the slip whose bite is seen to have met somebody
## (OwnBlow.slip): SessionClient._count_slip.
var slipped_at: int = -1
var bit_slip: int = -1
## The bolts that a swing has just knocked out of the air here: whose (his slot), and where (as `passed`).
var swatted: Array[SwattedBolt] = []


class SwattedBolt:
	extends RefCounted
	var slot: int = 0
	var at: Vector2 = Vector2.ZERO

	func _init(p_slot: int, p_at: Vector2) -> void:
		slot = p_slot
		at = p_at


## Where and when this player's own arrows, bolts and what he brought down on a place could have hurt somebody: the host's tick, the place, how far round
## it (px). By it a foe that lost HP is his (HereticSim.hurt_by, view only: the host tells nobody whose a blow was).
class OwnBlow:
	extends RefCounted
	var tick: float = 0.0
	var at: Vector2 = Vector2.ZERO
	var reach: float = 0.0
	var how: HereticSim.Struck = HereticSim.Struck.AFAR
	var from: Vector2 = Vector2.INF  # HereticSim.hurt_from
	## The way the shot flew (ZERO: it was none).
	var flew: Vector2 = Vector2.ZERO
	## By hand: which way (ZERO: not), and how wide.
	var dir: Vector2 = Vector2.ZERO
	var arc_deg: float = 0.0
	## The slip its bite was for (slipped_at then; -1: it had none).
	var slip: int = -1
	## The choice skill whose blow it was (null: none), which throws whom it meets its own way.
	var cast: ChoiceCasts.Cast = null

	func _init(p_tick: float, p_at: Vector2, p_reach: float, p_how: HereticSim.Struck, p_from: Vector2 = Vector2.INF) -> void:
		tick = p_tick
		at = p_at
		reach = p_reach
		how = p_how
		from = p_from

	## A swing of attack `a` from `feet` along `way`.
	static func by_hand(feet: Vector2, way: Vector2, a: Combat.Attack) -> OwnBlow:
		var o: OwnBlow = OwnBlow.new(0.0, feet, a.reach, HereticSim.Struck.BY_HAND, feet)
		o.dir = way
		o.arc_deg = a.arc_deg
		return o

	static func of_shot(item: StringName) -> HereticSim.Struck:
		return HereticSim.Struck.AFAR_SKILL if Skills.ALL.has(item) else HereticSim.Struck.AFAR

	## Shot `t` of his, at `p_at` at host tick `p_tick`.
	static func by_shot(t: ShotTrack, p_tick: float, p_at: Vector2, p_reach: float) -> OwnBlow:
		var o: OwnBlow = OwnBlow.new(p_tick, p_at, p_reach, of_shot(t.item))
		o.flew = t.dir
		return o

	## Spot `i` of cast `c` of his, begun at host tick `p_began`, came down.
	static func by_cast(c: ChoiceCasts.Cast, i: int, p_began: int) -> OwnBlow:
		var o: OwnBlow = OwnBlow.new(p_began + c.lands_at(i), c.spots[i], c.radius + OWN_BLOW_PX, ChoiceCasts.struck(c, i), c.spots[i])
		o.cast = c
		return o

	## Where it came from for a foe with feet at `feet` (HereticSim.hurt_from).
	func came_from(feet: Vector2) -> Vector2:
		return from if cast == null else feet - ChoiceCasts.away(cast, from, feet) * Config.TILE

	## Whether it could have hurt a foe with feet at `feet`, its body `wide` and `high` (px).
	func meets(feet: Vector2, wide: float = 0.0, high: float = 0.0) -> bool:
		if dir != Vector2.ZERO:
			return Combat.in_arc(at, dir, feet.move_toward(at + dir * minf(at.distance_to(feet), reach - 1.0), OWN_HAND_PX + wide), reach, arc_deg)
		var off: Vector2 = at - Combat.body_point(feet)
		var up: float = off.dot(Combat.lifted(1.0))
		return Vector2(maxf(absf(off.cross(Combat.lifted(1.0))) - wide, 0.0), up - clampf(up, 0.0, high)).length() <= reach

	## Whether it could have hurt the shrine on `px` (px), which only hands and the shots that stop at it do (Arena.damage_shrine).
	func meets_shrine(px: Rect2) -> bool:
		var near: Vector2 = at.clamp(px.position, px.end)
		if dir != Vector2.ZERO:
			return meets(near)
		return (flew != Vector2.ZERO or how == HereticSim.Struck.HAND_SKILL and cast == null) and at.distance_to(near) <= reach


var _own_blows: Array[OwnBlow] = []
## And his shots that stopped at a shrine: those met no foe.
var _at_shrines: Array[OwnBlow] = []
## His swings that came down here and that the host has not told of yet, by frame (SessionClient's own), their ticks as they should be at the host's.
var untold: Dictionary[int, OwnBlow] = {}
var _boss_hp: int = -1
## This player's numbers of a fight just won (a FIGHT event), until SessionClient takes it.
var won: NetProtocol.ShotEvent = null
## The same of the fight at the tomb (FightRecord.TOMB).
var won_tomb: NetProtocol.ShotEvent = null
## And of a fight that is on, as the host last said them (NetProtocol.FIGHT_ON; the boss the event names -> it), and the physics frame each came in.
var fights_on: Dictionary[int, NetProtocol.ShotEvent] = {}
var _fight_heard: Dictionary[int, int] = {}
var _t_fresh: float = 0.0
## IMPL (struck_from): a blow on a player is looked for among those of so many ticks before the word of what it took came (and as many after: the batches do
## not come in step), so much farther than it reaches; two from sides farther apart than this (radians) tell nothing.
const STRUCK_TICKS: int = 12
const STRUCK_SLACK_PX: float = 8.0
const STRUCK_AGREE: float = PI / 3.0
## The bolts that stopped at a player: [host tick, where, which way they flew].
var _stopped_at: Array[Array] = []
var _t_draw: float = 0.0
## 2-4a: the tick of the first batch since this client came to the map (-1 = none yet).
var _entered: int = -1
## Whether `arena` shows what the host has said of this map. Until then it is an empty one with its boss asleep and whole, which nobody is to be shown or to go
## by: who came back to a fight saw it wake, fall to the health it had and turn on him, all in one frame and all heard.
var known: bool = false
## M12c: the boss fight's tracks (null on a map without a boss site); boss blocks on a map without one (malformed, skipped).
var boss: NetBoss = null
var boss_missing: int = 0
## The host's words (NOTE events) until SessionClient says them; how many were of a kind this build does not know.
var told: Array[NetProtocol.ShotEvent] = []
var told_unknown: int = 0


## Starts over on map `p_map` (its data): no heretic, no shot until the host's keyframe.
func reset(p_map: int, p_data: WorldData) -> void:
	clear_pools()
	map = p_map
	data = p_data
	arena = Arena.mirror(p_data)
	arena.kinds_on = true  # 2-4a: CombatView draws the kinds' things
	arena.roof = LooseRoof.over(arena.data)
	arena.tricks_on = true  # the elites' names (Main); which of the two tricks, the record says
	foe_shots.clear()
	bombs.clear()
	grounds.clear()
	clear_pools()
	_entered = -1
	known = false
	if p_map == Config.MAP_SURFACE:
		arena.herd = Creatures.mirror(p_data)  # M11c: filled from the host's batches, never stepped
		ash_hp.clear()
		ash_hit.clear()
		if not p_data.footprints(WorldData.PLACEABLE_ASH_SHRINE).is_empty():
			arena.spread = WorldRules.make_spread(p_data, null, false)  # 2-4a: for its shrines (the spread itself comes as edits)
	boss = null
	if p_data.boss_site != null and not BossSim.who_on(p_map).is_empty():
		# M12c: the fight as the snapshot left it (asleep at home, or dead), the pillars as it said; the keyframe and events follow. 2-4c: the
		# boss of this map (the saint on the second dungeon), dead by its own flag (bit 1 of the world message, which came before the entry).
		var who: StringName = BossSim.who_on(p_map)
		var dead: bool = WorldProgress.won(p_data, who)
		arena.boss = BossFight.mirror(arena, p_data.boss_site, dead, who)
		boss = NetBoss.new(arena.boss)
	creatures.clear()
	creature_tick = -1
	creature_last = null
	_refused_until.clear()
	foes.clear()
	shots.clear()
	_own_blows.clear()
	_at_shrines.clear()
	_stopped_at.clear()
	_boss_hp = -1
	flasks.clear()
	bursts.clear()  # M9c
	strikes.clear()
	zones.clear()
	casts_on.clear()
	marks.clear()
	passed.clear()
	swatted.clear()
	_near.clear()
	slipped_at = -1
	bit_slip = -1
	won = null
	won_tomb = null
	fights_on.clear()
	wards.clear()
	shrine.clear()
	shrine_hit_tick = -1000000
	_altar = Rect2i()
	last_tick = -1
	last_body = PackedByteArray()
	last_batch = null


## A batch (or keyframe) from the host. False when it is for another map (it is skipped then: a batch
## sent before this client moved can come after its map entry on another channel).
func on_batch(b: NetProtocol.EnemyBatch, payload: PackedByteArray, keyframe: bool) -> bool:
	if b.map != map:
		other_map += 1
		return false
	if b.tick <= last_tick:
		stale += 1
		return true
	last_tick = b.tick
	if _entered < 0:
		_entered = b.tick
	last_body = payload.slice(4)
	last_batch = b
	if keyframe:
		keyframes += 1
	else:
		batches += 1
	var seen: Dictionary[int, bool] = {}
	for e: NetProtocol.EnemyState in b.enemies:
		seen[e.id] = true
		var tr: FoeTrack = foes.get(e.id, null)
		if tr == null:
			tr = FoeTrack.new()
			tr.id = e.id
			foes[e.id] = tr
		var s: FoeSnap = FoeSnap.new()
		s.tick = b.tick
		s.e = e
		s.since = b.tick - ((b.tick - e.since) & 0xFFFF) if NetProtocol.timed_state(e.state) else b.tick
		_add_snap(tr, s)
		foe_kinds[("elite " if e.elite else "") + String(e.kind)] = true  # 2-4a
		_note_hp(e.id, e.hp)
		if e.poisoned:
			poisoned_seen[e.id] = true
		if e.stunned:
			marks_seen["stunned"][e.id] = true  # M9c
		if e.slowed:
			marks_seen["slowed"][e.id] = true
		if e.taunted:
			marks_seen["taunted"][e.id] = true
	for id: int in foes:
		if not seen.has(id) and foes[id].gone_at < 0:
			foes[id].gone_at = b.tick
	if b.boss != null:
		if boss != null:
			boss.on_body(b.tick, b.boss)  # M12c
		else:
			boss_missing += 1
	elif boss != null:
		boss.on_rest(b.tick)  # M12c: no block: it rests (asleep at home, or lying dead)
	if not shrine.is_empty():
		var before: Vector2i = shrine.back()
		if b.shrine_hp < before.y:
			shrine_hit_tick = b.tick
	shrine.append(Vector2i(b.tick, b.shrine_hp))
	while shrine.size() > 32:
		shrine.pop_front()
	return true


## 2-4a: batch state `s` onto track `tr`. A body drawn ahead of the batches (FoeTrack.ahead) that the word puts elsewhere than its run takes it by
## then comes there from where it was drawn last (FoeSlip).
func _add_snap(tr: FoeTrack, s: FoeSnap) -> void:
	var fresh: float = maxf(_t_fresh, s.tick)
	var draw: float = fresh - (_t_fresh - _t_draw)
	var ahead: bool = tr.ahead(draw, fresh)
	tr.add(s)
	if tr.drawn == Vector2.INF or not (ahead or tr.ahead(draw, fresh)):
		return
	var before: FoeSlip = tr.slip
	tr.slip = null
	var there: Vector2 = sample_foe(tr, draw, fresh, arena).pos
	var off: Vector2 = tr.drawn - there
	if tr.as_kind.charges() and not tr.attacks.is_empty():
		var ran: FoeAttack = tr.attacks[-2] if tr.attacks[-1].first == s and tr.attacks.size() > 1 else tr.attacks[-1]
		var dir: Vector2 = Vector2.from_angle(ran.last.e.angle)
		off += dir * clampf(-off.dot(dir), 0.0, (fresh - _t_fresh) * tr.as_kind.num("charge_speed") / Config.NET_TICK_RATE)
	tr.slip = FoeSlip.new()
	tr.slip.off = off if off.length() <= FoeSlip.MAX_PX else Vector2.ZERO
	tr.slip.from = fresh
	tr.slip.before = before
	if before != null:
		before.before = null


func _note_hp(id: int, hp: int) -> void:
	var seen: Array = foe_hp.get(id, [])
	var last: int = seen.back() if not seen.is_empty() else -1
	if last != hp:
		seen.append(hp)
	foe_hp[id] = seen
	if foe_hp.size() > 64:
		foe_hp.erase(foe_hp.keys()[0])


## The HP heretic `id` was seen with, in order (tests).
func hp_seen(id: int) -> Array:
	var seen: Array = foe_hp.get(id, [])
	return seen


## The torches thrown on this map since SessionClient.on_shots last took them (TorchThrow.event_of), and the events of items not known here.
var torches: Array[NetProtocol.ShotEvent] = []
var strange: int = 0


## Shot events from the host. False when they are for another map.
func on_shots(s: NetProtocol.ShotEvents) -> bool:
	strange += s.strange
	if s.map != map:
		other_map += 1
		return false
	for e: NetProtocol.ShotEvent in s.events:
		if e.kind == NetProtocol.ShotEvent.Kind.NOTE:
			if e.sub < NetProtocol.Note.size():
				told.append(e)
				if e.sub == NetProtocol.Note.TOMB_WON:
					fights_on.erase(FightRecord.TOMB)  # one who was not in the room hears no numbers
			else:
				told_unknown += 1
			continue
		if NetProtocol.is_foe_event(e.kind):
			_on_foe_event(e)  # 2-4a
			continue
		if NetProtocol.is_boss_event(e.kind):
			if boss != null:
				boss.on_event(e)  # M12c: the boss fight's (2-4c: RISE too)
				if e.kind == NetProtocol.ShotEvent.Kind.BOLT_END and NetProtocol.BOLT_STOPS[e.why] == "player" and boss.bolts.has(e.id):
					stopped_at_player(e, boss.bolts[e.id].dir)
				if e.kind == NetProtocol.ShotEvent.Kind.BOLT_END and NetProtocol.BOLT_STOPS[e.why] == "bulwark":
					broke(e.pos)
			else:
				boss_missing += 1
			continue
		if e.kind == NetProtocol.ShotEvent.Kind.THROW or e.kind == NetProtocol.ShotEvent.Kind.SPLASH:
			_on_flask(e)
			continue
		if e.kind >= NetProtocol.ShotEvent.Kind.BURST:
			_on_skill_event(e)  # M9c
			continue
		shot_events += 1
		if e.kind == NetProtocol.ShotEvent.Kind.SPAWN or e.kind == NetProtocol.ShotEvent.Kind.SKILL_SHOT:
			var t: ShotTrack = ShotTrack.new()
			t.id = e.id
			t.item = e.item
			t.owner = e.owner
			t.tick = e.tick
			t.origin = e.pos
			t.dir = Combat.aim_vector(e.aim)
			if e.kind == NetProtocol.ShotEvent.Kind.SKILL_SHOT:
				# M9c: a skill's arrow, at its skill's speed and reach (Arena.skill_shot / fan_shot).
				t.kind = Combat.Kind.ARROW
				t.speed = Skills.num_f(e.item, "speed")
				t.life = Skills.shot_life(e.item)
				t.pierce = e.item == Skills.PIERCING_ARROW
				_count_skill_event("shot")
			else:
				var a: Combat.Attack = Combat.attack_for(e.item)
				t.kind = a.kind
				t.speed = a.speed
				t.life = a.life_ticks()
			if t.owner == local_slot:
				var was: ShotTrack = shots.get(_known(t, t.tick, shots), null)
				if was != null:
					t.free = was.free
					t.drawn = was.drawn
					shots.erase(was.shown_id)
			shots[e.id] = t
		elif shots.has(e.id):
			shots[e.id].ended(e.tick, e.pos, NetProtocol.SHOT_STOPS[e.why])
			if shots[e.id].owner == local_slot and OWN_STOPS.has(shots[e.id].why):
				_own_blows.append(OwnBlow.by_shot(shots[e.id], e.tick, e.pos, OWN_BLOW_PX))
			elif shots[e.id].owner == local_slot and shots[e.id].why == "shrine":
				_at_shrines.append(OwnBlow.by_shot(shots[e.id], e.tick, e.pos, 2.0 * Config.SHOT_STEP_PX))
	return true


## What a skill of his shows round him or at his point as it lands (Skills.land), whatever it meets; as his hand comes down, not when the host says so.
const OWN_SHOWS: Dictionary[StringName, Arena.BurstKind] = {Skills.TAUNT: Arena.BurstKind.TAUNT, Skills.GROUND_SLAM: Arena.BurstKind.SLAM, Skills.HEAL: Arena.BurstKind.HEAL,
	Skills.CRUSHING_BLOW: Arena.BurstKind.CRUSH, Skills.HEAVY_STRIKE: Arena.BurstKind.HEAVY, Skills.SWEEP: Arena.BurstKind.SWEEP,
	Skills.HOLY_BURST: Arena.BurstKind.HOLY, Skills.GUARDIAN_OATH: Arena.BurstKind.OATH}
## Of these, what strikes by hand (meets).
const HAND_SKILLS: Array[StringName] = [Skills.GROUND_SLAM, Skills.CRUSHING_BLOW, Skills.HEAVY_STRIKE, Skills.SWEEP]


## Skill `id` of `p`, this player as predicted here, has come down with his frame `seq`.
func _shows(p: Player, id: StringName, seq: int) -> void:
	var b: BurstTrack = BurstTrack.new()
	b.kind = OWN_SHOWS[id]
	b.owner = local_slot
	b.pos = p.sim_position
	b.radius = Skills.num_f(id, "radius_px")
	match id:
		Skills.TAUNT:
			b.radius = Skills.num_f(id, "pull_radius_px")
			b.follow = local_slot
		Skills.GUARDIAN_OATH:
			b.follow = local_slot
		Skills.HOLY_BURST:
			b.pos = p.action_target
		Skills.HEAL:
			var to: Player = instance_from_id(p.action_skill_target) as Player
			if to == null or not to.vitals.alive() or to.vitals.hp >= Config.PLAYER_HP_MAX or not p.action_skill_target in bodies.values():
				return  # the host will hardly have it land (or he has gone from this map)
			b.pos = to.sim_position
			b.radius = Config.SKILL_HEAL_SHOW_RADIUS_PX
			b.follow = bodies.find_key(p.action_skill_target)
		Skills.CRUSHING_BLOW, Skills.HEAVY_STRIKE, Skills.SWEEP:
			b.radius = Skills.num_f(id, "reach_px")
			b.aim = posmod(p.action_aim, Combat.AIM_STEPS)
			b.arc_deg = Skills.num_f(id, "arc_deg")
	_leaves(b, b.of_kind(), seq, p.action_tick)
	bursts[b.shown_id] = b


## And what stays on the ground a while: a strike yet to come down, a zone, a choice skill's cast.
const OWN_STRIKES: Dictionary[StringName, Arena.StrikeKind] = {Skills.ARROW_RAIN: Arena.StrikeKind.ARROWS, Skills.ROCKFALL: Arena.StrikeKind.ROCKS}
const OWN_ZONES: Dictionary[StringName, Arena.ZoneKind] = {Skills.BLESSING: Arena.ZoneKind.BLESSING, Skills.HEALING_MIST: Arena.ZoneKind.MIST}


func _stays(p: Player, id: StringName, seq: int) -> void:
	if Skills.is_choice(id):
		var ct: CastTrack = CastTrack.new()
		ct.cast = arena.casts.plan(id, p, p.action_target)
		if id == Skills.STAR_RAIN and ct.cast.marks.is_empty():
			return  # nor has the host anybody for it
		for foe: int in ct.cast.marks:
			ct.cast.foes.append(ChoiceCasts.name_of(instance_from_id(foe)))
		ct.cast.marks.clear()  # a mirror's goes by the names
		ct.owner = local_slot
		_leaves(ct, id, seq, p.action_tick)
		ct.cast.id = ct.shown_id
		ct.cast.guess = true
		casts_on[ct.shown_id] = ct
		return
	if not Skills.can_spend_signature(p):
		return  # the host will hardly have it come down
	if OWN_STRIKES.has(id):
		var st: StrikeTrack = StrikeTrack.new()
		st.kind = OWN_STRIKES[id]
		st.owner = local_slot
		st.pos = p.action_target
		st.radius = Skills.num_f(id, "radius_px")
		st.delay = Skills.num_i(id, "delay_ticks")
		_leaves(st, id, seq, p.action_tick)
		strikes[st.shown_id] = st
		return
	var z: ZoneTrack = ZoneTrack.new()
	z.kind = OWN_ZONES[id]
	z.owner = local_slot
	z.follow = local_slot if id == Skills.BLESSING else NetProtocol.NO_SLOT
	z.pos = p.sim_position if id == Skills.BLESSING else p.action_target
	z.radius = Skills.num_f(id, "radius_px")
	z.duration = Skills.num_i(id, "duration_ticks")
	_leaves(z, id, seq, p.action_tick)
	zones[z.shown_id] = z


## His frame `seq` let go what `p`, this player as predicted here, had on the string or in his hand: a weapon's shot, a skill's, or a bottle for `at` (after the
## ally of slot `follow`).
func let_go(p: Player, item: StringName, aim: int, seq: int, at: Vector2 = Vector2.ZERO, follow: int = NetProtocol.NO_SLOT) -> void:
	var from: Vector2 = Combat.body_point(p.sim_position)
	if OWN_STRIKES.has(item) or OWN_ZONES.has(item) or Skills.is_choice(item):
		_stays(p, item, seq)
		return
	if p.action_anim == RigData.Anim.THROW:
		if Potions.effect_of(item) < 0:
			return
		var f: FlaskTrack = FlaskTrack.new()
		f.owner = local_slot
		f.thrown = true
		f.follow = follow
		f.origin = from
		f.target = Potions.throw_target(from, at)
		f.build_path(data)
		_leaves(f, item, seq, p.action_tick)
		flasks[f.shown_id] = f
		return
	if OWN_SHOWS.has(item):
		_shows(p, item, seq)
		return
	var a: Combat.Attack = Combat.attack_of(p, item)
	var skill: bool = item in [Skills.PIERCING_ARROW, Skills.FAN_SHOT]
	if not skill and (a == null or a.kind == Combat.Kind.MELEE):
		return
	var mid: int = arena._off_wall(p, aim, Skills.num_f(item, "reach_px") if skill else a.reach)
	for off: int in Arena.fan_of(Skills.num_i(item, "arrows"), Skills.num_i(item, "spread_aim")) if item == Skills.FAN_SHOT else [0] as Array[int]:
		var t: ShotTrack = ShotTrack.new()
		t.kind = Combat.Kind.ARROW if skill else a.kind
		t.pierce = item == Skills.PIERCING_ARROW
		t.speed = Skills.num_f(item, "speed") if skill else a.speed
		t.life = Skills.shot_life(item) if skill else a.life_ticks()
		t.owner = local_slot
		t.origin = from
		t.dir = Combat.aim_vector(mid + off)
		_leaves(t, item, seq, p.action_tick)
		shots[t.shown_id] = t


func _leaves(o: OwnTrack, item: StringName, seq: int, began: int) -> void:
	_own_id -= 1
	o.shown_id = _own_id
	o.item = item
	o.seq = seq
	o.begun = seq - began
	o.since = _own_now
	o.went_at = _own_now - 1.0  # it may be told of before this tick is seen
	o.told = false


## The host tells of `t`, one of this player's own: of `all` the first of its kind that he saw leave and was not told of is this one. Its id there (0: none).
func _known(t: OwnTrack, tick: int, all: Dictionary) -> int:
	for id: int in all:
		var o: OwnTrack = all[id]
		if not o.told and o.item == t.item and (o.done_at < 0 or tick <= o.done_at):
			t.is_now(o)
			return id
	return 0


## The host had handled his frames up to `ack` at its tick `tick`: what one of them let go is told of by now, or soon; or he was struck there with frame
## `struck` (-1: not), after he had begun and before it left his hand: then it never did.
func handled(ack: int, tick: int, struck: int) -> void:
	for all: Dictionary in [shots, flasks, bursts, strikes, zones, casts_on] as Array[Dictionary]:
		for o: OwnTrack in all.values():
			if not o.told and o.seq <= ack and o.done_at < 0:
				o.done_at = tick
				o.due = _own_now + (0 if struck >= o.begun and struck < o.seq else OWN_WAIT_TICKS)


## 2-4a: an event of the heretics' things (NetProtocol "the heretics' events"), counted by name: its track. One already known (a newcomer's
## snapshot and the same tick's live event) just sets the same track again, but a bolt's goes on from there (FoeShotTrack.turn: it began to go slowly, or ceased
## to); an end of something never heard of says nothing.
func _on_foe_event(e: NetProtocol.ShotEvent) -> void:
	var event: String = e.foe_name()
	var n: int = fx_seen.get(event, 0)
	fx_seen[event] = n + 1
	match e.kind:
		NetProtocol.ShotEvent.Kind.FOE_BOLT:
			if foe_shots.has(e.id):
				foe_shots[e.id].turn(e)
			else:
				foe_shots[e.id] = FoeShotTrack.new()
				foe_shots[e.id].setup(e)
		NetProtocol.ShotEvent.Kind.FOE_BOLT_END:
			if foe_shots.has(e.id):
				foe_shots[e.id].end_tick = e.tick
				foe_shots[e.id].end_pos = e.pos
				foe_shots[e.id].why = NetProtocol.FOE_BOLT_STOPS[e.why]
				foe_shots[e.id].struck_by = e.owner
				foe_shots[e.id].stopped = foe_shots[e.id].why != "gone"
				if NetProtocol.FOE_BOLT_STOPS[e.why] == "player":
					stopped_at_player(e, foe_shots[e.id].bolt.dir)
			if NetProtocol.FOE_BOLT_STOPS[e.why] == "bulwark":
				broke(e.pos)
		NetProtocol.ShotEvent.Kind.FOE_BOMB:
			var b: BombTrack = BombTrack.new()
			b.id = e.id
			b.item = &"firebomb"
			b.thrown = true
			b.tick = e.tick
			b.origin = e.pos
			b.target = e.target
			b.build_path(data)
			bombs[e.id] = b
		NetProtocol.ShotEvent.Kind.FOE_BOMB_END:
			if bombs.has(e.id):
				bombs[e.id].end_tick = e.tick
				bombs[e.id].end_pos = e.pos
		NetProtocol.ShotEvent.Kind.GROUND:
			var g: GroundTrack = GroundTrack.new()
			g.id = e.id
			g.sub = e.sub
			g.tick = e.tick
			g.pos = e.pos
			g.radius = e.radius
			g.ticks = e.ticks
			g.quelled = e.sub == NetProtocol.Ground.FIRE and grounds.has(e.id) and e.ticks < grounds[e.id].ticks  # told again: a part of it was taken (Arena._quell)
			grounds[e.id] = g
			_note_pools()
		NetProtocol.ShotEvent.Kind.GROUND_END:
			if grounds.has(e.id):
				grounds[e.id].end_tick = e.tick
				_note_pools()
		NetProtocol.ShotEvent.Kind.ASH_SHRINE:
			ash_hp[e.cell] = e.hp
			if _entered >= 0 and e.tick > _entered:
				ash_hit[e.cell] = e.tick


## 2-4a: the map's data says where the pools and the fires lie (WorldData.pools, fires, as the host's Arena._sync_pools: this client's purify and dust
## checks ask it).
func _note_pools() -> void:
	data.pools.clear()
	data.fires.clear()
	for id: int in grounds:
		var g: GroundTrack = grounds[id]
		if g.end_tick < 0 and not g.over(floori(_t_fresh)):
			(data.fires if g.sub == NetProtocol.Ground.FIRE else data.pools).append(Vector3(g.pos.x, g.pos.y, g.radius))


## 2-4a: no pool lies on the map's data any more (this client leaves the map, or the host is gone).
func clear_pools() -> void:
	if data != null:
		data.pools.clear()
		data.fires.clear()


## M6b: a thrown potion's event: thrown (a track and its path), broke (its end; a track of its own when the
## thrown event never came here, a late client's).
func _on_flask(e: NetProtocol.ShotEvent) -> void:
	if e.item == TorchThrow.TORCH:
		torches.append(e)
		return
	flask_events += 1
	var tr: FlaskTrack = flasks.get(e.id, null)
	if tr == null:
		tr = FlaskTrack.new()
		tr.id = e.id
		tr.item = e.item
		flasks[e.id] = tr
	if e.kind == NetProtocol.ShotEvent.Kind.THROW:
		tr.thrown = true
		tr.owner = e.owner
		tr.follow = e.follow  # M9 review
		tr.tick = e.tick
		tr.origin = e.pos
		tr.target = e.target
		tr.build_path()
		if tr.owner == local_slot and tr.since == INF:
			flasks.erase(_known(tr, tr.tick, flasks))
	else:
		tr.end_tick = e.tick
		tr.end_pos = e.pos
		if not tr.thrown:
			tr.tick = e.tick


## M9c: a skill event (a burst, a strike, a zone, a zone's end, a ward): its track (an event already known, say a late join's
## snapshot and the same tick's live event, just sets the same track again).
func _on_skill_event(e: NetProtocol.ShotEvent) -> void:
	match e.kind:
		NetProtocol.ShotEvent.Kind.BURST:
			_count_skill_event("burst")
			var b: BurstTrack = BurstTrack.new()
			b.id = e.id
			b.kind = e.sub
			b.owner = e.owner
			b.follow = e.follow
			b.tick = e.tick
			b.pos = e.pos
			b.radius = e.radius
			b.aim = e.aim
			b.arc_deg = e.arc_deg
			b.after = e.flags
			b.pulse = b.kind == Arena.BurstKind.HEAL and _on_beat(b)
			b.item = b.of_kind()
			if b.owner == local_slot and b.after == 0 and not b.pulse:
				var was: int = _known(b, b.tick, bursts)
				if was != 0 and bursts[was].unseen(_own_now):
					b.since = _own_now - Config.SKILL_BURST_TICKS  # out of sight already: it is not begun again, its sound and its light with it
				bursts.erase(was)
			bursts[e.id] = b
			if b.owner == local_slot and OWN_BURSTS.has(b.kind):
				var basic: bool = b.after == NetProtocol.BURST_BLOW  # a basic blow's third that borrows a skill's picture (ThirdHit)
				_own_blows.append(OwnBlow.new(b.tick, b.pos, b.radius + OWN_BLOW_PX, HereticSim.Struck.AFAR if basic else OWN_BURSTS[b.kind], Vector2.INF if basic else b.pos))
			var name: String = Arena.BurstKind.keys()[e.sub]
			var n: int = bursts_seen.get(name, 0)
			bursts_seen[name] = n + 1
		NetProtocol.ShotEvent.Kind.STRIKE:
			if e.sub == NetProtocol.STRIKE_ROOF:
				_count_skill_event("roof")
				if arena != null and arena.roof != null:
					arena.roof.told(e)
				return
			_count_skill_event("strike")
			var st: StrikeTrack = strikes.get(e.id, StrikeTrack.new())
			st.id = e.id
			st.kind = e.sub
			st.owner = e.owner
			st.tick = e.tick
			st.pos = e.pos
			st.radius = e.radius
			st.delay = e.ticks
			st.item = OWN_STRIKES.find_key(st.kind)
			if st.owner == local_slot and not strikes.has(e.id):
				strikes.erase(_known(st, st.tick, strikes))
			strikes[e.id] = st
		NetProtocol.ShotEvent.Kind.ZONE:
			_count_skill_event("zone")
			var z: ZoneTrack = zones.get(e.id, ZoneTrack.new())
			z.id = e.id
			z.kind = e.sub
			z.owner = e.owner
			z.follow = e.follow
			z.tick = e.tick
			z.pos = e.pos
			z.radius = e.radius
			z.duration = e.ticks
			z.item = OWN_ZONES.find_key(z.kind)
			if z.owner == local_slot and not zones.has(e.id):
				zones.erase(_known(z, z.tick, zones))
			zones[e.id] = z
		NetProtocol.ShotEvent.Kind.ZONE_END:
			_count_skill_event("zone_end")
			if zones.has(e.id):
				zones[e.id].end_tick = e.tick
		NetProtocol.ShotEvent.Kind.CAST:
			_count_skill_event("cast")
			if casts_on.has(e.id):
				return
			var ct: CastTrack = CastTrack.new()
			ct.cast = ChoiceCasts.shown(e)
			ct.owner = e.owner
			ct.tick = e.tick
			ct.item = e.item
			var before: CastTrack = casts_on.get(_known(ct, ct.tick, casts_on), null) if ct.owner == local_slot else null
			if before != null:
				ct.cast = before.cast.is_told(ct.cast, before.unseen(_own_now))
				casts_on.erase(before.shown_id)
			casts_on[e.id] = ct
			if e.item == Skills.STAR_RAIN and e.owner == local_slot:
				marks.clear()  # spent
		NetProtocol.ShotEvent.Kind.CAST_MARK:
			_count_skill_event("cast_mark")
			if e.owner == local_slot:
				marks[Vector2i(e.sub, e.id)] = e.tick
		NetProtocol.ShotEvent.Kind.NEAR_MISS:
			_count_skill_event("slip" if e.sub > 0 else "near_miss")
			if e.sub == 0:
				_near.append(Vector2i(e.owner, e.tick))
			if e.owner == local_slot:
				slipped_at = maxi(slipped_at, e.tick)
		NetProtocol.ShotEvent.Kind.FIGHT:
			var on: bool = e.flags & NetProtocol.FIGHT_ON != 0
			_count_skill_event("fight_on" if on else "fight")
			if e.owner == local_slot and on:
				fights_on[e.sub] = e
				_fight_heard[e.sub] = Engine.get_physics_frames()
			elif e.owner == local_slot:
				fights_on.erase(e.sub)
				if e.sub == FightRecord.TOMB:
					won_tomb = e
				else:
					won = e
		NetProtocol.ShotEvent.Kind.WARD:
			_count_skill_event("ward")
			for slot: int in Config.MAX_PLAYERS:
				if e.slots & (1 << slot):
					wards[slot] = PackedInt32Array([e.tick, e.ticks, e.pct])
					warded_seen[slot] = true


## What the local player, whose node has instance id `who`, has done in the fight with `boss` that is on (WorldProgress.BOSS_*, FightRecord.TOMB), as the host last
## said it; null: no word of it.
func fight_on(boss: int, who: int) -> FightRecord:
	return FightRecord.told(fights_on[boss], who) if fights_on.has(boss) else null


## The ticks since that word.
func fight_since(boss: int) -> int:
	return Engine.get_physics_frames() - _fight_heard[boss] if fights_on.has(boss) else 0


func _count_skill_event(name: String) -> void:
	var n: int = skill_events.get(name, 0)
	skill_events[name] = n + 1


## M9c: player slot `slot`'s ward at host time `t`: [percent, ticks left] ([0, 0] = none).
func ward_at(slot: int, t: float) -> Vector2i:
	var w: PackedInt32Array = wards.get(slot, PackedInt32Array())
	if w.is_empty():
		return Vector2i.ZERO
	var left: int = w[0] + w[1] - floori(t)
	if left <= 0 or floori(t) < w[0]:
		return Vector2i.ZERO
	return Vector2i(w[2], mini(left, w[1]))


## M9c: forgets player slot `slot`'s ward (it died: the host's ward ends then too, SkillState.on_death).
func end_ward(slot: int) -> void:
	wards.erase(slot)


## M9 review: player slot `slot` left (or a newcomer took it): its ward goes, so do the bursts and zones that followed it (the
## host ends a zone that follows a player who leaves anyway: ZONE_END), a bottle following it flies on to its last point, and its choice skill
## comes down as nobody's, not the newcomer's.
func forget_player(slot: int) -> void:
	end_ward(slot)
	for id: int in bursts.keys():
		if bursts[id].follow == slot:
			bursts.erase(id)
	for id: int in zones.keys():
		if zones[id].follow == slot:
			zones.erase(id)
	for id: int in flasks.keys():
		if flasks[id].follow == slot:
			flasks[id].follow = NetProtocol.NO_SLOT
	for id: int in casts_on:
		if casts_on[id].owner == slot:
			casts_on[id].owner = NetProtocol.NO_SLOT


## M11c: a creature batch (or keyframe). False when this map has no creatures (a batch sent before this client went down, overtaking its
## map entry on another channel): it is skipped.
func on_creatures(b: NetProtocol.CreatureBatch, keyframe: bool) -> bool:
	if arena == null or arena.herd == null:
		other_map += 1
		return false
	if b.tick <= creature_tick:
		creature_stale += 1
		return true
	creature_tick = b.tick
	creature_last = b
	if keyframe:
		creature_keyframes += 1
	else:
		creature_batches += 1
	var seen: Dictionary[int, bool] = {}
	var ran: Array[Vector2] = []
	for e: NetProtocol.CreatureState in b.creatures:
		seen[e.id] = true
		var tr: CreatureTrack = creatures.get(e.id, null)
		if tr == null:
			tr = CreatureTrack.new()
			tr.id = e.id
			creatures[e.id] = tr
		tr.gone_at = -1
		if e.kind == DeerHerd.KIND and e.state == CreatureSim.State.FLEE and not tr.snaps.is_empty() and tr.snaps[-1].e.state != e.state:
			ran.append(e.pos)
		var s: CreatureSnap = CreatureSnap.new()
		s.tick = b.tick
		s.e = e
		tr.snaps.append(s)
		while tr.snaps.size() > 64:
			tr.snaps.pop_front()
		kinds_seen[String(e.kind)] = true
		_note_creature_marks(e)
		var hps: Array = creature_hp.get(e.id, [])
		if hps.is_empty() or hps.back() != e.hp:
			hps.append(e.hp)
		creature_hp[e.id] = hps
		if creature_hp.size() > 64:
			creature_hp.erase(creature_hp.keys()[0])
	for id: int in creatures:
		if not seen.has(id) and creatures[id].gone_at < 0:
			creatures[id].gone_at = b.tick
	if ran.size() > 1:  # a deer of the fields runs by itself
		deer_ran = ran[0]
	return true


func _note_creature_marks(e: NetProtocol.CreatureState) -> void:
	var names: PackedStringArray = []
	if e.refused:
		names.append("refused")
	if e.stunned:
		names.append("stunned")
	if e.slowed:
		names.append("slowed")
	if e.poisoned:
		names.append("poisoned")
	if e.holder != NetProtocol.NO_SLOT:
		names.append("held")
	for name: String in names:
		var n: int = creature_marks.get(name, 0)
		creature_marks[name] = n + 1


## M11c: a click with the snare this machine refused: creature `id` shows the refused mark here (the host never heard of it).
func mark_refused(id: int) -> void:
	_refused_until[id] = _t_fresh + Config.CREATURE_REFUSED_SHOW_TICKS


## The host's tick the foes are shown as of.
func drawn_at() -> float:
	return _t_draw


## Whether a shield was told to have taken half of a blow (Arena.BurstKind.GUARDED) there just before `t_draw`: a foe's lost HP is seen at most a batch after it.
func _guarded_at(at: Vector2, t_draw: float) -> bool:
	for b: BurstTrack in bursts.values():
		if b.kind == Arena.BurstKind.GUARDED and b.tick <= t_draw and t_draw - b.tick <= GUARDED_SEEN_TICKS and b.pos.distance_to(at) <= GUARDED_SEEN_PX:
			return true
	return false


## Fills the mirror arena for drawing at host time `t_fresh` (the newest this client knows) with positions
## `delay` ticks behind it (see the class comment). M9c: `positions` = the players on this map as drawn here, by slot (a burst
## or a zone that follows one is drawn around it). `mine`: this machine's own ticks (Interpolation.RemoteClock.now_ticks; INF: t_fresh goes by them).
func sample(t_fresh: float, delay: float, positions: Dictionary[int, Vector2] = {}, mine: float = INF) -> void:
	if arena == null:
		return
	var t_draw: float = t_fresh - delay
	_own_now = maxf(_own_now, t_fresh if mine == INF else mine)
	_t_fresh = t_fresh
	_t_draw = t_draw
	known = _entered >= 0
	arena.now = maxi(floori(t_fresh), 0)  # 2-4a: what the kinds' things are aged by (HereticKindsView)
	if arena.roof != null:
		arena.roof.as_at(arena.now)
	for i: int in range(_near.size() - 1, -1, -1):
		if _near[i].y <= (t_fresh if _near[i].x == local_slot else t_draw):
			passed.append(_near[i].x)
			_near.remove_at(i)
	while not _own_blows.is_empty() and _own_blows[0].tick < t_draw - OWN_KEEP_TICKS:
		_own_blows.pop_front()
	while not _at_shrines.is_empty() and _at_shrines[0].tick < t_draw - OWN_KEEP_TICKS:
		_at_shrines.pop_front()
	_sample_creatures(t_draw, positions)  # M11c
	arena.heretics.clear()
	for id: int in foes.keys():
		var snaps: Array[FoeSnap] = foes[id].snaps
		while snaps.size() >= 2 and snaps[1].tick <= t_draw:
			snaps.pop_front()
		var since: int = foes[id].state_drawn
		var h: HereticSim = sample_foe(foes[id], t_draw, t_fresh, arena, true)
		if h == null and foes[id].gone_at >= 0 and t_draw >= foes[id].gone_at:
			foes.erase(id)
		elif h != null:
			foes[id].drawn = h.pos
			if h.hp < foes[id].hp_drawn or h.flash_ticks > foes[id].flash_drawn:  # hurt, or a shield held it
				var o: OwnBlow = _own_blow(h.pos, since, foes[id].state_drawn)
				h.hurt_by = bodies.get(local_slot, -1) if o != null else -1
				h.hurt_how = o.how if o != null else HereticSim.Struck.AFAR
				h.hurt_from = o.came_from(h.pos) if o != null else Vector2.INF
				h.hurt_guarded = h.kind == HereticSim.HORNED and _guarded_at(h.pos, t_draw)
			foes[id].hp_drawn = h.hp
			foes[id].flash_drawn = h.flash_ticks
			_spoil(foes[id], h)
			arena.heretics.append(h)
	if not _by_id(arena.heretics):
		arena.heretics.sort_custom(func(a: HereticSim, b: HereticSim) -> bool: return a.id < b.id)
	arena.shots.clear()
	for id: int in shots.keys():
		var tr: ShotTrack = shots[id]
		var t: float = t_fresh if tr.owner == local_slot else t_draw
		if tr.over(t, _own_now):
			if tr.drawn != null and tr.why.is_empty():
				tr.drawn.stopped_by = "spent" if tr.told else "none"  # its range was over before its stop came; or there was no such shot
			shots.erase(id)
			continue
		_draw_shot(tr, t)
		var p: Vector2 = tr.pos_at(t) if tr.told else Vector2.INF
		if p != Vector2.INF and tr.owner == local_slot and tr.kind == Combat.Kind.ARROW:  # the piercing arrow and the third in a row fly on: nothing tells which it is
			_own_blows.append(OwnBlow.by_shot(tr, t, p, OWN_PASS_PX))
	# M6b: the thrown potions and their splashes (this client's own at t_fresh, the others' at t_draw).
	arena.flasks.clear()
	arena.splashes.clear()
	for id: int in flasks.keys():
		var ft: FlaskTrack = flasks[id]
		var tf: float = t_fresh if ft.owner == local_slot else t_draw
		if ft.over(tf, _own_now):
			flasks.erase(id)
			continue
		if ft.thrown and ft.end_tick < 0 and ft.follow != NetProtocol.NO_SLOT and positions.has(ft.follow):
			# M9 review: a healing or buff bottle bends toward the ally it follows, as drawn here (the host's lands on him).
			var toward: Vector2 = Potions.throw_target(ft.origin, Combat.body_point(positions[ft.follow]))
			if toward != ft.target:
				ft.target = toward
				ft.build_path()
		var fp: Vector2 = ft.seen_at(tf, _own_now)
		if fp != Vector2.INF:
			var f: Arena.Flask = Arena.Flask.new()
			f.id = ft.id if ft.shown_id == 0 else ft.shown_id
			f.item = ft.item
			f.origin = ft.origin
			f.target = ft.target
			f.pos = fp
			f.owner_slot = ft.owner
			f.owner_id = bodies.get(ft.owner, 0)
			arena.flasks.append(f)
		var age: int = ft.splash_age(tf)
		if age >= 0:
			var sp: Arena.Splash = Arena.Splash.new()
			sp.id = ft.id
			sp.item = ft.item
			sp.pos = ft.end_pos
			sp.age = age
			arena.splashes.append(sp)
	_sample_skills(t_fresh, t_draw, positions)  # M9c
	_sample_foe_things(t_fresh, positions)  # 2-4a
	_sample_prayer()
	if boss != null:
		var since: int = boss.state_drawn()
		boss.sample(t_fresh, t_draw)  # M12c: the body a buffer behind, the warnings at once
		var b: BossSim = arena.boss.sim
		if b != null:
			if b.hp < _boss_hp:
				var o: OwnBlow = _own_blow(b.pos, since, boss.state_drawn(), b.own("hit_radius_px"), b.own("hit_height_px"))
				b.hurt_by = bodies.get(local_slot, -1) if o != null else -1
				b.hurt_how = o.how if o != null else HereticSim.Struck.AFAR
			_boss_hp = b.hp
		for i: int in arena.boss.pillars.size():
			if arena.boss.pillars[i].flash_ticks > 0:
				_tell_pillar(arena.boss.pillars[i], boss.pillars[i].flash_until - Config.HIT_FLASH_TICKS)
	_sample_altar(t_draw, t_fresh)


## 2-4a: what the heretics threw and left, and the small shrines' hits, as the mirror arena's at `t_fresh`; gone ones forgotten.
func _sample_foe_things(t_fresh: float, positions: Dictionary[int, Vector2]) -> void:
	var tick: int = floori(t_fresh)
	arena.bolts.clear()
	arena.spits.clear()
	for id: int in foe_shots.keys():
		var tr: FoeShotTrack = foe_shots[id]
		if tr.fly(t_fresh, arena):
			(arena.bolts if tr.sub == NetProtocol.FoeShot.BOLT else arena.spits).append(tr.bolt)
		elif t_fresh >= tr.tick:
			foe_shots.erase(id)
			if tr.bolt.stopped_by == "struck":
				var from: Vector2 = Combat.body_point(positions[tr.struck_by]) if positions.has(tr.struck_by) else tr.bolt.pos + tr.bolt.dir
				tr.bolt.knocked = Swat.knocked(id, from, tr.bolt.pos)
				swatted.append(SwattedBolt.new(tr.struck_by, tr.bolt.pos))
	arena.bombs.clear()
	for id: int in bombs.keys():
		var b: BombTrack = bombs[id]
		var at: Vector2 = b.pos_at(t_fresh)
		if b.over(t_fresh):
			bombs.erase(id)
		elif at != Vector2.INF:
			var f: Arena.Flask = Arena.Flask.new()
			f.id = b.id
			f.item = b.item
			f.origin = b.origin
			f.target = b.target
			f.born = b.tick
			f.pos = at
			arena.bombs.append(f)
	arena.fires.clear()
	arena.pools.clear()
	for id: int in grounds.keys():
		var g: GroundTrack = grounds[id]
		if g.over(tick):
			grounds.erase(id)
		elif tick >= g.tick:
			(arena.fires if g.sub == NetProtocol.Ground.FIRE else arena.pools).append(g.at(tick))
	_note_pools()
	if arena.spread == null:
		return
	for src: CorruptionSpread.Source in arena.spread.sources:
		if src.kind == CorruptionSpread.Kind.SHRINE:
			_sample_small(src, tick)


func _draw_shot(tr: ShotTrack, t: float) -> void:
	var p: Vector2 = tr.seen_at(t, _own_now, arena)
	if tr.drawn != null and tr.unseen(_own_now):
		tr.drawn.stopped_by = "none"  # as far as is known there was no such shot: it leaves nothing
	if p == Vector2.INF:
		return
	var s: Arena.Shot = Arena.Shot.new()
	s.id = tr.id if tr.shown_id == 0 else tr.shown_id
	s.kind = tr.kind
	s.dir = tr.dir
	s.origin = tr.origin  # 2-3: its frames step with the way flown (ShotArt.shot)
	s.pos = p
	s.item = tr.item
	s.owner_id = bodies.get(tr.owner, 0)  # whose it is, for his own picture (Straw)
	s.pierce = tr.pierce  # M9c
	s.stopped_by = tr.why
	tr.drawn = s
	arena.shots.append(s)


func _shrines_up() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if arena.shrine_rect().has_area():
		out.append(arena.shrine_rect())
	if arena.spread != null:
		for i: int in arena.spread.standing_shrines():
			out.append(arena.spread.sources[i].rect)
	return out


## How this player `p`, whose blow comes down now, strikes the boss or a shrine where he sees it (HereticSim.Struck; by hand: BY_HAND, HAND_SKILL), or -1: for his own pose alone
## (Feel.foreseen). Of the boss and, a miner's, its pillars and of the shrines only, which are large and go slowly or not at all: what runs or backs off was often no longer there at the host's (docs/design/combat.md, 화살 쳐 내기). Nor as it is about to
## strike him: that cuts his blow short before the host, `trip` ticks there and back from host tick `t_fresh`, has it come down.
func meets(p: Player, t_fresh: float, trip: int) -> int:
	var fights: bool = boss != null and arena.boss != null
	if fights and boss.strikes_soon(p.sim_position, t_fresh, trip):
		return -1
	var item: StringName = p.action_item
	var how: HereticSim.Struck = HereticSim.Struck.BY_HAND
	var reach: float = 0.0
	var arc_deg: float = 360.0
	if item in HAND_SKILLS:
		how = HereticSim.Struck.HAND_SKILL
		reach = Skills.num_f(item, "radius_px" if item == Skills.GROUND_SLAM else "reach_px")
		arc_deg = 360.0 if item == Skills.GROUND_SLAM else Skills.num_f(item, "arc_deg")
	else:
		var a: Combat.Attack = Combat.attack_of(p, item)
		if a == null or a.kind != Combat.Kind.MELEE or Combat.is_mining_swing(data, item, p.action_cell) or Farming.is_harvest_swing(data, item, p.action_cell):
			return -1
		reach = a.reach
		arc_deg = a.arc_deg
	var dir: Vector2 = Combat.aim_vector(p.action_aim)
	if fights and arena.boss.in_arc(p.sim_position, dir, reach, arc_deg):
		return how
	if item != Skills.GROUND_SLAM and _shrines_up().any(func(r: Rect2i) -> bool: return Combat.melee_hits_rect(arena.data, p.sim_position, dir, r, reach, arc_deg, p.action_cell)):
		return how
	if not fights or not BossFight.miner_blow(p, &"" if how == HereticSim.Struck.HAND_SKILL else item):
		return -1
	var bites: Array[int] = arena.boss.pillars_in_circle(p.sim_position, reach) if item == Skills.GROUND_SLAM \
			else arena.boss.pillars_in_arc(p.sim_position, dir, reach, arc_deg, p.action_cell)
	return -1 if bites.is_empty() else how


## This player's blow by hand `o` came down at host tick `tick` (SessionClient: his own frames, by the last of them that the host has handled).
func struck_by_hand(o: OwnBlow, tick: int) -> void:
	o.tick = tick
	_own_blows.append(o)


## The blow the foe drawn at `feet` lost HP to when one of this player's own came down there then, the heaviest of them; else null: it was somebody else's. `since` and `state`:
## the host ticks of the state its HP was drawn by before and of the one it is now; `wide` and `high`: of its body (px).
func _own_blow(feet: Vector2, since: int, state: int, wide: float = 0.0, high: float = 0.0) -> OwnBlow:
	var best: OwnBlow = null
	for o: OwnBlow in _own_blows:
		if o.tick > state + OWN_BLOW_TICKS or o.tick <= since - OWN_BLOW_TICKS:
			continue
		var there: bool = o.meets(feet, wide, high)
		if there:
			bit_slip = maxi(bit_slip, o.slip)  # a heavier one of his that came down with it does not hide it
		if there and (best == null or Config.BLOW_WEIGHTS[o.how][0] > Config.BLOW_WEIGHTS[best.how][0]):
			best = o
	return best


## Pillar `p`, which took a blow at host tick `at`: whether that was this player's, and how he struck. The word of it is drawn at once, mostly before the state that tells
## his swing came down: one of `untold` that should have by then is it.
func _tell_pillar(p: BossFight.Pillar, at: int) -> void:
	var his: OwnBlow = _own_blow(p.centre(), at - OWN_BLOW_TICKS, at, Config.TILE / 2.0)
	for o: OwnBlow in untold.values():
		if his == null and absf(o.tick - at) <= STRUCK_TICKS and o.meets(p.centre(), Config.TILE / 2.0):
			his = o
	p.struck_by = bodies.get(local_slot, -1) if his != null else -1
	p.struck_how = his.how if his != null else HereticSim.Struck.AFAR


static func _px(rect: Rect2i) -> Rect2:
	return Rect2(Vector2(rect.position * Config.TILE), Vector2(rect.size * Config.TILE))


## The heaviest of this player's blows that the shrine on `rect` can have taken after host tick `since` and by `state`; null: it was somebody else's.
func _own_on_shrine(rect: Rect2i, since: int, state: int) -> OwnBlow:
	var best: OwnBlow = null
	for o: OwnBlow in _own_blows + _at_shrines:
		if o.tick <= state + OWN_BLOW_TICKS and o.tick > since - OWN_BLOW_TICKS and o.meets_shrine(_px(rect)) \
				and (best == null or Config.BLOW_WEIGHTS[o.how][0] > Config.BLOW_WEIGHTS[best.how][0]):
			best = o
	return best


## The same of a blow whose word is drawn at once: at host tick `at`, `off` ticks early or late at most (_tell_pillar: `untold`).
func _own_fresh_on_shrine(rect: Rect2i, at: int, off: int = OWN_BLOW_TICKS) -> OwnBlow:
	var his: OwnBlow = _own_on_shrine(rect, at - off, at + off - OWN_BLOW_TICKS)
	for o: OwnBlow in untold.values():
		if his == null and absf(o.tick - at) <= STRUCK_TICKS and o.meets_shrine(_px(rect)):
			his = o
	return his


## The heretics' altar as the batches have it at `t_draw`, and whose the blow was that it lost something to. It breaks as the world's edits say, which are here
## before (`t_fresh`) and do not tell when.
func _sample_altar(t_draw: float, t_fresh: float) -> void:
	_altar = _altar if _altar.has_area() else arena.shrine_rect()
	var gone: bool = _altar.has_area() and arena.shrine_rect() != _altar
	var hp: int = 0 if gone else shrine_hp_at(t_draw)
	if hp < arena.shrine_hp and _altar.has_area():
		var since: int = -1  # the batches it was told by, before and now
		var state: int = -1
		for v: Vector2i in shrine:
			if v.y > hp:
				since = v.x
				state = -1
			elif state < 0:
				state = v.x
		var his: OwnBlow = _own_fresh_on_shrine(_altar, floori(t_fresh), STRUCK_TICKS) if gone else _own_on_shrine(_altar, since, state)
		arena.shrine_by = bodies.get(local_slot, -1) if his != null else -1
		arena.shrine_how = his.how if his != null else HereticSim.Struck.AFAR
	arena.shrine_hp = hp
	arena.shrine_flash = maxi(Config.HIT_FLASH_TICKS - floori(t_draw - shrine_hit_tick), 0) if t_draw >= shrine_hit_tick else 0


## The small shrine of `src` at host tick `tick`: what the events left of it, and whose its last blow was. Of its breaking, as of the altar's.
func _sample_small(src: CorruptionSpread.Source, tick: int) -> void:
	var c: Vector2i = src.rect.position
	var gone: bool = not arena.spread.tile_standing(src)
	var flash: int = clampi(Config.HIT_FLASH_TICKS - (tick - ash_hit[c]), 0, Config.HIT_FLASH_TICKS) if ash_hit.has(c) else 0
	if gone and src.hp > 0 or flash > src.flash:
		var his: OwnBlow = _own_fresh_on_shrine(src.rect, tick, STRUCK_TICKS) if gone else _own_fresh_on_shrine(src.rect, ash_hit[c])
		src.struck_by = bodies.get(local_slot, -1) if his != null else -1
		src.struck_how = his.how if his != null else HereticSim.Struck.AFAR
	src.flash = flash
	src.hp = 0 if gone else ash_hp.get(c, src.hp)


## Whether this player has struck root `h` of track `tr` in its mouth before that was full, in the attack it is drawn in: as the host finds it (Gulp.takes), by
## his own blows that could have met it. Those the host did not count leave him a mouth half open that he may strike; a full one that he may not he sees for as long
## as the state takes that tells of a blow a tick or two too early.
func _spoil(tr: FoeTrack, h: HereticSim) -> void:
	h.spoiled.clear()
	var at: FoeAttack = tr.attack_at(_t_fresh) if h.rooted() and h.telegraphing() else null
	if at == null:
		return
	for o: OwnBlow in _own_blows if tr.spoiled != at.since else [] as Array[OwnBlow]:
		var age: int = floori(o.tick) - at.since - int(o.flew == Vector2.ZERO)  # a hand comes down before the host's foes step, a shot flies after
		if age >= 0 and age < Gulp.full_at(h) and Gulp.before(h, h.pos - o.flew * Config.TILE if o.flew != Vector2.ZERO else o.from) and o.meets(h.pos):
			tr.spoiled = at.since
	if tr.spoiled == at.since:
		h.spoiled[bodies.get(local_slot, 0)] = true


## Where who struck a player with feet at `feet` just now is, as far as this machine can tell (the host does not say): a knife that came down within reach of him, a
## charge that ended on him, a bolt that stopped at him (Feel.guess). Of several the nearest; INF where there is none, or they lie on sides that do not agree.
func struck_from(feet: Vector2) -> Vector2:
	var near: Vector2 = Vector2.INF
	var found: Array[Array] = _strikes(feet)
	for row: Array in found:
		var from: Vector2 = row[0]
		if near == Vector2.INF or from.distance_to(feet) < near.distance_to(feet):
			near = from
	for row: Array in found:
		var from: Vector2 = row[0]
		if absf((from - feet).angle_to(near - feet)) > STRUCK_AGREE:
			return Vector2.INF
	return near


## How that came to him (Feel.guess_how): NONE where there is none, or they came in more ways than one.
func struck_how(feet: Vector2) -> Element.Hit:
	var how: Element.Hit = Element.Hit.NONE
	for row: Array in _strikes(feet):
		var one: Element.Hit = row[1]
		if how != Element.Hit.NONE and one != how:
			return Element.Hit.NONE
		how = one
	return how


## Each of them: where from, and how (Element.Hit).
func _strikes(feet: Vector2) -> Array[Array]:
	var found: Array[Array] = []
	for tr: FoeTrack in foes.values():
		var at: FoeAttack = tr.attacks.back() if not tr.attacks.is_empty() else null
		if at == null:
			continue
		if tr.knife():
			var struck: int = at.since + tr.as_kind.telegraph()
			if _just_now(struck) and (at.end == null or at.end.tick >= struck) and at.last.e.pos.distance_to(feet) <= Config.HERETIC_HIT_REACH_PX + STRUCK_SLACK_PX:
				found.append([at.last.e.pos, Element.Hit.BLOW])
		elif tr.as_kind.charges() and at.end != null and _just_now(at.end.tick) \
				and at.end.e.pos.distance_to(feet) <= tr.as_kind.num("hit_radius_px") + STRUCK_SLACK_PX:
			found.append([feet + (at.first.e.pos - at.end.e.pos).normalized() * Config.TILE, Element.Hit.BLOW])
	for s: Array in _stopped_at:
		var when: int = s[0]
		var where: Vector2 = s[1]
		var way: Vector2 = s[2]
		if _just_now(when) and Combat.shot_hits_body(where, feet):
			found.append([feet - way * Config.TILE, Element.Hit.SHOT])
	if boss != null:
		var at: Array[Vector2] = boss.struck_at(feet, _t_fresh)
		var how: Array[Element.Hit] = boss.struck_how(feet, _t_fresh)
		for i: int in at.size():
			found.append([at[i], how[i]])
	return found


func stopped_at_player(e: NetProtocol.ShotEvent, way: Vector2) -> void:
	_stopped_at.append([e.tick, e.pos, way])
	if _stopped_at.size() > 8:
		_stopped_at.pop_front()


func _just_now(tick: int) -> bool:
	return absf(_t_fresh - tick) <= STRUCK_TICKS


## perf [10]: whether `list` is in id order already (the tracks come in the order their ids came: no sort needed most frames).
static func _by_id(list: Array[HereticSim]) -> bool:
	for i: int in range(1, list.size()):
		if list[i - 1].id >= list[i].id:
			return false
	return true


## M11c: the creatures as the mirror herd's at `t_draw`; gone ones forgotten.
func _sample_creatures(t_draw: float, positions: Dictionary[int, Vector2]) -> void:
	if arena.herd == null:
		return
	arena.herd.list.clear()
	for id: int in creatures.keys():
		var tr: CreatureTrack = creatures[id]
		var since: int = tr.state_drawn
		var c: CreatureSim = sample_creature(tr, t_draw, positions, true)
		if c == null and tr.gone_at >= 0 and t_draw >= tr.gone_at:
			creatures.erase(id)
			_refused_until.erase(id)
		elif c != null:
			if _refused_until.get(id, -1.0) > _t_fresh:
				c.refused_ticks = 1
			if c.refused_ticks > 0 and not tr.refused_drawn:
				c.refused_by = bodies.get(local_slot, -1) if _own_blow(c.pos, since, tr.state_drawn) != null else 0
			tr.refused_drawn = c.refused_ticks > 0
			if c.hp < tr.hp_drawn:
				var o: OwnBlow = _own_blow(c.pos, since, tr.state_drawn)
				c.hurt_by = bodies.get(local_slot, -1) if o != null else -1
				c.hurt_how = o.how if o != null else HereticSim.Struck.AFAR
				c.hurt_from = o.came_from(c.pos) if o != null else Vector2.INF
			tr.hp_drawn = c.hp
			arena.herd.list.append(c)
	var sorted: bool = true
	for i: int in range(1, arena.herd.list.size()):
		sorted = sorted and arena.herd.list[i - 1].id < arena.herd.list[i].id
	if not sorted:
		arena.herd.list.sort_custom(func(a: CreatureSim, b: CreatureSim) -> bool: return a.id < b.id)


## M11c: one creature as drawn at `t_draw`, or null (not there yet, or gone). `positions`: the players as drawn here, by slot (a snare's rope
## goes to its thrower). Nothing but the drawing reads these: the hold's and the marks' times are the host's. perf [10]: `reuse` (sample): the
## track's own CreatureSim filled again in place (the hold back at its default first), not a new one every frame.
static func sample_creature(tr: CreatureTrack, t_draw: float, positions: Dictionary[int, Vector2], reuse: bool = false) -> CreatureSim:
	if tr.snaps.is_empty() or (tr.gone_at >= 0 and t_draw >= tr.gone_at):
		return null
	while tr.snaps.size() >= 2 and tr.snaps[1].tick <= t_draw:
		tr.snaps.pop_front()
	var a: CreatureSnap = tr.snaps[0]
	if reuse:
		tr.state_drawn = a.tick
	var b: CreatureSnap = tr.snaps[1] if tr.snaps.size() > 1 else null
	var c: CreatureSim = null
	if reuse and tr.sim != null:
		c = tr.sim
		c.hold_ticks = 0
		c.held_from = Vector2.ZERO
	else:
		c = CreatureSim.new()
		if reuse:
			tr.sim = c
	c.id = tr.id
	c.kind = a.e.kind
	c.pos = a.e.pos
	if b != null and t_draw > a.tick:
		c.pos = a.e.pos.lerp(b.e.pos, clampf((t_draw - a.tick) / float(b.tick - a.tick), 0.0, 1.0))
	c.home = c.pos
	c.facing = a.e.facing
	c.walking = a.e.walking
	c.state = a.e.state
	if c.state != CreatureSim.State.DEAD:
		tr.dead_at = -1
	elif tr.dead_at < 0:
		tr.dead_at = a.tick
	c.state_ticks = maxi(floori(t_draw) - tr.dead_at, 0) if tr.dead_at >= 0 else 0
	c.hp = a.e.hp
	c.flash_ticks = maxi(a.e.flash - maxi(floori(t_draw - a.tick), 0), 0)
	c.clock = maxi(floori(t_draw), 0)
	c.poison_ticks = 1 if a.e.poisoned else 0
	c.stun_ticks = 1 if a.e.stunned else 0
	c.slow_pct = 1 if a.e.slowed else 0
	c.slow_ticks = c.slow_pct
	c.refused_ticks = 1 if a.e.refused else 0
	if a.e.holder != NetProtocol.NO_SLOT:
		c.hold_ticks = 1
		c.held_from = Combat.body_point(positions[a.e.holder]) if positions.has(a.e.holder) else c.pos
	return c


## The host tick, of those from `from` to `to`, on which the player of `slot` first cast a skill that is heard where it lands (Sfx.HEARD_WHERE_THEY_LAND); -1: he did not.
## The heals of a blessing or a mist that stands are none (BurstTrack.pulse).
const CAST_BURSTS: Array[int] = [Arena.BurstKind.TAUNT, Arena.BurstKind.SLAM, Arena.BurstKind.HEAL, Arena.BurstKind.OATH, Arena.BurstKind.HOLY,
	Arena.BurstKind.CRUSH, Arena.BurstKind.HEAVY, Arena.BurstKind.SWEEP]
func cast_at(slot: int, from: float, to: float) -> int:
	var all: Array[int] = []
	for z: ZoneTrack in zones.values():
		if z.owner == slot and z.kind == Arena.ZoneKind.BLESSING:
			all.append(z.tick)
	for st: StrikeTrack in strikes.values():
		if st.owner == slot:
			all.append(st.tick)
	for ct: CastTrack in casts_on.values():
		if ct.owner == slot:
			all.append(ct.tick)
	for b: BurstTrack in bursts.values():
		if b.owner == slot and CAST_BURSTS.has(b.kind) and not b.pulse and b.after == 0:
			all.append(b.tick)
	var first: int = -1
	for at: int in all:
		if at >= from and at <= to and (first < 0 or at < first):
			first = at
	return first


func casts(slot: int, from: float, to: float) -> bool:
	return cast_at(slot, from, to) >= 0


## Something that flew in broke at `at` (the host's word, body height) on the nearest of the casts that stop shots: for the picture.
func broke(at: Vector2) -> void:
	var on: ChoiceCasts.Cast = null
	var least: float = INF
	for ct: CastTrack in casts_on.values():
		if not ChoiceCasts.breaks(ct.cast):
			continue
		for spot: Vector2 in ct.cast.spots:
			var far: float = Combat.body_point(spot).distance_to(at)
			if far < least:
				least = far
				on = ct.cast
	if on != null:
		on.broken.append(at)


## Whether heal burst `b` came on a beat of a zone or a rose window its owner has standing (Arena._pulse, ChoiceCasts._heal), not from a heal of his.
func _on_beat(b: BurstTrack) -> bool:
	for z: ZoneTrack in zones.values():
		var skill: StringName = Skills.BLESSING if z.kind == Arena.ZoneKind.BLESSING else Skills.HEALING_MIST
		if z.told and z.owner == b.owner and b.tick > z.tick and (b.tick - z.tick) % maxi(Skills.num_i(skill, "interval_ticks"), 1) == 0:
			return true
	for ct: CastTrack in casts_on.values():
		var every: int = Skills.num_i(ct.cast.skill, "heal_every")
		if ct.told and every > 0 and ct.owner == b.owner and b.tick > ct.tick and (b.tick - ct.tick) % every == 0:
			return true
	return false


## M9c: the bursts, strikes and zones as the mirror arena's (CombatView draws them): each at the host's age at the drawing time
## (this client's own and those following its player at `t_fresh`, the others at `t_draw`); gone ones forgotten.
func _sample_skills(t_fresh: float, t_draw: float, positions: Dictionary[int, Vector2]) -> void:
	arena.bursts.clear()
	for id: int in bursts.keys():
		var b: BurstTrack = bursts[id]
		var t: float = t_fresh if b.owner == local_slot or (b.follow == local_slot and local_slot >= 0) or FRESH_BURSTS.has(b.kind) else t_draw
		if b.over(t, _own_now):
			bursts.erase(id)
			continue
		var age: int = b.age(t, _own_now)
		if age < 0 or age >= Config.SKILL_BURST_TICKS or b.unseen(_own_now):
			continue
		var ab: Arena.Burst = Arena.Burst.new()
		ab.id = b.shown_id if b.shown_id != 0 else b.id
		ab.kind = b.kind
		ab.pos = positions.get(b.follow, b.pos) if b.follow != NetProtocol.NO_SLOT else b.pos
		ab.radius = b.radius
		ab.age = age
		ab.aim = b.aim
		ab.arc_deg = b.arc_deg
		ab.blow = b.after == NetProtocol.BURST_BLOW
		ab.owner_id = bodies.get(b.owner, 0)
		ab.walled = b.after == NetProtocol.BURST_WALLED
		arena.bursts.append(ab)
	arena.strikes.clear()
	for id: int in strikes.keys():
		var st: StrikeTrack = strikes[id]
		var t2: float = t_fresh if st.owner == local_slot else t_draw
		if st.over(t2, _own_now):
			strikes.erase(id)
			continue
		var age2: int = st.age(t2, _own_now)
		if age2 < 0:
			continue
		var s: Arena.Strike = Arena.Strike.new()
		s.id = st.shown_id if st.shown_id != 0 else st.id
		s.kind = st.kind
		s.pos = st.pos
		s.radius = st.radius
		s.delay = st.delay
		s.age = age2
		s.owner_id = bodies.get(st.owner, 0)
		arena.strikes.append(s)
	arena.zones.clear()
	for id: int in zones.keys():
		var zt: ZoneTrack = zones[id]
		var t3: float = t_fresh if zt.owner == local_slot or (zt.follow == local_slot and local_slot >= 0) else t_draw
		if zt.over(t3, _own_now):
			zones.erase(id)
			continue
		var age3: int = zt.aged(t3, zt.tick, _own_now)
		if age3 < 0:
			continue
		var z: Arena.Zone = Arena.Zone.new()
		z.id = zt.shown_id if zt.shown_id != 0 else zt.id
		z.kind = zt.kind
		z.pos = positions.get(zt.follow, zt.pos) if zt.follow != NetProtocol.NO_SLOT else zt.pos
		z.radius = zt.radius
		z.duration = zt.duration
		z.age = age3
		z.owner_id = bodies.get(zt.owner, 0)
		arena.zones.append(z)
	arena.casts.list.clear()
	for id: int in casts_on.keys():
		var ct: CastTrack = casts_on[id]
		var t4: float = t_fresh if ct.owner == local_slot else t_draw
		while ct.owner == local_slot and ct.told and ct.struck < ct.cast.spots.size() and ct.tick + ct.cast.lands_at(ct.struck) <= floori(t_fresh):
			if Skills.num_i(ct.cast.skill, "poison_ticks") <= 0:  # what poison does to one is nobody's blow
				_own_blows.append(OwnBlow.by_cast(ct.cast, ct.struck, ct.tick))
			ct.struck += 1
		if ct.over(t4, _own_now):
			casts_on.erase(id)
			continue
		var age4: int = ct.aged(t4, ct.tick, _own_now)
		if age4 < 0 or ct.unseen(_own_now):
			continue
		ct.cast.pace = OWN_PACE if ct.since != INF and (not ct.told or age4 > floori(t4) - ct.tick) else 1.0
		if not ct.seen and not ChoiceCasts.begun(ct.cast, age4):  # it was over before this machine came
			casts_on.erase(id)
			continue
		ct.seen = true
		ct.cast.owner_id = bodies.get(ct.owner, 0)
		arena.casts.show_at(ct.cast, age4)
		arena.casts.list.append(ct.cast)
	var fresh: int = floori(t_fresh)
	for foe: Vector2i in marks.keys():
		if fresh - marks[foe] > Skills.num_i(Skills.STAR_RAIN, "marks_ticks"):
			marks.erase(foe)
	var me: int = bodies.get(local_slot, 0)
	arena.casts.take_marks(me, marks, fresh)


func shrine_hp_at(t: float) -> int:
	if shrine.is_empty():
		return Config.SHRINE_HP if arena != null and arena.shrine_rect().has_area() else 0
	var hp: int = shrine[0].y
	for v: Vector2i in shrine:
		if v.x <= t:
			hp = v.y
	return hp


## The priest at prayer, the chapel's or the procession's, and who puts a lamp out, for those who draw his ring and his halo (ring_px, fill): the mirror's are never stepped.
func _sample_prayer() -> void:
	var him: HereticSim = null
	for h: HereticSim in arena.heretics:
		if h.prayer > 0:
			him = h
	if map == Config.MAP_SURFACE:
		var snuffs: bool = him != null and him.kind != HereticSim.PRIEST
		if arena.snuffer == null:
			arena.snuffer = Snuffer.new()
		arena.snuffer.him = him if snuffs else null
		arena.snuffer.stood = mini(him.prayer, Snuffer.STANDS_TICKS) if snuffs else 0
		if snuffs:
			arena.snuffer.id = him.id
			him = null
		if arena.procession == null:
			arena.procession = Procession.new()
		arena.procession.priest = him
		arena.procession.prayed = mini(him.prayer, Config.PROCESSION_PRAYER_TICKS) if him != null else 0
		return
	if arena.chapel == null:
		if him == null or map != Config.MAP_DUNGEON:
			return
		arena.chapel = Chapel.new()
	arena.chapel.priest = him
	arena.chapel.prayed = mini(him.prayer, Config.CHAPEL_PRAYER_TICKS) if him != null else 0


## One heretic as drawn at `t_draw` (its wind-up at `t_fresh`), or null (not there yet, or gone). 2-4a: another kind than the knife: its body
## from FoeTrack.body_time on, its attack by _fresh_attack (`world`: the mirror arena, whose walls and light stop a charge; null: none do); a
## priest's shield and heal at `t_fresh` like his cast. perf [10]: `reuse` (sample): the track's own HereticSim filled again in place (every
## field this sets, the ones it sets only sometimes back at their defaults first), not a new one every frame.
static func sample_foe(tr: FoeTrack, t_draw: float, t_fresh: float, world: Arena = null, reuse: bool = false) -> HereticSim:
	if tr.snaps.is_empty() or (tr.gone_at >= 0 and t_draw >= tr.gone_at):
		return null
	var t: float = maxf(t_draw, tr.body_time(t_fresh))
	var i: int = 0
	while i + 1 < tr.snaps.size() and tr.snaps[i + 1].tick <= t:
		i += 1
	var a: FoeSnap = tr.snaps[i]
	var b: FoeSnap = tr.snaps[i + 1] if i + 1 < tr.snaps.size() else null
	var n: FoeSnap = tr.snaps.back()
	if reuse:
		tr.state_drawn = a.tick
	var h: HereticSim = null
	if reuse and tr.sim != null:
		h = tr.sim
		h.burst_in = 0
		h.swelled = 0.0
		h.attack_at = Vector2.ZERO
		h.extra_left = 0
		h.lunged = false
		h.cooldown = 0
	else:
		h = HereticSim.new()
		if reuse:
			tr.sim = h
	h.attack_dir = Vector2.ZERO  # not told of a knife and the like: he is seen to strike the way he came (Heretic.show_sim)
	h.id = tr.id
	h.kind = a.e.kind  # 2-4a
	h.elite = a.e.elite
	h.pos = a.e.pos
	h.trick = a.e.trick
	h.torch = a.e.torch
	h.laden = a.e.laden
	h.keeper = a.e.keeper
	h.by_talent = a.e.held
	h.spent = n.e.spent
	h.oath = false
	h.ring = false
	h.cast_kind = HereticSim.Cast.HEAL
	h.sink_in = maxi(n.e.up_in - maxi(floori(t_fresh - n.tick), 0), 1) if n.e.sunk() else 0
	if h.sink_in > 0:
		h.attack_at = n.e.spot
	h.praying = n.e.praying
	h.prayer = maxi(floori(t_fresh - n.tick) + ((n.tick - n.e.prays_since) & 0xFFFF), 1) if n.e.praying else 0
	if b != null and t > a.tick and not h.rooted():  # a root is never on its way: it goes under here and comes up there
		h.pos = a.e.pos.lerp(b.e.pos, clampf((t - a.tick) / float(b.tick - a.tick), 0.0, 1.0))
	h.facing = a.e.facing
	h.walking = a.e.walking
	h.state = a.e.state
	h.hp = a.e.hp
	h.flash_ticks = maxi(a.e.flash - maxi(floori(t - a.tick), 0), 0)
	h.state_ticks = maxi(floori(t - a.since), 0) if NetProtocol.timed_state(a.e.state) else 0
	h.clock = maxi(floori(t_draw), 0)
	h.poison_ticks = 1 if a.e.poisoned else 0  # M6b: the mark (the poison's time and damage are the host's)
	# M9c: the skill marks (their times are the host's): a stunned one holds its hurt pose (HereticSim.anim).
	h.stun_ticks = 1 if a.e.stunned else 0
	h.slow_pct = 1 if a.e.slowed else 0
	h.slow_ticks = 1 if a.e.slowed else 0
	h.taunt_by = -1 if a.e.taunted else 0
	h.taunt_ticks = 1 if a.e.taunted else 0
	h.shield = 1 if n.e.shielded else 0  # 2-4a
	h.shield_ticks = h.shield
	h.heal_ticks = 1 if n.e.healed else 0
	if a.e.bursting:
		h.burst_in = maxi(h.num_i("death_swell") - h.state_ticks, 0)  # a killed bloated one, its body at t_fresh
		var last: FoeAttack = tr.attacks.back() if not tr.attacks.is_empty() else null
		if last != null and last.end != null and last.end.e.state == HereticSim.State.DEAD:  # killed as it swelled
			h.swelled = h.swell_after(last.end.since - last.since)
	if not tr.knife():
		_fresh_attack(tr, h, a.tick, t_fresh, world)
		if tr.slip != null:
			h.pos += tr.slip.at(t_fresh)
	elif Config.NET_ENEMY_WINDUP_FRESH:
		var src: FoeSnap = null
		if n.e.state == HereticSim.State.ATTACK:
			src = n
		elif a.e.state == HereticSim.State.ATTACK:
			src = a
		if src != null:
			var st: int = floori(t_fresh - src.since)
			var lasts: int = HereticSim.attack_ticks(RigData.sheet_row(src.e.facing)) + (h.num_i("elite_gap") if h.again() else 0)
			if st >= 0 and st < lasts:
				h.state = HereticSim.State.ATTACK
				h.state_ticks = st
				h.facing = src.e.facing
				h.walking = false
				h.stun_ticks = 0 if src == n else h.stun_ticks  # M9c: an attack under way at t_fresh is no stun
			elif st >= 0 and a.e.state == HereticSim.State.ATTACK:
				h.state = HereticSim.State.CHASE
				h.state_ticks = 0
				h.walking = n.e.walking
	h.home = h.pos
	return h


## 2-4a: the attack of heretic `h` (not a knife), sampled from `tr`, at host time `t_fresh`: its wind-up with its aim and spot, a charge's run
## where the host has it, and after one that ran to its end the hound's landing. An attack whose time is up, or whose end the body is not at
## yet, shows it standing in its chase. `sampled`: the tick of the batch `h` is from.
static func _fresh_attack(tr: FoeTrack, h: HereticSim, sampled: int, t_fresh: float, world: Arena) -> void:
	var at: FoeAttack = tr.attack_at(t_fresh)
	if at == null or at.since > t_fresh:
		return
	var st: int = floori(t_fresh - at.since)
	var does: bool = at.last.e.does
	h.oath = does and h.kind == HereticSim.FLAGELLANT
	h.ring = does and h.kind == HereticSim.FIREBOMB
	h.cast_kind = HereticSim.Cast.RAISE if does and h.kind == HereticSim.PRIEST else HereticSim.Cast.HEAL
	if at.end != null and at.end.tick <= t_fresh:
		if h.state == HereticSim.State.ATTACK:
			h.state = HereticSim.State.CHASE
			h.state_ticks = 0
			h.walking = false
		elif h.charges() and h.state == HereticSim.State.CHASE and at.end.e.state == HereticSim.State.CHASE and not at.end.e.stunned \
				and at.end.tick > at.since + h.telegraph():
			h.lunged = true
			h.cooldown = maxi(h.cooldown_ticks() - floori(t_fresh - at.end.tick), 0)
			if h.kind == HereticSim.HOUND:  # it turns while it lands, and stays so until the body's time is there
				for x: FoeSnap in tr.snaps:
					if x.tick > sampled and x.tick <= minf(t_fresh, at.end.tick + HereticArt.LAND_TICKS) and x.e.state == HereticSim.State.CHASE:
						h.facing = x.e.facing
		return
	if h.kind == HereticSim.HORNED:
		h.attack_at = at.last.e.spot  # how long it takes is by it (HereticSim.slams)
	if h.kind == HereticSim.BLOATED:
		st = mini(st, h.telegraph() - 1)  # swollen until the word that it burst
	elif not h.charges() and st >= h.attack_len():
		if h.state == HereticSim.State.ATTACK:
			h.state = HereticSim.State.CHASE
			h.state_ticks = 0
		return
	var e: NetProtocol.EnemyState = at.last.e
	h.state = HereticSim.State.ATTACK
	h.state_ticks = st
	h.facing = e.facing
	h.walking = false
	h.stun_ticks = 0
	h.extra_left = at.nth
	match e.tail():
		NetProtocol.ENEMY_TAIL_ANGLE:
			h.attack_dir = Vector2.from_angle(e.angle)
		NetProtocol.ENEMY_TAIL_SPOT:
			h.attack_at = e.spot
			h.attack_dir = h.pos.direction_to(e.spot) if e.spot != Vector2.ZERO and h.kind != HereticSim.SHADOW else Vector2(PlayerSim.facing_vector(e.facing))
			if h.kind == HereticSim.SHADOW and st >= h.num_i("gone"):
				h.pos = e.spot  # it did not walk there
	if tr.running(at, t_fresh):
		h.walking = h.charging()
		h.pos = tr.run_pos(at, t_fresh, world)


## Anything fighting in the newest batch (a heretic not idle at home) or a shot in the air. M9c: or a strike or a zone. 2-4a: or
## something a heretic threw or left.
func fighting() -> bool:
	if not foe_shots.is_empty() or not bombs.is_empty() or not grounds.is_empty():
		return true
	if not shots.is_empty() or not flasks.is_empty() or not strikes.is_empty() or not zones.is_empty():
		return true
	if boss != null and boss.fighting():
		return true  # M12c
	if last_batch == null:
		return false
	for e: NetProtocol.EnemyState in last_batch.enemies:
		if e.state != HereticSim.State.IDLE or e.walking:
			return true
	return false


## md5 of the newest batch's body (the host hashes its arena the same way, SessionHost.combat_hash).
func latest_hash() -> String:
	if last_body.is_empty():
		return ""
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(last_body)
	return ctx.finish().hex_encode()


## M11c: the live creatures' feet as drawn last (the build ghost's bodies).
func creature_feet() -> Array[Vector2]:
	if arena == null or arena.herd == null:
		return [] as Array[Vector2]
	return arena.herd.feet()


## The live heretics' positions as drawn last (bots aim at them).
func foe_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if arena == null:
		return out
	for h: HereticSim in arena.heretics:
		if h.alive():
			out.append(h.pos)
	return out


func to_dict() -> Dictionary:
	var hp: Dictionary = {}
	for id: int in foe_hp:
		hp[str(id)] = foe_hp[id]
	var poisoned: Array = poisoned_seen.keys()
	poisoned.sort()
	var marks: Dictionary = {}
	for mark: String in marks_seen:
		var ids: Array = marks_seen[mark].keys()
		ids.sort()
		marks[mark] = ids
	var warded: Array = warded_seen.keys()
	warded.sort()
	var creature_hps: Dictionary = {}
	for id: int in creature_hp:
		creature_hps[str(id)] = creature_hp[id]
	var kinds: Array = kinds_seen.keys()
	kinds.sort()
	var heretics: Array = foe_kinds.keys()  # 2-4a
	heretics.sort()
	var shrines: Dictionary = {}
	for c: Vector2i in ash_hp:
		shrines["%d,%d" % [c.x, c.y]] = ash_hp[c]
	return {"creature_batches": creature_batches, "creature_keyframes": creature_keyframes, "creature_stale": creature_stale,
		"creature_hp": creature_hps, "creature_kinds": kinds, "creature_marks": creature_marks,
		"creatures": creature_last.creatures.size() if creature_last != null else 0, "map": map, "batches": batches, "keyframes": keyframes, "stale": stale, "other_map": other_map,
		"shot_events": shot_events, "hash": latest_hash(), "foe_hp": hp, "flask_events": flask_events,
		"poisoned_seen": poisoned, "skill_events": skill_events, "bursts_seen": bursts_seen, "marks_seen": marks,
		"warded_seen": warded, "fx_seen": fx_seen, "foe_kinds": heretics, "shrines": shrines,
		"heretics": last_batch.enemies.size() if last_batch != null else 0,
		"shrine_hp": last_batch.shrine_hp if last_batch != null else -1, "boss_missing": boss_missing}
