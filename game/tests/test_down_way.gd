extends "res://tests/base_test.gd"
## What who fell without a dash is told of it (NamesKo.DOWN_DASH, DOWN_WAYS) is so: whoever does it in any tick of the warning and then stands, is not struck.
## "Through it" is told only of what is never struck by that; of the others a dash at them is struck in most ticks, which is why they have words of their own.

const B := preload("res://tests/test_boss.gd")
const S := preload("res://tests/test_boss2.gd")
const Third := preload("res://tests/test_boss3.gd")
const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const TICK: float = 1.0 / Config.NET_TICK_RATE
const STONE: Vector2i = Vector2i(16, 16)
const BOSS: Dictionary[StringName, int] = {&"bolt": BossSim.Attack.VOLLEY, &"burn": BossSim.Attack.BURN, &"scatter": BossSim.Attack.SCATTER,
	&"embers": BossSim.Attack.EMBERS}
## By what, how far he stands from who does it, or from the middle of its circle: where a dash at it is to hold, or is to fail.
const ROWS: Array[Array] = [[&"knife", 24.0], [&"burn", 16.0], [&"crossbow", 80.0], [&"root", 80.0], [&"flagellant", 60.0], [&"hound", 16.0], [&"hound", 40.0],
	[&"bolt", 64.0], [&"scatter", 20.0], [&"embers", 20.0], [&"debris", 20.0], [&"roof", 16.0], [&"horned", 18.0], [&"shadow", 60.0]]

var _warns: int = 0
var _sorely: bool = false  # the horned one's heavy blow, an elite scorcher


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
	_check_burst()
	_check_third()
	for what: StringName in NamesKo.DOWN_WAYS:
		check(through_fails.has(what) and NamesKo.FELLED_BY.has(what) and not NamesKo.DOWN_HOW.has(what), "%s: a dash at it is struck somewhere, or it needs no words of its own" % what)
	for what: StringName in NamesKo.FELLED_BY:
		check(what in Player.NO_DASH_HELPS or NamesKo.DOWN_HOW.has(what) or ROWS.any(func(r: Array) -> bool: return r[0] == what), "%s: what is told of it is counted here" % what)
	return failures


## A body that swells (NamesKo.DOWN_HOW): he walks out of its circle when he sets out in the first half of it, from its very middle too. One he struck down himself is
## gone before his swing lets him walk; a dash out is in time then, as it is at any time.
func _check_burst() -> void:
	var all: int = roundi(HereticSim.kind_num(HereticSim.BLOATED, "telegraph"))
	var dead: int = roundi(HereticSim.kind_num(HereticSim.BLOATED, "death_swell"))
	for far: float in [2.0, 14.0, 24.0] as Array[float]:
		check(_burst(far, 0, false, -1), "it swells %d px from him: who stands is struck" % int(far))
		check(not _burst(far, 0, false, 0) and not _burst(far, 0, false, all / 2 - 1), "%d px: out on foot, from half of its warning on" % int(far))
		check_eq(_dashes_out(far, 0, all), all, "%d px: out by a dash in every tick of it" % int(far))
		check(_burst(far, dead, false, 0), "%d px, struck down by his sword: the walk keys down all the while, and he is struck" % int(far))
		check_eq(_dashes_out(far, dead, dead - 1), dead - 1, "%d px: out by a dash, in the middle of the swing" % int(far))


## The horned one's heavy blow is passed as its other is (ROWS), and ends up behind it; out of the scorcher's line (NamesKo.DOWN_HOW) a dash aside is in time, out of
## an elite's two one between them, while one along the line is struck.
func _check_third() -> void:
	_sorely = true
	check(_struck(&"horned", 18.0, -1, Vector2i.ZERO), "the heavy blow: who stands is struck")
	check_eq(_unhurt(&"horned", 18.0, Vector2i.LEFT), _warns, "the heavy blow, a dash through it: unhurt in every tick of its warning")
	check_eq(_unhurt(&"scorcher", 72.0, Vector2i(1, 1)), _warns, "an elite's two lines, a dash between them: unhurt in every tick")
	_sorely = false
	check(_struck(&"scorcher", 72.0, -1, Vector2i.ZERO) and _struck(&"scorcher", 72.0, 40, Vector2i.RIGHT), "the line: who stands is struck, and who dashes along it")
	check_eq(_unhurt(&"scorcher", 72.0, Vector2i.DOWN), _warns, "the line, a dash aside: unhurt in every tick")


func _dashes_out(far: float, dead: int, ticks: int) -> int:
	var n: int = 0
	for at: int in ticks:
		n += int(not _burst(far, dead, true, at))
	return n


## Whether the burst strikes a paladin `far` px to the right of it who goes right from tick `at` of its warning on (-1: he stands), on foot or by a dash. `dead`: so long
## is the warning of one that his own blow has just struck down.
func _burst(far: float, dead: int, dash: bool, at: int) -> bool:
	var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 40)))
	var p: Player = Player.new()
	p.local_input = false
	p.setup(a.data, "paladin", C.feet(Vector2i(30, 20)))
	p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
	p.inventory.select(0)
	add_node(p)
	var h: HereticSim = a.spawn_heretic(p.sim_position - Vector2(far, 0), HereticSim.BLOATED)
	h.stun_ticks = 99 if dead > 0 else 0
	var from: int = -1
	for t: int in 120:
		if from < 0 and (h.burst_in > 0 if dead > 0 else h.state == HereticSim.State.ATTACK):
			from = t
		var on: int = t - from if from >= 0 else -1
		p.begin_tick()
		p.tick_controls(Vector2i.RIGHT if at >= 0 and on >= at else Vector2i.ZERO, h.pos, true, dead > 0 and t == 0, false, TICK, dash and at >= 0 and on == at)
		a.step([p] as Array[Player])
		if dead > 0 and from < 0 and p.action_tick == Combat.impact_tick(&"sword"):
			a.hit_heretic(h, h.hp, p.get_instance_id())
	check(from >= 0 and K.stat(a, "bodies_burst") == 1, "it burst")
	var hurt: bool = p.vitals.hp < Config.PLAYER_HP_MAX
	p.queue_free()
	return hurt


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
		a = S.saint_on() if what == &"scatter" else Third.demon_on() if what == &"embers" else B.fight_on(B.open_dungeon(), B.test_room(stones))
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
		foe = a.spawn_heretic(p.sim_position - Vector2(far, 0), what, _sorely and what == &"scorcher")
		foe.target_id = p.get_instance_id()
		a._start_attack(foe, p.sim_position - foe.pos)
		if what == &"horned":
			a._raise_slam(foe, _sorely)
		elif what == &"shadow":
			a._goes_behind(foe, p, a.behind_of(foe, p))
		elif what == &"scorcher":
			foe.attack_at = p.sim_position
		_warns = foe.telegraph()
	var placed: bool = not what in [&"burn", &"scatter", &"embers"]
	for t: int in _warns + 70:
		if a.boss != null:
			a.boss.sim.recover = 9999
			if not placed and not a.boss.circles.is_empty():
				placed = true
				p.sim_position = a.boss.circles[0].pos + Vector2(far, 0)
			elif placed and what in [&"scatter", &"embers"] and a.boss.circles.all(func(c: BossFight.Circle) -> bool: return c.erupted):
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
