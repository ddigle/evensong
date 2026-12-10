extends "res://tests/test_net_skills.gd"
## 2-4a: the heretic kinds, day and night, the spread's shrines and everyone's colours on a session's client, in one process. Two ways:
##   - a Wire: a host's Arena stepped and sent to a NetCombat over a LinkSim (lag, loss), compared after every tick: every kind's wind-up, aim
##     and spot, a charge's run and its end, a swelling body, the bolts, spits, bottles, fires and pools; the same pictures and sounds as the
##     solo game's view of that arena
##   - the rig of tests/test_net_combat.gd (the real SessionHost and SessionClient flows): a fire the cleric puts out goes on every client, a
##     newcomer during a burn, a bolt in flight and a half-broken shrine, the clock, the creeping corruption, the colours, the host lost
## tests/test_net_dusk.gd runs real sessions.

const CombatTest := preload("res://tests/test_combat.gd")
const KindsTest := preload("res://tests/test_kinds.gd")
const TICK: float = 1.0 / 60.0
## The 2-4 plan's bound for a charging body on a client (px).
const RUN_BOUND_PX: float = 4.0
## IMPL (tests): how far the wire's angle and spot units put something from the host's (px).
const WIRE_PX: float = 0.2
## An arena's lists of what the heretics throw and leave.
const THINGS: PackedStringArray = ["bolts", "spits", "bombs", "fires", "pools"]


func run() -> Array[String]:
	_logs = arena_logs()
	_check_every_kind()
	_check_charges()
	_check_pictures_and_sounds()
	await _check_fire_put_out()
	await _check_newcomer()
	await _check_hour_and_creeping()
	await _check_colours()
	await _check_host_lost()
	return failures


# --- the wire ------------------------------------------------------------------------------------------------------

## What the heretics' things and the small shrines of one arena did since the last look, as the host's events. The host's arena logs them itself
## (Arena.logging); this stands in for it where it does not yet (arena_logs).
class FoeLog:
	extends RefCounted
	var things: Dictionary[int, RefCounted] = {}
	var shrines: Dictionary[Vector2i, int] = {}

	## Everything there now, as a newcomer's snapshot has it.
	static func snapshot(a: Arena, tick: int) -> Array[NetProtocol.ShotEvent]:
		var out: Array[NetProtocol.ShotEvent] = []
		for g: Arena.Fire in a.fires:
			out.append(NetProtocol.ground_of(g, NetProtocol.Ground.FIRE))
		for g: Arena.Fire in a.pools:
			out.append(NetProtocol.ground_of(g, NetProtocol.Ground.POOL))
		for b: BossFight.Bolt in a.bolts:
			out.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT))
		for b: BossFight.Bolt in a.spits:
			out.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.SPIT))
		for f: Arena.Flask in a.bombs:
			out.append(NetProtocol.foe_bomb_of(f))
		if a.spread != null:
			for i: int in a.spread.standing_shrines():
				if a.spread.sources[i].hp < Config.ASH_SHRINE_HP:
					out.append(NetProtocol.ash_shrine_of(a.spread.sources[i], tick))
		return out

	## After `a`'s step of tick `tick`.
	func events(a: Arena, tick: int) -> Array[NetProtocol.ShotEvent]:
		var out: Array[NetProtocol.ShotEvent] = []
		var now: Dictionary[int, RefCounted] = {}
		for list: Array in [a.fires, a.pools, a.bolts, a.spits, a.bombs]:
			for x: RefCounted in list:
				now[x.get("id")] = x
		for e: NetProtocol.ShotEvent in snapshot(a, tick):
			if e.kind != NetProtocol.ShotEvent.Kind.ASH_SHRINE:
				if not things.has(e.id):
					out.append(e)
			elif shrines.get(e.cell, Config.ASH_SHRINE_HP) != e.hp:
				shrines[e.cell] = e.hp
				out.append(e)
		for id: int in things:
			if now.has(id):
				continue
			if things[id] is BossFight.Bolt:
				out.append(NetProtocol.foe_bolt_end_of(things[id] as BossFight.Bolt, tick))
			elif things[id] is Arena.Flask:
				var f: Arena.Flask = things[id]
				out.append(NetProtocol.foe_bomb_end_of(f, tick, a.in_light(f.pos + Vector2(0.0, Config.FEET_HEIGHT / 2.0))))
			elif (things[id] as Arena.Fire).age < (things[id] as Arena.Fire).ticks:
				out.append(NetProtocol.ground_end_of(things[id] as Arena.Fire, tick))
		things = now
		return out


## Whether the host's arena logs the heretics' events itself.
static func arena_logs() -> bool:
	var a: Arena = KindsTest.kind_arena(CombatTest.open_world(Vector2i(20, 20)))
	a.logging = true
	a.add_pool(Vector2(100, 100), 20.0, 60, 30, 1)
	return not a.shot_events.is_empty()


