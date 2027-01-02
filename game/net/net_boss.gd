class_name NetBoss
extends RefCounted
## M12c, a session client: the boss fight of the dungeon as the host sends it (the host owns it: combat/boss_fight.gd on its dungeon arena).
## Kept as tracks and drawn through a mirror fight (BossFight.mirror, never stepped) that the dungeon's CombatView draws like offline
## (combat/boss_fight_view.gd); NetCombat owns it on the map whose snapshot brought a boss site.
##
## - The body: the enemy batch's boss block (NetProtocol.BossState) at its host tick, a track like a heretic's: drawn at t_draw (the buffer
##   behind the newest host time, M4b's rule), its HP, phase and marks the host's.
## - The fight's events (reliable, on the shot events message): an attack's start (BOSS_ATTACK: its tick, kind, where it stands, its direction,
##   a volley's bolts), an early stop (BOSS_STOP), a fire bolt let go and stopped (BOLT, BOLT_END), a burning circle (CIRCLE), a pillar's state
##   (PILLAR: its hits, its dust, rubble, and a refused blow, a landed blow or its debris landing at that tick).
##
## Drawing time (PROVISIONAL rule, README "M12c 보스 그리기"): the warnings are drawn at t_fresh, the newest host time this client knows, without
## the buffer's delay, like a heretic's wind-up (Config.NET_ENEMY_WINDUP_FRESH): the attack's telegraph (the boss stands where the event says,
## facing its way, its cleave's wedge and its volley's aim lines), the bolts, the burning circles, a pillar's dust and its debris. A player
## sees them as early as the wire allows and dodges on the host's clock; the body walks a buffer behind as the heretics do.
##
## 2-4c (protocol v20): the corrupted saint on the second dungeon through the same tracks (the mirror is BossFight.mirror's saint, its views
## SaintView's). Its scatter's circles are CIRCLE events that land as pools (the pools themselves come as GROUND events, NetCombat's); its cross's
## four beams come from the BOSS_ATTACK (its + or x) through BossFight.cross_beams on the mirror, measured again at every sample while they wait
## (a pillar may fall; the host measures every tick) and kept from the first sample after the strike (the host's light keeps its length). What
## only shows is derived, never sent (FlashTrack): a circle landing at its tick + telegraph, the slam at its strike tick, a root rising from RISE.
## Their ids (and the beams') are the host tick they were made on x ID_SLOTS + a slot, so they only go up in the host's order (SaintView plays a
## sound for an id past the last one heard). The block's warded bit is the ring a halved blow shuts round it (its time from the block's flash).

## One received body at a host tick (its timed state's start as a whole host tick).
class BodySnap:
	extends RefCounted
	var tick: int = 0
	var e: NetProtocol.BossState
	var since: int = 0
	## 2-4c: while its block says warded, the host tick the ring is gone on (a halved blow sets both the ring and the hit flash: the flash dates it).
	var ward_end: int = -1


## An attack the host started (BOSS_ATTACK) and the tick it stopped early (-1 = it ran its length).
class AttackTrack:
	extends RefCounted
	var tick: int = 0
	var attack: int = BossSim.Attack.NONE
	var face: int = RigData.Dir.SOUTH
	var pos: Vector2 = Vector2.ZERO
	var angle: float = 0.0
	var base: float = 0.0
	var count: int = 0
	var stop: int = -1
	## 2-4c, a cross: its beams' lengths as first drawn after the strike (the host keeps them from its strike on; empty before).
	var struck_lengths: PackedFloat32Array = PackedFloat32Array()


## 2-4c: what only shows (BossFight.Flash), derived on this client: made on host tick `tick`, its age `age0` at the end of that tick (the host ages
## a circle's landing and a rising root in the same tick's beam step, not the slam that comes after it).
class FlashTrack:
	extends RefCounted
	var id: int = 0
	var what: StringName = &""
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var tick: int = 0
	var age0: int = 0

	func age_at(now: int) -> int:
		return now - tick + age0


