extends "res://tests/base_test.gd"
## The water from a can (Pour3D): from where his sheet says the spout is to the middle of the tile he waters, whichever way he looks and wherever he stands on his own,
## in the ticks round the one the tile gets wet on, and none for a sheet that does not say.

const T = preload("res://tests/test_tall.gd")
const WHO: String = "paladin"


func run() -> Array[String]:
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	MapCam.use(MapCam.MA)
	var of: Dictionary = T.said({"idle": [2, 24.0, 0.0], "watering": [8, 0.0, 0.0]})
	of["anims"]["watering"]["lands"] = 5.0
	var dry: TallSheet = TallSheet.made(T.picture(of), of, "test")
	of["anims"]["watering"]["muzzle"] = [[115.5, 74.0], [62.5, 75.0], [120.5, 70.0], [112.5, 69.0], [119.5, 76.0]]
	TallSheet._known[WHO] = TallSheet.made(T.picture(of), of, "test")
	var p: Player = Player.new()
	p.setup(WorldData.new(Vector2i(40, 30)), WHO, Vector2(240, 160))
	add_node(p)
	p.character.be_tall(true)
	p.character.tall.set_process(false)
	var ground: Ground3D = Ground3D.new()
	var pour: Pour3D = add_node(Pour3D.new()) as Pour3D
	pour.setup(ground)
	_check_time(p, pour)
	_check_ways(p, pour, ground)
	TallSheet._known[WHO] = dry
	p.character.tall.take(dry)
	check(_at(p, pour, 30).is_empty(), "a sheet that does not say where it leaves the can: none, and no error")
	TallSheet._known = known
	MapCam.use(MapCam.OLD)
	return failures


func _at(p: Player, pour: Pour3D, tick: int) -> Array[Pour3D.Drop]:
	p.action_tick = tick
	p._sync_view()
	p.character.tall.show_now()
	pour.follow([p] as Array[Player])
	return pour.drops


func _check_time(p: Player, pour: Pour3D) -> void:
	pour.follow([p] as Array[Player])
	check(pour.drops.is_empty(), "he stands: none")
	p.action_cell = Aim.feet_cell(p.sim_position) + Vector2i(1, 0)
	p.start_action(RigData.Anim.WATERING, Farming.WATERING_CAN)
	p.action_cell = Aim.feet_cell(p.sim_position) + Vector2i(1, 0)
	_at(p, pour, 1)
	var land: int = p.character.land if p.character.land > 0 else 30
	check_eq(land, 30, "the tile gets wet on this tick")
	var most: int = 0
	for tick: int in range(0, 48):
		var many: int = _at(p, pour, tick).size()
		most = maxi(most, many)
		if tick < land - Pour3D.BEFORE - 1:
			check_eq(many, 0, "tick %d: none yet" % tick)
		elif tick >= land and tick <= land + Pour3D.AFTER:
			check(many > Pour3D.DROPS, "tick %d: it runs (%d)" % [tick, many])
	check(most <= Pour3D.THREADS * Pour3D.DROPS, "no more than there is room for")
	var in_air: int = 0
	for d: Pour3D.Drop in pour.drops:
		in_air += int(d.at.y > 0.3)
	check_eq(in_air, 0, "as he is done none is still on its way down")
	var all: Array[Player] = []
	for i: int in Config.MAX_PLAYERS + 1:
		all.append(p)
	_at(p, pour, land)
	pour.follow(all)
	check(pour.drops.size() <= Pour3D.MOST * Pour3D.THREADS * Pour3D.DROPS and pour.drops.size() > most * (Config.MAX_PLAYERS - 1), "room for all nine (%d)" % pour.drops.size())
	p.start_action(RigData.Anim.HOE, Farming.HOE)
	check(_at(p, pour, 30).is_empty(), "a hoe: none")


func _check_ways(p: Player, pour: Pour3D, ground: Ground3D) -> void:
	for side: int in 8:
		for stood: Vector2 in [Vector2(242, 162), Vector2(253, 173)] as Array[Vector2]:
			p.teleport(stood)
			var to: Vector2i = Aim.target_cell(stood, side)
			var facing: int = WayShown.OF_FACING.find_key(side - side % 2)
			for told: bool in [true, false]:  # a friend's tile is not told: by the way he looks
				p.start_action(RigData.Anim.WATERING, Farming.WATERING_CAN)
				p.action_cell = to if told else Vector2i.ZERO
				p.facing = facing
				if told:  # he clicked near the tile's edge: seen from his chest that is the next way
					p.action_aim = Combat.aim_code(Vector2(Aim.SECTOR_OFFSETS[(side + 1) % 8]))
					p.look_on(NetProtocol.InputFrame.new(0, Vector2i.ZERO))
					check_eq(p.shown.sector, side, "way %d: the can points at the tile, and so do others see it" % side)
				else:
					p.shown.aims(Vector2(Aim.SECTOR_OFFSETS[side]), facing)
				check_eq(Pour3D.cell_of(p), to, "way %d, told %s: his tile" % [side, told])
				var middle: Vector3 = ground.at((Vector2(to) + Vector2(0.5, 0.5)) * Config.TILE)
				var first: Pour3D.Drop = null
				var last: Pour3D.Drop = null
				for d: Pour3D.Drop in _at(p, pour, 30):
					first = d if first == null or d.at.y > first.at.y else first
					last = d if last == null or d.at.y < last.at.y else last
				if not check(first != null and last != null, "way %d: it runs" % side):
					continue
				check(Vector2(last.at.x - middle.x, last.at.z - middle.z).length() < 0.35 and absf(last.at.y - middle.y) < 0.1, "way %d from %s: down in the middle of it (%s, %s)" % [side, stood, last.at, middle])
				var from: Vector3 = Sent.leaves(p.get_instance_id(), false)
				check(first.at.distance_to(ground.at(Vector2(from.x, from.y), from.z * MapCam.now.rise)) < 0.3, "way %d: out of the spout" % side)
