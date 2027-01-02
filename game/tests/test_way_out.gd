extends "res://tests/base_test.gd"
## docs/design/combat.md: a dash pressed without a direction (WayOut). Out of the slam, the beams, a body about to burst and the great circle of the
## saint's breath and the third dungeon's circles, in every tick of their warning; at all else as he looks; and with a direction held it is his.

const Boss := preload("res://tests/test_boss.gd")
const Saint := preload("res://tests/test_boss2.gd")
const Kinds := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const TICK: float = 1.0 / 60.0


func run() -> Array[String]:
	_check_gets_out()
	_check_as_he_looks()
	_check_ways()
	return failures


## Space alone, looking at it, struck at just before: never struck by it, whenever it is pressed and from wherever a dash at it would end in it.
func _check_gets_out() -> void:
	for c: Array in [[&"slam", 24.0], [&"slam", 80.0], [&"cross", 24.0], [&"cross", 100.0], [&"burst", 22.0], [&"burst", 60.0],
			[&"breath", Config.BREATH_GREAT_NEAR_PX], [&"breath", Config.BREATH_GREAT_FAR_PX], [&"breath", 80.0],
			[&"line", 50.0], [&"line", 90.0], [&"heavy", 20.0], [&"heavy", 48.0], [&"behind", 60.0]] as Array[Array]:
		var what: StringName = c[0]
		var far: float = c[1]
		var struck: PackedInt32Array = []
		var tele: int = HereticSim.kind_num(HereticSim.BLOATED, "telegraph") if what == &"burst" else Config.BREATH_RISE_TICKS if what == &"breath" \
			else _deep(what).telegraph() if DEEP.has(what) else BossSim.attack_int(_attack(what), "telegraph")
		for at: int in range(1 if DEEP.has(what) else 0, tele):  # theirs is on the ground from the tick after
			if _struck(what, far, at):
				struck.append(at)
		check(struck.is_empty(), "%s, from %d px: Space alone is never struck (struck when pressed at %s of %d)" % [what, far, struck, tele])


const DEEP: Dictionary[StringName, StringName] = {&"line": HereticSim.SCORCHER, &"heavy": HereticSim.HORNED, &"behind": HereticSim.SHADOW}


## One of the third dungeon's as it begins.
static func _deep(what: StringName) -> HereticSim:
	var h: HereticSim = HereticSim.new()
	h.kind = DEEP[what]
	h.attack_at = Vector2.ONE
	return h


static func _attack(what: StringName) -> int:
	return BossSim.Attack.SLAM if what == &"slam" else BossSim.Attack.CROSS


func _struck(what: StringName, far: float, at: int) -> bool:
	var a: Arena
	var p: Player = Player.new()
	p.local_input = false
	var foe: HereticSim = null
	var middle: Vector2 = Vector2.INF
	if what == &"breath":
		var d: WorldData = C.open_world(Vector2i(60, 40))
		a = Kinds.kind_arena(d)
		p.setup(d, "paladin", C.feet(Vector2i(30, 20)))
		middle = p.sim_position - Vector2(far, 0)
		_breathes(a, middle)
	elif what == &"burst":
		var d: WorldData = C.open_world(Vector2i(60, 40))
		a = Kinds.kind_arena(d)
		p.setup(d, "paladin", C.feet(Vector2i(30, 20)))
		foe = a.spawn_heretic(p.sim_position - Vector2(far, 0), HereticSim.BLOATED)
	elif DEEP.has(what):
		var d: WorldData = C.open_world(Vector2i(60, 40))
		a = Kinds.kind_arena(d)
		p.setup(d, "paladin", C.feet(Vector2i(30, 20)))
		foe = a.spawn_heretic(p.sim_position - Vector2(far, 0), DEEP[what])
		foe.attack_dir = Vector2.RIGHT
		foe.facing = RigData.Dir.EAST
		foe.attack_at = p.sim_position + Vector2(12, 0) if what == &"behind" else foe.pos + Vector2(foe.num("slam_ahead_px"), 0) if what == &"heavy" else p.sim_position
	else:
		a = Saint.saint_on()
		p.setup(a.data, "paladin", Boss.near_home(a, Vector2(far, 0)))
	p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
	p.inventory.select(0)
	p.arena_provider = func() -> Arena: return a
	add_node(p)
	var party: Array[Player] = [p]
	if foe != null:
		foe.state = HereticSim.State.ATTACK
		foe.state_ticks = 0
	elif a.boss != null:
		a.boss.wake(party)
		a.boss.begin_attack(_attack(what), p, party)
	var looks_at: Vector2 = foe.pos if foe != null else middle if middle != Vector2.INF else a.boss.sim.pos
	for t: int in maxi(60, Config.BREATH_RISE_TICKS + 10 if what == &"breath" else 0):
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, looks_at, true, t == maxi(at - 1, 0), false, TICK, t == at)
		a.step(party)
		if a.boss != null:
			a.boss.sim.recover = 9999
	var hurt: bool = p.vitals.hp < Config.PLAYER_HP_MAX
	p.get_parent().remove_child(p)
	p.free()
	return hurt


