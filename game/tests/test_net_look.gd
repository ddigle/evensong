extends "res://tests/test_net_fight.gd"
## ● R124: sessions seen with the ground turned (--look=ma), each player a game of his own (tests/test_net_session.gd's way: nothing is shared but the wire).
## The host alone says which. A guest hears of it with the world, a late one too: his keys, and the "up" his aim and the host's judgement go by
## (Combat.lifted), are the host's. The same archer on the same field over the same slow link with the ground as it is: as many of his arrows meet the foes.

## Open grass south of the river village: the foes stand round the archer, in his bow's reach and out of their own sight of him (Config.HERETIC_SIGHT_PX): one comes
## when it is hit, alone. (Nearer, two at once kept him from drawing, and now and then he fell.)
const FOES: String = "--test-heretic=54,75/68,75/56,78/66,78/54,69"
const FOE_COUNT: int = 5
const WORLD: Array = ["--map=new", "--seed=8"]
const HOST_BOT: String = "walkpath:57,64,2400;waitfoe:0,3600;wait:60"
const GUEST_BOT: String = "select:8;walkpath:61,72,2400;wait:60;mark:field;fight:2400,0;wait:60"
const LATE_BOT: String = "move:1,0,30;wait:60"
const LINK: Array = ["--net-lag=200"]


class Run:
	extends RefCounted
	var what: String = ""
	var dir: String = ""
	var port: int = 0
	var all: Array[Instance] = []


func _run_sessions(_only: PackedStringArray) -> void:
	_world_flags = ["--lines"]
	var runs: Array[Run] = []
	for turned: bool in [true, false]:
		var r: Run = Run.new()
		r.what = "turned" if turned else "straight"
		r.dir = _session_dir(r.what)
		r.port = _port()
		if not check(r.port > 0, "%s: free port" % r.what):
			return
		var flags: Array = WORLD + ["--host=%d" % r.port, "--net-start=1", "--net-expect=%d" % (2 if turned else 1), "--class=paladin", "--bot=" + HOST_BOT, FOES]
		r.all.append(_launch(r.dir, "host", flags + ["--look=ma" if turned else "--look=old"]))
		if not check(await _wait_files([r.dir.path_join("host.ready.marker")], READY_WAIT_SEC), "%s: the host listens" % r.what):
			await _reap()
			return
		r.all.append(_launch(r.dir, "c1", ["--join=127.0.0.1:%d" % r.port, "--class=archer", "--bot=" + GUEST_BOT] + LINK))
		runs.append(r)
	var first: Run = runs[0]
	if check(await _wait_files([first.dir.path_join("c1.field.marker")], 60.0), "turned: the archer stands on the field"):
		first.all.append(_launch(first.dir, "c2", ["--join=127.0.0.1:%d" % first.port, "--class=cleric", "--bot=" + LATE_BOT]))
	var hits: Array[int] = []
	for r: Run in runs:
		var files: Array = r.all.map(func(one: Instance) -> String: return r.dir.path_join(one.name + ".json"))
		check(await _wait_files(files, 90.0), "%s: everyone wrote his result" % r.what)
	await _reap()
	for r: Run in runs:
		if not _load_results(r.dir, r.all):
			return
		hits.append(_check_run(r.what, r.all))
	check(absi(hits[0] - hits[1]) <= 1, "as many arrows hit in either picture (%s)" % [hits])
	note("arrows of the archer's that hit, 200 ms away: %d turned, %d straight" % hits)


## Returns how many of the archer's arrows hit.
func _check_run(what: String, all: Array[Instance]) -> int:
	var host: Instance = all[0]
	var c1: Instance = all[1]
	var codes: Dictionary = {}
	for one: Instance in all:
		codes[one] = 0
		var look: Dictionary = one.result.get("look", {})
		check_eq([_num(look, "turns"), look.get("up")], [1.0, [-0.707, -0.707]] if what == "turned" else [0.0, [0.0, -1.0]], "%s/%s: how he sees it, and which way is up" % [what, one.name])
	_expect_codes(what, codes)
	_check_agreement(what, host, all.slice(1), all.size())
	var p: Dictionary = c1.result.get("prediction", {})
	check(_num(p, "frames") > 600.0 and _num(p, "corrections") + _num(p, "facing_corrections") + _num(p, "action_corrections") + _num(p, "vitals_corrections") == 0.0,
		"%s/c1: 200 ms away, nothing he did was put right (%s)" % [what, p])
	var slot: int = roundi(_num(c1.result, "slot"))
	var hit: int = _count_lines(_log_lines(host), "host hit slot=%d " % slot)
	var fell: int = range(1, FOE_COUNT + 1).filter(func(id: int) -> bool: return _killed(_log_lines(host), id, slot)).size()
	check_eq(fell, FOE_COUNT, "%s: all of them fell to him" % what)
	return hit
