extends "res://tests/base_test.gd"
## A melee blow with the mouse on a foe it reaches goes from his feet to the foe's (CloseAim); what is no such blow, or no such foe, goes to the mouse as ever.

const AT: Vector2 = Vector2(328, 328)


func run() -> Array[String]:
	_check_blows()
	_check_who()
	_check_near()
	_check_wall()
	_check_tip()
	CloseAim.way = CloseAim.Way.FOE
	return failures


func _room(class_id: String) -> Array:
	var d: WorldData = WorldData.new(Vector2i(40, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.herd = Creatures.new()
	a.herd.setup(d, 1, false)
	var p: Player = Player.new()
	add_node(p)
	p.setup(d, class_id, AT)
	p.test_aim = Vector2.ZERO
	p.inventory = Inventory.new()
	p.arena_provider = func() -> Arena: return a
	return [a, p]


func _holds(p: Player, id: StringName) -> void:
	p.inventory = Inventory.new()
	p.inventory.add(id, 1)


static func _aim(p: Player, mouse: Vector2, slot: int = -1) -> int:
	p.clear_input_buffer()
	return p.make_frame(Vector2i.ZERO, mouse, true, false, false, false, false, false, slot).aim


## The mouse on his head, his chest and his feet, from every side: to his feet, where the blow reaches him.
func _check_blows() -> void:
	for row: Array in [["paladin", &"sword"], ["miner", &"pickaxe"], ["herbalist", &"sickle"]]:
		var room: Array = _room(str(row[0]))
		var a: Arena = room[0]
		var p: Player = room[1]
		var item: StringName = row[1]
		_holds(p, item)
		var reach: float = Combat.attack_of(p, item).reach
		var wrong: PackedStringArray = []
		var far_off: float = 0.0
		for w: int in 16:
			for far: float in [14.0, reach - 1.0, reach + 2.0]:
				a.heretics.clear()
				var h: HereticSim = a.spawn_heretic(AT + Vector2.from_angle(TAU * w / 16.0) * far)
				for up: float in [1.0, 14.0, 26.0]:
					for aside: float in [-6.0, 6.0]:
						var mouse: Vector2 = h.pos + Combat.lifted(up) + Combat.lifted(1.0).orthogonal() * aside
						CloseAim.way = CloseAim.Way.OFF
						var was: int = _aim(p, mouse)
						CloseAim.way = CloseAim.Way.FOE
						var now: int = _aim(p, mouse)
						var to: Vector2 = h.pos - p.sim_position
						if now != (Combat.aim_code(to) if far < reach else was) or p.aims() != was or p.blows() != now:
							wrong.append("%s at %.0f, %.0f up: %d, %d" % [item, far, up, was, now])
						far_off = maxf(far_off, absf(to.angle_to(Combat.aim_vector(was)))) if far < reach else far_off
		check(wrong.is_empty(), "%s: to his feet within %.0f px, to the mouse farther off (%s)" % [item, reach, ", ".join(wrong.slice(0, 5))])
		check(far_off > deg_to_rad(40.0), "%s: the mouse alone would have had it go past him (%.0f degrees)" % [item, rad_to_deg(far_off)])


func _same(p: Player, mouse: Vector2, slot: int = -1) -> bool:
	CloseAim.way = CloseAim.Way.OFF
	var was: int = _aim(p, mouse, slot)
	CloseAim.way = CloseAim.Way.FOE
	return _aim(p, mouse, slot) == was


func _check_who() -> void:
	var room: Array = _room("paladin")
	var a: Arena = room[0]
	var p: Player = room[1]
	_holds(p, &"sword")
	var side: Vector2 = Combat.lifted(1.0).orthogonal()
	var h: HereticSim = a.spawn_heretic(AT + side * 18.0)
	var head: Vector2 = h.pos + Combat.lifted(25.0)
	var to_him: int = Combat.aim_code(h.pos - AT)
	check_eq(_aim(p, head), to_him, "setup: on him")
	check(_same(p, h.pos + side * 14.0) and _same(p, AT - side * 20.0), "on the ground beside him, or on nobody: to the mouse")
	check_eq(_aim(p, head, Skills.Slot.WEAPON), to_him, "the sword's own skill: to him")
	check(_same(p, head, Skills.Slot.CHOICE), "the third key's works on the ground: as it was")
	var before: HereticSim = a.spawn_heretic(h.pos - Combat.lifted(6.0))
	check_eq(_aim(p, head - Combat.lifted(8.0)), Combat.aim_code(before.pos - AT), "two there: the one in front")
	before.pos = AT + side * 18.0 - Combat.lifted(26.0)
	check_eq(_aim(p, before.pos + Combat.lifted(27.0)), to_him, "the one in front is out of reach: the other")
	a.heretics.erase(before)
	h.hp = 0
	h.state = HereticSim.State.DEAD
	check(_same(p, head), "who falls is nobody to strike")
	a.heretics.clear()
	var deer: CreatureSim = a.herd.spawn(&"deer", AT + side * 18.0)
	check_eq(_aim(p, deer.pos + Combat.lifted(20.0)), Combat.aim_code(deer.pos - AT), "an animal: to it")
	a.herd.list.clear()
	h = a.spawn_heretic(AT + side * 18.0)
	_holds(p, &"bow")
	check(_same(p, head), "a bow: the arrow flies through the mouse")
	_holds(p, &"log")
	check(_same(p, head), "nothing to strike with")
	_holds(p, &"sword")
	var was: bool = Pad.on
	Pad.on = true
	p.test_aim = null
	check_eq(CloseAim.of(p, head, -1, 77), 77, "the controller's stick is a way, not a place")
	Pad.on = was


## A little beside him, where a hand that shakes puts it, is on him too: as the camera sees it, for what is just over a head lies far behind him on the ground.
func _check_near() -> void:
	var room: Array = _room("paladin")
	var a: Arena = room[0]
	var p: Player = room[1]
	_holds(p, &"sword")
	var up: Vector2 = Combat.lifted(1.0)
	var side: Vector2 = up.orthogonal()
	var in_it: float = CloseAim.NEAR_PX - 1.0
	var out: float = CloseAim.NEAR_PX + 1.0
	var h: HereticSim = a.spawn_heretic(AT + side * 18.0)
	var to_him: int = Combat.aim_code(h.pos - AT)
	var was: MapCam = MapCam.now
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.now = look
		var behind: float = look.along / look.rise
		for row: Array in [["aside", side * Config.BODY_HIT_RADIUS_PX + up * 14.0, side], ["over his head", up * Config.BODY_HIT_HEIGHT_PX * behind, up * behind], ["under his feet", Vector2.ZERO, -up * behind]]:
			var edge: Vector2 = row[1]
			edge += h.pos
			var way: Vector2 = row[2]
			check_eq(_aim(p, edge + way * in_it), to_him, "%s, %.0f px beside him: to him" % [row[0], in_it])
			check(_same(p, edge + way * out), "%s, %.0f px beside him: to the mouse" % [row[0], out])
	MapCam.now = was
	h.pos = AT + up * 16.0 - side * 10.0
	var other: HereticSim = a.spawn_heretic(AT + up * 16.0 + side * 10.0)
	for to: float in [-1.0, 1.0]:
		check_eq(_aim(p, AT + up * 20.0 + side * 0.5 * to), Combat.aim_code((h if to < 0.0 else other).pos - AT), "between two: the nearer one")
	other.pos = AT + up * 16.0 + side * 6.5
	check_eq(_aim(p, AT + up * 20.0 - side), Combat.aim_code(other.pos - AT), "on the one, beside the other: whom it is on")
	h.pos = AT + up * 20.0 - side * 10.0
	other.pos = AT + up * 30.0 + side * 6.5
	check(_same(p, other.pos + up * 6.0 - side * 7.5), "on one out of reach, beside one in it: to the mouse")


## A pick with the mouse on a foe who stands before the wall is for him, and with it on the wall for the wall.
func _check_wall() -> void:
	var room: Array = _room("miner")
	var a: Arena = room[0]
	var p: Player = room[1]
	_holds(p, &"pickaxe")
	var c: Vector2i = Aim.feet_cell(AT) + Vector2i(1, 0)
	p.data.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0))
	p.sim_position = Vector2(c * Config.TILE) + Vector2(-12.0, 10.0)
	var on_wall: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
	check(_same(p, on_wall) and not a.pick_points_at(p, &"pickaxe", _aim(p, on_wall)), "the wall alone: it mines")
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(9.0, 3.0))
	for up: float in [2.0, 14.0, 26.0]:
		check(a.pick_points_at(p, &"pickaxe", _aim(p, h.pos + Combat.lifted(up))), "on him before the wall, %.0f px up: it strikes him" % up)
	var turned: PackedVector2Array = []
	for y: int in range(-40, 41, 2):
		for x: int in range(-24, 41, 2):
			CloseAim.way = CloseAim.Way.OFF
			var struck: bool = a.pick_points_at(p, &"pickaxe", _aim(p, h.pos + Vector2(x, y)))
			CloseAim.way = CloseAim.Way.FOE
			if a.pick_points_at(p, &"pickaxe", _aim(p, h.pos + Vector2(x, y))) != struck and Combat.is_mining_swing(p.data, &"pickaxe", p.aim_cell):
				turned.append(Vector2(x, y))
	check(turned.is_empty(), "the mouse anywhere round him: what mined mines, what struck strikes (%s)" % [turned.slice(0, 5)])
	h.pos = Vector2(c * Config.TILE) + Vector2(20.0, 10.0)
	check(_same(p, h.pos + Combat.lifted(14.0)), "behind the wall: as it was")


