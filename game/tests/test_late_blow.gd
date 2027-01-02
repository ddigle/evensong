extends "res://tests/base_test.gd"
## A session's guest sees the foes FoeTrail.TICKS late, so on the host his blow by hand meets one that walked off where his screen still had it: which blows,
## which foes, and never through a wall, one that was pushed or charged, or for the host's own player (Player.sees_late, Arena._blow_meets).
## Over the wire: tests/test_net_combat.gd (_check_late_blow).

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

const HERE: Vector2i = Vector2i(20, 15)
const OFF: float = 40.0 / 60.0  # a crossbow's walk, px a tick

var _a: Arena
var _p: Player
var _reach: float = 0.0


func run() -> Array[String]:
	_check_trail()
	_check_walked_off()
	_check_walls()
	_check_who()
	_check_skill()
	_check_creature()
	_check_pick()
	_check_turned()
	return failures


func _setup(class_id: String = "paladin", guest: bool = true) -> void:
	_a = K.kind_arena(C.open_world(Vector2i(40, 30)))
	_a.trails = true
	_a.herd = Creatures.new()
	_a.herd.setup(_a.data, 1, false)
	_p = Player.new()
	_p.setup(_a.data, class_id, C.feet(HERE))
	_p.sees_late = guest
	add_node(_p)
	_reach = Combat.attack_of(_p, Combat.class_weapon(class_id)).reach


## A crossbow that has walked away from him for `ticks` and is `far` px off now.
func _walker(far: float, ticks: int = 20) -> HereticSim:
	var h: HereticSim = _a.spawn_heretic(_p.sim_position + Vector2.RIGHT * (far - OFF * (ticks - 1)), HereticSim.CROSSBOW)
	for i: int in ticks:
		if i > 0:
			h.pos.x += OFF
		_a._note_trails()
	return h


## His swing to the right: what it took off `h`.
func _swing(h: HereticSim, way: Vector2 = Vector2.RIGHT) -> int:
	var had: int = h.hp
	_a.player_attack(_p, Combat.class_weapon(_p.class_id()), Combat.aim_code(way), [_p])
	return had - h.hp


func _check_trail() -> void:
	check_eq(FoeTrail.TICKS, roundi(SessionClient.interp_delay_ticks()), "as long as a guest's screen is behind")
	var t: FoeTrail = FoeTrail.new()
	for i: int in FoeTrail.TICKS:
		t.note(Vector2(i, 0))
	check_eq(t.was(Vector2(FoeTrail.TICKS - 1, 0)), Vector2.INF, "not known of one that has not been here that long")
	t.note(Vector2(FoeTrail.TICKS, 0))
	check_eq(t.was(Vector2(FoeTrail.TICKS, 0)), Vector2.ZERO, "then where it was")
	check_eq(t.was(Vector2(FoeTrail.TICKS + 4, 0)), Vector2.INF, "not of one pushed since")
	t.note(Vector2(FoeTrail.TICKS + 4, 0))
	check_eq(t.was(Vector2(FoeTrail.TICKS + 4, 0)), Vector2.INF, "nor on the ticks after that")
	for kind: StringName in Config.CREATURES:
		var quick: float = Config.CREATURES[kind]["flee_speed"]
		check(quick / Config.NET_TICK_RATE < FoeTrail.WALK_PX, "%s flees at a walk" % kind)
	for kind: StringName in Config.HERETIC_KINDS:
		var row: Dictionary = Config.HERETIC_KINDS[kind]
		var walks: float = row["speed"]
		check(walks / Config.NET_TICK_RATE < FoeTrail.WALK_PX, "%s walks" % kind)
		if row.has("charge_speed"):
			var charges: float = row["charge_speed"]
			check(charges / Config.NET_TICK_RATE > FoeTrail.WALK_PX, "%s's charge is none" % kind)


