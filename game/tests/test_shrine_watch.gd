extends "res://tests/base_test.gd"
## Who keep the surface's small shrines (ShrineWatch, Config.WATCH_*; docs/design/foes.md "사당을 지키는 자들"): how many come and when, what a blow does while one is
## up, that they go back and keep it on, sink back once left alone, and take nobody's place; what of them is saved, said, drawn.

const SEED: int = 5
const SpreadTest := preload("res://tests/test_spread.gd")

var _a: Arena
var _s: CorruptionSpread.Source
var _i: int
var _p: Player
var _heard: Array = []


func run() -> Array[String]:
	_check_wave()
	_check_first()
	_check_three()
	_check_order()
	_check_lured_off()
	_check_sink_back()
	_check_broken()
	_check_no_ground()
	_check_ground()
	_check_far()
	_check_two()
	_check_full()
	_check_by_day()
	_check_emptied()
	_check_saved()
	_check_shown()
	_check_heard()
	_check_altar()
	_check_altar_room()
	await _check_said()
	return failures


## A surface with nobody on it but one who cannot fall, `off` px south of small shrine `i`; nobody comes of himself. `after`: another shrine is broken already.
func _set_up(after: bool = false, off: float = 6.0 * Config.TILE, i: int = 1) -> void:
	var sp: CorruptionSpread = SpreadTest.spread_on(SEED)
	_i = i
	_s = sp.sources[i]
	SpreadTest.clear_south(sp.data, _s.rect.position)
	if after:
		sp.sources[2 if i == 1 else 1].hp = 0
	_a = Arena.new()
	_a.setup(sp.data, SEED)
	_a.spread = sp
	_a.kinds_on = true
	_a.watch = ShrineWatch.new()
	_heard.clear()
	_a.told.connect(func(note: int, cell: Vector2i, _n: int) -> void: _heard.append([note, cell]))
	if _p != null:
		_p.free()
	_p = Player.new()
	_p.setup(sp.data, "paladin", _ground_at(off))


## Where one can stand about `off` px from the shrine.
func _ground_at(off: float) -> Vector2:
	for k: int in 64:
		var to: Vector2 = _s.centre_px() + Vector2(0, off).rotated(TAU / 64.0 * k)
		if Movement.can_stand(_a.data, to):
			return to
	check(false, "no ground %.0f px off" % off)
	return _s.centre_px()


func _step(ticks: int) -> void:
	for t: int in ticks:
		_a.spawn_timer = -10
		_p.vitals.hp = Config.PLAYER_HP_MAX
		SpreadTest.put(_a.data, _a.step([_p] as Array[Player]))


func _up(a: Arena = _a) -> Array[HereticSim]:
	return a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.keeper)


func _fell(h: HereticSim) -> void:
	h.hp = 0
	h.state = HereticSim.State.DEAD
	h.state_ticks = 0


## Who come on the surface `sp` is on, with so many people there.
func _wave(sp: CorruptionSpread, people: int) -> Array[StringName]:
	var a: Arena = Arena.new()
	a.setup(sp.data, SEED)
	a.spread = sp
	a.people = people
	return ShrineWatch.wave(a)


func _check_wave() -> void:
	var sp: CorruptionSpread = SpreadTest.spread_on(SEED)
	check(sp.standing_shrines().size() >= 3, "shrines to break")
	var all: Array[StringName] = Config.WATCH
	check_eq(_wave(sp, 1), all.slice(0, 1), "one at a world's first shrine")
	check_eq(_wave(sp, 5), [all[0], all[1]] as Array[StringName], "two for five people")
	sp.sources[sp.standing_shrines()[0]].hp = 0
	check_eq(_wave(sp, 1), all, "all of them once one is broken")
	check_eq(_wave(sp, 3).size(), all.size() * 3 / 2, "more for three")
	check_eq(_wave(sp, 5), all + all, "twice as many for five")
	for kind: StringName in all:
		check(HereticSim.KINDS.has(kind) and kind != HereticSim.ROOT, "%s walks" % kind)


