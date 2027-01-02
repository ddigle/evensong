extends "res://tests/base_test.gd"
## docs/design/combat.md "엄지를 떼고 누르는 스킬": the thumb that aims with the right stick is the one that presses X and Y. For half a second after it left the
## stick a skill goes where the stick was, and as far, though he walks another way; a blow goes the way he walks, as ever. And a whole tilt is the end of a
## skill's own range.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const TICK: float = 1.0 / 60.0
## How a stick springs back, a tick each.
const SPRING: Array[float] = [0.66, 0.4, 0.0]


func run() -> Array[String]:
	var was: bool = Pad.on
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		_check_kept(look)
		_check_far(look)
	MapCam.use(MapCam.OLD)
	_check_near()
	_check_over()
	_check_waits()
	_check_ring()
	_check_mark()
	Pad.on = was
	return failures


func _man(class_id: String, item: StringName, choice: StringName = &"") -> Player:
	Pad.on = true  # no main here whose Pad would hear the events
	_rest()
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(Vector2i(60, 50)), class_id, C.feet(Vector2i(30, 25)))
	add_node(p)
	p.skills_on = true
	p.skills.choice = choice
	p.skills.resource = 100
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.selected = 0
	var a: Arena = K.kind_arena(p.data)
	p.arena_provider = func() -> Arena: return a
	return p


func _rest() -> void:
	Pad.left = Vector2.ZERO
	Pad.right = Vector2.ZERO
	Pad._aim = Vector2.ZERO
	Pad._drop_leans()


func _away(p: Player) -> void:
	_rest()
	p.get_parent().remove_child(p)
	p.free()


## A tick of his with the sticks so, and what he presses.
func _tick(p: Player, left: Vector2, right: Vector2, slot: int = -1, blow: bool = false, dash: bool = false) -> void:
	Pad.left = left
	Pad._turned = Pad._turned or Pad.right != right
	Pad.right = right
	Pad.walks(p)
	p.begin_tick()
	p.tick_controls(Player.read_input(), p.mouse_world(), Pad.aiming(), blow, blow, TICK, dash, false, slot == Skills.Slot.IDENTITY, slot if slot != Skills.Slot.IDENTITY else -1)


## Aims at `to` for `long` ticks, then the thumb is off and he walks `walk`, `ticks` ticks from the first in which the stick is no longer where it was.
func _aim_and_leave(p: Player, to: Vector2, walk: Vector2, ticks: int, long: int = 20) -> void:
	for i: int in long:
		_tick(p, walk, to)
	for i: int in ticks:
		_tick(p, walk, to * SPRING[mini(i, 2)])


func _check_kept(look: MapCam) -> void:
	for way: Vector2 in [Vector2.UP, Vector2(1, -1).normalized(), Vector2.RIGHT] as Array[Vector2]:
		for ticks: int in [1, 2, 3, 10, 30, 36]:
			var said: String = "tilt %.1f, %s, %d ticks after" % [look.tilt, way, ticks]
			var p: Player = _man("archer", &"bow")
			_aim_and_leave(p, way, Vector2.LEFT, ticks)
			_tick(p, Vector2.LEFT, Vector2.ZERO if ticks > 2 else way * SPRING[ticks - 1], Skills.Slot.IDENTITY)
			var seen: Vector2 = Ground3D.on_screen(look.in_picture(Combat.aim_vector(p.action_aim))).normalized()
			check(p.action_skill == Skills.PIERCING_ARROW and seen.distance_to(way if ticks < 36 else Vector2.LEFT) < 0.04, "%s: the arrow goes %s" % [said, seen])
			_away(p)
			var q: Player = _man("archer", &"bow")
			_aim_and_leave(q, way, Vector2.LEFT, ticks + 3)
			check((Pad.kept_way() != Vector2.ZERO) == (ticks < 30), "%s: and it is shown" % said)
			_tick(q, Vector2.LEFT, Vector2.ZERO, -1, true)
			seen = Ground3D.on_screen(look.in_picture(Combat.aim_vector(q.action_aim))).normalized()
			check(q.action_anim >= 0 and q.action_skill.is_empty() and seen.x < -0.9, "%s: a blow goes the way he walks (%s)" % [said, seen])
			_away(q)


