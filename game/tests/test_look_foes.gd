extends "res://tests/base_test.gd"
## With the ground turned (MapCam.turns) who is not a player is drawn looking the way he goes in the picture too (WayShown.of): foes that come and shoot,
## the leader, beasts, the village and its merchant. The rules' four are that picture's diagonals, and straight up, down or aside in it they go to and fro between two. With the ground as it was
## nothing is drawn otherwise than the rules say.

const C := preload("res://tests/test_combat.gd")
const PICTURES: Dictionary[Vector2i, int] = {Vector2i.RIGHT: RigData.Dir.EAST, Vector2i.LEFT: RigData.Dir.WEST, Vector2i.UP: RigData.Dir.NORTH,
	Vector2i.DOWN: RigData.Dir.SOUTH}


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	_check_of()
	_check_blow()
	_check_foes()
	_check_others()
	MapCam.now = was
	return failures


static func _turned() -> MapCam:
	return MapCam.new(30.0, 28.0, 1.0, 1.0, 0.6, MapCam.SHARE).turned_by(1)


func _check_of() -> void:
	const OPPOSITE: Dictionary[int, int] = {RigData.Dir.SOUTH: RigData.Dir.NORTH, RigData.Dir.NORTH: RigData.Dir.SOUTH, RigData.Dir.EAST: RigData.Dir.WEST, RigData.Dir.WEST: RigData.Dir.EAST}
	MapCam.now = MapCam.LAND
	var straight: WayShown = WayShown.new()
	check(range(40).all(func(i: int) -> bool: return straight.of(Vector2(i, i), i % 4, Vector2.LEFT) == i % 4), "the ground as it was: the rules' facing, whatever he does")
	MapCam.now = _turned()
	for seen: Vector2i in PICTURES:
		var way: Vector2 = Vector2(MapCam.now.key(seen)).normalized()
		var both: Array[int] = [RigData.facing_toward(Vector2.ZERO, way + Vector2(way.x, 0) * 0.1), RigData.facing_toward(Vector2.ZERO, way + Vector2(0, way.y) * 0.1)]
		check(both[0] != both[1], "setup: %s is the edge between two of the four" % seen)
		for back: float in [1.0, -1.0]:
			var w: WayShown = WayShown.new()
			var drawn: Array[int] = []
			for i: int in 40:
				drawn.append(w.of(way * i * 0.7 * back, both[i % 2]))
			check(drawn.slice(2).all(func(f: int) -> bool: return f == PICTURES[seen]), "%s, %s: one picture all the way (%s)" % [seen, "he comes" if back > 0.0 else "he backs away", drawn.slice(0, 6)])
		var stands: WayShown = WayShown.new()
		var at: Array[int] = []
		for i: int in 40:
			at.append(stands.of(Vector2.ZERO, both[i % 2]))
		check(at.slice(2).all(func(f: int) -> bool: return f == PICTURES[seen]), "%s: one that only stands and looks" % seen)
		check_eq(WayShown.new().of(Vector2.ZERO, both[0], way), PICTURES[seen], "%s: his blow's way, at once" % seen)
		var on: WayShown = WayShown.new()
		on.of(Vector2.ZERO, both[0], way)
		var back: int = OPPOSITE[both[0]]
		for i: int in 40:
			on.of(-way * i, back)
		check_eq(on.of(-way * 40.0, back), PICTURES[-seen], "%s: then he goes back, and is seen to" % seen)
		for aside: Vector2i in [Vector2i(seen.y, -seen.x), Vector2i(-seen.y, seen.x)] as Array[Vector2i]:  # to a side the same facing has
			var off: Vector2 = Vector2(MapCam.now.key(aside)).normalized()
			var face: int = RigData.facing_toward(Vector2.ZERO, way + off)
			var goes: WayShown = WayShown.new()
			goes.of(Vector2.ZERO, face, way)
			var walks: WayShown = WayShown.new()
			walks.aims(way, face)
			for i: int in 40:
				goes.of(off * i, face)
				walks.goes(off)
			check(goes.of(off * 40.0, face) == PICTURES[aside] and walks.picture(face) == PICTURES[aside], "%s: a blow, and then he walks %s and is seen to" % [seen, aside])
		var turned: WayShown = WayShown.new()
		turned.aims(way, both[0])
		turned.keep(back)
		check_eq(turned.picture(back), back, "%s: turned about by the rules after a blow" % seen)
		var hit: WayShown = WayShown.new()
		hit.of(Vector2.ZERO, both[0], way)
		check_eq(hit.of(way.orthogonal() * 6.0, both[0], Vector2.ZERO, true), PICTURES[seen], "%s: thrown aside he has not turned" % seen)


