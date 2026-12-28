extends "res://tests/test_net_session.gd"
## M13b: saving in real sessions (separate processes over localhost ENet, like tests/test_net_session.gd, whose helpers and checks this file
## uses; tests/test_net_saves.gd runs the one-process checks, tests/test_net_quartet.gd four players). Seed 1, spawns off, creatures off.
## Every instance has its own save folder (--save-dir: each one is "a device"), all inside the run folder: nothing is written to the
## person's %APPDATA%\Evensong\saves.
##   keep  phase 1: the host (paladin) makes the world "keepw" and its character "hostc". c1 brings the saved archer "bob" (a file the test
##         writes: money, fine herbs, a worn bow, worn armour) and c2 makes the new cleric "cara". The host drops 5 stones beside c1, who picks
##         them up and leaves (bob is written from the host's inventory message, the host writes the world as it leaves); c3 tries to join
##         with the archer "dup" while bob is in and is refused as class_taken (the classes taken in its line, its file untouched); bob joins
##         again (c1b, the archer's class free again) with the 5 stones, picks the wild herb at 47,51; the host drops 3 stones nobody takes,
##         tills a tile (debug edit) and finishes (the world and hostc written once more).
##         phase 2: the host restarts with --world=keepw --character=hostc (no --class: hostc's) and opens the world as phase 1 left it (the
##         same content hash); bob (c1c) and cara (c2b) rejoin a loaded world with what they had; bob leaves, the host quits by its own
##         timeout while cara is in: cara loses the host and writes herself (host_lost), the host writes the world (ended).
##   hours (2-4a, run by tests/test_net_keep2.gd with close since R83)  a world played alone (its hour, its spread with a hurt shrine, a priest and an elite crossbow) hosted for some seconds with a
##         client, written by the host, opened alone again: the hour and the spread went on both times, the shrine and the heretics are as they
##         were.
##   mined (2-4b, run by tests/test_net_mined.gd: each file stays inside the runner's time limit per file)  a world played alone with its
##         second dungeon mined (a silver tile out), a root there and a hurt saint, hosted: a client goes down entrance 2 and mines the next
##         silver tile out; the host writes the world (both tiles out, the root and the saint as they were; 2-4c: the saint's clock went on,
##         the host runs it), which is opened alone again.
## The runner flags of test_net_session.gd apply (--net-exe, --net-keep; --net-sessions=keep).

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const SpreadTest := preload("res://tests/test_spread.gd")
const D2 := preload("res://tests/test_dungeon2.gd")
const KEEP_WORLD: String = "keepw"
## Where the host drops the stones c1 picks up (c1 stands east of it), and the 3 that stay (west).
const KEEP_DROP: Vector2i = Vector2i(63, 53)
const KEEP_STAY: Vector2i = Vector2i(60, 53)
const KEEP_HOST: String = ("select:1;wait:20;walkto:63,52;aimat:63,53;wait:30;drop:5;mark:dropped;wait:60;walkto:60,52;aimat:60,53;drop:3;" +
	"mark:stays;wait:10;" + EDIT + ";mark:edited;wait:120")
const KEEP_C1: String = "walkto:66,50;walkto:64,53;aimat:63,53;pick:420;wait:30;mark:picked;wait:10;leave"
const KEEP_C1B: String = "walkto:48,50;aimat:47,51;pick;wait:30;mark:herb;wait:30"
const KEEP_C2: String = "move:-1,0,30;wait:30;move:1,0,30;wait:60"
## M13 review (inflight): the clients' slow link (--net-lag round trip: their input frames and, --test-lag-inventory, the host's inventory
## messages each half of it late), their scripts, and the host's (it puts c3, slot 3, down).
const FLIGHT_LAG_MS: int = 300
const FLIGHT_C1: String = "select:1;wait:30;aim:16,0;drop:20;leave"
const FLIGHT_C2: String = "select:1;wait:30;aim:16,0;drop:3;wait:3;drop:3;wait:3;drop:3;close;wait:3;drop:3;wait:3;drop:3"
const FLIGHT_C3: String = "waitlife:down,900;leave"
const FLIGHT_HOST: String = "wait:60;hurt:3,100;wait:40;hurt:3,100;wait:40;hurt:3,100;wait:240"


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
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("keep_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	var t0: int = Time.get_ticks_msec()
	var only_arg: String = args.get("net-sessions", "")
	var only: PackedStringArray = only_arg.split(",", false)
	if only.is_empty() or only.has("keep"):
		await _session_keep()
	if only.has("close"):
		await _session_close()  # by default tests/test_net_keep2.gd runs it (R83: the file ran 120 s, the runner's limit)
	if only.is_empty() or only.has("inflight"):
		await _session_inflight()
	if only.has("hours"):
		await _session_hours()  # by default tests/test_net_keep2.gd
	if only.has("mined"):
		await _session_mined()  # by default tests/test_net_mined.gd runs it
	_check_logs()
	note("keep sessions took %.1f s; run folder %s" % [(Time.get_ticks_msec() - t0) / 1000.0,
		_run_dir if (_keep or not failures.is_empty()) else "(removed)"])
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	return failures


## A character written into `root` as its game would (CharacterSave's file).
static func write_character(root: String, c: CharacterSave.Sheet) -> String:
	var store: SaveStore = SaveStore.new(root)
	var path: String = store.character_path(c.name)
	var err: String = SaveStore.write_atomic(path, CharacterSave.encode(c), false)
	return err if not err.is_empty() else path


## The character `name` of the folder `root` as the game reads it (null: none reads).
static func read_character(root: String, name: String) -> CharacterSave.Sheet:
	var r: CharacterSave.Result = CharacterSave.load_from(SaveStore.new(root).character_path(name))
	return r.character if r.ok() else null


## A character of `class_id` named `name` holding its class weapon in the start slot (as a new one does), plus `extra` ([id, count, grade,
## durability] rows into the first slots) and worn armour with `armor_left` points (-1 = none).
static func make_character(name: String, class_id: String, extra: Array = [], armor_left: int = -1) -> CharacterSave.Sheet:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = name
	c.class_id = class_id
	var weapon: StringName = Combat.class_weapon(class_id)
	c.stacks[Config.START_WEAPON_SLOT] = ItemStack.new(weapon, 1, ItemDB.Grade.NONE)
	var seen: Array[StringName] = [weapon]
	for i: int in extra.size():
		var row: Array = extra[i]
		var id: StringName = row[0]
		var n: int = row[1]
		var grade: int = row[2]
		var left: int = row[3]
		c.stacks[i] = ItemStack.new(id, n, grade, left)
		if not seen.has(id):
			seen.append(id)
	if armor_left >= 0:
		c.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, armor_left)
		seen.append(&"armor_t1")
	c.seen = seen
	return c


