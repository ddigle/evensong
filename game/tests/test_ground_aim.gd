extends "res://tests/base_test.gd"
## docs/design/combat.md: a skill that works on the ground, aimed with the mouse on a foe's body, counts from his feet (Skills.on_ground), as the picture
## has it (straight and turned), and a line runs through him to those behind. With the controller it goes the stick's way. What is for friends, or for
## one foe, stays as it was. (Through the whole picture: test_look_aim.)

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
## The skills, and who has them.
const AT_FOES: Dictionary[StringName, String] = {&"holy_burst": "cleric", &"arrow_rain": "archer", &"rockfall": "miner", &"judgement": "paladin",
	&"night_forest": "herbalist", &"moon_caps": "herbalist", &"upheaval": "miner", &"spirit_herd": "archer", &"potion_throw": "herbalist"}
const NOT: Dictionary[StringName, String] = {&"healing_mist": "herbalist", &"rose_window": "cleric", &"heal": "cleric", &"star_rain": "archer",
	&"piercing_arrow": "archer", &"fan_shot": "archer", &"crushing_blow": "paladin", &"ground_slam": "miner", &"evening_bell": "cleric",
	&"taunt": "paladin", &"heavy_strike": "miner", &"sweep": "herbalist", &"guardian_oath": "paladin", &"blessing": "cleric", &"bulwark": "paladin",
	&"bright_vein": "miner"}

var _nodes: Array[Node] = []


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	for turned: bool in [false, true]:
		MapCam.now = MapCam.MA if turned else MapCam.OLD
		Combat._up = MapCam.now.on_map(Vector2.UP)
		var look: String = "turned" if turned else "straight"
		_check_body(look)
		_check_front(look)
		_check_line(look)
		_check_leader(look)
		_check_stick(look)
	MapCam.now = was
	_check_all_told()
	Combat.look_from(null)
	for n: Node in _nodes:
		n.free()
	return failures


func _player(a: Arena, class_id: String, id: StringName) -> Player:
	var p: Player = Player.new()
	p.setup(a.data, class_id, C.feet(Vector2i(20, 20)))
	p.skills_on = true
	p.skills.choice = id if Skills.is_choice(id) else &""
	p.skills.resource = Skills.resource_cap(class_id)
	p.arena_provider = func() -> Arena: return a
	p.inventory.slots[0] = ItemStack.new(&"potion_poison" if id == Skills.POTION_THROW else StringName(Combat.class_weapon(class_id) + "_t1"), 3, 0)
	p.inventory.slots[1] = ItemStack.new(Config.HERBALIST_MATERIAL_ITEM, 20, 0)
	p.inventory.selected = 0
	_nodes.append(p)
	return p


## The frame of the press of skill `id`'s key with the mouse at `mouse`: as it goes out, and plays.
func _press(p: Player, id: StringName, mouse: Vector2) -> NetProtocol.InputFrame:
	var slot: int = Skills.Slot.CHOICE if Skills.is_choice(id) else Skills.slot_of(p.class_id(), id)
	return p.make_frame(Vector2i.ZERO, mouse, true, false, false, false, false, false, slot)


func _field() -> Arena:
	return K.kind_arena(C.open_world(Vector2i(40, 40)))


