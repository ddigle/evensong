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
	_check_every_kind()
	_check_charges()
	_check_pictures_and_sounds()
	_check_struck_from()
	_check_mouths()
	await _check_fire_put_out()
	await _check_newcomer()
	await _check_kept_shrine()
	await _check_kept_altar()
	await _check_wounded_comes_in()
	await _check_hour_and_creeping()
	await _check_colours()
	await _check_host_lost()
	return failures


# --- the wire ------------------------------------------------------------------------------------------------------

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
	## Batches of the host's no guest would take.
	var refused: int = 0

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
		var now_ms: int = tick * 50 / 3
		if host.attacks_started > 0 or tick % (Config.NET_TICK_RATE / Config.NET_STATE_HZ) == 0:
			var batch: PackedByteArray = NetProtocol.encode_enemies(tick, host.map_id, host.shrine_hp_now(), host.enemy_states(tick))
			refused += int(not NetProtocol.decode_enemies(batch).ok)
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


## perf [10]: the client's sims are filled again in place each frame (NetCombat.sample's `reuse`): each must hold, field by field, what a new
## sample of its track gives now ("" = all the same; else the first that differs). Creatures as drawn with no rope (no players' positions).
static func reuse_wrong(nc: NetCombat) -> String:
	for h: HereticSim in nc.arena.heretics:
		var off: String = fields_differ(h, NetCombat.sample_foe(nc.foes[h.id], nc._t_draw, nc._t_fresh, nc.arena))
		if not off.is_empty():
			return "heretic %d %s: %s" % [h.id, h.kind, off]
	if nc.arena.herd != null:
		for c: CreatureSim in nc.arena.herd.list:
			var fresh: CreatureSim = NetCombat.sample_creature(nc.creatures[c.id], nc._t_draw, {})
			if fresh != null and nc._refused_until.get(c.id, -1.0) > nc._t_fresh:
				fresh.refused_ticks = 1
			if fresh != null and c.held():
				fresh.hold_ticks = c.hold_ticks
				fresh.held_from = c.held_from  # the rope's end is the players' as drawn, not passed here
			var off_c: String = fields_differ(c, fresh)
			if not off_c.is_empty():
				return "creature %d %s: %s" % [c.id, c.kind, off_c]
	return ""


## perf [10]: the first script field whose value differs between `a` and `b` ("" = none).
static func fields_differ(a: Object, b: Object) -> String:
	if b == null:
		return "no new sample"
	for prop: Dictionary in a.get_property_list():
		var usage: int = prop["usage"]
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var name: StringName = prop["name"]
		var va: Variant = a.get(name)
		var vb: Variant = b.get(name)
		if typeof(va) != typeof(vb) or (typeof(va) != TYPE_OBJECT and va != vb):
			return "%s %s, new %s" % [name, str(va), str(vb)]
	return ""


## A Wire on an open dungeon floor (`walls`: rock on both sides' copies).
func wire(walls: Array[Vector2i] = [], lag_ms: int = 0, loss: float = 0.0, p_seed: int = 1) -> Wire:
	var maps: Array[WorldData] = []
	for i: int in 2:
		var d: WorldData = CombatTest.open_world(Vector2i(40, 20))
		for c: Vector2i in walls:
			CombatTest.wall(d, c)
		maps.append(d)
	return Wire.new(maps[0], maps[1], lag_ms, loss, p_seed)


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


# --- who struck -------------------------------------------------------------------------------------------------------