## How many of `id` character `c` holds in its slots.
static func count_in(c: CharacterSave.Sheet, id: StringName) -> int:
	var n: int = 0
	if c == null:
		return 0
	for st: ItemStack in c.stacks:
		if st != null and st.id == id:
			n += st.count
	return n


static func md5_of(path: String) -> String:
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""


func _session_keep() -> void:
	var dir: String = _session_dir("keep")
	var port: int = _port()
	if not check(port > 0, "keep: free port"):
		return
	var dev_host: String = dir.path_join("dev_host")
	var dev_c1: String = dir.path_join("dev_c1")
	var dev_c2: String = dir.path_join("dev_c2")
	var dev_c3: String = dir.path_join("dev_c3")
	var bob: CharacterSave.Sheet = make_character("bob", "archer", [[&"money", 37, ItemDB.Grade.NONE, -1],
		[&"wild_healing", 3, ItemDB.Grade.FINE, -1]], 40)
	bob.stacks[Config.START_WEAPON_SLOT] = ItemStack.new(&"bow_t1", 1, ItemDB.Grade.NONE, 50)  # a worn tier-1 bow in place of the bow
	bob.seen.append(&"bow_t1")
	var bob_path: String = write_character(dev_c1, bob)
	var dup_path: String = write_character(dev_c3, make_character("dup", "archer", [[&"money", 9, ItemDB.Grade.NONE, -1]]))
	var dup_md5: String = md5_of(dup_path)
	if not check(FileAccess.file_exists(bob_path) and not dup_md5.is_empty(), "keep: the test wrote bob and dup (%s)" % bob_path):
		return
	var original_bob: String = md5_of(bob_path)
	var host_flags: Array = ["--host=%d" % port, "--net-start=2", "--net-expect=3", "--net-expect-refused=1", "--class=paladin",
		"--world=" + KEEP_WORLD, "--character=hostc", "--save-dir=" + dev_host, "--give=stone_a:20", "--bot=" + KEEP_HOST]
	if not _use_path:
		host_flags.append("--test-allow-give")  # the debug drop of an exported (release) host's own player stays its own; kept as pair does
	var host: Instance = _launch(dir, "host", host_flags, 110)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "keep: host listens"):
		await _reap()
		return
	var c1: Instance = _launch(dir, "c1", ["--join=127.0.0.1:%d" % port, "--character=bob", "--save-dir=" + dev_c1, "--bot=" + KEEP_C1], 100)
	var c2: Instance = _launch(dir, "c2", ["--join=127.0.0.1:%d" % port, "--character=cara", "--class=cleric", "--save-dir=" + dev_c2,
		"--bot=" + KEEP_C2], 100)
	if not check(await _wait_files([dir.path_join("c1.welcome.marker"), dir.path_join("c2.welcome.marker")], READY_WAIT_SEC),
			"keep: bob and cara joined"):
		await _reap()
		return
	var c3: Instance = _launch(dir, "c3", ["--join=127.0.0.1:%d" % port, "--character=dup", "--save-dir=" + dev_c3, "--bot=wait:10"], 40)
	if not check(await _wait_files([dir.path_join("c1.json"), dir.path_join("c3.json")], STEP_WAIT_SEC), "keep: bob left, dup was refused"):
		await _reap()
		return
	var c1b: Instance = _launch(dir, "c1b", ["--join=127.0.0.1:%d" % port, "--character=bob", "--save-dir=" + dev_c1, "--bot=" + KEEP_C1B],
		80)
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c2.json"), dir.path_join("c1b.json")], 70.0),
		"keep: phase 1: every instance wrote its result")
	await _reap()
	if not _load_results(dir, [host, c1, c2, c3, c1b]):
		return
	_expect_codes("keep", {host: 0, c1: 0, c2: 0, c3: NetSession.EXIT_REFUSED, c1b: 0})
	_check_agreement("keep", host, [c2, c1b], 3)
	var hl: PackedStringArray = _log_lines(host)
	check(_count_lines(hl, " class=archer ") >= 2 and _count_lines(hl, " character=bob ") == 2,
		"keep: the host took bob twice (%d)" % _count_lines(hl, " character=bob "))
	check(_line_with(hl, "class=cleric").contains("character=new"), "keep: cara came as a new character")
	# Playtest together-7 (v21): the room's names: the host's own, bob's as he leaves; cara (in before bob left) has everyone's and heard
	# bob go and come back by name.
	check(_line_with(hl, "left peer=").contains(" name=bob"), "keep: the host's log names bob as he leaves (%s)" % _line_with(hl, "left peer="))
	var names_seen: bool = false
	for line: String in _log_lines(c2):
		names_seen = names_seen or (line.contains(" roster names=") and line.contains(":hostc") and line.contains(":bob") and line.contains(":cara"))
	check(names_seen, "keep/c2: cara had the room's names, hers too (%s)" % _line_with(_log_lines(c2), " roster names="))
	check(_log_has(c2, "EVENSONG_ROOM left name=bob class=archer") and _log_has(c2, "EVENSONG_ROOM joined name=bob class=archer"),
		"keep/c2: cara heard bob leave and come back by name")
	check(_line_with(hl, "EVENSONG_SAVE world new name=keepw").length() > 0 and _line_with(hl, "world saved name=keepw why=new").length() > 0,
		"keep: the host made the world and wrote it at once")
	check(_line_with(hl, "world saved name=keepw why=left").length() > 0, "keep: the host wrote the world when bob left")
	check(_line_with(hl, "world saved name=keepw why=ended").length() > 0 and _line_with(hl, "character saved name=hostc why=ended").length() > 0,
		"keep: and at the end, with its own character")
	# c3: the class rule, its file untouched.
	check_eq(str(c3.result.get("refused", "")), "class_taken", "keep/c3: dup (an archer) refused while bob is in")
	check_eq(c3.result.get("refused_taken", []), ["paladin", "archer", "cleric"], "keep/c3: the classes taken")
	check(_log_has(c3, "pick a character of a free class: miner, herbalist"), "keep/c3: its console names the free classes")
	check(md5_of(dup_path) == dup_md5 and not FileAccess.file_exists(dup_path + ".bak"), "keep/c3: dup's file is untouched")
	check(_line_with(hl, "refused peer=").contains("class=archer taken=paladin,archer,cleric"), "keep: the host's log says why")
	# c1: bob as written when it left, the file before kept as the backup.
	var bob1: CharacterSave.Sheet = read_character(dev_c1, "bob")
	check(_log_has(c1, "EVENSONG_SAVE character saved name=bob why=left"), "keep/c1: bob written as it left")
	check_eq(str(c1.result.get("ended", "")), "left", "keep/c1: left")
	var bak: CharacterSave.Result = CharacterSave.read(SaveStore.read_bytes(bob_path + ".bak", Config.CHARACTER_FILE_MAX_BYTES))
	check(original_bob != md5_of(bob_path) and bak.ok() and count_in(bak.character, &"stone_a") == 5
		and count_in(bak.character, &"wild_buff") == 0, "keep: the write before the last is kept as the backup (bob as it left)")
	check(not _log_has(c1, "character saved name=bob why=new"), "keep/c1: a loaded character is not written as new")
	# c1b: bob again, with the stones (the archer's class free again: bob left).
	check(_line_with(_log_lines(c1b), "c1b welcome slot=").length() > 0, "keep/c1b: bob rejoined (the class freed by its leaving)")
	var c1b_inv: String = _own_inventory(c1b)
	check(c1b_inv.contains("stone_a x5") and c1b_inv.contains("money x37") and c1b_inv.contains("wild_healing x3 (fine)"),
		"keep/c1b: bob kept what it had (%s)" % c1b_inv)
	var bob2: CharacterSave.Sheet = read_character(dev_c1, "bob")
	check(bob1 != null and count_in(bob1, &"stone_a") == 5 and count_in(bob1, &"money") == 37 and bob1.armor != null
		and bob1.armor.durability == 40, "keep: bob's file after leaving: 5 stones, 37 money, armour 40")
	check(bob2 != null and count_in(bob2, &"stone_a") == 5 and count_in(bob2, &"wild_buff") == 1 and bob2.seen.has(&"stone_a"),
		"keep: bob's file after phase 1: the stones and the herb it picked (%s)" % (bob2.describe() if bob2 != null else "none"))
	var bow: ItemStack = bob2.stacks[Config.START_WEAPON_SLOT] if bob2 != null else null
	check(bow != null and bow.id == &"bow_t1" and bow.durability == 50, "keep: the worn bow kept its durability")
	# c2: cara, new: written once the host's first inventory came (its start kit), and at the end.
	var cara: CharacterSave.Sheet = read_character(dev_c2, "cara")
	check(_log_has(c2, "EVENSONG_SAVE character saved name=cara why=new") and cara != null and cara.class_id == "cleric"
		and cara.stacks[Config.START_WEAPON_SLOT] != null and cara.stacks[Config.START_WEAPON_SLOT].id == Combat.class_weapon("cleric"),
		"keep/c2: cara written as new with the cleric's start weapon")
	# The world file the host left.
	var wfile: WorldSave.Saved = WorldSave.load_from(SaveStore.new(dev_host).world_path(KEEP_WORLD))
	var phase1_hash: String = str(host.result.get("world_hash", ""))
	check(wfile.ok() and wfile.hashes[Config.MAP_SURFACE] == phase1_hash, "keep: the world file = the host's surface at the end (%s, %s)" % [
		wfile.error, phase1_hash.left(12)])
	if wfile.ok():
		var s: WorldData = wfile.maps[Config.MAP_SURFACE]
		check(s.drops.size() == 1 and s.terrain_at(Vector2i(62, 50)) == Terrain.SOIL, "keep: in it the 3 stones that stayed and the tilled tile")
		check(WorldItems.gatherable_cells(s).size() == WorldItems.gatherable_cells(SurfaceGen.generate(1)).size() - 1,
			"keep: and the herb bob picked is gone from it")
	await _keep_phase_two(dir, dev_host, dev_c1, dev_c2, phase1_hash)


