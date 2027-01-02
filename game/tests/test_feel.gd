extends "res://tests/base_test.gd"
## The damage numbers (Feel.Number): what comes very fast on the same one adds up in one number, what comes slower gets its own, and no two
## numbers come to rest on each other.

const C := preload("res://tests/test_combat.gd")
const T := preload("res://tests/test_tall.gd")
const B := preload("res://tests/test_boss.gd")
const SpreadTest := preload("res://tests/test_spread.gd")
const AT: Vector2 = Vector2(400, 400)

var _feel: Feel
var _foe: Node2D
var _other: Node2D


func run() -> Array[String]:
	_feel = add_node(Feel.new()) as Feel
	_foe = add_node(Node2D.new()) as Node2D
	_other = add_node(Node2D.new()) as Node2D
	_check_joined()
	_check_apart()
	_check_crowd()
	_check_sparks()
	_check_heads()
	_check_whose()
	_check_guest()
	_check_pose()
	_check_tall_pose()
	_check_falls()
	_check_rocks()
	_check_held()
	_check_guarded()
	_check_pillar()
	_check_shrine()
	_check_struck()
	_check_metal()
	_check_rumble()
	_check_last_blow()
	for n: Node in [_feel, _foe, _other]:
		n.get_parent().remove_child(n)
		n.free()
	return failures


## The pose of a blow that bit is held where it is seen: its frame stays longer by as much as it weighs, no frame after it is left out, and the picture
## ends with the action, whose own ticks are what they were.
func _check_pose() -> void:
	for row: Array in [["a sword", &"sword_t1", RigData.Anim.SWORD], ["a sickle", &"sickle_t1", RigData.Anim.SICKLE],
			["a pickaxe", &"pickaxe_t1", RigData.Anim.PICKAXE], ["with an empty hand", &"", RigData.Anim.MAGIC]]:
		for ticks: int in [0, Config.HITSTOP_TICKS, 6]:
			var was: PackedInt32Array = _frames_of(row, 0, -1)
			var now: PackedInt32Array = _frames_of(row, ticks, -1)
			var land: int = _lands(row)
			var f: int = land / Config.ACTION_FRAME_TICKS
			var what: String = "%s, held %d" % [row[0], ticks]
			check_eq(now.size(), was.size(), "%s: as long as ever" % what)
			check(now.slice(0, land + Config.ACTION_FRAME_TICKS) == was.slice(0, land + Config.ACTION_FRAME_TICKS), "%s: the same up to where the blow's frame would go" % what)
			check_eq(now.count(f), Config.ACTION_FRAME_TICKS + ticks, "%s: the blow's frame, ticks" % what)
			for i: int in range(1, now.size()):
				check(now[i] == now[i - 1] or now[i] == now[i - 1] + 1, "%s: no frame is left out (%s)" % [what, now])
			check_eq(now[-1], was[-1], "%s: to its last frame" % what)
	var sword: Array = ["a sword", &"sword_t1", RigData.Anim.SWORD]
	check(_frames_of(sword, 4, 20).count(3) == Config.ACTION_FRAME_TICKS + 4, "a guest's, who hears of it later: the frame he is at then")
	check(_frames_of(sword, 4, 46).size() == Player.action_ticks(RigData.Anim.SWORD), "at its very end: no longer for that")


