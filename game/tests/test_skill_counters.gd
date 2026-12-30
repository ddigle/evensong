extends "res://tests/base_test.gd"
## 2-3 R73 (● gameplay-design §8): each class's answer to one heretic kind, offline (Arena.kinds_on). The paladin's taunt pulls the ones
## that keep their distance, the archer's piercing arrow breaks a priest's shield, the cleric's holy burst puts out burning ground, the
## miner's rockfall gives a charging flagellant a wall's stun, the herbalist's poison keeps the priest's heal and shield off.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_taunt_pull()
	_check_pierce_shield()
	_check_holy_douse()
	_check_rocks_daze()
	_check_poison_priest()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


## Paladin → crossbow: with the kinds the taunt reaches pull_radius_px, and a taunted crossbow or priest walks up instead of keeping away.
func _check_taunt_pull() -> void:
	var near: float = Skills.num_f(Skills.TAUNT, "pull_radius_px") - 12.0
	check(near > Skills.num_f(Skills.TAUNT, "radius_px"), "the pull reach is past the old taunt radius")
	for k: StringName in [HereticSim.CROSSBOW, HereticSim.PRIEST]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
		var p: Player = player(d, "paladin", h.pos + Vector2(near, 0))
		var players: Array[Player] = [p]
		var r: Skills.Landed = Skills.land(p, Skills.TAUNT, a, players)
		check(r.ok() and r.taunted == 1 and h.taunted(), "%s: taunted from %d px" % [k, roundi(near)])
		K.ticks(a, players, 170)
		var dist: float = h.pos.distance_to(p.sim_position)
		check(dist <= Config.TAUNT_PULL_CLOSE_PX + 8.0 and K.stat(a, "taunt_pulled_steps") > 0,
			"%s: pulled up to the paladin (%.0f px; %s)" % [k, dist, h.describe()])
		# Not taunted, it keeps its distance.
		var d2: WorldData = C.open_world(Vector2i(40, 20))
		var a2: Arena = K.kind_arena(d2)
		var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), k)
		var p2: Player = player(d2, "paladin", h2.pos + Vector2(near, 0))
		var two: Array[Player] = [p2]
		K.ticks(a2, two, 170)
		check(h2.pos.distance_to(p2.sim_position) > 50.0, "%s: untaunted it keeps away" % k)
	# Without the kinds (a session) the taunt keeps its old radius.
	var d3: WorldData = C.open_world(Vector2i(40, 20))
	var a3: Arena = K.kind_arena(d3)
	a3.kinds_on = false
	var h3: HereticSim = a3.spawn_heretic(C.feet(Vector2i(10, 10)))
	var p3: Player = player(d3, "paladin", h3.pos + Vector2(near, 0))
	var three: Array[Player] = [p3]
	check_eq(Skills.land(p3, Skills.TAUNT, a3, three).taunted, 0, "no kinds: the old radius")


## Archer → the priest's shield: the piercing arrow breaks it whole; an ordinary hit is still taken by it.
func _check_pierce_shield() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(16, 10)))
	a.stun_heretic(h, 100000)
	h.shield = 16
	h.shield_ticks = 600
	var p: Player = player(d, "archer", C.feet(Vector2i(10, 10)))
	var players: Array[Player] = [p]
	var dmg: int = 9
	a.skill_shot(p, Skills.PIERCING_ARROW, Combat.aim_code(Vector2.RIGHT), dmg, 240.0, 260.0, true)
	var shown: bool = false
	for i: int in 60:
		a.step(players)
		for b: Arena.Burst in a.bursts:
			shown = shown or b.kind == Arena.BurstKind.SHIELD_BREAK
	check(h.shield == 0 and h.shield_ticks == 0 and h.hp == Config.HERETIC_HP - dmg and K.stat(a, "shields_pierced") == 1,
		"the piercing arrow breaks the shield, all its damage through (%s; %s)" % [h.describe(), a.stats])
	check(shown, "a shield-break burst shows")
	var h2: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 14)))
	h2.shield = 16
	h2.shield_ticks = 600
	a.hit_heretic(h2, dmg)
	check(h2.shield == 16 - dmg and h2.hp == Config.HERETIC_HP, "an ordinary hit is taken by the shield")


