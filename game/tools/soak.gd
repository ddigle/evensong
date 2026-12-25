extends SceneTree
## fix/soak-1211: long soak runs of the real game (scenes/main.tscn, every view and the real tick order) to find what short tests miss:
## errors that come after hours, growing node / object counts or memory, growing tick time, saves that do not load again.
##
##   godot --headless --fixed-fps 60 --path game --script res://tools/soak.gd -- --soak=<surface|dungeon|session> [--soak-minutes=30]
##         [--soak-sample=3600] [--soak-seed=1] [--soak-pad (then no --bot): with a controller's events alone, tools/pad_hands.gd] --bot=wait:1 <the game's own flags: --world --character --class --save-dir
##         --host / --join ...>
##
## The game reads its own flags from the same command line (CliOptions.current: the --soak ones are unknown to it and ignored). --bot=wait:1
## makes the local player a bot's; a director here gives that bot one short script after another (NetBot.parse, the bot language the tests
## use), chosen from what the game has now: surface = farm, build and take down, the merchant, hunt, fight at night, chop, pray, a trip down
## and back; dungeon = mine, fight, the boss, travel between the three maps; session = all of these but the shop, the crafting and the chest,
## and getting a downed friend up (a client's inventory is the host's, so no direct item keeping there: give the tools with --give). Offline only, the director keeps the bag usable (tools into the hotbar, junk out of a
## full bag) and, in a boss fight, the player's HP above KEEP_HP_PCT (scene keeping, as Bench does).
## --fixed-fps 60 runs the game clock as fast as the machine allows; a session must run in real time (the host's input gate counts it).
##
## Prints "EVENSONG_SOAK sample ..." every --soak-sample ticks (default one game minute): objects, nodes, orphan nodes, resources, static
## memory (debug builds), frame time (mean / max in the window), the game's own counts; "EVENSONG_SOAK act ..." per script; in a session
## "EVENSONG_SOAK world map=<m> edits=<n> hash=<h>" whenever a map's edit log grew (the host's and every client's lines with the same map and
## count must have the same hash); "start" and "done" carry every map's hash; at the end
## "EVENSONG_SOAK done ..." and the window's close (Main.request_close: the saves, a client leaves its host, the game quits).

const TPS: int = 60
## PROVISIONAL (soak only): the director gives a script up after this many ticks (a walk that cannot get there).
const ACT_LIMIT_TICKS: int = 6000
## PROVISIONAL (soak only): in a boss fight the player's HP goes back to full below this percent of the max (Bench's scene keeping).
const KEEP_HP_PCT: int = 70
## PROVISIONAL (soak only): the bag is emptied of junk below this many free slots.
const KEEP_FREE_SLOTS: int = 3
## How far the searches for targets look from the player (tiles walked), and the most tiles one search looks at.
const SEARCH_STEPS: int = 60
const SEARCH_MAX: int = 40000
## PROVISIONAL (soak only): a mine walk gives up after this many ticks (50 s, about 225 tiles at Config.WALK_SPEED: across a dungeon).
const MINE_WALK_TICKS: int = 3000
## A frame longer than this (the director's time left out) is logged with what was going on, at most SLOW_FRAMES_LOGGED times a run.
const SLOW_FRAME_USEC: int = 50000
const SLOW_FRAMES_LOGGED: int = 200
const TOOLS: Array[StringName] = [&"hoe", &"watering_can", &"sickle", &"axe", &"pickaxe", &"stone_wall", &"lantern"]
## The stations the craft activity looks for (a placeable value and the item that puts one down).
const STATIONS: Dictionary[int, StringName] = {WorldData.PLACEABLE_WORKBENCH: &"workbench", WorldData.PLACEABLE_ANVIL: &"anvil",
	WorldData.PLACEABLE_ALCHEMY: &"alchemy_table", WorldData.PLACEABLE_RELIC: &"relic_bench",
	WorldData.PLACEABLE_CIRCLE: &"magic_circle"}
## What the craft activity carries offline (scene keeping), so that some rows can be made.
const CRAFT_STUFF: Dictionary[StringName, int] = {&"stone_a": 10, &"planks": 6, &"ingot_iron": 3, &"ingot_copper": 3, &"ore_copper": 4,
	&"ore_iron": 4, &"wild_healing": 6, &"herb_clump": 4, &"mushroom_a": 3,
	&"crystal_fire": 2, &"crystal_ice": 2}

var mode: String = "surface"
var minutes: int = 30
var sample_ticks: int = TPS * 60
var soak_seed: int = 1
var acts: PackedStringArray = []
var pad: bool = false
var probe: Probe


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--soak":
				mode = value
			"--soak-minutes":
				minutes = maxi(1, value.to_int())
			"--soak-sample":
				sample_ticks = maxi(60, value.to_int())
			"--soak-seed":
				soak_seed = value.to_int()
			"--soak-pad":
				pad = true
			"--soak-acts":
				acts = value.split(",", false)
	if not ["surface", "dungeon", "session"].has(mode):
		push_error("soak: unknown --soak=%s" % mode)
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	probe = Probe.new()
	probe.soak = self
	probe.mode = mode
	probe.minutes = minutes
	probe.sample_ticks = sample_ticks
	probe.soak_seed = soak_seed
	probe.acts = acts
	probe.pad = pad
	root.add_child.call_deferred(probe)