## Phase 2: the host opens the world again (its character too); bob and cara rejoin; the host quits under cara.
func _keep_phase_two(dir: String, dev_host: String, dev_c1: String, dev_c2: String, phase1_hash: String) -> void:
	var port: int = _port()
	if not check(port > 0, "keep2: free port"):
		return
	var host2: Instance = _launch(dir, "host2", ["--host=%d" % port, "--net-start=2", "--world=" + KEEP_WORLD, "--character=hostc",
		"--save-dir=" + dev_host, "--bot=wait:30;mark:idle;wait:3000"], 24)
	if not check(await _wait_files([dir.path_join("host2.ready.marker")], READY_WAIT_SEC), "keep2: the host listens again"):
		await _reap()
		return
	var c1c: Instance = _launch(dir, "c1c", ["--join=127.0.0.1:%d" % port, "--character=bob", "--save-dir=" + dev_c1,
		"--bot=wait:40;mark:in;wait:20;leave"], 60)
	var c2b: Instance = _launch(dir, "c2b", ["--join=127.0.0.1:%d" % port, "--character=cara", "--save-dir=" + dev_c2, "--bot=wait:3000"], 60)
	check(await _wait_files([dir.path_join("host2.json"), dir.path_join("c1c.json"), dir.path_join("c2b.json")], 60.0),
		"keep2: every instance wrote its result")
	await _reap()
	if not _load_results(dir, [host2, c1c, c2b]):
		return
	_expect_codes("keep2", {host2: NetSession.EXIT_TIMEOUT, c1c: 0, c2b: NetSession.EXIT_FAILED})
	var h2: PackedStringArray = _log_lines(host2)
	var loaded: String = _line_with(h2, "EVENSONG_SAVE world loaded name=keepw")
	check(loaded.length() > 0 and _word_after(loaded, " hash=") == phase1_hash, "keep2: the host opened the world as phase 1 left it (%s)" %
		loaded)
	check(_line_with(h2, "EVENSONG_SAVE character loaded name=hostc").contains("class=paladin"), "keep2: and its own character (paladin)")
	check(_line_with(h2, "host2 hosting").contains("class=paladin"), "keep2: the host plays hostc's class without --class")
	var w1: String = _line_with(_log_lines(c1c), "c1c welcome slot=")
	check(_word_after(w1, " world=") == phase1_hash.left(12) and w1.contains(" drops=1 ") and w1.contains(" class=archer "),
		"keep2/c1c: bob joined the loaded world (the world as saved: the 3 stones lie there): %s" % w1)
	var inv: String = _own_inventory(c1c)
	check(inv.contains("stone_a x5") and inv.contains("wild_buff x1") and inv.contains("money x37"), "keep2/c1c: bob has what it had (%s)" % inv)
	check(_line_with(h2, "class=cleric").contains("character=cara"), "keep2: cara came back as herself")
	check(_log_has(c2b, "EVENSONG_SAVE character saved name=cara why=host_lost"), "keep2/c2b: cara wrote herself when the host went")
	check_eq(str(c2b.result.get("ended", "")), "lost the host", "keep2/c2b: lost the host")
	check(_line_with(h2, "world saved name=keepw why=ended").length() > 0, "keep2: the host wrote the world as it quit")
	check(_line_with(h2, "world saved name=keepw why=left").length() > 0, "keep2: and when bob left")
	# M13 review: the world's age goes on in a session too (it used to start again at 0 on a host).
	var age_loaded: int = _word_after(loaded, " ticks=").to_int()
	var age_saved: int = _word_after(_line_with(h2, "world saved name=keepw why=ended"), " ticks=").to_int()
	var session_ticks: int = _word_after(_line_with(h2, "host2 ended "), " ticks=").to_int()
	check(age_loaded > 120 and session_ticks > 120 and absi(age_saved - (age_loaded + session_ticks)) <= 30,
		"keep2: the world's age goes on from the file's: %d saved = %d loaded + about %d played" % [age_saved, age_loaded, session_ticks])
	var cara: CharacterSave.Sheet = read_character(dev_c2, "cara")
	check(cara != null and cara.class_id == "cleric", "keep2: cara's file reads after the host loss")


