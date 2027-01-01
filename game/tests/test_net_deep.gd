extends "res://tests/test_net_session.gd"
## 2-4b (v19): the second dungeon in sessions.
## In one process (the rig of tests/test_net_combat.gd with the second dungeon on the host and every client, as every real one has it):
##   - entrance 2 is sealed for a client at the altar's tier 0 and open at tier 1; up the stairs a client stands south of entrance 2
##   - a miner client digs a root out; holy water from a client takes a pool away on every machine (refused on its own machine before the pool
##     came: the pool is in its map's data); a pool a bloated body leaves lies in the client's data
##   - no flinch: a client in silver armour in a pool swings, dashes and purifies on through the pulses (control: tier-1 armour is staggered)
## In real processes (like tests/test_net_session.gd, whose helpers and checks this file uses), session "deep": the host (paladin, --dungeon2:
## the altar at tier 1) stays on the surface; c1 (miner) goes down entrance 2, mines silver and digs a root out; c2 (cleric) joins late,
## follows, pours holy water on a pool; at the end the second dungeon is the same on the host and both clients, and nobody got a batch of the
## second dungeon while on the surface.
## The runner flags of test_net_session.gd apply (--net-exe, --net-keep; --net-sessions=deep: only the real session, =rig: only the one-process
## checks).

const KindsTest := preload("res://tests/test_net_kinds.gd")
const NetCombatTest := preload("res://tests/test_net_combat.gd")
const D2 := preload("res://tests/test_dungeon2.gd")
const MINER: String = "miner"
const PALADIN: String = "paladin"
const CLERIC: String = "cleric"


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
		var h: KindsTest = KindsTest.new()
		h.tree = tree
		h.rig_dungeon2 = true
		h.rig_spread = true  # the second entrance: a new world's, put down with the small shrines (WorldRules.place_spread)
		await _check_entrance2(h)
		await _check_dig(h)
		await _check_pools(h)
		await _check_no_flinch(h)
		h.cleanup()
		failures.append_array(h.failures)
	if not only.is_empty() and not only.has("deep"):
		return failures
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("deep_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	var t0: int = Time.get_ticks_msec()
	await _session_deep()
	_check_logs()
	note("the deep session took %.1f s; run folder %s" % [(Time.get_ticks_msec() - t0) / 1000.0,
		_run_dir if (_keep or not failures.is_empty()) else "(removed)"])
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	return failures


# --- the rig ------------------------------------------------------------------------------------------------------------

## A way on map `data` in reach of feet `feet` that leads to map `to` (Walls.NO_CELL: none).
static func portal_near(data: WorldData, feet: Vector2, to: int) -> Vector2i:
	var f: Vector2i = Aim.feet_cell(feet)
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var c: Vector2i = f + Vector2i(dx, dy)
			if data.in_bounds(c) and WorldItems.portal_destination(data, c) == to and WorldItems.in_reach(feet, c):
				return c
	return Walls.NO_CELL


static func centre_of(c: Vector2i) -> Vector2:
	return Vector2(c * Config.TILE) + Vector2(Config.TILE / 2.0, Config.TILE / 2.0)


## F on tile `c` this tick (a PICKUP; on a way it is a TRAVEL: SessionHost.attach_local_op).
func press_f(h: KindsTest, r: NetCombatTest.Rig, c: NetCombatTest.Client, cell: Vector2i) -> void:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = centre_of(cell)
	a.aiming = true
	a.op = NetProtocol.InputFrame.new()
	a.op.op = NetProtocol.Op.PICKUP
	h.press(r, null, c, a)


## Client `c` sent down to the second dungeon by the host (its arrival point); true once its map entry came.
func send_down(h: KindsTest, r: NetCombatTest.Rig, c: NetCombatTest.Client) -> bool:
	r.host.move_to_map(h.hm(r, c), Config.MAP_DUNGEON2)
	var t: int = h.tick_until(r, func() -> bool: return c.s.local.map_id == Config.MAP_DUNGEON2, 120)
	h._tick(r, 4)
	return check(t < 120, "%s went down to the second dungeon" % c.s.local_class())


## Corruption on every tile within `radius` of tile `c` of the host's second dungeon (edits: every client there gets them).
static func corrupt_around(r: NetCombatTest.Rig, c: Vector2i, radius: int) -> void:
	for y: int in range(c.y - radius, c.y + radius + 1):
		for x: int in range(c.x - radius, c.x + radius + 1):
			var at: Vector2i = Vector2i(x, y)
			if r.dungeon2.data.in_bounds(at) and not Purify.is_corrupted(r.dungeon2.data, at):
				r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, at, Config.DUNGEON2_ZONE), Config.MAP_DUNGEON2, true)


