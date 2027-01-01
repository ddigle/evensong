extends "res://tests/base_test.gd"
## The last one of a fight runs for help (docs/design/foes.md, 발굴; Runner, Config.RUNNER_*): when he does and who never does, that he shouts, runs
## and calls those near the one he gets to, that killing him or barring his way stops it, once a fight, and that only the first dungeon has it.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

const HERE: Vector2i = Vector2i(12, 12)
const FRIEND: Vector2i = Vector2i(45, 12)

var _a: Arena
var _ps: Array[Player] = []
var _last: HereticSim
var _friend: HereticSim
## What its arena said since the last look (Arena.told).
var _heard: Array[int] = []


func run() -> Array[String]:
	_check_run()
	_check_caught()
	_check_hit()
	_check_beside()
	_check_never()
	_check_called_who()
	_check_barred()
	_check_too_long()
	_check_taunted()
	_check_friend_gone()
	_check_lost_from_sight()
	await _check_main()
	return failures


## A fight at HERE: `down` heretics about to fall beside the player, the last one awake, another who has seen nobody at `friend`.
func _fight(down: int = 2, friend: Vector2i = FRIEND, size: Vector2i = Vector2i(110, 24)) -> void:
	var d: WorldData = C.open_world(size)
	_a = K.kind_arena(d)
	_a.runner = Runner.new()
	_heard.clear()
	_a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: _heard.append(note))
	_a.spawning = true
	var p: Player = Player.new()
	p.setup(d, "paladin", C.feet(HERE - Vector2i(3, 0)))
	add_node(p)
	_ps = [p]
	_last = _a.spawn_heretic(C.feet(HERE), HereticSim.KNIFE)
	_friend = _a.spawn_heretic(C.feet(friend), HereticSim.KNIFE) if friend.x >= 0 else null
	var fall: Array[HereticSim] = []
	for i: int in down:
		fall.append(_a.spawn_heretic(C.feet(HERE + Vector2i(0, 2 + i)), HereticSim.KNIFE))
	_go(20)
	for h: HereticSim in fall:
		_a.hit_heretic(h, 9999, p.get_instance_id())


func _go(n: int) -> void:
	for i: int in n:
		_a.spawn_timer = 0  # nobody new comes up
		K.ticks(_a, _ps, 1)
		_ps[0].vitals.hp = Config.PLAYER_HP_MAX


## Until he sets out (or not, after the longest look).
func _until_out() -> bool:
	for i: int in Config.RUNNER_LOOK_TILES / Config.RUNNER_LOOK_STEP + 60:
		_go(1)
		if _a.runner.him != null:
			return true
	return false


