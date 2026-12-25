extends SceneTree
## Parallel test runner: runs tests/run_all.gd in several headless child processes ("workers"), each
## with a part of the files (--only=) and its own port block, and merges their output.
##
##   godot --headless --path game --script res://tests/run_parallel.gd
##   godot ... --script res://tests/run_parallel.gd -- --jobs=8 --net-jobs=3 --port-base=30000
##   godot ... --script res://tests/run_parallel.gd -- --only=core,world,net_farm   (a part, names as run_all.gd)
##
## Flags (after "--"):
##   --jobs=<n>        workers for the offline files (default: processors / 2, at most MAX_JOBS)
##   --net-jobs=<n>    workers for the network files, test_net*.gd (default NET_JOBS)
##   --port-base=<n>   the run uses ports n..n+PORT_SPAN-1, worker k the block n + k * PORT_STRIDE
##                     (default: EVENSONG_TEST_PORT_BASE, else the first of PORT_BASES that no other parallel
##                     run holds and where every worker's block is free)
##   --deadline=<sec>  workers still running then are killed with their child processes (kill_tree; default
##                     DEFAULT_DEADLINE_SEC)
##   --serial=<names>  files to run as SERIAL ones (names as --only=), besides SERIAL
##   --save-seed       also write the timing table to SEED_PATH (commit it, e.g. after adding test files)
##   any other flag (--timeout=, --net-exe=, --net-keep, --net-sessions=; --dir=, --prefix= as run_all.gd, which
##                     also choose the files here and leave the timings alone) is passed to every worker
##
## Balancing: every file's last known duration (SEED_PATH, committed, overridden by LOCAL_PATH, which
## each run rewrites with the durations it measured; a file in neither gets the median of its kind).
## The files go longest first to the worker of their kind with the least time so far. SERIAL files
## run after the others, alone in one worker.
##
## Output: each worker's line with its pid once it starts, each file's PASS / FAIL line with its "  - " /
## "  * " / "  ! " lines a poll after its worker printed them (engine log lines stay in the worker logs,
## LOG_ROOT/<run>/wNN.log, kept when anything failed),
## then the run_all.gd summary line over all workers, its ms the wall time of this run. Exit code as
## run_all.gd: 0 = every file passed, 1 = anything else (a failed file, a file no worker reported,
## errors at a worker's startup or after its last file, a worker that exited non-zero, ended without
## its summary or ran past the deadline, a bad flag).
##
## Killing this driver (Ctrl+C, an outer timeout, a tool's time limit) leaves its workers running and
## holding their port blocks: start it in the background, or end the printed worker pids yourself.

const Runner := preload("res://tests/run_all.gd")
const SEED_PATH: String = "res://tests/test_times.txt"
const LOCAL_PATH: String = "user://test_times.txt"
const LOG_ROOT: String = "user://test_parallel"
## IMPL: what failed or killed runs left there and in the session tests' folder is kept this many days, and a worker whose log grows past
## this many bytes is ended (one that ran in a tree not imported yet wrote 4.5 GB of one error).
const LOG_DAYS: int = 2
const LOG_MAX_BYTES: int = 100 * 1024 * 1024
const NET_ROOT: String = "user://net_test"
## IMPL: offline workers at most. The network workers set the run's length; more offline ones only add load.
const MAX_JOBS: int = 8
## IMPL: network workers (a session test starts up to ten Godot processes of its own).
const NET_JOBS: int = 3
## IMPL: files that fail under the parallel load. They run after the other workers have ended, in one
## worker of their own, so the machine is as quiet as in one process. None: three full parallel runs on
## the desktop (2026-12-11, 11 workers) passed every file.
const SERIAL: PackedStringArray = []
## IMPL: worker k's port block starts at base + k * PORT_STRIDE. A multiple of the block size, so a block
## test_core.gd claims above its own (its _spare_block) is either another worker's block, whose lock
## refuses it, or ports no worker uses.
const PORT_STRIDE: int = 2 * Config.NET_TEST_PORT_COUNT
## Ports above its own block test_core.gd may claim (_spare_block: up to 20 blocks up).
const CORE_PROBE_SPAN: int = 21 * Config.NET_TEST_PORT_COUNT
## Ports one run may use from its base. The worker with test_core.gd gets the top block, so its probes
## stay inside the run's ports and never meet a worker that has not claimed its block yet.
const PORT_SPAN: int = 1000
@warning_ignore("integer_division")
const MAX_WORKERS: int = (PORT_SPAN - CORE_PROBE_SPAN) / PORT_STRIDE + 1
## IMPL: tried in this order when no base is given. First above the ports other lanes give run_all.gd (24621.. and
## 25000-29999 by hand), then below them, all under the ports Linux hands out itself (32768 and up). A second run on
## the same machine, or the workers a killed run left behind, used to fail the whole run at 30000.
const PORT_BASES: Array[int] = [30000, 31000, 29000, 28000, 27000, 26000, 25000]
## IMPL: a full parallel run took 450-460 s on the desktop (one process: 1558 s); run it under a `timeout` longer than this.
const DEFAULT_DEADLINE_SEC: float = 1800.0
const POLL_SEC: float = 0.25
const NET_PREFIX: String = "test_net"
const CORE_FILE: String = "test_core.gd"
## Durations for a kind with no known file (ms).
const GUESS_MS: int = 3000
const NET_GUESS_MS: int = 60000
const OWN_FLAGS: PackedStringArray = ["jobs", "net-jobs", "port-base", "deadline", "save-seed", "only", "serial"]


