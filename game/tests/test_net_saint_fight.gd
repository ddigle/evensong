extends "res://tests/test_net_session.gd"
## 2-4c: the corrupted saint in a real session (separate processes over localhost ENet, like tests/test_net_leader.gd; the session's helpers
## and checks are tests/test_net_session.gd's; tests/test_net_saint.gd runs the one-process checks). Seed 1, heretic spawns off, creatures off,
## the spread on and fast. A file of its own: it stays inside the runner's time limit per file.
##   saint  the host (paladin, --boss2: entrance 2 open, the host beside the saint's room, every member ready) waits there; c1 (cleric), c2
##          (miner) and c3 (archer) go down entrance 2. With all four below the host walks into the room: it wakes for four (its HP x4,
##          ● gameplay-design §9 "인원수 스케일"). c3 goes back up the stairs; the host kills it (--test-boss-hp) with c1 and c2 still below.
##          Then: one saint_relic for each of the three on its map, none for c3 on the surface (and their characters written with it); the
##          world's flag on every machine; c1's and c2's own mirror of it (the saint, woke for four, lying dead); entrance 2's spread stopped
##          while the other sources go on; the world file the host wrote holds it
##          dead, and a game that opens that file has it lying dead.
## The runner flags of test_net_session.gd apply (--net-exe, --net-keep).

const SAINT_WORLD: String = "saintw"
## Seed 1's saint room (BossRoom.for_saint(1): (36,15) 15 x 11, home (43,21), doors (50,20) (50,21) (36,23) (36,24)): the host starts outside
## its east door (51,20) and walks to a tile inside; c1 and c2 wait outside its west door; the second dungeon's way up is the exit at (17,38)
## above the arrival tile (18,39); entrance 2 is at (12,47) on the surface (test_net_deep.gd's DEEP_*).
const HOST_START: Vector2i = Vector2i(51, 20)
const IN_ROOM: Vector2i = Vector2i(47, 20)
const EXIT_UP: Vector2i = Vector2i(18, 38)
const DOWN: String = "walkpath:13,48;aimat:13,47;pick;waitmap:2,dungeon2,900;"
const HOST: String = ("waitmap:4,dungeon2,4200;walkpath:47,20;waitboss:awake,300;mark:woke;waitmap:1,surface,900;aimboss;" +
	"bossfight:2400,14;waitboss:dead,600;aim:off;mark:dead;wait:300")