func _check_body(look: String) -> void:
	var aside: Vector2 = Combat.lifted(1.0).orthogonal()
	for id: StringName in AT_FOES:
		var a: Arena = _field()
		var p: Player = _player(a, AT_FOES[id], id)
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(50, 21))
		var bad: PackedStringArray = []
		for up: float in [0.0, 6.0, 14.0, 26.0]:
			for off: float in [-4.0, 0.0, 4.0]:
				var f: NetProtocol.InputFrame = _press(p, id, h.pos + Combat.lifted(up) + aside * off)
				if f.op == NetProtocol.Op.NONE or f.cursor != h.pos or f.throw_to.distance_to(h.pos) > 1.0:
					bad.append("%.0f up, %.0f aside: %s, %s" % [up, off, f.cursor - h.pos, f.throw_to - h.pos])
		check(bad.is_empty(), "%s, %s: the mouse anywhere on his body is his feet (%s)" % [look, id, "; ".join(bad.slice(0, 3))])
		var past: Vector2 = (h.pos + aside * (Config.BODY_HIT_RADIUS_PX + 3.0)).round()
		check_eq(_press(p, id, past).cursor, past, "%s, %s: beside him is the ground there" % [look, id])
		var over: Vector2 = (h.pos + Combat.lifted(Config.BODY_HIT_HEIGHT_PX + 3.0)).round()
		check_eq(_press(p, id, over).cursor, over, "%s, %s: over his head too" % [look, id])
		h.hp = 0
		h.state = HereticSim.State.DEAD
		var on: Vector2 = (h.pos + Combat.lifted(14.0)).round()
		check_eq(_press(p, id, on).cursor, on, "%s, %s: a dead one is nobody" % [look, id])
	for id: StringName in NOT:
		var a: Arena = _field()
		var p: Player = _player(a, NOT[id], id)
		p.vitals.hp = 40
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(50, 21))
		var on: Vector2 = (h.pos + Combat.lifted(14.0)).round()
		check_eq(_press(p, id, on).cursor, on, "%s, %s: it does not work on the ground at foes" % [look, id])
	var b: Arena = _field()
	var q: Player = _player(b, "herbalist", Skills.POTION_THROW)
	q.inventory.slots[0] = ItemStack.new(&"potion_healing", 3, 0)
	q.vitals.hp = 40
	var spot: Vector2 = (b.spawn_heretic(q.sim_position + Vector2(20, 0)).pos + Combat.lifted(14.0)).round()
	check_eq(_press(q, Skills.POTION_THROW, spot).cursor, spot, "%s: a healing bottle goes to a friend near the mouse, whoever stands there" % look)
	q.inventory.slots[0] = ItemStack.new(&"potion_poison", 3, 0)
	var c: CreatureSim = _deer(b, q.sim_position + Vector2(-40, 10))
	check_eq(_press(q, Skills.POTION_THROW, c.pos + Combat.lifted(c.num_f("hit_height_px") / 2.0)).cursor, c.pos.round(), "%s: an animal's body too" % look)


func _deer(a: Arena, feet: Vector2) -> CreatureSim:
	if a.herd == null:
		a.herd = Creatures.new()
		a.herd.setup(a.data, 1)
	return a.herd.spawn(&"deer", feet)


## Two in one line of sight: the one in front, whichever came first.
func _check_front(look: String) -> void:
	for turn: int in 2:
		var a: Arena = _field()
		var p: Player = _player(a, "cleric", Skills.HOLY_BURST)
		var near: Vector2 = p.sim_position + Vector2(50, 0)
		var far: Vector2 = (near + Combat.lifted(10.0)).round()
		for at: Vector2 in ([near, far] if turn == 0 else [far, near]) as Array[Vector2]:
			a.spawn_heretic(at)
		check_eq(_press(p, Skills.HOLY_BURST, near + Combat.lifted(16.0)).cursor, near, "%s: of two on one place of the picture the one in front (%d)" % [look, turn])


## Four in a row, the mouse on the body of the first: the rocks and the herd take all of them, whatever way.
func _check_line(look: String) -> void:
	for id: StringName in [&"upheaval", &"spirit_herd"] as Array[StringName]:
		var least: int = 9
		for i: int in 16:
			var a: Arena = _field()
			var p: Player = _player(a, AT_FOES[id], id)
			var way: Vector2 = Vector2.from_angle(TAU * i / 16.0)
			for k: int in 4:
				a.spawn_heretic((p.sim_position + way * (24.0 + 22.0 * k)).round())
			var met: Dictionary[int, bool] = {}
			var target: Vector2 = _press(p, id, a.heretics[0].pos + Combat.lifted(14.0)).throw_to
			var plan: ChoiceCasts.Cast = a.casts.plan(id, p, target)
			for at: Vector2 in plan.spots:
				for h: HereticSim in a.heretics:
					if a.in_circle(at, plan.radius, h):
						met[h.id] = true
			least = mini(least, met.size())
		check_eq(least, 4, "%s, %s: the mouse on the first of four in a row, it takes them all, any way" % [look, id])


