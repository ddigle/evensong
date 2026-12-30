extends "res://tests/test_net_session.gd"
## 2-4a: day and night, the heretic kinds and the corruption's spread in sessions, the host's side.
## In one process (the host rig of tests/test_net_saves.gd, its messages read off the wire):
##   - a new world gets its small shrines and the second entrance before anyone joins; the hour goes out once at a change of phase and to a
##     joiner; a joiner gets what burns, flies and is half broken with the original starts, and the same on entering the map again
##   - an elite killed as the last player leaves the map still drops; the night's cap; the hour and the spread in the file it writes
## In real processes (like tests/test_net_session.gd, whose helpers and checks this file uses), session "dusk": the host's clock starts 600
## ticks before the dusk and the spread is fast. The host (paladin) waits for the dusk, walks to the small shrine nearest the altar and breaks
## it, puts a priest (an elite) and a crossbow far from everyone; c1 (archer) is there from the start, c2 (cleric) joins once the shrine is
## broken. Everyone ends with the same world after more than ten spread ticks, and the broken shrine's land takes no tile any more.
## The runner flags of test_net_session.gd apply (--net-exe, --net-keep; --net-sessions=dusk: only the real session, =rig: only the one-process checks).

const NetSavesTest := preload("res://tests/test_net_saves.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")
const BEFORE_DUSK_TICKS: int = 600
const PEER: int = 60
## How far a client's hour may be from the host's at the same host tick.
const CLOCK_BOUND_TICKS: float = 3.0
const C1_LOOK: Vector2i = Vector2i(2, 3)
const C2_LOOK: Vector2i = Vector2i(1, 2)