func _check_first() -> void:
	_set_up()
	_step(1)
	check(_heard.is_empty() and _a.heretics.is_empty(), "nobody comes to who only stands there")
	_a.damage_ash_shrine(_i, 10)
	check_eq(_s.hp, Config.ASH_SHRINE_HP - 10, "the first blow goes through whole")
	check_eq(_heard, [[NetProtocol.Note.SHRINE_CRIES, _s.rect.position]], "it cries")
	_step(Config.WATCH_FIRST_TICKS - 1)
	check(_up().is_empty(), "nobody at once")
	_step(1)
	if not check(_up().size() == 1, "one rises %d ticks after" % Config.WATCH_FIRST_TICKS):
		return
	var h: HereticSim = _up()[0]
	var c: Vector2i = Aim.feet_cell(h.home)
	check(h.kind == Config.WATCH[0] and not h.elite, "the first of the row, no elite")
	check(Purify.is_corrupted(_a.data, c), "out of the corrupted ground")
	var off: Vector2i = (c - _s.rect.position).abs()
	check(off.x + off.y >= 1 and maxi(off.x, off.y) <= Config.WATCH_FAR, "%s from it" % off)
	check(h.home.distance_to(_p.sim_position) >= Config.WATCH_OFF_PX, "not under his feet")
	check(_a.bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.ROOT_DUG), "the ground breaks open")
	_step(5)
	check(h.has_target, "and goes at him")
	_a.damage_ash_shrine(_i, 10)
	check_eq(_s.hp, Config.ASH_SHRINE_HP - 10 - 10 * Config.WATCH_PCT / 100, "while he is up only %d%% goes through" % Config.WATCH_PCT)
	_a.damage_ash_shrine(_i, 1)
	check_eq(_s.hp, Config.ASH_SHRINE_HP - 10 - 10 * Config.WATCH_PCT / 100 - 1, "one at least")
	_step(3 * Config.WATCH_GAP_TICKS)
	check(_up().size() == 1 and _heard.size() == 1, "no second, and it cries once")
	_fell(h)
	_a.damage_ash_shrine(_i, 10)
	check_eq(_s.hp, Config.ASH_SHRINE_HP - 20 - 10 * Config.WATCH_PCT / 100 - 1, "he is down: a blow goes through whole at once")
	_step(2 * Config.WATCH_GAP_TICKS)
	check(_up().is_empty() and _heard.size() == 1, "nor does it cry again so soon")


func _check_three() -> void:
	_set_up(true)
	_a.damage_ash_shrine(_i, 1)
	var came: Array[int] = []
	var kinds: Array[StringName] = []
	for t: int in Config.WATCH_FIRST_TICKS + 4 * Config.WATCH_GAP_TICKS:
		_step(1)
		if _up().size() > came.size():
			came.append(t + 1)
			kinds.append(_up()[-1].kind)
	check_eq(kinds, Config.WATCH, "all of the row, in its order")
	check_eq(came, [Config.WATCH_FIRST_TICKS, Config.WATCH_FIRST_TICKS + Config.WATCH_GAP_TICKS, Config.WATCH_FIRST_TICKS + 2 * Config.WATCH_GAP_TICKS] as Array[int], "one after another")
	for k: int in 3:
		var hp: int = _s.hp
		_a.damage_ash_shrine(_i, 10)
		check_eq(hp - _s.hp, 10 * Config.WATCH_PCT / 100, "%d up: half" % (3 - k))
		_fell(_up()[0])
	var hp: int = _s.hp
	_a.damage_ash_shrine(_i, 10)
	check_eq(hp - _s.hp, 10, "none up: whole")


## Felled as they come, the others come all the same; and one still to come holds nothing off.
func _check_order() -> void:
	_set_up(true)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS)
	_fell(_up()[0])
	var hp: int = _s.hp
	_a.damage_ash_shrine(_i, 10)
	check_eq(hp - _s.hp, 10, "between two of them it takes the whole blow")
	_step(Config.WATCH_GAP_TICKS)
	check_eq(_up().size(), 1, "the second comes")