## Cleric → firebomb: the holy burst puts out the burning ground its circle meets (not past a wall, not far off).
func _check_holy_douse() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var near: Arena.Fire = _fire(a, C.feet(Vector2i(12, 10)))
	var far: Arena.Fire = _fire(a, C.feet(Vector2i(30, 10)))
	var behind: Arena.Fire = _fire(a, C.feet(Vector2i(12, 16)))
	for x: int in range(8, 17):
		C.wall(d, Vector2i(x, 14))
	var p: Player = player(d, "cleric", C.feet(Vector2i(8, 10)))
	var players: Array[Player] = [p]
	p.action_target = near.pos + Vector2(20, 12)
	var r: Skills.Landed = Skills.land(p, Skills.HOLY_BURST, a, players)
	check(r.ok() and r.doused == 1 and not a.fires.has(near) and a.fires.has(far) and a.fires.has(behind),
		"the holy burst puts out the fire it meets (%d doused, %d left)" % [r.doused, a.fires.size()])
	var shown: bool = false
	for b: Arena.Burst in a.bursts:
		shown = shown or (b.kind == Arena.BurstKind.FIRE_OUT and b.pos == near.pos)
	check(shown, "a fire-out burst shows where it burned")
	var hurt: int = p.vitals.hp
	p.teleport(near.pos)
	K.ticks(a, players, 40)
	check_eq(p.vitals.hp, hurt, "the put-out ground burns no more")
	# Audit 1211 #94: a fire whose middle lies on a wall's tile line (thrown at feet flush on it) goes out under a burst from the open floor
	# north of it; one past the wall in the circle's reach burns on.
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	for x: int in range(4, 36):
		C.wall(d2, Vector2i(x, 12))
	var a2: Arena = K.kind_arena(d2)
	var lined: Arena.Fire = _fire(a2, C.walk_south(d2, C.feet(Vector2i(12, 11))))
	var past: Arena.Fire = _fire(a2, lined.pos + Vector2(0, 36))  # below the wall's face row
	var p2: Player = player(d2, "cleric", C.feet(Vector2i(8, 8)))
	var two: Array[Player] = [p2]
	p2.action_target = lined.pos + Vector2(0, -6)
	var r2: Skills.Landed = Skills.land(p2, Skills.HOLY_BURST, a2, two)
	check(lined.pos.y == 12.0 * Config.TILE and r2.ok() and r2.doused == 1 and not a2.fires.has(lined) and a2.fires.has(past),
		"a fire on a wall's line goes out, the one past the wall burns on (%d doused)" % r2.doused)


func _fire(a: Arena, at: Vector2) -> Arena.Fire:
	var f: Arena.Fire = Arena.Fire.new()
	f.pos = at
	f.radius = HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px")
	f.ticks = 100000
	f.interval = 30
	f.damage = 4
	a.fires.append(f)
	return f