## close: what a person does (README "넷이 하기": close the window), with processes started like a person's (no --net-out, no bot: they
## quit by Godot's --quit-after, the window closing; the session never "finishes"), and the autosave in a session (--test-autosave-ticks).
## The host (world "closew", character "hc") and two clients: c1 ("cc", archer) closes its window while the host is up (its character
## written on quit); then the host closes its window (world and character written on quit); c2 ("cd", cleric), started like a person, loses
## the host, writes its character (host_lost), plays on alone and closes its window later (quit). Everyone autosaves meanwhile.
func _session_close() -> void:
	var dir: String = _session_dir("close")
	var port: int = _port()
	if not check(port > 0, "close: free port"):
		return
	var dev_host: String = dir.path_join("dev_host")
	var dev_c1: String = dir.path_join("dev_c1")
	var dev_c2: String = dir.path_join("dev_c2")
	var quiet: Array = ["--test-no-spawns", "--test-no-creatures", "--test-no-spread", "--test-autosave-ticks=60"]
	# 18 s for the host: c1 (5 s of its own) must start, join and be gone before it closes, on a loaded machine too.
	# The host writes its marker files (--net-out: "ready"; it changes nothing of how it quits): an exported (release) child flushes its log
	# only at exit, so its log cannot say when it listens.
	var host: Instance = _launch_plain(dir, "host", ["--quit-after", "1080"], ["--host=%d" % port, "--world=closew", "--character=hc",
		"--class=paladin", "--save-dir=" + dev_host, "--net-out=" + dir, "--net-name=host"] + quiet)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "close: host listens"):
		await _reap()
		return
	var c1: Instance = _launch_plain(dir, "c1", ["--quit-after", "300"], ["--join=127.0.0.1:%d" % port, "--character=cc", "--class=archer",
		"--save-dir=" + dev_c1] + quiet)
	var c2: Instance = _launch_plain(dir, "c2", ["--quit-after", "1620"], ["--join=127.0.0.1:%d" % port, "--character=cd", "--class=cleric",
		"--save-dir=" + dev_c2] + quiet)
	await _reap_after(60.0)
	_expect_codes("close", {host: 0, c1: 0, c2: 0})
	var hl: PackedStringArray = _log_lines(host)
	var l1: PackedStringArray = _log_lines(c1)
	var l2: PackedStringArray = _log_lines(c2)
	check(_line_with(hl, "world saved name=closew why=autosave").length() > 0 and _line_with(hl, "character saved name=hc why=autosave").length() > 0,
		"close: the host autosaves in a session (world and character)")
	check(_line_with(hl, "world saved name=closew why=left").length() > 0, "close: the host wrote the world when c1's window closed")
	check(_line_with(hl, "world saved name=closew why=quit").length() > 0 and _line_with(hl, "character saved name=hc why=quit").length() > 0,
		"close: the host's window closing writes the world and its character")
	check(_line_with(l1, "character saved name=cc why=new").length() > 0 and _line_with(l1, "character saved name=cc why=autosave").length() > 0
		and _line_with(l1, "character saved name=cc why=quit").length() > 0, "close/c1: new, autosave, and on closing its window")
	var lost: int = _first_line(l2, "character saved name=cd why=host_lost")
	var alone: int = _first_line(l2, "offline playing on alone")
	var quit: int = _first_line(l2, "character saved name=cd why=quit")
	check(lost >= 0 and alone > lost and quit > alone, "close/c2: host_lost, then it plays on alone, then quit (%d, %d, %d)" % [lost, alone, quit])
	check(not _log_has(c2, "world saved"), "close/c2: a client never writes a world")
	var w: WorldSave.Saved = WorldSave.load_from(SaveStore.new(dev_host).world_path("closew"))
	var cc: CharacterSave.Sheet = read_character(dev_c1, "cc")
	var cd: CharacterSave.Sheet = read_character(dev_c2, "cd")
	check(w.ok() and cc != null and cc.class_id == "archer" and cd != null and cd.class_id == "cleric", "close: every file reads (%s)" % w.error)