## A client is not told who struck a player: from what it draws it tells the side of a knife, a leap, a charge and a bolt, as the host has them, late or not; two at
## once from either side, fire under his feet and what is long over: nothing, and so his picture says no side.
func _check_struck_from() -> void:
	for lag: int in [0, 200]:
		for kind: StringName in [HereticSim.KNIFE, HereticSim.HOUND, HereticSim.FLAGELLANT, HereticSim.CROSSBOW]:
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var w: Wire = wire([], lag)
				var p: Player = _player(w.host.data, CombatTest.feet(Vector2i(14, 12)))
				w.players = [p]
				var h: HereticSim = w.host.spawn_heretic(p.sim_position + Vector2(side) * (20.0 if kind == HereticSim.KNIFE else 60.0), kind)
				var what: String = "a %s from %s, %d ms" % [kind, side, lag]
				var dirs: Array[Vector2] = []
				if check(_until_struck(w, p, h, dirs), "%s: strikes" % what):
					var truly: Vector2i = Feel.side_of(p.sim_position - dirs[0] * Config.TILE, p.sim_position)  # a hound comes round
					check(kind == HereticSim.HOUND or truly == side, "setup: from there (%s)" % truly)
					check_eq(Feel.side_of(w.nc.struck_from(p.sim_position), p.sim_position), truly, "%s: told" % what)
					check_eq(w.nc.struck_how(p.sim_position), Element.Hit.SHOT if kind == HereticSim.CROSSBOW else Element.Hit.BLOW, "%s: and how it came" % what)
					for t: int in 30:
						w.host.heretics.clear()
						w.step()
					check_eq(w.nc.struck_from(p.sim_position), Vector2.INF, "%s: half a second later nobody" % what)
					check_eq(w.nc.struck_how(p.sim_position), Element.Hit.NONE, "%s: nor anyhow" % what)
	var two: Wire = wire()
	var q: Player = _player(two.host.data, CombatTest.feet(Vector2i(14, 12)))
	two.players = [q]
	for off: float in [-20.0, 20.0]:
		two.host.spawn_heretic(q.sim_position + Vector2(off, 0), HereticSim.KNIFE)
	check(_until_struck(two, q) and two.nc.struck_from(q.sim_position) == Vector2.INF, "two knives, either side of him: no side")
	check_eq(two.nc.struck_how(q.sim_position), Element.Hit.BLOW, "and blows both")
	two.nc.stopped_at_player(_stop_at(two.nc, q), Vector2.RIGHT)
	check_eq(two.nc.struck_how(q.sim_position), Element.Hit.NONE, "a bolt with them: one way or the other, not told")
	var burnt: Wire = wire()
	var b: Player = _player(burnt.host.data, CombatTest.feet(Vector2i(14, 12)))
	burnt.players = [b]
	burnt.host.spawn_heretic(b.sim_position + Vector2(20, 0), HereticSim.KNIFE).stun_ticks = 600
	burnt.host._lay_fire(b.sim_position, 4)
	check(_until_struck(burnt, b) and burnt.nc.struck_from(b.sim_position) == Vector2.INF, "fire under him, a dazed knife beside: no side")
	check_eq(burnt.nc.struck_how(b.sim_position), Element.Hit.NONE, "nor anyhow")
	_check_quelled()


## A third dungeon's weapon takes its part of two fires (Arena._quell), a heretic's and the demon's: a guest sees the one go and the other burn low for as long as it does.
func _check_quelled() -> void:
	var w: Wire = wire()
	var p: Player = _player(w.host.data, CombatTest.feet(Vector2i(14, 12)))
	w.players = [p]
	w.step()  # the host's clock
	w.host._lay_fire(p.sim_position + Vector2(40, 0), 0)
	w.host._lay_fire(p.sim_position + Vector2(50, 0), 0, 480, 22.0, 30, true)
	for i: int in 30:
		w.step()
	check_eq(w.nc.arena.fires.size(), 2, "setup: both burn on his screen")
	w.host._quell(p)
	w.host._quell(p)
	for i: int in 3:
		w.step()
	var left: Array[Arena.Fire] = w.nc.arena.fires
	check(left.size() == 1 and left[0].quelled and w.host.fires.size() == 1 and left[0].ticks == w.host.fires[0].ticks, "one is out, the other low and for as long as at the host's")
	check(w.nc.arena.bursts.filter(func(one: Arena.Burst) -> bool: return one.kind == Arena.BurstKind.FIRE_OUT).size() == 2, "and both are seen struck")
	while not w.host.fires.is_empty():
		w.step()
	for i: int in w.behind + 3:
		w.step()
	check(w.nc.arena.fires.is_empty(), "gone with the host's")


## A bolt that stops in the middle of `p` just now.
func _stop_at(nc: NetCombat, p: Player) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.tick = roundi(nc._t_fresh)
	e.pos = Combat.body_point(p.sim_position)
	return e


## Until `p` lost HP and the client has the host's next word after it. `dirs` takes the way `h` struck.
func _until_struck(w: Wire, p: Player, h: HereticSim = null, dirs: Array[Vector2] = []) -> bool:
	for t: int in 400:
		w.step()
		if p.vitals.hp < Config.PLAYER_HP_MAX:
			if h != null:
				dirs.append(h.attack_dir)
			for late: int in w.behind + 3:
				w.step()
			return true
	return false


# --- a root's mouth, each on his own screen ---------------------------------------------------------------------------