## Clean ground on every tile within `radius` of tile `c` of the host's second dungeon.
static func clean_around(r: NetCombatTest.Rig, c: Vector2i, radius: int) -> void:
	for y: int in range(c.y - radius, c.y + radius + 1):
		for x: int in range(c.x - radius, c.x + radius + 1):
			var at: Vector2i = Vector2i(x, y)
			if Purify.is_corrupted(r.dungeon2.data, at):
				r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, at, 0), Config.MAP_DUNGEON2, true)


## The entrance: sealed at tier 0 (the host refuses, as offline), open at tier 1; down the client gets the host's second dungeon at its arrival
## point; up its stairs it stands south of entrance 2, not of entrance 1.
func _check_entrance2(h: KindsTest) -> void:
	var r: NetCombatTest.Rig = h._rig(PALADIN)
	await h.await_frames(1)
	var way2: Rect2i = SurfaceGen.entrance2_rect(r.surface.data)
	if not check(way2.has_area() and r.dungeon2 != null and r.host.arenas.has(Config.MAP_DUNGEON2), "the host has entrance 2 and the second dungeon"):
		h._free_rig(r)
		return
	var below: Vector2 = r.surface.arrival_point(Config.MAP_DUNGEON2)
	var c: NetCombatTest.Client = h._join(r, 201, MINER, below)
	var m: NetMember = h.hm(r, c)
	var gate: Vector2i = portal_near(r.surface.data, below, Config.MAP_DUNGEON2)
	if not check(gate != Walls.NO_CELL and c.s.active, "the client stands below entrance 2 (%s)" % gate):
		h._free_rig(r)
		return
	press_f(h, r, c, gate)
	h._tick(r, 8)
	check(m.map_id == Config.MAP_SURFACE and c.s.local.map_id == Config.MAP_SURFACE and m.refused(WorldItems.WHY_SEALED) == 1,
		"tier 0: the host refuses it as sealed (%s)" % m.ops_refused)
	check(r.host.world_progress().raise_altar() and r.host.world_progress().altar_tier == Config.ENTRANCE2_TIER, "the altar up to tier 1")
	r.surface.altar_tier_changed()
	h._tick(r, 6)
	check(c.surface.data.entrance2_open(), "tier 1: open on the client's map too")
	press_f(h, r, c, gate)
	var t: int = h.tick_until(r, func() -> bool: return c.s.local.map_id == Config.MAP_DUNGEON2, 120)
	h._tick(r, 4)
	var arrival: Vector2 = DungeonGen.arrival_point(r.dungeon2.data)
	check(t < 120 and m.map_id == Config.MAP_DUNGEON2 and m.player.sim_position == arrival and c.s.local.player.sim_position == arrival,
		"tier 1: down at the second dungeon's arrival point (%s)" % c.s.local.player.sim_position)
	check(c.dungeon2.data != null and c.dungeon2.data.content_hash() == r.dungeon2.data.content_hash(), "with the host's second dungeon")
	check(_line_count(r.s, "travel slot=%d from=surface to=dungeon2" % m.slot) == 1, "the host logged the travel")
	var stairs: Vector2i = portal_near(r.dungeon2.data, arrival, Config.MAP_SURFACE)
	check(stairs != Walls.NO_CELL, "its stairs up are in reach of the arrival point")
	h._tick(r, Config.NET_OP_INTERVAL_TICKS)
	press_f(h, r, c, stairs)
	t = h.tick_until(r, func() -> bool: return c.s.local.map_id == Config.MAP_SURFACE, 120)
	h._tick(r, 4)
	check(t < 120 and m.player.sim_position == below and c.s.local.player.sim_position == below
		and below != r.surface.arrival_point(Config.MAP_DUNGEON), "up the stairs: south of entrance 2, not of entrance 1 (%s)" % m.player.sim_position)
	h.check_prediction("entrance 2", c)
	h._free_rig(r)