func run() -> Array[String]:
	var args: Dictionary[String, String] = Runner.parse_args(OS.get_cmdline_user_args())
	_exe = OS.get_executable_path()
	if args.has("net-exe"):
		var path: String = args["net-exe"]
		_exe = path if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path)
		_use_path = false
		note("children run %s" % _exe)
		if not check(FileAccess.file_exists(_exe), "--net-exe %s exists" % _exe):
			return failures
	_keep = args.has("net-keep")
	var only_arg: String = args.get("net-sessions", "")
	var only: PackedStringArray = only_arg.split(",", false)
	if only.is_empty() or only.has("rig"):
		var helper: NetSavesTest = NetSavesTest.new()
		helper.tree = tree
		_check_hour_on_the_wire(helper)
		_check_late_join(helper)
		_check_elite_drop(helper)
		_check_night_cap(helper)
		failures.append_array(helper.failures)
	if not only.is_empty() and not only.has("dusk"):
		return failures
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("dusk_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	var t0: int = Time.get_ticks_msec()
	await _session_dusk()
	_check_logs()
	note("the dusk session took %.1f s; run folder %s" % [(Time.get_ticks_msec() - t0) / 1000.0,
		_run_dir if (_keep or not failures.is_empty()) else "(removed)"])
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	return failures


# --- the host in one process -----------------------------------------------------------------------------------------

## One tick of the rig's host alone (no client ticks: what it sends stays on the wire).
static func _host_tick(r: NetCombatTest.Rig, n: int = 1) -> void:
	for i: int in n:
		r.s.tick += 1
		r.host._last_take_usec = Time.get_ticks_usec() - 16667
		r.host.tick(NetCombatTest.idle_for(r.s.local.player), Time.get_ticks_msec())


## The payloads of `kind` among the messages to PEER since the last call.
static func _payloads(messages: Array[Array], kind: String) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for m: Array in messages:
		var name: String = m[1]
		if name == kind:
			var bytes: PackedByteArray = m[2]
			out.append(bytes)
	return out


## Every shot event in `messages`.
static func _events(messages: Array[Array]) -> Array[NetProtocol.ShotEvent]:
	var out: Array[NetProtocol.ShotEvent] = []
	for bytes: PackedByteArray in _payloads(messages, "shots"):
		out.append_array(NetProtocol.decode_shots(bytes).events)
	return out


func _check_hour_on_the_wire(helper: NetSavesTest) -> void:
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	var r: NetCombatTest.Rig = helper._rig_with("paladin", null, null, func(o: CliOptions) -> void:
		o.test_no_spread = false
		# The dusk comes this many host ticks in: after the 42 of the checks below and the second a count waits, 2 into the last 27.
		o.time_start = dusk - 44 - Config.NET_COLLECTION_COUNT_TICKS)
	check_eq(r.surface.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).size(), Config.ASH_ZONE_COUNT, "a session's new world has its small shrines")
	check(SurfaceGen.entrance2_rect(r.surface.data).has_area() and r.s.log_for(Config.MAP_SURFACE).size() == 0,
		"and the second entrance, all before the edit log starts")
	check(r.host.day == r.s.day and r.host.arenas[Config.MAP_SURFACE].day == r.host.day, "one clock: the session's, the host's, the arenas'")
	r.host.on_hello(PEER, NetProtocol.encode_hello(NetProtocol.class_index("archer")))
	_host_tick(r, 20)
	var arrived: Array[Array] = r.s.take_for(PEER)
	var first: Array[PackedByteArray] = _payloads(arrived, "tally")
	if check(not first.is_empty(), "a joiner is sent the world message"):
		var w: NetProtocol.WorldState = NetProtocol.decode_world(first[first.size() - 1])
		check(w.ok and w.clock - w.tick == r.host.day.ticks - r.s.tick and not w.pinned, "with the hour (%d at %d)" % [w.clock, w.tick])
		check_eq(first[first.size() - 1].size(), NetProtocol.WORLD_SIZE_MIN, "format-29: its 34 B, without the collection, with nobody called and a new world's day")
		check(w.day == 1 and w.day_tier == 0 and w.served == 0 and w.bought.is_empty() and w.tales.is_empty() and w.road == 0,
			"format-29: the first day, nobody served, nothing bought, no favours, no road")
	# format-29: and the collection message, once, naming every row of the table.
	var told: Array[PackedByteArray] = _payloads(arrived, "rows")
	if check(told.size() == 1, "format-29: a joiner is sent one collection message (%d)" % told.size()):
		var c: NetProtocol.RowsState = NetProtocol.decode_rows(told[0])
		check(c.ok and c.rows == Collection.all_rows() and told[0].size() == NetProtocol.ROWS_HEADER_SIZE + NetProtocol.ROWS_ROW_SIZE * Collection.total(),
			"with every row of the table (%d B)" % told[0].size())
		check(c.ok and c.kills == 0 and c.registered.count(0) == c.rows.size() and c.counts.count(0) == c.rows.size() and c.chosen.count(0) == Collection.CLASSES,
			"a new world's: nothing registered, counted or chosen")
	_host_tick(r, 15)
	var quiet: Array[Array] = r.s.take_for(PEER)
	check(r.host.day.phase() == DayClock.Phase.DAY and _payloads(quiet, "tally").is_empty() and _payloads(quiet, "rows").is_empty(), "nothing more while the phase lasts")
	# format-29: a change of the collection sends one collection message naming the rows that changed, and no world message.
	r.host.collection().register(&"take_ash_owl")
	r.host.collection().note_kill(&"deer")
	_host_tick(r, 1)
	var after: Array[Array] = r.s.take_for(PEER)
	var changed: Array[PackedByteArray] = _payloads(after, "rows")
	if check(changed.size() == 1 and _payloads(after, "tally").is_empty(), "format-29: a change of the collection: one collection message, no world message"):
		var c: NetProtocol.RowsState = NetProtocol.decode_rows(changed[0])
		# (Row 1, the deer, by the kill that is all it asks, so with its count; row 4 was put in by its name alone.)
		check(c.ok and c.kills == 1 and c.rows == PackedInt32Array([1, 4]) and c.registered == PackedByteArray([1, 1]) and c.counts == PackedInt32Array([1, 0]),
			"it names the two rows that changed, the count of the one just done, and the kills (%s: %s)" % [c.rows, c.counts])
	_host_tick(r, 1)
	check(_payloads(r.s.take_for(PEER), "rows").is_empty(), "format-29: and nothing again until the next change")
	# (The last row that is no deed's: a deed counted past what it asks for is registered at the next look, Collection.settle.)
	var last: int = Collection.total() - 1
	while Collection.row_at(last)["how"] == "deed":
		last -= 1
	check(r.host.collection().put_count(last, Collection.COUNT_MAX), "format-29: a count in the table's last row that is no deed's")
	_host_tick(r, 1)
	check(_payloads(r.s.take_for(PEER), "rows").is_empty(), "so soon after the last message a count alone waits")
	_host_tick(r, Config.NET_COLLECTION_COUNT_TICKS)
	var counted: Array[PackedByteArray] = _payloads(r.s.take_for(PEER), "rows")
	if check(counted.size() == 1, "format-29: a count that changed: one collection message (%d)" % counted.size()):
		var c: NetProtocol.RowsState = NetProtocol.decode_rows(counted[0])
		check(c.ok and c.rows == PackedInt32Array([last]) and c.registered == PackedByteArray([0]) and c.counts == PackedInt32Array([Collection.COUNT_MAX])
			and counted[0].size() == NetProtocol.ROWS_HEADER_SIZE + NetProtocol.ROWS_ROW_SIZE, "naming that row with its 65535 (%d B)" % counted[0].size())
	# review: a chosen skill alone, and the same one put back to none alone, each send one collection message of its 21 B that names no row,
	# and no world message (nothing else would tell a client of it: no row changed, no kill).
	var has: Array[int] = []
	for i: int in Config.CLASSES.size():
		if has.is_empty() and Collection.choice_known(i, 1):
			has = [i, 1]
	if check(not has.is_empty(), "a class of this build has a choice skill numbered 1"):
		for n: int in [has[1], 0]:
			check(r.host.collection().choose(has[0], n), "the host's collection takes %d for class %d" % [n, has[0]])
			_host_tick(r, 1)
			var chose: Array[Array] = r.s.take_for(PEER)
			var said: Array[PackedByteArray] = _payloads(chose, "rows")
			if check(said.size() == 1 and _payloads(chose, "tally").is_empty(), "review: a choice of %d alone: one collection message, no world message (%d)" % [n, said.size()]):
				var c: NetProtocol.RowsState = NetProtocol.decode_rows(said[0])
				check(said[0].size() == NetProtocol.ROWS_HEADER_SIZE and NetProtocol.ROWS_HEADER_SIZE == 21 and c.ok and c.rows.is_empty() and c.kills == 1
					and c.chosen[has[0]] == n and c.chosen.count(0) == Collection.CLASSES - (1 if n > 0 else 0),
					"review: its 21 B, naming no row, that class's cell %d and every other 0 (%d B)" % [n, said[0].size()])
			_host_tick(r, 1)
			check(_payloads(r.s.take_for(PEER), "rows").is_empty(), "review: and nothing again after it")
	_host_tick(r, 27)
	var at_dusk: Array[PackedByteArray] = _payloads(r.s.take_for(PEER), "tally")
	if check(at_dusk.size() == 1, "one world message at the dusk (%d)" % at_dusk.size()):
		var w: NetProtocol.WorldState = NetProtocol.decode_world(at_dusk[0])
		check(w.ok and w.clock == dusk and w.clock - w.tick == r.host.day.ticks - r.s.tick, "it says the dusk's first tick (%d)" % w.clock)
	var o: WorldSave.Saved = WorldSave.read(WorldSave.capture(r.host.live_world("rig", 1)))
	check(o.ok() and o.clock == r.host.day.ticks and o.spread != null and o.spread.clock == r.host.spread.clock,
		"the world a session made is written with its hour and its spread: %s" % o.error)
	helper._free_rig(r)