## Gulp: a guest is told nothing of who spoiled what, yet wherever he sees a root's mouth full he has not struck it too early at the host's, on any tick of its telegraph, by
## hand or from afar, near the host or not (but for the three ticks till the next state tells how far his blow is handled); of a friend's early blow he sees nothing,
## and from behind he spoils nothing. One that is swallowed shuts at once on his screen, and bursts then, once.
func _check_mouths() -> void:
	const ME: int = 1
	var gulped: int = 0
	var spoilt: int = 0
	for lag_ms: int in [0, 100] as Array[int]:
		for item: StringName in [&"sword", &"bow"] as Array[StringName]:
			for whose: String in ["his", "a friend's", "from behind, his"] as Array[String]:
				var friend: bool = whose == "a friend's"
				for k: int in [3, 14, 18, 19, 20, 21, 22, 24, 25, 26, 27, 28, 30, 37] as Array[int]:
					var said: String = "%s %s at tick %d of it, %d ms" % [whose, item, k, lag_ms]
					var w: Wire = wire([], lag_ms)
					var h: HereticSim = w.host.spawn_heretic(Vector2(200, 160), HereticSim.ROOT)
					var far: float = 16.0 if item == &"sword" else 48.0
					var me: Player = _player(w.host.data, h.pos + Vector2(far, 0), "paladin" if item == &"sword" else "archer")
					w.players = [me]
					if whose.begins_with("from behind"):
						w.players.append(_player(w.host.data, h.pos - Vector2(10, 0), "miner"))  # whom it aims at
					w.nc.local_slot = ME
					w.nc.bodies[ME] = -1 if friend else me.get_instance_id()
					w.host.slots[me.get_instance_id()] = ME + int(friend)
					while not (h.telegraphing() and h.state_ticks == k):
						w.step()
					w.host.player_attack(me, item, Combat.aim_code(Vector2.LEFT), w.players, ME + int(friend))
					var o: NetCombat.OwnBlow = NetCombat.OwnBlow.by_hand(me.sim_position, Vector2.LEFT, Combat.attack_for(item)) if item == &"sword" and not friend else null
					var came: int = w.tick + 1
					var had: Dictionary[int, bool] = {}
					var wrong: PackedStringArray = []
					var bursts: Dictionary[int, bool] = {}
					var since: int = w.tick - k
					var shut_at: int = -1
					var seen_shut: int = -1
					var burst_at: int = -1
					for t: int in 60:
						w.step()
						if o != null and w.tick % (Config.NET_TICK_RATE / Config.NET_STATE_HZ) == 0:  # with the state that says how far his frames are handled
							w.link.pass_through(w.nc.struck_by_hand.bind(o, came), w.tick * 50 / 3)
							o = null
						had[w.tick] = h.spoiled.has(me.get_instance_id())
						if h.gulped and shut_at < 0:
							shut_at = w.tick
						for b: Arena.Burst in w.nc.arena.bursts:
							if b.kind == Arena.BurstKind.GULP:
								bursts[b.id] = b.owner_id == me.get_instance_id()
								burst_at = floori(w.fresh()) if burst_at < 0 else burst_at
						var s: HereticSim = w.shown(h.id)
						var then: int = floori(w.fresh())
						if s == null or then < came:
							continue
						if then >= came + Config.NET_TICK_RATE / Config.NET_STATE_HZ and then - since < h.telegraph() and Gulp.full(s) and s.spoiled.has(me.get_instance_id()) != (had[then] and not friend):
							wrong.append("%d: seen %s" % [then - since, "half open" if s.spoiled.has(me.get_instance_id()) else "full"])
						if s.state == HereticSim.State.ATTACK and s.state_ticks >= h.telegraph() + Gulp.SHUTS and seen_shut < 0:
							seen_shut = then
					check(wrong.is_empty(), "%s: its mouth is seen as the host has it for him (%s)" % [said, ", ".join(wrong)])
					check_eq(bursts.values(), [not friend] if shut_at >= 0 else [], "%s: it bursts once where it is swallowed, and is his who did it" % said)
					check(seen_shut - shut_at in [0, 1, 2] if shut_at >= 0 else seen_shut < 0 or seen_shut - since >= h.telegraph() + Gulp.SHUTS, "%s: its mouth shuts as it swallows (%d, seen %d)" % [said, shut_at, seen_shut])
					check(burst_at < 0 or burst_at - shut_at in [0, 1, 2], "%s: and bursts as it shuts (%d, seen %d)" % [said, shut_at, burst_at])
					check(shut_at < 0 and not had.values().has(true) or not whose.begins_with("from behind"), "%s: nothing comes of it" % said)
					gulped += int(shut_at >= 0)
					spoilt += int(had.values().has(true))
	check(gulped >= 20 and spoilt >= 20, "both were seen often (%d swallowed, %d too early)" % [gulped, spoilt])


# --- every kind as the host has it ------------------------------------------------------------------------------------