## A fire bolt: let go at `tick` from `origin` along `dir` (it is there after that tick's step), stopped at `end_tick` on `end_pos` (-1 = not
## yet heard).
class BoltTrack:
	extends RefCounted
	var id: int = 0
	var tick: int = 0
	var origin: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var end_tick: int = -1
	var end_pos: Vector2 = Vector2.ZERO
	## How it stopped (Bolt.stopped_by) and the bolt last drawn for it, which is told too: a view shows how it went (LeaderArt.draw_burst).
	var why: String = ""
	var drawn: BossFight.Bolt

	func ended(t: int, at: Vector2, p_why: String) -> void:
		end_tick = t
		end_pos = at
		why = p_why
		if drawn != null:
			drawn.stopped_by = why

	## Where it is at host time `t`, or Vector2.INF (not let go yet, stopped, past its range).
	func pos_at(t: float) -> Vector2:
		var steps: float = t - tick
		if steps < 0.0:
			return Vector2.INF
		if end_tick >= 0:
			if t >= end_tick:
				return Vector2.INF
			if t > end_tick - 1:
				return raw(end_tick - 1 - tick).lerp(end_pos, t - (end_tick - 1))
		elif steps > NetBoss.bolt_life():
			return Vector2.INF
		return raw(steps)

	func raw(steps: float) -> Vector2:
		return origin + dir * (BossSim.attack_num(BossSim.Attack.VOLLEY, "speed") / Config.NET_TICK_RATE) \
			* clampf(steps, 0.0, float(NetBoss.bolt_life()))

	func over(t: float) -> bool:
		return (end_tick >= 0 and t >= end_tick) or t - tick > NetBoss.bolt_life() + 1


## A burning circle put down at `tick` (age 0), erupting at tick + telegraph; `stop` = the fire went out early (-1 = it burns its time).
class CircleTrack:
	extends RefCounted
	var id: int = 0
	var tick: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var telegraph: int = 0
	var stop: int = -1


## A pillar's state as its last event said (its dust ticks left at that tick) and until when its marks show.
class PillarTrack:
	extends RefCounted
	var tick: int = 0
	var hits: int = 0
	var falling: int = -1
	var fallen: bool = false
	var refused_until: int = -1000000
	var flash_until: int = -1000000
	var landed_at: int = -1000000


## The mirror the views draw (Arena.boss of NetCombat's mirror arena).
var fight: BossFight
var snaps: Array[BodySnap] = []
var attacks: Array[AttackTrack] = []
var bolts: Dictionary[int, BoltTrack] = {}
var circles: Dictionary[int, CircleTrack] = {}
var pillars: Array[PillarTrack] = []
## 2-4c: the derived flashes by id, the roots' rising (RISE: [tick, pos]) heard so far (the newest; a late join's event and the live one are one).
var flashes: Dictionary[int, FlashTrack] = {}
var rises: Array[Array] = []
## 2-4c (IMPL): a flash's or a beam's id is its host tick x ID_SLOTS + its slot: the landings first (by circle id), the rising roots, then the
## cross's four beams or the slam (in the host's order within a tick: circles, beams' step, attacks). RISES_KEPT: the rises remembered.
const ID_SLOTS: int = 16
const LAND_SLOTS: int = 8
const RISE_SLOT: int = 8
const RISE_SLOTS: int = 4
const STRIKE_SLOT: int = 12
const RISES_KEPT: int = 16
## PROVISIONAL (strikes_soon): what comes down so much sooner or later than that counts too.
const SOON_SLACK_TICKS: float = 8.0
## What says how far each of the blows struck_at tells of gets (Config.BOSS, BOSS2).
const STRUCK_REACH: Dictionary[int, String] = {BossSim.Attack.CLEAVE: "reach_px", BossSim.Attack.SLAM: "radius_px", BossSim.Attack.CROSS: "length_px",
	BossSim.Attack.CRUSH: "radius_px", BossSim.Attack.FAN: "length_px"}