## The lines of session `s`'s log that contain `part`.
static func _line_count(s: NetCombatTest.CaptureSession, part: String) -> int:
	var n: int = 0
	for line: String in s.logged:
		n += 1 if line.contains(part) else 0
	return n


## A miner client's pickaxe swing beside a root digs it out (the host's Arena.dig_roots, offline Main's rule): the root takes dig_damage
## besides the blow, the ring of earth shows on every client there.
func _check_dig(h: KindsTest) -> void:
	var r: NetCombatTest.Rig = h._rig(PALADIN)
	await h.await_frames(1)
	var c: NetCombatTest.Client = h._join(r, 202, MINER, h.spot(r))
	var o: NetCombatTest.Client = h._join(r, 203, CLERIC, h.spot(r) + Vector2(20, 0))
	if not send_down(h, r, c) or not send_down(h, r, o):
		h._free_rig(r)
		return
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	var m: NetMember = h.hm(r, c)
	var at: Vector2i = Aim.feet_cell(m.player.sim_position) + Vector2i(2, 0)
	var root: HereticSim = a.spawn_heretic(Arena.spawn_feet(at), HereticSim.ROOT)
	root.hp = 500  # it outlives the dig: its HP shows what the dig took
	h._tick(r, 4)
	var hp: int = root.hp
	c.action = h.swing_at(centre_of(at))
	var t: int = h.tick_until(r, func() -> bool: return a.stat("roots_dug") > 0, 120)
	c.action = null
	h._tick(r, 6)
	check(t < 120 and hp - root.hp >= int(Config.HERETIC_KINDS[HereticSim.ROOT]["dig_damage"]), "the miner dug the root (%d HP)" % (hp - root.hp))
	check(_line_count(r.s, "roots_dug slot=%d map=2" % m.slot) >= 1, "the host logged it")
	for x: NetCombatTest.Client in [c, o]:
		var rings: int = 0
		for e: NetProtocol.ShotEvent in x.shot_events:
			rings += 1 if e.kind == NetProtocol.ShotEvent.Kind.BURST and e.sub == Arena.BurstKind.ROOT_DUG else 0
		check(rings >= 1, "%s: the ring of earth came" % x.s.local_class())
	h._free_rig(r)