## Times every frame and steps the director before the game's own nodes each tick.
class Probe:
	extends Node
	var soak: SceneTree
	var mode: String = ""
	var minutes: int = 0
	var sample_ticks: int = 0
	var soak_seed: int = 0
	var acts: PackedStringArray = []
	var pad: bool = false
	var hands: PadHands = null
	var pad_bot: NetBot = null
	var main: Main = null
	var director: Director = null
	var ticks: int = 0
	var end_ticks: int = 0
	var closing: bool = false
	var _last_usec: int = 0
	var _frames: int = 0
	var _sum_usec: int = 0
	var _max_usec: int = 0
	## The director's own time since the last frame was timed (left out of the frame times: its searches are the soak's, not the game's).
	var _director_usec: int = 0
	var _director_max_usec: int = 0
	var _slow_frames: int = 0
	var _samples: int = 0
	var _first_objects: int = -1
	var _first_nodes: int = -1
	var _wall_start: int = 0
	## Session: map id -> the edits its last "world" line was printed at.
	var _hashed: Dictionary[int, int] = {}

	func _ready() -> void:
		process_priority = -1000
		process_physics_priority = -1000
		_wall_start = Time.get_ticks_msec()

	func _physics_process(_delta: float) -> void:
		if main == null:
			var m: Main = soak.current_scene as Main
			if m == null or m.player == null or not is_instance_valid(m.player) or not pad and _bot(m) == null:
				return
			main = m
			if pad:
				hands = PadHands.new(m)
				pad_bot = NetBot.new()
				pad_bot.parse("wait:1")
			end_ticks = minutes * 60 * TPS
			director = Director.new(main, mode, soak_seed)
			director.only = acts
			print("EVENSONG_SOAK start mode=%s minutes=%d class=%s map=%s role=%s worlds=%s" % [mode, minutes, main.player.class_id(),
				Config.MAP_NAMES[main.current_map], NetSession.ROLE_NAMES[main.net.role], world_hashes()])
		if closing or not is_instance_valid(main) or main.player == null or not is_instance_valid(main.player):
			return
		ticks += 1
		var t0: int = Time.get_ticks_usec()
		if not pad:
			director.step(_bot(main))
		else:
			_by_hand()
		var spent: int = Time.get_ticks_usec() - t0
		_director_usec += spent
		_director_max_usec = maxi(_director_max_usec, spent)
		if ticks % sample_ticks == 0:
			_sample()
		if ticks >= end_ticks:
			closing = true
			print("EVENSONG_SOAK done ticks=%d wall_s=%.0f worlds=%s %s" % [ticks, (Time.get_ticks_msec() - _wall_start) / 1000.0,
				world_hashes(), director.summary() + ("" if hands == null else " taps=%d lost=%s" % [hands.taps, hands.lost])])
			main.request_close()

	## --soak-pad: the director's bot plays through a controller. It waits while the hands walk a window or press.
	func _by_hand() -> void:
		hands.step()
		if hands.busy():
			return
		director.step(pad_bot)
		main.tell_bot(pad_bot)
		hands.act(pad_bot.step(main.player.sim_position))

	## Every map's content hash: a world closed and opened again starts with the ones it was done with.
	func world_hashes() -> String:
		var out: PackedStringArray = []
		for id: int in main.worlds:
			if main.worlds[id].data != null:
				out.append("%d:%s" % [id, main.worlds[id].data.content_hash().left(12)])
		return "/".join(out)

	## Session: this machine's world after each batch of edits, for comparing the machines afterwards.
	func _hash_worlds() -> void:
		for id: int in main.worlds:
			var elog: EditLog = main.net.log_for(id)
			if elog == null or main.worlds[id].data == null or _hashed.get(id, -1) == elog.size():
				continue
			_hashed[id] = elog.size()
			print("EVENSONG_SOAK world map=%d edits=%d hash=%s" % [id, elog.size(), main.worlds[id].data.content_hash().left(12)])

	func _process(_delta: float) -> void:
		if main != null and is_instance_valid(main) and not closing and main.net != null and main.net.role != NetSession.Role.OFFLINE:
			_hash_worlds()
		var now: int = Time.get_ticks_usec()
		if _last_usec > 0:
			var d: int = now - _last_usec - _director_usec
			_frames += 1
			_sum_usec += d
			_max_usec = maxi(_max_usec, d)
			if d > SLOW_FRAME_USEC and ticks > TPS * 10 and main != null and is_instance_valid(main):
				_slow_frames += 1
				if _slow_frames <= SLOW_FRAMES_LOGGED:
					print("EVENSONG_SOAK slow frame ms=%.1f t_min=%.2f map=%s act=%s" % [d / 1000.0, ticks / float(TPS * 60),
						Config.MAP_NAMES[main.current_map], director.act if director != null else "-"])
		_last_usec = now
		_director_usec = 0

	static func _bot(m: Main) -> NetBot:
		if m.net != null and m.net.role != NetSession.Role.OFFLINE:
			return m.net.bots.bot if m.net.bots != null else null
		return m.bot

	func _sample() -> void:
		_samples += 1
		var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		if _first_objects < 0:
			_first_objects = objects
			_first_nodes = nodes
		var p: Player = main.player
		var drops: int = 0
		var heretics: PackedStringArray = []
		for id: int in main.worlds:
			if main.worlds[id].data != null:  # a client's dungeon before the host sent it
				drops += main.worlds[id].data.drops.size()
		var arenas: Dictionary[int, Arena] = main.arenas
		if main.net.role == NetSession.Role.HOST:
			arenas = main.net.host.arenas
		var fx: int = 0
		var bufs: int = 0
		for id: int in arenas:
			var a: Arena = arenas[id]
			var elites: int = 0
			for h: HereticSim in a.heretics:
				elites += 1 if h.elite else 0
			heretics.append("%d" % a.heretics.size() + ("e%d" % elites if elites > 0 else ""))
			fx += a.shots.size() + a.flasks.size() + a.splashes.size() + a.bursts.size() + a.strikes.size() + a.zones.size() \
				+ a.fires.size() + a.pools.size() + a.bolts.size() + a.spits.size() + a.bombs.size()
			bufs += a.shot_events.size() + a.hits.size() + a.drops_due.size()
			if a.herd != null:
				bufs += a.herd.edits.size() + a.herd.kills.size()
		# perf [7]'s blocked-cell bytes against the layers (a write around WorldData.set_value would leave them stale)
		for id: int in main.worlds:
			if main.worlds[id].data != null and not main.worlds[id].data.blocked_grid_fresh():
				push_error("soak: stale blocked bytes on %s at t_min=%.1f" % [Config.MAP_NAMES[id], ticks / float(TPS * 60)])
		var herd: int = -1
		if arenas.has(Config.MAP_SURFACE) and arenas[Config.MAP_SURFACE].herd != null:
			herd = arenas[Config.MAP_SURFACE].herd.list.size()
		var edits: PackedStringArray = []
		if main.net.role != NetSession.Role.OFFLINE:
			for id: int in main.worlds:
				var elog: EditLog = main.net.log_for(id)
				if elog != null:
					edits.append("%d" % elog.size())
		print(("EVENSONG_SOAK sample n=%d t_min=%.1f map=%s hour=%s objects=%d (%+d) nodes=%d (%+d) orphans=%d resources=%d mem_mb=%.1f " +
			"frame_ms=%.2f/%.1f frames=%d director_max_ms=%.1f slow=%d heretics=%s fx=%d bufs=%d herd=%d drops=%d edits=%s hp=%d life=%d slots_free=%d world_ticks=%d act=%s") % [
			_samples, ticks / float(TPS * 60), Config.MAP_NAMES[main.current_map], DayClock.PHASE_NAMES[main.day_clock.phase()],
			objects, objects - _first_objects, nodes, nodes - _first_nodes,
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			_sum_usec / 1000.0 / maxf(_frames, 1), _max_usec / 1000.0, _frames, _director_max_usec / 1000.0, _slow_frames, "/".join(heretics), fx, bufs, herd, drops, "/".join(edits),
			p.vitals.hp, p.vitals.life, p.inventory.free_slots(), main.world_ticks, director.act])
		_frames = 0
		_sum_usec = 0
		_max_usec = 0
		_director_max_usec = 0