## A host's arena on one map and a client's picture of it on a copy of that map, over a link.
class Wire:
	extends RefCounted
	var host: Arena
	var nc: NetCombat = NetCombat.new()
	var link: LinkSim
	var players: Array[Player] = []
	var tick: int = 999
	## The client's newest host time is this many ticks old (half the round trip).
	var behind: int = 0
	var log: FoeLog = null
	## Tells the host's end of a charge at once (Arena._end_charge raises attacks_started once the host's side is in).
	var _was: Dictionary[int, int] = {}

	func _init(host_data: WorldData, client_data: WorldData, lag_ms: int = 0, loss: float = 0.0, p_seed: int = 1) -> void:
		host = KindsTest.kind_arena(host_data)
		host.logging = true
		link = LinkSim.new(lag_ms, loss, p_seed)
		behind = roundi(lag_ms / 2.0 * Config.NET_TICK_RATE / 1000.0)
		nc.reset(client_data.map_id, client_data)

	func fresh() -> float:
		return float(tick - behind)

	## One host tick, its messages on their way, the due ones taken, the client's picture now. The players stand where they are (their hit
	## invulnerability cleared, so every blow lands).
	func step() -> void:
		tick += 1
		host.now = tick
		for p: Player in players:
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(), TICK)
		host.step(players)
		for p: Player in players:
			p.vitals.invuln_ticks = 0
			p.vitals.hurt_ticks = 0
		host.announce_skill_events()
		var events: Array[NetProtocol.ShotEvent] = host.shot_events.duplicate()
		host.shot_events.clear()
		if log != null:
			events.append_array(log.events(host, tick))
		var urgent: bool = host.attacks_started > 0
		for h: HereticSim in host.heretics:
			var since: int = tick - h.state_ticks if h.state == HereticSim.State.ATTACK else -1
			urgent = urgent or (h.charges() and _was.get(h.id, -1) >= 0 and _was[h.id] != since)
			_was[h.id] = since
		var now_ms: int = tick * 50 / 3
		if urgent or tick % (Config.NET_TICK_RATE / Config.NET_STATE_HZ) == 0:
			var batch: PackedByteArray = NetProtocol.encode_enemies(tick, host.map_id, host.shrine_hp_now(), host.enemy_states(tick))
			link.pass_through(func() -> void: nc.on_batch(NetProtocol.decode_enemies(batch), batch, false), now_ms)
		if not events.is_empty():
			var shots: PackedByteArray = NetProtocol.encode_shots(host.map_id, events)
			link.delay(func() -> void: nc.on_shots(NetProtocol.decode_shots(shots)), now_ms)
		link.poll(now_ms)
		nc.sample(fresh(), SessionClient.interp_delay_ticks())

	func shown(id: int) -> HereticSim:
		for h: HereticSim in nc.arena.heretics:
			if h.id == id:
				return h
		return null


## A Wire on an open dungeon floor (`walls`: rock on both sides' copies).
func wire(walls: Array[Vector2i] = [], lag_ms: int = 0, loss: float = 0.0, p_seed: int = 1) -> Wire:
	var maps: Array[WorldData] = []
	for i: int in 2:
		var d: WorldData = CombatTest.open_world(Vector2i(40, 20))
		for c: Vector2i in walls:
			CombatTest.wall(d, c)
		maps.append(d)
	var w: Wire = Wire.new(maps[0], maps[1], lag_ms, loss, p_seed)
	if not _logs:
		w.log = FoeLog.new()
	return w


## arena_logs(), asked once.
var _logs: bool = false


func _player(d: WorldData, at: Vector2, class_id: String = "paladin") -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_players.append(p)
	return p


var _players: Array[Player] = []


func cleanup() -> void:
	for p: Player in _players:
		if is_instance_valid(p) and p.get_parent() == null:
			p.free()
	_players.clear()
	super()


## The lists of things `a` and `b` (Arena.bolts, fires, ...) hold the same ones at the same places ("" = yes; else what differs).
static func same_things(a: Array, b: Array) -> String:
	var by_id: Dictionary = {}
	for x: RefCounted in b:
		by_id[x.get("id")] = x
	if a.size() != b.size():
		return "%d on the host, %d on the client" % [a.size(), b.size()]
	for x: RefCounted in a:
		var y: RefCounted = by_id.get(x.get("id"), null)
		if y == null:
			return "%s is missing" % x.get("id")
		var p: Vector2 = x.get("pos")
		var q: Vector2 = y.get("pos")
		if p.distance_to(q) > WIRE_PX or x.get("born") != y.get("born"):
			return "%s at %s, drawn at %s" % [x.get("id"), p, q]
		if x is Arena.Fire and (x.get("age") != y.get("age") or x.get("ticks") != y.get("ticks") or x.get("radius") != y.get("radius")):
			return "%s aged %s/%s, drawn %s/%s" % [x.get("id"), x.get("age"), x.get("ticks"), y.get("age"), y.get("ticks")]
	return ""


