extends "res://tests/base_test.gd"
## From where a blow on a player is told to come (Player.take_hit's `from`: the picture's alone, Feel.player_hp), of everything that strikes one: whoever stands
## there, the way a charge or a bolt came; not what burns or falls where he is.

const C := preload("res://tests/test_combat.gd")
const Kinds := preload("res://tests/test_kinds.gd")
const Boss := preload("res://tests/test_boss.gd")
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


## A player who keeps what he is told: [the side it came from, how much].
class Told:
	extends Player
	var said: Array[Array] = []

	func take_hit(amount: int, armored: bool = false, pool: bool = false, how: Element.Hit = Element.Hit.NONE, from: Vector2 = Vector2.INF) -> int:
		var ev: int = super(amount, armored, pool, how, from)
		if ev & PlayerSim.HURT:
			said.append([Feel.side_of(from, sim_position), amount])
		return ev


var _all: Array[Told] = []


func run() -> Array[String]:
	_check_heretics()
	_check_ground()
	_check_leaders()
	_check_felled()
	_check_worst()
	_check_missed_the_dash()
	for p: Told in _all:
		p.free()
	return failures


func _told(d: WorldData, at: Vector2) -> Told:
	var p: Told = Told.new()
	p.setup(d, "paladin", at)
	_all.append(p)
	return p


## Steps till he is struck; the side, or (9, 9): never.
func _side(a: Arena, p: Told, most: int = 400) -> Vector2i:
	for t: int in most:
		p.begin_tick()
		p.step_frame(NetProtocol.InputFrame.new(), C.TICK)
		a.step([p] as Array[Player])
		if not p.said.is_empty():
			return p.said[0][0]
	return Vector2i(9, 9)


func _check_heretics() -> void:
	for kind: StringName in [HereticSim.KNIFE, HereticSim.FLAGELLANT, HereticSim.HOUND, HereticSim.CROSSBOW, HereticSim.BLOATED, HereticSim.ROOT]:
		for side: Vector2i in SIDES:
			var d: WorldData = C.open_world(Vector2i(40, 30))
			var a: Arena = Kinds.kind_arena(d)
			var p: Told = _told(d, C.feet(Vector2i(20, 15)))
			var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(side) * (22.0 if kind in [HereticSim.KNIFE, HereticSim.BLOATED] else 60.0), kind)
			var got: Vector2i = _side(a, p)
			var truly: Vector2i = side
			if kind == HereticSim.HOUND:  # it comes round him before it leaps
				truly = Feel.side_of(p.sim_position - h.attack_dir * Config.TILE, p.sim_position)
			check_eq(got, truly, "a %s from %s" % [kind, side])


func _check_ground() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 30))
	for pool: bool in [false, true]:
		var a: Arena = Kinds.kind_arena(d)
		var p: Told = _told(d, C.feet(Vector2i(20, 15)))
		a._lay_fire(p.sim_position + Vector2(8, 0), 4)
		if pool:
			a.pools.append(a.fires.pop_back())
		check_eq(_side(a, p, 200), Vector2i.ZERO, "a %s he stands in: from no side" % ("pool" if pool else "fire"))


func _check_leaders() -> void:
	for attack: int in [BossSim.Attack.CLEAVE, BossSim.Attack.SLAM, BossSim.Attack.VOLLEY, BossSim.Attack.BURN]:
		for side: Vector2i in SIDES:
			var d: WorldData = Boss.open_dungeon()
			var a: Arena = Boss.fight_on(d, Boss.test_room())
			var p: Told = _told(d, Boss.near_home(a, Vector2(-side) * 28.0))
			a.boss.wake([p] as Array[Player])
			a.boss.begin_attack(attack, p, [p] as Array[Player])
			check_eq(_side(a, p, 200), Vector2i.ZERO if attack == BossSim.Attack.BURN else side, "%s from %s" % [BossSim.ATTACK_NAMES[attack], side])


## Who fell to what a dash goes through, and had not dashed lately, is told so; who knows of it is not, nor who burned.
func _check_missed_the_dash() -> void:
	for row: Array in [[HereticSim.KNIFE, -1, true, "never dashed"], [HereticSim.KNIFE, Player.DASH_KNOWN_TICKS + 40, true, "long ago"], [HereticSim.KNIFE, 60, false, "a second ago"],
			[&"fire_hits", -1, false, "in a fire"]] as Array[Array]:
		var a: Arena = Kinds.kind_arena(C.open_world(Vector2i(40, 30)))
		var p: Told = _told(a.data, C.feet(Vector2i(20, 15)))
		var before: int = row[1]
		if before >= 0:
			p.begin_tick()
			p.step_frame(C.frame(Vector2i.ZERO, true), C.TICK)
			check(p.vitals.dashing(), "he dashes")
			for t: int in before:
				p.begin_tick()
				p.step_frame(NetProtocol.InputFrame.new(), C.TICK)
		p.vitals.hp = 1
		if row[0] == &"fire_hits":
			a._lay_fire(p.sim_position, 4)
		else:
			a.spawn_heretic(p.sim_position + Vector2(22.0, 0), HereticSim.KNIFE)
		_felled(a, p)
		check_eq(p.missed_the_dash(), row[2], "%s" % row[3])
		for t: int in Player.DASH_KNOWN_TICKS:
			p.begin_tick()
		check_eq(p.missed_the_dash(), row[2], "%s: nor does it change as he lies there" % row[3])
	var q: Told = _told(C.open_world(Vector2i(40, 30)), C.feet(Vector2i(20, 15)))
	q.felled_by = &""
	check(not q.missed_the_dash(), "nobody knows by what: nothing is said of it")


