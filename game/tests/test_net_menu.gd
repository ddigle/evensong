extends "res://tests/test_net_session.gd"
## 2-4 (game-concept §14 "함께"): sessions started from the start menu, in real processes over ENet on 127.0.0.1. tests/fixtures/menu_driver.gd
## clicks and types in each window as a person does.
##   room   host and guest, both from the menu. The host makes a character and a world and opens the room. The guest comes with the host's
##          class: back at the address with the reason, then another character gets in from the same screen. It leaves from the pause menu
##          (its character written as "left"), comes back with the remembered address and its saved character (a second session in one
##          process). Another process cannot open a room on the same port and is told so. The host closes the room: it is asked first, both
##          files are written, the guest is told and goes to the start menu. The host opens the same world again on the same port.
##   flags  a host started by flags as before (full: --max-players=1) refuses the menu's guest with the reason; a port nobody listens on:
##          취소 and Esc give up at once, waiting it out says what to check


func run() -> Array[String]:
	_exe = OS.get_executable_path()  # the driver is a script: an exported build cannot run it
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("menu_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	_keep = Runner.parse_args(OS.get_cmdline_user_args()).has("net-keep")
	await _session_room()
	await _session_flags()
	# The one error line meant to be there: the engine's own when a second room opens on a port in use (checked in room). Nothing else.
	for i: int in range(_all.size() - 1, -1, -1):
		if _all[i].name == "second":
			_all.remove_at(i)
	_check_logs()
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	else:
		note("run folder %s" % _run_dir)
	return failures


func _drive(dir: String, name: String, steps: PackedStringArray) -> Instance:
	var path: String = dir.path_join(name + ".steps")
	FileAccess.open(path, FileAccess.WRITE).store_string("\n".join(steps))
	return _launch_plain(dir, name, ["--script", "res://tests/fixtures/menu_driver.gd"], ["--title", "--save-dir=" + dir.path_join("dev_" + name),
		"--drive=" + path])


## The driver went through every step (its last line says which one it did not).
func _check_drive(label: String, inst: Instance) -> void:
	check_eq(inst.code, 0, "%s/%s: every step done (%s)" % [label, inst.name, _line_with(_log_lines(inst), "DRIVE FAIL")])


static func _new_character(name: String, class_ko: String) -> PackedStringArray:
	return ["click:새 캐릭터", "screen:NEW_CHARACTER", "frames:2", "type:" + name, "click:" + class_ko, "click:만들기"]


func _session_room() -> void:
	var dir: String = _session_dir("room")
	var port: int = _port()
	if not check(port > 0, "room: free port"):
		return
	var m: Callable = func(name: String) -> String: return dir.path_join(name + ".marker")
	var address: String = "127.0.0.1:%d" % port
	var host_steps: PackedStringArray = ["screen:MAIN", "port:%d" % port, "click:시작하기"]
	host_steps.append_array(_new_character("hosta", "성직자"))
	host_steps.append_array(["screen:MODE", "click:방 열기", "screen:WORLDS", "click:새 월드", "screen:NEW_WORLD", "frames:2", "type:roomw",
		"click:다음", "screen:ROOM", "see:포트 %d" % port, "unseen:둘째 던전", "click:방 열기", "play", "players:1", "mark:" + str(m.call("open")),
		"wait:" + str(m.call("again")), "players:2", "key:Escape", "see:친구에게 알려 줄 주소", "see:포트 %d" % port, "click:저장하고 방 닫기",
		"see:함께 있는 1명의 연결이 끊깁니다", "click:취소", "see:계속하기", "click:저장하고 방 닫기", "click:방 닫기", "screen:MAIN",
		"port:%d" % port, "click:시작하기", "click:hosta", "click:방 열기", "screen:WORLDS", "click:roomw", "screen:ROOM", "click:방 열기", "play",
		"key:Escape", "click:저장하고 방 닫기", "screen:MAIN"])
	var host: Instance = _drive(dir, "host", host_steps)
	if not check(await _wait_files([m.call("open")], READY_WAIT_SEC * 3.0), "room: the host's room is open"):
		await _reap()
		_check_drive("room", host)
		return
	var guest_steps: PackedStringArray = ["screen:MAIN", "click:시작하기"]
	guest_steps.append_array(_new_character("twin", "성직자"))
	guest_steps.append_array(["screen:MODE", "click:들어가기", "screen:JOIN", "frames:2", "type: %s " % address, "key:Enter",
		"see:이미 방에 있는 직업입니다: 성직자", "screen:JOIN", "field:" + address, "click:다른 캐릭터"])
	guest_steps.append_array(_new_character("guest", "궁수"))
	guest_steps.append_array(["screen:JOIN", "field:" + address, "click:들어가기", "play", "players:2", "key:Escape", "unseen:친구에게 알려 줄 주소",
		"click:저장하고 방 나가기", "screen:MAIN", "click:시작하기", "unseen:twin", "click:guest", "click:들어가기", "screen:JOIN", "field:" + address,
		"see:최근에 들어간 방", "frames:2", "key:Enter", "play", "players:2", "mark:" + str(m.call("again")), "see:방이 닫혔거나 연결이 끊겼습니다",
		"see:혼자 계속하기", "click:저장하고 첫 화면으로", "screen:MAIN"])
	var guest: Instance = _drive(dir, "guest", guest_steps)
	var second_steps: PackedStringArray = ["screen:MAIN", "port:%d" % port, "click:시작하기"]
	second_steps.append_array(_new_character("other", "광부"))
	second_steps.append_array(["click:방 열기", "click:새 월드", "screen:NEW_WORLD", "frames:2", "type:w2", "click:다음", "screen:ROOM", "click:방 열기",
		"see:포트 %d번을 이미 쓰고 있습니다" % port, "screen:ROOM", "see:방 열기 · w2 · other"])
	var second: Instance = _drive(dir, "second", second_steps)
	await _reap_children(120.0)
	for inst: Instance in [host, guest, second]:
		_check_drive("room", inst)
	var hl: PackedStringArray = _log_lines(host)
	var gl: PackedStringArray = _log_lines(guest)
	check(_count_lines(hl, "world saved name=roomw why=quit") == 2 and _count_lines(hl, "character saved name=hosta why=quit") == 2,
		"room: closing the room writes the world and the host's character, both times")
	check(_count_lines(gl, "character saved name=guest why=left") == 1 and _count_lines(gl, "character saved name=guest why=host_lost") == 1,
		"room: the guest's character is written on leaving and on losing the host")
	check(_line_with(gl, "left_host how=confirmed").length() > 0, "room: the guest left as a closed window does (the host confirmed)")
	check(_line_with(gl, "world saved").is_empty() and _line_with(gl, "name=twin").find("saved") < 0, "room: no world and no refused character written")
	var store: SaveStore = SaveStore.new(dir.path_join("dev_guest"))
	check_eq(store.character_names(), PackedStringArray(["guest"]), "room: the guest's folder holds the character that played")
	var s: GameSettings = GameSettings.load_from(GameSettings.file_for(dir.path_join("dev_guest")))
	check_eq(s.addresses, PackedStringArray([address]), "room: the address that let it in is remembered, once")
	var errors: PackedStringArray = []
	for line: String in _log_lines(second):
		if line.contains("ERROR:"):
			errors.append(line.strip_edges())
	check(errors.size() == 1 and errors[0].contains("Couldn't create an ENet host"), "room/second: only the engine's error for a port in use: %s" % errors)
	check_eq(SaveStore.new(dir.path_join("dev_second")).world_names().size(), 0, "room: the room that could not open wrote no world")


func _session_flags() -> void:
	var dir: String = _session_dir("flags")
	var port: int = _port()
	var dead_port: int = Runner.free_port(port + 1, Runner.port_last)
	if not check(port > 0 and dead_port > 0, "flags: free ports"):
		return
	var host: Instance = _launch(dir, "host", ["--host=%d" % port, "--max-players=1", "--class=paladin", "--net-expect=0", "--net-expect-refused=1"], 90)
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "flags: host listens"):
		await _reap()
		return
	var steps: PackedStringArray = ["screen:MAIN", "click:시작하기"]
	steps.append_array(_new_character("late", "궁수"))
	steps.append_array(["click:들어가기", "screen:JOIN", "frames:2", "type:127.0.0.1:99999", "key:Enter", "see:포트는 1~65535",
		"type:127.0.0.1:%d" % dead_port, "field:127.0.0.1:%d" % dead_port, "click:들어가기", "see:접속 중…", "click:취소", "screen:JOIN", "field:127.0.0.1:%d" % dead_port, "unseen:답이 없습니다",
		"click:들어가기", "see:접속 중…", "key:Escape", "screen:JOIN", "click:들어가기", "see:접속 중…", "see:답이 없습니다. 주소가 맞는지", "screen:JOIN",
		"click:다른 캐릭터", "screen:CHARACTERS", "key:Escape", "screen:MAIN", "click:시작하기"])
	steps.append_array(_new_character("late", "궁수"))
	steps.append_array(["screen:MODE", "click:들어가기", "screen:JOIN", "frames:2", "type:127.0.0.1:%d" % port, "key:Enter", "see:방이 가득 찼습니다", "screen:JOIN"])
	var late: Instance = _drive(dir, "late", steps)
	await _reap_children(90.0)
	_check_drive("flags", late)
	check_eq(host.code, 0, "flags: the host started by flags finished as before")
	check_eq(GameSettings.load_from(GameSettings.file_for(dir.path_join("dev_late"))).addresses.size(), 0, "flags: an address that never let it in is not remembered")


## Waits up to `seconds` for every child to exit by itself, then reaps (left-overs are killed and fail).
func _reap_children(seconds: float) -> void:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var alive: bool = false
		for inst: Instance in _all:
			alive = alive or (inst.code == -999 and OS.is_process_running(inst.pid))
		if not alive:
			break
		await tree.create_timer(0.1).timeout
	await _reap()