## Waits up to `seconds` for every child to exit by itself, then reaps (left-overs are killed and fail).
func _reap_after(seconds: float) -> void:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var alive: bool = false
		for inst: Instance in _all:
			if inst.code == -999 and OS.is_process_running(inst.pid):
				alive = true
		if not alive:
			break
		await tree.create_timer(0.1).timeout
	await _reap()


## The inventory line of an instance's own player in its result ("" when none).
static func _own_inventory(inst: Instance) -> String:
	var slot: int = roundi(_num(inst.result, "slot"))
	for p: Dictionary in inst.result.get("players", []):
		if roundi(_num(p, "slot")) == slot:
			return str(p.get("inventory", ""))
	return ""


## M13 review (README "M13b 나가기"): leaving with requests in flight. The clients' links are slow both ways (--net-lag=FLIGHT_LAG_MS: their
## input frames and, --test-lag-inventory, the host's inventory messages each half of it late), so what a request did on the host has not
## reached the client when it leaves. Before the LEAVE request a client wrote its character from the last inventory it had while the host
## wrote the world with the request done: the dropped items were in both files. Now every item is in exactly one of them.
##   c1 (bob, archer, 20 stones in its first slot) drops all 20 and leaves at once (bot leave)
##   c2 (cara, cleric, 30 logs) drops 3 at a time and presses the window's close button among the drops (bot close: Main.request_close)
##   c3 (dan, miner, 10 copper ore, a tier-1 sword at 100) is put down by the host (bot hurt) and leaves while down: it dies first
##      (Config.LEAVE_WHILE_DOWN_DIES: the bag in the world, the sword worn), so leaving is no way out of the death
func _session_inflight() -> void:
	var dir: String = _session_dir("inflight")
	var port: int = _port()
	if not check(port > 0, "inflight: free port"):
		return
	var dev_host: String = dir.path_join("dev_host")
	var devs: Array[String] = [dir.path_join("dev_c1"), dir.path_join("dev_c2"), dir.path_join("dev_c3")]
	var bob: CharacterSave.Sheet = make_character("bob", "archer", [[&"stone_a", 20, ItemDB.Grade.NONE, -1]])
	var cara: CharacterSave.Sheet = make_character("cara", "cleric", [[&"log", 30, ItemDB.Grade.NONE, -1]])
	var dan: CharacterSave.Sheet = make_character("dan", "miner", [[&"sword_t1", 1, ItemDB.Grade.NONE, 100],
		[&"ore_copper", 10, ItemDB.Grade.NONE, -1]])  # the sword in hand (slot 0): a death wears it
	var sheets: Array[CharacterSave.Sheet] = [bob, cara, dan]
	for i: int in 3:
		if not check(FileAccess.file_exists(write_character(devs[i], sheets[i])), "inflight: the test wrote %s" % sheets[i].name):
			return
	var host_flags: Array = ["--host=%d" % port, "--net-start=3", "--net-expect=3", "--class=paladin", "--world=flight", "--character=hf",
		"--save-dir=" + dev_host, "--bot=" + FLIGHT_HOST]
	if not _use_path:
		host_flags.append("--test-allow-give")  # an exported (release) host takes a client's debug drop only with it
	var host: Instance = _launch(dir, "host", host_flags, 60)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "inflight: host listens"):
		await _reap()
		return
	var lag: Array = ["--net-lag=%d" % FLIGHT_LAG_MS, "--test-lag-inventory"]
	var scripts: Array[String] = [FLIGHT_C1, FLIGHT_C2, FLIGHT_C3]
	var clients: Array[Instance] = []
	for i: int in 3:
		var name: String = "c%d" % (i + 1)
		clients.append(_launch(dir, name, ["--join=127.0.0.1:%d" % port, "--character=" + sheets[i].name, "--save-dir=" + devs[i],
			"--bot=" + scripts[i]] + lag, 50))
		if not check(await _wait_files([dir.path_join(name + ".welcome.marker")], READY_WAIT_SEC), "inflight: %s joined" % name):
			await _reap()
			return
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json"), dir.path_join("c2.json"), dir.path_join("c3.json")], 50.0),
		"inflight: every instance wrote its result")
	await _reap_after(15.0)
	var everyone: Array[Instance] = [host]
	everyone.append_array(clients)
	if not _load_results(dir, everyone):
		return
	_expect_codes("inflight", {host: 0, clients[0]: 0, clients[1]: 0, clients[2]: 0})
	var hl: PackedStringArray = _log_lines(host)
	var w: WorldSave.Saved = WorldSave.load_from(SaveStore.new(dev_host).world_path("flight"))
	if not check(w.ok(), "inflight: the world file reads (%s)" % w.error):
		return
	var surface: WorldData = w.maps[Config.MAP_SURFACE]
	var on_ground: Dictionary[StringName, int] = {}
	for id: int in surface.drops:
		var d: WorldData.Drop = surface.drops[id]
		var before: int = on_ground.get(d.item, 0)
		on_ground[d.item] = before + d.count
	var files: Array[CharacterSave.Sheet] = []
	for i: int in 3:
		files.append(read_character(devs[i], sheets[i].name))
		var how: String = _line_with(_log_lines(clients[i]), "left_host how=")
		check(how.contains("how=confirmed"), "inflight/c%d: the host confirmed its leaving (%s)" % [i + 1, how])
		check(_line_with(hl, "leave slot=%d " % (i + 1)).length() > 0, "inflight: the host ran c%d's LEAVE" % (i + 1))
	var items: Array[StringName] = [&"stone_a", &"log", &"ore_copper"]
	var had: Array[int] = [20, 30, 10]
	for i: int in 3:
		var kept: int = count_in(files[i], items[i])
		var ground: int = on_ground[items[i]] if on_ground.has(items[i]) else 0
		check(files[i] != null and kept + ground == had[i] and ground > 0, "inflight: %s's %s: %d kept + %d on the ground = %d, none twice" % [
			sheets[i].name, items[i], kept, ground, had[i]])
	check(_line_with(hl, "drop slot=1 item=stone_a count=20").length() > 0 and count_in(files[0], &"stone_a") == 0,
		"inflight/c1: the host dropped bob's 20 stones before its LEAVE, and bob's file has none")
	check(_log_has(clients[1], "EVENSONG_SAVE close requested role=client") and _log_has(clients[1], "leaving slot=2 why=window"),
		"inflight/c2: the close button started the leaving")
	check(_line_with(hl, "died_leaving slot=3").length() > 0 and _line_with(hl, "leave slot=3 ").contains("died=true"),
		"inflight: c3 left while down and died first")
	var sword: ItemStack = files[2].stacks[0] if files[2] != null else null
	check(sword != null and sword.id == &"sword_t1" and sword.durability < 100, "inflight/c3: dan's sword wore with the death (%s)" %
		(str(sword.durability) if sword != null else "none"))
	check(surface.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG) == 1, "inflight: dan's death bag lies in the world")