## A fire, a pool, a bolt and a hurt shrine on the surface when a player joins, and when it comes back up from the dungeon.
func _check_late_join(helper: NetSavesTest) -> void:
	var r: NetCombatTest.Rig = helper._rig_with("paladin", null, null, func(o: CliOptions) -> void: o.test_no_spread = false)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var far: Vector2 = Arena.spawn_feet(a.spawn_cells[0])
	_host_tick(r, 3)
	a.add_pool(far, 20.0, 900, 30, 1)
	a.damage_ash_shrine(1, 10)
	var h: HereticSim = a.spawn_heretic(far, &"crossbow", true)
	h.attack_dir = Vector2.RIGHT
	_host_tick(r, 2)
	a._shoot_bolt(h, h.attack_dir)
	var bolt: BossFight.Bolt = a.bolts.back()
	_host_tick(r, 2)
	r.host.on_hello(PEER, NetProtocol.encode_hello(NetProtocol.class_index("archer")))
	_host_tick(r, 8)
	_check_arrival(r, "a joiner", bolt, true)
	var m: NetMember = NetCombatTest.member_of_peer(r, PEER)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	_host_tick(r, 10)
	var below: Array[NetProtocol.ShotEvent] = _events(r.s.take_for(PEER))
	check(below.filter(func(e: NetProtocol.ShotEvent) -> bool: return NetProtocol.is_foe_event(e.kind)).is_empty(), "the dungeon has none of them")
	r.host.move_to_map(m, Config.MAP_SURFACE)
	_host_tick(r, 10)
	_check_arrival(r, "back on the surface", bolt, false)
	var bolts_sent: int = r.host.fx_seen.get("foe_bolt", 0)
	check(r.host.kinds_seen.has("elite crossbow") and bolts_sent == 1, "the results name the kind and the bolt (%s, %s)" % [
		str(r.host.kinds_seen), str(r.host.fx_seen)])
	helper._free_rig(r)