## Pools on a client's map: a bloated body's pool lies in its data (as the host's arena puts it in the host's: Purify reads it); holy water on a
## pool with no corrupted tile is refused on the client while it has no pool there, and with the pool it goes: gone on every machine.
func _check_pools(h: KindsTest) -> void:
	var r: NetCombatTest.Rig = h._rig(PALADIN)
	await h.await_frames(1)
	var c: NetCombatTest.Client = h._join(r, 204, CLERIC, h.spot(r))
	var o: NetCombatTest.Client = h._join(r, 205, MINER, h.spot(r) + Vector2(20, 0))
	if not send_down(h, r, c) or not send_down(h, r, o):
		h._free_rig(r)
		return
	var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
	var m: NetMember = h.hm(r, c)
	# A bloated body's pool.
	var body: HereticSim = a.spawn_heretic(m.player.sim_position + Vector2(0, 48), HereticSim.BLOATED)
	a.stun_heretic(body, 100000)
	h._tick(r, 3)
	a.hit_heretic(body, 1000, 0)
	var t: int = h.tick_until(r, func() -> bool: return not a.pools.is_empty(), 120)
	h._tick(r, r.delay + 2)
	check(t < 120 and a.stat("bodies_burst") == 1, "the body burst (%s)" % a.stats)
	for x: NetCombatTest.Client in [c, o]:
		h.seen_now(r, x)  # its picture at the rig's time (a client samples every frame: SessionClient.draw_others), which keeps the data's pools
		check(x.dungeon2.data.pools == r.dungeon2.data.pools and x.dungeon2.data.pools.size() == 1,
			"%s: its pool lies in the client's map data (%s)" % [x.s.local_class(), x.dungeon2.data.pools])
	t = h.tick_until(r, func() -> bool: return a.pools.is_empty(), 1200)
	h._tick(r, r.delay + 2)
	h.seen_now(r, c)
	check(t < 1200 and c.dungeon2.data.pools.is_empty(), "it dries up there too")
	# A root's spit that ends in a bloated one (Config.SPIT_BURSTS_BLOATED): on a guest's machine it ends there too, it does not fly on through it.
	var way: Vector2 = Vector2.ZERO  # from the guest to where a root has an open line to him
	for turn: int in 16:
		var to: Vector2 = Vector2.DOWN.rotated(turn * TAU / 16)
		if range(10, 111, 10).all(func(px: int) -> bool: return Movement.can_stand(a.data, m.player.sim_position + to * px)):
			way = to
			break
	check(way != Vector2.ZERO, "setup: an open line to the guest")
	var root: HereticSim = a.spawn_heretic(m.player.sim_position + way * 110.0, HereticSim.ROOT)
	var belly: HereticSim = a.spawn_heretic(m.player.sim_position + way * 80.0, HereticSim.BLOATED)  # near the root: in the line to either of them
	a.stun_heretic(belly, 100000)
	var burst: int = a.stat("bodies_burst")
	var flew: int = 0
	var past: float = -INF
	# The guest sees all of it later than it happens (r.delay): he is watched till the body has burst, which is later still.
	t = 0
	while t < 400 and a.stat("bodies_burst") == burst:
		h._tick(r, 1)
		t += 1
		for b: BossFight.Bolt in h.seen_now(r, c).spits:
			flew += 1
			past = maxf(past, (belly.pos - b.pos).dot(way))
	check(t < 400 and a.stat("bolt_foe") == 1 and flew > 0, "setup: it spat, the guest saw it fly (%d ticks of it), and the body burst (%d ticks, %s)" % [flew, t, a.stats])
	check(past < 12.0, "the guest's ends in the bloated one (%.1f px past it)" % past)
	a.heretics.erase(root)
	a.heretics.erase(belly)
	t = h.tick_until(r, func() -> bool: return a.pools.is_empty() and a.spits.is_empty(), 1200)
	h._tick(r, r.delay + 2)
	h.seen_now(r, c)
	h.seen_now(r, o)
	check(t < 1200 and c.dungeon2.data.pools.is_empty(), "setup: and what it left is dry, on his machine too")
	# Holy water on a pool with no corrupted tile under it.
	var spot: Vector2i = Aim.feet_cell(m.player.sim_position) + Vector2i(0, 2)
	clean_around(r, spot, Config.HOLY_WATER_RADIUS_TILES + 2)
	h.give(m, Purify.HOLY_WATER, 2)
	h._tick(r, 4)
	var slot: int = h.slot_of(c.s.local.player.inventory, Purify.HOLY_WATER)
	h.press(r, null, c, h._select(slot))
	h._tick(r, 4)
	h.seen_now(r, c)
	h.press(r, null, c, h.click_at(centre_of(spot)))
	h._tick(r, 30)
	check(m.player.inventory.count_of(Purify.HOLY_WATER) == 2 and c.s.local.player.action_anim < 0, "no pool there yet: refused on the client")
	D2.put_pool(a, centre_of(spot))
	h._tick(r, r.delay + 2)
	h.seen_now(r, c)
	check(c.dungeon2.data.pools.size() == 1, "a pool on clean ground: on the client's map data")
	h.press(r, null, c, h.click_at(centre_of(spot)))
	t = h.tick_until(r, func() -> bool: return a.pools.is_empty(), 120)
	h._tick(r, r.delay + 2)
	check(t < 120 and a.stat("pools_cleansed") == 1 and m.player.inventory.count_of(Purify.HOLY_WATER) == 1, "the client's holy water took it away (%s)" % a.stats)
	check_eq([m.player.bottles_used, c.s.local.player.bottles_used], [1, 1], "one bottle poured, by the guest's own count too: the refused one is none")
	check(_line_count(r.s, "purify slot=%d map=2 what=holy_water" % m.slot) == 1 and _line_count(r.s, "pools=1") >= 1, "the host logged it (pools=1)")
	for x: NetCombatTest.Client in [c, o]:
		var seen: Arena = h.seen_now(r, x)
		var cleaned: int = 0
		for e: NetProtocol.ShotEvent in x.shot_events:
			cleaned += 1 if e.kind == NetProtocol.ShotEvent.Kind.BURST and e.sub == Arena.BurstKind.POOL_CLEAN else 0
		check(x.dungeon2.data.pools.is_empty() and seen.pools.is_empty() and cleaned == 1, "%s: gone, with its ring" % x.s.local_class())
	h._free_rig(r)


