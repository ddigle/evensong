extends "res://tests/base_test.gd"
## docs/design/combat.md "아슬아슬하게 비키기": a blow that passes somebody in the ticks of their dash gives stamina back, once a dash and less
## than the dash cost, and who struck at arm's length reels. A dash that is over, standing out of reach, and the moment after a hit are not it.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const P := preload("res://tests/test_pillars.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_knife()
	_check_window()
	_check_others()
	_check_charges()
	_check_leader()
	_check_sound()
	_check_told()
	for n: Node in _nodes:
		n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "archer", at)
	_nodes.append(p)
	return p


## `p` starts a dash and is `n` ticks into it.
static func _dash(p: Player, n: int) -> void:
	for i: int in n:
		p.tick_controls(Vector2i(1, 0) if i == 0 else Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, false, 1.0 / 60.0, i == 0, false, false, -1)


## A knife heretic whose blow lands on the arena's next step, beside `p` wherever they are by then.
static func _about_to_cut(a: Arena, p: Player) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-12, 0))
	h.state = HereticSim.State.ATTACK
	h.state_ticks = Config.HERETIC_TELEGRAPH_TICKS - 1
	h.attack_dir = Vector2.RIGHT
	h.has_target = true
	h.target_id = p.get_instance_id()
	return h


func _check_knife() -> void:
	var rests: int = (Config.DASH_TICKS + Config.DASH_COOLDOWN_TICKS - Config.STAMINA_REGEN_DELAY_TICKS) / Config.STAMINA_REGEN_TICKS  # what comes back by the next dash
	var least: int = Config.DASH_STAMINA
	for id: StringName in Config.DASH_ARMOR:
		least = mini(least, Config.DASH_ARMOR[id])
	check(rests > 0 and Config.NEAR_MISS_STAMINA + rests < least, "it gives back less than the dash cost, even the lightest and with the rest between: no dashing for ever (%d + %d < %d)" % [
		Config.NEAR_MISS_STAMINA, rests, least])
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(10, 10)))
	var party: Array[Player] = [p]
	_dash(p, 3)
	check(p.vitals.dashing() and p.vitals.stamina == Config.STAMINA_MAX - Config.DASH_STAMINA, "in a dash")
	var h: HereticSim = _about_to_cut(a, p)
	var other: HereticSim = _about_to_cut(a, p)
	var stars: int = _dazes(a).size()
	a.step(party)
	var dazes: Array[Arena.Burst] = _dazes(a)
	var reeling: HereticSim = h if h.stun_ticks > 0 else other
	check(stars == 0 and dazes.size() == 1 and dazes[0].pos == reeling.pos and dazes[0].owner_id == p.get_instance_id(),
		"one burst of stars, on the one who reels, by the one who dashed")
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "the blow passes")
	check_eq(p.vitals.stamina, Config.STAMINA_MAX - Config.DASH_STAMINA + Config.NEAR_MISS_STAMINA, "stamina comes back once, though two struck")
	check_eq(K.stat(a, "near_misses"), 1, "one near miss a dash")
	check(maxi(h.stun_ticks, other.stun_ticks) >= Config.NEAR_MISS_STUN_TICKS - 1 and mini(h.stun_ticks, other.stun_ticks) == 0, "the first who struck reels")
	check(h.hp == h.max_hp(), "and is not hurt")
	# The next dash counts again.
	a.heretics.clear()
	for i: int in Config.DASH_TICKS + Config.DASH_COOLDOWN_TICKS:
		p.tick_controls(Vector2i.ZERO, p.sim_position, true, false, false, 1.0 / 60.0, false, false, false, -1)
	_dash(p, 2)
	_about_to_cut(a, p)
	a.step(party)
	check_eq(K.stat(a, "near_misses"), 2, "a new dash, a new one")


static func _dazes(a: Arena) -> Array[Arena.Burst]:
	return a.bursts.filter(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.DAZE)


## Every tick of the dash counts, none before or after it.
func _check_window() -> void:
	var counted: PackedInt32Array = []
	for n: int in Config.DASH_TICKS + 3:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var p: Player = _player(d, C.feet(Vector2i(10, 10)))
		_dash(p, n)
		_about_to_cut(a, p)
		a.step([p] as Array[Player])
		if K.stat(a, "near_misses") > 0:
			counted.append(n)
		else:
			check(p.vitals.hp < Config.PLAYER_HP_MAX, "outside the dash it lands (tick %d)" % n)
	check(counted.size() in [Config.DASH_TICKS - 1, Config.DASH_TICKS] and counted[0] == 1 and counted[-1] == counted.size(),
		"the window is the dash's own ticks: %s" % [counted])
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = K.kind_arena(d2)
	var hurt: Player = _player(d2, C.feet(Vector2i(10, 10)))
	hurt.vitals.invuln_ticks = 20
	_about_to_cut(a2, hurt)
	a2.step([hurt] as Array[Player])
	check(hurt.vitals.hp == Config.PLAYER_HP_MAX and K.stat(a2, "near_misses") == 0, "the moment after a hit is no near miss")
	var far: Player = _player(d2, C.feet(Vector2i(30, 10)))
	_dash(far, 3)
	a2.heretics.clear()
	var h: HereticSim = _about_to_cut(a2, far)
	h.pos.x -= 60.0
	a2.step([far] as Array[Player])
	check_eq(K.stat(a2, "near_misses"), 0, "nor a dash out of its reach")


