extends "res://tests/base_test.gd"
## tests/run_parallel.gd: its plan (longest first into the least loaded worker of the file's kind, unknown
## files at the median, the worker with test_core.gd on the top port block, SERIAL files alone) and five
## real runs on tests/fixtures in child processes at once: all fixtures in three workers (the merged file
## lines, summary and exit code are run_all.gd's for the same files, which test_core.gd checks), a green
## run (exit 0), a run whose file lines must show as each file ends and whose --serial= file runs after
## the others, and a worker given a held --port-base (it fails at startup, its file is reported not run),
## and one past its --deadline whose file started a process of its own (both ended, no engine error).

const Parallel := preload("res://tests/run_parallel.gd")
const Runner := preload("res://tests/run_all.gd")
const Core := preload("res://tests/test_core.gd")
const CHILD_DEADLINE_SEC: float = 90.0
## case_timeout.gd's --timeout in the lag run: its line comes this long after case_pass.gd's.
const LAG_TIMEOUT_SEC: int = 3
## case_pass.gd's line must show at least this long before case_timeout.gd's (the old runner held a
## worker's line until its next file ended: both came together).
const LAG_GAP_MS: int = 1000
## The hang run's --deadline: its worker has started its own child long before.
const HANG_DEADLINE_SEC: int = 12


## A child run_parallel.gd on the fixtures and what it printed.
class Child:
	extends RefCounted
	var pid: int = -1
	var log_path: String = ""
	## With `second`: how long before the first line starting with `second`, one starting with `first`
	## was in the output.
	var first: String = ""
	var second: String = ""
	var first_ms: int = -1
	var second_ms: int = -1
	var code: int = -1
	var text: String = ""


## The ports _hold_base() took.
var _held: Array[TCPServer] = []


## What old runs left goes, what was written since stays.
func _check_forget_old() -> void:
	var root: String = "user://test_forget_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(root.path_join("one/sub"))
	for file: String in ["one/w00.log", "one/sub/host.log"]:
		FileAccess.open(root.path_join(file), FileAccess.WRITE).store_string("x")
	var now: int = int(Time.get_unix_time_from_system())
	Parallel.forget_old(root, now - 60)
	check(FileAccess.file_exists(root.path_join("one/sub/host.log")), "a run written to just now stays")
	Parallel.forget_old(root, now + 60)
	check(DirAccess.dir_exists_absolute(root) and DirAccess.get_directories_at(root).is_empty(), "an old one goes with all in it")
	DirAccess.remove_absolute(root)


func run() -> Array[String]:
	_check_plan()
	_check_forget_old()
	var t0: int = Time.get_ticks_msec()
	var parent_ports: String = "--ports-from-parent=%d" % Runner.port_first  # the fixtures bind no port
	var all: Child = _start(["--timeout=2", "--jobs=3", parent_ports])
	var green: Child = _start(["--only=pass,allowed", "--jobs=2", parent_ports])
	var lag: Child = _start(["--only=pass,timeout,allowed", "--jobs=1", "--serial=allowed",
		"--timeout=%d" % LAG_TIMEOUT_SEC, parent_ports], "PASS case_pass.gd ", "FAIL case_timeout.gd ")
	var held: Child = _start(["--only=pass", "--jobs=1", "--port-base=%d" % Runner.port_first])
	var pid_path: String = ProjectSettings.globalize_path("user://parallel_hang_%d.pid" % OS.get_process_id())
	var hang: Child = _start(["--prefix=hang_", "--jobs=1", "--deadline=%d" % HANG_DEADLINE_SEC, "--hang-pid=" + pid_path, parent_ports])
	var taken: int = _hold_base()
	var env: String = OS.get_environment(Runner.PORT_ENV)
	OS.unset_environment(Runner.PORT_ENV)
	var second_run: Child = _start(["--only=pass", "--jobs=1"])
	if not env.is_empty():
		OS.set_environment(Runner.PORT_ENV, env)
	await _wait([all, green, lag, held, hang, second_run])
	_check_second_run(second_run, taken)
	_check_fixture_run(all)
	_check_green_run(green)
	_check_lines_and_serial(lag)
	_check_held_port_base(held)
	_check_deadline(hang, pid_path)
	note("six fixture runs at once: %d ms" % (Time.get_ticks_msec() - t0))
	return failures


