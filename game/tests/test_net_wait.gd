extends "res://tests/test_net_session.gd"
## A guest is told that he waits for the host's answer (HostWait, SessionClient.waits) in a real session: separate processes over localhost ENet,
## tests/test_net_session.gd's helpers.
##   wait    host + guest, both at rest (the host sends nothing then): nothing is said. The guest's own game stands still for longer than
##           Config.NET_WAIT_TICKS: nothing is said. The host's does: it is said once, and no more after his first word.

const OWN_STALL_MS: int = 3600
const HOST_STALL_MS: int = 4200
const HOST: String = "mark:rest;wait:1020;stall:%d;wait:360" % HOST_STALL_MS
const GUEST: String = "wait:360;stall:%d;wait:60;mark:woke;wait:600" % OWN_STALL_MS


func run() -> Array[String]:
	_exe = OS.get_executable_path()
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("wait_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	_check_place()
	await _session_wait()
	_check_logs()
	if failures.is_empty():
		_remove_dir(_run_dir)
	return failures


## Under all that the top middle holds, in the view, and the words the HUD's font has.
func _check_place() -> void:
	var at: Vector2i = HostWait.top_middle(Config.VIEW_SIZE)
	var plate: Rect2i = Hud.mid_plate(at, HostWait.WORDS)
	check(plate.position.y >= Hud.centre_stack_end(true, true) and plate.end.y < Config.VIEW_SIZE.y / 2 - 2 * Config.TILE, "the line stands over his head (%s)" % plate)
	check(Rect2i(Vector2i.ZERO, Config.VIEW_SIZE).encloses(plate), "and in the view")


func _session_wait() -> void:
	var dir: String = _session_dir("wait")
	var port: int = _port()
	if not check(port > 0, "wait: free port"):
		return
	var host: Instance = _launch(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--class=paladin", "--bot=" + HOST], 90)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "wait: host listens"):
		await _reap()
		return
	var guest: Instance = _launch(dir, "guest", ["--join=127.0.0.1:%d" % port, "--class=archer", "--bot=" + GUEST], 90)
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("guest.json")], 80.0), "wait: both wrote their results")
	await _reap()
	if not _load_results(dir, [host, guest]):
		return
	_expect_codes("wait", {host: 0, guest: 0})
	check_eq(_num(host.result, "stalled_ms"), float(HOST_STALL_MS), "wait: the host stood still")
	check_eq(_num(guest.result, "stalled_ms"), float(OWN_STALL_MS), "wait: and the guest before him")
	check_eq(_num(guest.result, "waits_told"), 1.0, "wait: he is told once: not while both rest, nor as he wakes himself")
	check_eq(_num(host.result, "waits_told"), 0.0, "wait: the host waits for nobody")
	var said: int = _log_line(guest, "host silent for")
	check(said > _log_line(guest, "mark woke"), "wait: and it was for the host's (line %d)" % said)
	check(_log_line(guest, "host answers again") > said, "wait: his first word ends it")
	note("wait: the longest silence %s ticks" % guest.result.get("silent_peak"))


## The first line of `inst`'s log that has `words` (-1: none).
static func _log_line(inst: Instance, words: String) -> int:
	var lines: PackedStringArray = FileAccess.get_file_as_string(inst.log_path).split("\n")
	for i: int in lines.size():
		if lines[i].contains(words):
			return i
	return -1