## Each kind, plain, elite and a named elite (HereticSim.trick; the root sinks, the flagellant swears at half its HP, the priest has a fallen one to raise),
## fights a player standing in its reach over a link without loss: at the client's newest time, after every tick, the
## wind-up is the host's to the tick with its aim and spot and as long, a charging body is where the host has it, a killed bloated one swells
## on time; its bolts, spits, bottles, fires and pools are the host's list. Half way the heretic is killed, so a bloated one's body bursts.
func _check_every_kind() -> void:
	for kind: StringName in Config.HERETIC_KINDS:
		for sort: String in ["", "elite ", "named "]:
			var elite: bool = not sort.is_empty()
			var named: bool = sort == "named "
			var label: String = sort + kind
			var w: Wire = wire()
			var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(12, 10)), kind, elite)
			h.trick = named
			var hurt: HereticSim = null
			if kind == HereticSim.PRIEST:
				hurt = w.host.spawn_heretic(CombatTest.feet(Vector2i(14, 10)))
				hurt.hp = 10
			if named and kind == HereticSim.PRIEST:
				w.host.hit_heretic(hurt, 100)
			if named and kind == HereticSim.ROOT:
				w.host.spawn_cells = [Vector2i(14, 13), Vector2i(9, 9)] as Array[Vector2i]
				for c: Vector2i in w.host.spawn_cells:
					for d: WorldData in [w.host.data, w.nc.data] as Array[WorldData]:
						d.set_value(WorldData.Layer.CORRUPTION, c, 1)
			w.players = [_player(w.host.data, h.pos + (Vector2(30, 10) if named and kind == HereticSim.FIREBOMB else Vector2(48, 20)))]
			var tricks: int = 0
			var under: int = 0
			var wrong: Dictionary[String, String] = {}
			var attacks: int = 0
			var swollen: int = 0
			var halfway: float = 0.0  # how far it had swollen when it was killed
			var things: int = 0
			for t: int in 420:
				var half: bool = kind == HereticSim.BLOATED and not elite and h.state == HereticSim.State.ATTACK and h.state_ticks == h.telegraph() / 2
				if (t == 300 or half) and h.alive():
					w.host.hit_heretic(h, 1000, w.players[0].get_instance_id())
					halfway = maxf(halfway, h.swelled)
				if named and (kind == HereticSim.ROOT and t in [100, 200] or kind == HereticSim.FLAGELLANT and t == 70):
					w.host.hit_heretic(h, h.max_hp() / (3 if kind == HereticSim.ROOT else 2) + 1)
				w.players[0].vitals.hp = Config.PLAYER_HP_MAX
				w.step()
				under = under + 1 if h.sink_in > 0 and h.alive() else 0
				var reused: String = reuse_wrong(w.nc)
				if not reused.is_empty():
					wrong["reuse"] = "t%d: %s" % [t, reused]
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
					elif NetProtocol.enemy_tail(kind, h.state) == NetProtocol.ENEMY_TAIL_SPOT and h.attack_at != Vector2.ZERO and kind != HereticSim.SHADOW and s.attack_dir.dot(h.pos.direction_to(h.attack_at)) < 0.99:
						wrong["throw"] = "t%d: %s, drawn %s" % [t, h.pos.direction_to(h.attack_at), s.attack_dir]
					elif NetProtocol.enemy_tail(kind, h.state) == NetProtocol.ENEMY_TAIL_SPOT and s.attack_at.distance_to(h.attack_at) > WIRE_PX:
						wrong["spot"] = "t%d: %s, drawn %s" % [t, h.attack_at, s.attack_at]
					if s.telegraph() != h.telegraph() or s.attack_len() != h.attack_len() or s.charging() != h.charging():
						wrong["length"] = "t%d" % t
					if (h.charging() or kind == HereticSim.SHADOW and h.state_ticks >= h.num_i("gone")) and s.pos.distance_to(h.pos) > WIRE_PX:
						wrong["run"] = "t%d: %s, drawn %s" % [t, h.pos, s.pos]
				elif s.state == HereticSim.State.ATTACK:
					wrong["over"] = "t%d: %s, still drawn %d ticks in" % [t, h.describe(), s.state_ticks]
				if kind == HereticSim.BLOATED and not h.alive():
					swollen += 1 if h.burst_in > 0 else 0
					if s.alive() or s.burst_in != h.burst_in or not is_equal_approx(s.swell(), h.swell()):
						wrong["swell"] = "t%d: %d, drawn %d" % [t, h.burst_in, s.burst_in]
				if named and (h.sink_in == 0 or under >= 3):  # it goes under between two batches
					var marks: Array[Vector3] = w.host.trick_marks(h)
					var drawn_marks: Array[Vector3] = w.nc.arena.trick_marks(s)
					tricks += marks.size() + int(h.oath and h.telegraphing())
					var apart: float = 0.0
					for i: int in mini(marks.size(), drawn_marks.size()):
						var off: Vector3 = marks[i] - drawn_marks[i]
						if kind == HereticSim.BLOATED:  # round its body, which is drawn a buffer later as it walks up
							off -= Vector3(h.pos.x - s.pos.x, h.pos.y - s.pos.y, 0.0)
						apart = maxf(apart, off.length())
					if not s.trick or marks.size() != drawn_marks.size() or apart > WIRE_PX or not is_equal_approx(s.trick_fill(), h.trick_fill()) or s.sink_in != h.sink_in:
						if w.tick % 3 == 0 or h.sink_in > 0 or h.state == HereticSim.State.ATTACK:
							wrong["trick"] = "t%d: %s %.2f, drawn %s %.2f (%d, %d)" % [t, marks, h.trick_fill(), drawn_marks, s.trick_fill(), h.sink_in, s.sink_in]
				if s.spent != h.spent and w.tick % 3 == 0:
					wrong["spent"] = "t%d" % t
				if h.kind == HereticSim.ROOT and s.pos.distance_to(h.pos) > WIRE_PX and not w.host.spawn_cells.is_empty() \
						and not [CombatTest.feet(Vector2i(12, 10)), Arena.spawn_feet(Vector2i(14, 13)), Arena.spawn_feet(Vector2i(9, 9))].any(func(x: Vector2) -> bool: return s.pos.distance_to(x) <= WIRE_PX):
					wrong["slides"] = "t%d: %s" % [t, s.pos]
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
			check_eq(w.refused, 0, "%s: every batch of it is one a guest takes" % label)
			check(attacks > 0 and wrong.is_empty(), "%s: drawn as the host has it, every tick (%d of its attacks) %s" % [label, attacks, wrong])
			if named and kind in [HereticSim.FIREBOMB, HereticSim.FLAGELLANT, HereticSim.PRIEST, HereticSim.BLOATED, HereticSim.ROOT]:
				check(tricks > 0, "%s: its trick was there to compare (%d)" % [label, tricks])
			if named and kind == HereticSim.PRIEST:
				check(h.spent and hurt.alive(), "%s: it raised one" % label)
			if named and kind == HereticSim.ROOT:
				check(h.sinks == 2, "%s: it sank twice (%d)" % [label, h.sinks])
			if kind == HereticSim.BLOATED:
				check(swollen > 0 or elite or w.host.stat("bodies_burst") > 0, "%s: its body burst (%d)" % [label, swollen])
				check(elite or halfway > 0.4, "%s: killed as it swelled (%.2f)" % [label, halfway])
			if kind in [HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.ROOT, HereticSim.BLOATED]:
				check(things > 0, "%s: its things were there to compare (%d)" % [label, things])