## A tall figure stops in the very picture in which its blow lands, with all of the band that leaves, for as long as what it struck shudders; then the rest goes by
## the faster, nothing of it left out, and ends with the action. Who strikes nobody is seen as ever.
func _check_tall_pose() -> void:
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	for row: Array in [["paladin", &"sword_t1", RigData.Anim.SWORD, "sword", 2], ["herbalist", &"sickle_t1", RigData.Anim.SICKLE, "sickle", 2], ["miner", &"pickaxe_t1", RigData.Anim.PICKAXE, "pickaxe", 3]]:
		var class_id: String = row[0]
		var move: String = row[3]
		var in_it: int = row[4]
		var of: Dictionary = T.said({"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], move: [8, 0.0, 0.0]})
		of["anims"][move]["lands"] = float(in_it)
		TallSheet._known[class_id] = TallSheet.made(T.picture(of), of, "test")
		for holds: int in [0, 4, 6]:
			for late: int in [0, 5]:
				var p: Player = Player.new()
				p.setup(C.open_world(Vector2i(40, 30)), class_id, AT)
				add_node(p)
				p.character.be_tall(true)
				p.character.tall.set_process(false)
				p.action_item = row[1]
				p.action_anim = row[2]
				var all: int = Player.action_ticks(p.action_anim)
				var struck: int = p.landing_tick() + late
				var ticks: PackedInt32Array = []
				var whole: int = 0
				var lands: int = 0
				for t: int in all:
					p.action_tick = t
					if holds > 0 and t == struck:
						p.hold_pose(holds)
					p._sync_view()
					p.character.tall.show_now()
					ticks.append(p.character.tick)
					whole += 1 if p.swing_arc.visible and p.swing_arc.step == 0 else 0
					lands += 1 if p.character.tall._shown == in_it else 0
				var what: String = "%s, held %d, %d after it landed" % [class_id, holds, late]
				check_eq(ticks.slice(0, struck), PackedInt32Array(range(struck)), "%s: the same till then" % what)
				check_eq(ticks.count(struck), 1 + holds, "%s: and there it stops" % what)
				for i: int in range(1, all):
					check(ticks[i] - ticks[i - 1] in [0, 1, 2], "%s: nothing is left out (%s)" % [what, ticks])
				check(ticks[-1] >= all - 2, "%s: to its end (%d)" % [what, ticks[-1]])
				if late == 0:
					check_eq(whole, SwingArc.STEP_TICKS + holds, "%s: the whole band, ticks" % what)
					check(lands > holds, "%s: in the picture of its blow (%d)" % [what, lands])
				p.get_parent().remove_child(p)
				p.free()
	TallSheet._known = known


func _lands(row: Array) -> int:
	var item: StringName = row[1]
	var anim: int = row[2]
	return Config.ACTION_FRAME_TICKS * 2 if item.is_empty() else Player.impact_tick_of(item, anim)


## The frame his picture shows at each tick of an action, whose blow is felt at tick `at` (-1: as it lands) and holds for `ticks`. Twice over: the second time
## he strikes nobody.
func _frames_of(row: Array, ticks: int, at: int) -> PackedInt32Array:
	var p: Player = add_node(Player.new()) as Player
	p.action_item = row[1]
	p.action_anim = row[2]
	var first: PackedInt32Array = []
	var second: PackedInt32Array = []
	for again: bool in [false, true]:
		for t: int in Player.action_ticks(p.action_anim):
			p.action_tick = t
			if not again and ticks > 0 and t == (_lands(row) if at < 0 else at):
				p.hold_pose(ticks)
			p._sync_view()
			(second if again else first).append(p.character.frame)
	var plain: PackedInt32Array = []
	for t: int in Player.action_ticks(p.action_anim):
		plain.append(t / Config.ACTION_FRAME_TICKS)
	check(second == plain, "%s: the next swing is as it always was (%s)" % [row[0], second])
	p.free()
	return first


## Whose a blow was, and how he struck: what stands on the foe. His pose holds for it; a guest's while his swing is fresh.
func _check_whose() -> void:
	var p: Player = Player.new()
	var me: int = p.get_instance_id()
	for how: HereticSim.Struck in HereticSim.Struck.values() as Array[HereticSim.Struck]:
		check_eq(Feel.own_blow(p, me, how), how, "his own, %d" % how)
		for by: int in [me + 1, 0, -1]:
			check_eq(Feel.own_blow(p, by, how), -1, "another's, nobody's, one a guest's machine knows nothing of (%d)" % by)
	check_eq(Feel.own_blow(null, me, HereticSim.Struck.BY_HAND), -1, "nobody here")
	for row: Array in [[0, 4], [Config.OWN_HIT_TICKS, 4], [Config.OWN_HIT_TICKS + 1, 0], [18, 0]]:
		p._land_age = row[0]
		for guest: bool in [false, true]:
			Feel.guess = func(_feet: Vector2) -> Vector2: return Vector2.INF
			if not guest:
				Feel.guess = Callable()
			p._hold = 0
			Feel._hold(p, 4)
			check_eq(p._hold, row[1] if guest else 4, "his pose, %d ticks after his swing came down (a guest: %s)" % [p._land_age, guest])
	# a guest's that held as his blade came down does not again as the word of it comes, and the next one may
	Feel.guess = func(_feet: Vector2) -> Vector2: return Vector2.INF
	p.action_item = &"sword_t1"
	p.action_anim = RigData.Anim.SWORD
	p.action_tick = p.landing_tick()
	p.hold_pose(4)
	p._hold = 0
	p.action_tick += Config.OWN_HIT_TICKS
	Feel._hold(p, 4)
	check(p.pose_held() and p._hold == 0, "a guest's pose holds once for a blow")
	p._let_go()
	Feel._hold(p, 4)
	check(p.pose_held() and p._hold == 4, "and once for the next")
	Feel.guess = Callable()
	p.free()
	check(Feel.jitter(Config.HITSTOP_TICKS + 1).length() == 2.0 and Feel.jitter(Config.HITSTOP_TICKS).length() == 1.0 and Feel.jitter(0) == Vector2.ZERO, "wide, then narrow, then still")
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	var weight: Array = Config.BLOW_WEIGHTS[HereticSim.Struck.AFAR]
	var hit: float = weight[0]
	var kill: float = weight[1]
	for i: int in 5:
		PlayerCamera.raise_trauma(hit)
	check_eq(cam.felt(), hit, "five at once shake as one")
	PlayerCamera.add_trauma(Config.SHAKE_HURT)
	PlayerCamera.raise_trauma(kill)
	check_eq(cam.felt(), Config.SHAKE_HURT, "and nothing where more shakes already")
	PlayerCamera.add_trauma(Config.SHAKE_OWN_HIT, Config.SHAKE_OWN_KILL)
	check_eq(cam.felt(), Config.SHAKE_HURT, "nor by hand")
	cam.trauma = 0.0
	for i: int in 3:
		PlayerCamera.add_trauma(Config.SHAKE_OWN_HIT, Config.SHAKE_OWN_KILL)
	check_eq(cam.trauma, Config.SHAKE_OWN_KILL, "three in one swing as much as one killed, no more")
	for share: float in [0.5, 0.0] as Array[float]:  # GameSettings.shake
		PlayerCamera.shake_share = share
		cam.trauma = 0.0
		cam.raised = 0.0
		PlayerCamera.raise_trauma(0.4)
		check_eq(cam.felt(), 0.4 * share, "%.1f of the shake a hit from afar has" % share)
		for i: int in 5:
			PlayerCamera.add_trauma(Config.SHAKE_OWN_HIT, Config.SHAKE_OWN_KILL)
		check_eq(cam.felt(), Config.SHAKE_OWN_KILL * share, "and of what many have in all")
	PlayerCamera.shake_share = 1.0
	_check_weights()
	var most: int = Config.POISON_DAMAGE[-1]
	var under: float = Config.BOSS["exposed_damage_pct"]
	check(Feel.poison_tick(true, most) and not Feel.poison_tick(true, most + 1), "the strongest poison's loss is taken for its tick, a greater one is a blow's")
	check(Feel.poison_tick(true, ceili(most * under / 100.0), under) and not Feel.poison_tick(false, 1, under), "on a leader the debris laid open: that much more")
	cam.get_parent().remove_child(cam)
	cam.free()


## A blow weighs no less than the lighter kind's: a basic one, keys 1 and 2, R, the choice skill; by hand and from afar each. No slide leaves the tile.
func _check_weights() -> void:
	for row: Array in [[HereticSim.Struck.BY_HAND, HereticSim.Struck.HAND_SKILL], [HereticSim.Struck.AFAR, HereticSim.Struck.AFAR_SKILL], [HereticSim.Struck.AFAR_SKILL,
			HereticSim.Struck.SIGNATURE], [HereticSim.Struck.SIGNATURE, HereticSim.Struck.CAST]]:
		var light: Array[float] = []
		var heavy: Array[float] = []
		light.assign(Config.BLOW_WEIGHTS[row[0]])
		heavy.assign(Config.BLOW_WEIGHTS[row[1]])
		for i: int in light.size():
			check(light[i] <= heavy[i], "%s to %s: %s, %s" % [row[0], row[1], light, heavy])
		check(light[2] < heavy[2] and light[0] < heavy[0] and heavy[4] < Config.TILE, "the foe shudders longer, the ground too")
	check_eq(Config.BLOW_WEIGHTS.size(), HereticSim.Struck.size(), "every kind of blow weighs something")
	var most: Array[float] = []
	most.assign(Config.BLOW_WEIGHTS[HereticSim.Struck.CAST])
	for how: HereticSim.Struck in [HereticSim.Struck.BY_HAND, HereticSim.Struck.HAND_SKILL] as Array[HereticSim.Struck]:
		var one: Array[float] = []
		one.assign(Config.BLOW_WEIGHTS[how])
		for i: int in [0, 1, 2, 4] as Array[int]:  # all but the pose, which only the hands hold
			check(one[i] < most[i], "by hand (%d) less than a choice skill (%d)" % [how, i])


## A guest's machine knows a loss for his own by where and when his own came down.
func _check_guest() -> void:
	var nc: NetCombat = NetCombat.new()
	nc.local_slot = 1
	for row: Array in [[1, Arena.BurstKind.HOLY, 100, HereticSim.Struck.AFAR_SKILL, "his own light"], [1, Arena.BurstKind.ROCKS, 100, HereticSim.Struck.SIGNATURE, "his own rocks"],
			[1, Arena.BurstKind.RAIN, 100, HereticSim.Struck.AFAR, "his third arrow, which borrows the rain's picture", NetProtocol.BURST_BLOW], [2, Arena.BurstKind.HOLY, 100, -1, "another's"], [1, Arena.BurstKind.TAUNT, 100, -1, "no blow"],
			[1, Arena.BurstKind.SWEEP, 100, HereticSim.Struck.HAND_SKILL, "his sweep"], [1, Arena.BurstKind.CRUSH, 100, HereticSim.Struck.AFAR, "his third blow, which borrows the crush's", NetProtocol.BURST_BLOW],
			[1, Arena.BurstKind.ROCKS, 98, -1, "one the state before told of"], [1, Arena.BurstKind.ROCKS, 104, -1, "one the next will tell of"]]:
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.BURST
		e.owner = row[0]
		e.sub = row[1]
		e.tick = row[2]
		e.pos = AT
		e.radius = 24.0
		e.flags = row[5] if row.size() > 5 else 0
		nc._own_blows.clear()
		nc._on_skill_event(e)
		var o: NetCombat.OwnBlow = nc._own_blow(AT + Vector2(20, 0), 99, 102)
		check_eq(-1 if o == null else int(o.how), row[3], str(row[4]))
		check(nc._own_blow(AT + Vector2(80, 0), 99, 102) == null, "%s, far from it" % row[4])
	nc._own_blows.clear()
	nc.struck_by_hand(NetCombat.OwnBlow.by_hand(AT, Vector2.RIGHT, Combat.attack_for(&"sword")), 100)
	var reach: float = Combat.attack_for(&"sword").reach
	for row: Array in [[Vector2(reach, 0), 99, true, "at the end of his sword"], [Vector2(reach + 12.0, 0), 99, true, "pushed on by it"], [Vector2(-3, 0), 99, true, "right where he is"],
			[Vector2(-reach, 0), 99, false, "behind him"], [Vector2(reach * 2.0 + 15.0, 0), 99, false, "far out of its reach"], [Vector2(reach, 0), 101, false, "one struck later"]]:
		var off: Vector2 = row[0]
		var since: int = row[1]
		var o: NetCombat.OwnBlow = nc._own_blow(AT + off, since, since + 3)
		check_eq(o != null, row[2], "by hand: %s" % row[3])
		check(o == null or o.how == HereticSim.Struck.BY_HAND and o.from == AT, "%s: from where he stood" % row[3])


func _slide(how: HereticSim.Struck = HereticSim.Struck.AFAR) -> float:
	return Config.BLOW_WEIGHTS[how][4]


## One struck down slides away from the blow over open ground (the picture only), and one that nobody struck, that grows there or that bursts does not.
func _check_falls() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.sim_position = AT
	var me: int = p.get_instance_id()
	for up: int in 2:  # where its feet are, over the line between two tiles
		C.wall(d, Aim.cell_of(AT + Vector2(-40, 0)) - Vector2i(0, up))
	var beside: float = float(Aim.cell_of(AT + Vector2(-40, 0)).x + 1) * Config.TILE + Config.FEET_HALF_WIDTH + 3.0  # its feet, 3 px off the wall
	for row: Array in [["east of him", AT + Vector2(24, 0), HereticSim.KNIFE, "", Vector2.RIGHT * _slide()], ["south of him", AT + Vector2(0, 24), HereticSim.KNIFE, "", Vector2.DOWN * _slide()],
			["3 px off a wall", Vector2(beside, AT.y), HereticSim.KNIFE, "", Vector2.LEFT * 3.0], ["a root", AT + Vector2(24, 0), HereticSim.ROOT, "", Vector2.ZERO],
			["one that bursts", AT + Vector2(24, 0), HereticSim.BLOATED, "", Vector2.ZERO], ["by poison", AT + Vector2(24, 0), HereticSim.KNIFE, "poison", Vector2.ZERO],
			["from above", AT + Vector2(24, 0), HereticSim.KNIFE, "rocks", Vector2.LEFT * _slide(HereticSim.Struck.SIGNATURE)], ["dead when first seen", AT + Vector2(24, 0), HereticSim.KNIFE, "late", Vector2.ZERO]]:
		var at: Vector2 = row[1]
		var kind: StringName = row[2]
		var why: String = row[3]
		var goes: Vector2 = row[4]
		var h: HereticSim = a.spawn_heretic(at, kind)
		var up: Vector2 = Vector2(0.0, Heretic.ROOT_SORT_UP_PX) if kind == HereticSim.ROOT else Vector2.ZERO
		h.hp = 1
		var view: Heretic = Heretic.new()
		view.data = d
		add_node(view)
		if why != "late":
			view.show_sim(h)
		match why:
			"poison":
				a.poison_heretic(h, 3, 600, me)
				while h.alive():
					a.step([])
			"rocks":
				a._land_strike(a.add_strike(Arena.StrikeKind.ROCKS, at + Vector2(12, 0), 30.0, 0, 9, 0, me))
			_:
				a.hit_heretic(h, 9, me)
		var fell: Vector2 = h.pos
		view.show_sim(h)
		check_eq(view.position + up, fell.round(), "%s: it falls where it was struck" % row[0])
		var most: float = 0.0
		for t: int in Config.HITSTOP_TICKS + Fall.TICKS:
			h.state_ticks = t + 1
			view.show_sim(h)
			most = maxf(most, (view.position + up).distance_to(fell))
		check((view.position + up).distance_to((fell + goes).round()) < 0.6, "%s: then goes %s (%s)" % [row[0], goes, view.position + up - fell])
		check(most <= goes.length() + 1.0 and most < Config.TILE, "%s: never a tile" % row[0])
		check_eq(h.pos, fell, "%s: in the rules it lies where it fell" % row[0])
		view.get_parent().remove_child(view)
		view.free()
		a.heretics.clear()
	check_eq(Fall.way(AT, -1, Vector2.INF, RigData.Dir.WEST), Vector2.RIGHT, "not told who: backwards")
	p.free()


## One that lives rocks back from the blow and stands again where it stood (the picture only), a blade swung level or aslant sends it aside as well, and what poison takes,
## what grows there and what a wall stands behind does not go.
func _check_rocks() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.setup(d, "paladin", AT)
	add_node(p)
	var me: int = p.get_instance_id()
	for up: int in 2:
		C.wall(d, Aim.cell_of(AT + Vector2(-40, 0)) - Vector2i(0, up))
	var beside: Vector2 = Vector2(float(Aim.cell_of(AT + Vector2(-40, 0)).x + 1) * Config.TILE + Config.FEET_HALF_WIDTH, AT.y)  # his back to the wall
	var far: float = _slide(HereticSim.Struck.BY_HAND) * Fall.ROCKS
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	var of: Dictionary = T.said({"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "sword": [6, 0.0, 0.0], "side": [6, 0.0, 0.0]})
	TallSheet._known["paladin"] = TallSheet.made(T.picture(of), of, "test")
	p.character.be_tall(true)
	var herd: Creatures = Creatures.new()
	herd.setup(d, 1, false)
	for row: Array in [["a cut", Vector2(24, 0), HereticSim.KNIFE, &"cut", HereticSim.Struck.BY_HAND, Vector2(far, 0).rotated(-Fall.ASLANT)], ["a level one", Vector2(24, 0), HereticSim.KNIFE, &"side", HereticSim.Struck.BY_HAND, Vector2(far, 0).rotated(Fall.ACROSS)],
			["a level one to the north", Vector2(0, -24), HereticSim.KNIFE, &"side", HereticSim.Struck.BY_HAND, Vector2(0, -far).rotated(Fall.ACROSS)],
			["a thrust he has no picture of", Vector2(24, 0), HereticSim.KNIFE, &"thrust", HereticSim.Struck.BY_HAND, Vector2(far, 0)], ["a skill", Vector2(24, 0), HereticSim.KNIFE, &"side", HereticSim.Struck.HAND_SKILL, Vector2(_slide(HereticSim.Struck.HAND_SKILL) * Fall.ROCKS, 0)],
			["one that will burst", Vector2(24, 0), HereticSim.BLOATED, &"cut", HereticSim.Struck.BY_HAND, Vector2(far, 0).rotated(-Fall.ASLANT)], ["what no blade strikes", Vector2(24, 0), HereticSim.KNIFE, &"", HereticSim.Struck.BY_HAND, Vector2(far, 0)], ["a root", Vector2(24, 0), HereticSim.ROOT, &"cut", HereticSim.Struck.BY_HAND, Vector2.ZERO],
			["against a wall", beside - AT, HereticSim.KNIFE, &"cut", HereticSim.Struck.BY_HAND, Vector2.ZERO], ["a deer", Vector2(24, 0), &"deer", &"side", HereticSim.Struck.BY_HAND, Vector2(far, 0).rotated(Fall.ACROSS)]]:
		var off_him: Vector2 = row[1]
		var at: Vector2 = AT + off_him
		var kind: StringName = row[2]
		var goes: Vector2 = row[5]
		p.strokes.shows = row[3]
		a.striking = row[4]
		var c: CreatureSim = herd.spawn(kind, at) if kind == &"deer" else null
		var h: HereticSim = a.spawn_heretic(at, kind) if c == null else null
		var beast: CreatureView = add_node(CreatureView.new()) as CreatureView if c != null else null
		var man: Heretic = add_node(Heretic.new()) as Heretic if h != null else null
		var view: Node2D = beast if c != null else man
		var up: Vector2 = Vector2(0.0, Heretic.ROOT_SORT_UP_PX) if kind == HereticSim.ROOT else Vector2.ZERO
		for t: int in Fall.ROCK_TICKS + 2:
			if t == 1:
				if c != null:
					c.hurt_by = me
					c.hurt_how = row[4]
					c.hp -= 1
				else:
					h.hurt_by = me
					h.hurt_how = row[4]
					h.hp -= 1
			if c != null:
				beast.data = d
				beast.show_sim(c)
			else:
				man.data = d
				man.show_sim(h)
			var off: Vector2 = view.position + up - at.round()
			if t == 0:
				check_eq(off, Vector2.ZERO, "%s: where it stands" % row[0])
			elif t <= Config.HITSTOP_TICKS:
				check(off.distance_to(goes) <= 0.8, "%s: goes %s as it is struck, tick %d (%s)" % [row[0], goes, t, off])
			else:
				check(off.length() <= goes.length() + 0.8, "%s: no farther (%s)" % [row[0], off])
		check_eq(view.position + up, at.round(), "%s: and stands there again" % row[0])
		check_eq(c.pos if c != null else h.pos, at, "%s: the rules know nothing of it" % row[0])
		view.get_parent().remove_child(view)
		view.free()
	a.striking = HereticSim.Struck.AFAR
	var ill: HereticSim = a.spawn_heretic(AT + Vector2(24, 0), HereticSim.KNIFE)
	var sick: Heretic = add_node(Heretic.new()) as Heretic
	sick.data = d
	a.poison_heretic(ill, 3, 600, me)
	sick.show_sim(ill)
	for t: int in 90:
		var was: int = ill.hp
		a._tick_poison(ill)
		sick.show_sim(ill)
		if ill.hp < was:
			check_eq(sick.position, ill.pos.round(), "poison does not shove it")
	check(ill.hp < ill.max_hp(), "setup: it was poisoned")
	p._sync_view()
	for row: Array in [["a knife", Vector2(20, 0), Vector2.LEFT], ["one from behind", Vector2(0, -20), Vector2.DOWN], ["fire under him", Vector2.INF, Vector2.ZERO], ["a blow right where he is", Vector2.ZERO, Vector2.ZERO]]:
		var from: Vector2 = row[1]
		var goes: Vector2 = row[2]
		p.vitals.reset()
		p._sync_view()
		p.take_hit(6, false, false, Element.Hit.NONE, AT + from if from.is_finite() else from)
		check(p.vitals.hurt_ticks > 0 and p.character.shoved.distance_to(MapCam.now.in_picture(goes)) < 0.01, "%s: he is sent %s (%s)" % [row[0], goes, p.character.shoved])
	TallSheet._known = known
	p.get_parent().remove_child(p)
	p.free()


## A blow a priest's shield took all of does not look like one that hurt: the shield flashes and not the body, shards fly off its ring on the striker's side, his pose
## held for half as long, no number and no shake. One that gets through the rest of it looks as ever.
func _check_held() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.sim_position = AT
	var me: int = p.get_instance_id()
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	var picture: Image = Feel.SHARD.get_image()
	for bit: Array in Feel.SHARDS:
		for look: Rect2 in bit:
			var px: int = 0
			for y: int in range(int(look.position.y), int(look.end.y)):
				for x: int in range(int(look.position.x), int(look.end.x)):
					var c: Color = picture.get_pixel(x, y)
					px += 1 if c.a > 0.0 else 0
					check(c.a == 0.0 or c.b > c.r and c.b > c.g, "a shard is violet through and through (%d, %d: %s)" % [x, y, c])
			check(px >= 3, "and there is something of it at %s (%d px)" % [look, px])
	for row: Array in [["his sword", Vector2(24, 0), me, HereticSim.Struck.BY_HAND, 2, Vector2.LEFT], ["his skill", Vector2(0, 24), me, HereticSim.Struck.HAND_SKILL, 3, Vector2.UP],
			["his arrow", Vector2(-90, 0), me, HereticSim.Struck.AFAR, 0, Vector2.RIGHT], ["another's blow", Vector2(24, 0), me + 1, HereticSim.Struck.BY_HAND, 0, Vector2.INF]]:
		var off_him: Vector2 = row[1]
		var by: int = row[2]
		var h: HereticSim = a.spawn_heretic(AT + off_him, HereticSim.KNIFE)
		h.shield = 16
		h.shield_ticks = 600
		var view: Heretic = add_node(Heretic.new()) as Heretic
		view.data = d
		view.show_sim(h)
		_clear()
		_feel._frame = -1
		p._hold = 0
		cam.trauma = 0.0
		cam.raised = 0.0
		a.striking = row[3]
		a.hit_heretic(h, 10, by)
		view.show_sim(h)
		check(h.hp == h.max_hp() and h.shield == 6, "%s: the shield takes it" % row[0])
		check(view.body.modulate == Color.WHITE and view.shield_fx.modulate == Heretic.SHIELD_FLASH, "%s: the shield flashes, not who is in it" % row[0])
		check(_numbers().is_empty() and cam.felt() == 0.0 and view.rig.position == Vector2.ZERO, "%s: no number, no shake, it stands still" % row[0])
		check_eq(p._hold, row[4], "%s: ticks his pose holds" % row[0])
		var side: Vector2 = row[5]
		var middle: Vector2 = h.pos - Vector2(0, Feel.BODY_UP)
		check(_feel.get_child_count() == Feel.SHARDS.size() and _feel.get_children().all(func(n: Node) -> bool: return n is Feel.Shard), "%s: a few shards" % row[0])
		for n: Node in _feel.get_children():
			var bit: Feel.Shard = n as Feel.Shard
			check(is_equal_approx(bit.start.distance_to(middle), Feel.HELD_RIM_PX) and (side == Vector2.INF or (bit.start - middle).dot(side) > 0.0),
				"%s: off the ring on his side of it (%s)" % [row[0], bit.start - middle])
			var from: Vector2 = bit.position
			bit._born -= Feel.HELD_MS / 2
			bit._process(0.0)
			check((bit.position - from).dot(bit.way) > Feel.HELD_FLY_PX / 2.0, "%s: they fly off it" % row[0])
			bit._born -= Feel.HELD_MS
			bit._process(0.0)
			check(bit.is_queued_for_deletion(), "%s: and are gone" % row[0])
		for t: int in Config.HIT_FLASH_TICKS:
			h.flash_ticks -= 1
			view.show_sim(h)
		check(view.shield_fx.modulate == Color.WHITE and _feel.played[&"foe_held"] > 0, "%s: then as before" % row[0])
		a.hit_heretic(h, 10, by)
		view.show_sim(h)
		check(view.body.modulate == Player.HIT_FLASH and _numbers().size() == 1, "%s: the next breaks it and gets through: it is hurt" % row[0])
		_owned_nodes.erase(view)
		view.get_parent().remove_child(view)
		view.free()
		a.heretics.clear()
	# A wall that takes a blow: his when he just swung beside it; a guest's machine asks whether his swing struck it. A tree's chip comes with the swing itself.
	var ground: Node2D = add_node(Node2D.new()) as Node2D
	var stone: Vector2i = Vector2i(p.sim_position / Config.TILE) + Vector2i(1, 0)
	for row: Array in [[false, 1, stone, false, true], [false, 18, stone, false, false], [true, 18, stone, false, true], [true, 1, stone + Vector2i(0, 1), false, false], [true, 1, stone, true, true],
			[true, 18, stone, true, false]]:
		var at: Vector2i = row[2]
		var wood: bool = row[3]
		Feel.digs = Callable()
		if row[0]:
			Feel.digs = func(c: Vector2i) -> bool: return c == stone
		p._land_age = row[1]
		_feel._chip_frame = -1
		_feel.played.erase(&"own_chip")
		Feel.chip(ground, at, wood)
		check_eq(_feel.played.has(&"own_chip"), row[4], "his own chip (a guest's machine %s, %d ticks after his swing, wood %s, his %s)" % [row[0], row[1], wood, at == stone])
	Feel.digs = Callable()
	_clear()
	_owned_nodes.erase(cam)
	cam.get_parent().remove_child(cam)
	cam.free()
	p.free()


## The horned one struck on its shield does not look struck (his "the front is no use, go round"): no red, no lean, no slide, no shake, a small star on the shield's
## side and a grey number. On its back it looks as any other, and where its rules are the same.
func _check_guarded() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var p: Player = Player.new()
	p.sim_position = AT
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	for front: bool in [true, false]:
		var h: HereticSim = a.spawn_heretic(AT + Vector2(24, 0), HereticSim.HORNED)
		h.facing = RigData.Dir.WEST if front else RigData.Dir.EAST
		var view: Heretic = add_node(Heretic.new()) as Heretic
		view.data = d
		view.show_sim(h)
		var stands: Array = [view.fable_anim, view.position]
		_clear()
		_feel._frame = -1
		p._hold = 0
		cam.trauma = 0.0
		cam.raised = 0.0
		a.striking = HereticSim.Struck.BY_HAND
		a.striking_from = p.sim_position
		a.hit_heretic(h, 14, p.get_instance_id())
		view.show_sim(h)
		var what: String = "its front" if front else "its back"
		check(h.state == HereticSim.State.HURT and h.max_hp() - h.hp == (7 if front else 14), "%s: the rules" % what)
		check_eq(view.body.modulate == Player.HIT_FLASH, not front, "%s: red" % what)
		check_eq([view.fable_anim, view.position] == stands, front, "%s: it stands as it stood (%s %s)" % [what, view.fable_anim, view.position - stands[1]])
		var stars: Array[Node] = _feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Spark)
		if check_eq([stars.size(), _numbers().size()], [1, 1], "%s: a star, a number" % what):
			var star: Feel.Spark = stars[0] as Feel.Spark
			check_eq(star.scale.x < 1.0, front, "%s: small" % what)
			check(star.start.x < h.pos.x - 3.0 or not front, "%s: on the shield's side (%s)" % [what, star.start - h.pos])
			check_eq(_numbers()[0].tone == Feel.Tone.WARDED, front, "%s: grey" % what)
		check_eq(p._hold, Config.BLOW_WEIGHTS[HereticSim.Struck.BY_HAND][3] / (2 if front else 1), "%s: ticks his pose holds" % what)
		check_eq(cam.felt() == 0.0, front, "%s: no shake" % what)
		for t: int in HereticSim.hurt_ticks() - 1:
			h.state_ticks += 1
			h.flash_ticks = maxi(h.flash_ticks - 1, 0)
			view.show_sim(h)
			if (view.fable_anim == "hurt") == front:
				fail("%s: %s, %d ticks on" % [what, view.fable_anim, t])
				break
		a.hit_heretic(h, 999, p.get_instance_id())
		view.show_sim(h)
		check(not h.alive() and view.fable_anim == "death", "%s: it dies as any other" % what)
		_owned_nodes.erase(view)
		view.get_parent().remove_child(view)
		view.free()
		a.heretics.clear()
	a.striking_from = Vector2.INF
	_owned_nodes.erase(cam)
	cam.free()
	p.free()


## The live numbers, the oldest first.
func _numbers() -> Array[Feel.Number]:
	var out: Array[Feel.Number] = []
	for c: Node in _feel.get_children():
		if c is Feel.Number:
			out.append(c as Feel.Number)
	return out


func _said() -> Array:
	return _numbers().map(func(n: Feel.Number) -> String: return n.text)


## Where a chip flies off the rock in the turned look: the side that is seen, not the middle of its top.
func _check_face() -> void:
	var d: WorldData = WorldData.new(Vector2i(12, 12))
	var c: Vector2i = Vector2i(5, 5)
	for at: Vector2i in [c, c + Vector2i(0, 1)] as Array[Vector2i]:
		d.set_value(WorldData.Layer.WALL, at, Walls.pack(Walls.KIND_STONE, 0))
	check_eq(Feel.face_of(d, c + Vector2i(0, 1), 2.0), Vector2(5.5, 8.0) * Config.TILE, "its south side, two tiles down")
	check_eq(Feel.face_of(d, c + Vector2i(0, 1), 1.0), Vector2(5.5, 7.0) * Config.TILE, "in a wide dungeon on its own edge")
	check_eq(Feel.face_of(d, c, 2.0), Vector2(6.0, 6.5) * Config.TILE, "rock before that: its east side")
	check_eq(Debris3D.depth_of(d, true), 2.0, "no wide dungeon: two")
	d.set_value(WorldData.Layer.WALL, c + Vector2i(1, 0), Walls.pack(Walls.KIND_STONE, 0))
	check_eq(Feel.face_of(d, c, 2.0), Vector2.INF, "and before both: neither")
	# a tree's off its bark, between its middle and the axe, in the turned look: beside the middle it lay on the ground behind the trunk
	var before: MapCam = MapCam.now
	var mid: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
	var p: Player = add_node(Player.new()) as Player
	p.local_input = false
	p.setup(d, "paladin", mid, RigData.Dir.EAST)
	for look: MapCam in [MapCam.MA, MapCam.OLD] as Array[MapCam]:
		MapCam.use(look)
		for way: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN] as Array[Vector2]:
			_clear()
			p.sim_position = mid + way * Config.TILE
			_feel._chip_frame = -1
			_feel._frame = -1
			Feel.chip(p, c, true)
			var s: Feel.Spark = _feel.get_child(_feel.get_child_count() - 1) as Feel.Spark
			check(s != null and s.modulate == Feel.CHIP_WOOD, "of wood")
			check(s != null and (s.feet.is_equal_approx(mid + way * Feel.BARK_PX)) == (look == MapCam.MA), "%s: a chip on the side of who swings from %s (%s)" % ["turned" if look == MapCam.MA else "as ever", way, s.feet - mid if s != null else Vector2.INF])
	MapCam.use(before)
	_clear()


func _clear() -> void:
	for n: Node in _feel.get_children():
		_feel.remove_child(n)
		n.free()


func _blow(who: Node2D, amount: int, at: Vector2 = AT, poison: bool = false, head: int = Feel.FOE_HEAD_UP) -> void:
	_feel._frame = -1  # as on a new frame (a few effects a frame)
	Feel.foe_hit(who, at, amount, false, poison, Feel.BODY_UP, head)


## As if `ms` went by: drawn once more, those that are over gone.
func _later(ms: int) -> void:
	for n: Feel.Number in _numbers():
		n._born -= ms
		n._last -= ms
		n.told -= 1
		n._process(ms / 1000.0)
		if n.is_queued_for_deletion():
			_feel.remove_child(n)


## How many pairs of the numbers are drawn on each other, once those that make way have done so (a tenth of a second).
func _covered() -> int:
	var all: Array[Feel.Number] = _numbers()
	var on: int = 0
	for n: Feel.Number in all:
		n._process(1.0)
	for i: int in all.size():
		for j: int in i:
			var off: Vector2 = (all[i].position - all[j].position).abs()
			on += int(off.x < (all[i].wide + all[j].wide) / 2.0 - 1.0 and off.y < Config.NUMBER_LINE_PX - 1.5)
	return on


func _check_joined() -> void:
	for cut: int in [4, 5, 7, 6]:
		_blow(_foe, cut)
		_later(190)
	check_eq(_said(), ["22"], "four cuts of a flurry: one number")
	check(_numbers()[0].modulate.a == 1.0, "760 ms after the first of them it is still whole")
	_blow(_other, 3)
	check_eq(_said(), ["22", "3"], "another foe in the same place: its own")
	_later(Config.NUMBER_STAYS_MS)
	check_eq(_said(), ["3"], "then it goes")
	_clear()
	_blow(_foe, 9)
	_later(400)
	_blow(_foe, 9)
	check_eq(_said(), ["9", "9"], "the fastest ordinary blows: each its own")
	_clear()
	_blow(_foe, 9)
	_blow(_foe, 2, AT, true)
	_blow(_foe, 9, AT + Vector2(40, 0))
	check_eq(_said(), ["9", "2", "9"], "the poison's is another number, and so is a blow on it far from there")
	_clear()
	for i: int in 12:
		_blow(_foe, 1)
		_later(95)
	check_eq(_said(), ["11", "1"], "blows without end: a new number every %d ms" % Config.NUMBER_JOIN_MOST_MS)
	_clear()


func _check_apart() -> void:
	_blow(_foe, 9)
	_later(400)
	_blow(_foe, 8)
	_later(100)
	var both: Array[Feel.Number] = _numbers()
	check(_covered() == 0 and both[0].position.y < both[1].position.y and both[1].pushed == 0.0, "the one before goes up a line, the new one starts over the head")
	_clear()
	_blow(_other, 7, AT + Vector2(0, 4))
	_blow(_foe, 9, AT)
	_later(100)
	both = _numbers()
	check(_covered() == 0 and both[1].position.y < both[0].position.y and both[0].pushed == 0.0, "of two foes hit at once the one behind has the upper number")
	_clear()
	_blow(_foe, 7, AT)
	_later(250)
	_blow(_other, 9, AT - Vector2(0, 10))
	for i: int in 4:
		_later(100)
		check(_covered() == 0 and _numbers()[-1].pushed == 0.0, "the foe behind is hit 250 ms after the one before it: apart after %d ms, the new one over its head" % (100 * (i + 1)))
	_clear()
	_check_sinks()


## One that starts under the feet (Heretic._number_up below 0: the foe right before the player) sinks, and goes down out of the next one's way.
func _check_sinks() -> void:
	const UNDER: int = -16
	_blow(_foe, 9, AT, false, UNDER)
	_later(1)
	var from: float = _numbers()[0].position.y
	_later(300)
	check(from >= AT.y - UNDER and _numbers()[0].position.y > from and _numbers()[0].position.y <= AT.y - UNDER + Config.NUMBER_SINK_PX, "it starts under his feet and sinks (%.0f, %.0f)" % [from, _numbers()[0].position.y])
	_later(100)
	_blow(_foe, 8, AT, false, UNDER)
	for i: int in 3:
		_later(80)
		check(_covered() == 0 and _numbers()[0].position.y > _numbers()[1].position.y and _numbers()[1].pushed == 0.0, "the one before goes down a line, the new one starts at his feet")
	_clear()
	# two at once: his who stands in front stays, wherever either starts (rows of bars start both on one line)
	var two: Array[Feel.Number] = []
	for behind: int in [UNDER, UNDER - 6, UNDER - 8]:
		for turn: bool in [true, false]:
			for front: bool in [turn, not turn] as Array[bool]:
				_blow(_foe if front else _other, 9, AT if front else AT - Vector2(0, 6), false, UNDER if front else behind)
			_later(100)
			two = _numbers()
			var his: Feel.Number = two[0] if turn else two[1]
			var other: Feel.Number = two[1] if turn else two[0]
			check(_covered() == 0 and his.pushed == 0.0 and other.pushed < 0.0 and other.pushed > -Config.NUMBER_LINE_PX * 2.0 and other.position.y > his.position.y,
				"of two that sink at once the front one's is the nearer (%d: %s, %s)" % [behind, his.pushed, other.pushed])
			_clear()
	# one that sinks and one that rises toward it: whoever makes way, it does not go past the other
	for apart: int in [30, 40, 50, 60]:
		for first: bool in [true, false]:
			for wait: int in [0, 150]:
				_blow(_foe if first else _other, 7, AT if first else AT + Vector2(0, UNDER * -1 + apart), false, UNDER if first else 0)
				_later(wait)
				_blow(_other if first else _foe, 7, AT + Vector2(0, UNDER * -1 + apart) if first else AT, false, 0 if first else UNDER)
				_later(100)
				two = _numbers()
				check(_covered() == 0 and absf(two[0].pushed) + absf(two[1].pushed) < Config.NUMBER_LINE_PX * 2.0,
					"%d px between one that sinks and one that rises, %d ms apart: %s, %s" % [apart, wait, two[0].pushed, two[1].pushed])
				check((two[0].position.y < two[1].position.y) == first, "neither goes past the other")
				_clear()
	# one over another foe's head, on the way of one that sinks: each its own way
	for first: bool in [true, false]:
		for who: Node2D in ([_foe, _other] if first else [_other, _foe]) as Array[Node2D]:
			_blow(who, 7, AT if who == _foe else AT + Vector2(0, 50), false, UNDER if who == _foe else Feel.FOE_HEAD_UP)
			_later(60)
		for i: int in 5:
			_later(100)
			check(_covered() == 0, "one that sinks and one that rises on one spot: apart after %d ms" % (100 * (i + 1)))
		_clear()


func _check_crowd() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var most: int = 0
	var on: int = 0
	for i: int in 60:
		var who: Node2D = add_node(Node2D.new()) as Node2D
		_blow(who, rng.randi_range(1, 130), AT + Vector2(rng.randi_range(-40, 40), rng.randi_range(-30, 30)))
		who.get_parent().remove_child(who)
		who.free()
		if i % 3 == 2:
			_later(120)
			most = maxi(most, _numbers().size())
			on += _covered()
	check(most >= 15 and on == 0, "a crowd with %d numbers at once: %d pairs drawn on each other" % [most, on])
	_clear()


## The spark of full size on a foe is the hollow one: from its second frame on nothing is drawn within 3 px of its middle.
func _check_sparks() -> void:
	_blow(_foe, 9)
	var spark: Feel.Spark = _feel.get_child(0) as Feel.Spark
	var src: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/03-pixel/fable-hit-star/hit_star_f01.png")
	if check(spark != null and spark.texture == Feel.STAR and spark.texture.get_size() == Feel.SPARK.get_size(), "a foe that is struck: the star, on the other's grid"):
		check_eq(FileAccess.get_md5(spark.texture.resource_path), FileAccess.get_md5(src), "a byte copy of fable-hit-star")
		var cell: Vector2i = Vector2i(spark.texture.get_size()) / Feel.SPARK_GRID
		var picture: Image = spark.texture.get_image()
		for frame: int in range(1, Feel.SPARK_FRAMES):
			var at: Vector2i = Vector2i(frame % Feel.SPARK_GRID.x, frame / Feel.SPARK_GRID.x) * cell + Vector2i(Feel.SPARK_ORIGIN)
			check(picture.get_region(Rect2i(at - Vector2i(3, 3), Vector2i(7, 7))).is_invisible(), "frame %d: its middle is empty" % frame)
	_clear()
	_check_fine_star()


## Where the picture is of whole dots the star is another: twice as fine, and as large, as bright at the moment of the blow and as empty after it.
func _check_fine_star() -> void:
	var src: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/03-pixel/fable-hit-star/hit_star_fine_f01.png")
	check_eq(FileAccess.get_md5(Feel.STAR_FINE.resource_path), FileAccess.get_md5(src), "a byte copy of fable-hit-star's fine one")
	check_eq(FileAccess.get_md5(Feel.STAR_SMALL.resource_path), FileAccess.get_md5(src.replace("hit_star_fine", "hit_star_small")), "and of its small one")
	check_eq(Feel.STAR_SMALL.get_size(), Feel.SPARK.get_size(), "which is on SPARK's own grid")
	_check_face()
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var small: Feel.Spark = _feel._spark(Vector2(40, 40), Feel.CHIP_STONE, Feel.HURT_SCALE)
		if check(small != null, "a chip's spark"):
			check(small.texture == (Feel.STAR_SMALL if look.dotted else Feel.SPARK), "a chip's: a star there, not the disc that turns into a wheel")
			check(is_equal_approx(small.scale.x, Feel.as_dots() if look.dotted else Feel.HURT_SCALE) and small.offset == -Feel.SPARK_ORIGIN, "a px of it is a dot there")
		_clear()
	MapCam.use(MapCam.OLD)
	if not check(Feel.STAR_FINE.get_size() == Feel.STAR.get_size() * Feel.FINE, "on the same grid"):
		return
	var old: Image = Feel.STAR.get_image()
	var fine: Image = Feel.STAR_FINE.get_image()
	var cell: Vector2i = Vector2i(Feel.STAR.get_size()) / Feel.SPARK_GRID
	for f: int in Feel.SPARK_FRAMES:
		var at: Vector2i = Vector2i(f % Feel.SPARK_GRID.x, f / Feel.SPARK_GRID.x) * cell
		var was: Image = old.get_region(Rect2i(at, cell))
		var now: Image = fine.get_region(Rect2i(at * Feel.FINE, cell * Feel.FINE))
		if f < 2:
			check(_light(now) >= _light(was) * Feel.FINE * Feel.FINE, "frame %d gives no less light (%.0f, was %.0f)" % [f, _light(now), _light(was) * Feel.FINE * Feel.FINE])
			check(now.get_used_rect().size >= was.get_used_rect().size * Feel.FINE - Vector2i(2, 2), "frame %d is no smaller (%s)" % [f, now.get_used_rect().size])
		if f > 0:
			check(now.get_region(Rect2i((Vector2i(Feel.SPARK_ORIGIN) - Vector2i(3, 3)) * Feel.FINE, Vector2i(7, 7) * Feel.FINE)).is_invisible(), "frame %d of it: its middle is empty" % f)
	MapCam.use(MapCam.MA)
	_blow(_foe, 9)
	var spark: Feel.Spark = _feel.get_child(0) as Feel.Spark
	if check(spark != null and spark.texture == Feel.STAR_FINE, "a foe that is struck there: the fine star"):
		check(spark.scale * Feel.FINE == Vector2.ONE and (spark.offset * spark.scale).is_equal_approx(-Feel.SPARK_ORIGIN), "as large, on the same middle")
	for high: float in [540.0, 640.0] as Array[float]:  # a window of 16:9, one of 3:2
		MapCam.dots = high
		_clear()
		_blow(_foe, 9)
		spark = _feel.get_child(0) as Feel.Spark
		check((spark.scale * MapCam.MA.letter(high)).is_equal_approx(Vector2.ONE) and spark.offset == -Feel.SPARK_ORIGIN * Feel.FINE, "a picture %d dots high: each of its px is a dot, its middle where it was" % int(high))
	MapCam.dots = 540.0
	_clear()
	_feel._frame = -1
	_feel._struck(AT, Vector2i.RIGHT, false)
	_feel._struck(AT, Vector2i.RIGHT, true)
	var struck: Feel.Struck = _feel.get_child(0) as Feel.Struck
	var keep: Rect2 = Feel.STRUCK[Vector2i.RIGHT]
	check(struck.texture == Feel.STAR_FINE and struck.region_rect == Rect2(keep.position * Feel.FINE, keep.size * Feel.FINE) and (struck.offset * struck.scale).is_equal_approx(keep.position - Feel.SPARK_ORIGIN),
		"struck there: the same rays of it, where they were (%s)" % struck.region_rect)
	var oath: Feel.Struck = _feel.get_child(1) as Feel.Struck
	check(oath.texture == Feel.OATH and oath.scale == Vector2.ONE and oath.material == SkillVfx.look(Feel.OATH) and not oath.use_parent_material, "the oath's cross: its own picture, cut finer")
	_clear()
	_feel._bit(AT, Feel.BODY_UP, Vector2.UP, Color.WHITE)
	var bit: Feel.Shard = _feel.get_child(0) as Feel.Shard
	var part: Rect2 = Feel.MAIL_BITS[0]
	check(bit.texture == Feel.STAR_FINE and bit.region_rect == Rect2(part.position * Feel.FINE, part.size * Feel.FINE) and not fine.get_region(Rect2i(bit.region_rect)).is_invisible(),
		"a bit off his armour: the same piece of it (%s)" % bit.region_rect)
	check(bit.scale * Feel.FINE == Vector2.ONE, "as large")
	check(not fine.get_region(Rect2i(Rect2(Feel.MAIL_BITS[1].position * Feel.FINE, Feel.MAIL_BITS[1].size * Feel.FINE))).is_invisible(), "and what is left of it is not nothing")
	_clear()
	_feel._frame = -1
	_feel._shards(AT, Vector2.RIGHT)
	var off: Feel.Shard = _feel.get_child(0) as Feel.Shard
	check(off.texture == Feel.SHARD and off.material == SkillVfx.look(Feel.SHARD) and not off.use_parent_material, "a bit off a shield: its own picture, cut finer")
	_clear()
	MapCam.use(MapCam.OLD)


func _light(picture: Image) -> float:
	var sum: float = 0.0
	for y: int in picture.get_height():
		for x: int in picture.get_width():
			var c: Color = picture.get_pixel(x, y)
			sum += c.get_luminance() * c.a
	return sum


## A heretic's number starts just over what is over its head: its own bar, however tall its kind stands, or the marks and the name over that.
func _check_heads() -> void:
	for kind: StringName in Heretic.STAND_TOPS:
		for crowned: bool in [false, true] as Array[bool]:
			var h: HereticSim = HereticSim.new()
			h.kind = kind
			h.hp = h.max_hp()
			h.pos = AT
			var view: Heretic = add_node(Heretic.new()) as Heretic
			if crowned:
				h.slow_ticks = 60
				h.slow_pct = 50
			view.show_sim(h)
			var top: float = view.bar.position.y - 2.0
			if crowned:
				view.show_trick("x", true)
				top = view.trick_name.position.y + HeadName.TOP_Y
				check(not view.marks.shown.is_empty() and top < view.bar.position.y - UiText.LINE - EffectMarks.FABLE_SIZE, "setup: %s has a mark and a name over its bar" % kind)
			h.hp -= 5
			_feel._frame = -1
			view.show_sim(h)
			var over: float = view.position.y + top - _numbers()[0].start.y if _numbers().size() == 1 else INF
			check(over == Feel.OVER_HEAD_PX, "%s%s: its number starts %.0f px over it" % [kind, " with a mark and a name" if crowned else "", over])
			view.get_parent().remove_child(view)
			view.free()
			_clear()


## A blow on a player: the mark is on the side it came from, over the middle where nothing says which; it shakes by what it took and many never add up; of one his
## oath took part of its cross is seen, and he is hurt all the same.
func _check_struck() -> void:
	var star: Image = Feel.STAR.get_image()
	var cell: Vector2i = star.get_size() / Feel.SPARK_GRID
	for side: Vector2i in Feel.STRUCK:
		var keep: Rect2i = Rect2i(Feel.STRUCK[side])
		check(Rect2i(Vector2i.ZERO, cell).encloses(keep), "%s: within one frame of the star" % side)
		for f: int in Feel.SPARK_FRAMES:
			var px: int = 0
			for y: int in range(keep.position.y, keep.end.y):
				for x: int in range(keep.position.x, keep.end.x):
					px += int(star.get_pixelv(Vector2i(f % Feel.SPARK_GRID.x, f / Feel.SPARK_GRID.x) * cell + Vector2i(x, y)).a > 0.0)
			check(px >= 4, "%s, frame %d: something of it is there (%d px)" % [side, f, px])
	var cross: Rect2i = Feel.OATH.get_image().get_region(Rect2i(Rect2(Feel.OATH_CELL.position + Vector2(Feel.OATH.get_height() * Feel.OATH_FRAMES[0], 0),
		Feel.OATH_CELL.size))).get_used_rect()
	check(cross.size.x >= 16 and Vector2(cross.get_center()).distance_to(Feel.OATH_ORIGIN) <= 1.5, "the oath's cross, on its middle (%s)" % cross)
	for class_id: String in Config.CLASSES:  # he flashes as red as the rays are: over him they are not seen
		var sheet: Image = (load("res://art/fable/body_f02_%s_hurt.png" % class_id) as Texture2D).get_image()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var keep: Rect2i = Rect2i(Feel.STRUCK[side])
			var all: int = 0
			var over: int = 0
			for y: int in range(keep.position.y, keep.end.y):
				for x: int in range(keep.position.x, keep.end.x):
					if star.get_pixel(x, y).a == 0.0:
						continue
					all += 1
					var at: Vector2i = Vector2i(Vector2(x, y) - Feel.SPARK_ORIGIN + Vector2(side) * Feel.STRUCK_OFF) - Vector2i(0, Feel.BODY_UP) + RigData.FRAME_ORIGIN
					for frame: int in sheet.get_width() / 32 * RigData.ROWS if Rect2i(0, 0, 32, 32).has_point(at) else 0:
						if sheet.get_pixelv(at + Vector2i(frame % (sheet.get_width() / 32), frame / (sheet.get_width() / 32)) * 32).a > 0.0:
							over += 1
							break
			check(over * 3 <= all, "%s, struck from %s: clear of the body (%d of %d px over it)" % [class_id, side, over, all])
	var d: WorldData = C.open_world(Vector2i(60, 40))
	var p: Player = Player.new()
	p.local_input = false
	p.setup(d, "paladin", AT)
	p.skills_on = true
	add_node(p)
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	var middle: Vector2 = AT - Vector2(0, Feel.BODY_UP)
	var hit: Callable = func(amount: int, from: Vector2) -> Feel.Struck:
		for n: Node in _feel.get_children():
			_feel.remove_child(n)
			n.free()
		_feel._frame = -1
		p.vitals.reset()
		p._sync_view()
		cam.trauma = 0.0
		p.take_hit(amount, true, false, Element.Hit.BLOW, from)
		var marks: Array[Node] = _feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Struck)
		return marks[0] as Feel.Struck if marks.size() == 1 else null
	for oath: bool in [false, true]:
		p.skills.ward_pct = 50 if oath else 0
		p.skills.ward_ticks = 100 if oath else 0
		for k: int in 16:
			var way: Vector2 = Vector2.from_angle(k * TAU / 16.0 + 0.05)
			var m: Feel.Struck = hit.call(12, AT + way * 24.0)
			var what: String = "%d of 16 round%s" % [k, ", under his oath" if oath else ""]
			if not check(m != null and m.oath == oath, "%s: one mark" % what):
				continue
			check(Vector2(m.side).normalized().dot(way) > cos(PI / 8.0) - 0.05 and (m.start - middle).normalized().dot(way) > 0.85, "%s: where it came from (%s, %s)" % [what,
				m.side, m.start - middle])
			check(p.vitals.flash_ticks > 0 and p.vitals.hp == Config.PLAYER_HP_MAX - (6 if oath else 12), "%s: and his body is hurt" % what)
			check(p.struck_from == Vector2.INF, "%s: told for that blow alone" % what)
		var none: Feel.Struck = hit.call(12, Vector2.INF)
		check(none != null and none.side == Vector2i.ZERO and none.start == middle, "from no side: over the middle")
	p.skills.ward_ticks = 0
	p.skills.ward_pct = 0
	cam.global_position = AT
	cam.force_update_scroll()
	_check_mail(p, hit)
	Feel.guess = func(_feet: Vector2) -> Vector2: return Vector2.INF
	var untold: Feel.Struck = hit.call(12, Vector2.INF)
	check(untold != null and untold.side == Vector2i.ZERO, "a guest's machine that cannot tell: the same")
	Feel.guess = func(feet: Vector2) -> Vector2: return feet + Vector2(-20, 0)
	var guessed: Feel.Struck = hit.call(12, Vector2.INF)
	check(guessed != null and guessed.side == Vector2i.LEFT, "one that can: from there")
	Feel.guess = Callable()
	var shakes: Array[float] = []
	for amount: int in [3, 7, 12, 22, 60]:
		hit.call(amount, AT)
		shakes.append(cam.trauma)
	check(shakes[0] == Feel.HURT_SHAKES.x and shakes[0] < shakes[1] and shakes[1] < shakes[2] and is_equal_approx(shakes[2], Config.SHAKE_HURT) and shakes[2] < shakes[3]
		and shakes[3] <= shakes[4] and shakes[4] == Feel.HURT_SHAKES.y, "the more it takes the more it shakes, a knife's as ever, between two ends (%s)" % [shakes])
	hit.call(9, AT)
	for i: int in 6:
		p.vitals.invuln_ticks = 0
		p.take_hit(9, true, false, Element.Hit.BLOW, AT + Vector2(20, 0))
	check(cam.trauma <= Feel.HURT_SHAKES.y, "six at once shake no more than one heavy (%.2f)" % cam.trauma)
	for n: Node in [p, cam]:
		n.get_parent().remove_child(n)
		n.free()


## Feel.MAIL: what he wears is heard and seen to take its part of a blow, only while it does; and only on himself. `hit`: a blow of so much from there.
func _check_mail(p: Player, hit: Callable) -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	var bag: Inventory = p.inventory
	p.gear_on = true
	var struck: Callable = func(top: StringName, hat: StringName) -> void:
		bag.armor = _whole(top)
		bag.put_on(Gear.PART_HAT, _whole(hat))
		sfx.played.clear()
		sfx._last.clear()
		hit.call(12, AT + Vector2(24, 0))
	var middle: Vector2 = AT - Vector2(0, Feel.BODY_UP)
	struck.call(&"", &"")
	check(_mail_heard(sfx).is_empty() and _bits().is_empty(), "nothing on: the blow alone")
	for row: Array in [[&"armor_t1", &"", &"mail_iron"], [&"armor_t1", &"hat_t2", &"mail_iron"], [&"", &"hat_t1", &"mail_iron"], [&"armor_rare", &"hat_t1", &"mail_hide"],
			[&"armor_t2", &"hat_t1", &"mail_silver"], [&"armor_t2_fire", &"", &"mail_silver"], [&"", &"hat_t2", &"mail_silver"]] as Array[Array]:
		var what: String = "%s and %s" % [row[0], row[1]]
		struck.call(row[0], row[1])
		check_eq(_mail_heard(sfx), [row[2]] as Array[StringName], what)
		check_eq(_bits().size(), 2, "%s: two bits" % what)
		for n: Node in _bits():
			var s: Feel.Shard = n as Feel.Shard
			check(s.modulate == Feel.MAIL_COLOURS[row[2]] and s.texture == Feel.STAR, "%s: in its colour" % what)
	# An element that took more off this very blow: its colour, and the piece's sound as ever.
	for row: Array in [[&"armor_t1_earth", &"", Element.Hit.BLOW, 12, &"earth"], [&"armor_t1_ice", &"", Element.Hit.SHOT, 12, &"ice"], [&"armor_t2", &"hat_t2_ice", Element.Hit.SHOT, 20, &"ice"],
			[&"armor_t1_earth", &"", Element.Hit.SHOT, 12, &""], [&"armor_t1_ice", &"", Element.Hit.BLOW, 12, &""], [&"armor_t1_fire", &"", Element.Hit.BLOW, 12, &""],
			[&"armor_t1_earth", &"", Element.Hit.NONE, 12, &""], [&"armor_t1_earth", &"", Element.Hit.BLOW, 6, &""]] as Array[Array]:
		var worn: String = "%s and %s, %d of kind %d" % [row[0], row[1], row[3], row[2]]
		var top: StringName = row[0]
		var hat: StringName = row[1]
		bag.armor = _whole(top)
		bag.put_on(Gear.PART_HAT, _whole(hat))
		var how: Element.Hit = row[2]
		var amount: int = row[3]
		_clear()
		p.vitals.reset()
		p._sync_view()
		_feel._frame = -1
		p.take_hit(amount, true, false, how, AT + Vector2(24, 0))
		var by: StringName = row[4]
		var tint: Color = Feel.MAIL_COLOURS[Feel.MAIL[Element.plain(bag.armor.id)]] if by.is_empty() else Feel.SPARK_ELEMENT[Element.ALL.find(by)]
		check_eq(_bits().map(func(n: Node) -> Color: return (n as Feel.Shard).modulate), [tint, tint], worn)
		check(p.guarded.is_empty(), "%s: only while it is dealt" % worn)
		# The same blow as a guest's machine has it: the HP it lost, and how it came as far as it can tell.
		var lost: int = Config.PLAYER_HP_MAX - p.vitals.hp
		for told: bool in [true, false]:
			Feel.guess_how = func(_feet: Vector2) -> Element.Hit: return how if told else Element.Hit.NONE
			_clear()
			_feel._frame = -1
			Feel.player_hp(p, p.vitals.hp + lost, false, false)
			var seen: Color = tint if told else Feel.MAIL_COLOURS[Feel.MAIL[Element.plain(bag.armor.id)]]
			check_eq(_bits().map(func(n: Node) -> Color: return (n as Feel.Shard).modulate), [seen, seen], "%s, a guest's machine (told how: %s)" % [worn, told])
		Feel.guess_how = Callable()
	bag.armor = _whole(&"armor_t1")
	bag.put_on(Gear.PART_HAT, null)
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1), Vector2(-1, 1), Vector2.INF] as Array[Vector2]:
		hit.call(12, AT + way * 24.0 if way != Vector2.INF else way)
		var at: Array[Node] = _bits()
		var numbers: Array[Node] = _feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Number)
		check(at.size() == 2 and not numbers.is_empty() and at.all(func(n: Node) -> bool: return n.get_index() < numbers[0].get_index()), "struck from %s: under the numbers" % way)
		for n: Node in at:
			var off: Vector2 = (n as Feel.Shard).start - middle
			check(off.y < 0.0 and (n as Feel.Shard).way.y < 0.0 and (way == Vector2.INF or way.x == 0.0 or signf(off.x) == signf(way.x)), "struck from %s: up, and on that side (%s)" % [way, off])
	sfx.played.clear()
	hit.call(0, AT + Vector2(24, 0))
	check(_mail_heard(sfx).is_empty() and _bits().is_empty(), "a blow that took nothing: nothing")
	sfx._last.clear()
	p.vitals.reset()
	p._sync_view()
	for ms: int in [1000, 1000, 1040, 1100, 1600]:
		sfx.clock_ms = ms
		p.vitals.invuln_ticks = 0
		p.vitals.hurt_ticks = 0
		p._sync_view()  # else it looks like a poison's tick
		p.take_hit(5, true, false, Element.Hit.BLOW, AT + Vector2(24, 0))
	check_eq(sfx.played.get(&"mail_iron", 0), 2, "four within a tenth of a second and one after: heard twice")
	sfx.clock_ms = -1
	var cam: PlayerCamera = PlayerCamera.live()
	cam.target = null
	struck.call(&"armor_t1", &"")
	check(_mail_heard(sfx).is_empty() and _bits().is_empty(), "another's armour: nothing here")
	cam.target = p
	sfx.played.clear()
	sfx._last.clear()
	p.vitals.poison_ticks = 100
	Feel.player_hp(p, p.vitals.hp + 2, true, false)
	check(_mail_heard(sfx).is_empty(), "a poison's tick: nothing")
	p.vitals.poison_ticks = 0
	Arena.pulsing = true
	Arena.ground_frame = Engine.get_physics_frames()
	Feel.player_hp(p, p.vitals.hp + 2, false, false)
	Arena.pulsing = false
	Arena.ground_frame = -100
	check(_mail_heard(sfx).is_empty(), "a pool's or a fire's pulse: nothing")
	p.vitals.reset()
	for id: StringName in Config.ARMOR_DEFENCE:
		check(Feel.MAIL.has(id) and Feel.MAIL_COLOURS.has(Feel.MAIL[id]), "%s has its sound and its colour" % id)
	bag.armor = _whole(&"armor_t2")
	bag.armor.durability = 1
	sfx.played.clear()
	hit.call(12, AT + Vector2(24, 0))
	check(bag.armor.broken() and _mail_heard(sfx).is_empty() and _bits().is_empty(), "the blow that breaks it, and with it broken: the blow alone")
	bag.armor = _whole(&"armor_t1")
	p.vitals.reset()
	p.vitals.hp = 5
	p._sync_view()
	sfx.played.clear()
	p.take_hit(60, true, false, Element.Hit.BLOW, AT + Vector2(24, 0))
	check(p.vitals.life != Vitals.Life.ALIVE and _mail_heard(sfx).is_empty(), "the one that fells him: his fall alone")
	p.vitals.reset()
	p.gear_on = false
	struck.call(&"armor_t1", &"")
	check(_mail_heard(sfx).is_empty(), "where gear counts for nothing: nothing")
	p.gear_on = true
	bag.armor = null
	bag.put_on(Gear.PART_HAT, null)
	_check_dressed(p, sfx)
	_check_light_dash(p, sfx)
	sfx.get_parent().remove_child(sfx)
	sfx.free()