## A leader's body is taller than any circle here reaches and a line is wide: each of them meets him, wherever on him the mouse is, from every side.
func _check_leader(look: String) -> void:
	for id: StringName in AT_FOES:
		var a: Arena = B.fight_on(B.open_dungeon(), B.test_room())
		var p: Player = _player(a, AT_FOES[id], id)
		var boss: BossSim = a.boss.sim
		var bad: PackedStringArray = []
		for i: int in 8:
			p.teleport((boss.pos + Vector2.from_angle(TAU * i / 8.0) * 60.0).round())
			for up: float in [2.0, 0.5 * boss.own("hit_height_px"), boss.own("hit_height_px") - 2.0]:
				p.skills.cooldowns.fill(0)
				var to: Vector2 = _press(p, id, boss.pos + Combat.lifted(up)).throw_to
				var spots: PackedVector2Array = [to] if id == Skills.POTION_THROW or Skills.at_point(id) else a.casts.plan(id, p, to).spots
				var wide: float = Config.THROW_SPLASH_RADIUS_PX if id == Skills.POTION_THROW else Skills.num_f(id, "radius_px")
				var met: bool = false
				for at: Vector2 in spots:
					met = met or a.boss.in_circle(at, wide)
				if not met:
					bad.append("from %d, %.0f up" % [i, up])
		check(bad.is_empty(), "%s, %s: the mouse anywhere on a leader, it meets him (not %s)" % [look, id, "; ".join(bad.slice(0, 4))])


## Every skill of every class is in one of the two lists above.
func _check_all_told() -> void:
	var left: Array[StringName] = []
	for class_id: String in Config.CLASSES:
		for slot: int in SkillState.SLOT_COUNT:
			left.append(Skills.kit_skill(class_id, slot))
		left.append_array(Skills.choices(class_id))
	left = left.filter(func(id: StringName) -> bool: return not id.is_empty() and Skills.built(id) and not AT_FOES.has(id) and not NOT.has(id))
	check(left.is_empty(), "a skill nobody has said this of: %s" % [left])


## The stick: a line goes its way, with a weapon in hand and without.
func _check_stick(look: String) -> void:
	var worst: float = 0.0
	Pad.on = true
	for item: StringName in [&"pickaxe_t1", &"wood"] as Array[StringName]:
		for i: int in 16:
			for tilt: float in [0.4, 1.0]:
				var a: Arena = _field()
				var p: Player = _player(a, "miner", Skills.UPHEAVAL)
				p.inventory.slots[0] = ItemStack.new(item, 1, 0)
				Pad._aim = Vector2.from_angle(TAU * i / 16.0)
				Pad._tilt = tilt
				var way: Vector2 = MapCam.now.on_map(Ground3D.over_ground(Pad._aim)).normalized()
				a.spawn_heretic((p.sim_position + way * 40.0 + way.orthogonal() * 5.0).round())  # one by the way does not pull it to him
				worst = maxf(worst, absf(rad_to_deg(a.casts.plan(Skills.UPHEAVAL, p, _press(p, Skills.UPHEAVAL, p.mouse_world()).throw_to).dir.angle_to(way))))
	Pad.on = false
	Pad._aim = Vector2.ZERO
	Pad._tilt = 0.0
	check(worst < 4.0, "%s: the rocks go the stick's way (%.1f degrees off at most)" % [look, worst])