# --- a charge's run ---------------------------------------------------------------------------------------------------

## A flagellant's and a hound's charge, plain, elite and a named elite, on a link with 100 ms of round trip, without loss and with 5 %: ended by its range, by
## a wall, by the light and by the player it hits. While it runs the body is drawn within RUN_BOUND_PX of where the host had it at the client's
## newest time; from the crouch until the drawing time has caught up with its end it never steps back.
func _check_charges() -> void:
	for loss: float in [0.0, 5.0]:
		for how: String in ["range", "wall", "light", "hit"]:
			var r: Runs = Runs.new()
			for kind: StringName in [HereticSim.FLAGELLANT, HereticSim.HOUND]:
				for s: int in (4 if loss == 0.0 else 12):
					_charge(r, kind, s % 2 == 1, how, loss, s)
			var what: String = "a charge ended by %s, %d %% lost" % [how, loss]
			note("%s: %d runs, at most %.2f px off (%s), %d of %d ticks past %.0f px; %.2f px past its end, %.2f px back in a tick" % [what, r.runs,
				r.worst, r.where, r.past, r.ticks, RUN_BOUND_PX, r.over, r.back])
			check(r.runs > 0 and r.worst <= RUN_BOUND_PX, "%s: the running body within %.0f px of the host's (%.2f)" % [what, RUN_BOUND_PX, r.worst])
			# the slip's own speed, whole on a hound at rest where its leap ended (0.500009: the last digits of the places are rounded)
			check(r.back <= NetCombat.FoeSlip.PX_PER_TICK + 0.001, "%s: no step back (%.2f px)" % [what, r.back])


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
	h.trick = p_seed % 4 == 3
	if h.trick:
		h.hp = h.max_hp() / 3  # the flagellant's oath: a shorter crouch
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

## The tick of a _watch its heretic is killed on; what a landing hound's pictures begin with.
const KILLED_AT: int = 300
const LANDS: String = "lands "


## A view of one fight: what it showed tick by tick and the sounds it played.
class Seen:
	extends RefCounted
	var things: PackedStringArray = []
	var attacks: PackedStringArray = []
	var sounds: Dictionary[StringName, int] = {}


## The same fight of each kind (an elite) drawn by the solo game's view of its arena and by a client's view of its mirror, which syncs twice a tick
## (a client draws every frame): the same bolts, spits, bottles, splashes and bursts at the same places every tick, the same pose while it
## attacks, and the same sounds as often.
func _check_pictures_and_sounds() -> void:
	for kind: StringName in Config.HERETIC_KINDS:
		var alone: Seen = _watch(kind, false)
		var client: Seen = _watch(kind, true)
		check_eq(_differ(alone, client), "", "%s: a client sees what a solo player sees" % kind)
		check(not alone.sounds.is_empty() and alone.sounds == client.sounds, "%s: and hears it (%s, a client %s)" % [kind, alone.sounds,
			client.sounds])
	# A priest's shield: blows it holds, then the one that breaks it. A client's copy knows only whether it is up.
	for as_client: bool in [false, true]:
		var got: Dictionary[StringName, int] = _watch_shield(as_client)
		check(got == ({&"shield_hit": 2, &"shield_break": 1, &"foe_held": 3} as Dictionary[StringName, int]), "%s: held twice, then broken (%s)" % [
			"a client" if as_client else "alone", got])
	# The horned one struck on its front: its shield sounds and nothing else, and it never reddens nor leans, whosever blow it was.
	for as_client: bool in [false, true]:
		var got: Dictionary[StringName, int] = _watch_shield(as_client, HereticSim.HORNED)
		check(got == ({&"shield_hit": 3, &"guarded": 3, &"foe_hit": 3, &"number": 3} as Dictionary[StringName, int]), "%s: three blows on its front (%s)" % ["a client" if as_client else "alone", got])