## Whatever he did before, his picture tells where the blow goes: no further from it than half a quarter and a little. One who goes to and fro along a wall is
## shown the way between.
func _check_blow() -> void:
	MapCam.now = _turned()
	const FACES: Array[Vector2] = [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]
	var most: float = 0.0
	for deg: int in range(0, 360, 5):
		for before: int in range(0, 360, 30):
			var w: WayShown = WayShown.new()
			var came: Vector2 = Vector2.from_angle(deg_to_rad(before))
			for i: int in 20:
				w.of(came * i, RigData.facing_toward(Vector2.ZERO, came))
			var to: Vector2 = Vector2.from_angle(deg_to_rad(deg))
			var drawn: int = w.of(came * 20, RigData.facing_toward(Vector2.ZERO, to), to)
			most = maxf(most, absf(rad_to_deg(MapCam.now.in_picture(to).angle_to(FACES[drawn]))))
	for seen: Vector2i in PICTURES:  # a guest is not told a knife's way: he strikes the way he came
		var way: Vector2 = Vector2(MapCam.now.key(seen)).normalized()
		var h: HereticSim = HereticSim.new()
		h.hp = 100
		h.state = HereticSim.State.CHASE
		var node: Heretic = Heretic.new()
		node.data = C.open_world(Vector2i(20, 20))
		add_node(node)
		for i: int in 30:
			h.pos = Vector2(100, 100) + way * i
			h.facing = RigData.facing_toward(Vector2.ZERO, way + Vector2(0.01 if i % 2 == 0 else 0.0, 0.0) * signf(way.x))
			node.show_sim(h)
		h.state = HereticSim.State.ATTACK
		h.attack_dir = Vector2.ZERO
		node.show_sim(h)
		check_eq(node.facing, PICTURES[seen], "%s: a blow whose way is not told" % seen)
		node.queue_free()
	check(most <= 56.0, "a blow goes at most %.0f degrees beside where he is seen to look" % most)
	for wall: int in range(0, 360, 45):  # by turns along it and off it
		var slides: WayShown = WayShown.new()
		var at: Vector2 = Vector2.ZERO
		var drawn: Dictionary[int, bool] = {}
		for i: int in 120:
			at += Vector2.from_angle(deg_to_rad(wall + (0 if i % 2 == 0 else 108))) * 0.8
			var pic: int = slides.of(at, RigData.facing_toward(Vector2.ZERO, Vector2.from_angle(deg_to_rad(wall + 54))))
			if i > 20:
				drawn[pic] = true
		check_eq(drawn.size(), 1, "%d: along a wall by turns this way and that, one picture" % wall)