## What PEER was sent of the surface's things: the pool with its first tick, the hurt shrine's hit points and (`flying`) the bolt as it was let go.
func _check_arrival(r: NetCombatTest.Rig, label: String, bolt: BossFight.Bolt, flying: bool) -> void:
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var pools: int = 0
	var shrines: int = 0
	var bolts: int = 0
	for e: NetProtocol.ShotEvent in _events(r.s.take_for(PEER)):
		match e.foe_name():
			"ground":
				if e.same_as(NetProtocol.ground_of(a.pools[0], NetProtocol.Ground.POOL)):
					pools += 1
			"ash_shrine":
				if e.same_as(NetProtocol.ash_shrine_of(r.host.spread.sources[1], e.tick)):
					shrines += 1
			"foe_bolt":
				if e.id == bolt.id:
					bolts += 1
	check(pools >= 1 and shrines >= 1, "%s is sent the pool with its start and the hurt shrine (%d, %d)" % [label, pools, shrines])
	if flying:
		check(bolts >= 1, "%s is sent the bolt in the air (%d)" % [label, bolts])


## The host goes down to the dungeon on the tick an elite dies on the surface: its reward still lies there.
func _check_elite_drop(helper: NetSavesTest) -> void:
	var r: NetCombatTest.Rig = helper._rig_with("paladin", null, null)
	var a: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(a.spawn_cells[0]), HereticSim.KNIFE, true)
	_host_tick(r, 2)
	a.hit_heretic(h, h.hp, 0)
	r.host.move_to_map(r.s.local, Config.MAP_DUNGEON)
	var edits: int = r.s.log_for(Config.MAP_SURFACE).size()
	check(not h.alive() and r.surface.data.drops.is_empty(), "the elite is dead, nothing lies there yet")
	_host_tick(r)
	check(r.surface.data.drops.size() == Config.HERETIC_ELITE_DROPS.size()
		and r.s.log_for(Config.MAP_SURFACE).size() - edits == Config.HERETIC_ELITE_DROPS.size(),
		"its reward lies there as the surface's edits with nobody on the map (%d)" % r.surface.data.drops.size())
	_host_tick(r, 3)
	check_eq(r.surface.data.drops.size(), Config.HERETIC_ELITE_DROPS.size(), "once")
	helper._free_rig(r)


## A pinned night with natural spawns: the surface fills to the night's cap and no further.
func _check_night_cap(helper: NetSavesTest) -> void:
	var r: NetCombatTest.Rig = helper._rig_with("paladin", null, null, func(o: CliOptions) -> void:
		o.test_no_spawns = false
		o.time_pin = "night")
	var cap: int = Config.HERETIC_CAP_SURFACE * Config.HERETIC_NIGHT_FACTOR
	r.s.local.player.teleport(r.surface.data.altar_center_px() + Vector2(0, 40))
	_host_tick(r, Config.HERETIC_SPAWN_INTERVAL_TICKS / Config.HERETIC_NIGHT_FACTOR * (cap + 6))
	check_eq(r.host.alive_max.get(Config.MAP_SURFACE, 0), cap, "the night's surface fills to its cap")
	helper._free_rig(r)


# --- the real session ------------------------------------------------------------------------------------------------

## Where the host goes in the dusk session, from a host rig's new world (the same seed, the same pieces put down).
class Plan:
	extends RefCounted
	var shrine: Vector2i = Vector2i(-1, -1)
	var stand: Vector2i = Vector2i(-1, -1)
	var steps: int = 0
	## Two tiles for the heretics, far from the shrine and the altar.
	var foes: Array[Vector2i] = []