func _check_lured_off() -> void:
	_set_up()
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + 5)
	var h: HereticSim = _up()[0]
	var rose: Vector2 = h.home
	_p.teleport(_a.data.altar_center_px())
	_step(20 * 60)
	check(h.alive() and h.keeper and not h.has_target and h.pos.distance_to(rose) <= 2.0 * Config.TILE, "nobody there: back where he rose (%.0f px)" % h.pos.distance_to(rose))
	check(_a.heretics.has(h) and _a.leave_by_day([_p] as Array[Player]) == 0, "by day too he stays")
	var hp: int = _s.hp
	_a.damage_ash_shrine(_i, 10)
	check_eq(hp - _s.hp, 10 * Config.WATCH_PCT / 100, "and keeps it on")
	check(_heard.size() == 1, "it does not cry while he is up")


func _check_sink_back() -> void:
	_set_up()
	_a.damage_ash_shrine(_i, 10)
	_step(Config.WATCH_FIRST_TICKS + 5)
	var post: ShrineWatch.Post = _a.watch.posts[_s.rect.position]
	var h: HereticSim = _up()[0]
	_p.teleport(_ground_at(Config.WATCH_LEFT_PX - 2.0 * Config.TILE))
	_step(15 * 60)
	post.rest = 2
	_step(5)
	check(post.rest == 0 and _up() == ([h] as Array[HereticSim]), "somebody about: he stays")
	_a.damage_ash_shrine(_i, 0)
	_a.watch.struck(_a, _s.rect)
	check(_heard.size() == 1 and post.waiting.is_empty(), "and while he is up it does not cry, however long it is")
	_p.teleport(_a.data.altar_center_px())
	h.has_target = true
	check(not ShrineWatch._left(post, [_p] as Array[Player]), "nor does he sink back while he is after somebody")
	h.has_target = false
	check(ShrineWatch._left(post, [_p] as Array[Player]), "he is after nobody")
	var was: Vector2 = h.pos
	h.pos = _p.sim_position + Vector2(40, 0)
	check(not ShrineWatch._left(post, [_p] as Array[Player]), "or while somebody is by him, wherever that is")
	h.pos = was
	_p.sim_position = _s.centre_px()
	h.pos = _a.data.altar_center_px()
	check(not ShrineWatch._left(post, [_p] as Array[Player]), "or by the shrine, wherever he is")
	h.pos = was
	_p.teleport(_a.data.altar_center_px())
	check(_p.sim_position.distance_to(_s.centre_px()) > Config.WATCH_LEFT_PX, "off")
	post.rest = 50
	_step(49)
	check(_up().size() == 1, "nobody about, not yet")
	_step(2)
	check(_a.heretics.is_empty(), "left alone long enough he sinks back")
	check_eq(_s.hp, Config.ASH_SHRINE_HP - 10, "it stays as it was struck")
	_p.teleport(_ground_at(6.0 * Config.TILE))
	_a.damage_ash_shrine(_i, 10)
	check(_s.hp == Config.ASH_SHRINE_HP - 20 and _heard.size() == 2, "the next blow makes it cry anew")
	_step(Config.WATCH_FIRST_TICKS)
	check_eq(_up().size(), 1, "and he rises again")


func _check_broken() -> void:
	_set_up(true)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + Config.WATCH_GAP_TICKS)
	var two: Array[HereticSim] = _up()
	check_eq(two.size(), 2, "two are up")
	for e: EditLog.WorldEdit in _a.damage_ash_shrine(_i, 1000):
		EditLog.apply_to_data(_a.data, e)
	check(_s.hp == 0, "broken over their heads")
	_step(1)
	for h: HereticSim in two:
		check(h.alive() and not h.keeper and h.stun_ticks >= Config.WATCH_LOST_TICKS - 2, "stunned, and keeps nothing (%d)" % h.stun_ticks)
	_step(2 * Config.WATCH_GAP_TICKS)
	check_eq(_a.heretics.size(), 2, "the third does not come")
	_step(Config.WATCH_LOST_TICKS)
	for h: HereticSim in two:
		check(h.stun_ticks == 0, "and it passes (%d)" % h.stun_ticks)
	# broken at one blow: nobody
	_set_up()
	_a.damage_ash_shrine(_i, 1000)
	_step(Config.WATCH_FIRST_TICKS + 5)
	check(_heard.is_empty() and _a.heretics.is_empty(), "broken at one blow it does not cry")