## Feel.dressed, as the HUD tells it: what he puts on or takes off is heard as what it is made of, and only what is put on throws its two bits.
func _check_dressed(p: Player, sfx: Sfx) -> void:
	var bag: Inventory = p.inventory
	var hud: Hud = add_node(Hud.new()) as Hud
	hud.player = p
	hud.bind(bag)
	bag.add(&"log", 1)
	hud._sounds()
	var seen: Callable = func(id: StringName, stack: ItemStack) -> Array[StringName]:
		for n: Node in _bits():
			_feel.remove_child(n)
			n.free()
		_feel._frame = -1
		sfx.played.clear()
		sfx._last.clear()
		bag.put_on(Gear.part_of(id), stack)
		hud._sounds()
		return sfx.played.keys()
	for row: Array in [[&"armor_t1", &"mail_iron"], [&"armor_rare", &"mail_hide"], [&"armor_t2_ice", &"mail_silver"], [&"hat_t1", &"mail_iron"], [&"hat_t2", &"mail_silver"]] as Array[Array]:
		var id: StringName = row[0]
		check_eq(seen.call(id, _whole(id)), [row[1]] as Array[StringName], "%s put on, over what was there or nothing" % id)
		check(_bits().size() == 2 and _bits().all(func(n: Node) -> bool: return (n as Feel.Shard).modulate == Feel.MAIL_COLOURS[row[1]]), "%s: two bits in its colour" % id)
		check_eq(seen.call(id, bag.piece(Gear.part_of(id))), [] as Array[StringName], "%s: heard once" % id)
		check(_bits().is_empty(), "%s: seen once" % id)
	check_eq(seen.call(&"hat_t2", null), [&"mail_silver"] as Array[StringName], "taken off: heard as what it was")
	check(_bits().is_empty(), "and nothing flies")
	var broken: ItemStack = _whole(&"hat_t2")
	broken.durability = 0
	check_eq(seen.call(&"hat_t2", broken), [&"equip"] as Array[StringName], "a broken one only rustles")
	check(_bits().is_empty(), "and throws nothing")
	bag.armor = null
	bag.put_on(Gear.PART_HAT, null)
	hud.get_parent().remove_child(hud)
	hud.free()


