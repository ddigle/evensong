extends "res://tests/base_test.gd"
## tests/run_parallel.gd: its plan (longest first into the least loaded worker of the file's kind, unknown
## files at the median, the worker with test_core.gd on the top port block, SERIAL files alone) and one
## real run on tests/fixtures in three workers: the merged file lines, summary and exit code are
## run_all.gd's for the same files (test_core.gd checks those).

const Parallel := preload("res://tests/run_parallel.gd")
const Runner := preload("res://tests/run_all.gd")
const Core := preload("res://tests/test_core.gd")
const CHILD_DEADLINE_SEC: float = 90.0


func run() -> Array[String]:
	_check_plan()
	await _check_fixture_run()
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


## Runs run_parallel.gd on the fixtures in a child process (the workers use this run's port block:
## the fixtures bind no port) and compares its lines with what the fixtures must give.
func _check_fixture_run() -> void:
	var log_path: String = ProjectSettings.globalize_path("user://parallel_child_%d_%d.log" % [OS.get_process_id(),
		Time.get_ticks_usec()])
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path,
		"--script", "res://tests/run_parallel.gd", "--", "--dir=res://tests/fixtures", "--prefix=case_", "--timeout=2",
		"--jobs=3", "--ports-from-parent=%d" % Runner.port_first]
	var t0: int = Time.get_ticks_msec()
	var pid: int = OS.create_process(OS.get_executable_path(), args, false)
	if not check(pid > 0, "parallel runner child started"):
		return
	var deadline: int = t0 + int(CHILD_DEADLINE_SEC * 1000.0)
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await tree.create_timer(0.05).timeout
	if not check(not OS.is_process_running(pid), "the parallel runner ended within %.0f s" % CHILD_DEADLINE_SEC):
		Parallel.kill_tree(pid)
		return
	var code: int = OS.get_process_exit_code(pid)
	var text: String = FileAccess.get_file_as_string(log_path)
	DirAccess.remove_absolute(log_path)
	check_eq(code, 1, "exit 1 when fixtures fail")
	check_has(text, "3 worker(s) (3 offline", "three workers")
	for file: String in Core.FIXTURES:
		var want: String = Core.FIXTURES[file]
		var hits: int = 0
		for line: String in text.split("\n"):
			if line.begins_with("%s %s " % [want, file]):
				hits += 1
		check_eq(hits, 1, "fixture %s: one %s line" % [file, want])
	check_has(text, "EVENSONG_TESTS done: 2 passed, 9 failed, 3 checks, ", "merged summary")
	check_has(text, "  - wrong sum: expected 3", "a failure's message follows its file")
	check_has(text, "rerun: --only=", "the failed files to rerun")
	# The run kept its worker logs (files failed): remove them.
	for line: String in text.split("\n"):
		if line.begins_with("worker logs: "):
			var dir: String = line.trim_prefix("worker logs: ").get_slice(" (", 0)
			check(dir.contains("test_parallel"), "worker log folder %s" % dir)
			Parallel.remove_dir(dir)
	note("fixtures in three workers: %d ms" % (Time.get_ticks_msec() - t0))