## The great circle of the saint's breath begins to come up round `at` (Breath.step).
static func _breathes(a: Arena, at: Vector2) -> void:
	a.add_pool(at, Config.BREATH_GREAT_PX, 0, Config.BREATH_INTERVAL_TICKS, Config.BREATH_GREAT_DAMAGE, false, Config.BREATH_RISE_TICKS)


## What a dash goes through is gone through, as it was; so is what is not about to go off; and a held direction is his own.
func _check_as_he_looks() -> void:
	for attack: int in [BossSim.Attack.CLEAVE, BossSim.Attack.VOLLEY, BossSim.Attack.BURN] as Array[int]:
		var a: Arena = Boss.fight_on(Boss.open_dungeon(), Boss.test_room())
		var p: Player = Player.new()
		p.setup(a.data, "paladin", Boss.near_home(a, Vector2(24, 0)))
		a.boss.wake([p] as Array[Player])
		a.boss.begin_attack(attack, p, [p] as Array[Player])
		check_eq(WayOut.of(a, p.sim_position, Vector2i.LEFT), Vector2i.LEFT, "the leader's %s: as he looks" % BossSim.ATTACK_NAMES[attack])
		p.free()
	for kind: StringName in [HereticSim.KNIFE, HereticSim.FLAGELLANT, HereticSim.HOUND, HereticSim.CROSSBOW, HereticSim.BLOATED] as Array[StringName]:
		var d: WorldData = C.open_world(Vector2i(60, 40))
		var a: Arena = Kinds.kind_arena(d)
		var feet: Vector2 = C.feet(Vector2i(30, 20))
		var h: HereticSim = a.spawn_heretic(feet - Vector2(22, 0), kind)
		if kind != HereticSim.BLOATED:  # that one only walks up yet
			h.state = HereticSim.State.ATTACK
			h.attack_dir = Vector2.RIGHT
		check_eq(WayOut.of(a, feet, Vector2i.LEFT), Vector2i.LEFT, "a %s: as he looks" % kind)
	check_eq(WayOut.of(null, Vector2.ZERO, Vector2i.DOWN), Vector2i.DOWN, "no fight here")
	var a: Arena = _slams()
	var p: Player = Player.new()
	p.local_input = false
	p.setup(a.data, "paladin", a.boss.sim.pos + Vector2(24, 0))
	p.arena_provider = func() -> Arena: return a
	add_node(p)
	for held: Vector2i in [Vector2i.LEFT, Vector2i.DOWN] as Array[Vector2i]:
		check_eq(p.make_frame(held, a.boss.sim.pos, true, false, false, true).dir, held, "a direction held: his own, even into it")
	check_eq(p.make_frame(Vector2i.ZERO, a.boss.sim.pos, true, false, false, true).dir, Vector2i.RIGHT, "none: out of it")
	check_eq(p.make_frame(Vector2i.ZERO, a.boss.sim.pos, true, false, false, false).dir, Vector2i.ZERO, "and no dash: he stands")
	p.vitals.stamina = 0.0
	check_eq(p.make_frame(Vector2i.ZERO, a.boss.sim.pos, true, false, false, true).dir, Vector2i.ZERO, "one that cannot start is no step aside")


func _slams() -> Arena:
	var a: Arena = Saint.saint_on()
	var p: Player = Player.new()
	p.setup(a.data, "paladin", Boss.near_home(a, Vector2(24, 0)))
	a.boss.wake([p] as Array[Player])
	a.boss.begin_attack(BossSim.Attack.SLAM, p, [p] as Array[Player])
	p.free()
	return a