func _check_walked_off() -> void:
	_setup()
	var gone: float = OFF * FoeTrail.TICKS
	var h: HereticSim = _walker(_reach + gone - 1.0)
	var had: Vector2 = h.pos
	var took: int = _swing(h)
	check(took > 0, "a guest's sword meets one that has just walked out of its reach")
	check(h.pos.x > had.x and is_equal_approx(h.pos.y, had.y), "and pushes it on from where it is (%s to %s)" % [had, h.pos])
	check_eq(_a.stat("heretic_hits"), 1, "once")
	_setup()
	check_eq(_swing(_walker(_reach - 1.0)), took, "one in reach at both of its places takes the same, once")
	_setup()
	check_eq(_swing(_walker(_reach + gone + 1.0)), 0, "one that was out of it on his screen too is not met")
	_setup()
	h = _walker(_reach + gone - 1.0)
	check_eq(_swing(h, Vector2.LEFT), 0, "nor one behind his back")
	_setup("paladin", false)
	check_eq(_swing(_walker(_reach + gone - 1.0)), 0, "the host's own player, and one who plays alone, meets it where it is")
	_setup()
	h = _walker(_reach + 1.0)
	for i: int in FoeTrail.TICKS:  # it comes back
		h.pos.x -= OFF
		_a._note_trails()
	check(_swing(h) > 0, "one that has come into reach is met although his screen has it farther off")


func _check_walls() -> void:
	for walled: bool in [false, true]:
		_setup()
		var h: HereticSim = _walker(_reach + OFF * FoeTrail.TICKS - 1.0)
		if walled:
			C.wall(_a.data, HERE + Vector2i.RIGHT)
		check_eq(_swing(h) > 0, not walled, "a wall between him and where it was%s" % ("" if walled else " (none)"))


func _check_who() -> void:
	var far: float = _reach + OFF * FoeTrail.TICKS - 1.0
	_setup()
	check_eq(_swing(_walker(far, FoeTrail.TICKS)), 0, "one that has just come is met where it is")
	_setup()
	var h: HereticSim = _walker(far - 4.0)
	_a._push(h, Vector2.RIGHT, 4.0)
	check_eq(_swing(h), 0, "so is one that somebody has just pushed")
	_a._note_trails()
	check_eq(_swing(h), 0, "a tick later too")
	_setup()
	h = _walker(far)
	h.hp = 0
	h.state = HereticSim.State.DEAD
	check_eq(_swing(h), 0, "a dead one is not met")
	_setup()
	_a.trails = false
	check_eq(_swing(_walker_untold(far)), 0, "without trails: where it is")


func _walker_untold(far: float) -> HereticSim:
	return _a.spawn_heretic(_p.sim_position + Vector2.RIGHT * far, HereticSim.CROSSBOW)


func _check_skill() -> void:
	for guest: bool in [true, false]:
		_setup("paladin", guest)
		var reach: float = Skills.num_f(Skills.CRUSHING_BLOW, "reach_px")
		var h: HereticSim = _walker(reach + OFF * FoeTrail.TICKS - 1.0)
		h.hp = 100
		_a.melee_skill(_p, Combat.aim_code(Vector2.RIGHT), 10, reach, Skills.num_f(Skills.CRUSHING_BLOW, "arc_deg"), 0, 0, 0, Arena.BurstKind.CRUSH,
			[] as Array[EditLog.WorldEdit])
		check_eq(100 - h.hp, 10 if guest else 0, "a skill by hand of %s" % ("a guest" if guest else "the host"))