func _check_plan() -> void:
	var times: Dictionary[String, int] = {"test_a.gd": 50, "test_b.gd": 40, "test_c.gd": 30, "test_d.gd": 20,
		"test_e.gd": 10, "test_net_x.gd": 100, "test_net_y.gd": 60, "test_net_z.gd": 50}
	var files: PackedStringArray = ["test_a.gd", "test_b.gd", "test_c.gd", "test_core.gd", "test_d.gd", "test_e.gd",
		"test_net_w.gd", "test_net_x.gd", "test_net_y.gd", "test_net_z.gd", "test_slow.gd"]
	var workers: Array[Parallel.Worker] = Parallel.plan(files, times, 2, 2, ["test_slow.gd"])
	var got: Array[String] = []
	for w: Parallel.Worker in workers:
		got.append("%s %d %s" % [w.kind, w.est_ms, ",".join(w.files)])
	# net: x 100, then w (unknown: the median 60, before y by name), y, z -> [x, z] 150 and [w, y] 120.
	# offline: a 50, b 40, c 30, core (unknown: 30), d 20, e 10 -> [a, core, e] 90 and [b, c, d] 90, the
	# one with test_core.gd moved to the end (the top port block).
	var want: Array[String] = ["net 150 test_net_x.gd,test_net_z.gd", "net 120 test_net_w.gd,test_net_y.gd",
		"offline 90 test_b.gd,test_c.gd,test_d.gd", "serial %d test_slow.gd" % Parallel.NET_GUESS_MS,
		"offline 90 test_a.gd,test_core.gd,test_e.gd"]
	check_eq(got, want, "plan: longest first, the least loaded worker, test_core.gd last")
	check_eq(Parallel.plan(["test_a.gd"], times, 8, 3, []).size(), 1, "no empty workers")
	check(Parallel.MAX_WORKERS >= Parallel.MAX_JOBS + Parallel.NET_JOBS + 1,
		"the default workers fit in the run's ports (%d at most)" % Parallel.MAX_WORKERS)
	check_eq(Parallel.PORT_STRIDE % Config.NET_TEST_PORT_COUNT, 0, "worker blocks on the test_core.gd probe grid")


## All fixtures in three workers.
func _check_fixture_run(c: Child) -> void:
	check_eq(c.code, 1, "exit 1 when fixtures fail")
	check_has(c.text, "3 worker(s) (3 offline", "three workers")
	for file: String in Core.FIXTURES:
		var want: String = Core.FIXTURES[file]
		var hits: int = 0
		for line: String in c.text.split("\n"):
			if line.begins_with("%s %s " % [want, file]):
				hits += 1
		check_eq(hits, 1, "fixture %s: one %s line" % [file, want])
	check_has(c.text, "EVENSONG_TESTS done: 2 passed, 10 failed, 3 checks, ", "merged summary")
	check_has(c.text, "  - wrong sum: expected 3", "a failure's message follows its file")
	check_has(c.text, "rerun: --only=", "the failed files to rerun")


## Only passing fixtures, in two workers: exit 0, nothing to rerun, no logs kept.
func _check_green_run(c: Child) -> void:
	check_eq(c.code, 0, "exit 0 when every file passes")
	check_has(c.text, "EVENSONG_TESTS done: 2 passed, 0 failed, ", "green summary")
	check(not c.text.contains("rerun:") and not c.text.contains("worker logs:"), "a green run names nothing to rerun")


## One worker runs case_pass.gd, then case_timeout.gd until its --timeout: case_pass.gd's line must be
## printed while case_timeout.gd still runs. case_allowed.gd (--serial=) runs after, alone.
func _check_lines_and_serial(c: Child) -> void:
	check_eq(c.code, 1, "the lag run fails (case_timeout.gd)")
	var gap: int = -1 if c.first_ms < 0 or c.second_ms < 0 else c.second_ms - c.first_ms
	check(gap >= LAG_GAP_MS, "a worker's file line shows when the file ends, not with its next file (%d ms before it)" % gap)
	check_has(c.text, "2 worker(s) (1 offline, 0 network, 1 serial)", "--serial= puts its file in a serial worker")
	var lines: PackedStringArray = c.text.split("\n")
	var timeout_at: int = -1
	var serial_at: int = -1
	for i: int in lines.size():
		if lines[i].begins_with("FAIL case_timeout.gd "):
			timeout_at = i
		elif lines[i].begins_with("PASS case_allowed.gd "):
			serial_at = i
	check(timeout_at >= 0 and serial_at > timeout_at, "the serial file runs after the other workers ended")
	check_has(c.text, "EVENSONG_TESTS done: 2 passed, 1 failed, ", "lag run summary")


## A worker's own --port-base reaches its run_all.gd: this run holds that block, so the worker fails at
## startup and its file is reported as not run.
func _check_held_port_base(c: Child) -> void:
	check_eq(c.code, 1, "exit 1 when a worker cannot claim its ports")
	check_has(c.text, "w00 offline ports %d-%d" % [Runner.port_first, Runner.port_last], "worker 0 on the run's base")
	check_has(c.text, "FAIL (startup)", "the worker's startup failure is printed")
	check_has(c.text, "FAIL not run: case_pass.gd", "its file is reported not run")