## Which way out: not into a wall, not onto what burns, is foul or comes up; and as he looks where no way is out.
func _check_ways() -> void:
	var a: Arena = _slams()
	var feet: Vector2 = a.boss.sim.pos + Vector2(24, 0)
	check_eq(WayOut.of(a, feet, Vector2i.LEFT), Vector2i.RIGHT, "straight out")
	var pool: Arena.Fire = Arena.Fire.new()
	pool.pos = feet + Vector2(40, 0)
	pool.radius = 22.0
	a.pools.append(pool)
	var round_it: Vector2i = WayOut.of(a, feet, Vector2i.LEFT)
	check(round_it.x == 1 and round_it.y != 0, "a pool lies there: round it (%s)" % round_it)
	a.pools.clear()
	var c: BossFight.Circle = BossFight.Circle.new()
	c.pos = feet + Vector2(40, 0)
	c.radius = 22.0
	a.boss.circles.append(c)
	check(WayOut.of(a, feet, Vector2i.LEFT) == round_it, "nor to where the foulness falls next")
	a.boss.circles.clear()
	feet += Vector2(8, 0)  # nearer to it a dash along the wall ends still inside
	var wall: Vector2i = Aim.feet_cell(feet) + Vector2i(1, 0)
	for y: int in range(-4, 5):
		for x: int in 2:
			a.data.set_value(WorldData.Layer.WALL, wall + Vector2i(x, y), Walls.pack(Walls.KIND_BEDROCK, 0))
	var along: Vector2i = WayOut.of(a, feet, Vector2i.LEFT)
	var ends: Vector2 = feet
	for t: int in Config.DASH_TICKS:
		ends = Movement.step(a.data, ends, along, TICK, Config.DASH_SPEED)
	check(along.y != 0 and ends.distance_to(a.boss.sim.pos) > BossSim.attack_num(BossSim.Attack.SLAM, "radius_px"), "a wall beside him: past it, and out (%s)" % along)
	for x: int in range(-4, 1):
		for y: int in [-1, 1] as Array[int]:
			a.data.set_value(WorldData.Layer.WALL, wall + Vector2i(x, y), Walls.pack(Walls.KIND_BEDROCK, 0))
	check_eq(WayOut.of(a, feet, Vector2i.LEFT), Vector2i.LEFT, "no way out at all: as he looks")
	# The four beams, x and +: between two of them.
	for plus: bool in [true, false]:
		var b: Arena = Saint.saint_on()
		b.boss.beams = b.boss.cross_beams(Combat.body_point(b.boss.sim.pos), plus)
		var on: Vector2 = b.boss.sim.pos + (Vector2.RIGHT if plus else Vector2(1, 1).normalized()) * 30.0
		var way: Vector2i = WayOut.of(b, on, Vector2i.LEFT if plus else Vector2i(-1, -1))
		check(way != (Vector2i.LEFT if plus else Vector2i(-1, -1)) and absf(Vector2(way).cross(on - b.boss.sim.pos)) > 1.0, "%s: off the line (%s)" % ["+" if plus else "x", way])
	_check_burning()
	# The small circles of the breath leave their pool there, and are left on foot: as he looks. So is the great one from so near its middle that no dash ends out of it.
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var calm: Arena = Kinds.kind_arena(d)
	var here: Vector2 = C.feet(Vector2i(30, 20))
	calm.add_pool(here - Vector2(8, 0), Config.BREATH_POOL_PX, Config.BREATH_LIES_TICKS, Config.BREATH_INTERVAL_TICKS, Config.BREATH_DAMAGE, false, Config.BREATH_RISE_TICKS)
	check_eq(WayOut.of(calm, here, Vector2i.LEFT), Vector2i.LEFT, "a small one: as he looks")
	calm.pools.clear()
	_breathes(calm, here - Vector2(4, 0))
	check_eq(WayOut.of(calm, here, Vector2i.LEFT), Vector2i.LEFT, "in the middle of a great one: as he looks")
	# Killed, its body swells: the same.
	var k: Arena = Kinds.kind_arena(d)
	var h: HereticSim = k.spawn_heretic(C.feet(Vector2i(30, 20)), HereticSim.BLOATED)
	h.hp = 1
	k.hit_heretic(h, 5, 0)
	check(not h.alive() and h.burst_in > 0, "setup: killed, about to burst")
	k.step([] as Array[Player])
	check_eq(WayOut.of(k, h.pos + Vector2(0, 20), Vector2i.UP), Vector2i.DOWN, "from a body about to burst")


## Out of a beam the way he looks would do, but the floor burns there (of 200 tries 145 to 175 ended so among the third boss's fires): another way out, if one is dry.
func _check_burning() -> void:
	var a: Arena = Saint.saint_on()
	var at: Vector2 = a.boss.sim.pos
	a.boss.beams = a.boss.cross_beams(Combat.body_point(at), true)
	var on: Vector2 = at + Vector2(60, 0)
	var beside: Vector2 = on + Vector2(0, -24)
	check_eq(WayOut.of(a, on, Vector2i.UP), Vector2i.UP, "off the beam: as he looks")
	var fire: Arena.Fire = Arena.Fire.new()
	fire.radius = 22.0
	fire.pos = on + Vector2(0, -44)
	a.fires.append(fire)
	var way: Vector2i = WayOut.of(a, on, Vector2i.UP)
	var ends: Vector2 = on + Vector2(way).normalized() * Config.DASH_SPEED * Config.DASH_TICKS * TICK
	check(way.y != 0 and ends.distance_to(fire.pos) > fire.radius, "it burns there: off the beam another way (%s)" % way)
	check_eq(WayOut.of(a, beside, Vector2i.UP), Vector2i.UP, "but who stands in no beam goes as he looks, into the fire too")
	fire.pos = on
	fire.radius = 60.0
	check_eq(WayOut.of(a, on, Vector2i.UP), Vector2i.UP, "it burns all about: as he looks, for that is off the beam")
	var s: Arena = _slams()
	var feet: Vector2 = s.boss.sim.pos + Vector2(24, 0)
	fire.pos = feet
	s.fires.append(fire)
	check_eq(WayOut.of(s, feet, Vector2i.LEFT), Vector2i.RIGHT, "it burns all about, and the way he looks ends in the slam: out of that")