# --- 2-4a: the hour, the spread and the kinds of a world played alone ------------------------------------------------

const HOURS_WORLD: String = "hoursw"
## The hurt shrine (its index in CorruptionSpread.sources) and the damage it has.
const HOURS_SHRINE: int = 1
const HOURS_DAMAGE: int = 20


## Writes the world played alone into `root`: a little before the dusk, twelve spread ticks in, one shrine hurt, a priest and an elite crossbow
## far from the altar. Returns it as the game reads it (null: it does not).
func _write_hours_world(root: String) -> WorldSave.Saved:
	var sp: CorruptionSpread = SpreadTest.spread_on(Config.DEFAULT_SEED)
	SpreadTest.spread_ticks(sp, 12)
	sp.damage(HOURS_SHRINE, HOURS_DAMAGE)
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: sp.data, Config.MAP_DUNGEON: sp.dungeon}
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, Config.DEFAULT_SEED)
	var a: Arena = rig.arenas[Config.MAP_SURFACE]
	a.kinds_on = true
	var far: Array[Vector2i] = []
	for c: Vector2i in a.spawn_cells:
		if far.size() < 2 and Arena.spawn_feet(c).distance_to(sp.data.altar_center_px()) > 400.0 \
				and (far.is_empty() or Vector2(c).distance_to(Vector2(far[0])) >= 3.0):
			far.append(c)
	if not check(far.size() == 2, "hours: two tiles far from the altar"):
		return null
	a.spawn_heretic(Arena.spawn_feet(far[0]), HereticSim.PRIEST)
	a.spawn_heretic(Arena.spawn_feet(far[1]), HereticSim.CROSSBOW, true)
	var live: WorldSave.Live = rig.live()
	live.name = HOURS_WORLD
	live.clock = Config.DAY_TICKS - Config.DUSK_TICKS - 60
	live.spread = WorldSave.spread_record(sp)
	var path: String = SaveStore.new(root).world_path(HOURS_WORLD)
	var err: String = SaveStore.write_atomic(path, WorldSave.capture(live), false)
	var saved: WorldSave.Saved = WorldSave.load_from(path)
	if not check(err.is_empty() and saved.ok() and saved.fitted.is_empty(), "hours: the test wrote the world played alone (%s %s %s)" % [err,
			saved.error, " ".join(saved.fitted)]):
		return null
	return saved