## One child run_all.gd and what it printed.
class Worker:
	extends RefCounted
	var name: String = ""
	var kind: String = ""  # "offline", "net" or "serial"
	var files: PackedStringArray = []
	var est_ms: int = 0
	var base: int = 0
	var log_path: String = ""
	var pid: int = -1
	var running: bool = false
	var exit_code: int = -1
	var killed: bool = false
	var flooded: bool = false  # its log passed LOG_MAX_BYTES
	var started_ms: int = 0
	var ended_ms: int = 0
	var offset: int = 0
	var partial: PackedByteArray = []
	var block: PackedStringArray = []
	## A line went into `block` in this poll: the rest of that file's lines may still be on their way.
	var fresh: bool = false
	var started: bool = false
	var summary: String = ""
	var reported: Dictionary[String, bool] = {}
	var problems: PackedStringArray = []


var _file_line: RegEx = RegEx.create_from_string("^(PASS|FAIL) (\\S+\\.gd) \\((\\d+) checks, (?:\\d+ failure\\(s\\), )?(\\d+) ms\\)$")
## Held for the whole run, so that a second run without a base goes to the next one.
var _port_lock: TCPServer = null
var _passed: int = 0
var _failed: PackedStringArray = []
var _checks: int = 0
var _times: Dictionary[String, int] = {}
var _dir: String = Runner.DEFAULT_DIR
var _prefix: String = Runner.DEFAULT_PREFIX


func _initialize() -> void:
	_main()