## A worker past the deadline: it and the process its file started are ended, and the runner itself logs no engine error
## (on Linux it asked OS.is_process_running() about a pid OS.kill() had already waited for).
func _check_deadline(c: Child, pid_path: String) -> void:
	check_eq(c.code, 1, "exit 1 when a worker runs past the deadline")
	check_has(c.text, "FAIL w00 past the deadline: killed with its child processes", "the killed worker is named")
	check_has(c.text, "FAIL not run: hang_child.gd", "its file is reported not run")
	check(not c.text.contains("ERROR:"), "no engine error from ending it: %s" % c.text.right(600))
	var pid: int = FileAccess.get_file_as_string(pid_path).to_int()
	DirAccess.remove_absolute(pid_path)
	if check(pid > 0, "the hanging file started its own process"):
		check(OS.get_name() == "Windows" or Parallel.is_gone(pid), "the process its file started was ended too (pid %d)" % pid)


## Holds the ports a parallel run without a base would take now, as another run does (its lock and its first worker's block). Returns
## their base.
func _hold_base() -> int:
	for base: int in Parallel.PORT_BASES:
		var span: TCPServer = Parallel.claim_base(base, 1)
		if span == null:
			continue
		var block: TCPServer = Runner.claim_port_block(base, Config.NET_TEST_PORT_COUNT)
		check(block != null and Parallel.claim_base(base, 1) == null, "a run's ports cannot be claimed twice")
		span.stop()
		check(Parallel.claim_base(base, 1) == null, "nor while a worker of a killed run still holds a block")
		_held = [block]
		return base
	fail("no base of %s is free for the check" % [Parallel.PORT_BASES])
	return -1


## A run beside another one: without a base it goes to free ports instead of failing on the taken ones.
func _check_second_run(c: Child, taken: int) -> void:
	for block: TCPServer in _held:
		block.stop()
	check_eq(c.code, 0, "a second parallel run beside another passes: %s" % c.text.right(400))
	check(not c.text.contains("ports %d-" % taken), "on other ports than %d" % taken)


## Starts run_parallel.gd on the fixtures with `user_args` (after --dir and --prefix) in a child process.
func _start(user_args: PackedStringArray, first: String = "", second: String = "") -> Child:
	var c: Child = Child.new()
	c.first = first
	c.second = second
	c.log_path = ProjectSettings.globalize_path("user://parallel_child_%d_%d.log" % [OS.get_process_id(),
		Time.get_ticks_usec()])
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file",
		c.log_path, "--script", "res://tests/run_parallel.gd", "--", "--dir=res://tests/fixtures", "--prefix=case_"]
	args.append_array(user_args)
	c.pid = OS.create_process(OS.get_executable_path(), args, false)
	check(c.pid > 0, "parallel runner child started (%s)" % " ".join(user_args))
	return c


## Waits for the children (killing those still running after CHILD_DEADLINE_SEC), noting when their
## `first` / `second` lines show, and takes their exit codes and output. A run that failed kept its
## worker logs: they are removed.
func _wait(children: Array[Child]) -> void:
	var deadline: int = Time.get_ticks_msec() + int(CHILD_DEADLINE_SEC * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var any: bool = false
		for c: Child in children:
			if c.pid <= 0 or not OS.is_process_running(c.pid):
				continue
			any = true
			if c.first.is_empty() or c.second_ms >= 0 or not FileAccess.file_exists(c.log_path):
				continue
			var text: String = "\n" + FileAccess.get_file_as_string(c.log_path)
			if c.first_ms < 0 and text.contains("\n" + c.first):
				c.first_ms = Time.get_ticks_msec()
			if text.contains("\n" + c.second):
				c.second_ms = Time.get_ticks_msec()
		if not any:
			break
		await tree.create_timer(0.05).timeout
	for c: Child in children:
		if c.pid <= 0:
			continue
		if not check(not OS.is_process_running(c.pid), "the parallel runner ended within %.0f s" % CHILD_DEADLINE_SEC):
			Parallel.kill_tree(c.pid)
			continue
		c.code = OS.get_process_exit_code(c.pid)
		c.text = FileAccess.get_file_as_string(c.log_path)
		DirAccess.remove_absolute(c.log_path)
		if c.second_ms < 0:
			c.second_ms = Time.get_ticks_msec()
		for line: String in c.text.split("\n"):
			if line.begins_with("worker logs: "):
				var dir: String = line.trim_prefix("worker logs: ").get_slice(" (", 0)
				check(dir.contains("test_parallel"), "worker log folder %s" % dir)
				Parallel.remove_dir(dir)