## `now` (a later file of the world) against `was`: the hour went on with the world's age, the spread took tiles, the hurt shrine and the two
## heretics are as they were.
func _check_hours(label: String, was: WorldSave.Saved, now: WorldSave.Saved) -> void:
	if not check(now.ok() and now.fitted.is_empty(), "%s: the world file reads exactly (%s %s)" % [label, now.error, " ".join(now.fitted)]):
		return
	var played: int = now.ticks - was.ticks
	check(played > 60 and absi(now.clock - was.clock - played) <= 5, "%s: the hour went on with the world's age (%d to %d in %d ticks)" % [label,
		was.clock, now.clock, played])
	var land: int = Purify.corrupted_count(was.maps[Config.MAP_SURFACE])
	var more: int = Purify.corrupted_count(now.maps[Config.MAP_SURFACE])
	check(more > land, "%s: the spread went on (%d corrupted tiles, then %d)" % [label, land, more])
	check(now.spread != null and now.spread.sources.size() > HOURS_SHRINE
		and now.spread.sources[HOURS_SHRINE].hp == Config.ASH_SHRINE_HP - HOURS_DAMAGE, "%s: the hurt shrine is as hurt as it was" % label)
	var kinds: PackedStringArray = []
	for h: WorldSave.HereticRecord in now.arenas[Config.MAP_SURFACE].heretics:
		kinds.append("%s%s %d" % ["elite " if h.elite else "", h.kind, h.hp])
	var before: PackedStringArray = []
	for h: WorldSave.HereticRecord in was.arenas[Config.MAP_SURFACE].heretics:
		before.append("%s%s %d" % ["elite " if h.elite else "", h.kind, h.hp])
	check(kinds == before and kinds.size() == 2, "%s: the priest and the elite crossbow stay what they are (%s)" % [label, ", ".join(kinds)])


func _session_hours() -> void:
	var dir: String = _session_dir("hours")
	var port: int = _port()
	if not check(port > 0, "hours: free port"):
		return
	var dev: String = dir.path_join("dev_host")
	var solo: WorldSave.Saved = _write_hours_world(dev)
	if solo == null:
		return
	var quiet: Array = ["--test-no-spawns", "--test-no-creatures", "--spread-fast"]  # not _launch: it turns the spread off
	var out: Array = ["--net-out=" + dir, "--net-timeout=60"]
	var host: Instance = _launch_plain(dir, "host", [], ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--world=" + HOURS_WORLD,
		"--character=hh", "--class=paladin", "--save-dir=" + dev, "--net-name=host", "--bot=waittime:dusk,900;wait:120"] + out + quiet)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "hours: host listens"):
		await _reap()
		return
	var c1: Instance = _launch_plain(dir, "c1", [], ["--join=127.0.0.1:%d" % port, "--class=archer", "--net-name=c1", "--bot=move:-1,0,30;wait:60"]
		+ out + quiet)
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], 50.0), "hours: both wrote their results")
	await _reap_after(15.0)
	if not _load_results(dir, [host, c1]):
		return
	_expect_codes("hours", {host: 0, c1: 0})
	check_eq(c1.result.get("world_hash", ""), host.result.get("world_hash", "?"), "hours: the client has the host's surface")
	check(_line_with(_log_lines(host), "host time dusk ").length() > 0, "hours: the dusk came in the session")
	check_eq(host.result.get("kinds_seen", []), ["elite crossbow", "priest"], "hours: the host plays the file's kinds")
	var path: String = SaveStore.new(dev).world_path(HOURS_WORLD)
	var hosted: WorldSave.Saved = WorldSave.load_from(path)
	_check_hours("hours: hosted", solo, hosted)
	var alone: Instance = _launch_plain(dir, "alone", ["--quit-after", "240"], ["--world=" + HOURS_WORLD, "--character=hh", "--save-dir=" + dev] + quiet)
	await _reap_after(30.0)
	_expect_codes("hours", {alone: 0})
	if hosted.ok():
		_check_hours("hours: alone again", hosted, WorldSave.load_from(path))


## 2-4b: the world "minedw" played alone: the altar at tier 1, entrance 2 on the surface, in the second dungeon the silver at 33,38 mined out,
## a root on the corrupted floor of the north room (21,28: out of sight of the way to the silver) and the saint hurt. Seed 1 (test_net_deep.gd's tiles).
const MINED_WORLD: String = "minedw"
const MINED_ROOT: Vector2i = Vector2i(21, 28)
const MINED_SILVER: Vector2i = Vector2i(33, 38)
const MINED_NEXT: Vector2i = Vector2i(33, 37)
## c1 (miner): down entrance 2, below the mined tile, and the vein's next tile out (its face, the mined tile, aimed at: Walls.owner_of).
const MINED_C1: String = ("select:8;walkpath:13,48;aimat:13,47;pick;waitmap:1,dungeon2,300;mark:down;walkpath:33,39;aimat:33,38;use:300;" +
	"wait:20;mark:mined;wait:30")


