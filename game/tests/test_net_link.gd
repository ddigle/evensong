extends "res://tests/test_net_session.gd"
## The real sessions "lag" (with "drop") and "stall" (separate processes over localhost ENet; the sessions, their helpers and checks are
## tests/test_net_session.gd's, see its file comment). Kept in a file of their own since loop 12-23: with them that file ran 91 s of the runner's
## 120 s per file in the full run, and past it on a machine busy with something else. The runner flags of test_net_session.gd apply (--net-exe, --net-keep).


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
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("link_%d_%d" % [OS.get_process_id(),
		Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	var t0: int = Time.get_ticks_msec()
	await _session_lag()
	await _session_stall()
	_check_logs()
	note("lag and stall sessions took %.1f s; run folder %s" % [(Time.get_ticks_msec() - t0) / 1000.0,
		_run_dir if (_keep or not failures.is_empty()) else "(removed)"])
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	return failures
