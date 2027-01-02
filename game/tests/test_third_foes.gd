extends "res://tests/base_test.gd"
## The third dungeon's three (docs/design/foes.md 8): the horned one's shield and heavy blow, the shadow that comes up behind, the scorcher's line of fire.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_front_and_back()
	_check_what_pierces()
	_check_heavy()
	_check_one_heavy_at_a_time()
	_check_shadow()
	_check_shadow_met()
	_check_shadow_by_wall()
	_check_shadow_in_light()
	_check_scorcher()
	_check_scorcher_in_light()
	_check_elites()
	_check_drops()
	_check_warned()
	_check_told()
	_check_seen()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2, who: String = "paladin") -> Player:
	var p: Player = Player.new()
	p.setup(d, who, at)
	_nodes.append(p)
	return p


## What `h` loses of `amount`, struck by hand by `p`.
static func _struck(a: Arena, h: HereticSim, p: Player, amount: int, pierces: bool = false) -> int:
	var had: int = h.hp
	a.striking = HereticSim.Struck.BY_HAND
	a.hit_heretic(h, amount, p.get_instance_id(), true, pierces)
	return had - h.hp


func _check_front_and_back() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 10)), HereticSim.HORNED)
	h.facing = RigData.Dir.EAST
	var before: Player = _player(d, h.pos + Vector2(20, 4))
	var behind: Player = _player(d, h.pos + Vector2(-20, 4))
	a.step([before, behind] as Array[Player])
	h.facing = RigData.Dir.EAST
	check(h.guards(before.sim_position) and not h.guards(behind.sim_position) and not h.guards(Vector2.INF), "it covers the side it looks to")
	check_eq(_struck(a, h, before, 20), 10, "from the front half")
	check_eq(K.stat(a, "guarded"), 1, "and it shows")
	h.facing = RigData.Dir.EAST
	check_eq(_struck(a, h, behind, 20), 20, "from behind all of it")
	h.facing = RigData.Dir.EAST
	check_eq(_struck(a, h, before, 1), 1, "never nothing")
	check(a.bursts.filter(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.GUARDED).size() == 2, "a mark for each that it took")
	h.facing = RigData.Dir.EAST
	a.stun_heretic(h, 60)
	check_eq(_struck(a, h, before, 4), 4, "stunned it covers nothing")
	# A circle comes from its middle, a shot from where it flies from, a poison from nowhere.
	var b: Arena = K.kind_arena(d)
	var o: HereticSim = b.spawn_heretic(C.feet(Vector2i(20, 10)), HereticSim.HORNED)
	o.facing = RigData.Dir.WEST
	b.cast_at = o.pos + Vector2(-16, 0)
	b.striking = HereticSim.Struck.CAST
	b.hit_heretic(o, 10, before.get_instance_id())
	check_eq(o.hp, o.max_hp() - 5, "a circle before it")
	o.facing = RigData.Dir.WEST
	b.cast_at = o.pos + Vector2(16, 0)
	b.hit_heretic(o, 10, before.get_instance_id())
	check_eq(o.hp, o.max_hp() - 15, "a circle behind it")
	var knife: HereticSim = b.spawn_heretic(C.feet(Vector2i(10, 10)))
	knife.facing = RigData.Dir.EAST
	check(not knife.guards(knife.pos + Vector2(16, 0)), "nobody else has one")


func _check_what_pierces() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(20, 10)), HereticSim.HORNED)
	h.facing = RigData.Dir.EAST
	var p: Player = _player(d, h.pos + Vector2(40, 0), "archer")
	a.step([p] as Array[Player])
	h.facing = RigData.Dir.EAST
	check_eq(_struck(a, h, p, 12, true), 12, "the piercing arrow goes through the shield")
	check_eq(K.stat(a, "guarded"), 0, "and nothing shows of it")


## The ticks till `h` is at the blow it has begun, with `p` standing; the damage he took then.
static func _till_blow(a: Arena, h: HereticSim, p: Player, most: int = 400) -> int:
	for i: int in most:
		var had: int = p.vitals.hp
		a.step([p] as Array[Player])
		p.vitals.invuln_ticks = 0
		p.vitals.hurt_ticks = 0
		if p.vitals.hp < had:
			return had - p.vitals.hp
	return 0


