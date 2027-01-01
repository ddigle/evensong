extends "res://tests/base_test.gd"
## Woken: a foe that notices the player out of his picture is heard, and has a mark, for a moment, if it does not come in at once (ShotMarks draws it).

const PM := preload("res://tests/test_prayer_main.gd")
const C := preload("res://tests/test_combat.gd")
const NK := preload("res://tests/test_net_kinds.gd")

var _out: Dictionary[int, bool] = {}


func run() -> Array[String]:
	_check_times()
	_check_whose()
	_check_heard()
	_check_guest()
	_check_picture()
	await _check_main()
	return failures


func _foe(id: int, at: Vector2 = Vector2(100.0, 0.0)) -> HereticSim:
	var h: HereticSim = HereticSim.new()
	h.make(HereticSim.KNIFE, false)
	h.id = id
	h.pos = at
	_out[id] = true
	return h


func _step(w: Woken, all: Array[HereticSim], times: int = 1, others: Array[Vector2] = [], map: int = 0) -> void:
	for i: int in times:
		w.step(all, map, Vector2.ZERO, others, func(h: HereticSim) -> bool: return _out[h.id])


## A foe that was at its place and wakes, seen for a tick before.
func _woke(id: int, w: Woken, state: int = HereticSim.State.CHASE) -> Array[HereticSim]:
	var all: Array[HereticSim] = [_foe(id)]
	_step(w, all)
	all[0].state = state
	_step(w, all)
	return all


## How many ticks on end it has a mark, from now on.
func _lasts(w: Woken, all: Array[HereticSim]) -> int:
	var n: int = 0
	while n < 500 and not w.foes.is_empty():
		n += 1
		_step(w, all)
	return n


func _check_times() -> void:
	var w: Woken = Woken.new()
	var all: Array[HereticSim] = _woke(1, w)
	check(w.foes.is_empty(), "no mark at once")
	_step(w, all, Woken.AFTER - 1)
	check(w.foes.is_empty(), "nor till it is long enough out of the picture")
	_step(w, all)
	check_eq(w.foes, all, "then it has one")
	check(w.strength[1] > 0.0 and w.strength[1] < 1.0, "that comes")
	_step(w, all, Woken.COMES)
	check_eq(w.strength[1], 1.0, "and is there")
	check_eq(_lasts(w, all) + Woken.COMES, Woken.MOST, "as long as it may")
	_step(w, all, Woken.AGAIN * 2)
	check(w.foes.is_empty(), "and not again while it is after him")

	all[0].state = HereticSim.State.RETURN
	_step(w, all)
	all[0].state = HereticSim.State.CHASE
	_step(w, all, Woken.AFTER + 1)
	check_eq(w.foes, all, "long after, it went home and woke: another")

	w = Woken.new()
	all = _woke(2, w)
	_step(w, all, Woken.AFTER)
	_out[2] = false
	check_eq(_lasts(w, all), Woken.LEAST, "it comes in right then: no mere flash")
	all[0].state = HereticSim.State.IDLE
	_out[2] = true
	_step(w, all)
	all[0].state = HereticSim.State.CHASE
	_step(w, all, Woken.AFTER * 2)
	check(w.foes.is_empty(), "lost him and woke again soon: he knows of it")

	w = Woken.new()
	all = _woke(3, w)
	_step(w, all, Woken.AFTER)
	_step(w, all, Woken.LEAST + 4)
	_out[3] = false
	check_eq(_lasts(w, all), Woken.GOES + 1, "it comes in later: it goes with that")

	w = Woken.new()
	all = _woke(4, w)
	_step(w, all, 5)
	_out[4] = false
	_step(w, all)
	_out[4] = true
	_step(w, all, Woken.AFTER + 2)
	check(w.foes.is_empty(), "he saw it before the mark was due: none, though it goes out again")

	w = Woken.new()
	all = _woke(6, w)
	_step(w, all, Woken.AFTER)
	all[0].state = HereticSim.State.RETURN
	check_eq(_lasts(w, all), Woken.LEAST, "it loses him right then: no mere flash either")

	w = Woken.new()
	all = _woke(5, w)
	_step(w, all, Woken.AFTER + 5)
	all[0].hp = 0
	all[0].state = HereticSim.State.DEAD
	_step(w, all)
	check(w.foes.is_empty(), "a dead one has none")