## The newest body taken and its host tick.
var last: NetProtocol.BossState = null
var last_tick: int = -1
## Counters (results, tests): bodies taken, the HP seen in order (consecutive repeats dropped), the states seen, the attacks' start ticks by
## kind, the bolts let go and how they stopped, the circles, the stops, the pillar events (and the refused, the landed blows), the debris
## landings (their ticks; the ones that hit the boss), malformed events (a pillar this site does not have).
var bodies: int = 0
var hp_seen: Array[int] = []
var states_seen: Dictionary[String, bool] = {}
var attack_ticks: Dictionary[String, Array] = {}
## IMPL (M12c-fix, review): the attack start ticks kept per kind (the newest; the list grew without end in a long fight).
const ATTACK_TICKS_KEPT: int = 256
var bolts_seen: int = 0
var bolt_stops: Dictionary[String, int] = {}
var circles_seen: int = 0
var stops: int = 0
var pillar_events: int = 0
var refused_seen: int = 0
var blows_seen: int = 0
var debris_ticks: Array[int] = []
var debris_on_boss: int = 0
var bad: int = 0
## 2-4c: the flashes derived by kind, the bodies whose block had the ring, the crosses by set, the last block's ring end.
var flashes_seen: Dictionary[String, int] = {}
var warded_bodies: int = 0
var crosses_seen: Dictionary[String, int] = {}
var _ward_end: int = -1


## For mirror fight `p_fight` (NetCombat.reset made it from the dungeon's boss site).
func _init(p_fight: BossFight) -> void:
	fight = p_fight
	for p: BossFight.Pillar in fight.pillars:
		var t: PillarTrack = PillarTrack.new()
		t.hits = p.hits
		t.fallen = p.fallen
		pillars.append(t)


## Ticks a fire bolt flies at most (its range at its speed, the host's rule).
static func bolt_life() -> int:
	return ceili(BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px") / BossSim.attack_num(BossSim.Attack.VOLLEY, "speed")
		* Config.NET_TICK_RATE)