func _main() -> void:
	await process_frame
	var t0: int = Time.get_ticks_msec()
	var args: Dictionary[String, String] = Runner.parse_args(OS.get_cmdline_user_args())
	var jobs: int = _int_flag(args, "jobs", clampi(floori(OS.get_processor_count() / 2.0), 1, MAX_JOBS))
	var net_jobs: int = _int_flag(args, "net-jobs", NET_JOBS)
	var base_text: String = args.get("port-base", OS.get_environment(Runner.PORT_ENV))
	var base: int = PORT_BASES[0] if base_text.is_empty() else Runner.parse_port_base(base_text, PORT_SPAN)
	var deadline_text: String = args.get("deadline", "")
	var deadline_sec: float = deadline_text.to_float() if deadline_text.is_valid_float() else DEFAULT_DEADLINE_SEC
	if jobs < 1 or net_jobs < 1 or base < 0:
		print("FAIL bad flag: --jobs and --net-jobs take 1 or more, --port-base 1..%d" % (65536 - PORT_SPAN))
		_end(1)
		return
	var passthrough: PackedStringArray = []
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--") and not OWN_FLAGS.has(raw.substr(2).get_slice("=", 0)):
			passthrough.append(raw)

	_dir = args.get("dir", Runner.DEFAULT_DIR)
	_prefix = args.get("prefix", Runner.DEFAULT_PREFIX)
	var only_text: String = args.get("only", "")
	var only: PackedStringArray = only_text.split(",", false)
	var files: PackedStringArray = Runner.discover(_dir, _prefix, only)
	var missing: PackedStringArray = [] if only_text.is_empty() else Runner.unmatched(only_text.split(","), files, _prefix)
	if not missing.is_empty():
		print("FAIL --only: no test file for %s in %s (no file ran)" % [", ".join(missing), _dir])
		_end(1)
		return
	if files.is_empty():
		print("FAIL no test files found")
		_end(1)
		return
	var serial: PackedStringArray = SERIAL.duplicate()
	var serial_text: String = args.get("serial", "")
	var serial_names: PackedStringArray = serial_text.split(",", false)
	missing = Runner.unmatched(serial_names, files, _prefix)
	if not missing.is_empty():
		print("FAIL --serial: no test file for %s among the files of this run (no file ran)" % ", ".join(missing))
		_end(1)
		return
	for name: String in serial_names:
		serial.append(_prefix + name + ".gd")

	var times: Dictionary[String, int] = read_times(SEED_PATH)
	times.merge(read_times(LOCAL_PATH), true)
	var workers: Array[Worker] = plan(files, times, jobs, net_jobs, serial)
	if workers.size() > MAX_WORKERS:
		print("FAIL %d workers do not fit in %d ports (at most %d: lower --jobs or --net-jobs)" % [workers.size(), PORT_SPAN, MAX_WORKERS])
		_end(1)
		return
	if base_text.is_empty() and not args.has("ports-from-parent"):  # those workers use the ports of the run above this one
		base = _claim_base(PORT_BASES, workers.size())
		if base < 0:
			print("FAIL no free ports for this run at %s: other runs hold them (or workers a killed run left)" % [PORT_BASES])
			_end(1)
			return
	var run_dir: String = LOG_ROOT.path_join("%d_%d" % [OS.get_process_id(), Time.get_unix_time_from_system()])
	for root: String in [LOG_ROOT, NET_ROOT] as Array[String]:
		forget_old(root, int(Time.get_unix_time_from_system()) - LOG_DAYS * 86400)
	DirAccess.make_dir_recursive_absolute(run_dir)
	for i: int in workers.size():
		var w: Worker = workers[i]
		w.name = "w%02d" % i
		w.base = base + i * PORT_STRIDE
		w.log_path = run_dir.path_join(w.name + ".log")
	var counts: Dictionary[String, int] = {}
	for w: Worker in workers:
		counts[w.kind] = counts.get(w.kind, 0) + 1
	print("EVENSONG_TESTS start: %d file(s) in %s, %d worker(s) (%d offline, %d network, %d serial), ports %d-%d" % [
		files.size(), _dir, workers.size(), counts.get("offline", 0), counts.get("net", 0),
		counts.get("serial", 0), base, base + PORT_SPAN - 1])
	for w: Worker in workers:
		if w.kind != "serial":
			_launch(w, passthrough)
		print("%s %s ports %d-%d: %d file(s), about %d s, %s" % [w.name, w.kind, w.base,
			w.base + Config.NET_TEST_PORT_COUNT - 1, w.files.size(), roundi(w.est_ms / 1000.0),
			"after the others" if w.kind == "serial" else "pid %d" % w.pid])

	var deadline: int = t0 + int(deadline_sec * 1000.0)
	await _watch(workers, deadline)
	for w: Worker in workers:
		if w.kind == "serial":
			_launch(w, passthrough)
			print("%s serial started, pid %d" % [w.name, w.pid])
	await _watch(workers, deadline)

	var extras: Dictionary[String, bool] = {}
	var not_run: PackedStringArray = []
	for w: Worker in workers:
		for file: String in w.files:
			if not w.reported.has(file):
				not_run.append(file)
		for line: String in w.problems:
			extras["startup errors" if line.begins_with("FAIL (startup)") else ("errors after the last file"
				if line.begins_with("FAIL (after the last file)") else "worker errors")] = true
		if w.killed:
			extras["a worker that flooded its log" if w.flooded else "a worker past the deadline"] = true
		elif w.summary.is_empty():
			extras["a worker ended without its summary"] = true
		elif w.exit_code != 0 and w.problems.is_empty() and _failed_in(w) == 0:
			extras["a worker exited %d" % w.exit_code] = true
	if not not_run.is_empty():
		print("FAIL not run: %s (their worker ended before them, see its log)" % ", ".join(not_run))
	var all_failed: PackedStringArray = _failed + not_run
	var line_parts: PackedStringArray = []
	for w: Worker in workers:
		line_parts.append("%s %d s" % [w.name, roundi((w.ended_ms - w.started_ms) / 1000.0)])
	print("workers: %s" % ", ".join(line_parts))
	if not all_failed.is_empty() or not extras.is_empty():
		var names: PackedStringArray = []
		for file: String in all_failed:
			names.append(file.trim_prefix(_prefix).trim_suffix(".gd"))
		if not names.is_empty():
			print("rerun: --only=%s" % ",".join(names))
		print("worker logs: %s (wNN.log)" % ProjectSettings.globalize_path(run_dir))
	else:
		remove_dir(run_dir)
	if _dir == Runner.DEFAULT_DIR and _prefix == Runner.DEFAULT_PREFIX:
		_save_times(times, args.has("save-seed"))
	var extra_list: PackedStringArray = PackedStringArray(extras.keys())
	print("EVENSONG_TESTS done: %d passed, %d failed, %d checks, %d ms%s" % [_passed, all_failed.size(), _checks,
		Time.get_ticks_msec() - t0, "" if extra_list.is_empty() else " (+ %s)" % ", ".join(extra_list)])
	_end(1 if not all_failed.is_empty() or not extra_list.is_empty() else 0)