func _write_mined_world(root: String) -> WorldSave.Saved:
	var maps: Dictionary[int, WorldData] = {Config.MAP_SURFACE: D2.surface(Config.DEFAULT_SEED), Config.MAP_DUNGEON: DungeonGen.generate(Config.DEFAULT_SEED)}
	var rig: SaveWorldTest.Rig = SaveWorldTest.Rig.on_maps(maps, Config.DEFAULT_SEED)
	maps[Config.MAP_SURFACE].progress.altar_tier = Config.ENTRANCE2_TIER
	var below: WorldData = DungeonGen.generate2(Config.DEFAULT_SEED)
	below.progress = maps[Config.MAP_SURFACE].progress
	if not check(Walls.ore_at(below, MINED_SILVER) == Walls.ORE_SILVER and Walls.ore_at(below, MINED_NEXT) == Walls.ORE_SILVER
			and Purify.is_corrupted(below, MINED_ROOT), "mined: the second dungeon's tiles are as the script thinks"):
		return null
	below.set_value(WorldData.Layer.WALL, MINED_SILVER, 0)
	maps[Config.MAP_DUNGEON2] = below
	var a: Arena = Arena.new()
	a.setup(below, Config.DEFAULT_SEED)
	a.kinds_on = true
	a.boss = BossFight.new()
	a.boss.setup_saint(a, Config.DEFAULT_SEED)
	a.boss.rng.randi()
	a.boss.blow(0, 0, true)
	a.spawn_heretic(Arena.spawn_feet(MINED_ROOT), HereticSim.ROOT)
	rig.arenas[Config.MAP_DUNGEON2] = a
	var live: WorldSave.Live = rig.live()
	live.name = MINED_WORLD
	var path: String = SaveStore.new(root).world_path(MINED_WORLD)
	var err: String = SaveStore.write_atomic(path, WorldSave.capture(live), false)
	var saved: WorldSave.Saved = WorldSave.load_from(path)
	if not check(err.is_empty() and saved.ok() and saved.fitted.is_empty() and saved.boss2 != null, "mined: the test wrote the world played alone (%s %s)" % [
			err, saved.error]):
		return null
	return saved


## The second dungeon's heretics in file `w` ("kind hp x,y").
static func _heretics2(w: WorldSave.Saved) -> PackedStringArray:
	var out: PackedStringArray = []
	if w.arenas.has(Config.MAP_DUNGEON2):
		for h: WorldSave.HereticRecord in w.arenas[Config.MAP_DUNGEON2].heretics:
			out.append("%s %d %.1f,%.1f" % [h.kind, h.hp, h.pos.x, h.pos.y])
	return out


## `now` (a later file of "minedw") against the one played alone: both silver tiles out (the solo player's and c1's), the root and the saint as
## they were.
func _check_mined(label: String, solo: WorldSave.Saved, now: WorldSave.Saved) -> void:
	if not check(now.ok() and now.fitted.is_empty() and now.maps.has(Config.MAP_DUNGEON2), "%s: the world file reads exactly, with the second dungeon (%s %s)" % [
			label, now.error, " ".join(now.fitted)]):
		return
	var d: WorldData = now.maps[Config.MAP_DUNGEON2]
	check(not Walls.is_wall(d, MINED_SILVER) and not Walls.is_wall(d, MINED_NEXT), "%s: the silver mined alone and c1's are both out" % label)
	check(_heretics2(now) == _heretics2(solo) and _heretics2(now).size() == 1, "%s: the root stays where and what it was (%s)" % [label,
		", ".join(_heretics2(now))])
	check(now.boss2 != null and now.boss2.state == solo.boss2.state and now.boss2.hits == solo.boss2.hits and now.boss2.fallen == solo.boss2.fallen
		and now.boss2.rng_state == solo.boss2.rng_state, "%s: the saint as it was" % label)


func _session_mined() -> void:
	var dir: String = _session_dir("mined")
	var port: int = _port()
	if not check(port > 0, "mined: free port"):
		return
	var dev: String = dir.path_join("dev_host")
	var solo: WorldSave.Saved = _write_mined_world(dev)
	if solo == null:
		return
	var path: String = SaveStore.new(dev).world_path(MINED_WORLD)
	var quiet: Array = ["--test-no-spawns", "--test-no-creatures", "--test-no-spread"]  # the file has entrance 2 already
	var out: Array = ["--net-out=" + dir, "--net-timeout=90"]
	var host: Instance = _launch_plain(dir, "host", [], ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--world=" + MINED_WORLD,
		"--character=hm", "--class=paladin", "--save-dir=" + dev, "--net-name=host", "--bot=wait:60"] + out + quiet)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "mined: host listens"):
		await _reap()
		return
	var c1: Instance = _launch_plain(dir, "c1", [], ["--join=127.0.0.1:%d" % port, "--class=miner", "--net-name=c1", "--bot=" + MINED_C1] + out + quiet)
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], 80.0), "mined: both wrote their results")
	await _reap_after(15.0)
	if not _load_results(dir, [host, c1]):
		return
	_expect_codes("mined", {host: 0, c1: 0})
	var d2: String = str(Config.MAP_DUNGEON2)
	check(roundi(_num(c1.result, "map")) == Config.MAP_DUNGEON2 and str(_map_of(c1.result, d2).get("hash", "")) == str(_map_of(host.result, d2).get("hash", "?")),
		"mined: c1 ends below with the host's second dungeon")
	var hc: Dictionary = host.result.get("combat", {})
	var a2: Dictionary = _map_of(hc, d2)
	check(_num(a2, "heretics") == 1.0, "mined: the host plays the file's root (%s)" % a2)
	var hosted: WorldSave.Saved = WorldSave.load_from(path)
	_check_mined("mined: hosted", solo, hosted)
	if hosted.ok():
		check(hosted.maps[Config.MAP_DUNGEON2].content_hash() == str(_map_of(host.result, d2).get("hash", "?")), "mined: the host wrote its second dungeon")
		# 2-4c: the host ran the saint (it wrote its live fight, as alone): as it was, but its clock, which went on while it slept.
		check(hosted.boss2 != null and hosted.boss2.next_id == solo.boss2.next_id and hosted.boss2.state_ticks == solo.boss2.state_ticks
			and hosted.boss2.clock > solo.boss2.clock, "mined: and the saint's section is the host's live fight (clock %d after %d)" % [
			hosted.boss2.clock if hosted.boss2 != null else -1, solo.boss2.clock])
	var alone: Instance = _launch_plain(dir, "alone", ["--quit-after", "240"], ["--world=" + MINED_WORLD, "--character=hm", "--save-dir=" + dev] + quiet)
	await _reap_after(30.0)
	_expect_codes("mined", {alone: 0})
	if hosted.ok():
		_check_mined("mined: alone again", solo, WorldSave.load_from(path))