# --- every kind as the host has it ------------------------------------------------------------------------------------

## Each kind, plain and elite, fights a player standing in its reach over a link without loss: at the client's newest time, after every tick, the
## wind-up is the host's to the tick with its aim and spot and as long, a charging body is where the host has it, a killed bloated one swells
## on time; its bolts, spits, bottles, fires and pools are the host's list. Half way the heretic is killed, so a bloated one's body bursts.
func _check_every_kind() -> void:
	for kind: StringName in Config.HERETIC_KINDS:
		for elite: bool in [false, true]:
			var label: String = "%s%s" % ["elite " if elite else "", kind]
			var w: Wire = wire()
			var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(12, 10)), kind, elite)
			var hurt: HereticSim = null
			if kind == HereticSim.PRIEST:
				hurt = w.host.spawn_heretic(CombatTest.feet(Vector2i(14, 10)))
				hurt.hp = 10
			w.players = [_player(w.host.data, h.pos + Vector2(48, 20))]
			var wrong: Dictionary[String, String] = {}
			var attacks: int = 0
			var swollen: int = 0
			var things: int = 0
			for t: int in 420:
				if t == 300 and h.alive():
					w.host.hit_heretic(h, 1000, w.players[0].get_instance_id())
				w.players[0].vitals.hp = Config.PLAYER_HP_MAX
				w.step()
				var s: HereticSim = w.shown(h.id)
				if s == null:
					if w.host.heretics.has(h) and t > 2:  # its first batch
						wrong["missing"] = "t%d" % t
					continue
				if not h.alive() and (w.tick % 3 != 0 or kind == HereticSim.KNIFE):
					continue  # a death comes with the next batch (a knife's is drawn a buffer later, like its HP)
				if h.state == HereticSim.State.ATTACK:
					attacks += 1
					if s.state != HereticSim.State.ATTACK or s.state_ticks != h.state_ticks or s.facing != h.facing:
						wrong["wind-up"] = "t%d: %s %d, drawn %s %d" % [t, h.describe(), h.state_ticks, s.describe(), s.state_ticks]
					elif NetProtocol.enemy_tail(kind, h.state) == NetProtocol.ENEMY_TAIL_ANGLE and s.attack_dir.distance_to(h.attack_dir) > 0.001:
						wrong["aim"] = "t%d: %s, drawn %s" % [t, h.attack_dir, s.attack_dir]
					elif kind == HereticSim.FIREBOMB and s.attack_at.distance_to(h.attack_at) > WIRE_PX:
						wrong["spot"] = "t%d: %s, drawn %s" % [t, h.attack_at, s.attack_at]
					if s.telegraph() != h.telegraph() or s.attack_len() != h.attack_len() or s.charging() != h.charging():
						wrong["length"] = "t%d" % t
					if h.charging() and s.pos.distance_to(h.pos) > WIRE_PX:
						wrong["run"] = "t%d: %s, drawn %s" % [t, h.pos, s.pos]
				elif s.state == HereticSim.State.ATTACK:
					wrong["over"] = "t%d: %s, still drawn %d ticks in" % [t, h.describe(), s.state_ticks]
				if kind == HereticSim.BLOATED and not h.alive():
					swollen += 1 if h.burst_in > 0 else 0
					if s.alive() or s.burst_in != h.burst_in or not is_equal_approx(s.swell(), h.swell()):
						wrong["swell"] = "t%d: %d, drawn %d" % [t, h.burst_in, s.burst_in]
				if s.kind != kind or s.elite != elite or s.max_hp() != h.max_hp():
					wrong["kind"] = s.describe()
				if hurt != null and w.shown(hurt.id) != null and w.shown(hurt.id).shielded() != hurt.shielded() and w.tick % 3 == 0:
					wrong["shield"] = "t%d" % t
				for list: String in THINGS:
					var there: Array = w.host.get(list)
					var drawn: Array = w.nc.arena.get(list)
					var off: String = same_things(there, drawn)
					things += there.size()
					if not off.is_empty():
						wrong[list] = "t%d: %s" % [t, off]
				if w.host.data.pools.size() != w.nc.data.pools.size():
					wrong["data.pools"] = "t%d" % t
			w.link.clear()
			check(attacks > 0 and wrong.is_empty(), "%s: drawn as the host has it, every tick (%d of its attacks) %s" % [label, attacks, wrong])
			if kind == HereticSim.BLOATED:
				check(swollen > 0 or elite or w.host.stat("bodies_burst") > 0, "%s: its body burst (%d)" % [label, swollen])
			if kind in [HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.ROOT, HereticSim.BLOATED]:
				check(things > 0, "%s: its things were there to compare (%d)" % [label, things])