## A record of what client `c` and its host member do through a pool's pulses, a tick at a time.
class Watch:
	extends RefCounted
	var anims: Array[int] = []
	var ticks: Array[int] = []
	var hp: Array[int] = []
	var staggered: int = 0

	func note(c: NetCombatTest.Client, m: NetMember) -> void:
		anims.append(c.s.local.player.action_anim)
		ticks.append(c.s.local.player.action_tick)
		hp.append(m.player.vitals.hp)
		staggered += 1 if m.player.vitals.staggered() else 0

	## How often the client's action stopped or started over before its last tick.
	func cut() -> int:
		var n: int = 0
		for i: int in range(1, anims.size()):
			var was: int = anims[i - 1]
			if was < 0:
				continue
			var length: int = PlayerSim.action_ticks(was)
			var on: bool = anims[i] == was and ticks[i] == ticks[i - 1] + 1
			if not on and ticks[i - 1] < length - 1:
				n += 1
		return n

	## The ticks between the host's HP drops.
	func gaps() -> Array[int]:
		var out: Array[int] = []
		var last: int = -1
		for i: int in range(1, hp.size()):
			if hp[i] < hp[i - 1]:
				if last >= 0:
					out.append(i - last)
				last = i
		return out


## ● gameplay-design §7 R79 in a session (2-4b brings the first pools there; altar2's Arena._burn runs on the host): a client in silver armour in
## a pool swings on through the pulses (its action counts on one a tick and lands), dashes its whole way, purifies on time with its edits
## arriving, and loses HP at the pool's rhythm. No prediction code: an HP change is the reconcile's event branch, which skips the other
## counters, so "no corrections" would say nothing here; the action itself is watched. Control: tier-1 armour is staggered and cut off.
func _check_no_flinch(h: KindsTest) -> void:
	for armor: StringName in [&"armor_t2", &"armor_t1"]:
		var silver: bool = armor == &"armor_t2"
		var r: NetCombatTest.Rig = h._rig(PALADIN)
		r.delay = 3
		await h.await_frames(1)
		var c: NetCombatTest.Client = h._join(r, 206, PALADIN, h.spot(r))
		if not send_down(h, r, c):
			h._free_rig(r)
			return
		var a: Arena = r.host.arenas[Config.MAP_DUNGEON2]
		var m: NetMember = h.hm(r, c)
		m.player.inventory.wear(ItemStack.new(armor, 1, 0))
		m.inventory_dirty = true
		h._tick(r, r.delay * 2 + 2)
		var feet: Vector2 = m.player.sim_position
		D2.put_pool(a, feet)
		var pool: Arena.Fire = a.pools[0]
		pool.ticks = 100000  # it lies the whole check
		h._tick(r, r.delay + 2)
		# Swings through three pulses.
		var w: Watch = Watch.new()
		var attacks: int = m.combat.get("attacks", 0)
		c.action = h.swing_at(feet + Vector2(24, 0))
		for i: int in pool.interval * 3:
			h._tick(r)
			w.note(c, m)
		c.action = null
		h._tick(r, PlayerSim.action_ticks(RigData.Anim.SWORD) + r.delay * 2)
		var landed: int = m.combat.get("attacks", 0) - attacks
		var swings: int = pool.interval * 3 / PlayerSim.action_ticks(RigData.Anim.SWORD)
		if silver:
			check(w.cut() == 0 and w.staggered == 0, "silver: the swings count on through every pulse on the client (%d cut, %d staggered)" % [
				w.cut(), w.staggered])
			check(landed >= swings, "silver: and every swing lands on the host (%d of %d)" % [landed, swings])
			var gaps: Array[int] = w.gaps()
			check(gaps.size() >= 2 and gaps.count(pool.interval) == gaps.size(), "silver: HP falls at the pool's rhythm (%s)" % str(gaps))
		else:
			check(w.cut() > 0 and w.staggered > 0, "tier 1: a pulse staggers and cuts the swing (%d cut)" % w.cut())
		if not silver:
			h._free_rig(r)
			continue
		# A dash across it: its whole way.
		var way: Vector2i = Vector2i.ZERO
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var free: bool = true
			for k: int in range(1, 6):
				free = free and Movement.can_stand(r.dungeon2.data, m.player.sim_position + Vector2(d) * 10.0 * k)
			if free and way == Vector2i.ZERO:
				way = d
		var from: Vector2 = m.player.sim_position
		var dash: NetBot.Action = NetBot.Action.new()
		dash.dir = way
		dash.dash = true
		c.action = dash
		h._tick(r)
		c.action = null
		h._tick(r, Config.DASH_TICKS + r.delay * 2 + 4)
		var want: float = Config.DASH_SPEED * Config.DASH_TICKS / Config.NET_TICK_RATE
		check(way != Vector2i.ZERO and absf(m.player.sim_position.distance_to(from) - want) < 0.5
			and c.s.local.player.sim_position == m.player.sim_position, "silver: a dash in the pool goes its whole way (%.1f of %.1f px)" % [
			m.player.sim_position.distance_to(from), want])
		# Back on the pool's middle, the purification: on time, its edits on the client.
		m.player.teleport(feet)
		h._tick(r, r.delay * 2 + 4)
		var centre: Vector2i = Aim.feet_cell(feet)
		corrupt_around(r, centre, Config.PURIFY_RADIUS_TILES)
		h._tick(r, r.delay + 2)
		var ends: Array[String] = []
		m.player.channel_done.connect(func(_cell: Vector2i) -> void: ends.append("done@%d" % r.s.tick))
		m.player.channel_broken.connect(func(why: String) -> void: ends.append(why))
		var purified: int = r.host.purified
		var began: int = r.s.tick
		press_f(h, r, c, centre + Vector2i(3, 0))
		var t: int = h.tick_until(r, func() -> bool: return not ends.is_empty(), Config.PURIFY_CHANNEL_TICKS + 60)
		h._tick(r, r.delay * 2 + 2)
		check(ends.size() == 1 and ends[0].begins_with("done") and t <= Config.PURIFY_CHANNEL_TICKS + r.delay * 2 + 4,
			"silver: the purification in the pool ends on time (%s after %d ticks)" % [ends, t])
		check(r.host.purified > purified and c.dungeon2.data.content_hash() == r.dungeon2.data.content_hash()
			and Purify.corrupted_count(c.dungeon2.data) == Purify.corrupted_count(r.dungeon2.data), "silver: its edits came to the client (%d tiles)" % [
			r.host.purified - purified])
		note("no flinch: purification began at tick %d" % began)
		h._free_rig(r)