func _check_no_ground() -> void:
	_set_up(true)
	var c: Vector2i = _s.rect.position
	for y: int in range(-8, 9):
		for x: int in range(-8, 9):
			var t: Vector2i = c + Vector2i(x, y)
			if Purify.is_corrupted(_a.data, t):
				_a.data.set_value(WorldData.Layer.CORRUPTION, t, 0)
				_a.data.set_value(WorldData.Layer.FLOOR, t, Terrain.GRASS)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + (Config.WATCH_MISSES + 2) * Config.WATCH_GAP_TICKS)
	check(_a.heretics.is_empty() and _a.watch.posts[_s.rect.position].waiting.is_empty(), "all purified round it: nobody can rise")


## Where one rises: on what is still corrupted, near who is there but not at his feet, nor on another.
func _check_ground() -> void:
	_set_up(false, 1.5 * Config.TILE)
	var all: Array[Player] = [_p]
	var c: Vector2i = ShrineWatch.ground(_a, all, _s.rect, _p)
	if not check(c != Walls.NO_CELL, "there is some"):
		return
	var first: Vector2 = Arena.spawn_feet(c)
	check(first.distance_to(_p.sim_position) >= Config.WATCH_OFF_PX, "off who stands by the shrine (%.0f px)" % first.distance_to(_p.sim_position))
	var h: HereticSim = _a.spawn_heretic(first, HereticSim.KNIFE)
	var next: Vector2 = Arena.spawn_feet(ShrineWatch.ground(_a, all, _s.rect, _p))
	check(next.distance_to(first) >= 1.5 * Config.TILE, "the next elsewhere (%.0f px)" % next.distance_to(first))
	_fell(h)
	check_eq(ShrineWatch.ground(_a, all, _s.rect, _p), c, "a dead one is in nobody's way")
	_p.teleport(_ground_at(10.0 * Config.TILE))
	var near: Vector2 = Arena.spawn_feet(ShrineWatch.ground(_a, all, _s.rect, _p))
	check(near.distance_to(_p.sim_position) < _s.centre_px().distance_to(_p.sim_position), "on his side of it")


## Who strikes it from afar has them at him; who has gone is not followed.
func _check_far() -> void:
	_set_up(false, 17.0 * Config.TILE)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + 5)
	check(_up().size() == 1 and _up()[0].has_target, "from seventeen tiles off: he comes and knows who it was")
	check(_up()[0].pos.distance_to(_p.sim_position) > Config.HERETIC_SIGHT_PX, "whom he does not see (%.0f px)" % _up()[0].pos.distance_to(_p.sim_position))
	var was: float = _up()[0].pos.distance_to(_p.sim_position)
	_step(60)
	check(_up()[0].pos.distance_to(_p.sim_position) < was - Config.TILE, "and goes at him")
	_set_up(true)
	_a.damage_ash_shrine(_i, 1)
	_p.teleport(_a.data.altar_center_px())
	_step(Config.WATCH_FIRST_TICKS + 5)
	check(_a.heretics.is_empty() and _a.watch.posts[_s.rect.position].waiting.is_empty(), "gone before they come: none comes")


func _check_two() -> void:
	_set_up(true, 6.0 * Config.TILE, 3)
	var other: int = _a.spread.standing_shrines().filter(func(i: int) -> bool: return i != _i)[0]
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + 2 * Config.WATCH_GAP_TICKS)
	check_eq(_up().size(), Config.WATCH.size(), "the first shrine's")
	var hp: int = _a.spread.sources[other].hp
	_a.damage_ash_shrine(other, 10)
	check_eq(hp - _a.spread.sources[other].hp, 10, "theirs is not another's")
	check_eq(_heard.size(), 2, "that one cries for itself")
	_s = _a.spread.sources[other]
	_p.teleport(_ground_at(6.0 * Config.TILE))
	_step(Config.WATCH_FIRST_TICKS)
	check_eq(_up().size(), Config.WATCH.size() + 1, "and has its own")


## They come with the surface as full as it gets, and leave its places as they were.
func _check_full() -> void:
	_set_up(true)
	var at: Vector2 = _a.data.altar_center_px()
	for i: int in _a.cap():
		_a.spawn_heretic(at + Vector2(-300 + 20 * i, -400), HereticSim.KNIFE)
	check_eq(_a.alive_heretics(), _a.cap(), "full")
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + 2 * Config.WATCH_GAP_TICKS)
	check_eq(_up().size(), Config.WATCH.size(), "all come")
	check_eq(_a.alive_heretics(), _a.cap(), "and are not counted")


