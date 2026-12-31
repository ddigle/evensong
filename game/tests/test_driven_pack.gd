extends "res://tests/test_roamers.gd"
## The days on which the leader of the second dungeon's roaming pack drives bloated ones before it (Roamers.drives_on; docs/design/foes.md "부푼 자의 무리"): which
## days, who comes, how they walk, and that the rest is as with the hounds (tests/test_roamers.gd).


func run() -> Array[String]:
	_check_days()
	_check_values()
	_check_who()
	for wide: bool in [false, true]:
		for s: int in [5, 13, 26 if wide else 14]:
			_check_driven(s, wide)
	_check_seen()
	_check_felled()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## Every other day, which of the two is the world's; with the ambush's three orders and the days heretics are in, six days go by before the same meet again.
func _check_days() -> void:
	var p: WorldProgress = WorldProgress.new()
	var first: int = 0
	for s: int in 60:
		var days: Array[bool] = []
		var meets: Dictionary[Array, bool] = {}
		for d: int in range(1, 31):
			p.day = d
			days.append(Roamers.drives_on(s, p))
			meets[[days[-1], d % MixedDay.EVERY]] = true
		check(range(29).all(func(i: int) -> bool: return days[i] != days[i + 1]), "world %d: every other day" % s)
		check(meets.size() == 2 * MixedDay.EVERY, "world %d: with every one of the other days' turns" % s)
		first += int(days[0])
	check(first > 15 and first < 45, "in some worlds from the first day on, in others from the second (%d of 60)" % first)
	p.day = 0
	check(not Roamers.drives_on(1, null) and not Roamers.drives_on(1, p) and not Roamers.drives_on(2, p), "no world, no day: hounds")


## A burst reaches the next body and not the one after it, and fells nobody who was whole.
func _check_values() -> void:
	var row: Dictionary = Config.HERETIC_KINDS[HereticSim.BLOATED]
	var reach: float = row["burst_radius_px"]
	var hp: int = row["hp"]
	var harm: int = row["damage"]
	var speed: float = row["speed"]
	check(Config.ROAM_DRIVE_APART_PX < reach - 4.0 and 2.0 * Config.ROAM_DRIVE_APART_PX > reach + 4.0, "one burst, one body more")
	check(harm * 3 < hp, "and not even three fell a whole one")
	check(is_equal_approx(Config.ROAM_DRIVE_SPEED, speed), "at their own pace")


## `a` with a world whose day drives (or not).
static func _on_day(a: Arena, drives: bool) -> void:
	a.mixed_on = true
	while Roamers.drives_on(a.data.world_seed, a.data.progress) != drives:
		a.data.progress.day += 1


static func _kinds(r: Roamers) -> Array:
	return r.others.map(func(h: HereticSim) -> StringName: return h.kind)


func _check_who() -> void:
	var four: Dictionary[bool, Array] = {true: [], false: []}
	for i: int in Config.ROAM_PACK:
		four[true].append(HereticSim.BLOATED)
		four[false].append(HereticSim.HOUND)
	for row: Array in [[true, true, -1, true], [false, true, -1, false], [true, false, -1, false], [false, true, 1, true], [true, true, 0, false]]:
		var a: Arena = _arena(5, true)
		var day: bool = row[0]
		_on_day(a, day)
		a.mixed_on = row[1]
		a.roamers.always = row[2]
		var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
		_till_pack(a, ps)
		var r: Roamers = a.roamers
		var drives: bool = row[3]
		if not check(r.lead != null, "setup: a pack (%s)" % [row]):
			continue
		check(r.lead.kind == HereticSim.HOUND and r.lead.elite and r.lead.trick, "%s: a hound leads it" % [row])
		check(_kinds(r) == four[drives] and r.others.all(func(h: HereticSim) -> bool: return not h.elite), "%s: %s" % [row, _kinds(r)])
		check(a.alive_heretics() <= a.cap() and a.elite_rest > 0, "within the cap, the elites' rest begun")
		if row[2] == -1 and drives:
			a.data.progress.day += 1
			_alone(a)
			a.step(ps)
			check(_kinds(r) == four[true], "the day over they stay what they are")
			r.lead.hp = 0
			r.lead.state = HereticSim.State.DEAD
			a.step(ps)
			r.wait = 1
			a.elite_rest = 0
			a.heretics.clear()
			_till_pack(a, ps, Roamers.TRIES_TICKS)
			check(r.lead != null and _kinds(r) == four[false], "the next that comes is the new day's")


