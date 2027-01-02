extends "res://tests/base_test.gd"
## What who fell without a dash is told of it (NamesKo.DOWN_DASH, DOWN_WAYS) is so: whoever does it in any tick of the warning and then stands, is not struck.
## "Through it" is told only of what is never struck by that; of the others a dash at them is struck in most ticks, which is why they have words of their own.

const B := preload("res://tests/test_boss.gd")
const S := preload("res://tests/test_boss2.gd")
const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const TICK: float = 1.0 / Config.NET_TICK_RATE
const STONE: Vector2i = Vector2i(16, 16)
const BOSS: Dictionary[StringName, int] = {&"bolt": BossSim.Attack.VOLLEY, &"burn": BossSim.Attack.BURN, &"scatter": BossSim.Attack.SCATTER}
## By what, how far he stands from who does it, or from the middle of its circle: where a dash at it is to hold, or is to fail.
const ROWS: Array[Array] = [[&"knife", 24.0], [&"burn", 16.0], [&"crossbow", 80.0], [&"root", 80.0], [&"flagellant", 60.0], [&"hound", 16.0], [&"hound", 40.0],
	[&"bolt", 64.0], [&"scatter", 20.0], [&"debris", 20.0], [&"roof", 16.0]]

var _warns: int = 0


func run() -> Array[String]:
	var through_fails: Dictionary[StringName, bool] = {}
	for row: Array in ROWS:
		var what: StringName = row[0]
		var far: float = row[1]
		var words: String = NamesKo.DOWN_WAYS.get(what, NamesKo.DOWN_DASH)
		check(_struck(what, far, -1, Vector2i.ZERO), "%s, %d px: who stands is struck" % [what, int(far)])
		var at_it: int = _unhurt(what, far, Vector2i.LEFT)
		if words == NamesKo.DOWN_DASH:
			check_eq(at_it, _warns, "%s, %d px, a dash through it: unhurt in every tick of its warning" % [what, int(far)])
			continue
		if at_it <= _warns / 2:
			through_fails[what] = true
		var way: Vector2i = Vector2i.RIGHT if words == NamesKo.DOWN_OUT else Vector2i.DOWN
		check_eq(_unhurt(what, far, way), _warns, "%s, %d px, a dash %s: unhurt in every tick of its warning" % [what, int(far), "out" if way.x > 0 else "aside"])
	for what: StringName in NamesKo.DOWN_WAYS:
		check(through_fails.has(what) and NamesKo.FELLED_BY.has(what) and not NamesKo.DOWN_HOW.has(what), "%s: a dash at it is struck somewhere, or it needs no words of its own" % what)
	for what: StringName in NamesKo.FELLED_BY:
		check(what in Player.NO_DASH_HELPS or NamesKo.DOWN_HOW.has(what) or ROWS.any(func(r: Array) -> bool: return r[0] == what), "%s: what is told of it is counted here" % what)
	return failures


func _unhurt(what: StringName, far: float, way: Vector2i) -> int:
	var n: int = 0
	for at: int in _warns:
		n += int(not _struck(what, far, at, way))
	return n


## Whether `what` strikes him, `far` px to the right of it, who dashes `way` at tick `at` of its warning.
func _struck(what: StringName, far: float, at: int, way: Vector2i) -> bool:
	var stones: Array[Vector2i] = []
	if what == &"debris":
		stones.append(STONE)
	var a: Arena
	var p: Player = Player.new()
	p.local_input = false
	if BOSS.has(what) or what == &"debris":
		a = S.saint_on() if what == &"scatter" else B.fight_on(B.open_dungeon(), B.test_room(stones))
		p.setup(a.data, "paladin", B.near_home(a, Vector2(far if what == &"bolt" else 60.0, 0)))
		a.boss.wake([p] as Array[Player])
	else:
		a = K.kind_arena(C.open_world(Vector2i(60, 40)))
		p.setup(a.data, "paladin", C.feet(Vector2i(30, 20)))
	add_node(p)
	var foe: HereticSim = null
	if BOSS.has(what):
		a.boss.rng.seed = 7
		a.boss.begin_attack(BOSS[what], p, [p] as Array[Player])
		_warns = BossSim.attack_int(BOSS[what], "telegraph")
	elif what == &"debris":
		_warns = roundi(Config.BOSS_PILLARS["telegraph_ticks"])
		a.boss.pillars[0].falling = _warns
		p.sim_position = a.boss.pillars[0].centre() + Vector2(far, 0)
	elif what == &"roof":
		_warns = Config.ROOF_WARN_TICKS
		a.roof = LooseRoof.new()
		a.roof.places = [STONE]
		p.sim_position = LooseRoof.middle(STONE) + Vector2(far, 0)
		a.shake(p.sim_position, 24.0, 0)
	else:
		foe = a.spawn_heretic(p.sim_position - Vector2(far, 0), what)
		foe.target_id = p.get_instance_id()
		a._start_attack(foe, p.sim_position - foe.pos)
		_warns = foe.telegraph()
	var placed: bool = not what in [&"burn", &"scatter"]
	for t: int in _warns + 70:
		if a.boss != null:
			a.boss.sim.recover = 9999
			if not placed and not a.boss.circles.is_empty():
				placed = true
				p.sim_position = a.boss.circles[0].pos + Vector2(far, 0)
			elif placed and what == &"scatter" and a.boss.circles.all(func(c: BossFight.Circle) -> bool: return c.erupted):
				break  # the pools it leaves are another matter
		elif foe != null and foe.state != HereticSim.State.ATTACK:
			foe.cooldown = 9999
		p.begin_tick()
		p.tick_controls(way if t == at else Vector2i.ZERO, p.sim_position + Vector2.LEFT * 40.0, true, false, false, TICK, t == at)
		a.step([p] as Array[Player])
		if p.vitals.hp < Config.PLAYER_HP_MAX:
			break
	var hurt: bool = p.vitals.hp < Config.PLAYER_HP_MAX
	p.get_parent().remove_child(p)
	p.free()
	return hurt