## The night's extra ones leave by day; a keeper is none of them, though he stands farthest off.
func _check_by_day() -> void:
	_set_up()
	_a.day = DayClock.new()
	_a.day.pin("day")
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS)
	var keeper: HereticSim = _up()[0]
	keeper.has_target = false
	keeper.state = HereticSim.State.IDLE
	var size: Vector2 = Vector2(_a.data.size) * Config.TILE
	_p.sim_position = Vector2(100.0 if _s.centre_px().x > size.x / 2.0 else size.x - 100.0, 100.0 if _s.centre_px().y > size.y / 2.0 else size.y - 100.0)
	var toward: Vector2 = keeper.pos.move_toward(_p.sim_position, 4.0 * Config.TILE)
	for i: int in _a.cap() + 2:
		_a.spawn_heretic(toward, HereticSim.KNIFE)
	_a.leave_by_day([_p] as Array[Player])
	check(_a.heretics.has(keeper) and _a.alive_heretics() == _a.cap(), "two of the land leave, he does not (%d left)" % _a.alive_heretics())


## Everybody left the surface: who has not risen yet does not, who has stands where he is.
func _check_emptied() -> void:
	_set_up(true)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS)
	_a.on_emptied()
	_step(3 * Config.WATCH_GAP_TICKS)
	check_eq(_up().size(), 1, "back again he finds the one")


func _check_saved() -> void:
	_set_up()
	_a.spawn_heretic(_s.centre_px() + Vector2(0, 200), HereticSim.KNIFE)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS)
	check(_a.heretics.size() == 2 and _up().size() == 1, "one of the land and one of the shrine")
	var kept: Array[HereticSim] = WorldSave._kept_heretics(_a)
	check(kept.size() == 1 and not kept[0].keeper, "only the first is saved")
	_a.watch = ShrineWatch.new()
	_a.heretics.clear()
	_a.damage_ash_shrine(_i, 1)
	check_eq(_heard.size(), 2, "read again it cries at the next blow, struck before or not")