## Feel.METAL: what a better weapon is made of is heard over his own basic blow by hand alone, once a swing, and silver's two bits fly off the far side, a shot's too.
## What the hand feels with the controller in it: his own blows in the small motor by what they weigh, what he loses in the big one, and nothing else.
func _check_rumble() -> void:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(Vector2i(60, 40)), "paladin", AT + Vector2(-20, 0))
	add_node(p)
	var other: Player = Player.new()
	other.local_input = false
	other.setup(p.data, "paladin", AT + Vector2(-20, 16))
	add_node(other)
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	cam.global_position = AT
	cam.force_update_scroll()
	var me: int = p.get_instance_id()
	var got: Array[Vector3] = []
	Rumble.hand = func(weak: float, strong: float, sec: float) -> void: got.append(Vector3(weak, strong, sec))
	Rumble.clock_ms = 0
	Pad.on = true
	var asks: Callable = func(does: Callable) -> Vector3:  # the last it was asked for by what `does` does, long after the one before; ZERO: nothing
		Rumble.clock_ms += 5000
		got.clear()
		does.call()
		return Vector3.ZERO if got.is_empty() else got[-1]
	var strikes: Callable = func(how: HereticSim.Struck, by: int, killed: bool = false, poison: bool = false) -> Vector3:
		return asks.call(func() -> void: Feel.foe_hit(_foe, AT, 14, killed, poison, Feel.BODY_UP, Feel.FOE_HEAD_UP, false, false, Element.Foe.HERETIC, by, how))
	for how: HereticSim.Struck in HereticSim.Struck.values() as Array[HereticSim.Struck]:
		var hits: Vector3 = strikes.call(how, me)
		var kills: Vector3 = strikes.call(how, me, true)
		check(hits.x >= Rumble.POWER[0].x and hits.y == 0.0 and hits.z > 0.0 and hits.z <= Rumble.SEC[0].y, "his blow, %d: the small motor, shortly (%s)" % [how, hits])
		check(kills.x > hits.x and kills.z > hits.z and kills.y == 0.0, "more where it kills (%s)" % kills)
		check_eq(strikes.call(how, other.get_instance_id()), Vector3.ZERO, "another's: nothing")
	var one: Vector3 = strikes.call(HereticSim.Struck.BY_HAND, me)
	var cast: Vector3 = strikes.call(HereticSim.Struck.CAST, me)
	var most: Vector3 = strikes.call(HereticSim.Struck.CAST, me, true)
	check(cast.x > one.x, "a choice skill's more than a basic blow")
	for killed: bool in [false, true]:
		check_eq(strikes.call(HereticSim.Struck.AFAR, me, killed, true), Vector3.ZERO, "his poison's tick: nothing (it killed: %s)" % killed)
	var loses: Callable = func(who: Player, lost: int, poison: bool = false, downed: bool = false) -> Vector3:
		return asks.call(func() -> void: Feel.player_hp(who, who.vitals.hp + lost, poison, downed))
	var little: Vector3 = loses.call(p, 3)
	var much: Vector3 = loses.call(p, 30)
	var down: Vector3 = loses.call(p, 30, false, true)
	check(little.x == 0.0 and little.y > 0.0 and much.y > little.y and down.y > much.y and much.z > little.z and down.z > much.z and down.z <= Rumble.SEC[1].y,
		"what he loses: the big motor, by how much, going down the most (%s, %s, %s)" % [little, much, down])
	check(little.z > most.z, "the least of it longer than the heaviest of his own")
	check_eq(loses.call(other, 30), Vector3.ZERO, "what another loses: nothing")
	check_eq(loses.call(p, 3, true), Vector3.ZERO, "the poison's tick: nothing")
	check_eq(loses.call(p, -5), Vector3.ZERO, "healed: nothing")
	# Several at once, one upon another: the strongest alone, never more than it is by itself.
	strikes.call(HereticSim.Struck.BY_HAND, me)
	got.clear()
	for i: int in 3:
		Feel.foe_hit(_foe, AT, 14, false, false, Feel.BODY_UP, Feel.FOE_HEAD_UP, false, false, Element.Foe.HERETIC, me, HereticSim.Struck.BY_HAND)
	check(got.is_empty(), "three more in the same blow add nothing (%s)" % [got])
	Feel.player_hp(p, p.vitals.hp + 3, false, false)
	check(got.size() == 1 and got[0].x == one.x and got[0].y == little.y, "struck meanwhile: both motors (%s)" % [got])
	Rumble.clock_ms += 1
	got.clear()
	Feel.player_hp(p, p.vitals.hp + 2, false, false)
	check(got.is_empty(), "and a lighter one on top of it: as it was")
	Feel.player_hp(p, p.vitals.hp + 30, false, false)
	check(got.size() == 1 and got[0].y == much.y, "a heavier one: that one, no more than alone")
	Rumble.still()
	Rumble.still()
	check(got.size() == 2 and got[1] == Vector3.ZERO, "still, at once, asked once (%s)" % [got])
	check_eq(asks.call(func() -> void: Feel.cave_in(_foe, AT)), Vector3.ZERO, "the ground alone: nothing")
	Rumble.on = false
	check_eq(strikes.call(HereticSim.Struck.CAST, me), Vector3.ZERO, "the switch off: nothing")
	Rumble.on = true
	PlayerCamera.shake_share = 0.0
	check_eq(strikes.call(HereticSim.Struck.CAST, me), cast, "the camera's switch off: as ever")
	PlayerCamera.shake_share = 1.0
	Pad.on = false
	check_eq([strikes.call(HereticSim.Struck.CAST, me), loses.call(p, 30)], [Vector3.ZERO, Vector3.ZERO], "the mouse in hand: nothing")
	Rumble.hand = Callable()
	Rumble.clock_ms = -1
	Rumble._until = [0, 0]