# --- a charge's run ---------------------------------------------------------------------------------------------------

## A flagellant's and a hound's charge, plain and elite, on a link with 100 ms of round trip, without loss and with 5 %: ended by its range, by
## a wall, by the light and by the player it hits. While it runs the body is drawn within RUN_BOUND_PX of where the host had it at the client's
## newest time; from the crouch until the drawing time has caught up with its end it never steps back.
func _check_charges() -> void:
	for loss: float in [0.0, 5.0]:
		for how: String in ["range", "wall", "light", "hit"]:
			var r: Runs = Runs.new()
			for kind: StringName in [HereticSim.FLAGELLANT, HereticSim.HOUND]:
				for s: int in (3 if loss == 0.0 else 12):
					_charge(r, kind, s % 2 == 1, how, loss, s)
			var what: String = "a charge ended by %s, %d %% lost" % [how, loss]
			note("%s: %d runs, at most %.2f px off (%s), %d of %d ticks past %.0f px; %.2f px past its end, %.2f px back in a tick" % [what, r.runs,
				r.worst, r.where, r.past, r.ticks, RUN_BOUND_PX, r.over, r.back])
			check(r.runs > 0 and r.worst <= RUN_BOUND_PX, "%s: the running body within %.0f px of the host's (%.2f)" % [what, RUN_BOUND_PX, r.worst])
			check(r.back <= NetCombat.FoeSlip.PX_PER_TICK, "%s: no step back (%.2f px)" % [what, r.back])


## What was measured of some charges.
class Runs:
	extends RefCounted
	var runs: int = 0
	## Ticks compared while a body ran, those past the bound, the farthest it was off and where that was.
	var ticks: int = 0
	var past: int = 0
	var worst: float = 0.0
	var where: String = ""
	## The farthest the drawn body stood past the run's last place, and the farthest it went back along its run in one tick.
	var over: float = 0.0
	var back: float = 0.0


## The charges of one heretic in 400 ticks into `r`.
func _charge(r: Runs, kind: StringName, elite: bool, how: String, loss: float, p_seed: int) -> void:
	var walls: Array[Vector2i] = []
	if how == "wall":
		for y: int in range(2, 18):
			walls.append(Vector2i(15, y))
	var w: Wire = wire(walls, 100, loss, 100 + p_seed)
	if how == "light":
		for a: Arena in [w.host, w.nc.arena]:
			a.safe = SafeZone.new(CombatTest.feet(Vector2i(22, 10)), 90.0)
	var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(10, 10)), kind, elite)
	var reach: float = HereticSim.kind_num(kind, "charge_range_px") * 0.8
	var p: Player = _player(w.host.data, h.pos + Vector2(reach, 3.0 * p_seed - 10.0))
	w.players = [p]
	# The host's place by tick, and its aim on the ticks it ran.
	var at: Dictionary[int, Vector2] = {}
	var ran: Dictionary[int, Vector2] = {}
	var last: Vector2 = Vector2.INF
	var dir: Vector2 = Vector2.ZERO
	var end: Vector2 = Vector2.INF
	var until: int = -1
	for t: int in 400:
		p.vitals.hp = Config.PLAYER_HP_MAX
		if w.tick > until:
			end = Vector2.INF
		var was_running: bool = h.charging()
		if h.state == HereticSim.State.ATTACK and h.state_ticks == h.telegraph() - 1:
			if how == "hit":
				p.teleport(h.pos + h.attack_dir * reach * 0.6)
			elif how != "wall" or kind == HereticSim.HOUND:
				p.teleport(h.pos + h.attack_dir.orthogonal() * 60.0)  # out of its way
		var before: int = w.host.stat("charge_hits")
		w.step()
		var running: bool = h.charging() or (was_running and h.pos != at.get(w.tick - 1, h.pos))
		at[w.tick] = h.pos
		if running:
			ran[w.tick] = h.attack_dir if h.charging() else ran.get(w.tick - 1, h.attack_dir)
			until = w.tick + w.behind + ceili(SessionClient.interp_delay_ticks())
			r.runs += 0 if was_running else 1
		if how == "hit" and w.host.stat("charge_hits") > before:
			p.teleport(h.pos + Vector2(reach, 0))
		var s: HereticSim = w.shown(h.id)
		if s == null:
			continue
		var fresh: int = roundi(w.fresh())
		if ran.has(fresh):
			dir = ran[fresh]
			var off: float = s.pos.distance_to(at[fresh])
			if off > r.worst:
				r.worst = off
				r.where = "%s%s seed %d t%d" % ["elite " if elite else "", kind, p_seed, t]
			r.ticks += 1
			r.past += 1 if off > RUN_BOUND_PX else 0
			end = at[fresh]
		elif end != Vector2.INF and w.tick <= until:
			r.over = maxf(r.over, (s.pos - end).dot(dir))
		if last != Vector2.INF and dir != Vector2.ZERO and w.tick <= until:
			r.back = maxf(r.back, (last - s.pos).dot(dir))
		last = s.pos
	w.link.clear()