## The heretics' altar in the first dungeon, old and wide: the same, all of them at once, out of plain floor.
func _check_altar() -> void:
	for set_: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		var d: WorldData = DungeonGen.generate(SEED, set_.sizes[Config.MAP_DUNGEON])
		var a: Arena = Arena.new()
		a.setup(d, SEED)
		WorldRules.setup_arena(a, DayClock.new(), null, CliOptions.new())
		check(a.watch != null, "the dungeon's arena has them")
		a.runner = Runner.new()
		var cries: Array[Vector2i] = []
		a.told.connect(func(note: int, cell: Vector2i, _n: int) -> void:
			if note == NetProtocol.Note.SHRINE_CRIES:
				cries.append(cell))
		var at: Rect2i = a.shrine_rect()
		var p: Player = Player.new()
		p.setup(d, "paladin", Arena.spawn_feet(Vector2i(at.position.x + 1, at.end.y)))
		var run: Callable = func(ticks: int) -> void:
			for t: int in ticks:
				a.spawn_timer = -10
				p.vitals.hp = Config.PLAYER_HP_MAX
				a.step([p] as Array[Player])
		run.call(1)
		check_eq(ShrineWatch.stones(a), [at] as Array[Rect2i], "the altar is the one there")
		a.damage_shrine(10)
		check_eq(cries, [at.position] as Array[Vector2i], "it cries")
		check_eq(a.shrine_hp, Config.SHRINE_HP - 10, "the first blow is whole")
		run.call(Config.WATCH_FIRST_TICKS + (Config.WATCH_ALTAR.size() + 1) * Config.WATCH_GAP_TICKS)
		var there: Array[HereticSim] = _up(a)
		check_eq(there.map(func(h: HereticSim) -> StringName: return h.kind), Array(Config.WATCH_ALTAR), "all of them, of a world's first altar too")
		check(a.alive_heretics() == 0, "they take nobody's place")
		for h: HereticSim in there:
			check(ShrineWatch.kept_by(a, h) == at and not h.elite, "he keeps the altar")
			check(h.home.distance_to(ShrineWatch.middle(at)) <= (Config.WATCH_FAR + 3) * Config.TILE and Movement.can_stand(d, h.home), "he rose by it")
		check_eq(ShrineWard.keepers(a, at.position), there.size(), "as many are shown")
		var ward: Ward3D = Ward3D.new()
		ward.setup(Ground3D.new())
		ward.follow(a)
		check_eq(ward.shown(), there.size(), "each is tied to it")
		var end: Vector3 = ((ward.get_child(0) as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter(&"head")
		check(Rect2(at.position * Config.TILE, at.size * Config.TILE).grow(1.0).has_point(Ground3D.px_of(end)) and end.y > 2.0, "on the altar, high over his head (%s)" % end)
		ward.free()
		a.damage_shrine(10)
		check_eq(a.shrine_hp, Config.SHRINE_HP - 15, "half of a blow")
		# the last one of them up, a plain knife, does not run for help: the altar would stay hard while he is gone
		there.sort_custom(func(m: HereticSim, n: HereticSim) -> bool: return m.kind != HereticSim.KNIFE and n.kind == HereticSim.KNIFE)
		var other: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(at.position.x + 1, at.position.y - 1)), HereticSim.KNIFE)
		other.pos = there[0].pos
		for h: HereticSim in there.slice(0, -1):
			_fell(h)
		a.runner._now = 1
		for h: HereticSim in there.slice(0, -1):
			a.runner._fallen[h.id] = [1, there[-1].pos]
		a.runner._fallen[-7] = [1, there[-1].pos]  # and one who was about anyway
		there[-1].has_target = true
		check(there[-1].kind == HereticSim.KNIFE and a.runner._left(a) == null, "he does not run for help")
		there[-1].keeper = false
		check(a.runner._left(a) == there[-1], "another would")
		there[-1].keeper = true
		there[-1].has_target = false
		check(not Runner._can_be_called(there[-1]) and Runner._can_be_called(other), "nor is he called away")
		var before: Dictionary[Vector2i, int] = {}
		for c: Vector2i in [Vector2i(-1, 0), Vector2i(3, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(2, -1)] as Array[Vector2i]:
			before[at.position + c] = d.get_value(WorldData.Layer.WALL, at.position + c)
			d.set_value(WorldData.Layer.WALL, at.position + c, Walls.pack(Walls.KIND_STONE, 0))
		check(ShrineWatch.ground(a, [p] as Array[Player], at, p) != Walls.NO_CELL, "walled in at its back: still ground before it")
		for c: Vector2i in before:
			d.set_value(WorldData.Layer.WALL, c, before[c])
		SpreadTest.put(d, a.damage_shrine(9999))
		check(a.shrine_hp > 0 or ShrineWatch.stones(a).is_empty(), "broken: none stands")
		run.call(1)
		check(_up(a).is_empty() and there[-1].stun_ticks > 0, "broken: the last one is stunned")
		check(not ShrineWard.any(a), "and nothing is shown")
		p.free()


## While the altar stands nobody else comes up in its room, though as many as ever in the dungeon; who is there already stays. Broken, it is a room as any other.
func _check_altar_room() -> void:
	for set_: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		var made: Array = DungeonGen.build(SEED, set_.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)
		var d: WorldData = made[0]
		var gen: DungeonGen.Layout = made[1]
		var room: Rect2i = BossRoom.walk_of(gen.rooms[gen.shrine_room])
		var a: Arena = Arena.new()
		a.setup(d, SEED)
		WorldRules.setup_arena(a, DayClock.new(), null, CliOptions.new())
		check_eq(a.watch.floor, room, "the altar's room")
		var tiles: Array[Vector2i] = a.spawn_cells.filter(func(c: Vector2i) -> bool: return room.has_point(c))
		check(tiles.size() > 20 and tiles.all(func(c: Vector2i) -> bool: return a.kept_quiet(Arena.spawn_feet(c))), "%s: %d tiles of it kept" % [room, tiles.size()])
		check(not a.kept_quiet(DungeonGen.arrival_point(d)), "and none elsewhere")
		var p: Player = Player.new()
		p.setup(d, "paladin", DungeonGen.arrival_point(d))
		var was: HereticSim = a.spawn_heretic(Arena.spawn_feet(tiles[0]))
		for t: int in a.spawn_interval() * (a.cap() + 1):
			p.vitals.hp = Config.PLAYER_HP_MAX
			a.step([p] as Array[Player])
		check(a.alive_heretics() == a.cap(), "as many as ever (%d)" % a.alive_heretics())
		check_eq(a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and room.has_point(Aim.feet_cell(h.pos))), [was] as Array[HereticSim], "in it only the one who was there")
		for i: int in 3:
			SpreadTest.put(d, a.damage_shrine(9999))
		check(a.shrine_hp_now() == 0 and not tiles.any(func(c: Vector2i) -> bool: return a.kept_quiet(Arena.spawn_feet(c))), "broken: a room as any other")
		p.free()