## A whole tilt: the end of the skill's own range, each way; barely out: as near as ever.
func _check_far(look: MapCam) -> void:
	for row: Array in [["archer", &"bow", Skills.Slot.SIGNATURE, &""], ["miner", &"pickaxe", Skills.Slot.SIGNATURE, &""],
			["cleric", &"holy_light", Skills.Slot.WEAPON, &""], ["paladin", &"sword", Skills.Slot.CHOICE, Skills.JUDGEMENT]]:
		var class_id: String = row[0]
		var item: StringName = row[1]
		var choice: StringName = row[3]
		var slot: int = row[2]
		var p: Player = _man(class_id, item, choice)
		var id: StringName = Skills.slot_skill(p, slot)
		var reach: float = Skills.num_f(id, "range_px")
		for i: int in 8:
			for tilt: float in [1.0, Pad.STICK_DEAD]:
				_rest()
				_tick(p, Vector2.ZERO, Vector2.from_angle(TAU * i / 8.0) * (tilt + 0.001))
				var at: Vector2 = Skills.point_for(p, id, Skills.on_ground(p, id, p.skill_mouse(slot, p.mouse_world())))
				var want: float = reach if tilt == 1.0 else Pad.AIM_ARMED_PX
				check(absf(at.distance_to(p.sim_position) - want) < 1.5, "%s, tilt %.2f, way %d: %.1f px, not %.0f" % [id, tilt, i, at.distance_to(p.sim_position), want])
		_away(p)


## Who held it barely out, to put a skill down close by, has it there when the thumb is off; who held it far, far.
func _check_near() -> void:
	for tilt: float in [0.4, 0.5, 0.6, 0.8, 1.0]:
		for long: int in [6, 60]:
			for ticks: int in [1, 2, 3, 12]:
				for walk: Vector2 in [Vector2.ZERO, Vector2.DOWN] as Array[Vector2]:
					var p: Player = _man("cleric", &"holy_light")
					_aim_and_leave(p, Vector2.RIGHT * tilt, walk, ticks, long)
					var want: float = lerpf(Pad.AIM_ARMED_PX, 112.0, (tilt - Pad.STICK_DEAD) / (1.0 - Pad.STICK_DEAD))
					_tick(p, walk, Vector2.RIGHT * tilt * SPRING[mini(ticks, 2)], Skills.Slot.WEAPON)
					var off: Vector2 = p.action_target - p.sim_position
					# In the very tick the spring begins a small lean is not yet told from a hand that draws it in: that is under a third of its way.
					var told: bool = ticks > 2 or tilt * 0.34 >= Pad.SPRING_FALL or tilt * SPRING[mini(ticks, 2)] < Pad.STICK_DEAD
					check(Skills.busy(p) and (not told or absf(off.x - want) < 4.0 and absf(off.y) < 4.0),
						"held %.1f out for %d ticks, %d after, walking %s: %s, not %.0f" % [tilt, long, ticks, walk, off, want])
					_away(p)
	# Drawn in slowly, and quickly and then held: where it is now.
	var q: Player = _man("cleric", &"holy_light")
	for i: int in 30:
		_tick(q, Vector2.ZERO, Vector2.RIGHT)
	for i: int in 12:
		_tick(q, Vector2.ZERO, Vector2.RIGHT * 0.45)
	_tick(q, Vector2.ZERO, Vector2.RIGHT * 0.45, Skills.Slot.WEAPON)
	check(absf(q.action_target.x - q.sim_position.x - lerpf(20.0, 112.0, 0.1 / 0.65)) < 3.0, "drawn in and held: there (%s)" % (q.action_target - q.sim_position))
	_away(q)
	var r: Player = _man("archer", &"bow")
	for i: int in 30:
		_tick(r, Vector2.ZERO, Vector2.RIGHT)
	_tick(r, Vector2.ZERO, Vector2.LEFT * 0.6)
	check(Pad._aim.x < -0.9, "thrown over to the other side: at once, no spring")
	_away(r)