## What is heard and shown (event -> times: Sfx, Feel) while a shielded heretic takes two blows the shield holds and one that breaks it with nothing left over;
## a horned one, three from before it.
func _watch_shield(as_client: bool, kind: StringName = HereticSim.CROSSBOW) -> Dictionary[StringName, int]:
	var w: Wire = wire()
	var h: HereticSim = w.host.spawn_heretic(CombatTest.feet(Vector2i(12, 10)), kind)
	var horned: bool = kind == HereticSim.HORNED
	h.shield = 0 if horned else 30
	h.shield_ticks = 1000
	h.cooldown = 1000
	w.players = []
	for i: int in 3:
		w.step()
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	sfx.clock_ms = 1000
	var feel: Feel = add_node(Feel.new()) as Feel
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(w.nc.arena if as_client else w.host, entities)
	for t: int in 200:
		sfx.clock_ms += 17
		if t in [20, 60, 100]:
			w.host.striking_from = h.pos + Vector2(PlayerSim.facing_vector(h.facing)) * 20.0 if horned else Vector2.INF
			w.host.hit_heretic(h, 10, root.get_instance_id() if horned else 0)
			w.host.striking_from = Vector2.INF
		if as_client:
			if t == 60:  # the second is this machine's own
				w.nc.bodies[w.nc.local_slot] = 77
				w.nc._own_blows.append(NetCombat.OwnBlow.new(w.fresh(), h.pos, 24.0, HereticSim.Struck.BY_HAND))
			w.nc.sample(w.fresh() + 0.5, SessionClient.interp_delay_ticks())
			if t in [59, 99, 139]:
				check_eq(w.nc.arena.heretics[0].hurt_by, 77 if t == 99 else -1, "a client: whose blow the shield held at %d" % t)
		w.step()
		view.sync(w.players)
		for seen: Heretic in view.heretics.values():
			if horned and (seen.body.modulate == Player.HIT_FLASH or seen.fable_anim == "hurt"):
				fail("tick %d, a client %s: it looks hurt" % [t, as_client])
				break
	var out: Dictionary[StringName, int] = sfx.played.duplicate()
	out.merge(feel.played)
	w.link.clear()
	view.clear()
	for n: Node in [sfx, feel, root]:
		_owned_nodes.erase(n)
		n.get_parent().remove_child(n)
		n.free()
	return out


## The first tick where the client's view shows something else than the solo one ("" = none). The things and an attack's pictures are the same
## every tick, and an attack starts on the same one. What only the next batch tells may come with it (2 ticks): that a swollen body burst, that
## a landing hound turned. A killed one falls when the drawing buffer is there (a knife's rule since M4b).
static func _differ(alone: Seen, client: Seen) -> String:
	var batch: int = Config.NET_TICK_RATE / Config.NET_STATE_HZ - 1
	var late: int = 0
	for t: int in alone.things.size():
		if alone.things[t] != client.things[t]:
			return "tick %d: %s, the client %s" % [t, alone.things[t], client.things[t]]
		var a: String = alone.attacks[t]
		var b: String = client.attacks[t]
		late = late + 1 if a != b else 0
		var may_wait: bool = a.is_empty() or a.begins_with(LANDS) and b.begins_with(LANDS)
		if late > 0 and (not may_wait or late > batch + (ceili(SessionClient.interp_delay_ticks()) if t >= KILLED_AT else 0)):
			return "tick %d: %s, the client %s (%d ticks)" % [t, a, b, late]
	return ""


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
	sfx.open = true  # main's Sfx (sound round 2): silent until a frame is drawn, a sound's gap by its own clock (test_sfx's way)
	sfx.clock_ms = 1000
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(w.nc.arena if as_client else w.host, entities)
	for t: int in 420:
		sfx.clock_ms += 17
		if t == KILLED_AT and h.alive():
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
		elif body != null and body.fable_anim == "attack":
			out.attacks.append("%s%s %s" % [LANDS, body.body.region_rect, body.rig.scale])  # a hound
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

## Client `c`'s picture at the rig's time.
static func seen_now(r: Rig, c: Client) -> Arena:
	c.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
	return c.s.client.combat.arena


## A firebomb's fire burns on the host and on two clients; one, the cleric, puts it out with her holy burst: it goes on every machine, with the
## steam ring at once.
func _check_fire_put_out() -> void:
	var r: Rig = _rig(PALADIN)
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
	for c: Client in [cleric, archer]:
		check_eq(c.surface.data.fires.size(), 1, "and their maps know where (the ice dust asks them)")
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
	for c: Client in [cleric, archer]:
		check(c.surface.data.fires.is_empty(), "nor do their maps hold it")
	_free_rig(r)