const C1: String = DOWN + "walkpath:31,23;mark:below;wait:30"
const C2: String = DOWN + "walkpath:31,24;mark:below;wait:30"
const C3: String = DOWN + "mark:below;waitmap:4,dungeon2,4200;wait:180;aimat:18,38;pick;waitmap:1,surface,600;mark:up;wait:30"
## The saint's HP when it wakes (its max HP is the four's): low, so the host alone kills it before it is downed.
const TEST_HP: int = 150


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
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("saint_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	var t0: int = Time.get_ticks_msec()
	if _layout():
		await _session_saint()
	_check_logs()
	note("the saint session took %.1f s; run folder %s" % [(Time.get_ticks_msec() - t0) / 1000.0,
		_run_dir if (_keep or not failures.is_empty()) else "(removed)"])
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	return failures


## The tiles the scripts name, on this build's generators (a changed generator fails here, not somewhere in the session).
func _layout() -> bool:
	var below: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	var room: BossRoom.Layout = BossRoom.for_saint(Config.DEFAULT_SEED)
	return check(Main.outside_door(room, below) == HOST_START and room.walk.has_point(IN_ROOM) and Movement.can_stand(below, Arena.spawn_feet(IN_ROOM))
		and DungeonGen.exit_rect(below).has_point(EXIT_UP) and Aim.feet_cell(DungeonGen.arrival_point(below)) == EXIT_UP + Vector2i.DOWN
		and not Walls.is_wall(below, Vector2i(31, 23)) and not Walls.is_wall(below, Vector2i(31, 24)) and not room.walk.has_point(Vector2i(31, 23)),
		"saint: the second dungeon's tiles are as the scripts think")


## How many of `item` the character `name` of save folder `root` carries (none reads: -1).
static func _held(root: String, name: String, item: StringName) -> int:
	var r: CharacterSave.Result = CharacterSave.load_from(SaveStore.new(root).character_path(name))
	if not r.ok():
		return -1
	var n: int = 0
	for st: ItemStack in r.character.stacks:
		if st != null and st.id == item:
			n += st.count
	return n


## Source `zone`'s part of a spread description (CorruptionSpread.describe: "clock=a/b <source>; <source>; ..."), "" when none.
static func _source(described: String, zone: int) -> String:
	for part: String in described.split("; "):
		if part.contains(" zone=%d " % zone):
			return part
	return ""


## The taken counts of every source but `zone`'s, summed.
static func _others_taken(described: String, zone: int) -> int:
	var n: int = 0
	for part: String in described.split("; "):
		if not part.contains(" zone=%d " % zone):
			n += maxi(_int_after(part, "taken="), 0)
	return n


func _session_saint() -> void:
	var dir: String = _session_dir("saint")
	var port: int = _port()
	if not check(port > 0, "saint: free port"):
		return
	var dev: Dictionary[String, String] = {}
	for name: String in ["host", "c1", "c2", "c3"]:
		dev[name] = dir.path_join("dev_" + name)
	var quiet: Array = ["--net-out=" + dir, "--net-timeout=110", "--test-no-spawns", "--test-no-creatures"]
	var host: Instance = _launch_plain(dir, "host", [], quiet + ["--net-name=host", "--host=%d" % port, "--net-start=3", "--net-expect=3",
		"--class=paladin", "--boss2", "--boss2-gear=silver", "--test-boss-hp=%d" % TEST_HP, "--spread-fast", "--world=" + SAINT_WORLD,
		"--character=hs", "--save-dir=" + dev["host"], "--bot=" + HOST])
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "saint: host listens"):
		await _reap()
		return
	var clients: Array[Instance] = []
	for row: Array in [["c1", "cleric", C1], ["c2", "miner", C2], ["c3", "archer", C3]]:
		var name: String = row[0]
		clients.append(_launch_plain(dir, name, [], quiet + ["--net-name=" + name, "--join=127.0.0.1:%d" % port, "--class=" + str(row[1]),
			"--character=%ss" % name, "--save-dir=" + dev[name], "--bot=" + str(row[2])]))
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json"), dir.path_join("c2.json"), dir.path_join("c3.json")], 110.0),
		"saint: every instance wrote its result")
	await _reap()
	var c1: Instance = clients[0]
	var c2: Instance = clients[1]
	var c3: Instance = clients[2]
	if not _load_results(dir, [host, c1, c2, c3]):
		return
	_expect_codes("saint", {host: 0, c1: 0, c2: 0, c3: 0})
	_check_agreement("saint", host, clients, 4)
	var lines: PackedStringArray = _log_lines(host)
	check(_line_with(lines, "host boss2 test at=%d,%d" % [HOST_START.x, HOST_START.y]).length() > 0, "saint: --boss2 put the host beside its room")
	var woke: String = _line_with(lines, "host boss2 woke ")
	check(woke.contains("players=4 hp=%d " % BossSim.hp_of(BossSim.SAINT, 4)), "saint: it woke for the four, its HP scaled by them (%s)" % woke)
	var killed: String = _line_with(lines, "host boss2 killed by=")
	check(killed.contains("by=paladin players=3"), "saint: the host killed it with three on its map (%s)" % killed)
	var s3: int = roundi(_num(c3.result, "slot"))
	check(roundi(_num(c3.result, "map")) == Config.MAP_SURFACE and _first_line(lines, "travel slot=%d from=dungeon2 to=surface" % s3) >= 0
		and _first_line(lines, "travel slot=%d from=dungeon2 to=surface" % s3) < _first_line(lines, "host boss2 killed by="),
		"saint: c3 went up the stairs before the kill")
	# One relic for each of the three below, none for c3 (● §5 "보스 드롭은 인원수만큼"; plan §4: those elsewhere get none).
	check_eq(_count_lines(lines, "host relic slot="), 3, "saint: three relic lines")
	check_eq(_count_lines(lines, " given=1 dropped=0 held=1 item=saint_relic"), 3, "saint: one saint_relic each, into the bag")
	check_eq(_count_lines(lines, "host relic slot=%d " % s3), 0, "saint: none for c3 on the surface")
	var players: Array = host.result.get("players", [])
	for p: Dictionary in players:
		var slot: int = roundi(_num(p, "slot"))
		check_eq(str(p.get("inventory", "")).contains("saint_relic x1"), slot != s3, "saint: slot %d %s a saint_relic on the host" % [slot,
			"holds" if slot != s3 else "does not hold"])
	# Their characters: written with it when the host's inventory brought it (Main._tick_progress_saves), c3's never.
	for c: Instance in [c1, c2, c3]:
		var got: bool = c != c3
		check_eq(_count_lines(_log_lines(c), "EVENSONG_SAVE character saved name=%ss why=relic" % c.name), 1 if got else 0,
			"saint/%s: %s" % [c.name, "its character written when the relic came" if got else "no relic, no such write"])
		check_eq(_held(dev[c.name], c.name + "s", Config.SAINT_RELIC), 1 if got else 0,
			"saint/%s: its character file holds %s" % [c.name, "the relic" if got else "none"])
	for inst: Instance in [host, c1, c2, c3]:
		var b: Dictionary = inst.result.get("boss", {})
		check(str(b.get("progress", "")).contains("boss2_defeated=true") and not str(b.get("progress", "")).contains("boss_defeated=true "),
			"saint/%s: the world's flag (%s)" % [inst.name, b.get("progress", "")])
	var hb: Dictionary = host.result.get("boss", {})
	var b2: Dictionary = hb.get("boss2", {})
	check_eq(str(b2.get("state", "")), "dead", "saint: dead on the host")
	# c1 and c2 stayed on its map: their own mirror is the saint, it woke for the four there too, and it lies dead.
	for c: Instance in [c1, c2]:
		var cb: Dictionary = c.result.get("boss", {})
		check(str(cb.get("who", "")) == String(BossSim.SAINT) and str(cb.get("drawn", "")) == "dead" and roundi(_num(cb, "hp_max")) == BossSim.hp_of(
			BossSim.SAINT, 4), "saint/%s: its mirror is the saint, woke for four, lies dead (%s %s %s)" % [c.name, cb.get("who", ""), cb.get("drawn", ""),
			cb.get("hp_max", "")])
	# The spread: entrance 2 took land until the kill and none after it; the other sources went on.
	var at_kill: String = _line_with(lines, "host spread boss2 killed tick=")
	var at_end: String = str(hb.get("spread", ""))
	var zone: int = CorruptionSpread.ENTRANCE2_ZONE
	var e2_kill: int = _int_after(_source(at_kill, zone), "taken=")
	var e2_end: int = _int_after(_source(at_end, zone), "taken=")
	check(e2_kill > 0 and e2_end == e2_kill and _source(at_end, zone).ends_with(" stopped"),
		"saint: entrance 2 spread until the kill (%d tiles) and not after it (%d, %s)" % [e2_kill, e2_end, _source(at_end, zone)])
	check(_others_taken(at_end, zone) > _others_taken(at_kill, zone), "saint: the other sources went on (%d -> %d tiles)" % [
		_others_taken(at_kill, zone), _others_taken(at_end, zone)])
	# The world the host wrote: the saint dead in BOS2 and the flag; opened again it lies dead.
	var saved: WorldSave.Saved = WorldSave.load_from(SaveStore.new(dev["host"]).world_path(SAINT_WORLD))
	if check(saved.ok() and saved.fitted.is_empty() and saved.boss2 != null and saved.maps.has(Config.MAP_DUNGEON2),
			"saint: the host's world file reads, with the saint (%s)" % saved.error):
		check(saved.boss2.state == WorldSave.BOSS_DEAD and WorldProgress.boss2_dead(saved.maps[Config.MAP_SURFACE]),
			"saint: the file holds it dead and the flag")
		var d: WorldData = saved.maps[Config.MAP_DUNGEON2]
		d.progress = saved.maps[Config.MAP_SURFACE].progress
		var a: Arena = Arena.new()
		a.setup(d, saved.world_seed)
		a.boss = BossFight.new()
		a.boss.setup_for(a, Config.MAP_DUNGEON2, saved.world_seed)
		WorldSave.apply_boss(a.boss, saved.boss2)
		check(a.boss.saint() and a.boss.defeated(), "saint: opened again it lies dead")
	note("saint: %s; %s; host boss2 stats %s" % [woke, killed, b2.get("stats", {})])