func _check_creature() -> void:
	for skill: bool in [false, true]:
		for guest: bool in [true, false]:
			_setup("paladin", guest)
			var c: CreatureSim = _a.herd.spawn(&"deer", _p.sim_position + Vector2.RIGHT * (_reach - 2.0))
			for i: int in FoeTrail.TICKS + 1:
				if i > 0:
					c.pos.x += 96.0 / 60.0
				_a._note_trails()
			var had: int = c.hp
			if skill:
				_a.melee_skill(_p, Combat.aim_code(Vector2.RIGHT), 10, _reach, 90.0, 0, 0, 0, Arena.BurstKind.CRUSH, [] as Array[EditLog.WorldEdit])
			else:
				_a.player_attack(_p, &"sword", Combat.aim_code(Vector2.RIGHT), [_p])
			check_eq(c.hp < had, guest, "a deer in flight, %s of %s" % ["a skill" if skill else "the sword", "a guest" if guest else "the host"])


## The pickaxe at a foe before a wall strikes the foe, not the wall.
func _check_pick() -> void:
	for guest: bool in [true, false]:
		_setup("miner", guest)
		var h: HereticSim = _walker(_reach + OFF * FoeTrail.TICKS - 1.0)
		check_eq(_a.pick_points_at(_p, &"pickaxe", Combat.aim_code(Vector2.RIGHT)), guest, "the pickaxe of %s points at one that has walked off" % (
			"a guest" if guest else "the host"))
		check_eq(_swing(h) > 0, guest, "and meets it so")


## The horned one, its back to him for a while, turns round: for FoeTrail.TICKS more a guest's blow by hand strikes its back, as his screen has it. Not the host's own
## player's, nor a shot; and who strikes its front there and its back here strikes its back.
func _check_turned() -> void:
	var last: int = FoeTrail.TICKS - 1
	for row: Array in [["a guest, just turned", true, 0, true], ["a guest, the last tick of it", true, last, true], ["a guest, one later", true, last + 1, false],
			["the host's own player", false, 0, false]] as Array[Array]:
		for skill: bool in [false, true] as Array[bool]:
			var guest: bool = row[1]
			_setup("paladin", guest)
			var h: HereticSim = _a.spawn_heretic(_p.sim_position + Vector2(18, 0), HereticSim.HORNED)
			h.facing = RigData.Dir.EAST
			for i: int in 20:
				_a._note_trails()
			var whole: int = 0
			for turned: bool in [false, true] as Array[bool]:
				if turned:
					h.facing = RigData.Dir.WEST
					for i: int in row[2] + 1:
						_a._note_trails()
				h.hp = 50
				if skill:
					_p.action_aim = Combat.aim_code(Vector2.RIGHT)
					Skills.land(_p, Skills.CRUSHING_BLOW, _a, [_p])
					h.stun_ticks = 0
				else:
					_swing(h)
				if not turned:
					whole = 50 - h.hp
					h.pos = _p.sim_position + Vector2(18, 0)
			@warning_ignore("integer_division")
			var wanted: int = whole if row[3] else whole * Config.GUARD_PCT / 100
			check(whole > 0 and 50 - h.hp == wanted, "%s, %s: %d, its back takes %d" % [row[0], "by skill" if skill else "by sword", 50 - h.hp, whole])
			check_eq(h.hurt_guarded, not row[3], "and that is what is told of it")
	_setup("archer")
	var far: HereticSim = _a.spawn_heretic(_p.sim_position + Vector2(18, 0), HereticSim.HORNED)
	far.facing = RigData.Dir.EAST
	for i: int in 20:
		_a._note_trails()
	far.facing = RigData.Dir.WEST
	_a.striking = HereticSim.Struck.AFAR
	_a.striking_way = Vector2.RIGHT
	_a.hit_heretic(far, 10, _p.get_instance_id())
	check_eq(far.hp, 45, "a shot is the host's alone")
	_a.striking_way = Vector2.ZERO
	_setup()
	var away: HereticSim = _a.spawn_heretic(_p.sim_position + Vector2(18, 0), HereticSim.HORNED)
	away.facing = RigData.Dir.WEST
	for i: int in 20:
		_a._note_trails()
	away.facing = RigData.Dir.EAST
	_swing(away)
	check(not away.hurt_guarded, "what is its back here is its back")