func _check_heavy() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	p.vitals.hp = 1000
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(18, 0), HereticSim.HORNED)
	h.target_id = p.get_instance_id()
	h.has_target = true
	var blows: Array[int] = []
	for i: int in 4:
		p.vitals.hp = Config.PLAYER_HP_MAX
		blows.append(_till_blow(a, h, p))
	check_eq(blows, [16, 26, 16, 16] as Array[int], "the second of every three is the heavy one")
	# It stands long after, and looks where it looked.
	var heavy: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 10)), HereticSim.HORNED)
	heavy.state = HereticSim.State.ATTACK
	heavy.attack_at = heavy.pos + Vector2(16, 0)
	check_eq([heavy.telegraph(), heavy.attack_len() - heavy.telegraph()], [heavy.num_i("slam_telegraph"), heavy.num_i("slam_recover")], "a long warning and a long stop")
	# Out of the circle by the time it lands.
	var b: Arena = K.kind_arena(d)
	var q: Player = _player(d, C.feet(Vector2i(20, 10)))
	var s: HereticSim = b.spawn_heretic(q.sim_position + Vector2(18, 0), HereticSim.HORNED)
	s.swings = 1
	var all: Array[Player] = [q]
	for i: int in 200:
		b.step(all)
		if s.slams():
			break
	check(s.slams(), "it raises it")
	var faced: int = s.facing
	q.sim_position = s.pos + Vector2(34, 0)
	var hp: int = q.vitals.hp
	for i: int in s.telegraph() + 40:
		b.step(all)
	check(q.vitals.hp == hp and s.facing == faced and s.state == HereticSim.State.ATTACK, "who went round it is not hit, and it still stands there with its back to him")


func _check_one_heavy_at_a_time() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	for side: int in [-1, 1]:
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(18 * side, 0), HereticSim.HORNED)
		h.swings = 1
	var both: int = 0
	var any: int = 0
	for i: int in 900:
		p.vitals.hp = Config.PLAYER_HP_MAX
		p.vitals.life = Vitals.Life.ALIVE
		a.step([p] as Array[Player])
		var up: int = a.heretics.filter(func(h: HereticSim) -> bool: return h.slams() and h.telegraphing()).size()
		both += 1 if up > 1 else 0
		any += 1 if up > 0 else 0
	check(both == 0 and any > 0, "one heavy blow at a time at one (%d, %d ticks)" % [both, any])


## A shadow about to go for `p`, which it does on the next tick.
static func _shadow(a: Arena, p: Player, off: Vector2, elite: bool = false) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(p.sim_position + off, HereticSim.SHADOW, elite)
	for i: int in 60:
		a.step([p] as Array[Player])
		if h.gone():
			break
	return h


func _check_shadow() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	var h: HereticSim = _shadow(a, p, Vector2(60, 0))
	check(h.gone() and not h.open() and h.alive(), "it is gone")
	var behind: Vector2 = p.sim_position - Vector2(PlayerSim.facing_vector(p.facing)) * h.num("behind_px")
	check(h.attack_at.is_equal_approx(behind), "its circle lies behind him: %s" % h.attack_at)
	var hp: int = h.hp
	a.hit_heretic(h, 20, p.get_instance_id())
	check(h.hp == hp and not a.stun_heretic(h, 30) and a.slam(p, 100.0, 20, 8.0) == 0 and not a.in_circle(h.pos, 30.0, h), "nothing meets it")
	while h.gone():
		a.step([p] as Array[Player])
	check(h.pos.is_equal_approx(behind) and h.state_ticks == h.num_i("gone"), "it comes up there")
	check_eq(h.telegraph() - h.state_ticks, 18, "and strikes 18 ticks later")
	var had: int = p.vitals.hp
	for i: int in 18:
		a.step([p] as Array[Player])
	check_eq(had - p.vitals.hp, 16, "who stayed is hit")
	# Who leaves the circle is not.
	var b: Arena = K.kind_arena(d)
	var q: Player = _player(d, C.feet(Vector2i(20, 10)))
	var s: HereticSim = _shadow(b, q, Vector2(60, 0))
	q.sim_position = q.sim_position + Vector2(PlayerSim.facing_vector(q.facing)) * 20.0
	for i: int in s.telegraph() + 2:
		b.step([q] as Array[Player])
	check_eq(q.vitals.hp, Config.PLAYER_HP_MAX, "a step away it is not")


