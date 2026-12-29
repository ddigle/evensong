extends "res://tests/test_net_session.gd"
## What is only seen of the village's life, in a real session (separate processes, like tests/test_net_session.gd, whose helpers this file uses):
## a host and a guest on a new map before the evening of a dance, each game with its 3D picture put in (tests/fixtures/life_driver.gd, which
## prints what it shows). The host picks an herb and the guest a mushroom, both stand by the villagers, and both go round with the ring.
##   - what either picks flies up in its colour on both machines
##   - a villager's hello comes on each machine by itself, with no word of a request, and nothing of it goes to the host
##   - each sees both hop in the dance: the other's is worked out from where he goes, nothing of it is sent
## The runner flag --net-keep applies.

## A seed whose session dances on its first evening, and a clock 600 ticks before the villagers gather for it.
const SEED: int = 4
const HOST_BOT: String = "wait:200;walkto:69,49;aimat:70,49;pick;wait:60;aim:off;mark:picked;walkto:67,49;wait:1300"
const GUEST_BOT: String = "wait:200;walkto:58,49;aimat:57,49;pick;wait:60;aim:off;mark:picked;walkto:60,49;wait:1300"


func run() -> Array[String]:
	_exe = OS.get_executable_path()  # the driver is a script: an exported build cannot run it
	_world_flags = ["--map=new", "--test-altar-tier=2"]
	_keep = Runner.parse_args(OS.get_cmdline_user_args()).has("net-keep")
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("life_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	check(Feast.on(SEED, Weather.session_key(Feast.FROM - 600, 0, 0)), "seed %d dances on a session's first evening" % SEED)
	await _session_life()
	_check_logs()
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	else:
		note("run folder %s" % _run_dir)
	return failures


func _start(dir: String, name: String, flags: Array) -> Instance:
	return _launch_plain(dir, name, ["--script", "res://tests/fixtures/life_driver.gd"], ["--net-out=" + dir, "--net-name=" + name, "--net-timeout=70",
		"--test-no-spread", "--test-no-spawns", "--test-no-creatures"] + flags)


func _session_life() -> void:
	var dir: String = _session_dir("life")
	var port: int = _port()
	if not check(port > 0, "life: free port"):
		return
	var host: Instance = _start(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--class=paladin", "--seed=%d" % SEED,
		"--time=%d" % (Feast.FROM - 600), "--bot=" + HOST_BOT])
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "life: host listens"):
		await _reap()
		return
	var guest: Instance = _start(dir, "c1", ["--join=127.0.0.1:%d" % port, "--class=archer", "--bot=" + GUEST_BOT])
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], 70.0), "life: both wrote their results")
	await _reap()
	if not _load_results(dir, [host, guest]):
		return
	_expect_codes("life", {host: 0, guest: 0})
	_check_agreement("life", host, [guest], 2)
	for inst: Instance in [host, guest]:
		var lines: PackedStringArray = _log_lines(inst)
		var hellos: int = _count_lines(lines, "EVENSONG_VILLAGE hello id=")
		check(hellos > 0, "life/%s: a villager said hello" % inst.name)
		check_eq(_count_lines(lines, "asks=false"), hellos, "life/%s: and none had a request" % inst.name)
		for id: StringName in [&"wild_healing", &"mushroom_c"] as Array[StringName]:
			var c: Color = Debris3D.PICKED[id]
			check_eq(_count_lines(lines, "LIFE bits %.2f,%.2f,%.2f" % [c.r, c.g, c.b]), 1, "life/%s: the %s picked flew up in its colour" % [inst.name, id])
		check_eq(_count_lines(lines, "LIFE feast others=1"), 1, "life/%s: the village danced, the other there" % inst.name)
		check_eq(_count_lines(lines, "LIFE own_hop"), 1, "life/%s: hopped along on its own machine" % inst.name)
		check_eq(_count_lines(lines, "LIFE ally_hop"), 1, "life/%s: and saw the other hop" % inst.name)