## From where its blows of just now came to a player with feet at `feet` (NetCombat.struck_from): the leader's own three and a bolt of his. Not what burns or
## falls on a place.
func struck_at(feet: Vector2, t_fresh: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for a: AttackTrack in _struck(feet, t_fresh):
		out.append(a.pos)
	return out


## How each of those came to him (BossFight.HITS), in the same order.
func struck_how(feet: Vector2, t_fresh: float) -> Array[Element.Hit]:
	var out: Array[Element.Hit] = []
	for a: AttackTrack in _struck(feet, t_fresh):
		out.append(BossFight.HITS.get(BossSim.ATTACK_NAMES[a.attack], Element.Hit.NONE))
	return out


func _struck(feet: Vector2, t_fresh: float) -> Array[AttackTrack]:
	var out: Array[AttackTrack] = []
	for a: AttackTrack in attacks:
		var reach: String = STRUCK_REACH.get(a.attack, "")
		var struck: int = a.tick + BossSim.strike_tick(a.attack)
		if not reach.is_empty() and absf(t_fresh - struck) <= NetCombat.STRUCK_TICKS and (a.stop < 0 or a.stop > struck) \
				and a.pos.distance_to(feet) <= BossSim.attack_num(a.attack, reach) + NetCombat.STRUCK_SLACK_PX:
			out.append(a)
	return out


## Whether a blow it was told of, or a circle on the ground, comes down on a player with feet at `feet` by `on` ticks after `t_fresh`, or just has: what he does now is
## likely cut short at the host's.
func strikes_soon(feet: Vector2, t_fresh: float, on: int) -> bool:
	var from: float = t_fresh - SOON_SLACK_TICKS
	var to: float = t_fresh + on + SOON_SLACK_TICKS
	for a: AttackTrack in attacks:
		var reach: String = STRUCK_REACH.get(a.attack, "")
		var lands: int = a.tick + BossSim.strike_tick(a.attack)
		if not reach.is_empty() and lands >= from and lands <= to and (a.stop < 0 or a.stop > lands) \
				and a.pos.distance_to(feet) <= BossSim.attack_num(a.attack, reach) + NetCombat.STRUCK_SLACK_PX:
			return true
	for id: int in circles:
		var c: CircleTrack = circles[id]
		var lands: int = c.tick + c.telegraph
		if lands >= from and lands <= to and (c.stop < 0 or c.stop >= lands) and c.pos.distance_to(feet) <= c.radius + NetCombat.STRUCK_SLACK_PX:
			return true
	return false


## The boss block of a batch at host tick `tick` (one older than the newest is skipped by NetCombat already).
func on_body(tick: int, e: NetProtocol.BossState) -> void:
	bodies += 1
	var s: BodySnap = BodySnap.new()
	s.tick = tick
	s.e = e
	s.since = tick - ((tick - e.since) & 0xFFFF) if e.since != 0 or e.state == BossSim.State.ATTACK else tick
	if e.warded:
		# 2-4c: the host's ring left: Config.SAINT_WARD_SHOW_TICKS from the halved blow, which set the flash's BOSS_FLASH_TICKS on the same tick
		# (both count down in one step). Past the flash: the ring the last block dated, or (never seen) one tick more.
		warded_bodies += 1
		if e.flash > 0:
			s.ward_end = tick + Config.SAINT_WARD_SHOW_TICKS - (Config.BOSS_FLASH_TICKS - e.flash)
		elif last != null and last.warded and _ward_end > tick:
			s.ward_end = _ward_end
		else:
			s.ward_end = tick + 1
		_ward_end = s.ward_end
	snaps.append(s)
	while snaps.size() > 64:
		snaps.pop_front()
	last = e
	last_tick = tick
	if hp_seen.is_empty() or hp_seen.back() != e.hp:
		hp_seen.append(e.hp)
		if hp_seen.size() > 256:
			hp_seen.pop_front()
	states_seen[BossSim.STATE_NAMES[e.state] + ("2" if e.phase >= 2 and e.state != BossSim.State.DEAD else "")] = true


## A batch at host tick `tick` without the boss block: it rests (NetProtocol.boss_at_rest). After an awake body: asleep at home (its reset; full
## HP); after a dead one: lying there, or asleep if it was called back meanwhile. Before any body nothing changes (the snapshot's mirror is the
## resting boss).
func on_rest(tick: int) -> void:
	if last == null or (last.state == BossSim.State.SLEEP) or (last.state == BossSim.State.DEAD and last.since == 0 and not fight.called):
		return
	_rests(tick, last.state == BossSim.State.DEAD and not fight.called)


## The host's word whether the boss is called back (the world message; also of a mirror just made): one lying dead stands asleep in its room again,
## whole (its pillars' events say themselves); one that slept so and is called no more was killed.
func on_called(now: bool) -> void:
	if fight.called == now:
		return
	fight.called = now
	var dead: bool = last.state == BossSim.State.DEAD if last != null else fight.sim.state == BossSim.State.DEAD
	var asleep: bool = last.state == BossSim.State.SLEEP if last != null else fight.sim.state == BossSim.State.SLEEP
	if now and dead or not now and asleep:
		_rests(last_tick, not now)


func _rests(tick: int, dead: bool) -> void:
	var whole: int = fight.sim.own_hp_for(1) if fight.called or last == null else last.hp_max
	if last == null:
		fight.sim.state = BossSim.State.DEAD if dead else BossSim.State.SLEEP
		fight.sim.state_ticks = NetProtocol.boss_death_ticks() if dead else 0
		fight.sim.hp_max = whole
		fight.sim.hp = 0 if dead else whole
		return
	var e: NetProtocol.BossState = NetProtocol.BossState.new()
	if dead:
		e.state = BossSim.State.DEAD
		e.pos = last.pos
		e.facing = last.facing
		e.hp = 0
		e.hp_max = last.hp_max
	else:
		e.state = BossSim.State.SLEEP
		e.pos = fight.sim.home
		e.hp = whole
		e.hp_max = whole
	on_body(tick, e)


## One of the fight's events (an event already known, say a late join's snapshot and the same tick's live event, sets the same track again).
func on_event(e: NetProtocol.ShotEvent) -> void:
	match e.kind:
		NetProtocol.ShotEvent.Kind.BOSS_ATTACK:
			for a: AttackTrack in attacks:
				if a.tick == e.tick and a.attack == e.sub:
					return
			var t: AttackTrack = AttackTrack.new()
			t.tick = e.tick
			t.attack = e.sub
			t.face = e.face
			t.pos = e.pos
			t.angle = e.angle
			t.base = e.base
			t.count = e.count
			attacks.append(t)
			while attacks.size() > 8:
				attacks.pop_front()
			if e.sub == BossSim.Attack.CROSS:
				var set_name: String = "plus" if e.count == NetProtocol.BOSS_CROSS_PLUS else "x"
				crosses_seen[set_name] = crosses_seen.get(set_name, 0) + 1
			var name: String = BossSim.ATTACK_NAMES[e.sub]
			var ticks: Array = attack_ticks.get(name, [])
			if ticks.size() >= ATTACK_TICKS_KEPT:
				ticks.pop_front()  # M12c-fix (review): stats only, a long fight keeps the newest
			ticks.append(e.tick)
			attack_ticks[name] = ticks
		NetProtocol.ShotEvent.Kind.BOSS_STOP:
			stops += 1
			if e.flags & NetProtocol.BOSS_STOP_ATTACK:
				for i: int in range(attacks.size() - 1, -1, -1):
					if attacks[i].tick <= e.tick:
						if attacks[i].stop < 0:
							attacks[i].stop = e.tick
						break
			if e.flags & NetProtocol.BOSS_STOP_FIRE:
				for id: int in bolts:
					if bolts[id].end_tick < 0 and bolts[id].tick <= e.tick:
						bolts[id].ended(e.tick, bolts[id].raw(e.tick - bolts[id].tick), "quiet")
				for id: int in circles:
					if circles[id].stop < 0 and circles[id].tick <= e.tick:
						circles[id].stop = e.tick
		NetProtocol.ShotEvent.Kind.BOLT:
			if not bolts.has(e.id):
				bolts_seen += 1
				var b: BoltTrack = BoltTrack.new()
				b.id = e.id
				bolts[e.id] = b
			var bt: BoltTrack = bolts[e.id]
			bt.tick = e.tick
			bt.origin = e.pos
			bt.dir = Vector2.from_angle(e.angle)
		NetProtocol.ShotEvent.Kind.BOLT_END:
			var why: String = NetProtocol.BOLT_STOPS[e.why]
			var n: int = bolt_stops.get(why, 0)
			bolt_stops[why] = n + 1
			if bolts.has(e.id):
				bolts[e.id].ended(e.tick, e.pos, why)
		NetProtocol.ShotEvent.Kind.CIRCLE:
			if not circles.has(e.id):
				circles_seen += 1
			var c: CircleTrack = circles.get(e.id, CircleTrack.new())
			c.id = e.id
			c.tick = e.tick
			c.pos = e.pos
			c.radius = e.radius
			c.telegraph = e.ticks
			circles[e.id] = c
		NetProtocol.ShotEvent.Kind.PILLAR:
			if e.id >= pillars.size():
				bad += 1
				return
			pillar_events += 1
			var p: PillarTrack = pillars[e.id]
			p.tick = e.tick
			p.hits = e.hits
			p.falling = e.falling
			p.fallen = (e.flags & NetProtocol.PILLAR_FALLEN) != 0
			if e.flags & NetProtocol.PILLAR_REFUSED:
				refused_seen += 1
				p.refused_until = e.tick + Config.PILLAR_REFUSED_SHOW_TICKS
			if e.flags & NetProtocol.PILLAR_HIT:
				blows_seen += 1
				p.flash_until = e.tick + Config.HIT_FLASH_TICKS
			if e.flags & NetProtocol.PILLAR_LANDED:
				p.landed_at = e.tick
				if not debris_ticks.has(e.tick):
					debris_ticks.append(e.tick)
				if e.flags & NetProtocol.PILLAR_BOSS:
					debris_on_boss += 1
			if not p.fallen:
				p.landed_at = -1000000  # standing again (a reset): no debris to show
			fight.set_pillar_state(e.id, p.hits, p.falling, p.fallen)  # blocks where it stands, as on the host
		NetProtocol.ShotEvent.Kind.RISE:
			var index: int = 0
			for r: Array in rises:
				if r[0] == e.tick and r[1] == e.pos:
					return
				if r[0] == e.tick:
					index += 1
			rises.append([e.tick, e.pos])
			while rises.size() > RISES_KEPT:
				rises.pop_front()
			if index < RISE_SLOTS:
				_add_flash(e.tick, RISE_SLOT + index, &"rise", e.pos, float(Config.TILE), 1)


## Fills the mirror for drawing: the body at `t_draw`, the warnings at `t_fresh` (see the class comment).
func sample(t_fresh: float, t_draw: float) -> void:
	var b: BossSim = fight.sim
	if b == null:
		return
	_sample_body(b, t_draw)
	_sample_attack(b, t_fresh)
	_sample_fire(t_fresh)
	_sample_pillars(t_fresh)
	if fight.saintly():
		_sample_beams(t_fresh)  # 2-4c: after the pillars (a standing one cuts a waiting beam)
		_sample_flashes(t_fresh)


## The host tick of the state his body is drawn by.
func state_drawn() -> int:
	return snaps[0].tick if not snaps.is_empty() else 0


func _sample_body(b: BossSim, t_draw: float) -> void:
	b.clock = maxi(floori(t_draw), 0)
	if snaps.is_empty():
		return
	while snaps.size() >= 2 and snaps[1].tick <= t_draw:
		snaps.pop_front()
	var a: BodySnap = snaps[0]
	var n: BodySnap = snaps[1] if snaps.size() > 1 else null
	var e: NetProtocol.BossState = a.e
	b.pos = e.pos
	if n != null and t_draw > a.tick:
		b.pos = e.pos.lerp(n.e.pos, clampf((t_draw - a.tick) / float(n.tick - a.tick), 0.0, 1.0))
	b.facing = e.facing
	b.walking = e.walking
	b.state = e.state
	b.attack = e.attack
	b.phase = e.phase
	b.hp = e.hp
	b.hp_max = e.hp_max
	b.flash_ticks = maxi(e.flash - maxi(floori(t_draw - a.tick), 0), 0)
	if e.state == BossSim.State.DEAD:
		b.state_ticks = maxi(floori(t_draw - a.since), 0) if e.since != 0 else NetProtocol.boss_death_ticks()
	elif e.state == BossSim.State.ATTACK:
		b.state_ticks = maxi(floori(t_draw - a.since), 0)
	else:
		b.state_ticks = 0
	# The marks (their times are the host's): a stunned boss holds its hurt pose (BossSim.anim), an exposed one its ember shadow.
	b.stun_ticks = 1 if e.stunned else 0
	b.slow_pct = 1 if e.slowed else 0
	b.slow_ticks = b.slow_pct
	b.taunt_by = -1 if e.taunted else 0
	b.taunt_ticks = 1 if e.taunted else 0
	b.poison_ticks = 1 if e.poisoned else 0
	b.exposed_ticks = 1 if e.exposed else 0
	# 2-4c: the ring a halved blow shuts round the saint, with the HP it took (BossView picks the ward's sound and grey number on that frame).
	b.ward_ticks = clampi(a.ward_end - floori(t_draw), 0, Config.SAINT_WARD_SHOW_TICKS) if e.warded else 0


## The attack under way at `t_fresh` (its event): it stands where the host had it, facing its way, the telegraph's age the host's. A body
## still in an attack the events say is over walks on (CHASE).
func _sample_attack(b: BossSim, t_fresh: float) -> void:
	var live: AttackTrack = null
	for i: int in range(attacks.size() - 1, -1, -1):
		if attacks[i].tick <= t_fresh:
			live = attacks[i]
			break
	if live != null:
		var k: int = floori(t_fresh) - live.tick
		if k >= BossSim.attack_length(live.attack) or (live.stop >= 0 and t_fresh >= live.stop) or not b.alive():
			live = null
	if live == null:
		if b.state == BossSim.State.ATTACK:
			b.state = BossSim.State.CHASE
			b.attack = BossSim.Attack.NONE
			b.state_ticks = 0
		b.volley_dirs.clear()
		return
	var ticks: int = floori(t_fresh) - live.tick
	b.state = BossSim.State.ATTACK
	b.attack = live.attack
	b.state_ticks = ticks
	b.pos = live.pos
	b.facing = live.face
	b.walking = false
	b.attack_dir = Vector2.from_angle(live.angle)
	b.volley_base = live.base
	b.volley_dirs.clear()
	if live.attack == BossSim.Attack.VOLLEY:
		b.volley_dirs = BossSim.volley_dirs_for(live.base, live.count)
	if ticks < BossSim.strike_tick(live.attack):
		b.stun_ticks = 0  # a stun before the blow would have stopped it (its stop event)


## The bolts and the burning circles at `t_fresh`; the gone ones forgotten.
func _sample_fire(t_fresh: float) -> void:
	fight.bolts.clear()
	for id: int in bolts.keys():
		var tr: BoltTrack = bolts[id]
		var at: Vector2 = tr.pos_at(t_fresh)
		if at == Vector2.INF and tr.drawn != null and tr.why.is_empty():
			tr.drawn.stopped_by = "spent"  # its range was over before its stop came
		if tr.over(t_fresh):
			bolts.erase(id)
			continue
		if at == Vector2.INF:
			continue
		var bolt: BossFight.Bolt = BossFight.Bolt.new()
		bolt.id = tr.id
		bolt.pos = at
		bolt.dir = tr.dir
		bolt.origin = tr.origin  # its release is heard there (SfxEars)
		bolt.stopped_by = tr.why
		tr.drawn = bolt
		fight.bolts.append(bolt)
	fight.circles.clear()
	# 2-4c: the saint's scatter circles leave pools and are gone as they land (the host's keep no show ticks: BOSS2_ATTACKS' scatter has none).
	var pool: bool = fight.saintly()
	var show: int = 0 if pool else BossSim.attack_int(BossSim.Attack.BURN, "show_ticks")
	var landing: Array[CircleTrack] = []
	var ids: Array = circles.keys()
	ids.sort()
	for id: int in ids:
		var c: CircleTrack = circles[id]
		var age: int = floori(t_fresh) - c.tick
		if age >= c.telegraph + show or (c.stop >= 0 and t_fresh >= c.stop):
			var lands: int = c.tick + c.telegraph
			if pool and floori(t_fresh) >= lands and (c.stop < 0 or c.stop > lands):
				landing.append(c)  # 2-4c: it landed (a stop after that does not take it back)
			circles.erase(id)
			continue
		if age < 0:
			continue
		var fc: BossFight.Circle = BossFight.Circle.new()
		fc.id = c.id
		fc.pos = c.pos
		fc.radius = c.radius
		fc.telegraph = c.telegraph
		fc.show = show
		fc.age = age
		fc.erupted = age >= c.telegraph
		fc.born = c.tick
		fc.pool = pool
		fight.circles.append(fc)
	# 2-4c: a landing's flash (BossFight._leave_pool), the same tick's in circle id order.
	var slot_of: Dictionary[int, int] = {}
	for c2: CircleTrack in landing:
		var lands2: int = c2.tick + c2.telegraph
		var slot: int = slot_of.get(lands2, 0)
		slot_of[lands2] = slot + 1
		if slot < LAND_SLOTS:
			_add_flash(lands2, slot, &"land", c2.pos, c2.radius, 1)


## The pillars' dust left, marks and debris at `t_fresh` (their hits and rubble as the last event set them).
func _sample_pillars(t_fresh: float) -> void:
	var now: int = floori(t_fresh)
	fight.debris.clear()
	for i: int in pillars.size():
		var t: PillarTrack = pillars[i]
		var p: BossFight.Pillar = fight.pillars[i]
		p.falling = maxi(t.falling - (now - t.tick), 0) if t.falling >= 0 and not t.fallen else -1
		p.refused_ticks = maxi(t.refused_until - now, 0)
		p.flash_ticks = maxi(t.flash_until - now, 0)
		var age: int = now - t.landed_at
		if t.fallen and age >= 0 and age < BossFight.DEBRIS_SHOW_TICKS:
			var d: BossFight.Debris = BossFight.Debris.new()
			d.id = i
			d.pos = p.centre()
			d.radius = p.fall_radius
			d.age = age
			fight.debris.append(d)


## 2-4c: the cross's four beams at `t_fresh` while its attack runs (BossFight.cross_beams on the mirror from where it stands, its + or x): waiting,
## each measured again now; from the strike on, the light as long as the first sample after it measured it. None once its attack stopped (a
## stun before the strike, its death, the walk home: the host clears them then).
func _sample_beams(t_fresh: float) -> void:
	fight.beams.clear()
	var now: int = floori(t_fresh)
	var live: AttackTrack = null
	for i: int in range(attacks.size() - 1, -1, -1):
		if attacks[i].tick <= t_fresh:
			live = attacks[i]
			break
	if live == null or BossSim.like(live.attack) != BossSim.Attack.CROSS or (live.stop >= 0 and t_fresh >= live.stop):
		return
	var a: int = live.attack
	var k: int = now - live.tick
	var strike: int = BossSim.strike_tick(a)
	if k < 0 or k >= strike + BossSim.attack_int(a, "show_ticks"):
		return
	var made: Array[BossFight.Beam] = fight.fan_beams(Combat.body_point(live.pos), Vector2.from_angle(live.angle)) \
		if a == BossSim.Attack.FAN else fight.cross_beams(Combat.body_point(live.pos), live.count == NetProtocol.BOSS_CROSS_PLUS)
	if k >= strike and live.struck_lengths.size() != made.size():
		for m0: BossFight.Beam in made:
			live.struck_lengths.append(m0.length)
	for i2: int in made.size():
		var m: BossFight.Beam = made[i2]
		m.id = live.tick * ID_SLOTS + STRIKE_SLOT + i2
		m.age = k
		m.struck = k >= strike
		if m.struck:
			m.shown = k - strike
			m.length = live.struck_lengths[i2]
		fight.beams.append(m)


## 2-4c: the slam's flash once its strike tick is here (none when its attack stopped at or before it), then every derived flash at its age at
## `t_fresh` into the mirror (the host's order); the ones over forgotten.
func _sample_flashes(t_fresh: float) -> void:
	var now: int = floori(t_fresh)
	var slam: int = BossSim.Attack.CRUSH if fight.id == BossSim.DEMON else BossSim.Attack.SLAM
	for t: AttackTrack in attacks:
		var strike: int = t.tick + BossSim.strike_tick(slam)
		if t.attack == slam and now >= strike and now - strike < BossFight.FLASH_TICKS and (t.stop < 0 or t.stop > strike):
			_add_flash(strike, STRIKE_SLOT, &"slam", t.pos, BossSim.attack_num(slam, "radius_px"), 0)
	fight.flashes.clear()
	var ids: Array = flashes.keys()
	ids.sort()
	for id: int in ids:
		var tr: FlashTrack = flashes[id]
		var age: int = tr.age_at(now)
		if age >= BossFight.FLASH_TICKS:
			flashes.erase(id)
			continue
		if now < tr.tick:
			continue
		var f: BossFight.Flash = BossFight.Flash.new()
		f.id = tr.id
		f.what = tr.what
		f.pos = tr.pos
		f.radius = tr.radius
		f.age = age
		fight.flashes.append(f)


## 2-4c: a derived flash made on host tick `tick` in slot `slot` (its id), aged `age0` at that tick's end; counted the first time.
func _add_flash(tick: int, slot: int, what: StringName, pos: Vector2, radius: float, age0: int) -> void:
	var id: int = tick * ID_SLOTS + slot
	if not flashes.has(id):
		flashes_seen[String(what)] = flashes_seen.get(String(what), 0) + 1
	var tr: FlashTrack = flashes.get(id, FlashTrack.new())
	tr.id = id
	tr.what = what
	tr.pos = pos
	tr.radius = radius
	tr.tick = tick
	tr.age0 = age0
	flashes[id] = tr


## Anything fighting in what came last (an awake boss, a bolt or a circle).
func fighting() -> bool:
	return not bolts.is_empty() or not circles.is_empty() or (last != null and last.state != BossSim.State.SLEEP
		and last.state != BossSim.State.DEAD)


## The pillars' picture states as drawn last ("0123").
func looks() -> String:
	var out: String = ""
	for p: BossFight.Pillar in fight.pillars:
		out += str(p.look())
	return out


func to_dict() -> Dictionary:
	var states: Array = states_seen.keys()
	states.sort()
	var ticks: Dictionary = {}
	for k: String in attack_ticks:
		ticks[k] = attack_ticks[k]
	return {"bodies": bodies, "hp_seen": hp_seen, "states": states, "attack_ticks": ticks, "bolts": bolts_seen, "bolt_stops": bolt_stops,
		"circles": circles_seen, "stops": stops, "pillar_events": pillar_events, "refused": refused_seen, "blows": blows_seen,
		"debris_ticks": debris_ticks, "debris_on_boss": debris_on_boss, "looks": looks(), "bad": bad,
		"who": String(fight.id), "flashes": flashes_seen, "warded": warded_bodies, "crosses": crosses_seen,
		"drawn": BossSim.STATE_NAMES[fight.sim.state] if fight.sim != null else "none",
		"boss": last.describe() if last != null else "none", "hp": last.hp if last != null else -1,
		"hp_max": last.hp_max if last != null else -1, "drawn_hp_max": fight.sim.hp_max if fight.sim != null else -1, "state": BossSim.STATE_NAMES[last.state] if last != null else "none"}