func _check_shadow_met() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	var h: HereticSim = _shadow(a, p, Vector2(60, 0))
	while h.gone():
		a.step([p] as Array[Player])
	a.step([p] as Array[Player])
	a.striking = HereticSim.Struck.BY_HAND
	a.hit_heretic(h, 5, p.get_instance_id())
	check(h.state == HereticSim.State.HURT and h.cooldown == h.cooldown_ticks(), "who strikes it first breaks it off")
	var hp: int = p.vitals.hp
	for i: int in 40:
		a.step([p] as Array[Player])
	check_eq(p.vitals.hp, hp, "and is not hit")
	# A knife's blow goes on (Config.HERETIC_HURT_INTERRUPTS_ATTACK).
	var k: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 10)))
	k.state = HereticSim.State.ATTACK
	a.hit_heretic(k, 5, p.get_instance_id())
	check(k.state == HereticSim.State.ATTACK, "nobody else is")


func _check_shadow_by_wall() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	p.facing = RigData.Dir.SOUTH
	for x: int in range(17, 24):
		C.wall(d, Vector2i(x, 8))  # its face is the tile under it
		C.wall(d, Vector2i(x, 7))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(50, 30), HereticSim.SHADOW)
	var at: Vector2 = a.behind_of(h, p)
	check(at != Vector2.INF and absf(at.x - p.sim_position.x) >= 8.0 and Movement.can_stand(d, at), "his back to a wall: beside him (%s)" % (at - p.sim_position))


func _check_shadow_in_light() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(30, 10)), HereticSim.SHADOW)
	check(a.behind_of(h, p) != Vector2.INF, "out of the light it finds a place")
	a.safe = SafeZone.new(p.sim_position, 60.0)
	check(a.behind_of(h, p) == Vector2.INF, "in the light none")


func _check_scorcher() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(20, 10)))
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(72, 0), HereticSim.SCORCHER)
	for i: int in 200:
		a.step([p] as Array[Player])
		if h.telegraphing():
			break
	check(h.telegraphing() and h.attack_at.is_equal_approx(p.sim_position), "it aims at where he is")
	var spots: Array[Vector2] = a.line_of(h)
	check_eq(spots.size(), 3, "three circles")
	check(spots.all(func(at: Vector2) -> bool: return absf(at.y - p.sim_position.y) < 0.01) and is_equal_approx(spots[0].distance_to(spots[1]), 34.0), "in a line from it")
	var hp: int = p.vitals.hp
	for i: int in h.telegraph() + 1:
		a.step([p] as Array[Player])
		if a.fires.size() > 0:
			break
	var lost: int = hp - p.vitals.hp
	check(lost > 0 and lost <= 18, "hit once: %d" % lost)
	check_eq(a.fires.size(), 3, "a fire on each")
	# Beside the line nobody is hit.
	var b: Arena = K.kind_arena(d)
	var q: Player = _player(d, C.feet(Vector2i(20, 10)))
	var s: HereticSim = b.spawn_heretic(q.sim_position + Vector2(72, 0), HereticSim.SCORCHER)
	for i: int in 200:
		b.step([q] as Array[Player])
		if s.telegraphing():
			break
	q.sim_position = q.sim_position + Vector2(0, 26)
	for i: int in 60:
		b.step([q] as Array[Player])
	check(q.vitals.hp == Config.PLAYER_HP_MAX and b.fires.size() == 3, "a step to the side is enough")


func _check_scorcher_in_light() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(25, 10)), HereticSim.SCORCHER)
	h.state = HereticSim.State.ATTACK
	h.attack_at = C.feet(Vector2i(20, 10))
	check_eq(a.line_of(h).size(), 3, "all three out of the light")
	a.safe = SafeZone.new(h.attack_at - Vector2(34, 0), 20.0)
	check_eq(a.line_of(h).size(), 2, "none comes down in the light")


func _check_elites() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for kind: StringName in [HereticSim.HORNED, HereticSim.SHADOW] as Array[StringName]:
		for elite: bool in [false, true]:
			var a: Arena = K.kind_arena(d)
			var p: Player = _player(d, C.feet(Vector2i(20, 10)))
			var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(18, 0), kind, elite)
			h.swings = 1
			var blows: int = 0
			var stops: bool = false
			for i: int in 400:
				p.vitals.hp = Config.PLAYER_HP_MAX
				p.vitals.life = Vitals.Life.ALIVE
				var rests: bool = h.state == HereticSim.State.ATTACK
				a.step([p] as Array[Player])
				p.vitals.invuln_ticks = 0
				blows += 1 if p.vitals.hp < Config.PLAYER_HP_MAX else 0
				if rests and h.state != HereticSim.State.ATTACK:
					stops = true
					break
			check(stops and blows == (2 if elite else 1), "%s%s: %d blows in one go" % ["elite " if elite else "", kind, blows])
			check(not a.has_trick(h), "%s: no second trick" % kind)
	var b: Arena = K.kind_arena(d)
	var s: HereticSim = b.spawn_heretic(C.feet(Vector2i(25, 10)), HereticSim.SCORCHER, true)
	s.state = HereticSim.State.ATTACK
	s.attack_at = C.feet(Vector2i(20, 10))
	check_eq(b.line_of(s).size(), 5, "an elite scorcher's two lines cross")