func _check_metal() -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(Vector2i(60, 40)), "paladin", AT + Vector2(-20, 0))
	add_node(p)
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	cam.global_position = AT
	cam.force_update_scroll()
	var me: int = p.get_instance_id()
	Feel.third_shown = false
	var blow: Callable = func(how: HereticSim.Struck, by: int, again: bool = false, foe: Element.Foe = Element.Foe.HERETIC, warded: bool = false, poison: bool = false) -> Array[StringName]:
		if not again:
			_clear()
			_feel._metal_frame = -Feel.METAL_SWING_FRAMES
			sfx.played.clear()
			sfx._last.clear()
		_feel._frame = -1
		Feel.foe_hit(_foe, AT, 14, false, poison, Feel.BODY_UP, Feel.FOE_HEAD_UP, false, warded, foe, by, how)
		var out: Array[StringName] = []
		out.assign(sfx.played.keys().filter(func(ev: StringName) -> bool: return ev in Feel.METAL.values()))
		return out
	var hold: Callable = func(id: StringName, left: int = -1) -> void:
		p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0, left)
		p.action_item = id
	var silent: Callable = func(heard: Array[StringName], what: String) -> void:
		check(heard.is_empty() and _bits().is_empty(), "%s (%s, %d)" % [what, heard, _bits().size()])
	var hand: HereticSim.Struck = HereticSim.Struck.BY_HAND
	for row: Array in [[&"sword", &"", 0], [&"sword_t1", &"blow_iron", 0], [&"sword_t2", &"blow_silver", 2], [&"pickaxe_t1", &"blow_iron", 0], [&"pickaxe_t2", &"blow_silver", 2],
			[&"sickle_t1", &"blow_iron", 0], [&"sickle_t2", &"blow_silver", 2], [&"sword_t2_ice", &"blow_silver", 2], [&"sword_t2_fire", &"blow_silver", 0], [&"sword_t1_fire", &"blow_iron", 0],
			[&"torch", &"", 0], [&"bow", &"", 0], [&"bow_t1", &"", 0], [&"bow_t2", &"", 2], [&"bow_t2_ice", &"", 2], [&"bow_t2_fire", &"", 0], [&"holy_light_t1", &"", 0],
			[&"holy_light_t2", &"", 2]] as Array[Array]:
		var id: StringName = row[0]
		hold.call(id)
		var heard: Array[StringName] = blow.call(HereticSim.Struck.AFAR if Feel._shoots(id) else hand, me)
		check_eq(heard, [row[1]] as Array[StringName] if row[1] != &"" else [] as Array[StringName], "%s on a heretic" % row[0])
		check_eq(_bits().size(), row[2], "%s: its bits (none where its element's colour tells)" % row[0])
	hold.call(&"sword_t2")
	var met: Array[StringName] = blow.call(hand, me)
	for n: Node in _bits():
		var s: Feel.Shard = n as Feel.Shard
		check(s.way.x > 0.8 and s.start.x > AT.x and s.modulate == Feel.MAIL_COLOURS[&"mail_silver"], "off the far side of him (%s)" % s.way)
		check(_numbers().all(func(m: Feel.Number) -> bool: return s.get_index() < m.get_index()), "under the numbers")
	for i: int in 3:
		blow.call(hand, me, true)
	check_eq([met, sfx.played.get(&"blow_silver", 0), _bits().size()], [[&"blow_silver"] as Array[StringName], 1, 2], "four in one swing: heard once, two bits")
	var pitches: Dictionary[int, bool] = {}
	for i: int in 3:
		blow.call(hand, me)
		pitches[_feel._metal_turn] = true
	check_eq(pitches.size(), 3, "no two in a row at one pitch")
	for how: HereticSim.Struck in HereticSim.Struck.values() as Array[HereticSim.Struck]:
		if how != hand:
			silent.call(blow.call(how, me), "not of a blow struck otherwise (%d)" % how)
	for by: int in [me + 1, 0, -1] as Array[int]:
		silent.call(blow.call(hand, by), "nor another's (%d)" % by)
	silent.call(blow.call(hand, me, false, Element.Foe.HERETIC, true), "nor where the saint's pool takes half: that rings already")
	silent.call(blow.call(hand, me, false, Element.Foe.HERETIC, false, true), "nor a poison's tick")
	Feel.third_shown = true
	silent.call(blow.call(hand, me), "the third blow has its own picture: neither")
	Feel.third_shown = false
	p.action_item = Skills.CRUSHING_BLOW
	silent.call(blow.call(hand, me), "nor a skill's, whatever is in his hand")
	hold.call(&"sword_t2", 0)
	silent.call(blow.call(hand, me), "nor a broken one's")
	hold.call(&"bow_t2", 0)
	silent.call(blow.call(HereticSim.Struck.AFAR, me), "nor what a broken bow shot")
	hold.call(&"bow_t2")
	Feel.third_shown = true
	silent.call(blow.call(HereticSim.Struck.AFAR, me), "nor the third it shot, which goes through")
	Feel.third_shown = false
	silent.call(blow.call(HereticSim.Struck.AFAR_SKILL, me), "nor its skill")
	silent.call(blow.call(HereticSim.Struck.AFAR, me, false, Element.Foe.HERETIC, false, true), "nor the poison it left")
	silent.call(blow.call(HereticSim.Struck.AFAR, me + 1), "nor another's bow")
	hold.call(&"sword_t2")
	p.action_item = &"bow_t2"
	silent.call(blow.call(HereticSim.Struck.AFAR, me), "nor what flew when he has another in his hand by now")
	check(SfxTable.level(&"blow_iron") <= SfxTable.level(&"hit") - 6.0 and SfxTable.level(&"blow_silver") <= SfxTable.level(&"hit") - 6.0, "far under the blow itself")
	_clear()
	for n: Node in [p, cam, sfx]:
		n.get_parent().remove_child(n)
		n.free()