func _check_run() -> void:
	_fight()
	check(not _last.errand and _last.has_target, "while they stand beside him he fights")
	var near: HereticSim = _a.spawn_heretic(C.feet(FRIEND + Vector2i(8, 4)), HereticSim.CROSSBOW)
	var far: HereticSim = _a.spawn_heretic(C.feet(FRIEND + Vector2i(20, 0)), HereticSim.KNIFE)
	check(_until_out() and _a.runner.him == _last and _last.errand, "two down, the last one runs")
	check(_a.runner.friend == _friend, "to the nearest who has seen nobody")
	check_eq(_heard, [NetProtocol.Note.RUNNER_RUNS] as Array[int], "it is said")
	var origin: Vector2i = _a.runner.origin
	var from: Vector2 = _last.pos
	_go(Config.RUNNER_SHOUT_TICKS - 10)
	check(_last.pos == from and not _last.has_target, "first he stands and shouts")
	_go(20)
	from = _last.pos
	_go(60)
	check_between(_last.pos.distance_to(from), Config.RUNNER_SPEED - 3.0, Config.RUNNER_SPEED + 1.0, "then he runs so far in a second")
	check(Config.RUNNER_SPEED < Config.WALK_SPEED and Config.RUNNER_SPEED > 46.0, "slower than a player, faster than he walks")
	for i: int in Config.RUNNER_TICKS:
		if _a.runner.him == null:
			break
		_go(1)
	check(not _last.errand and _last.pos.distance_to(_friend.pos) <= Config.RUNNER_THERE_PX + 2.0, "he gets there")
	check_eq(_heard, [NetProtocol.Note.RUNNER_RUNS, NetProtocol.Note.RUNNER_CAME] as Array[int], "it is said")
	check(_last.called and _friend.called and near.called and not far.called, "those near him are called, not the one far off")
	check_eq(K.stat(_a, "runners_called"), 2, "two called")
	_go(60 * 20)
	for h: HereticSim in [_last, _friend, near] as Array[HereticSim]:
		check(h.has_target or h.pos.distance_to(WayMap.middle_of(origin)) <= 6.0 * Config.TILE, "%s %d came to where he set out: %s" % [h.kind, h.id, Aim.feet_cell(h.pos)])
	check(far.pos == C.feet(FRIEND + Vector2i(20, 0)), "the one far off stands where it stood")
	# two of them down: the last of those called runs no more, whoever stands about
	_a.hit_heretic(_last, 9999, _ps[0].get_instance_id())
	_a.hit_heretic(near, 9999, _ps[0].get_instance_id())
	check(not _until_out() and K.stat(_a, "runners") == 1, "whoever was called does not run")


func _check_caught() -> void:
	_fight()
	_until_out()
	_go(Config.RUNNER_SHOUT_TICKS + 60)
	_a.hit_heretic(_last, 9999, _ps[0].get_instance_id())
	_go(2)
	check_eq(_heard, [NetProtocol.Note.RUNNER_RUNS, NetProtocol.Note.RUNNER_CAUGHT] as Array[int], "killed on the way: said")
	_go(60 * 10)
	check(not _friend.called and _friend.march.is_empty() and _a.runner.him == null, "and nobody comes")


func _check_hit() -> void:
	_fight()
	_until_out()
	_go(Config.RUNNER_SHOUT_TICKS + 30)
	_a.hit_heretic(_last, 1, _ps[0].get_instance_id())
	var at: Vector2 = _last.pos
	_go(2)
	check(_last.state == HereticSim.State.HURT and _last.errand, "a hit staggers him")
	_go(HereticSim.hurt_ticks() + 30)
	check(_last.errand and _last.pos.x > at.x + 8.0, "and he runs on")


## His friend beside him from the start: he shouts as long all the same, and calls then.
func _check_beside() -> void:
	_fight()
	var near: HereticSim = _a.spawn_heretic(C.feet(FRIEND), HereticSim.CROSSBOW)
	_until_out()
	near.pos = _last.pos + Vector2(8 * Config.TILE, 0)
	for i: int in Config.RUNNER_SHOUT_TICKS - 3:
		_friend.pos = _last.pos + Vector2(Config.TILE, 0)  # it has seen the player and would be off
		_go(1)
	check(_last.errand and not near.called and K.stat(_a, "runners_came") == 0, "no call before the shout is over")
	_go(5)
	check(not _last.errand and near.called and K.stat(_a, "runners_came") == 1, "then it comes")