# --- the real session ---------------------------------------------------------------------------------------------------

## Seed 1 (Config.DEFAULT_SEED), checked against the generators before the session: entrance 2 on the surface (WorldRules.place_spread puts it
## there at the start; the host logs it), the tile below it, and in the second dungeon the arrival, the root's corrupted tile (40,40, a
## miner's dig from 39,40), the silver at 33,38 (its face tile 33,39 aimed at from 33,40: Walls.owner_of) and the bloated one's tile up the corridor in the north room (27,28: far
## from c1's way, 6 tiles from where c2 stops at 21,28, on one row).
const DEEP_ENTRANCE: Vector2i = Vector2i(12, 47)
const DEEP_BELOW: Vector2i = Vector2i(13, 48)
const DEEP_ARRIVAL: Vector2i = Vector2i(18, 39)
const DEEP_ROOT: Vector2i = Vector2i(40, 40)
const DEEP_SILVER: Vector2i = Vector2i(33, 38)
const DEEP_BLOATED: Vector2i = Vector2i(27, 28)
const DEEP_CLERIC_STOP: Vector2i = Vector2i(21, 28)
const DEEP_DOWN: String = "walkpath:13,48;aimat:13,47;pick;waitmap:1,dungeon2,300;mark:down;"
## The host's bot: it stays on the surface beside entrance 2 (--dungeon2 put it there).
const DEEP_HOST: String = "wait:60"
## c1 (miner, its pickaxe in the class slot): down, digs the root out, mines the silver, waits for c2 below.
const DEEP_C1: String = ("select:8;" + DEEP_DOWN + "walkpath:39,40;aimat:40,40;use:40;wait:20;mark:dug;walkpath:33,40;aimat:33,39;use:300;" +
	"wait:20;mark:mined;waitmap:2,dungeon2,2400;wait:60")