## The first of `bases` for a run of `count` workers, held (see claim_base) until this driver ends, or -1.
func _claim_base(bases: Array[int], count: int) -> int:
	for base: int in bases:
		_port_lock = claim_base(base, count)
		if _port_lock != null:
			return base
	return -1


## Claims ports base..base+PORT_SPAN-1 for a run of `count` workers: takes the span's lock (TCP 127.0.0.1 on its last port, which no
## worker uses) and checks that each worker's block is free. Returns the held lock, or null.
static func claim_base(base: int, count: int) -> TCPServer:
	var lock: TCPServer = TCPServer.new()
	if lock.listen(base + PORT_SPAN - 1, "127.0.0.1") != OK:
		return null
	for i: int in count:
		var block: TCPServer = Runner.claim_port_block(base + i * PORT_STRIDE, Config.NET_TEST_PORT_COUNT)
		if block == null:
			lock.stop()
			return null
		block.stop()
	return lock


## Workers for `files`: SERIAL ones in one "serial" worker, test_net*.gd in up to `net_jobs` "net"
## workers, the rest in up to `jobs` "offline" ones, each packed longest first by `times`. Ports go by
## position: the worker with test_core.gd last.
static func plan(files: PackedStringArray, times: Dictionary[String, int], jobs: int, net_jobs: int,
		serial: PackedStringArray) -> Array[Worker]:
	var offline: PackedStringArray = []
	var net: PackedStringArray = []
	var alone: PackedStringArray = []
	for file: String in files:
		if serial.has(file):
			alone.append(file)
		elif file.begins_with(NET_PREFIX):
			net.append(file)
		else:
			offline.append(file)
	var out: Array[Worker] = []
	out.append_array(pack(net, times, NET_GUESS_MS, net_jobs, "net"))
	out.append_array(pack(offline, times, GUESS_MS, jobs, "offline"))
	out.append_array(pack(alone, times, NET_GUESS_MS, 1, "serial"))
	for i: int in out.size():
		if out[i].files.has(CORE_FILE):
			var core: Worker = out[i]
			out.remove_at(i)
			out.append(core)
			break
	return out


## `files` in at most `count` workers of `kind`: longest first, each to the worker with the least time
## so far. A file without a time gets the median of the known ones, else `guess`.
static func pack(files: PackedStringArray, times: Dictionary[String, int], guess: int, count: int,
		kind: String) -> Array[Worker]:
	var known: Array[int] = []
	for file: String in files:
		if times.has(file):
			known.append(times[file])
	known.sort()
	var fallback: int = guess if known.is_empty() else known[floori(known.size() / 2.0)]
	var order: Array[String] = []
	var ms: Dictionary[String, int] = {}
	for file: String in files:
		order.append(file)
		ms[file] = times.get(file, fallback)
	order.sort_custom(func(a: String, b: String) -> bool: return ms[a] > ms[b] or (ms[a] == ms[b] and a < b))
	var out: Array[Worker] = []
	for file: String in order:
		var target: Worker = null
		if out.size() < count:
			target = Worker.new()
			target.kind = kind
			out.append(target)
		else:
			target = out[0]
			for w: Worker in out:
				if w.est_ms < target.est_ms:
					target = w
		target.files.append(file)
		target.est_ms += ms[file]
	for w: Worker in out:
		w.files.sort()
	return out


func _launch(w: Worker, passthrough: PackedStringArray) -> void:
	var names: PackedStringArray = []
	for file: String in w.files:
		names.append(file.trim_prefix(_prefix).trim_suffix(".gd"))
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file",
		ProjectSettings.globalize_path(w.log_path), "--script", "res://tests/run_all.gd", "--", "--only=" + ",".join(names),
		"--port-base=%d" % w.base]
	args.append_array(passthrough)
	w.started_ms = Time.get_ticks_msec()
	w.pid = OS.create_process(OS.get_executable_path(), args, false)
	w.running = w.pid > 0
	if not w.running:
		w.ended_ms = w.started_ms
		w.problems.append("FAIL %s did not start" % w.name)
		print(w.problems[-1])