func _check_never() -> void:
	_fight(1)
	check(not _until_out(), "one down is no fight")
	_fight()
	_last.elite = true
	check(not _until_out(), "an elite does not run")
	_fight()
	_last.kind = HereticSim.CROSSBOW
	check(not _until_out(), "nor one with a crossbow")
	_fight()
	_last.bearer = true
	check(not _until_out(), "nor one that bears a crystal")
	_fight()
	_last.post = HERE
	check(not _until_out(), "nor one of an ambush or of the prayer room")
	_fight()
	var other: HereticSim = _a.spawn_heretic(C.feet(HERE + Vector2i(0, -2)), HereticSim.CROSSBOW)
	other.has_target = true
	check(not _until_out(), "nor while another beside him is awake")
	_fight(2, Vector2i(-1, -1))
	check(not _until_out(), "nor with nobody to run to")
	_a.spawn_heretic(C.feet(FRIEND), HereticSim.KNIFE)
	check(not _until_out(), "and that fight has had its look")
	_fight(2, Vector2i(80, 12))
	check(not _until_out(), "nor to one too far off")
	_fight(1)
	_go(Config.RUNNER_FELL_TICKS + 10)
	_a.hit_heretic(_a.spawn_heretic(C.feet(HERE + Vector2i(0, 4)), HereticSim.KNIFE), 9999, _ps[0].get_instance_id())
	check(not _until_out(), "two that fell long after each other are no fight")
	_fight(0)
	for i: int in 2:
		_a.hit_heretic(_a.spawn_heretic(C.feet(HERE + Vector2i(14, i)), HereticSim.KNIFE), 9999, _ps[0].get_instance_id())
	check(not _until_out(), "nor two that fell far from him")
	_fight(1)
	_a.hit_heretic(_a.spawn_heretic(C.feet(HERE + Vector2i(14, 0)), HereticSim.KNIFE), 9999, _ps[0].get_instance_id())
	check(not _until_out(), "nor one beside him and one far off")
	_fight()
	_last.called = true
	check(not _until_out(), "nor one that ran or was called before")


func _check_called_who() -> void:
	_fight()
	var post: HereticSim = _a.spawn_heretic(C.feet(FRIEND + Vector2i(2, 2)), HereticSim.KNIFE)
	post.post = FRIEND + Vector2i(2, 2)
	var prays: HereticSim = _a.spawn_heretic(C.feet(FRIEND + Vector2i(2, -2)), HereticSim.PRIEST)
	prays.praying = true
	_until_out()
	for i: int in Config.RUNNER_TICKS:
		if _a.runner.him == null:
			break
		_go(1)
	check(_friend.called and not post.called and not prays.called, "one of an ambush or at prayer is not called")


func _check_barred() -> void:
	_fight()
	_until_out()
	for y: int in _a.data.size.y:
		C.wall(_a.data, Vector2i(20, y))
	_go(Config.RUNNER_SHOUT_TICKS + 60 * 4 + Config.HERETIC_HOME_STUCK_TICKS)
	check(_a.runner.him == null and not _last.errand and not _friend.called, "his way barred: he runs no more and nobody is called")
	check_eq(K.stat(_a, "runners_turned"), 1, "he turned round")
	_go(60 * 3)
	check(_last.has_target, "and fights")
	check(not _until_out() and K.stat(_a, "runners") == 1, "once a fight")


func _check_too_long() -> void:
	_fight()
	_until_out()
	_go(Config.RUNNER_SHOUT_TICKS + 10)
	_a.runner.ticks = Config.RUNNER_TICKS - 1
	_go(1)
	check(_a.runner.him == null and not _last.errand and not _friend.called, "too long under way: he turns round")
	_go(60 * 8)
	check(_last.has_target, "comes back and fights")


func _check_taunted() -> void:
	_fight()
	_until_out()
	_go(10)
	_last.taunt_by = _ps[0].get_instance_id()
	_last.taunt_ticks = 120
	_go(3)
	check(_a.runner.him == null and _last.has_target, "taunted, he turns to the paladin")
	_fight()
	_until_out()
	_go(Config.RUNNER_SHOUT_TICKS + 20)
	_last.taunt_by = _ps[0].get_instance_id()
	_last.taunt_ticks = 120
	_go(3)
	check(_a.runner.him == null and _last.has_target, "and so while he runs")