## From room to room at the bloated ones' pace, one close behind the other, the hound last.
func _check_driven(s: int, wide: bool) -> void:
	var what: String = "seed %d wide %s" % [s, wide]
	var a: Arena = _arena(s, wide)
	a.roamers.always = 1
	var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	if not check(r.lead != null, "%s: setup" % what):
		return
	var from: Dictionary[Vector2i, int] = Arena.arrival_distances(a.data)
	var near: int = 9999
	var fast: float = 0.0
	var been: Dictionary[int, bool] = {}
	var walked: int = 0
	var last: int = 0
	var gaps: Array[float] = []
	for t: int in 150 * 60:
		var was: Array[Vector2] = []
		was.assign(_all(r).map(func(h: HereticSim) -> Vector2: return h.pos))
		_alone(a)
		a.step(ps)
		var all: Array[HereticSim] = _all(r)
		for i: int in all.size():
			fast = maxf(fast, all[i].pos.distance_to(was[i]))
			near = mini(near, from[Aim.feet_cell(all[i].pos)])
		if r.lead.march.is_empty() and r.stops[r.at].has_point(Aim.feet_cell(r.lead.pos)):
			been[r.at] = true
		if t % 10 == 0 and r._late.is_empty() and all.all(func(h: HereticSim) -> bool: return h.walking and h.march.size() > 3):  # all of them on the way
			walked += 1
			var along: Array[float] = []
			along.assign(all.map(func(h: HereticSim) -> float: return r._along(a, h)))
			var lead: float = along.pop_front()
			along.sort()
			last += int(lead < along[0])
			gaps.append(all[0].pos.distance_to(_after(r).pos))
			for i: int in along.size() - 1:
				gaps.append((along[i + 1] - along[i]) * Config.TILE)
	gaps.sort()
	check(r.legs >= 2 and been.size() >= 2 and near >= _set_of(wide).elite_from - 1, "%s: from room to room over deep ground (%d ways, %d rooms)" % [what, r.legs, been.size()])
	check(fast * 60.0 <= Config.ROAM_DRIVE_SPEED * 1.05, "%s: at their pace (%.1f px/s)" % [what, fast * 60.0])
	if check(walked > 20, "%s: setup: all on the way (%d looks)" % [what, walked]):
		check(last == walked, "%s: the hound behind them (%d of %d looks)" % [what, last, walked])
		check(gaps[gaps.size() / 2] >= Config.ROAM_DRIVE_APART_PX - 4.0 and gaps[gaps.size() / 2] < 32.0, "%s: each near the next (%.0f px, %.0f to %.0f)" % [what, gaps[gaps.size() / 2], gaps[0], gaps[-1]])


## Who walks right before the leader.
static func _after(r: Roamers) -> HereticSim:
	var out: HereticSim = r.others[0]
	for h: HereticSim in r.others:
		if h.pos.distance_to(r.lead.pos) < out.pos.distance_to(r.lead.pos):
			out = h
	return out


## Somebody seen: the hound howls and runs as any does, the hounds it calls come, and the bloated ones follow at their own speed.
func _check_seen() -> void:
	var a: Arena = _arena(5, true)
	a.roamers.always = 1
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	if not check(r.lead != null, "setup: a pack"):
		return
	var notes: Array[int] = []
	a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: notes.append(note))
	_alone(a)
	p.teleport(r.lead.pos + Vector2(70.0, 0.0) if Movement.can_stand(a.data, r.lead.pos + Vector2(70.0, 0.0)) else r.lead.pos - Vector2(70.0, 0.0))
	for t: int in Config.ROAM_CALL_TICKS + 30:
		p.vitals.hp = Config.PLAYER_HP_MAX
		a.spawn_timer = 0
		a.step(ps)
	check(notes.count(NetProtocol.Note.PACK_HOWLS) == 1, "it howls, once")
	check(r.called.size() > 0 and r.called.all(func(h: HereticSim) -> bool: return h.kind == HereticSim.HOUND), "hounds come to it (%d)" % r.called.size())
	check(_all(r).all(func(h: HereticSim) -> bool: return h.pace == 1.0), "each at its own speed now")


## The leader felled: the den is told, the four stay as bloated ones of the place, felled by a burst it is as by a blow.
func _check_felled() -> void:
	var a: Arena = _arena(5, true)
	a.roamers.always = 1
	var ps: Array[Player] = [_player(a.data, DungeonGen.arrival_point(a.data))]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	if not check(r.lead != null, "setup: a pack"):
		return
	_alone(a)
	var four: Array[HereticSim] = r.others.duplicate()
	var notes: Array[int] = []
	a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: notes.append(note))
	var by: int = ps[0].get_instance_id()
	r.lead.pos = four[0].pos + Vector2(4.0, 0.0)
	r.lead.hp = 10
	for h: HereticSim in four.slice(1):
		h.pos = four[0].pos + Vector2(0.0, 200.0)
	a.hit_heretic(four[0], 1000, by)
	for t: int in 60:
		a.spawn_timer = 0  # not _alone: the body lies there till it bursts
		a.step(ps)
	check(r.beaten == 1 and r.lead == null and a.stat("burst_foes") == 1, "a body burst beside it fells the leader")
	check(notes.has(NetProtocol.Note.PACK_DEN), "where they came from is told")
	check(four.slice(1).all(func(h: HereticSim) -> bool: return h.alive() and h.march.is_empty() and h.pace == 1.0 and not h.fierce and h.home == h.pos), "the others stay where they are")