func _check_whose() -> void:
	var w: Woken = Woken.new()
	_step(w, _woke(1, w, HereticSim.State.HURT), Woken.AFTER * 2)
	check(w.foes.is_empty(), "struck awake: whoever did it knows")
	w = Woken.new()
	_step(w, _woke(1, w, HereticSim.State.ATTACK), Woken.AFTER)
	check_eq(w.foes.size(), 1, "awake and at it at once: a mark")

	w = Woken.new()
	var all: Array[HereticSim] = [_foe(1)]
	all[0].state = HereticSim.State.CHASE
	_step(w, all, Woken.AFTER * 2)
	check(w.foes.is_empty(), "awake when he came: none")
	w = Woken.new()
	_step(w, [] as Array[HereticSim], 2)
	_step(w, all, Woken.AFTER * 2)
	check(w.foes.is_empty(), "nor when a guest is told of it a little later")
	_step(w, all, Woken.SETTLES)
	all.append(_foe(2))
	all[1].state = HereticSim.State.CHASE
	_step(w, all, Woken.AFTER + 1)
	check_eq(w.foes, [all[1]], "one that is awake as it comes, long after: a mark")
	for from: int in [HereticSim.State.IDLE, HereticSim.State.CHASE]:
		w = Woken.new()
		all = [_foe(1)]
		_step(w, all)
		all[0].state = from
		_step(w, all, 2)
		all[0].state = HereticSim.State.EDGE
		_step(w, all, Woken.AFTER * 2)
		check(w.foes.is_empty(), "it waits for him at the light's edge: none (%d)" % from)

	for row: Array in [[Vector2(60.0, 0.0), 0], [Vector2(-150.0, 0.0), 1]]:
		var other: Array[Vector2] = [row[0]]
		w = Woken.new()
		all = [_foe(1)]
		_step(w, all, 1, other)
		all[0].state = HereticSim.State.CHASE
		_step(w, all, Woken.AFTER + 1, other)
		check_eq(w.foes.size(), row[1], "a friend at %s: it is after the nearest" % row[0])

	w = Woken.new()
	all = _woke(1, w)
	_step(w, all, Woken.AFTER + 2)
	_step(w, all, 1, [], -1)
	check(w.foes.is_empty(), "he lies there: none")
	_step(w, all, Woken.AFTER * 2)
	check(w.foes.is_empty(), "up again: it was awake when he came")
	_step(w, all, Woken.SETTLES)
	_step(w, all, Woken.AFTER * 2, [], 1)
	check(w.foes.is_empty(), "on another map: whoever is awake there was so before he came")


## Who is heard: as it wakes, for that one tick, out of the picture only.
func _check_heard() -> void:
	var w: Woken = Woken.new()
	var all: Array[HereticSim] = _woke(1, w)
	check_eq(w.woke, all[0], "heard at once")
	_step(w, all)
	check_eq(w.woke, null, "and once")
	all[0].state = HereticSim.State.RETURN
	_step(w, all, Woken.AGAIN - 1)
	all[0].state = HereticSim.State.CHASE
	_step(w, all)
	check_eq(w.woke, null, "it lost him and has him again soon: not again")
	all[0].state = HereticSim.State.RETURN
	_step(w, all, Woken.AGAIN)
	all[0].state = HereticSim.State.CHASE
	_step(w, all)
	check_eq(w.woke, all[0], "long after: again")
	_step(w, all, 1, [], -1)
	check_eq(w.woke, null, "he lies there: nobody")

	w = Woken.new()
	all = [_foe(1)]
	_out[1] = false
	_step(w, all)
	all[0].state = HereticSim.State.CHASE
	_step(w, all)
	check_eq(w.woke, null, "in the picture: he sees it")
	_out[1] = true
	_step(w, all)
	check_eq(w.woke, null, "nor as it goes out of it")
	for row: Array in [[HereticSim.State.HURT, "struck awake"], [HereticSim.State.EDGE, "it waits at the light's edge"]]:
		var state: HereticSim.State = row[0]
		w = Woken.new()
		_woke(1, w, state)
		check_eq(w.woke, null, "%s: nobody" % row[1])
	w = Woken.new()
	all = [_foe(1)]
	all[0].state = HereticSim.State.CHASE
	_step(w, all, 2)
	check_eq(w.woke, null, "awake when he came: nobody")

	w = Woken.new()
	all = [_foe(1, Vector2(160.0, 0.0)), _foe(2, Vector2(0.0, -130.0)), _foe(3, Vector2(-150.0, 0.0))]
	_step(w, all)
	for h: HereticSim in all:
		h.state = HereticSim.State.CHASE
	_step(w, all)
	check_eq(w.woke, all[1], "a pack: the nearest")
	for row: Array in [[HereticSim.CROSSBOW, false], [HereticSim.FIREBOMB, false], [HereticSim.ROOT, false], [HereticSim.FLAGELLANT, false], [HereticSim.PRIEST, true],
			[HereticSim.KNIFE, true], [HereticSim.HOUND, true], [HereticSim.BLOATED, true]]:
		var kind: StringName = row[0]
		w = Woken.new()
		all = [_foe(1, Vector2(126.0, 0.0))]
		all[0].make(kind, false)
		_step(w, all)
		all[0].state = HereticSim.State.CHASE
		_step(w, all)
		check_eq(w.woke != null, row[1], "%s at 126 px: heard %s (its own warning is next, or not)" % row)