func _check_shown() -> void:
	check(ShrineWard.tint(false, false, 7) == Color.WHITE and ShrineWard.tint(false, true, 7) == Player.HIT_FLASH, "nobody keeps it: stone, and a hit's flash")
	for clock: int in ShrineWard.PULSE_TICKS:
		var glow: Color = ShrineWard.tint(true, false, clock)
		check(glow.b > 1.8 and glow.g < 1.0 and glow.r < glow.b, "kept: it shines violet, at every tick (%s)" % glow)
	check(ShrineWard.tint(true, true, 7) == ShrineWard.STRUCK, "a blow on it is another flash")
	_set_up(true)
	var c: Vector2i = _s.rect.position
	check(not ShrineWard.any(_a) and ShrineWard.keepers(_a, c) == 0, "nothing to show")
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + 2 * Config.WATCH_GAP_TICKS)
	check(ShrineWard.any(_a), "rings to draw")
	for left: int in [3, 2, 1] as Array[int]:
		check_eq(ShrineWard.keepers(_a, c), left, "a ring for each up")
		_fell(_up()[0])
	check(ShrineWard.keepers(_a, c) == 0 and not ShrineWard.any(_a), "none up: none")
	_set_up(true, 6.0 * Config.TILE, 3)
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS)
	for i: int in _a.spread.standing_shrines():
		check_eq(ShrineWard.keepers(_a, _a.spread.sources[i].rect.position), 1 if i == _i else 0, "shrine %d" % i)
	# drawn off to another shrine he keeps his own
	var h: HereticSim = _up()[0]
	var other: CorruptionSpread.Source = _a.spread.sources[_a.spread.standing_shrines().filter(func(i: int) -> bool: return i != _i)[0]]
	h.pos = other.centre_px() + Vector2(0, 40)
	check(ShrineWatch.kept_by(_a, h) == _s.rect, "by another he keeps his own")
	_s.hp = 0
	check(not ShrineWatch.kept_by(_a, h).has_area(), "it stands no more: nobody's, not the other's")
	_check_ties()