## A dash the armour makes lighter sounds higher: his own stamina says so, whatever else he wears.
func _check_light_dash(p: Player, sfx: Sfx) -> void:
	var bag: Inventory = p.inventory
	p.gear_on = true
	p.vitals.reset()
	sfx.clock_ms = 10000
	for row: Array in [[&"", false], [&"armor_t2", false], [&"armor_rare", true], [&"armor_rare_ice", true]] as Array[Array]:
		var top: StringName = row[0]
		bag.armor = _whole(top)
		p.vitals.dash_ticks = 0
		p._sync_view()
		sfx.clock_ms += 1000  # else two of them sound in one ms, and which is which is not told
		p.vitals.dash_ticks = Config.DASH_TICKS
		check_eq(p.light_dash(), row[1], "%s: lighter" % [row[0]])
		p._sync_view()
		var turns: Array[float] = []
		for v: Sfx.Voice in sfx._voices:
			if v.ev == &"dash" and v.from_ms == sfx._last.get(&"dash", -1):
				turns.append(12.0 * log(v.world.pitch_scale) / log(2.0))
		check(turns.size() == 1 and absf(turns[0] - (Feel.LIGHT_DASH if row[1] else 0.0)) < 1.2, "%s: how high its dash sounds (%s)" % [row[0], turns])
	bag.armor.durability = 0
	check(not p.light_dash(), "a broken one: as any other")
	p.vitals.dash_ticks = 0
	check(not p.light_dash(), "and not while he walks")
	sfx.clock_ms = -1
	bag.armor = null
	p._sync_view()