## c2 (cleric, two holy waters in slot 1, joins late): up at entrance 2 (c1 below), follows it down, walks up to the bloated one's room, waits
## for its pool, pours holy water on it.
const DEEP_C2: String = ("select:1;walkpath:13,48;mark:up;aimat:13,47;pick;waitmap:2,dungeon2,300;mark:down;walkpath:21,28;waitpool:1,900;" +
	"wait:40;aimpool;use:1;waitpool:0,300;mark:clean;wait:60")


## The layout DEEP_* names, on this build's generators (a changed generator fails here, not somewhere in the session).
func _deep_layout() -> bool:
	var below: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	var surface: WorldData = D2.surface(Config.DEFAULT_SEED)
	var ok: bool = check(SurfaceGen.entrance2_rect(surface).position == DEEP_ENTRANCE, "deep: entrance 2 at %s (%s)" % [DEEP_ENTRANCE,
		SurfaceGen.entrance2_rect(surface)])
	ok = check(Aim.feet_cell(DungeonGen.arrival_point(below)) == DEEP_ARRIVAL and Walls.ore_at(below, DEEP_SILVER) == Walls.ORE_SILVER
		and Purify.is_corrupted(below, DEEP_ROOT) and not Walls.is_wall(below, DEEP_ROOT + Vector2i.LEFT)
		and Walls.is_face(below, DEEP_SILVER + Vector2i.DOWN) and Movement.can_stand(below, centre_of(DEEP_SILVER + Vector2i(0, 2)))
		and not Walls.is_wall(below, DEEP_BLOATED)
		and not Walls.is_wall(below, DEEP_CLERIC_STOP), "deep: the second dungeon's tiles are as the scripts think") and ok
	var row: bool = true
	for x: int in range(DEEP_CLERIC_STOP.x, DEEP_BLOATED.x + 1):
		row = row and not Walls.is_wall(below, Vector2i(x, DEEP_BLOATED.y))
	return check(row, "deep: an open row from the cleric's stop to the bloated one") and ok