## What ends it: another aim, a dash, a window, a fall.
func _check_over() -> void:
	for what: String in ["another aim", "a dash", "a window", "a fall"]:
		var p: Player = _man("archer", &"bow")
		_aim_and_leave(p, Vector2.UP, Vector2.LEFT, 6)
		check(Pad.kept_way() != Vector2.ZERO, "setup: kept")
		match what:
			"another aim":
				_tick(p, Vector2.LEFT, Vector2.DOWN)
			"a dash":
				_tick(p, Vector2.LEFT, Vector2.ZERO, -1, false, true)
				check(p.vitals.dashing(), "setup: he dashes")
			"a window":
				p.ui_locked = true
				_tick(p, Vector2.LEFT, Vector2.ZERO)
				p.ui_locked = false
			"a fall":
				p.vitals.life = Vitals.Life.DOWN
				_tick(p, Vector2.LEFT, Vector2.ZERO)
				p.vitals.life = Vitals.Life.ALIVE
		check_eq(Pad.kept_way(), Vector2.ZERO, "%s: it is no longer shown" % what)
		for i: int in Config.DASH_TICKS + 1:
			if p.vitals.dashing():
				_tick(p, Vector2.LEFT, Vector2.ZERO)
		_tick(p, Vector2.LEFT, Vector2.DOWN if what == "another aim" else Vector2.ZERO, Skills.Slot.IDENTITY)
		var to: Vector2 = Combat.aim_vector(p.action_aim)
		check(p.action_skill == Skills.PIERCING_ARROW and to.dot(Vector2.DOWN if what == "another aim" else Vector2.LEFT) > 0.95, "%s: and the arrow does not go there (%s)" % [what, to])
		_away(p)


## Pressed within the time and let out after it: an action under way (the place is kept till then), and a key that holds its skill back (SkillAim).
func _check_waits() -> void:
	var p: Player = _man("archer", &"bow")
	for i: int in 20:
		_tick(p, Vector2.LEFT, Vector2.UP)
	_tick(p, Vector2.LEFT, Vector2.UP, -1, true)
	_tick(p, Vector2.LEFT, Vector2.ZERO)
	check(p.action_anim >= 0 and p.action_skill.is_empty(), "setup: a shot of his")
	p.action_tick = 1
	_tick(p, Vector2.LEFT, Vector2.ZERO, Skills.Slot.WEAPON)
	var waited: int = 0
	while p.action_skill.is_empty() and waited < 60:
		_tick(p, Vector2.LEFT, Vector2.ZERO)
		waited += 1
	check(waited > 8 and Combat.aim_vector(p.action_aim).dot(Vector2.UP) > 0.95, "pressed in a shot: %d ticks later it goes there still (%s)" % [waited, Combat.aim_vector(p.action_aim)])
	_away(p)
	var on: bool = SkillAim.on
	SkillAim.on = true
	var c: Player = _man("cleric", &"holy_light")
	_aim_and_leave(c, Vector2.UP, Vector2.LEFT, 4)
	c.aim.slot = Skills.Slot.WEAPON
	for i: int in 50:
		_tick(c, Vector2.LEFT, Vector2.ZERO)
	var shown: Vector2 = Skills.point_for(c, Skills.HOLY_BURST, Skills.on_ground(c, Skills.HOLY_BURST, c.skill_mouse(c.aim.slot, c.mouse_world())))
	check(shown.y < c.sim_position.y - 100.0, "held back: the place stays where it was aimed (%s)" % (shown - c.sim_position))
	c.aim.slot = -1
	_tick(c, Vector2.LEFT, Vector2.ZERO, Skills.Slot.WEAPON)
	check(c.action_skill == Skills.HOLY_BURST and c.action_target.distance_to(shown) < 3.0, "and there it goes (%s, shown %s)" % [c.action_target, shown])
	_away(c)
	SkillAim.on = on