func _mail_heard(sfx: Sfx) -> Array[StringName]:
	var out: Array[StringName] = []
	for ev: StringName in sfx.played:
		if ev in Feel.MAIL.values():
			out.append(ev)
	return out


func _bits() -> Array[Node]:
	return _feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Shard)


static func _whole(id: StringName) -> ItemStack:
	return ItemStack.new(id, 1, 0, Gear.max_durability(id)) if not id.is_empty() else null


## A blow on a shrine, the altar below or a small one above, answers him who struck as one on a foe does: a star, a number, his pose, the ground. A friend's shows him the
## first two. Of one that is kept the number is grey. What he had not seen whole is no blow.
func _check_shrine() -> void:
	for small: bool in [true, false]:
		var a: Arena = Arena.new()
		var c: Vector2i = Vector2i.ZERO
		var src: CorruptionSpread.Source = null
		if small:
			var sp: CorruptionSpread = SpreadTest.spread_on(5)
			src = sp.sources[1]
			a.setup(sp.data, 5)
			a.spread = sp
			c = src.rect.position
		else:
			a.setup(DungeonGen.generate(5, DungeonSet.OLD.sizes[Config.MAP_DUNGEON]), 5)
			c = a.shrine_rect().position
		var rect: Rect2i = src.rect if small else a.shrine_rect()
		var full: int = Config.ASH_SHRINE_HP if small else Config.SHRINE_HP
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
		var p: Player = Player.new()
		p.local_input = false
		p.setup(a.data, "paladin", FixtureView.foot_of(rect) + Vector2(0, 8))
		root.add_child(p)
		cam.target = p
		var view: CombatView = add_node(CombatView.new()) as CombatView
		for row: Array in [[HereticSim.Struck.BY_HAND, true, false], [HereticSim.Struck.HAND_SKILL, true, false], [HereticSim.Struck.AFAR, true, false], [HereticSim.Struck.BY_HAND, false, false],
				[HereticSim.Struck.BY_HAND, true, true]]:
			var how: HereticSim.Struck = row[0]
			var own: bool = row[1]
			var kept: bool = row[2]
			var what: String = "%s, %s %s%s" % ["a small shrine" if small else "the altar", "his" if own else "a friend's", HereticSim.Struck.keys()[how], ", kept" if kept else ""]
			var left: Array[int] = [full - 5, full - 5]
			_put_shrine(a, src, left[0])
			a.heretics.clear()
			if kept:
				a.spawn_heretic(FixtureView.foot_of(rect) + Vector2(0, 30)).keeper = true
			check_eq(ShrineWard.keepers(a, c) > 0, kept, "%s: kept" % what)
			view.setup(a, root)
			_feel.played.clear()
			_sync_shrines(view)
			check(not _feel.played.has(&"foe_hit"), "%s: what it lost before he looked is no blow" % what)
			for breaks: bool in [false, true]:
				p._hold = 0
				p._hold_to = -1
				_feel.played.clear()
				_feel._frame = -1
				_clear()
				cam.trauma = 0.0
				cam.raised = 0.0
				a.striking = how
				var amount: int = full if breaks else 12
				var by: int = p.get_instance_id() if own else 7
				var edits: Array[EditLog.WorldEdit] = a.damage_ash_shrine(1, amount, by) if small else a.damage_shrine(amount, by)
				a.striking = HereticSim.Struck.AFAR
				check_eq(edits.is_empty(), not breaks, "%s: whether it breaks" % what)
				_sync_shrines(view)
				_sync_shrines(view)
				var weighs: Array = Config.BLOW_WEIGHTS[how]
				var shake: float = weighs[1 if breaks else 0]
				var said: Array[Node] = _feel.get_children().filter(func(s: Node) -> bool: return s is Feel.Number)
				check_eq(_feel.played.get(&"foe_hit", 0), 1, "%s: told once" % what)
				if check_eq(said.size(), 1, "%s: a number" % what):
					var n: Feel.Number = said[0] as Feel.Number
					check_eq(n.amount, full - 5 - 12 if breaks else 12, "%s: what it lost" % what)
					check_eq(n.tone, Feel.Tone.WARDED if kept and not breaks else Feel.Tone.FOE, "%s: its tone" % what)
				check_eq(p._hold, weighs[3] if own else 0, "%s: ticks his pose holds" % what)
				check(is_equal_approx(cam.felt(), shake * PlayerCamera.shake_share if own else 0.0), "%s: the ground (%s)" % [what, cam.felt()])
			view.clear()
		_clear()
		for n: Node in [view, cam, root] as Array[Node]:
			_owned_nodes.erase(n)
			n.get_parent().remove_child(n)
			n.free()