func _check_friend_gone() -> void:
	_fight()
	_until_out()
	_go(Config.RUNNER_SHOUT_TICKS + 30)
	_a.hit_heretic(_friend, 9999, _ps[0].get_instance_id())
	var third: HereticSim = _a.spawn_heretic(C.feet(FRIEND + Vector2i(0, 5)), HereticSim.KNIFE)
	_go(Config.RUNNER_TICKS)
	check(_a.runner.him == null and not third.called and K.stat(_a, "runners_turned") == 1, "the one he ran to is dead: he calls nobody")
	_fight()
	_until_out()
	third = _a.spawn_heretic(C.feet(FRIEND + Vector2i(0, 5)), HereticSim.KNIFE)
	for i: int in Config.RUNNER_TICKS:
		_go(1)
		if _last.pos.distance_to(_friend.pos) <= Config.RUNNER_THERE_PX + Config.TILE:
			break
	_a.hit_heretic(_friend, 9999, _ps[0].get_instance_id())
	_go(60)
	check(not third.called, "nor when he falls just before")


## He loses sight of the player while he looks: he looks again once he sees somebody, as long as it is the same fight.
func _check_lost_from_sight() -> void:
	_fight()
	for i: int in 200:
		_go(1)
		if _a.runner._seeker != null:
			break
	check(_a.runner._seeker == _last, "he looks for somebody first")
	_last.has_target = false
	_a.runner._look(_a)
	check(_a.runner._seeker == null and _a.runner.him == null, "nobody in sight: he does not run")
	check(_until_out(), "seen again, he does")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_runner")]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	for map: int in [Config.MAP_DUNGEON2, Config.MAP_DUNGEON]:
		main.travel(map)
		main._physics_process(1.0 / 60.0)
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(a.runner != null and main.arenas[Config.MAP_SURFACE].runner == null and main.arenas[Config.MAP_DUNGEON2].runner == null, "only the first dungeon has it")
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=runner"])))
	for i: int in 90:
		main._physics_process(1.0 / 60.0)
	check(a.runner.him != null and a.runner.him.alive(), "--test-room=runner: he shouts for help before the player's eyes")
	check(main.hud._note_texts.has(NamesKo.RUNNER_RUNS), "said")
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	for far: bool in [false, true] as Array[bool]:
		var at: Vector2i = here + Vector2i(int(Config.RUNNER_HEARD_PX / Config.TILE) + (1 if far else -1), 0)
		for note: int in [NetProtocol.Note.RUNNER_RUNS, NetProtocol.Note.RUNNER_CAUGHT, NetProtocol.Note.RUNNER_CAME] as Array[int]:
			main.hud._note_texts.clear()
			main._on_told(note, at, 0, Config.MAP_DUNGEON)
			check_eq(main.hud._note_texts.has(NamesKo.TOLD[note]), not far, "%s: said to those near only" % NamesKo.TOLD[note])
	main._on_told(NetProtocol.Note.RUNNER_RUNS, here, 0, Config.MAP_DUNGEON)
	main.hud._note_texts.clear()
	main._on_told(NetProtocol.Note.RUNNER_CAUGHT, here + Vector2i(40, 0), 0, Config.MAP_DUNGEON)
	check(main.hud._note_texts.has(NamesKo.RUNNER_CAUGHT), "who ran after him hears how it ended")
	var ring: int = NetProtocol.Note.AMBUSH_MORE  # its number says which ring it is, and it takes its own place
	for note: int in NamesKo.TOLD_ENDS:
		var before: int = NamesKo.TOLD_ENDS[note]
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._on_told(before, here, Ambush.told_of(Ambush.Ring.OPEN, 0) if before == ring else 0, Config.MAP_DUNGEON)
		if not check(main.hud._note_texts.size() == 1, "setup: note %d says something" % before):
			continue
		var was: String = main.hud._note_texts[0]
		main._on_told(note, here, Ambush.told_of(Ambush.Ring.PROMISED, 0) if note == ring else 0, Config.MAP_DUNGEON)
		check(main.hud._note_texts.size() == 1 and not main.hud.noting(was), "%s: in the place of \"%s\"" % [main.hud._note_texts[0], was])
	main.get_parent().remove_child(main)
	main.free()