## A newcomer while the ground burns, a bolt flies and a small shrine stands half broken sees all three as the host has them, and hears of none.
func _check_newcomer() -> void:
	rig_spread = true
	var r: Rig = _rig(PALADIN)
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
	sfx.open = true  # main's Sfx: silent until a frame is drawn
	var late: Client = _join(r, 103, CLERIC, r.surface.data.altar_center_px() + Vector2(0, 40), false)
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
	var again: Client = _join(r, 104, ARCHER, r.surface.data.altar_center_px() + Vector2(20, 40), false)
	sfx.played.clear()
	seen_now(r, again)
	again.s.client.combat_view.sync([] as Array[Player])
	check(not a.fires.is_empty() and sfx.played.is_empty(), "a later one hears nothing of what was there before (%s)" % [sfx.played])
	# Hit again while they watch: the flash and the HP; broken, it stands no more.
	a.damage_ash_shrine(shrine, 5)
	_tick(r)
	seen = seen_now(r, late)
	check(src != null and src.hp == Config.ASH_SHRINE_HP / 2 - 5 and src.flash > 0, "a hit on it: %s, flash %d" % [src.describe(), src.flash])
	again.s.client.drop_combat()  # NetSession.continue_offline
	check_eq(again.s.client.ash_hp.get(cell, -1), Config.ASH_SHRINE_HP / 2 - 5, "a client that loses the host keeps the shrine's HP (_check_host_lost)")
	var told: Dictionary[String, Array] = {"host": [], "there": [], "below": []}
	again.s.local.map_id = Config.MAP_DUNGEON  # its player went down: no note there
	for who: String in told:
		var s: CaptureSession = {"host": r.s, "there": late.s, "below": again.s}[who]
		s.shrine_broken.connect(func(placeable: int, _cell: Vector2i) -> void: told[who].append(placeable))
	for e: EditLog.WorldEdit in a.damage_ash_shrine(shrine, Config.ASH_SHRINE_HP):
		r.host.apply_world_edit(e, Config.MAP_SURFACE)
		again.s.note_edit(e, Config.MAP_SURFACE)
	_tick(r)
	check_eq(told, {"host": [WorldData.PLACEABLE_ASH_SHRINE_BROKEN], "there": [WorldData.PLACEABLE_ASH_SHRINE_BROKEN], "below": []} as Dictionary[String, Array],
		"the HUD of everyone on its map is told once that it broke")
	seen = seen_now(r, late)
	check(not seen.spread.standing(src), "broken on the host, broken here")
	check_eq(late.surface.data.content_hash(), r.surface.data.content_hash(), "the same world")
	_owned_nodes.erase(sfx)
	sfx.played.clear()
	sfx.get_parent().remove_child(sfx)
	sfx.free()
	_free_rig(r)


## A small shrine struck on the host: those near are told, one rises to keep it, and a guest, a newcomer too, sees whom and which shrine.
func _check_kept_shrine() -> void:
	rig_spread = true
	var r: Rig = _rig(PALADIN)
	rig_spread = false
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	check(a.watch != null, "a session's surface has them")
	a.spawning = true
	var i: int = a.spread.standing_shrines()[0]
	var cell: Vector2i = a.spread.sources[i].rect.position
	var first: Client = _join(r, 101, ARCHER, r.surface.data.altar_center_px() + Vector2(0, 40), false)
	var told: Array = []
	first.s.told.connect(func(note: int, at: Vector2i, _n: int, map: int) -> void: told.append([note, at, map]))
	var stand: Vector2 = Vector2.ZERO
	for k: int in 64:
		stand = a.spread.sources[i].centre_px() + Vector2(6.0 * Config.TILE, 0).rotated(TAU / 64.0 * k)
		if Movement.can_stand(a.data, stand):
			break
	r.s.local.player.teleport(stand)
	a.damage_ash_shrine(i, 10)
	var t: int = tick_until(r, func() -> bool:
		a.spawn_timer = -10
		r.s.local.player.vitals.hp = Config.PLAYER_HP_MAX
		return a.heretics.any(func(h: HereticSim) -> bool: return h.keeper), 300)
	check(t < 300, "one rises on the host")
	for k: int in r.delay + 5:
		a.spawn_timer = -10
		_tick(r)
	check(told.has([NetProtocol.Note.SHRINE_CRIES, cell, Config.MAP_SURFACE]), "a guest is told (%s)" % [told])
	var late: Client = _join(r, 103, CLERIC, stand, false)
	for c: Client in [first, late] as Array[Client]:
		var seen: Arena = seen_now(r, c)
		var there: Array[HereticSim] = seen.heretics.filter(func(h: HereticSim) -> bool: return h.keeper)
		check(there.size() == 1 and ShrineWard.any(seen), "guest %d sees who keeps it (%d)" % [c.peer, there.size()])
		check_eq(ShrineWard.keepers(seen, cell), 1, "and which one")
		c.s.client.combat_view.sync([] as Array[Player])
		var stone: Node2D = c.s.client.combat_view._ash_shrine_node(cell)
		check(stone != null and stone.modulate.b > 1.5, "its body glows")
	_free_rig(r)