## See the file comment: the host (paladin, --dungeon2) on the surface, c1 (miner) and the late c2 (cleric) in the second dungeon. The host
## runs the spread (not --test-no-spread: entrance 2 comes with it); spawns and creatures are off; the test heretics are a root and a bloated one.
func _session_deep() -> void:
	if not _deep_layout():
		return
	var dir: String = _session_dir("deep")
	var port: int = _port()
	if not check(port > 0, "deep: free port"):
		return
	var quiet: Array = ["--net-out=" + dir, "--net-timeout=150", "--test-no-spawns", "--test-no-creatures"]
	var host: Instance = _launch_plain(dir, "host", [], quiet + ["--net-name=host", "--host=%d" % port, "--net-start=1", "--net-expect=2",
		"--class=paladin", "--dungeon2", "--test-dungeon2-heretic=%d,%d/%d,%d" % [DEEP_ROOT.x, DEEP_ROOT.y, DEEP_BLOATED.x, DEEP_BLOATED.y],
		"--test-heretic-kind=root,bloated", "--bot=" + DEEP_HOST])
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "deep: host listens"):
		await _reap()
		return
	var c1: Instance = _launch_plain(dir, "c1", [], quiet + ["--net-name=c1", "--join=127.0.0.1:%d" % port, "--class=miner", "--bot=" + DEEP_C1])
	if not check(await _wait_files([dir.path_join("c1.mined.marker")], 60.0), "deep: c1 went down entrance 2, dug and mined"):
		await _reap()
		return
	var c2: Instance = _launch_plain(dir, "c2", [], quiet + ["--net-name=c2", "--join=127.0.0.1:%d" % port, "--class=cleric",
		"--give=holy_water:2", "--bot=" + DEEP_C2])
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json"), dir.path_join("c2.json")], 120.0),
		"deep: every instance wrote its result")
	await _reap()
	if not _load_results(dir, [host, c1, c2]):
		return
	_expect_codes("deep", {host: 0, c1: 0, c2: 0})
	_check_agreement("deep", host, [c1, c2], 3)
	var s1: int = roundi(_num(c1.result, "slot"))
	var s2: int = roundi(_num(c2.result, "slot"))
	var host_log: PackedStringArray = _log_lines(host)
	check(_count_lines(host_log, "entrance2 placed at=%d,%d" % [DEEP_ENTRANCE.x, DEEP_ENTRANCE.y]) == 1, "deep: the host put entrance 2 where the scripts go")
	check(roundi(_num(host.result, "map")) == Config.MAP_SURFACE and roundi(_num(c1.result, "map")) == Config.MAP_DUNGEON2
		and roundi(_num(c2.result, "map")) == Config.MAP_DUNGEON2, "deep: the host ends on the surface, both clients in the second dungeon")
	for slot: int in [s1, s2]:
		check_eq(_count_lines(host_log, "travel slot=%d from=surface to=dungeon2" % slot), 1, "deep: slot %d went down entrance 2 once" % slot)
	# The second dungeon the same on all three at the end (_check_agreement: each client's map = the host's; here the two clients' too).
	var d2: String = str(Config.MAP_DUNGEON2)
	var hd: Dictionary = _map_of(host.result, d2)
	var hash2: String = str(hd.get("hash", "?"))
	check(not hd.is_empty() and str(_map_of(c1.result, d2).get("hash", "")) == hash2 and str(_map_of(c2.result, d2).get("hash", "")) == hash2,
		"deep: the second dungeon's world hash is the host's on both clients (%s)" % hash2.left(12))
	# What happened below: the root dug out, the silver mined (seen live by c1), the pool cleansed, nothing left lying.
	var hc: Dictionary = host.result.get("combat", {})
	var a2: Dictionary = _map_of(hc, d2)
	check(_num(a2, "roots_dug") == 1.0 and _num(a2, "pools_cleansed") == 1.0 and _num(a2, "pools") == 0.0 and _num(a2, "alive") == 0.0,
		"deep: the root dug out, the pool cleansed, nothing left (%s)" % a2)
	check(_count_lines(host_log, "roots_dug slot=%d map=2 n=1" % s1) == 1, "deep: the host logged c1's dig")
	var cleansed: String = _line_with(host_log, "purify slot=%d map=2 what=holy_water" % s2)
	check(cleansed.contains("pools=1"), "deep: c2's holy water took the pool (%s)" % cleansed)
	var silver: String = "edit wall %d,%d=0 " % [DEEP_SILVER.x, DEEP_SILVER.y]
	check(_count_lines(host_log, silver) == 1 and _count_lines(_log_lines(c1), silver) == 1, "deep: c1 mined the silver out, live on its machine")
	for inst: Instance in [host, c1, c2]:
		check_eq(_num(_map_of(inst.result, d2), "pools", -1.0), 0.0, "deep/%s: no pool in its second dungeon at the end" % inst.name)
	# c2 on the surface while c1 was below: no batch of the second dungeon came to it; below it draws c1.
	var up: Dictionary = _marker(dir, "c2", "up")
	check(roundi(_num(up, "map")) == Config.MAP_SURFACE and _seen_map(up, s1) == Config.MAP_DUNGEON2 and not _seen_drawn(up, s1)
		and _num(up, "other_map", -1.0) == 0.0, "deep/c2: up at entrance 2 with c1 below: not drawn, and no batch of its map came (%s)" % up)
	var down: Dictionary = _marker(dir, "c2", "down")
	check(roundi(_num(down, "map")) == Config.MAP_DUNGEON2 and _seen_drawn(down, s1), "deep/c2: below it draws c1 %s" % down)
	var entry: Dictionary = _stream_for(host, c2, "map", Config.MAP_DUNGEON2)
	check(_num(entry, "edit_position") >= 2.0, "deep/c2: its map entry held c1's edits so far (%s)" % entry.get("edit_position"))