## And it is seen: round his feet a ring with the hollow tip, while he walks with the stick let go (his mark is off then, as ever) and while he strikes (the whole
## tip is the blow's), till it is over; none in the skill itself, where the whole one goes there.
func _check_mark() -> void:
	MapCam.use(MapCam.MA)
	var p: Player = _man("archer", &"bow")
	p.controls = true
	var target: TargetMarker = add_node(TargetMarker.new()) as TargetMarker
	target.player = p
	var mark: AimMark3D = add_node(AimMark3D.new()) as AimMark3D
	mark.setup(Ground3D.new())
	var flat: Flat3D = Flat3D.new()
	var see: Callable = func() -> Array:
		target.refresh()
		mark.follow(p, p.sim_position, target, Vector3.INF, null, false, 0.0, flat)
		return [target.visible, mark.ring.visible, mark.ring_behind.visible, mark.way, mark.kept]
	for i: int in 20:
		_tick(p, Vector2.LEFT, Vector2.UP)
	check_eq(see.call(), [true, true, true, 12, -1], "aimed: one whole tip, up")
	var shown: int = 0
	for i: int in 45:
		_tick(p, Vector2.LEFT, Vector2.UP * SPRING[mini(i, 2)])
		var kept: bool = Pad.kept_way() != Vector2.ZERO
		if i >= 3:
			check_eq(see.call(), [false, kept, kept, -1, 12 if kept else -1], "%d ticks after: the hollow one alone, for as long as a skill goes there" % i)
		shown += int(mark.ring.visible)
	check(shown == 31, "half a second of it (%d ticks)" % shown)
	_aim_and_leave(p, Vector2.UP, Vector2.LEFT, 6)
	_tick(p, Vector2.LEFT, Vector2.ZERO, -1, true)
	check_eq(see.call(), [true, true, true, 8, 12], "he strikes as he walks: the blow's whole tip and the hollow one")
	while p.action_anim >= 0:
		_tick(p, Vector2.ZERO, Vector2.ZERO)
	_aim_and_leave(p, Vector2.UP, Vector2.LEFT, 6)
	_tick(p, Vector2.LEFT, Vector2.ZERO, Skills.Slot.IDENTITY)
	check_eq([p.action_skill, see.call()], [Skills.PIERCING_ARROW, [true, true, true, 12, -1]], "the skill: the whole one, where it goes")
	flat.free()
	_away(p)
	MapCam.use(MapCam.OLD)


## The ring under the friend a heal would go to says the same as the press.
func _check_ring() -> void:
	var c: Player = _man("cleric", &"holy_light")
	var f: Player = Player.new()
	f.local_input = false
	f.setup(c.data, "miner", c.sim_position + Vector2(0, -70))
	add_node(f)
	f.vitals.hp = 40
	c.party_provider = func() -> Array[Player]: return [c, f] as Array[Player]
	_aim_and_leave(c, Vector2.UP * 0.7, Vector2.LEFT, 0)
	var rings: int = 0
	for i: int in 45:
		f.teleport(c.sim_position + Vector2(0, -70))
		_tick(c, Vector2.LEFT * (1.0 if i > 2 else 0.0), Vector2.UP * 0.7 * SPRING[mini(i, 2)])
		check((c.skill_aim_target == f) == (Pad.kept_way() != Vector2.ZERO or Pad._aim != Vector2.ZERO), "%d ticks after: the ring goes when the aim does" % i)
		rings += 1 if c.skill_aim_target == f else 0
	check(rings >= 25 and c.skill_aim_target != f, "the ring is under him for the while, then not (%d ticks)" % rings)
	_away(c)
	f.get_parent().remove_child(f)
	f.free()