## Prints what the running workers log until all have ended; kills those past `deadline`.
func _watch(workers: Array[Worker], deadline: int) -> void:
	while true:
		var any: bool = false
		for w: Worker in workers:
			if not w.running:
				continue
			_read(w)
			# run_all.gd prints a file's lines together: once a poll adds none, its block is whole.
			if not w.fresh and w.partial.is_empty():
				_flush(w)
			w.fresh = false
			w.flooded = w.offset > LOG_MAX_BYTES
			if OS.is_process_running(w.pid) and (w.flooded or Time.get_ticks_msec() >= deadline):
				kill_tree(w.pid)
				w.killed = true
				var gone: int = Time.get_ticks_msec() + 5000
				while not is_gone(w.pid) and Time.get_ticks_msec() < gone:
					await create_timer(0.05).timeout
			if not w.killed and OS.is_process_running(w.pid):
				any = true
				continue
			w.running = false
			w.ended_ms = Time.get_ticks_msec()
			w.exit_code = -1 if w.killed else OS.get_process_exit_code(w.pid)
			_read(w)
			if not w.partial.is_empty():
				_take(w, w.partial.get_string_from_utf8().trim_suffix("\r"))
				w.partial = PackedByteArray()
			_flush(w)
			if w.killed and w.flooded:
				print("FAIL %s logged more than %d MB: killed with its child processes (an error over and over? a tree not imported?)  [%s]" % [w.name,
					LOG_MAX_BYTES / 1024 / 1024, w.name])
			elif w.killed:
				print("FAIL %s past the deadline: killed with its child processes (--deadline=<sec>)  [%s]" % [w.name, w.name])
			elif w.summary.is_empty():
				print("FAIL %s ended without its summary (exit %d): it crashed or quit  [%s]" % [w.name, w.exit_code, w.name])
		if not any:
			return
		await create_timer(POLL_SEC).timeout


## Takes the complete lines `w` logged since the last read.
func _read(w: Worker) -> void:
	var f: FileAccess = FileAccess.open(w.log_path, FileAccess.READ)
	if f == null:
		return
	var size: int = f.get_length()
	if size <= w.offset:
		f.close()
		return
	f.seek(w.offset)
	var data: PackedByteArray = w.partial + f.get_buffer(size - w.offset)
	f.close()
	w.offset = size
	var cut: int = data.rfind(10)
	if cut < 0:
		w.partial = data
		return
	w.partial = data.slice(cut + 1)
	for line: String in data.slice(0, cut).get_string_from_utf8().split("\n"):
		_take(w, line.trim_suffix("\r"))


## One line of a worker's log: its run_all.gd lines are kept (a file's line with the indented ones after
## it go out together), engine lines are left in the log.
func _take(w: Worker, line: String) -> void:
	if not w.started:
		w.started = line.begins_with("EVENSONG_TESTS start:")
		return
	if line.begins_with("EVENSONG_TESTS done:"):
		_flush(w)
		w.summary = line
		return
	if line.begins_with("PASS ") or line.begins_with("FAIL"):
		_flush(w)
		var m: RegExMatch = _file_line.search(line)
		if m == null:
			w.problems.append(line)
			w.block.append("%s  [%s]" % [line, w.name])
			w.fresh = true
			return
		var file: String = m.get_string(2)
		w.reported[file] = true
		_checks += m.get_string(3).to_int()
		_times[file] = m.get_string(4).to_int()
		if m.get_string(1) == "PASS":
			_passed += 1
		else:
			_failed.append(file)
		w.block.append(line)
		w.fresh = true
		return
	if line.begins_with("  - ") or line.begins_with("  * ") or line.begins_with("  ! "):
		w.block.append(line)
		w.fresh = true


func _flush(w: Worker) -> void:
	if not w.block.is_empty():
		print("\n".join(w.block))
		w.block.clear()


func _failed_in(w: Worker) -> int:
	var n: int = 0
	for file: String in w.files:
		if _failed.has(file):
			n += 1
	return n