# --- the same pictures and sounds as alone --------------------------------------------------------------------------------

## A view of one fight: what it showed tick by tick and the sounds it played.
class Seen:
	extends RefCounted
	var things: PackedStringArray = []
	var attacks: PackedStringArray = []
	var sounds: Dictionary[StringName, int] = {}


## The same fight of each kind (an elite) drawn by the solo game's view of its arena and by a client's view of its mirror, which syncs twice a tick
## (a client draws every frame): the same bolts, spits, bottles, splashes and bursts at the same places every tick, the same pose while it
## attacks, and the same sounds as often. Both picture sets.
func _check_pictures_and_sounds() -> void:
	var was: bool = ArtStyle.fable
	for fable: bool in [false, true]:
		ArtStyle.fable = fable
		for kind: StringName in Config.HERETIC_KINDS:
			var alone: Seen = _watch(kind, false)
			var client: Seen = _watch(kind, true)
			var label: String = "%s, %s set" % [kind, "new" if fable else "old"]
			var differ: int = -1
			for t: int in alone.things.size():
				if differ < 0 and (alone.things[t] != client.things[t]
						or (not alone.attacks[t].is_empty() and not client.attacks[t].is_empty() and alone.attacks[t] != client.attacks[t])):
					differ = t
			check(differ < 0, "%s: a client sees what a solo player sees (tick %d: %s | %s; %s | %s)" % [label, differ, alone.things[differ],
				client.things[differ], alone.attacks[differ], client.attacks[differ]])
			check(not alone.sounds.is_empty() and alone.sounds == client.sounds, "%s: and hears it (%s, a client %s)" % [label, alone.sounds,
				client.sounds])
	ArtStyle.fable = was


func _watch(kind: StringName, as_client: bool) -> Seen:
	var out: Seen = Seen.new()
	var w: Wire = wire()
	var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(12, 10)), kind, true)
	if kind == HereticSim.PRIEST:
		w.host.spawn_heretic(CombatTest.feet(Vector2i(14, 10))).hp = 10
	var p: Player = _player(w.host.data, h.pos + Vector2(48, 20))
	w.players = [p]
	w.step()
	w.step()
	w.step()  # the first batch
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(w.nc.arena if as_client else w.host, entities)
	for t: int in 420:
		if t == 300 and h.alive():
			w.host.hit_heretic(h, 1000, p.get_instance_id())
		p.vitals.hp = Config.PLAYER_HP_MAX
		if as_client:
			w.nc.sample(w.fresh() + 0.5, SessionClient.interp_delay_ticks())
			view.sync(w.players)
		w.step()
		if not as_client:
			w.host.now = 0  # the solo game's arena has no clock of its own
		view.sync(w.players)
		w.host.now = w.tick
		out.things.append(_things_shown(view))
		var body: Heretic = view.heretics.get(h.id, null)
		var attacking: bool = false
		for x: HereticSim in view.arena.heretics:
			attacking = attacking or x.id == h.id and x.state == HereticSim.State.ATTACK
		if body != null and attacking:
			out.attacks.append("%s %s" % [body.body.region_rect, body.rig.scale])
		elif body != null and ArtStyle.fable and body.fable_anim == "attack":
			out.attacks.append("lands %d" % body.fable_column)  # a hound; it turns as every walking body does on a client, a moment later
		else:
			out.attacks.append("")
	out.sounds = sfx.played.duplicate()
	sfx.played.clear()
	w.link.clear()
	view.clear()
	for n: Node in [sfx, root]:
		_owned_nodes.erase(n)
		n.get_parent().remove_child(n)
		n.free()
	return out


static func _things_shown(view: CombatView) -> String:
	var out: PackedStringArray = []
	for nodes: Dictionary[int, Node2D] in [view.kinds_view.bolts, view.kinds_view.spits, view.kinds_view.bombs, view.bursts]:
		var ids: Array[int] = nodes.keys()
		ids.sort()
		for id: int in ids:
			out.append("%s@%s" % [nodes[id].name, nodes[id].position])
	out.append("splashes %d" % view.kinds_view.splashes.size())
	return " ".join(out)


