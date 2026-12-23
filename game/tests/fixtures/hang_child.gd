extends "res://tests/base_test.gd"
## tests/test_parallel.gd: a file that starts a process of its own (as the session tests do), writes that pid to --hang-pid=<file> and
## never ends, so that the parallel runner's --deadline has to end both. Not a game test.


const Runner := preload("res://tests/run_all.gd")


func run() -> Array[String]:
	var path: String = Runner.parse_args(OS.get_cmdline_user_args()).get("hang-pid", "")
	var pid: int = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/run_all.gd", "--", "--dir=res://tests/fixtures", "--prefix=case_", "--only=timeout", "--timeout=60",
		"--ports-from-parent=%d" % Runner.port_first], false)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(str(pid))
	f.close()  # this file is killed before it ends: nothing else would write it out
	await tree.create_timer(60.0).timeout
	return failures