func _plan() -> Plan:
	var helper: NetSavesTest = NetSavesTest.new()
	helper.tree = tree
	var r: NetCombatTest.Rig = helper._rig_with("paladin", null, null, func(o: CliOptions) -> void: o.test_no_spread = false)
	var out: Plan = Plan.new()
	var d: WorldData = r.surface.data
	var from: Vector2i = Aim.feet_cell(r.s.local.player.sim_position)
	for src: CorruptionSpread.Source in r.host.spread.sources:
		if src.kind != CorruptionSpread.Kind.SHRINE:
			continue
		var stand: Vector2i = src.rect.position + Vector2i(0, 1)
		var path: Array[Vector2i] = NetBot.find_path(d, from, stand)
		if not path.is_empty() and (out.steps == 0 or path.size() < out.steps):
			out.shrine = src.rect.position
			out.stand = stand
			out.steps = path.size()
	for c: Vector2i in r.host.arenas[Config.MAP_SURFACE].spawn_cells:
		var at: Vector2 = Arena.spawn_feet(c)
		if out.foes.size() < 2 and at.distance_to(Arena.spawn_feet(out.shrine)) > 480.0 and at.distance_to(d.altar_center_px()) > 400.0 \
				and (out.foes.is_empty() or Vector2(c).distance_to(Vector2(out.foes[0])) >= 3.0):
			out.foes.append(c)
	helper._free_rig(r)
	failures.append_array(helper.failures)
	return out


## An instance of the dusk session: spawns and creatures off like _launch's, the spread on.
func _launch_dusk(dir: String, name: String, flags: Array) -> Instance:
	return _launch_plain(dir, name, [], ["--net-out=" + dir, "--net-name=" + name, "--net-timeout=110", "--test-no-spawns", "--test-no-creatures"] + flags)


func _session_dusk() -> void:
	var plan: Plan = _plan()
	if not check(plan.steps > 0 and plan.foes.size() == 2, "dusk: a small shrine to walk to (%d steps), two far tiles" % plan.steps):
		return
	var dir: String = _session_dir("dusk")
	var port: int = _port()
	if not check(port > 0, "dusk: free port"):
		return
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	var host_bot: String = ("waittime:dusk,1800;mark:dusk;walkpath:%d,%d,2400;select:8;aimat:%d,%d;use:240;aim:off;mark:broken;" +
		"heretic:%d,%d,priest:elite;heretic:%d,%d,crossbow;wait:%d") % [plan.stand.x, plan.stand.y, plan.shrine.x, plan.shrine.y,
		plan.foes[0].x, plan.foes[0].y, plan.foes[1].x, plan.foes[1].y, Config.SPREAD_FAST_INTERVAL_TICKS * 10]
	var host: Instance = _launch_dusk(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=2", "--class=paladin",
		"--time=%d" % (dusk - BEFORE_DUSK_TICKS), "--spread-fast", "--bot=" + host_bot])
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "dusk: host listens"):
		await _reap()
		return
	var c1: Instance = _launch_dusk(dir, "c1", ["--join=127.0.0.1:%d" % port, "--class=archer", "--hair=%d" % C1_LOOK.x,
		"--outfit=%d" % C1_LOOK.y, "--bot=move:-1,0,60;wait:30;move:1,0,60;wait:60"])
	if not check(await _wait_files([dir.path_join("host.broken.marker")], 80.0), "dusk: the host got through to the shrine"):
		await _reap()
		return
	var c2: Instance = _launch_dusk(dir, "c2", ["--join=127.0.0.1:%d" % port, "--class=cleric", "--hair=%d" % C2_LOOK.x,
		"--outfit=%d" % C2_LOOK.y, "--bot=move:0,1,30;wait:%d" % (Config.SPREAD_FAST_INTERVAL_TICKS * 10)])
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json"), dir.path_join("c2.json")], 60.0),
		"dusk: every instance wrote its result")
	await _reap()
	if not _load_results(dir, [host, c1, c2]):
		return
	_expect_codes("dusk", {host: 0, c1: 0, c2: 0})
	_check_agreement("dusk", host, [c1, c2], 3)
	_check_dusk_clock(host, dusk)
	_check_dusk_spread(host, plan)
	check_eq(host.result.get("kinds_seen", []), ["crossbow", "elite priest"], "dusk: the kinds the host's bot put down")
	var clock: Dictionary = host.result.get("clock", {})
	for c: Instance in [c1, c2]:
		check(_flag(c.result, "generator_match"), "dusk/%s: the shrines are no part of the generated world it compares" % c.name)
		var its: Dictionary = c.result.get("clock", {})
		check(absf((_num(its, "ticks") - _num(its, "at")) - (_num(clock, "ticks") - _num(clock, "at"))) <= CLOCK_BOUND_TICKS
			and str(its.get("phase", "")) == str(clock.get("phase", "?")), "dusk/%s: the host's hour within %d ticks (%s, the host %s)" % [c.name,
			roundi(CLOCK_BOUND_TICKS), str(its), str(clock)])
		check_eq(c.result.get("shrines", {}), host.result.get("shrines", {"?": 0}), "dusk/%s: the shrines as the host has them" % c.name)
		check_eq(c.result.get("kinds_seen", []), host.result.get("kinds_seen", ["?"]), "dusk/%s: the heretic kinds the host has" % c.name)
	var looks: Dictionary = {"0": 0.0, "1": float(NetProtocol.look_code(C1_LOOK.x, C1_LOOK.y)), "2": float(NetProtocol.look_code(C2_LOOK.x, C2_LOOK.y))}
	for inst: Instance in [host, c1, c2]:
		check_eq(inst.result.get("looks", {}), looks, "dusk/%s: everyone drawn in their own colours" % inst.name)