# --- the rig: the real host and clients ------------------------------------------------------------------------------------

## What the heretics' things did on each of the host's arenas, while those do not log it themselves (FoeLog).
var _foe_logs: Dictionary[int, FoeLog] = {}


func _tick(r: Rig, n: int = 1) -> void:
	for i: int in n:
		super(r, 1)
		if _logs:
			continue
		for map: int in r.host.arenas:
			var a: Arena = r.host.arenas[map]
			var known: FoeLog = _foe_logs.get_or_add(a.get_instance_id(), FoeLog.new())
			_send_foe_events(r, map, known.events(a, r.s.tick), r.clients)


func _send_foe_events(r: Rig, map: int, events: Array[NetProtocol.ShotEvent], to: Array[Client]) -> void:
	if events.is_empty():
		return
	var payload: PackedByteArray = NetProtocol.encode_shots(map, events)
	for c: Client in to:
		if not c.s.active or hm(r, c) == null or hm(r, c).map_id != map:
			continue
		if r.delay == 0:
			_deliver(c, "shots", payload)
		else:
			r.down.append([r.s.tick + r.delay, c.peer, "shots", payload])


## _join, with the snapshot of the heretics' things (SessionHost.send_combat_snapshot) while the host does not send it.
func _join_kinds(r: Rig, peer: int, class_id: String, at: Vector2) -> Client:
	var c: Client = _join(r, peer, class_id, at, false)
	if not _logs:
		_send_foe_events(r, Config.MAP_SURFACE, FoeLog.snapshot(r.host.arenas[Config.MAP_SURFACE], r.s.tick), [c] as Array[Client])
	return c


## The rig's host with its surface arena's kinds on and, with rig_spread, its small shrines (done here while the host does neither itself).
func _kinds_rig(host_class: String = PALADIN) -> Rig:
	var r: Rig = _rig(host_class)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	a.kinds_on = true
	if rig_spread and a.spread == null:
		WorldRules.place_spread(r.surface, SEED, null)
		a.spread = WorldRules.make_spread(r.surface.data, r.dungeon.data, false)
	return r


## Client `c`'s picture at the rig's time.
static func seen_now(r: Rig, c: Client) -> Arena:
	c.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena


## A firebomb's fire burns on the host and on two clients; one, the cleric, puts it out with her holy burst: it goes on every machine, with the
## steam ring at once.
func _check_fire_put_out() -> void:
	var r: Rig = _kinds_rig()
	r.delay = 3
	await await_frames(1)
	var f: Vector2 = spot(r)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var cleric: Client = _join(r, 101, CLERIC, f)
	var archer: Client = _join(r, 102, ARCHER, f + Vector2(-20, 40))
	r.s.local.player.teleport(f + Vector2(0, 80))
	var h: HereticSim = a.spawn_heretic(f + Vector2(-72, 0), HereticSim.FIREBOMB)
	var t: int = tick_until(r, func() -> bool: return not a.fires.is_empty(), 300)
	if not check(t < 300, "a firebomb set the ground on fire (%s, %s)" % [h.describe(), a.stats]):
		_free_rig(r)
		return
	a.stun_heretic(h, 100000)
	_tick(r, r.delay)
	var lit: int = 0
	for c: Client in [cleric, archer]:
		lit += seen_now(r, c).fires.size()
	check_eq(lit, 2, "it burns on both clients")
	var at: Vector2 = a.fires[0].pos
	var doused: int = -1
	var gone: Dictionary[int, int] = {}
	var rings: Dictionary[int, bool] = {}
	for i: int in 180:
		if i % 20 == 0 and doused < 0:
			cleric.action = key_at(Skills.slot_of(CLERIC, Skills.HOLY_BURST), at)
		_tick(r)
		if doused < 0 and a.stat("fires_doused") > 0:
			doused = r.s.tick
		for c: Client in r.clients:
			var seen: Arena = seen_now(r, c)
			if seen.fires.is_empty() and not gone.has(c.peer):
				gone[c.peer] = r.s.tick
			for b: Arena.Burst in seen.bursts:
				if b.kind == Arena.BurstKind.FIRE_OUT and gone.get(c.peer, -1) == r.s.tick:
					rings[c.peer] = true
		if doused >= 0 and r.s.tick > doused + 10:
			break
	check(doused >= 0 and gone == {101: doused + r.delay, 102: doused + r.delay}, "she put it out (tick %d): gone on every client as the word comes (%s)" % [
		doused, gone])
	check_eq(rings.size(), 2, "with its ring the same moment")
	_free_rig(r)