## The tip at his feet stays with the mouse, before the blow and in it; or, asked for, it turns to the foe and back in a few ticks.
func _check_tip() -> void:
	var room: Array = _room("paladin")
	var a: Arena = room[0]
	var p: Player = room[1]
	_holds(p, &"sword")
	var side: Vector2 = Combat.lifted(1.0).orthogonal()
	var h: HereticSim = a.spawn_heretic(AT + side * 18.0)
	var head: Vector2 = h.pos + Combat.lifted(26.0)
	var mark: AimMark3D = AimMark3D.new()
	add_node(mark)
	var tick: float = 1.0 / Config.NET_TICK_RATE
	CloseAim.way = CloseAim.Way.OFF
	var to_mouse: int = _aim(p, head)
	for way: CloseAim.Way in [CloseAim.Way.FOE, CloseAim.Way.MARK] as Array[CloseAim.Way]:
		CloseAim.way = way
		mark._turned = 0.0
		p.clear_input_buffer()
		var f: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, head, true, true, false)
		check_eq([f.aim, AimMark3D.code(p)], [Combat.aim_code(h.pos - AT), f.aim], "the blow goes to him")
		p.action_anim = RigData.Anim.SWORD
		p.action_item = &"sword"
		p.action_aim = f.aim
		p.make_frame(Vector2i.ZERO, AT - side * 30.0, true, false, false)
		check_eq(p.points(), to_mouse, "in the blow: where the mouse was as it began")
		var seen: Array[float] = []
		for i: int in int(CloseAim.TURN_TICKS) + 1:
			seen.append(absf(Combat.aim_vector(to_mouse).angle_to(mark.tip_way(p, tick))))
		var all: float = absf(Combat.aim_vector(to_mouse).angle_to(Combat.aim_vector(f.aim)))
		if way == CloseAim.Way.FOE:
			check(seen.all(func(s: float) -> bool: return s < 0.001), "the tip stays with the mouse (%s)" % [seen])
		else:
			check(seen[0] > 0.01 and seen[0] < all * 0.5 and absf(seen[-1] - all) < 0.001, "the tip turns to him in steps (%s of %.2f)" % [seen, all])
		p.action_anim = -1
		p.action_item = &""