## The host's hour: one line at the start and one at the dusk, one tick of it for each tick of the session.
func _check_dusk_clock(host: Instance, dusk: int) -> void:
	var lines: PackedStringArray = []
	for line: String in _log_lines(host):
		if line.begins_with("EVENSONG_NET host time "):
			lines.append(line)
	if not check(lines.size() == 2, "dusk: the host logs its hour at the start and at the dusk (%s)" % " | ".join(lines)):
		return
	check(lines[0].contains("time day ticks=%d " % (dusk - BEFORE_DUSK_TICKS)) and lines[1].contains("time dusk ticks=%d " % dusk),
		"dusk: from 600 ticks before it (%s)" % " | ".join(lines))
	var clock: Dictionary = host.result.get("clock", {})
	check(str(clock.get("phase", "")) == "dusk" and roundi(_num(clock, "ticks") - _num(clock, "at")) == dusk - _int_after(lines[1], " tick="),
		"dusk: the clock goes one tick a tick, whatever the host does (%s)" % str(clock))


## Ten spread ticks or more; the broken shrine's hit points are 0, the others' whole; before the break every source takes a tile a spread
## tick, after it one fewer.
func _check_dusk_spread(host: Instance, plan: Plan) -> void:
	var key: String = "%d,%d" % [plan.shrine.x, plan.shrine.y]
	var shrines: Dictionary = host.result.get("shrines", {})
	var whole: int = 0
	for cell: String in shrines:
		if cell != key and _num(shrines, cell) == float(Config.ASH_SHRINE_HP):
			whole += 1
	check(shrines.size() == Config.ASH_ZONE_COUNT and _num(shrines, key) == 0.0 and whole == shrines.size() - 1,
		"dusk: the shrine at %s is broken, the others whole (%s)" % [key, str(shrines)])
	var before: Array[int] = []
	var after: Array[int] = []
	var broken: bool = false
	for line: String in _log_lines(host):
		if line.begins_with("EVENSONG_NET host edit ") and line.contains(key) and line.contains("placeable"):
			broken = true
		elif line.begins_with("EVENSONG_NET host spread crept "):
			(after if broken else before).append(_int_after(line, " n="))
	check(broken and before.size() + after.size() >= 10 and after.size() >= 5, "dusk: the spread went on before and after the break (%d, %d)" % [
		before.size(), after.size()])
	var sources: int = Config.ASH_ZONE_COUNT + 1  # the shrines and the first entrance
	check(before.count(sources) == before.size(), "dusk: every source took a tile each time before (%s)" % str(before))
	check(after.count(sources - 1) == after.size(), "dusk: the broken shrine's land took none after (%s)" % str(after))