## A newcomer while the ground burns, a bolt flies and a small shrine stands half broken sees all three as the host has them, and hears of none.
func _check_newcomer() -> void:
	rig_spread = true
	var r: Rig = _kinds_rig()
	rig_spread = false
	await await_frames(1)
	var f: Vector2 = spot(r)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var shrine: int = a.spread.standing_shrines()[0]
	a.damage_ash_shrine(shrine, Config.ASH_SHRINE_HP / 2)
	var cell: Vector2i = a.spread.sources[shrine].rect.position
	r.s.local.player.teleport(f)
	a.spawn_heretic(f + Vector2(-72, 10), HereticSim.FIREBOMB)
	a.spawn_heretic(f + Vector2(90, 0), HereticSim.CROSSBOW)
	var t: int = tick_until(r, func() -> bool:
		r.s.local.player.vitals.hp = Config.PLAYER_HP_MAX
		return not a.fires.is_empty() and not a.bolts.is_empty() and a.bolts[0].left > 30, 900)
	check(t < 900, "a fire and a bolt at once on the host (%s)" % [a.stats])
	r.s.local.player.teleport(f + Vector2(0, 90))
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	var late: Client = _join_kinds(r, 103, CLERIC, r.surface.data.altar_center_px() + Vector2(0, 40))
	var seen: Arena = seen_now(r, late)
	for list: String in THINGS:
		var there: Array = a.get(list)
		var drawn: Array = seen.get(list)
		check_eq(same_things(there, drawn), "", "the newcomer's %s (%d)" % [list, there.size()])
	check(not a.fires.is_empty() and not a.bolts.is_empty(), "both were still there (%d fires, %d bolts)" % [a.fires.size(), a.bolts.size()])
	var src: CorruptionSpread.Source = null
	for x: CorruptionSpread.Source in (seen.spread.sources if seen.spread != null else [] as Array[CorruptionSpread.Source]):
		src = x if x.rect.position == cell else src
	check(src != null and src.hp == Config.ASH_SHRINE_HP / 2 and src.flash == 0, "and the shrine half broken, not flashing (%s)" % [
		src.describe() if src != null else "none"])
	late.s.client.combat_view.sync([] as Array[Player])
	check(late.s.client.combat_view.ash_bars.has(cell), "its HP bar shows")
	for i: int in HereticKindsView.LATE_TICKS + 5:  # past it everything there is old
		_tick(r)
	var again: Client = _join_kinds(r, 104, ARCHER, r.surface.data.altar_center_px() + Vector2(20, 40))
	sfx.played.clear()
	seen_now(r, again)
	again.s.client.combat_view.sync([] as Array[Player])
	check(not a.fires.is_empty() and sfx.played.is_empty(), "a later one hears nothing of what was there before (%s)" % [sfx.played])
	# Hit again while they watch: the flash and the HP; broken, it stands no more.
	a.damage_ash_shrine(shrine, 5)
	_tick(r)
	seen = seen_now(r, late)
	check(src != null and src.hp == Config.ASH_SHRINE_HP / 2 - 5 and src.flash > 0, "a hit on it: %s, flash %d" % [src.describe(), src.flash])
	for e: EditLog.WorldEdit in a.damage_ash_shrine(shrine, Config.ASH_SHRINE_HP):
		r.host.apply_world_edit(e, Config.MAP_SURFACE)
	_tick(r)
	seen = seen_now(r, late)
	check(not seen.spread.standing(src), "broken on the host, broken here")
	check_eq(late.surface.data.content_hash(), r.surface.data.content_hash(), "the same world")
	_owned_nodes.erase(sfx)
	sfx.played.clear()
	sfx.get_parent().remove_child(sfx)
	sfx.free()
	_free_rig(r)


## The hour runs on a client from the host's world message by the host's time (3 ticks late here), stands still when the host's is pinned; the
## tiles the corruption takes shimmer on the client and are told once, together.
func _check_hour_and_creeping() -> void:
	rig_spread = true
	var r: Rig = _kinds_rig()
	rig_spread = false
	r.delay = 3
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var c: Client = _join(r, 101, ARCHER, spot(r))
	c.s.day = DayClock.new()
	var host_day: DayClock = DayClock.new()
	host_day.set_ticks(DayClock.cycle() - 20)  # over midnight's wrap
	var msg: PackedByteArray = NetProtocol.encode_world(r.surface.data.collection, r.surface.data.progress, r.s.tick, host_day)
	r.down.append([r.s.tick + r.delay, c.peer, "tally", msg])
	for i: int in 60:
		_tick(r)
		if not r.s.day == host_day:
			host_day.step()
	var off: int = posmod(host_day.ticks - c.s.day.ticks, DayClock.cycle())
	check(off <= r.delay + 1 and not c.s.day.pinned, "60 ticks on, the client's hour is the host's %d ticks ago (%d, %d)" % [off, c.s.day.ticks,
		host_day.ticks])
	host_day.pin("night")
	c.s.client.on_tally(NetProtocol.encode_world(r.surface.data.collection, r.surface.data.progress, r.s.tick, host_day))
	_tick(r, 5)
	check(c.s.day.pinned and c.s.day.ticks == host_day.ticks and c.s.day.phase() == DayClock.Phase.NIGHT, "a pinned one stands still")
	var told: Array[Array] = []
	c.s.spread_crept.connect(func(cells: Array[Vector2i]) -> void: told.append(cells))
	var edits: Array[EditLog.WorldEdit] = a.spread.spread_now()
	var newest: Array[Vector2i] = a.spread.newest.duplicate()
	for e: EditLog.WorldEdit in edits:
		r.host.apply_world_edit(e, Config.MAP_SURFACE, true)
	_tick(r, r.delay + 2)
	check(newest.size() >= 2 and told.size() == 1 and told[0] == newest, "the tiles it took are told once, together (%s of %s)" % [told, newest])
	check_eq(c.surface.purify_view.creeps.size(), newest.size(), "and shimmer")
	check_eq(c.surface.data.content_hash(), r.surface.data.content_hash(), "the same world")
	_free_rig(r)