## Miner → flagellant: rocks on a crouching or charging flagellant stun it its wall_stun; on anyone else the rocks' stun.
func _check_rocks_daze() -> void:
	var k: StringName = HereticSim.FLAGELLANT
	var wall: int = roundi(HereticSim.kind_num(k, "wall_stun"))
	var rocks: int = Skills.num_i(Skills.ROCKFALL, "stun_ticks")
	check(wall > rocks, "a wall's stun is the longer")
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var knife: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 12)))
	var p: Player = player(d, "miner", h.pos + Vector2(80, 0))
	var players: Array[Player] = [p]
	K.ticks(a, players, 2)
	check(h.state == HereticSim.State.ATTACK and a.rocks_daze(h), "crouching: the rocks would daze it")
	check(not a.rocks_daze(knife), "a knife heretic is not dazed")
	a.add_strike(Arena.StrikeKind.ROCKS, h.pos + Vector2(0, 16), 28.0, 0, 6, rocks, p.get_instance_id())
	a.step(players)
	check(h.stunned() and h.stun_ticks >= wall - 2 and K.stat(a, "rocks_dazed") == 1,
		"the rocks stun the flagellant a wall's time (%d ticks; %s)" % [h.stun_ticks, a.stats])
	check(knife.stunned() and knife.stun_ticks <= rocks, "the knife heretic beside it gets the rocks' stun (%d)" % knife.stun_ticks)
	var shown: bool = false
	for b: Arena.Burst in a.bursts:
		shown = shown or b.kind == Arena.BurstKind.DAZE
	check(shown, "a daze burst shows")
	# Pressed ten ticks after it crouched, halfway between the two: they come down on its run.
	var d3: WorldData = C.open_world(Vector2i(40, 20))
	var a3: Arena = K.kind_arena(d3)
	var h3: HereticSim = a3.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var three: Array[Player] = [player(d3, "miner", h3.pos + Vector2(80, 0))]
	K.ticks(a3, three, 12)
	check(h3.state == HereticSim.State.ATTACK and h3.state_ticks <= 12, "setup: it crouches")
	a3.add_strike(Arena.StrikeKind.ROCKS, h3.pos + Vector2(40, 0), Skills.num_f(Skills.ROCKFALL, "radius_px"),
		Skills.impact_tick(Skills.ROCKFALL) + Skills.num_i(Skills.ROCKFALL, "delay_ticks"), 6, rocks, 0)
	K.ticks(a3, three, h3.telegraph() + 40)
	check(K.stat(a3, "rocks_dazed") == 1, "the rocks of who sees it crouch and presses meet its run (%s)" % a3.stats)
	# Walking up (not attacking): the rocks' stun.
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = K.kind_arena(d2)
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var two: Array[Player] = []
	a2.add_strike(Arena.StrikeKind.ROCKS, h2.pos, 28.0, 0, 6, rocks, 0)
	a2.step(two)
	check(h2.stunned() and h2.stun_ticks <= rocks and K.stat(a2, "rocks_dazed") == 0, "not attacking: the rocks' stun")


## Herbalist → the priest's heal: a poisoned heretic is not healed or shielded, and a cast whose heretic got poisoned fizzles.
func _check_poison_priest() -> void:
	var k: StringName = HereticSim.PRIEST
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var knife: HereticSim = a.spawn_heretic(C.feet(Vector2i(13, 10)))
	knife.hp = 10
	a.poison_heretic(knife, 1, 100000)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p: Player = player(d, "paladin", h.pos + Vector2(90, 0))
	var players: Array[Player] = [p]
	K.ticks(a, players, h.telegraph() + 30)
	check(K.stat(a, "heals") == 0 and knife.hp <= 10 and knife.shield == 0, "a poisoned heretic gets no heal or shield (%s)" % a.stats)
	# Poisoned after the priest started: the cast fizzles.
	var d2: WorldData = C.open_world(Vector2i(40, 20))
	var a2: Arena = K.kind_arena(d2)
	var knife2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(13, 10)))
	knife2.hp = 10
	var h2: HereticSim = a2.spawn_heretic(C.feet(Vector2i(10, 10)), k)
	var p2: Player = player(d2, "paladin", h2.pos + Vector2(90, 0))
	var two: Array[Player] = [p2]
	K.ticks(a2, two, 2)
	check(h2.state == HereticSim.State.ATTACK and h2.cast_on == knife2.id, "the priest starts its heal")
	a2.poison_heretic(knife2, 1, 100000)
	K.ticks(a2, two, h2.telegraph())
	check(K.stat(a2, "heals") == 0 and K.stat(a2, "casts_poison_blocked") == 1, "poisoned meanwhile: it fizzles (%s)" % a2.stats)