## A knife and a crossbow after a player who stands straight off in the picture: how often what is drawn changes, and what it is.
func _check_foes() -> void:
	for turned: bool in [true, false]:
		MapCam.now = _turned() if turned else MapCam.LAND
		for kind: StringName in [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.HOUND]:
			for seen: Vector2i in Aim.SECTOR_OFFSETS if kind == HereticSim.HOUND else PICTURES.keys():
				var d: WorldData = C.open_world(Vector2i(60, 60))
				var a: Arena = Arena.new()
				a.setup(d, 5)
				a.spawning = false
				var p: Player = Player.new()
				p.setup(d, "archer", Vector2(480, 480))
				add_node(p)
				var h: HereticSim = a.spawn_heretic(p.sim_position - Vector2(MapCam.now.key(seen)).normalized() * 90.0, kind)
				var node: Heretic = Heretic.new()
				node.data = d
				add_node(node)
				var changes: int = 0
				var right: int = 0
				var want: int = PICTURES.get(seen, -1)
				var ticks: int = 0
				var told: int = 0
				var leaps: int = 0
				var ahead: int = 0
				for t: int in 240:
					a.step([p] as Array[Player])
					p.vitals.hp = Config.PLAYER_HP_MAX
					var was: int = node.facing
					node.show_sim(h)
					if t < 10 or h.state != HereticSim.State.CHASE and h.state != HereticSim.State.ATTACK:
						continue
					ticks += 1
					var aside: float = MapCam.now.in_picture(h.attack_dir).normalized().x
					if h.state == HereticSim.State.ATTACK and absf(aside) >= Heretic.AIM_ASIDE:
						leaps += 1
						ahead += int((node.rig.scale.x < 0.0) == (aside < 0.0))
					changes += int(node.facing != was)
					right += int(node.facing == want)
					told += int(node.facing == h.facing)
				var what: String = "%s from the %s, %s" % [kind, -seen, "turned" if turned else "straight"]
				if kind == HereticSim.HOUND:  # it runs round him before it leaps
					check(ahead == leaps and (leaps > 5 or not turned or seen.x == 0), "%s: its head is where it leaps (%d of %d)" % [what, ahead, leaps])
				elif turned:
					check(ticks > 100 and changes <= 2 and right > ticks * 9 / 10, "%s: he looks at him in the picture (%d of %d ticks, %d changes)" % [what, right, ticks, changes])
				else:
					check(ticks > 100 and told == ticks, "%s: the rules' facing (%d of %d)" % [what, told, ticks])
				node.queue_free()
				p.queue_free()


func _check_others() -> void:
	MapCam.now = _turned()
	for seen: Vector2i in PICTURES:
		var way: Vector2 = Vector2(MapCam.now.key(seen)).normalized()
		var c: CreatureSim = CreatureSim.new()
		c.kind = &"deer"
		c.hp = c.hp_max()
		c.walking = true
		c.state = CreatureSim.State.WANDER
		var beast: CreatureView = CreatureView.new()
		add_node(beast)
		var folk: VillagerView = VillagerView.new(&"miller")
		folk.animate = false
		add_node(folk)
		var s: Villagers.Spot = Villagers.Spot.new()
		s.outdoors = true
		s.shown = 1.0
		s.walking = true
		for i: int in 30:
			c.pos = way * i
			c.facing = Movement.facing_for(MapCam.now.key(seen), RigData.Dir.NORTH if i % 2 == 0 else RigData.Dir.EAST)
			beast.show_sim(c)
			s.pos = way * i
			s.facing = c.facing
			folk.show_spot(s, Vector2.ZERO)
		var row: int = RigData.sheet_row(PICTURES[seen])
		check(beast.row == row and (beast.rig.scale.x < 0.0) == RigData.is_mirrored(PICTURES[seen]), "a deer that goes %s in the picture" % seen)
		check(folk.facing == PICTURES[seen] and (folk.rig.scale.x < 0.0) == RigData.is_mirrored(PICTURES[seen]), "and the miller")
		var b: BossSim = BossSim.new()
		b.id = BossSim.LEADER
		b.hp = 100
		b.state = BossSim.State.ATTACK
		b.attack = BossSim.Attack.CLEAVE
		b.attack_dir = way
		b.facing = c.facing
		var leader: BossView = BossView.new()
		add_node(leader)
		leader.show_sim(b)
		check((leader.rig.scale.x < 0.0) == RigData.is_mirrored(PICTURES[seen]) and Vector2i(leader.body.region_rect.position) == BossView.frame_rect(b.anim(), row, b.frame()).position,
			"and the leader strikes that way")
		var tile: Vector2i = Vector2i(30, 30)
		check_eq(MerchantView.facing_for(tile, Merchant.feet_of(tile) + way * 24.0), PICTURES[seen], "a merchant looks at who stands there")
		beast.queue_free()
		folk.queue_free()
		leader.queue_free()