## What put him down (Player.felled_by), by everything that can; each has its word and the line fits over the down bars.
func _check_felled() -> void:
	var seen: Array[StringName] = []
	for kind: StringName in [HereticSim.KNIFE, HereticSim.FLAGELLANT, HereticSim.HOUND, HereticSim.CROSSBOW, HereticSim.BLOATED, HereticSim.ROOT, &"fire_hits", &"pool_hits"]:
		var d: WorldData = C.open_world(Vector2i(40, 30))
		var a: Arena = Kinds.kind_arena(d)
		var p: Told = _told(d, C.feet(Vector2i(20, 15)))
		if kind in [&"fire_hits", &"pool_hits"]:
			a._lay_fire(p.sim_position, 4)
			if kind == &"pool_hits":
				a.pools.append(a.fires.pop_back())
		else:
			a.spawn_heretic(p.sim_position + Vector2(22.0 if kind in [HereticSim.KNIFE, HereticSim.BLOATED] else 60.0, 0), kind)
		seen.append(_felled(a, p))
		check_eq(seen[-1], &"burst_hits" if kind == HereticSim.BLOATED else kind, "put down by a %s" % kind)
	for attack: int in [BossSim.Attack.CLEAVE, BossSim.Attack.SLAM, BossSim.Attack.VOLLEY, BossSim.Attack.BURN]:
		var a: Arena = Boss.fight_on(Boss.open_dungeon(), Boss.test_room())
		var p: Told = _told(a.data, Boss.near_home(a, Vector2(-28, 0)))
		a.boss.wake([p] as Array[Player])
		a.boss.begin_attack(attack, p, [p] as Array[Player])
		seen.append(_felled(a, p))
		check_eq(String(seen[-1]), {BossSim.Attack.CLEAVE: "cleave", BossSim.Attack.SLAM: "slam", BossSim.Attack.VOLLEY: "bolt", BossSim.Attack.BURN: "burn"}[attack],
			"put down by the leader's %s" % BossSim.ATTACK_NAMES[attack])
	for what: StringName in seen:
		check(NamesKo.FELLED_BY.has(what), "a word for %s" % what)
	var room: int = Config.VIEW_SIZE.x - 2 * Hud.bars_end()  # clear of the bars, and as far on the other side
	for what: StringName in NamesKo.FELLED_BY:
		var line: String = NamesKo.down(what, 30)
		check(line.ends_with(NamesKo.DOWN % 30) and UiText.width(line) + 2 * Hud.NOTE_PAD <= room, "'%s' has the room (%d of %d px)" % [line, UiText.width(line), room])
	check_eq(NamesKo.down(&"", 30), NamesKo.DOWN % 30, "not known: as it was")
	# A guest is told by its number.
	for what: StringName in NamesKo.FELLED_BY:
		check_eq(SessionHost.felled_name(SessionHost.FELLED_WHYS.find(what)), what, "%s has a number" % what)
	check_eq(SessionHost.FELLED_WHYS.size(), NamesKo.FELLED_BY.size(), "and no more than those")
	check(SessionHost.felled_name(SessionHost.FELLED_WHYS.size()).is_empty() and SessionHost.felled_name(NetProtocol.NOTE_NOWHERE).is_empty(), "a later build's: not known")
	# Not the last scratch: what took the most in the last Player.FELLED_TICKS. The last blow of two that took as much.
	for c: Array in [[60, 10, &"knife"], [60, Player.FELLED_TICKS + 20, &"pool_hits"], [4, 10, &"pool_hits"]]:
		var most: int = c[0]
		var gap: int = c[1]
		var by: StringName = c[2]
		var p: Told = _told(C.open_world(Vector2i(40, 30)), C.feet(Vector2i(20, 15)))
		p.struck_by(&"knife", p.take_hit(most))
		for t: int in gap:
			p.begin_tick()
		p.vitals.hp = 1
		p.vitals.invuln_ticks = 0
		p.struck_by(&"pool_hits", p.take_hit(4, false, true))
		check(p.vitals.life == Vitals.Life.DOWN, "setup: down")
		check_eq(p.felled_by, by, "a knife's %d, %d ticks later a pool's 4" % [most, gap])


