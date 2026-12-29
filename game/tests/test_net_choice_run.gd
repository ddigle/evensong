extends "res://tests/test_net_session.gd"
## The choice skills (key 3, docs/design/combat.md) in a real session: separate processes over localhost ENet, tests/test_net_session.gd's helpers.
## The rules and all ten skills: tests/test_net_choice.gd (one process).
##   window  host (paladin, --test-choice) + c1 (cleric, 60 ms of delay and some loss) + a late c2 (archer). c1 asks for the rose window (her
##           second choice skill) in the altar's light, casts it beside her and c2 joins while it stands: everyone's machine shows that one
##           cast, the host has it in the world's collection, and c1's key 3 rests as the host says.

const HOST: String = "select:8;walkto:60,52;wait:900"
const C1: String = "select:8;wait:30;choose:2;wait:40;aimat:66,50;wait:4;skill:3;wait:40;mark:window;wait:600"
const C2: String = "wait:20;mark:seen;walkto:60,45;walkto:63,45;wait:200"


func run() -> Array[String]:
	_exe = OS.get_executable_path()
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("choice_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	await _session_window()
	_check_logs()
	if failures.is_empty():
		_remove_dir(_run_dir)
	return failures


func _session_window() -> void:
	var dir: String = _session_dir("window")
	var port: int = _port()
	if not check(port > 0, "window: free port"):
		return
	var host: Instance = _launch(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=2", "--class=paladin", "--test-choice", "--bot=" + HOST], 90)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "window: host listens"):
		await _reap()
		return
	var c1: Instance = _launch(dir, "c1", ["--join=127.0.0.1:%d" % port, "--class=cleric", "--bot=" + C1, "--net-lag=60", "--net-loss=5"], 90)
	var c2: Instance = _launch(dir, "c2", ["--join=127.0.0.1:%d" % port, "--class=archer", "--bot=" + C2, "--test-join-when=" + dir.path_join("c1.window.marker")], 90)
	var everyone: Array[Instance] = [host, c1, c2]
	var files: Array[String] = []
	for inst: Instance in everyone:
		files.append(dir.path_join(inst.name + ".json"))
	check(await _wait_files(files, 80.0), "window: every instance wrote its result")
	await _reap()
	if not _load_results(dir, everyone):
		return
	_expect_codes("window", {host: 0, c1: 0, c2: 0})
	_check_agreement("window", host, [c1, c2], 3)
	var slot: int = roundi(_num(c1.result, "slot"))
	var lines: PackedStringArray = _log_lines(host)
	check(_line_with(lines, " choice slot=%d class=cleric skill=rose_window" % slot) != "" and _count_lines(lines, " request_refused slot=%d choose" % slot) == 0,
		"window: the host took c1's choice")
	check_eq(_count_lines(lines, " cast slot=%d map=0 skill=rose_window " % slot), 1, "window: and cast it for her")
	var cast_at: int = _first_line(lines, " cast slot=%d " % slot)
	check(cast_at >= 0 and _first_line(lines, " slot=2 class=archer") > cast_at, "setup: c2 came in after it began")
	for c: Instance in [c1, c2]:
		var combat: Dictionary = c.result.get("combat", {})
		var seen: Dictionary = combat.get("skill_events", {})
		check_eq(roundi(_num(seen, "cast")), 1, "window/%s: shown once (%s)" % [c.name, seen])