## A host's arena and a guest's picture of it, over a line with a lag: a foe that wakes and one that is there all at once have their marks on both.
func _check_guest() -> void:
	var w: NK.Wire = NK.Wire.new(C.open_world(Vector2i(60, 20)), C.open_world(Vector2i(60, 20)), 80)
	w.host.spawning = false
	var me: Vector2 = Vector2(200.0, 160.0)
	var p: Player = Player.new()
	p.setup(w.host.data, "paladin", me)
	add_node(p)
	w.players = [p]
	var sees: float = float(Config.HERETIC_KINDS[HereticSim.BLOATED].sight_px)
	var h: HereticSim = w.host.spawn_heretic(me + Vector2(sees + 100.0, 0.0), HereticSim.BLOATED)
	var at_host: Woken = Woken.new()
	var at_guest: Woken = Woken.new()
	var none: Array[Vector2] = []
	var out: Callable = func(_h: HereticSim) -> bool: return true
	var first: Dictionary[int, Vector2i] = {h.id: Vector2i(-1, -1)}
	var heard: Array[Dictionary] = [{}, {}]  # of each, who and when
	for i: int in 240:
		if i == 80:
			h.pos = me + Vector2(sees - 6.0, 0.0)
			h.home = h.pos
		elif i == 160:
			first[w.host.spawn_heretic(me - Vector2(sees - 6.0, 0.0), HereticSim.BLOATED).id] = Vector2i(-1, -1)
		w.step()
		at_host.step(w.host.heretics, 1, me, none, out)
		at_guest.step(w.nc.arena.heretics, 1, me, none, out)
		for n: int in 2:
			var woke: HereticSim = [at_host, at_guest][n].woke
			if woke != null:
				check(not heard[n].has(woke.id), "heard once (%d)" % n)
				heard[n][woke.id] = i
			for f: HereticSim in [at_host, at_guest][n].foes:
				if first[f.id][n] < 0:
					first[f.id][n] = i
	for id: int in first:
		var came: int = 80 if id == h.id else 160
		check(first[id].x >= came + Woken.AFTER and first[id].x <= came + Woken.AFTER + 3, "the host has it marked in time (%s, %d)" % [first[id], came])
		check(first[id].y >= first[id].x and first[id].y <= first[id].x + 20, "and the guest, by the lag later (%s, %d)" % [first[id], came])
	for n: int in 2:
		for id: int in first:
			check_eq(heard[n].get(id, -1), first[id][n] - Woken.AFTER, "%s hears it as it wakes in his own picture, before its mark" % ["the host", "the guest"][n])
	w.link = null  # what is still on its way holds the wire