## Rewrites LOCAL_PATH with this run's durations (and SEED_PATH with --save-seed), for files that exist.
func _save_times(times: Dictionary[String, int], to_seed: bool) -> void:
	var local: Dictionary[String, int] = read_times(LOCAL_PATH)
	local.merge(_times, true)
	var existing: PackedStringArray = Runner.discover(Runner.DEFAULT_DIR, Runner.DEFAULT_PREFIX, [])
	write_times(LOCAL_PATH, local, existing)
	if to_seed:
		times.merge(local, true)
		write_times(SEED_PATH, times, existing)
		print("timings written to %s" % SEED_PATH)


## "test_x.gd <ms>" lines ("#" lines are comments).
static func read_times(path: String) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	if not FileAccess.file_exists(path):
		return out
	for raw: String in FileAccess.get_file_as_string(path).split("\n"):
		var parts: PackedStringArray = raw.strip_edges().split(" ", false)
		if parts.size() == 2 and not parts[0].begins_with("#") and parts[1].is_valid_int():
			out[parts[0]] = parts[1].to_int()
	return out


static func write_times(path: String, times: Dictionary[String, int], keep: PackedStringArray) -> void:
	var names: Array[String] = []
	for file: String in times:
		if keep.has(file):
			names.append(file)
	names.sort()
	var text: String = "# Test file durations (ms) for tests/run_parallel.gd: last measured under the parallel run.\n"
	for file: String in names:
		text += "%s %d\n" % [file, times[file]]
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("  ! cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(text)
	f.close()


## Ends `pid` and every process it started, and theirs (taskkill /T on Windows; elsewhere the tree `ps` shows,
## `pid` stopped before `ps` looks, so that it starts nothing in between, and ended first).
static func kill_tree(pid: int) -> void:
	if OS.get_name() == "Windows":
		OS.execute("taskkill", ["/F", "/T", "/PID", str(pid)])
		return
	OS.execute("kill", ["-STOP", str(pid)])
	var tree_pids: PackedInt64Array = descendants(pid)
	OS.kill(pid)
	for child: int in tree_pids:
		OS.kill(child)


## The processes under `pid` (not on Windows), a parent before its children.
static func descendants(pid: int) -> PackedInt64Array:
	var output: Array = []
	var out: PackedInt64Array = []
	if OS.execute("ps", ["-A", "-o", "pid=,ppid="], output) != 0 or output.is_empty():
		return out
	var children: Dictionary[int, PackedInt64Array] = {}
	for line: String in str(output[0]).split("\n", false):
		var parts: PackedStringArray = line.split(" ", false)
		if parts.size() == 2:
			var parent: int = parts[1].to_int()
			var under: PackedInt64Array = children.get(parent, PackedInt64Array())
			under.append(parts[0].to_int())
			children[parent] = under
	var todo: Array[int] = [pid]
	while not todo.is_empty():
		var parent: int = todo.pop_front()
		var under: PackedInt64Array = children.get(parent, PackedInt64Array())
		for child: int in under:
			out.append(child)
			todo.append(child)
	return out


## True once a child given to OS.kill() is gone. On Linux and macOS OS.kill() waits for the child itself, and asking
## OS.is_process_running() about it afterwards is an engine error, so /proc is asked instead (macOS has none: there it
## counts as gone).
static func is_gone(pid: int) -> bool:
	if OS.get_name() == "Windows":
		return not OS.is_process_running(pid)
	return not DirAccess.dir_exists_absolute("/proc/%d" % pid)


static func _int_flag(args: Dictionary[String, String], key: String, fallback: int) -> int:
	if not args.has(key):
		return fallback
	var text: String = args[key]
	return text.to_int() if text.is_valid_int() else -1


## Removes the run folders in `root` in which nothing was written since `before` (unix time).
static func forget_old(root: String, before: int) -> void:
	if not DirAccess.dir_exists_absolute(root):
		return  # nothing has run here yet
	for run: String in DirAccess.get_directories_at(root):
		var dir: String = root.path_join(run)
		if _last_write(dir) < before:
			_remove_tree(dir)


static func _last_write(dir: String) -> int:
	var last: int = FileAccess.get_modified_time(dir)
	for file: String in DirAccess.get_files_at(dir):
		last = maxi(last, FileAccess.get_modified_time(dir.path_join(file)))
	return last


static func _remove_tree(dir: String) -> void:
	var at: DirAccess = DirAccess.open(dir)
	if at == null:
		return
	for sub: String in at.get_directories():
		if not at.is_link(sub):
			_remove_tree(dir.path_join(sub))
	remove_dir(dir)


static func remove_dir(dir: String) -> void:
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func _end(code: int) -> void:
	quit(code)