## The same of the heretics' altar in the first dungeon; and once it is broken nobody keeps it on the guest's machine either.
func _check_kept_altar() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON]
	check(a.watch != null, "a session's first dungeon has them")
	a.spawning = true
	var at: Rect2i = a.shrine_rect()
	var stand: Vector2 = Arena.spawn_feet(Vector2i(at.position.x + 1, at.end.y))
	var c: Client = _join(r, 101, ARCHER)
	for m: NetMember in [r.s.local, hm(r, c)] as Array[NetMember]:
		r.host.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(stand)
	_tick(r, 20)
	var told: Array = []
	c.s.told.connect(func(note: int, cell: Vector2i, _n: int, map: int) -> void: told.append([note, cell, map]))
	a.damage_shrine(10)
	var calm: Callable = func() -> void:
		a.spawn_timer = -10
		for p: Player in r.host.players_on(Config.MAP_DUNGEON):
			p.vitals.hp = Config.PLAYER_HP_MAX
	var t: int = tick_until(r, func() -> bool:
		calm.call()
		return a.heretics.filter(func(h: HereticSim) -> bool: return h.keeper).size() == Config.WATCH_ALTAR.size(), 600)
	check(t < 600, "all of them rise on the host")
	for k: int in r.delay + 20:
		calm.call()
		_tick(r)
	check(told.has([NetProtocol.Note.SHRINE_CRIES, at.position, Config.MAP_DUNGEON]), "a guest is told (%s)" % [told])
	var seen: Arena = seen_now(r, c)
	check_eq(ShrineWatch.stones(seen), [at] as Array[Rect2i], "his altar stands")
	check_eq(ShrineWard.keepers(seen, at.position), Config.WATCH_ALTAR.size(), "he sees who keep it")
	c.s.client.combat_view.sync([] as Array[Player])
	var stone: Node2D = c.s.client.combat_view._shrine_node(at)
	check(stone != null and stone.modulate.b > 1.5, "its body glows")
	for h: HereticSim in a.heretics:
		a.hit_heretic(h, 9999, r.s.local.player.get_instance_id())
	for k: int in r.delay + 20:
		calm.call()
		_tick(r)
	seen = seen_now(r, c)
	check(not ShrineWard.any(seen), "they fell: nobody keeps it")
	c.s.client.combat_view.sync([] as Array[Player])
	check(stone.modulate == Color.WHITE, "and it is stone again")
	_free_rig(r)


## A wounded player already there: a newcomer sees his HP and hears no blow.
func _check_wounded_comes_in() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	r.s.local.player.teleport(spot(r))
	r.s.local.player.vitals.hp = 40
	r.s.local.player.entered()
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	var c: Client = _join(r, 105, CLERIC, spot(r) + Vector2(20, 0), false)
	for i: int in 40:
		_tick(r)
		draw_all(r)
	var host_there: Player = c.s.members[r.s.local.slot].player
	check_eq(host_there.vitals.hp, 40, "the newcomer sees the host's HP")
	check_eq(sfx.played.get(&"hurt", 0), 0, "a wounded one seen for the first time was not hit just now (%s)" % [sfx.played])
	_free_rig(r)


## The hour runs on a client from the host's world message by the host's time (3 ticks late here), stands still when the host's is pinned; the
## tiles the corruption takes shimmer on the client and are told once, together.
func _check_hour_and_creeping() -> void:
	rig_spread = true
	var r: Rig = _rig(PALADIN)
	rig_spread = false
	r.delay = 3
	await await_frames(1)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var c: Client = _join(r, 101, ARCHER, spot(r))
	c.s.day = DayClock.new()
	var first: NetProtocol.WorldState = c.s.client.hour
	c.s.client.hour = null  # as before the host's first world message
	check_eq(c.s.bots.day_phase(), -1, "a client's bot knows no hour before the host's first world message (not its clock's first morning)")
	c.s.client.hour = first
	for at: int in [0, DayClock.cycle() - 20]:  # as it joined; over the cycle's end
		if at > 0:
			r.host.day.set_ticks(at)
			r.host._send_world()
		_tick(r, 60)
		var off: int = posmod(r.host.day.ticks - c.s.day.ticks, DayClock.cycle())
		check(off <= r.delay + 1 and not c.s.day.pinned, "60 ticks on, the client's hour is the host's %d ticks ago (%d, %d)" % [off,
			c.s.day.ticks, r.host.day.ticks])
	r.host.day.pin("night")
	_tick(r, r.delay + 2)  # a new phase: told by itself
	check(c.s.day.pinned and c.s.day.ticks == r.host.day.ticks and c.s.day.phase() == DayClock.Phase.NIGHT, "a pinned one stands still")
	check_eq(c.s.bots.day_phase(), DayClock.Phase.NIGHT, "the bot's hour is the host's (waittime)")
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
		check_eq(order, PackedStringArray(["style", "sign", "hello"]), "its colours (and v21 its name) go before its hello")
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