## Chooses the bot's next short script from what the game has now.
class Director:
	extends RefCounted
	var main: Main
	var mode: String
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var act: String = "-"
	var act_ticks: int = 0
	var act_map: int = -1
	var turn: int = 0
	var counts: Dictionary[String, int] = {}
	var gave_up: Dictionary[String, int] = {}
	var keeps: Dictionary[String, int] = {}
	## Pieces this director put down (taken down again by a later build).
	var built: Array[Vector2i] = []
	## Dungeon mode: the next map to go to after the current one (surface in between).
	var trip_to: int = Config.MAP_DUNGEON2
	## --soak-acts: only these activities (debugging a director script); empty = all.
	var only: PackedStringArray = []
	## Mine acts that broke plain rock (no ore in the open on that map).
	var rock_digs: int = 0

	func _init(p_main: Main, p_mode: String, s: int) -> void:
		main = p_main
		mode = p_mode
		rng.seed = s

	func summary() -> String:
		return "acts=%s gave_up=%s keeps=%s rock_digs=%d" % [counts, gave_up, keeps, rock_digs]

	func offline() -> bool:
		return main.net.role == NetSession.Role.OFFLINE

	func step(b: NetBot) -> void:
		if b == null:
			return
		act_ticks += 1
		if offline():
			_keep()
		var moved: bool = act_map >= 0 and main.current_map != act_map and act != "travel"
		if not b.finished and act_ticks < ACT_LIMIT_TICKS and not moved:
			return
		if not b.finished:
			gave_up[act] = gave_up.get(act, 0) + 1
		_next(b)

	func _next(b: NetBot) -> void:
		var script: String = ""
		var tries: int = 0
		while script.is_empty() and tries < 6:
			tries += 1
			var want: String = _choose()
			script = _script_for(want)
			if not script.is_empty():
				act = want
		if script.is_empty():
			act = "wander"
			script = _wander()
		if script.is_empty():
			act = "wait"
			script = "wait:120"
		if main.shop_open() or main.chest_open() or main.crafting_open():
			script = "tab;wait:5;" + script  # a panel left open holds the player still: Tab closes it, as a person would
		var err: String = b.parse(script)
		if not err.is_empty():
			push_error("soak: bad script for %s: %s (%s)" % [act, err, script])
			b.parse("wait:60")
		counts[act] = counts.get(act, 0) + 1
		print("EVENSONG_SOAK act %s map=%s at=%d,%d hp=%d script=%s" % [act, Config.MAP_NAMES[main.current_map], feet_cell().x, feet_cell().y,
			main.player.vitals.hp, script.left(240)])
		act_ticks = 0
		act_map = main.current_map
		turn += 1

	func _choose() -> String:
		if not only.is_empty():
			return only[rng.randi() % only.size()]
		var night: bool = main.day_clock.phase() == DayClock.Phase.NIGHT
		var on_surface: bool = main.current_map == Config.MAP_SURFACE
		match mode:
			"surface":
				var below: PackedStringArray = ["mine", "fight", "travel"]
				if not on_surface:
					return below[rng.randi() % below.size()]
				if night and rng.randf() < 0.5:
					return "fight"
				var pool: PackedStringArray = ["farm", "build", "shop", "hunt", "chop", "pray", "wander", "fight", "travel", "farm", "craft",
					"chest", "drink", "talk", "talk", "raise"]
				return pool[rng.randi() % pool.size()]
			"dungeon":
				if on_surface:
					return "travel"
				var f: BossFight = main.boss_fight()
				if f != null and f.sim != null and f.sim.alive() and rng.randf() < 0.35:
					return "boss"
				var dpool: PackedStringArray = ["mine", "mine", "mine", "fight", "boss", "travel"]
				return dpool[rng.randi() % dpool.size()]
		if not main.net.bots.downed_here().is_empty() and main.player.vitals.life == Vitals.Life.ALIVE:
			return "revive"
		var spool: PackedStringArray = ["wander", "fight", "travel", "mine", "travel", "boss", "boss"]
		if on_surface:
			spool = ["wander", "fight", "travel", "hunt", "farm", "build", "chop", "pray"]
		return spool[rng.randi() % spool.size()]

	func _script_for(what: String) -> String:
		match what:
			"farm":
				return _farm()
			"build":
				return _build()
			"shop":
				return _shop()
			"hunt":
				return "%saimprey;hunt:900,0,%d;wait:20;pick:3" % [_weapon(), _reach_px()]
			"fight":
				# the class's skills too (keys 2, 1, 3, R toward the nearest heretic), between rounds of the basic attack
				var px: int = _reach_px()
				return "%saimfoe;skill:2;fight:300,0,%d;skill:1;fight:300,0,%d;skill:3;wait:5;skill:r;fight:300,0,%d;wait:20;pick:3" % [
					_weapon(), px, px, px]
			"chop":
				return _chop()
			"pray":
				return _pray()
			"wander":
				return _wander()
			"travel":
				return _travel()
			"mine":
				return _mine()
			"boss":
				return _boss()
			"craft":
				return _craft()
			"chest":
				return _chest()
			"drink":
				return _drink()
			"talk":
				return _talk()
			"raise":
				return _raise()
			"revive":
				return "walkdown;hold:%d" % (Config.REVIVE_TICKS + 30)
		return ""

	# --- what the game has now

	func data() -> WorldData:
		return main.current_world().data

	func feet_cell() -> Vector2i:
		return Aim.feet_cell(main.player.sim_position)

	static func standable(d: WorldData, c: Vector2i) -> bool:
		return d.in_bounds(c) and Movement.can_stand(d, (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE)

	static func feet_at(c: Vector2i) -> Vector2:
		return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE

	## Tiles the player can walk to (4-way, as walkpath) within SEARCH_STEPS, with their distance.
	func reachable(steps: int = SEARCH_STEPS) -> Dictionary[Vector2i, int]:
		var d: WorldData = data()
		var from: Vector2i = feet_cell()
		var out: Dictionary[Vector2i, int] = {from: 0}
		var queue: Array[Vector2i] = [from]
		var i: int = 0
		while i < queue.size() and out.size() < SEARCH_MAX:
			var c: Vector2i = queue[i]
			i += 1
			if out[c] >= steps:
				continue
			for step: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = c + step
				if out.has(n) or not standable(d, n):
					continue
				out[n] = out[c] + 1
				queue.append(n)
		return out

	## [stand tile, target tile] pairs for every target the player can reach a 4-way neighbour of, nearest first, at most `limit`.
	func approaches(targets: Array[Vector2i], limit: int, near: Dictionary[Vector2i, int]) -> Array[Array]:
		var scored: Array[Array] = []
		for t: Vector2i in targets:
			var best: Vector2i = Vector2i(-1, -1)
			var best_d: int = 1 << 30
			for step: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = t + step
				if near.has(n) and near[n] < best_d:
					best_d = near[n]
					best = n
			if best_d < (1 << 30):
				scored.append([best_d, best, t])
		scored.sort_custom(func(a: Array, b: Array) -> bool:
			var da: int = a[0]
			var db: int = b[0]
			return da < db)
		var out: Array[Array] = []
		var used: Dictionary[Vector2i, bool] = {}
		for s: Array in scored:
			var t: Vector2i = s[2]
			if used.has(t):
				continue
			used[t] = true
			out.append([s[1], t])
			if out.size() >= limit:
				break
		return out

	func cells_with(layer: int, pred: Callable, near: Dictionary[Vector2i, int]) -> Array[Vector2i]:
		var d: WorldData = data()
		var seen: Dictionary[Vector2i, bool] = {}
		var out: Array[Vector2i] = []
		for c: Vector2i in near:
			for step: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = c + step
				if seen.has(n) or not d.in_bounds(n):
					continue
				seen[n] = true
				if pred.call(d.get_value(layer, n)):
					out.append(n)
		return out

	## Whether a stack is something the director may sell or throw away (not a tool, a weapon, armour, a potion or a build piece).
	static func junk(st: ItemStack) -> bool:
		if st == null or TOOLS.has(st.id):
			return false
		var k: int = ItemDB.get_def(st.id).kind
		return k == ItemDB.Kind.MATERIAL or k == ItemDB.Kind.GATHERABLE or k == ItemDB.Kind.FOOD

	## "select:<slot>;" for the hotbar slot of the class's weapon (or any weapon), "" when the hotbar has none.
	func _weapon() -> String:
		var inv: Inventory = main.player.inventory
		var own: StringName = Config.CLASS_WEAPONS.get(main.player.class_id(), &"")
		var any: int = 0
		for i: int in Config.HOTBAR_SLOTS:
			var st: ItemStack = inv.stack_at(i)
			if st == null or not Config.WEAPON_ATTACKS.has(st.id):
				continue
			if st.id == own:
				return "select:%d;" % (i + 1)
			if any == 0:
				any = i + 1
		return "select:%d;" % any if any > 0 else ""

	func _reach_px() -> int:
		var own: StringName = Config.CLASS_WEAPONS.get(main.player.class_id(), &"")
		var melee: bool = Config.WEAPON_ATTACKS.has(own) and Combat.attack_for(own).kind == Combat.Kind.MELEE
		return 20 if melee else 90

	## The 1-based hotbar slot of item `id` (0 = not in the hotbar). Offline, the director puts it there first (scene keeping).
	func slot_of(id: StringName, count: int = 1) -> int:
		var inv: Inventory = main.player.inventory
		if offline() and inv.count_of(id) < count:
			inv.add(id, count - inv.count_of(id))
			keeps["give"] = keeps.get("give", 0) + 1
		var hot: int = Config.HOTBAR_SLOTS
		for i: int in inv.size():
			var st: ItemStack = inv.stack_at(i)
			if st == null or st.id != id:
				continue
			if i < hot:
				return i + 1
			if not offline():
				return 0
			# offline: into the hotbar, on a slot that holds none of the tools (never the class weapon's last slot)
			for h: int in hot - 1:
				var o: ItemStack = inv.stack_at(h)
				if o == null or not TOOLS.has(o.id):
					inv.move(i, h)
					keeps["hotbar"] = keeps.get("hotbar", 0) + 1
					return h + 1
			return 0
		return 0

	## Offline scene keeping: HP in boss fights, a bag with room.
	func _keep() -> void:
		var p: Player = main.player
		if act == "boss" and p.vitals.alive() and p.vitals.hp * 100 < Config.PLAYER_HP_MAX * KEEP_HP_PCT:
			p.vitals.hp = Config.PLAYER_HP_MAX
			keeps["hp"] = keeps.get("hp", 0) + 1
		if act_ticks % 600 == 0 and p.inventory.free_slots() < KEEP_FREE_SLOTS:
			var inv: Inventory = p.inventory
			for i: int in range(inv.size() - 1, Config.HOTBAR_SLOTS - 1, -1):
				var st: ItemStack = inv.stack_at(i)
				if junk(st):
					inv.remove(i, st.count)
					keeps["junk"] = keeps.get("junk", 0) + 1
					if inv.free_slots() >= KEEP_FREE_SLOTS + 3:
						break

	# --- the activities

	func _wander() -> String:
		var near: Dictionary[Vector2i, int] = reachable()
		var far: Array[Vector2i] = []
		for c: Vector2i in near:
			if near[c] >= 8 and near[c] <= 30:
				far.append(c)
		if far.is_empty():
			return ""
		var t: Vector2i = far[rng.randi() % far.size()]
		return "walkpath:%d,%d,1800;wait:%d" % [t.x, t.y, 30 + rng.randi() % 120]

	func _travel() -> String:
		var d: WorldData = data()
		var want: Array[int] = []
		match main.current_map:
			Config.MAP_SURFACE:
				var to: int = Config.MAP_DUNGEON
				if mode == "dungeon":
					to = trip_to
					trip_to = Config.MAP_DUNGEON if trip_to == Config.MAP_DUNGEON2 else Config.MAP_DUNGEON2
				elif rng.randf() < 0.5:
					to = Config.MAP_DUNGEON2
				if to == Config.MAP_DUNGEON2 and not d.entrance2_open():
					to = Config.MAP_DUNGEON
				want.append(WorldData.PLACEABLE_ENTRANCE2 if to == Config.MAP_DUNGEON2 else WorldData.PLACEABLE_ENTRANCE)
			_:
				want.append(WorldData.PLACEABLE_EXIT)
		var portals: Array[Vector2i] = []
		for x: int in d.size.x:
			for y: int in d.size.y:
				if want.has(d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))):
					portals.append(Vector2i(x, y))
		if portals.is_empty():
			return ""
		var from: Vector2i = feet_cell()
		portals.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
		for t: Vector2i in portals:
			for step: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				var n: Vector2i = t + step
				if standable(d, n) and (n == from or not NetBot.find_path(d, from, n).is_empty()):
					return "walkpath:%d,%d,3000;aimat:%d,%d;wait:5;pick;wait:90" % [n.x, n.y, t.x, t.y]
		return ""

	## Mine: the ore the class breaks, nearest walk first, anywhere the player can walk on this map, hit beside its wall or at its face (the
	## blocked tile under a wall: a hit there lands on the wall, Walls.owner_of). Review (soak-1211): a 180-minute miner run mined out the ore
	## in the open (its world kept 3 and 8 ores: buried, or open only at a face, which the director did not look at) and then hardly mined;
	## with none in the open it breaks plain rock, toward the nearest buried ore if one is left, so the mining path keeps running for hours.
	func _mine() -> String:
		if main.current_map == Config.MAP_SURFACE:
			return ""
		var slot: int = slot_of(&"pickaxe")
		if slot == 0:
			return ""
		var near: Dictionary[Vector2i, int] = reachable(SEARCH_MAX)
		var d: WorldData = data()
		var cap: int = Mining.hardness_cap(main.player.class_id())
		var ores: Array[Vector2i] = []
		var rock: Array[Vector2i] = []
		for x: int in d.size.x:
			for y: int in d.size.y:
				var c: Vector2i = Vector2i(x, y)
				var h: int = Walls.hardness(d, c)
				if h <= 0 or h > cap:
					continue
				if Walls.ore_at(d, c) != Walls.ORE_NONE:
					ores.append(c)
				else:
					rock.append(c)
		var plan: Array[Array] = hits(ores, 3, near)
		if plan.is_empty():
			var open: Array[Array] = hits(rock, rock.size(), near)
			if open.is_empty():
				return ""
			var pick: Array = open[rng.randi() % mini(open.size(), 4)]  # no ore left at all: rock near the player
			if not ores.is_empty():
				var from: Vector2i = feet_cell()
				ores.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
				var best: int = 1 << 30
				for a: Array in open:
					var aim: Vector2i = a[1]
					var w: Vector2i = Walls.owner_of(d, aim)
					if w.distance_squared_to(ores[0]) < best:
						best = w.distance_squared_to(ores[0])
						pick = a
			plan = [pick]
			rock_digs += 1
		var out: PackedStringArray = ["select:%d" % slot]
		for a: Array in plan:
			var n: Vector2i = a[0]
			var t: Vector2i = a[1]
			out.append("walkpath:%d,%d,%d;aimat:%d,%d;use:240;wait:10;pick" % [n.x, n.y, MINE_WALK_TICKS, t.x, t.y])
		return ";".join(out)

	## [stand tile, aim tile] for each of `walls` the player can hit from a tile it walks to (beside the wall, or beside its face), nearest
	## walk first, one per wall, at most `limit`.
	func hits(walls: Array[Vector2i], limit: int, near: Dictionary[Vector2i, int]) -> Array[Array]:
		var d: WorldData = data()
		var aims: Array[Vector2i] = []
		for w: Vector2i in walls:
			aims.append(w)
			if Walls.is_face(d, w + Vector2i(0, 1)):
				aims.append(w + Vector2i(0, 1))
		var out: Array[Array] = []
		var seen: Dictionary[Vector2i, bool] = {}
		for a: Array in approaches(aims, aims.size(), near):
			var aim: Vector2i = a[1]
			var w: Vector2i = Walls.owner_of(d, aim)
			if seen.has(w):
				continue
			seen[w] = true
			out.append(a)
			if out.size() >= limit:
				break
		return out

	func _farm() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE:
			return ""
		var p: Player = main.player
		var hoe: int = slot_of(&"hoe")
		var seed_id: StringName = &"seed_poison" if p.class_id() == Potions.HERB_CLASS else &"seed_healing"
		var seed: int = slot_of(seed_id, 4)
		var can: int = slot_of(&"watering_can")
		var sickle: int = slot_of(&"sickle")
		if hoe == 0 or seed == 0 or can == 0 or sickle == 0:
			return ""
		var near: Dictionary[Vector2i, int] = reachable()
		var out: PackedStringArray = []
		# fields first: harvest the ripe ones, water the dry ones, plant bare soil
		var fields: Array[Vector2i] = Farming.field_cells(d)
		var plan: Array[Array] = approaches(fields, 4, near)
		for a: Array in plan:
			var n: Vector2i = a[0]
			var t: Vector2i = a[1]
			var f: Farming.Field = Farming.field_at(d, t)
			if f == null:
				continue
			var feet: Vector2 = feet_at(n)
			out.append("walkpath:%d,%d,1800;aimat:%d,%d" % [n.x, n.y, t.x, t.y])
			if Farming.harvest_refusal(d, feet, t).is_empty():
				out.append("select:%d;use:2;wait:40;pick" % sickle)
			elif f.kind == Farming.KIND_NONE and not f.withered:
				out.append("select:%d;use:2;wait:30;select:%d;use:2;wait:40" % [seed, can])
			elif not f.wet and not f.withered:
				out.append("select:%d;use:2;wait:40" % can)
		# new soil: till up to two lit grass tiles near the altar
		var grass: Array[Vector2i] = []
		for c: Vector2i in near:
			for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0)]:
				var t: Vector2i = c + step
				if Farming.till_refusal(d, feet_at(c), t).is_empty():
					grass.append(t)
		if fields.size() < 12:
			for a: Array in approaches(grass, 2, near):
				var n: Vector2i = a[0]
				var t: Vector2i = a[1]
				out.append("walkpath:%d,%d,1800;aimat:%d,%d;select:%d;use:2;wait:40;select:%d;use:2;wait:30;select:%d;use:2;wait:40" % [
					n.x, n.y, t.x, t.y, hoe, seed, can])
		return ";".join(out)

	func _build() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE:
			return ""
		var out: PackedStringArray = []
		var near: Dictionary[Vector2i, int] = reachable()
		if built.size() >= 4 or (not built.is_empty() and rng.randf() < 0.4):
			# take the director's pieces down again (right-click)
			var mine: Array[Vector2i] = []
			for c: Vector2i in built:
				if d.get_value(WorldData.Layer.WALL, c) != 0 or d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_LANTERN \
						or d.has_floor_piece(c):
					mine.append(c)
			built.clear()
			for a: Array in approaches(mine, 6, near):
				var n: Vector2i = a[0]
				var t: Vector2i = a[1]
				out.append("walkpath:%d,%d,1800;aimat:%d,%d;wreck;wait:30;pick:3" % [n.x, n.y, t.x, t.y])
			return ";".join(out)
		var pieces: Array[StringName] = [&"stone_wall", &"stone_wall", &"lantern", &"stone_floor", &"door"]
		var id: StringName = pieces[rng.randi() % pieces.size()]
		var slot: int = slot_of(id, 3)
		if slot == 0:
			return ""
		var spots: Array[Vector2i] = []
		for c: Vector2i in near:
			if near[c] < 3 or near[c] > 14:
				continue
			var t: Vector2i = c + Vector2i(1, 0)
			if Building.refusal(d, feet_at(c), id, t, 3).is_empty():
				spots.append(t)
		if spots.is_empty():
			return ""
		var t0: Vector2i = spots[rng.randi() % spots.size()]
		var n0: Vector2i = t0 - Vector2i(1, 0)
		out.append("select:%d;walkpath:%d,%d,1800;aimat:%d,%d;use:2;wait:30" % [slot, n0.x, n0.y, t0.x, t0.y])
		built.append(t0)
		return ";".join(out)

	func _shop() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE:
			return ""
		var m: Vector2i = Merchant.tile_of(d)
		if m.x < 0:
			return ""
		var near: Dictionary[Vector2i, int] = reachable()
		var targets: Array[Vector2i] = [m]
		var plan: Array[Array] = approaches(targets, 1, near)
		if plan.is_empty():
			return ""
		var n: Vector2i = plan[0][0]
		var inv: Inventory = main.player.inventory
		if offline() and Shop.money_in(inv) < 40 and rng.randf() < 0.5:
			inv.add(ItemDB.MONEY, 40)
			keeps["money"] = keeps.get("money", 0) + 1
		var out: PackedStringArray = ["walkpath:%d,%d,1800;aimat:%d,%d;wait:5;pick;wait:20" % [n.x, n.y, m.x, m.y]]
		for i: int in inv.size():
			var st: ItemStack = inv.stack_at(i)
			if junk(st) and Shop.sell_refusal(inv, i, true).is_empty():
				out.append("sell:%d,all;wait:10" % (i + 1))
				break
		out.append("buy:%d;wait:10;buy:%d;wait:10" % [1 + rng.randi() % Shop.offers().size(), 1 + rng.randi() % Shop.offers().size()])
		out.append("tab;wait:5;move:0,1,40")
		return ";".join(out)

	func _chop() -> String:
		var d: WorldData = data()
		var slot: int = slot_of(&"axe")
		if slot == 0:
			return ""
		var near: Dictionary[Vector2i, int] = reachable()
		var trees: Array[Vector2i] = cells_with(WorldData.Layer.PLACEABLE, func(v: int) -> bool: return v == WorldData.PLACEABLE_TREE, near)
		var plan: Array[Array] = approaches(trees, 1, near)
		if plan.is_empty():
			return ""
		var n: Vector2i = plan[0][0]
		var t: Vector2i = plan[0][1]
		return "select:%d;walkpath:%d,%d,1800;aimat:%d,%d;use:400;wait:20;pick:5" % [slot, n.x, n.y, t.x, t.y]

	func _pray() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE or d.altar_rect.size == Vector2i.ZERO:
			return ""
		var cells: Array[Vector2i] = []
		for x: int in range(d.altar_rect.position.x, d.altar_rect.end.x):
			for y: int in range(d.altar_rect.position.y, d.altar_rect.end.y):
				cells.append(Vector2i(x, y))
		var plan: Array[Array] = approaches(cells, 1, reachable())
		if plan.is_empty():
			return ""
		var n: Vector2i = plan[0][0]
		var t: Vector2i = plan[0][1]
		return "walkpath:%d,%d,1800;aimat:%d,%d;wait:5;pray;wait:5;answer:auto;waitprayer:idle,2400;wait:30" % [n.x, n.y, t.x, t.y]

	func _boss() -> String:
		var f: BossFight = main.boss_fight()
		if f == null or f.sim == null or not f.sim.alive() or main.current_map == Config.MAP_SURFACE:
			return ""
		var home: Vector2i = f.room.home_tile
		var d: WorldData = data()
		var near: Dictionary[Vector2i, int] = reachable()
		var best: Vector2i = Vector2i(-1, -1)
		var best_d: int = 1 << 30
		for c: Vector2i in near:
			if f.room.holds(feet_at(c)) and c.distance_squared_to(home) >= 9 and near[c] < best_d:
				best = c
				best_d = near[c]
		if best.x < 0:
			# the room is farther than the search: walk toward it (walkpath finds the whole way)
			for r: int in range(3, 6):
				for step: Vector2i in [Vector2i(0, r), Vector2i(0, -r), Vector2i(r, 0), Vector2i(-r, 0)]:
					if best.x < 0 and standable(d, home + step):
						best = home + step
		if best.x < 0:
			return ""
		return "walkpath:%d,%d,4000;%saimboss;skill:2;bossfight:2500,%d;skill:1;skill:3;bossfight:2500,%d;wait:30;pick:5" % [best.x, best.y,
			_weapon(), _reach_px() - 6, _reach_px() - 6]


	## A station near the player (or one put down from the bag first), its crafting panel (Tab), three rows, Tab again.
	func _craft() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE or not offline():
			return ""
		var inv: Inventory = main.player.inventory
		for id: StringName in CRAFT_STUFF:
			if inv.count_of(id) < CRAFT_STUFF[id] and inv.free_slots() > KEEP_FREE_SLOTS:
				inv.add(id, CRAFT_STUFF[id] - inv.count_of(id))
		var near: Dictionary[Vector2i, int] = reachable()
		var stations: Array[Vector2i] = cells_with(WorldData.Layer.PLACEABLE, func(v: int) -> bool: return STATIONS.has(v), near)
		var plan: Array[Array] = approaches(stations, 1, near)
		if plan.is_empty() or (stations.size() < 8 and rng.randf() < 0.2):
			# put one down (the use of a placeable item on a free tile next to a walkable one)
			var kinds: Array[int] = STATIONS.keys()
			var value: int = kinds[rng.randi() % kinds.size()]
			var slot: int = slot_of(STATIONS[value])
			if slot == 0:
				return ""
			for c: Vector2i in near:
				if near[c] < 2 or near[c] > 10:
					continue
				var t: Vector2i = c + Vector2i(0, -1)
				if WorldItems.place_refusal(d, feet_at(c), value, t).is_empty():
					return "select:%d;walkpath:%d,%d,1800;aimat:%d,%d;use:2;wait:30;tab;wait:10;craft:1;wait:10;craft:2;wait:10;craft:3;wait:10;tab" % [
						slot, c.x, c.y, t.x, t.y]
			return ""
		var n: Vector2i = plan[0][0]
		var s: Vector2i = plan[0][1]
		return "walkpath:%d,%d,1800;aimat:%d,%d;wait:5;tab;wait:10;craft:1;wait:10;craft:2;wait:10;craft:%d;wait:10;tab" % [n.x, n.y, s.x, s.y,
			1 + rng.randi() % 6]

	## A storage chest (put down first when none is near): open it (F), store a stack, take the first slot back, close it (Tab).
	func _chest() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE or not offline():
			return ""
		var near: Dictionary[Vector2i, int] = reachable()
		var chests: Array[Vector2i] = cells_with(WorldData.Layer.PLACEABLE, func(v: int) -> bool: return v == WorldData.PLACEABLE_CHEST, near)
		var plan: Array[Array] = approaches(chests, 1, near)
		var inv: Inventory = main.player.inventory
		var store: int = 0
		for i: int in range(Config.HOTBAR_SLOTS, inv.size()):
			if junk(inv.stack_at(i)):
				store = i + 1
				break
		var moves: String = ("store:%d;wait:10;" % store if store > 0 else "") + "take:1;wait:10;tab"
		if plan.is_empty():
			var slot: int = slot_of(&"storage_chest")
			if slot == 0:
				return ""
			for c: Vector2i in near:
				if near[c] < 2 or near[c] > 10:
					continue
				var t: Vector2i = c + Vector2i(0, -1)
				if WorldItems.place_refusal(d, feet_at(c), WorldData.PLACEABLE_CHEST, t).is_empty():
					return "select:%d;walkpath:%d,%d,1800;aimat:%d,%d;use:2;wait:30;pick;wait:20;%s" % [slot, c.x, c.y, t.x, t.y, moves]
			return ""
		var n: Vector2i = plan[0][0]
		var t2: Vector2i = plan[0][1]
		return "walkpath:%d,%d,1800;aimat:%d,%d;wait:5;pick;wait:20;%s" % [n.x, n.y, t2.x, t2.y, moves]

	## R92: up to the nearest villager outdoors, F three times (its line, the day's request, handing it over: the director puts what the request
	## asks for into the bag now and then).
	func _talk() -> String:
		var d: WorldData = data()
		if d.map_id != Config.MAP_SURFACE or not offline() or main.folk == null or main.world_progress() == null:
			return ""
		var from: Vector2 = main.player.sim_position
		var who: VillagerView = null
		for v: VillagerView in main.folk.views:
			if v.visible and (who == null or v.position.distance_to(from) < who.position.distance_to(from)):
				who = v
		if who == null:
			return ""
		var wp: WorldProgress = main.world_progress()
		var id: StringName = main.folk.plans[main.folk.views.find(who)].id
		var r: VillagerTalk.Request = VillagerTalk.request(id, d.world_seed, wp.day, wp.day_tier)
		if r != null and rng.randf() < 0.7 and main.player.inventory.free_slots() > KEEP_FREE_SLOTS:
			main.player.inventory.add(r.item, r.count)
			keeps["request"] = keeps.get("request", 0) + 1
		var near: Dictionary[Vector2i, int] = reachable()
		var at: Vector2i = Aim.feet_cell(who.position)
		var best: Vector2i = Vector2i(-1, -1)
		for c: Vector2i in near:
			if best.x < 0 or feet_at(c).distance_to(who.position) < feet_at(best).distance_to(who.position):
				best = c
		if best.x < 0:
			return ""
		return "walkpath:%d,%d,1800;aimat:%d,%d;wait:5;pick;wait:40;pick;wait:40;pick;wait:20" % [best.x, best.y, at.x, at.y]

	## R79, R92: the altar one tier up at a relic bench, as a player does it (the director puts the relic, and a bench if none is near, into the
	## bag): the village grows while the game runs.
	func _raise() -> String:
		var d: WorldData = data()
		var wp: WorldProgress = main.world_progress()
		if d.map_id != Config.MAP_SURFACE or not offline() or wp == null or not wp.can_raise():
			return ""
		var inv: Inventory = main.player.inventory
		var relic: StringName = Config.BOSS_RELIC if wp.altar_tier == 0 else Config.SAINT_RELIC
		if inv.count_of(relic) == 0 and inv.add(relic, 1) > 0:
			return ""
		var near: Dictionary[Vector2i, int] = reachable()
		var benches: Array[Vector2i] = cells_with(WorldData.Layer.PLACEABLE, func(v: int) -> bool: return v == WorldData.PLACEABLE_RELIC, near)
		var row: int = 0
		var want: StringName = Config.ALTAR_UPGRADE if wp.altar_tier == 0 else Config.ALTAR_UPGRADE2
		var shown: Array[Crafting.Recipe] = Crafting.shown_recipes(Crafting.RELIC, inv)
		for i: int in shown.size():
			if shown[i].id == want:
				row = i + 1
		if row == 0:
			return ""
		var plan: Array[Array] = approaches(benches, 1, near)
		if not plan.is_empty():
			var n: Vector2i = plan[0][0]
			var b: Vector2i = plan[0][1]
			return "walkpath:%d,%d,1800;aimat:%d,%d;wait:5;tab;wait:10;craft:%d;wait:200;tab" % [n.x, n.y, b.x, b.y, row]
		var slot: int = slot_of(&"relic_bench")
		if slot == 0:
			return ""
		for c: Vector2i in near:
			var t: Vector2i = c + Vector2i(0, -1)
			if near[c] >= 2 and WorldItems.place_refusal(d, feet_at(c), WorldData.PLACEABLE_RELIC, t).is_empty():
				return "select:%d;walkpath:%d,%d,1800;aimat:%d,%d;use:2;wait:30;tab;wait:10;craft:%d;wait:200;tab" % [slot, c.x, c.y, t.x, t.y, row]
		return ""

	## A potion: drunk (use), or thrown by the herbalist (key 1 toward a heretic or the ground ahead).
	func _drink() -> String:
		if not offline():
			return ""
		var ids: Array[StringName] = [&"potion_healing", &"potion_buff"]
		if main.player.class_id() == Potions.HERB_CLASS:
			ids.append(&"potion_poison")
		var id: StringName = ids[rng.randi() % ids.size()]
		var slot: int = slot_of(id, 2)
		if slot == 0:
			return ""
		if main.player.class_id() == Potions.HERB_CLASS and rng.randf() < 0.5:
			return "select:%d;aimfoe;throw;wait:40;aim:24,0;throw;wait:40;aim:off" % slot
		return "select:%d;aim:off;use:2;wait:60" % slot
