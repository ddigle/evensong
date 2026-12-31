extends "res://tests/test_net_session.gd"
## What is only seen of the village's life, in a real session (separate processes, like tests/test_net_session.gd, whose helpers this file uses):
## a host and a guest on a new map before the evening of a dance, each game with its 3D picture put in (tests/fixtures/life_driver.gd, which
## prints what it shows). The host picks an herb and the guest a mushroom, both stand by the villagers, and both go round with the ring.
##   - what either picks flies up in its colour on both machines
##   - a villager's hello comes on each machine by itself, with no word of a request, and nothing of it goes to the host
##   - each sees both hop in the dance: the other's is worked out from where he goes, nothing of it is sent
## The day stands still before that evening until both are where they should be and were greeted (the driver), so nothing here goes by how fast
## the machines are. The guest is LAG ms away. How far the two are apart, in the beat and in who begins when, is noted.
## And a dawn (tests/fixtures/dawn_driver.gd): a day begins on both, both are told of the same morning, once each, and have the same world after it.
## And the sparrows in the trees (tests/fixtures/birds_driver.gd): host and guest each strike a tree of their own, and on both machines the sparrows of both trees
## go over to the same places, with nothing sent of it.
## The runner flag --net-keep applies.

## A clock just before the villagers gather for a dance, a seed, and the day of its world that ends in one (the driver sets the host's).
const SEED: int = 342
const Driver: GDScript = preload("res://tests/fixtures/life_driver.gd")
const DawnDriver: GDScript = preload("res://tests/fixtures/dawn_driver.gd")
const BirdsDriver: GDScript = preload("res://tests/fixtures/birds_driver.gd")
## Each to his tree, an axe, one blow (the driver holds it back), and the look after it.
const BIRDS_BOTS: PackedStringArray = ["wait:60;walkpath:68,51;give:axe;aimat:69,51;use:4;wait:240", "wait:60;walkpath:60,51;give:axe;aimat:59,51;use:4;wait:240"]
## The day stands still so long before its end till both are there, and from then on the bots go a few steps and wait (ticks).
const BEFORE_DAWN: int = 180
## They stay till the second word of the morning (Main.MORNING_WORD_TICKS after the first).
const DAWN_BOTS: PackedStringArray = ["walkto:67,49;wait:1260", "walkto:58,49;walkto:60,49;wait:1260"]
const WAIT_SEC: int = 90
const AT: int = Feast.FROM - 60
const LAG: int = 80
## The beat goes by the day's clock: the two machines' at one moment are no more than so many ticks apart (a hop is Feast.BEAT_TICKS long).
const APART_TICKS: float = 6.0
## East of the altar the merchant stands on (68, 49): the host goes past him to the north.
const HOST_BOT: String = "wait:200;walkto:67,49;walkto:67,47;aimat:68,47;pick;wait:60;aim:off;mark:picked;walkto:67,49;wait:1000"
const GUEST_BOT: String = "wait:200;walkto:58,49;aimat:57,49;pick;wait:60;aim:off;mark:picked;walkto:60,49;wait:1000"