## Everyone's colours on every screen: a client sends its own before its hello; the host's player, the members there and a newcomer show them.
func _check_colours() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	var looks: Dictionary[int, int] = {101: NetProtocol.look_code(1, 2), 102: NetProtocol.look_code(3, 0)}
	for peer: int in looks:
		var sender: CaptureSession = CaptureSession.new()
		sender.options = CliOptions.new()
		sender.options.hair = NetProtocol.look_hair(looks[peer])
		sender.options.outfit = NetProtocol.look_outfit(looks[peer])
		sender.options.class_id = ARCHER
		sender.role = NetSession.Role.CLIENT
		sender.client = SessionClient.new(sender)
		sender.client.on_opened()
		var sent: Array[Array] = sender.take_for(1)
		var order: PackedStringArray = []
		for msg: Array in sent:
			order.append(str(msg[1]))
		check_eq(order, PackedStringArray(["style", "hello"]), "its colours go before its hello")
		var style: PackedByteArray = sent[0][2]
		r.host.on_style(peer, style)
		sender.free()
		_join(r, peer, ARCHER)
	_tick(r, 2)
	var sessions: Array[CaptureSession] = [r.s, r.clients[0].s, r.clients[1].s]
	for s: CaptureSession in sessions:
		var worn: Dictionary[int, int] = {}
		for peer: int in looks:
			var slot: int = member_of_peer(r, peer).slot
			var shown: Character = s.members[slot].player.character
			worn[peer] = NetProtocol.look_code(shown.hair_color, shown.outfit_color)
		check_eq(worn, looks, "%s shows both clients' colours" % s.name)
	_free_rig(r)


## A client that lost its host plays on alone (Main._go_offline_combat): the hour goes on from where it was, the corruption from the small shrines
## as hurt as last heard, in the surface arena too.
func _check_host_lost() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn("archer")
	var p: Player = main.player
	p.local_input = false
	p.died.disconnect(main._on_died.bind(p))
	p.respawn_due.disconnect(main._on_respawn_due.bind(p))
	p.hurt.disconnect(main._on_hurt.bind(p))
	var hurt: CorruptionSpread.Source = main.spread.sources[main.spread.standing_shrines()[0]]
	var host_spread: CorruptionSpread = main.spread
	# What a session leaves: no arenas, no spread, the clock as the host's word had it, the shrines' HP.
	for map: int in main.combat_views:
		main.combat_views[map].clear()
	main.arenas.clear()
	main.spread = null
	main.day_clock.set_ticks(Config.DAY_TICKS - 3)
	main.net.client = SessionClient.new(main.net)
	main.net.client.ash_hp = {hurt.rect.position: 25}
	main._go_offline_combat()
	check(main.spread != null and main.spread != host_spread and main.spread.sources.size() == host_spread.sources.size()
		and main.arenas[Config.MAP_SURFACE].spread == main.spread, "the corruption goes on here, and the arena hits its shrines")
	var hps: Array[int] = []
	for i: int in main.spread.standing_shrines():
		hps.append(main.spread.sources[i].hp)
	hps.sort()
	check(hps.size() >= 2 and hps[0] == 25 and hps[1] == Config.ASH_SHRINE_HP, "the hurt shrine is as hurt as it was (%s)" % [hps])
	var at: int = main.spread.clock
	for i: int in 5:
		main.step_day()
		main.step_spread()
	check(main.day_clock.night() and main.day_clock.ticks == Config.DAY_TICKS + 2 and main.spread.clock == at + 5, "the hour and the spread run on (%s)" %
		main.day_clock.describe())
	main.net.client = null