## A bolt gives stamina and nobody reels; burning ground gives nothing.
func _check_others() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(10, 10)))
	_dash(p, 3)
	var left: int = p.vitals.stamina
	var b: BossFight.Bolt = BossFight.Bolt.new()
	b.id = 1
	b.origin = Combat.body_point(p.sim_position) - Vector2(6, 0)
	b.pos = b.origin
	b.dir = Vector2.RIGHT
	b.speed = 200.0
	b.left = 30
	b.damage = 5
	a.bolts.append(b)
	a.step([p] as Array[Player])
	check(p.vitals.hp == Config.PLAYER_HP_MAX and p.vitals.stamina == left + Config.NEAR_MISS_STAMINA, "a bolt dashed through")
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = K.kind_arena(d2)
	var q: Player = _player(d2, C.feet(Vector2i(10, 10)))
	_dash(q, 3)
	left = q.vitals.stamina
	var fire: Arena.Fire = Arena.Fire.new()
	fire.pos = q.sim_position
	fire.radius = 20.0
	fire.damage = 5
	a2._burn(fire, [q] as Array[Player])
	check(q.vitals.hp == Config.PLAYER_HP_MAX and q.vitals.stamina == left, "burning ground gives nothing")
	a2.near_miss(q)
	a2.near_miss(q)
	check_eq(q.vitals.stamina, left + Config.NEAR_MISS_STAMINA, "once")


## How near a charge is when they dash at it: under the hound's charge_range_px (46, it starts no farther off), and under a dash's 40 px and
## the 10 of hit_radius_px (the two meet before the dash is over).
const MEET_PX: float = 45.0


## Who runs at them and is dashed through gives stamina and does not reel (it is past them already).
func _check_charges() -> void:
	for kind: StringName in [HereticSim.HOUND, HereticSim.FLAGELLANT] as Array[StringName]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), kind)
		var p: Player = _player(d, h.pos + Vector2(70, 0))
		var party: Array[Player] = [p]
		for i: int in 300:
			if h.state == HereticSim.State.ATTACK and h.state_ticks >= h.telegraph() - 1 and h.pos.distance_to(p.sim_position) < MEET_PX:
				break
			a.step(party)
		check(h.state == HereticSim.State.ATTACK and p.vitals.hp == Config.PLAYER_HP_MAX, "%s: running at them (%s)" % [kind, h.describe()])
		var way: Vector2i = Vector2i((h.pos - p.sim_position).normalized().round())
		var back: int = 0
		var stunned: int = 0
		for i: int in Config.DASH_TICKS:
			p.tick_controls(way, h.pos, true, false, false, 1.0 / 60.0, i == 0, false, false, -1)
			var had: int = p.vitals.stamina
			a.step(party)
			back += p.vitals.stamina - had
			stunned = maxi(stunned, h.stun_ticks)
		check(p.vitals.hp == Config.PLAYER_HP_MAX and K.stat(a, "near_misses") == 1 and back == Config.NEAR_MISS_STAMINA,
			"%s: dashed through, stamina back once (%d; %s)" % [kind, back, a.stats])
		check(stunned == 0 and _dazes(a).is_empty(), "%s: it does not reel" % kind)


## A leader does not reel; his blow gives the stamina all the same.
func _check_leader() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	var p: Player = _player(d, a.boss.sim.pos + Vector2(-20, 0))
	a.boss.wake([p] as Array[Player])
	_dash(p, 3)
	var left: int = p.vitals.stamina
	check(not a.boss._hurt_player(p, 20, "slam") and not a.boss._hurt_player(p, 20, "cross"), "both pass")
	check(p.vitals.stamina == left + Config.NEAR_MISS_STAMINA and K.stat(a, "near_misses") == 1, "his blow counts once a dash")
	check_eq(a.boss.sim.stun_ticks, 0, "he does not reel")


## It is heard where it is seen: a guest on a map the host does not show makes no sound there.
func _check_sound() -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	sfx.clock_ms = 1000
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for seen: bool in [false, true] as Array[bool]:
		var map: Node2D = add_node(Node2D.new()) as Node2D
		map.visible = seen
		var p: Player = Player.new()
		p.setup(d, "archer", C.feet(Vector2i(10, 10)))
		map.add_child(p)
		_dash(p, 3)
		sfx.played.clear()
		check(p.near_miss(), "it counts on either map")
		check(sfx.played.has(&"near_miss") == seen, "heard only where it is seen (%s)" % seen)
		check(sfx._voices.any(func(v: Sfx.Voice) -> bool: return v.ev == &"near_miss" and v.world.global_position == p.sim_position) == seen,
			"and where they stand (%s)" % seen)


## What a client takes for the host's near miss: just the stamina one gives, in the dash's wait, and nothing else (Prediction.near_miss_event).
func _check_told() -> void:
	var mine: Vitals = Vitals.new()
	mine.stamina = 50
	mine.dash_ticks = 5
	mine.stamina_wait = Config.STAMINA_REGEN_DELAY_TICKS - 5
	for row: Array in [[Config.NEAR_MISS_STAMINA, 0, true], [1, 0, false], [Config.NEAR_MISS_STAMINA - 1, 0, false], [Config.NEAR_MISS_STAMINA + 1, 0, false], [0, 0, false], [-1, 0, false],
			[Config.NEAR_MISS_STAMINA, 1, false]]:
		var more: int = row[0]
		var ticks: int = row[1]
		var host: Vitals = mine.copy()
		host.stamina += more
		host.dash_ticks += ticks
		check_eq(Prediction.near_miss_event(mine, host), row[2], "%+d stamina, %+d ticks of the dash" % [more, ticks])
	mine.dash_ticks = 0
	mine.stamina_wait = 0
	var later: Vitals = mine.copy()
	later.stamina += Config.NEAR_MISS_STAMINA
	check(not Prediction.near_miss_event(mine, later), "past the wait it is the regeneration out of step")