## The 3D picture's ties: one from each keeper up to the top of his own shrine, and none left over.
func _check_ties() -> void:
	_set_up(true)
	var ward: Ward3D = Ward3D.new()
	ward.setup(Ground3D.new())
	ward.follow(null)
	ward.follow(_a)
	check_eq(ward.shown(), 0, "nobody keeps it: no tie")
	var flat: Flat3D = Flat3D.new()
	var rings: OurRings3D = add_node(OurRings3D.new()) as OurRings3D
	rings.setup(_a.data, Ground3D.new())
	_a.damage_ash_shrine(_i, 1)
	_step(Config.WATCH_FIRST_TICKS + 2 * Config.WATCH_GAP_TICKS)
	for left: int in [3, 2, 1] as Array[int]:
		ward.follow(_a)
		check_eq(ward.shown(), left, "a tie for each up")
		for cam: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
			MapCam.use(cam)
			rings.follow(_a, flat)
			check_eq(rings._rings.size(), left if cam.dotted else 0, "and a ring, in whole dots where the picture is of those")
			ward.follow(_a)
			for n: int in left:
				var t: MeshInstance3D = ward.get_child(n)
				var of: ShaderMaterial = t.material_override
				var through: float = of.get_shader_parameter(&"sag")
				var to: Vector3 = of.get_shader_parameter(&"back")
				check(through > 0.0 and through < to.length() * 0.2 if cam.dotted else through == 0.0, "it hangs through where it is of whole dots, and is no line to be shot along (%.2f of %s)" % [through, to])
				var end: Vector3 = of.get_shader_parameter(&"head")
				check(absf(Ground3D.px_of(end).x - _s.centre_px().x) < 9.0 and end.y > 0.5, "from the top of it (%s)" % end)
				var at: PackedVector3Array = t.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				check(at.size() >= 6 * 8, "in pieces enough to bend (%d)" % at.size())
		MapCam.use(MapCam.OLD)
		ward.follow(_a)
		for k: int in rings._rings:
			check_eq(rings._rings[k].get_instance_shader_parameter(&"kind"), int(OurRings3D.Kind.KEPT), "which is theirs")
			check(Vector2(rings._at[k].x, rings._at[k].y).distance_to(_s.centre_px()) < 4.0 and rings._at[k].z >= ShrineWard.RING_PX, "about the shrine (%s)" % rings._at[k])
		for n: int in left:
			var m: ShaderMaterial = (ward.get_child(n) as MeshInstance3D).material_override
			var head: Vector3 = m.get_shader_parameter(&"head")
			var back: Vector3 = m.get_shader_parameter(&"back")
			var at: Vector2 = Ground3D.px_of(head + back)
			check(Rect2(Vector2(_s.rect.position * Config.TILE), Vector2(Config.TILE, Config.TILE)).grow(1.0).has_point(Ground3D.px_of(head)), "from its shrine")
			check(at.distance_to(_up()[n].pos) < 0.1 and head.y > (head + back).y and (head + back).y > 0.5, "from its top down to his chest")
		_fell(_up()[0])
	ward.follow(_a)
	check_eq(ward.shown(), 0, "none up: none")
	ward.free()
	MapCam.use(MapCam.MA)
	rings.follow(_a, flat)
	check(rings._rings.is_empty(), "and no ring")
	MapCam.use(MapCam.OLD)
	flat.free()


## A blow on a kept shrine sounds as one on a shield.
func _check_heard() -> void:
	_set_up()
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	var ears: SfxEars = SfxEars.new()
	ears._hear_shrines(_a, false)
	_a.damage_ash_shrine(_i, 1)
	ears._hear_shrines(_a, true)
	check(sfx.played.has(&"shrine_hit") and not sfx.played.has(&"shield_hit"), "nobody keeps it: stone (%s)" % [sfx.played])
	_step(Config.WATCH_FIRST_TICKS)
	sfx.played.clear()
	_a.damage_ash_shrine(_i, 2)
	ears._hear_shrines(_a, true)
	check(sfx.played.has(&"shield_hit") and not sfx.played.has(&"shrine_hit"), "kept: a shield (%s)" % [sfx.played])


func _check_said() -> void:
	if _p != null:
		_p.free()
		_p = null
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	main._on_told(NetProtocol.Note.SHRINE_CRIES, here + Vector2i(ceili(Config.RUNNER_HEARD_PX / Config.TILE) + 1, 0), 0, Config.MAP_SURFACE)
	check(not main.hud._note_texts.has(NamesKo.SHRINE_CRIES), "far from him: not told")
	main._on_told(NetProtocol.Note.SHRINE_CRIES, here + Vector2i(4, 0), 0, Config.MAP_SURFACE)
	check_eq(main.hud._note_texts.count(NamesKo.SHRINE_CRIES), 1, "near him: told")
	main._note_broken(WorldData.PLACEABLE_ASH_SHRINE_BROKEN, Vector2i.ZERO)
	check(not main.hud.noting(NamesKo.SHRINE_CRIES), "it is broken: not said any longer")
	main._on_told(NetProtocol.Note.SHRINE_CRIES, here + Vector2i(4, 0), 0, Config.MAP_DUNGEON)
	check(main.hud.noting(NamesKo.ALTAR_CRIES) and not main.hud.noting(NamesKo.SHRINE_CRIES), "the altar is no small shrine")
	main._note_broken(WorldData.PLACEABLE_SHRINE_BROKEN, Vector2i.ZERO)
	check(not main.hud.noting(NamesKo.ALTAR_CRIES), "broken: nor that")
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	check(a.watch != null and a.spread != null, "the offline game's surface has them")
