extends "res://tests/test_net_saint_fight.gd"
## ● docs/design/spine.md 7 in a real session: the saint (its own HP: no --test-boss-hp) woken by the host alone is a lone player's; a friend who comes
## down the stairs then makes it grow on both machines, by its share, and raises the map's cap of foes and shortens their interval.

const ALONE: String = "waitmap:1,dungeon2,600;walkpath:47,20;waitboss:awake,300;mark:woke;waitmap:2,dungeon2,3000;aimboss;bossfight:120,14;mark:grown;wait:60"
const LATER: String = "waitmap:1,dungeon2,900;wait:30;" + DOWN + "wait:90;mark:below;wait:60"


func _session_saint() -> void:
	var dir: String = _session_dir("grow")
	var port: int = _port()
	if not check(port > 0, "grow: free port"):
		return
	var quiet: Array = ["--net-out=" + dir, "--net-timeout=80", "--test-no-spawns", "--test-no-creatures"]
	var host: Instance = _launch_plain(dir, "host", [], quiet + ["--net-name=host", "--host=%d" % port, "--net-start=1", "--net-expect=1",
		"--class=paladin", "--boss2", "--boss2-gear=silver", "--world=growing", "--character=hg", "--save-dir=" + dir.path_join("dev_host"), "--bot=" + ALONE])
	if not check(await _wait_files([dir.path_join("host.ready.marker")], READY_WAIT_SEC), "grow: host listens"):
		await _reap()
		return
	var c1: Instance = _launch_plain(dir, "c1", [], quiet + ["--net-name=c1", "--join=127.0.0.1:%d" % port, "--class=miner", "--character=c1g",
		"--save-dir=" + dir.path_join("dev_c1"), "--bot=" + LATER])
	check(await _wait_files([dir.path_join("host.json"), dir.path_join("c1.json")], 80.0), "grow: both wrote their results")
	await _reap()
	if not _load_results(dir, [host, c1]):
		return
	_expect_codes("grow", {host: 0, c1: 0})
	var lines: PackedStringArray = _log_lines(host)
	var one: int = BossSim.hp_of(BossSim.SAINT, 1)
	var two: int = BossSim.hp_of(BossSim.SAINT, 2)
	var woke: String = _line_with(lines, "host boss2 woke ")
	check(woke.contains("players=1 hp=%d " % one) or woke.ends_with("players=1 hp=%d" % one), "grow: woken by one, it is one's (%s)" % woke)
	var grew: String = _line_with(lines, "host boss2 grew ")
	check(grew.contains("players=2 ") and grew.contains("/%d" % two), "grow: the friend below, it is two's (%s)" % grew)
	check_eq(_count_lines(lines, "host boss2 grew "), 1, "grow: once")
	var bosses: Dictionary = host.result.get("boss", {})
	var on_host: Dictionary = bosses.get("boss2", {})
	var on_c1: Dictionary = c1.result.get("boss", {})
	check_eq(roundi(_num(on_host, "hp_max")), two, "grow: its HP on the host")
	check_eq(roundi(_num(on_c1, "drawn_hp_max")), two, "grow: and in the boss the friend's machine draws")
	var pct: int = 100 + Config.HERETIC_PER_PLAYER_PCT
	var crowd: String = "people map=%d players=2 cap=%d interval=%d" % [Config.MAP_DUNGEON2, Config.CORRUPTED_CAP * pct / 100,
		Config.CORRUPTED_SPAWN_INTERVAL_TICKS * 100 / pct]
	check_eq(_count_lines(lines, crowd), 1, "grow: the map's cap and interval for two (%s)" % crowd)
	note("grow: %s; %s; %s" % [woke, grew, on_host.get("stats", {})])