func _put_shrine(a: Arena, src: CorruptionSpread.Source, hp: int) -> void:
	if src == null:
		a.shrine_hp = hp
		a.shrine_flash = 0
	else:
		src.hp = hp
		src.flash = 0


func _sync_shrines(view: CombatView) -> void:
	view._sync_shrine()
	view._sync_ash_shrines()


## The miner's blow on the boss's pillar: a star and two bits of stone whoever struck it, and where it was the local player's own by hand what any blow of his gives
## him (his pose holds, the ground shakes, a kill's where it breaks). Another's blow on it, a friend's and what was told before the first look give his hand nothing.
func _check_pillar() -> void:
	var cell: Vector2i = Vector2i(17, 12)
	var a: Arena = B.fight_on(B.open_dungeon(), B.test_room([cell] as Array[Vector2i]))
	var f: BossFight = a.boss
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	var most: int = BossFight.Pillar.hits_per_state() * 3
	for row: Array in [[HereticSim.Struck.BY_HAND, true], [HereticSim.Struck.HAND_SKILL, true], [HereticSim.Struck.AFAR_SKILL, true], [HereticSim.Struck.CAST, true],
			[HereticSim.Struck.BY_HAND, false]]:
		var how: HereticSim.Struck = row[0]
		var own: bool = row[1]
		var what: String = "%s %s" % ["his" if own else "a friend's", HereticSim.Struck.keys()[how]]
		var p: Player = Player.new()
		p.local_input = false
		p.setup(a.data, "miner", f.pillars[0].centre() + Vector2(0, 24))
		root.add_child(p)
		cam.target = p
		f.pillars[0].hits = 1
		f.pillars[0].falling = -1
		f.pillars[0].flash_ticks = 3  # struck before he came
		var view: BossFightView = BossFightView.new()
		_clear()
		_feel.played.clear()
		view.setup(f, root)
		check(not _feel.played.has(&"pillar_hit"), "%s: what was struck before he looked is nothing" % what)
		f.pillars[0].flash_ticks = 0
		view.sync()
		for n: int in [1, 2, most - 2]:
			p._hold = 0
			p._hold_to = -1
			_feel.played.clear()
			_feel._frame = -1
			_clear()
			cam.trauma = 0.0
			cam.raised = 0.0
			f.pillars[0].hits = most - 1 if n > 2 else n
			a.striking = how
			f.blow(0, p.get_instance_id() if own else 7, true)
			a.striking = HereticSim.Struck.AFAR
			view.sync()
			view.sync()
			var broke: bool = not f.pillars[0].whole()
			check_eq(broke, n > 2, "%s: blow %d, whether it breaks" % [what, n])
			check_eq(_feel.played.get(&"pillar_hit", 0), 1, "%s: blow %d, told once" % [what, n])
			check_eq(_feel.get_children().filter(func(s: Node) -> bool: return s is Feel.Spark).size(), 1, "%s: a star" % what)
			var weighs: Array = Config.BLOW_WEIGHTS[how]
			var shake: float = weighs[1 if broke else 0]
			check_eq(p._hold, weighs[3] if own else 0, "%s: blow %d, ticks his pose holds" % [what, n])
			check(is_equal_approx(cam.felt(), shake * PlayerCamera.shake_share if own else 0.0), "%s: blow %d, the ground (%s)" % [what, n, cam.felt()])
			f.pillars[0].flash_ticks = 0
			view.sync()
		_feel.played.clear()
		f.pillars[0].falling = -1
		f.blow(0, 7, false)
		view.sync()
		check(not _feel.played.has(&"pillar_hit"), "%s: a blow that is no miner's" % what)
		view.clear()
		p.get_parent().remove_child(p)
		p.free()
	_clear()
	for n: Node in [cam, root] as Array[Node]:
		_owned_nodes.erase(n)
		n.get_parent().remove_child(n)
		n.free()


## The blow that ends a boss weighs in his hand what any blow of his does: his pose holds, the metal is heard. The ground shakes as it does for a boss's end, whoever
## did it and however, and no harder for its being his.
func _check_last_blow() -> void:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(Vector2i(60, 40)), "paladin", AT + Vector2(-20, 0))
	p.inventory.slots.fill(null)
	p.inventory.slots[0] = ItemStack.new(&"sword_t1", 1, 0)
	p.inventory.select(0)
	add_node(p)
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	cam.global_position = AT
	cam.force_update_scroll()
	for how: HereticSim.Struck in Config.BLOW_WEIGHTS:
		for killed: bool in [false, true]:
			for by: int in [p.get_instance_id(), 7]:
				_clear()
				_feel._frame = -1
				_feel._metal_frame = -Feel.METAL_SWING_FRAMES
				_feel.played.clear()
				p._hold = 0
				p.action_item = &"sword_t1"
				cam.trauma = 0.0
				cam.raised = 0.0
				Feel.foe_hit(_foe, AT, 30, killed, false, 20, 40, true, false, Element.Foe.BOSS, by, how)
				var what: String = "%s %s, %s" % [HereticSim.Struck.keys()[how], "the last" if killed else "a blow", "his" if by != 7 else "a friend's"]
				check_eq(p._hold, Config.BLOW_WEIGHTS[how][3] if by != 7 else 0, "%s: ticks his pose holds" % what)
				check_eq(_feel.played.has(&"blow_iron"), by != 7 and how == HereticSim.Struck.BY_HAND, "%s: the iron is heard" % what)
				if killed:
					check_eq(cam.felt(), Config.SHAKE_BOSS_DEATH * PlayerCamera.shake_share, "%s: the ground shakes" % what)
				else:
					check(cam.felt() < Config.SHAKE_BOSS_DEATH * PlayerCamera.shake_share, "%s: no more than a blow's" % what)
	_clear()
	for n: Node in [cam, p] as Array[Node]:
		_owned_nodes.erase(n)
		n.get_parent().remove_child(n)
		n.free()