func run() -> Array[String]:
	_exe = OS.get_executable_path()  # the driver is a script: an exported build cannot run it
	_world_flags = ["--map=new", "--test-altar-tier=2"]
	_keep = Runner.parse_args(OS.get_cmdline_user_args()).has("net-keep")
	_run_dir = ProjectSettings.globalize_path("user://net_test").path_join("life_%d_%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	DirAccess.make_dir_recursive_absolute(_run_dir)
	var day: int = Driver.get_script_constant_map()["DAY"]
	check(Feast.on(SEED, day), "seed %d dances on the evening of day %d" % [SEED, day])
	await _session_life()
	await _session_dawn()
	await _session_birds()
	_check_logs()
	if failures.is_empty() and not _keep:
		_remove_dir(_run_dir)
	else:
		note("run folder %s" % _run_dir)
	return failures


func _start(dir: String, name: String, flags: Array, driver: String = "life") -> Instance:
	return _launch_plain(dir, name, ["--script", "res://tests/fixtures/%s_driver.gd" % driver], ["--net-out=" + dir, "--net-name=" + name, "--net-timeout=%d" % WAIT_SEC,
		"--test-no-spread", "--test-no-spawns", "--test-no-creatures"] + flags)


func _session_life() -> void:
	var dir: String = _session_dir("life")
	var port: int = _port()
	if not check(port > 0, "life: free port"):
		return
	var host: Instance = _start(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--class=paladin", "--seed=%d" % SEED,
		"--time=%d" % (AT), "--bot=" + HOST_BOT])
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "life: host listens"):
		await _reap()
		return
	var guest: Instance = _start(dir, "c1", ["--join=127.0.0.1:%d" % port, "--class=archer", "--net-lag=%d" % LAG, "--bot=" + GUEST_BOT])
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], WAIT_SEC), "life: both wrote their results")
	await _reap()
	if not _load_results(dir, [host, guest]):
		return
	_expect_codes("life", {host: 0, guest: 0})
	_check_agreement("life", host, [guest], 2)
	for inst: Instance in [host, guest]:
		var lines: PackedStringArray = _log_lines(inst)
		var hellos: int = _count_lines(lines, "EVENSONG_VILLAGE hello id=")
		check(hellos > 0, "life/%s: a villager said hello" % inst.name)
		check_eq(_count_lines(lines, "asks=true"), hellos, "life/%s: and each had a request" % inst.name)
		for line: String in lines:
			if line.contains("LIFE hello id="):  # a step's way more than its reach: the villager or he may have gone one since
				check(line.get_slice(" far=", 1).to_float() <= VillagerHello.REACH_PX + 4.0, "life/%s: greeted for being near himself (%s)" % [inst.name, line])
		for id: StringName in [&"wild_healing", &"mushroom_c"] as Array[StringName]:
			var c: Color = Debris3D.lit(Debris3D.PICKED[id])
			check_eq(_count_lines(lines, "LIFE bits %.2f,%.2f,%.2f" % [c.r, c.g, c.b]), 1, "life/%s: the %s picked flew up in its colour" % [inst.name, id])
		check_eq(_count_lines(lines, "LIFE feast others=1"), 1, "life/%s: the village danced, the other there" % inst.name)
		check_eq(_count_lines(lines, "LIFE own_hop"), 1, "life/%s: hopped along on its own machine" % inst.name)
		check_eq(_count_lines(lines, "LIFE ally_hop"), 1, "life/%s: and saw the other hop" % inst.name)
		check_eq(_count_lines(lines, "LIFE together"), 1, "life/%s: the two in the air at once" % inst.name)
		check_eq(_count_lines(lines, "LIFE odd"), 0, "life/%s: and always as high as each other" % inst.name)
	var ours: float = _clock_at_zero(host)
	var theirs: float = _clock_at_zero(guest)
	check(absf(ours - theirs) <= APART_TICKS, "life: one beat on both, %.1f ticks apart" % (theirs - ours))
	note("life: at %d ms the guest's beat is %.1f ticks from the host's; the host's first hop is seen %d ms later by the guest, the guest's %d ms later by the host" % [
		LAG, theirs - ours, _ms_of(guest, "LIFE ally_hop") - _ms_of(host, "LIFE own_hop"), _ms_of(host, "LIFE ally_hop") - _ms_of(guest, "LIFE own_hop")])