func _check_picture() -> void:
	var marks: ShotMarks = ShotMarks.new()
	add_node(marks)
	var view: Vector2 = Vector2(480.0, 270.0)
	marks.eye = func(at: Vector2, up: float = 8.0) -> Vector2: return view / 2.0 + at - Vector2(0.0, up)
	var a: HereticSim = _foe(1, Vector2(900.0, 0.0))
	var b: HereticSim = _foe(2, Vector2(910.0, 6.0))
	var d: HereticSim = _foe(3, Vector2(-900.0, 0.0))
	marks.woken.foes = [a, b, d]
	var points: Dictionary[HereticSim, Vector2] = marks.points_in([], PackedVector2Array(), view / 2.0, view)
	check_eq(points.keys(), [a, d], "one mark for all that way")
	check(points[a].x > view.x / 2.0 and points[d].x < view.x / 2.0, "each on its side")
	var outside: Vector2 = points[a]
	a.pos = Vector2(100.0, 0.0)
	check_eq(marks.points_in([], PackedVector2Array(), view / 2.0, view)[a].x, outside.x, "it has come in and the mark stays a little: at the edge, not on the foe")
	a.pos = Vector2(900.0, 0.0)
	check_eq(marks.points_in([d] as Array[HereticSim], PackedVector2Array([Vector2(16.0, 60.0)]), view / 2.0, view).keys(), [a], "one that aims has its ember alone, wherever others moved it")
	check_eq(marks.points_in([], PackedVector2Array([points[a] + Vector2(0.0, 4.0)]), view / 2.0, view).keys(), [d], "nor beside another's")
	var ring: Array[HereticSim] = []
	for i: int in 8:
		ring.append(_foe(10 + i, Vector2.from_angle(TAU * i / 8) * (900.0 - 20.0 * i)))
	_step(marks.woken, ring)
	for h: HereticSim in ring:
		h.state = HereticSim.State.CHASE
	_step(marks.woken, ring, Woken.AFTER + 1)
	for to: float in [900.0, 1200.0]:  # and as they run, the same three
		ring[7].pos = ring[7].pos.normalized() * to
		_step(marks.woken, ring)
		check_eq(marks.woken.foes.size(), 8, "a pack all round him: each has noticed him")
		check_eq(marks.points_in([], PackedVector2Array(), view / 2.0, view).keys(), [ring[7], ring[6], ring[5]], "the nearest three have a point (%d)" % to)
	marks._process(0.0)
	check(marks.visible, "they alone are enough to be drawn")
	marks.woken.foes.clear()
	marks._process(0.0)
	marks._process(0.0)
	check(not marks.visible, "and nothing is when there are none")
	var window: Vector2 = marks.get_viewport_rect().size
	marks.eye = func(at: Vector2, up: float = 8.0) -> Vector2: return window / 2.0 + at - Vector2(0.0, up)
	for row: Array in [[0.0, false], [window.y / 2.0 + 14.0 - 6.0, false], [window.y / 2.0 + 30.0, true], [-window.y / 2.0 - 1.0, true]]:
		var below: float = row[0]
		a.pos = Vector2(0.0, below)
		check_eq(marks.out_of_it(a), row[1], "%s px below him: out of the picture %s (its chest shows longest)" % [row[0], row[1]])
	marks.eye = Callable()
	check(not marks.out_of_it(a), "no picture: nobody is out of it")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	for id: int in main.arenas:
		main.arenas[id].spawning = false
	PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	PM.step_main(main, 1)
	var marks: ShotMarks = main.hud.shot_marks
	var was: Callable = marks.eye
	marks.eye = func(_at: Vector2, _up: float = 8.0) -> Vector2: return Vector2(-500.0, 100.0)
	var a: Arena = main.arenas[main.current_map]
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(60.0, 0.0), HereticSim.KNIFE)
	main._note_shots()
	h.state = HereticSim.State.CHASE
	for i: int in Woken.AFTER + 1:
		main._note_shots()
	check(marks.woken.foes.has(h), "Main tells the HUD who has noticed the player")
	a.remove_heretics([h.id] as Array[int])
	main._note_shots()
	check(marks.woken.foes.is_empty(), "gone with it")
	_check_sound(main, a)
	marks.eye = was


## Main has it heard where it is: softer than any warning, never over one, and one for a pack.
func _check_sound(main: Main, a: Arena) -> void:
	var was: Sfx = Sfx._live
	var s: Sfx = Sfx.new(false)
	add_node(s)
	s.open = true
	s.clock_ms = 100000
	var at: Vector2 = main.player.sim_position
	var wakes: Callable = func(off: Vector2) -> HereticSim:
		var h: HereticSim = a.spawn_heretic(at + off, HereticSim.KNIFE)
		main._note_shots()
		h.state = HereticSim.State.CHASE
		main._note_shots()
		return h
	var h: HereticSim = wakes.call(Vector2(60.0, 0.0))
	check_eq(s.played.get(&"foe_wakes", 0), 1, "a foe wakes out of the picture: heard")
	check(s._voices.any(func(v: Sfx.Voice) -> bool: return v.ev == &"foe_wakes" and v.world.global_position.is_equal_approx(s._heard_at(h.pos))), "where it is")
	main._note_shots()
	check_eq(s.played.get(&"foe_wakes", 0), 1, "once")
	s.clock_ms += 400
	wakes.call(Vector2(50.0, 0.0))  # a knife nearer than this could strike at once (warns_soon)
	check_eq(s.played.get(&"foe_wakes", 0), 1, "one of its pack a little later, nearer: the one sound for both")
	s.clock_ms += SfxTable.gap_ms(&"foe_wakes")
	Sfx.play(&"crossbow_wind", at)
	check(Sfx.warning(), "a crossbow is wound")
	wakes.call(Vector2(-60.0, 0.0))
	check_eq(s.played.get(&"foe_wakes", 0), 1, "while a warning sounds: not heard")
	s.clock_ms += 3000
	check(not Sfx.warning(), "it is over")
	wakes.call(Vector2(0.0, 60.0))
	check_eq(s.played.get(&"foe_wakes", 0), 2, "then the next is")
	check(not Sfx.warning(), "and is no warning itself")
	for ev: StringName in SfxEars.WARN.values():
		check(SfxTable.level(&"foe_wakes") <= SfxTable.level(ev) - 5.0, "softer than %s" % ev)
		for f: String in SfxTable.files(&"foe_wakes"):
			check(not SfxTable.files(ev).has(f), "and no sound of its")
	Sfx._live = was