## What took the most in the whole fight with a boss (Player.worst), where that is not what put him down: more than half of it, in three blows or more.
func _check_worst() -> void:
	var slam: Array = [&"slam", 19]
	var beam: Array = [&"cross", 16]
	for c: Array in [[[slam, slam, slam, beam], &"slam", 3, "a beam put him down, the slam took the most"],
			[[slam, slam, beam], &"", 0, "two are not many"],
			[[slam, slam, slam, beam, beam, beam, beam], &"", 0, "nothing took more than half"],
			[[beam, slam, slam, slam], &"", 0, "it is what put him down: he has read it"]] as Array[Array]:
		var blows: Array = c[0]
		var p: Told = _told(C.open_world(Vector2i(40, 30)), C.feet(Vector2i(20, 15)))
		var fight: FightRecord = FightRecord.new()
		_blows_of(p, fight, blows)
		check(p.vitals.life == Vitals.Life.DOWN, "setup: down")
		check_eq(p.worst, c[1], "%s" % c[3])
		if not p.worst.is_empty():
			check_eq(p.worst_blows, c[2], "and how often")
	# Another fight, or none: the blows before it are not its own.
	var q: Told = _told(C.open_world(Vector2i(40, 30)), C.feet(Vector2i(20, 15)))
	var first: FightRecord = FightRecord.new()
	_blows_of(q, first, [slam, slam, slam], false)
	_blows_of(q, FightRecord.new(), [slam, beam])
	check_eq(q.worst, &"", "it woke anew: counted from there")
	q.vitals = Vitals.new()
	_blows_of(q, first, [slam, slam, slam], false)
	for t: int in Player.FELLED_TICKS:
		q.begin_tick()
	_blows_of(q, null, [beam])
	check_eq(q.felled_by, &"cross", "setup: by the beam")
	check_eq(q.worst, &"", "put down after it, by something else: nothing of the fight")
	# The saint's own: three slams, each after the last has been forgotten as what puts him down, then a beam.
	var a: Arena = preload("res://tests/test_boss2.gd").saint_on()
	var r: Told = _told(a.data, Boss.near_home(a, Vector2(-28, 0)))
	a.boss.wake([r] as Array[Player])
	a.boss.sim.adds_called = true
	for n: int in 3:
		_hit_by(a, r, BossSim.Attack.SLAM)
		for t: int in Player.FELLED_TICKS:
			r.begin_tick()
	r.vitals.hp = 1
	_hit_by(a, r, BossSim.Attack.CROSS)
	check_eq([r.vitals.life, r.felled_by, r.worst, r.worst_blows], [Vitals.Life.DOWN, &"cross", &"slam", 3], "the saint's beam put him down, its slam took the most")


## `blows` ([what, how much]) land one after the other in `fight`, each after Player.FELLED_TICKS; `last`: the last one puts him down.
func _blows_of(p: Told, fight: FightRecord, blows: Array, last: bool = true) -> void:
	for i: int in blows.size():
		for t: int in Player.FELLED_TICKS + 1 if i > 0 else 1:
			p.begin_tick()
			if fight != null:
				p.fights(fight)
		var what: StringName = blows[i][0]
		var most: int = blows[i][1]
		p.vitals.hp = 1 if last and i == blows.size() - 1 else Config.PLAYER_HP_MAX
		p.vitals.invuln_ticks = 0
		p.struck_by(what, p.take_hit(most))


## The boss of `a` strikes `p`, who stands still, with `attack`, once.
func _hit_by(a: Arena, p: Told, attack: int) -> void:
	p.teleport(Boss.near_home(a, Vector2(-28, 0)))
	a.boss.sim.crosses = 0
	a.boss.begin_attack(attack, p, [p] as Array[Player])
	var was: int = p.blows_taken
	for t: int in BossSim.attack_int(attack, "telegraph") + 2:
		p.begin_tick()
		p.step_frame(NetProtocol.InputFrame.new(), C.TICK)
		a.step([p] as Array[Player])
		if p.blows_taken > was:
			return
	check(false, "setup: struck by %s" % BossSim.ATTACK_NAMES[attack])


## Steps till he is down with 1 HP left at most; what put him down.
func _felled(a: Arena, p: Told, most: int = 400) -> StringName:
	p.vitals.hp = 1
	for t: int in most:
		p.begin_tick()
		p.step_frame(NetProtocol.InputFrame.new(), C.TICK)
		a.step([p] as Array[Player])
		if p.vitals.life == Vitals.Life.DOWN:
			return p.felled_by
	return &"never"