func _session_dawn() -> void:
	var dir: String = _session_dir("dawn")
	var port: int = _port()
	if not check(port > 0, "dawn: free port"):
		return
	var host: Instance = _start(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--class=paladin", "--seed=%d" % SEED,
		"--time=%d" % (DayClock.cycle() - BEFORE_DAWN), "--bot=" + DAWN_BOTS[0]], "dawn")
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "dawn: host listens"):
		await _reap()
		return
	var guest: Instance = _start(dir, "c1", ["--join=127.0.0.1:%d" % port, "--class=archer", "--net-lag=%d" % LAG, "--bot=" + DAWN_BOTS[1]], "dawn")
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], WAIT_SEC), "dawn: both wrote their results")
	await _reap()
	if not _load_results(dir, [host, guest]):
		return
	_expect_codes("dawn", {host: 0, guest: 0})
	_check_agreement("dawn", host, [guest], 2)
	var foggy: int = DawnDriver.call(&"foggy", SEED)
	for inst: Instance in [host, guest]:
		var lines: PackedStringArray = _log_lines(inst)
		check(_count_lines(lines, "DAWN day %d" % (foggy - 1)) == 1 and _count_lines(lines, "DAWN day %d" % foggy) == 1, "dawn/%s: day %d began, once" % [inst.name, foggy])
		check_eq(_count_lines(lines, "DAWN told dawn="), 1, "dawn/%s: told that it is morning, once" % inst.name)
		check_eq(_line_with(lines, "DAWN told dawn="), _line_with(_log_lines(host), "DAWN told dawn="), "dawn/%s: and what came up, as the host is" % inst.name)
		check_eq(_count_lines(lines, "DAWN told ring"), 1, "dawn/%s: of the ring of mushrooms, once" % inst.name)
		check_eq(_count_lines(lines, "DAWN told farmer"), 1, "dawn/%s: of the farmer's scarecrow, once" % inst.name)


func _session_birds() -> void:
	var trees: Dictionary = BirdsDriver.get_script_constant_map()["TREES"]
	var day: int = BirdsDriver.get_script_constant_map()["DAY"]
	check(trees.keys().all(func(c: Vector2i) -> bool: return TreeBirds.drawn(SEED, day, c)), "birds: day %d of seed %d has drawn both trees" % [day, SEED])
	var dir: String = _session_dir("birds")
	var port: int = _port()
	if not check(port > 0, "birds: free port"):
		return
	var host: Instance = _start(dir, "host", ["--host=%d" % port, "--net-start=1", "--net-expect=1", "--class=paladin", "--seed=%d" % SEED,
		"--time=9000", "--bot=" + BIRDS_BOTS[0]], "birds")
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "birds: host listens"):
		await _reap()
		return
	var guest: Instance = _start(dir, "c1", ["--join=127.0.0.1:%d" % port, "--class=archer", "--net-lag=%d" % LAG, "--bot=" + BIRDS_BOTS[1]], "birds")
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], WAIT_SEC), "birds: both wrote their results")
	await _reap()
	if not _load_results(dir, [host, guest]):
		return
	_expect_codes("birds", {host: 0, guest: 0})
	_check_agreement("birds", host, [guest], 2)
	for inst: Instance in [host, guest]:
		for c: Vector2i in trees:
			check_eq(_count_lines(_log_lines(inst), "BIRDS flew %s to %s" % [c, trees[c]]), 1, "birds/%s: those of tree %s went over, his own blow or the other's" % [inst.name, c])
		check_eq(_count_lines(_log_lines(inst), "BIRDS flew"), trees.size(), "birds/%s: and no others" % inst.name)


## The day's tick `inst` would have had at the wall clock's 0: the mean of what it printed while the ring turned.
func _clock_at_zero(inst: Instance) -> float:
	var sum: float = 0.0
	var n: int = 0
	for line: String in _log_lines(inst):
		if line.contains("LIFE clock "):
			sum += line.get_slice("LIFE clock ", 1).get_slice(" ", 0).to_int() - _ms_in(line) * 0.06
			n += 1
	check(n > 0, "life/%s: told its clock in the dance" % inst.name)
	return sum / maxi(n, 1)


func _ms_of(inst: Instance, what: String) -> int:
	return _ms_in(_line_with(_log_lines(inst), what))


static func _ms_in(line: String) -> int:
	return line.get_slice(" ms=", 1).to_int()