func _check_drops() -> void:
	for kind: StringName in [HereticSim.HORNED, HereticSim.SHADOW, HereticSim.SCORCHER] as Array[StringName]:
		var d: WorldData = C.open_world(Vector2i(20, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 8)), kind, true)
		a.hit_heretic(h, 9999)
		var got: Dictionary[StringName, int] = {}
		for e: EditLog.WorldEdit in a.step([] as Array[Player]):
			got[e.drop.item] = e.drop.count
		var right: bool = got.has(&"money") and got[&"money"] == 28 and got.has(&"ore_third") and got[&"ore_third"] == 1 and got.size() == 3
		check(right, "an elite %s leaves 28 coins, an ore and a crystal: %s" % [kind, got])


## The picture warns of each where it comes down, filling up to the tick it does.
func _check_warned() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	for row: Array in [[HereticSim.HORNED, 26.0, 1], [HereticSim.SHADOW, 24.0, 1], [HereticSim.SCORCHER, 20.0, 3]] as Array[Array]:
		var kind: StringName = row[0]
		a.heretics.clear()
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(25, 10)), kind)
		h.state = HereticSim.State.ATTACK
		h.attack_at = C.feet(Vector2i(23, 10))
		h.state_ticks = h.telegraph() - 1
		var marks: Array[Vector3] = a.trick_marks(h)
		var wide: float = row[1]
		var many: int = row[2]
		check(marks.size() == many and marks.all(func(m: Vector3) -> bool: return m.z == wide), "%s: %s" % [kind, marks])
		check(h.trick_fill() > 0.9, "%s: full as it lands (%.2f)" % [kind, h.trick_fill()])
		var shown: int = DeepWarn.signs(a).filter(func(s: DeepSign) -> bool: return s.shape == DeepSign.Shape.CIRCLE).size()
		check_eq(shown, marks.size(), "%s: and so many on the ground" % kind)
		h.state_ticks = h.telegraph()
		check(a.trick_marks(h).is_empty(), "%s: gone after it" % kind)
	a.heretics.clear()
	var plain: HereticSim = a.spawn_heretic(C.feet(Vector2i(25, 10)), HereticSim.HORNED)
	plain.state = HereticSim.State.ATTACK
	plain.state_ticks = 10
	check(a.trick_marks(plain).is_empty(), "the horned one's other blow has no circle")


## A guest is told where it comes down and has the shadow where it is.
func _check_told() -> void:
	for kind: StringName in [HereticSim.HORNED, HereticSim.SHADOW, HereticSim.SCORCHER] as Array[StringName]:
		check_eq(NetProtocol.enemy_tail(kind, HereticSim.State.ATTACK), NetProtocol.ENEMY_TAIL_SPOT, "%s: its spot goes along" % kind)
		check(SessionHost.FELLED_WHYS.find(kind) >= 16 and NamesKo.FELLED_BY.has(kind), "%s: what put him down" % kind)
	check(NetCombat.FRESH_BURSTS.has(Arena.BurstKind.GUARDED), "a shield that took a blow is shown once, not for who comes later")


func _check_seen() -> void:
	var h: HereticSim = HereticSim.new()
	for kind: StringName in HereticArt.LOOKS_AS:
		h.make(kind, false)
		check(h.deep() and Heretic.KIND_TINT.has(kind), "%s wears another's picture in a colour of its own" % kind)
		check(HereticArt.ATTACK_ANIM.has(kind) and not HereticArt.anim_row(kind, HereticArt.ATTACK_ANIM[kind]).is_empty(), "%s has an attack to show" % kind)
		check(TallFoe.names_of(kind, false, 0)[0].begins_with("foe_%s" % HereticArt.LOOKS_AS[kind]), "%s: so does the tall one" % kind)
