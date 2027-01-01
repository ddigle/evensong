extends "res://tests/base_test.gd"
## docs/design/combat.md "기본 공격의 셋째 타": the third blow in a row does what its weapon does (Config.THIRD_HITS) if it meets a foe, whether the two before it did or not
## (Strokes counts them: tests/test_strokes.gd), its damage is the same, and a leader, a rare creature and an arena without it feel nothing.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const P := preload("res://tests/test_pillars.gd")

const SWINGS: Dictionary[StringName, int] = {&"sword": RigData.Anim.SWORD, &"bow": RigData.Anim.BOW, &"holy_light": RigData.Anim.MAGIC,
	&"pickaxe": RigData.Anim.PICKAXE, &"sickle": RigData.Anim.SICKLE}

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_run()
	_check_pressed()
	_check_wall()
	_check_whose()
	_check_left_map()
	_check_beasts()
	_check_sword()
	_check_pickaxe()
	_check_sickle()
	_check_shield()
	_check_bow()
	_check_holy_light()
	_check_spread()
	_check_leader()
	_check_card()
	_check_metal()
	_check_second()
	await _check_game()
	await _check_told()
	for n: Node in _nodes:
		n.free()
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


static func _arena(d: WorldData) -> Arena:
	var a: Arena = K.kind_arena(d)
	a.third.on = true
	return a


## One that stands where it is put and lives through all of it.
static func _foe(a: Arena, at: Vector2) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(at)
	h.hp = 1000
	return h


## `n` blows of `item` to the east, its shots flown to their end; nobody else does anything.
static func _strike(a: Arena, p: Player, item: StringName, n: int) -> void:
	for i: int in n:
		p.own_clock += 30
		p.strokes.begins(Gear.base(item), p.own_clock)
		p.strokes.lands(Gear.base(item), p.own_clock)
		a.player_attack(p, item, Combat.aim_code(Vector2.RIGHT))
		while not a.shots.is_empty():
			for s: Arena.Shot in a.shots.duplicate():
				a._step_shot(s, [])
				if s.done:
					a.shots.erase(s)


## The sound of his better weapon (Feel.METAL) rests on the third blow: that one has its own picture. His own alone, on the host's machine and on a guest's.
func _check_metal() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, "paladin", Vector2(160, 160))
	var other: Player = _player(a.data, "paladin", Vector2(400, 160))
	p.inventory.slots[p.inventory.selected] = ItemStack.new(&"sword_t2", 1, 0)
	p.action_item = &"sword_t2"
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, root)
	var foes: Array[HereticSim] = [_foe(a, Vector2(168, 158)), _foe(a, Vector2(168, 162))]
	_foe(a, Vector2(408, 160))
	view.sync([p])
	var heard: Array[int] = []
	for i: int in 6:
		for k: int in 2:
			foes[k].pos = Vector2(168, 158 + 4 * k)
		_strike(a, other, &"sword_t2", 1)  # his third comes with p's: it is p's that rests p's
		_strike(a, p, &"sword_t2", 1)
		feel._metal_frame = -Feel.METAL_SWING_FRAMES
		feel.played.erase(&"blow_silver")
		view.sync([p])
		heard.append(feel.played.get(&"blow_silver", 0))
		for t: int in 30:
			a._age_bursts([p])
	check_eq(heard, [1, 1, 0, 1, 1, 0] as Array[int], "two foes, one sound; the third rests")
	var nc: NetCombat = NetCombat.new()
	nc.reset(a.map_id, a.data)
	nc.local_slot = 1
	nc.bodies = {1: p.get_instance_id(), 2: other.get_instance_id()}
	view.arena = nc.arena
	for row: Array in [[1, NetProtocol.BURST_BLOW, true, "his third"], [2, NetProtocol.BURST_BLOW, false, "another's"], [1, 0, false, "his skill's, of the same picture"]]:
		nc.bursts.clear()
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.BURST
		e.owner = row[0]
		e.sub = Arena.BurstKind.SLAM
		e.tick = 100
		e.pos = Vector2(168, 160)
		e.radius = 14.0
		e.flags = row[1]
		nc._on_skill_event(e)
		nc.sample(106.0, 4.0)
		view.sync([p])
		check_eq(Feel.third_shown, row[2], "a guest: %s" % row[3])
		nc.sample(100.0 + Config.SKILL_BURST_TICKS, 4.0)
		view.sync([p])
		check(not Feel.third_shown, "a guest: %s, gone by his next swing" % row[3])
	Feel.third_shown = false
	view.clear()
	for n: Node in [root, cam, feel]:
		n.get_parent().remove_child(n)
		n.free()


func _check_run() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "paladin", Vector2(160, 160))
	_strike(a, p, &"sword", 6)
	check_eq([a.stat("third_hits"), a.bursts.size()], [0, 0], "a third in the air does nothing")
	var h: HereticSim = _foe(a, p.sim_position + Vector2(8, 0))
	var had: int = h.hp
	for want: int in [0, 0, 1, 1, 1, 2]:
		h.pos = p.sim_position + Vector2(8, 0)
		_strike(a, p, &"sword", 1)
		check_eq(a.stat("third_hits"), want, "every third")
	check_eq(had - h.hp, 6 * Combat.attack_for(&"sword").damage, "and not a point more")
	_strike(a, p, &"sword", 2)
	p.own_clock += Config.THIRD_GAP_TICKS
	h.pos = p.sim_position + Vector2(8, 0)
	_strike(a, p, &"sword", 1)
	check_eq(a.stat("third_hits"), 2, "after a rest it begins anew")
	h.pos = p.sim_position + Vector2(200, 0)
	_strike(a, p, &"sword", 1)
	h.pos = p.sim_position + Vector2(8, 0)
	_strike(a, p, &"sword", 1)
	check_eq(a.stat("third_hits"), 3, "the one before it in the air: it is the third still")
	var off: Arena = K.kind_arena(d)
	_foe(off, p.sim_position + Vector2(8, 0))
	_strike(off, p, &"sword", 6)
	check_eq(off.stat("third_hits"), 0, "a session's arena has none")
	for class_id: String in Config.CLASS_WEAPONS:
		var item: StringName = Config.CLASS_WEAPONS[class_id]
		check(Config.THIRD_HITS.has(item) and Config.THIRD_GAP_TICKS >= Player.action_ticks(SWINGS[item]) * 3 / 2, "%s has one, and time for the next blow (%d)" % [
			class_id, Player.action_ticks(SWINGS[item])])
	check(ThirdHit.num(&"sword_t2", "push_px") == ThirdHit.num(&"sword", "push_px") and ThirdHit.num(&"sword", "push_px") > 0.0, "a silver one the same")


## He holds the attack at one who stands beside him: the third of a sword is the thrust, and that one throws back, though he was out of reach of one before it. By each of his blows:
## the movement it is seen in, and how many thirds have met somebody since the first. Struck before one came down, it is the next that is that one.
func _check_pressed() -> void:
	for row: Array in [
		["paladin", &"sword", [] as Array[int], -1, [&"cut", &"side", &"thrust", &"cut", &"side", &"thrust"], [0, 0, 1, 1, 1, 2]],
		["paladin", &"sword", [1] as Array[int], -1, [&"cut", &"side", &"thrust", &"cut", &"side", &"thrust"], [0, 0, 1, 1, 1, 2]],
		["paladin", &"sword", [2] as Array[int], -1, [&"cut", &"side", &"thrust", &"cut", &"side", &"thrust"], [0, 0, 0, 0, 0, 1]],
		["paladin", &"sword", [] as Array[int], 2, [&"cut", &"side", &"thrust", &"thrust", &"cut", &"side"], [0, 0, 0, 1, 1, 1]],
		["herbalist", &"sickle", [0] as Array[int], -1, [&"side", &"cut", &"side", &"cut", &"side", &"cut"], [0, 0, 1, 1, 1, 2]],
		["miner", &"pickaxe", [0, 1] as Array[int], -1, [&"", &"", &"", &"", &"", &""], [0, 0, 1, 1, 1, 2]],
		["archer", &"bow", [0] as Array[int], -1, [&"", &"", &"", &"", &"", &""], [0, 0, 1, 1, 1, 2]],
		["cleric", &"holy_light", [1] as Array[int], -1, [&"", &"", &"", &"", &"", &""], [0, 0, 1, 1, 1, 2]],
	]:
		var misses: Array[int] = row[2]
		var broken: int = row[3]
		var item: StringName = row[1]
		var class_id: String = row[0]
		var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
		var p: Player = _armed(a, class_id, item)
		var h: HereticSim = _foe(a, Vector2.ZERO)
		var seen: Array[StringName] = []
		var thirds: Array[int] = []
		var was: int = 1000
		while seen.size() < 7:
			h.pos = p.sim_position + Vector2(8 if not (seen.size() - 1) in misses else 200, 0)
			_hold(p)
			var tick: int = p.action_tick if p.action_anim >= 0 else 1000
			if tick < was:
				if not seen.is_empty():
					thirds.append(a.stat("third_hits"))
				seen.append(p.strokes.shows)
			was = tick
			if seen.size() - 1 == broken and tick == 5:
				p.take_hit(1)
				p.vitals.hurt_ticks = 0
				p.vitals.hp = 100
				was = 1000
			for s: Arena.Shot in a.shots.duplicate():
				a._step_shot(s, [])
				if s.done:
					a.shots.erase(s)
		var what: String = "%s, those in the air %s, broken off %d" % [item, misses, broken]
		check_eq(seen.slice(0, 6), row[4], what + ": how they are seen")
		check_eq(thirds, row[5], what + ": how many thirds met somebody")


## A miner beside a wall with the mouse on a foe's body, which marks the wall behind it: he strikes, and it is one of the three. At the wall alone he mines, and it is none.
func _check_wall() -> void:
	for met: bool in [true, false]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = _arena(d)
		var p: Player = _armed(a, "miner", &"pickaxe")
		var wall: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i.RIGHT
		C.wall(d, wall)
		var before: Vector2 = p.sim_position + Vector2(2, 0)
		var h: HereticSim = _foe(a, before) if met else null
		var blows: int = 0
		var was: int = 1000
		while blows < 4:
			if met:
				h.pos = before
			_hold(p, (Vector2(wall) + Vector2(0.5, 0.5)) * Config.TILE - p.sim_position)
			var tick: int = p.action_tick if p.action_anim >= 0 else 1000
			blows += int(tick < was)
			was = tick
			if tick == 1:
				check(p.strokes._works, "setup: the wall is marked")
		check_eq([a.stat("third_hits"), p.strokes._next], [1, 3] if met else [0, 0], "three swings at a wall, somebody before it: %s" % met)


## One with `item` in his hand, whose blows strike on `a` as the game's do.
func _armed(a: Arena, class_id: String, item: StringName) -> Player:
	var p: Player = _player(a.data, class_id, Vector2(160, 160))
	p.inventory.clear()
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.select(0)
	p.action_impact.connect(func(id: StringName, _anim: int, at: Vector2i) -> void:
		if not Combat.is_mining_swing(a.data, id, at) or a.pick_points_at(p, id, p.action_aim):
			a.player_attack(p, id, p.action_aim))
	return p


func _hold(p: Player, to: Vector2 = Vector2(12, -8)) -> void:
	p.tick_controls(Vector2i.ZERO, p.sim_position + to, true, true, false, Config.NET_TICK, false, false, false, -1)


## Each his own run, and a skill's arrow is no blow of one.
func _check_whose() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, "paladin", Vector2(160, 160))
	var q: Player = _player(a.data, "paladin", Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(8, 0))
	for who: Player in [p, q, p, q] as Array[Player]:
		h.pos = p.sim_position + Vector2(8, 0)
		_strike(a, who, &"sword", 1)
	check_eq(a.stat("third_hits"), 0, "two of each: nobody's third")
	h.pos = p.sim_position + Vector2(8, 0)
	_strike(a, q, &"sword", 1)
	check_eq(a.stat("third_hits"), 1, "the other's own third")
	var b: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var m: Player = _player(b.data, "archer", Vector2(100, 160))
	var foe: HereticSim = _foe(b, m.sim_position + Vector2(40, 0))
	_strike(b, m, &"bow", 2)
	var had: int = foe.hp
	b.skill_shot(m, Skills.FAN_SHOT, Combat.aim_code(Vector2.RIGHT), 5, 120.0, 300.0, false)
	while not b.shots.is_empty():
		for s: Arena.Shot in b.shots.duplicate():
			b._step_shot(s, [])
			if s.done:
				b.shots.erase(s)
	check(foe.hp < had and b.stat("third_hits") == 0, "a skill's arrow is none of the three")
	_strike(b, m, &"bow", 1)
	check_eq(b.stat("third_hits"), 1, "the next basic one is the third")


## Two blows, the map left and come back to: it begins anew.
func _check_left_map() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, "paladin", Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(8, 0))
	_strike(a, p, &"sword", 2)
	p.set_world(a.data, p.sim_position)
	for want: int in [0, 0, 1] as Array[int]:
		h.pos = p.sim_position + Vector2(8, 0)
		_strike(a, p, &"sword", 1)
		check_eq(a.stat("third_hits"), want, "back on the map: from the first")


## An animal feels it as a foe does; a rare one neither feels it nor counts.
func _check_beasts() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	a.herd = Creatures.new()
	a.herd.setup(a.data, 1, false)
	var kinds: Array = Config.CREATURES.keys()
	var plain: StringName = kinds.filter(func(k: StringName) -> bool: return not Creatures.is_rare(k))[0]
	var rare: StringName = kinds.filter(Creatures.is_rare)[0]
	var east: Vector2 = Vector2(6, 0)
	for item: StringName in [&"sword", &"pickaxe", &"sickle"] as Array[StringName]:
		var p: Player = _player(a.data, "paladin", Vector2(160, 160))
		var c: CreatureSim = a.herd.spawn(plain, p.sim_position + east)
		var thirds: int = a.stat("third_hits")
		for i: int in 3:
			c.hp = 1000
			c.pos = p.sim_position + east
			_strike(a, p, item, 1)
		check_eq(a.stat("third_hits"), thirds + 1, "%s: an animal counts" % item)
		var gone: float = c.pos.x - p.sim_position.x - east.x
		check(absf(gone - maxf(ThirdHit.num(item, "push_px"), Config.HIT_PUSH_PX)) < 0.1, "%s: pushed %.1f px" % [item, gone])
		check_eq([c.stun_ticks, c.slow_pct], [roundi(ThirdHit.num(item, "stun_ticks")), roundi(ThirdHit.num(item, "slow_pct"))], "%s: dazed, slowed" % item)
		var at: Vector2 = a.bursts.back().pos
		check(a.bursts.size() == 1 and (at == c.pos or item != &"pickaxe"), "%s: shown, the stars over the animal" % item)
		a.bursts.clear()
		a.herd.list.erase(c)
		for class_id: String in ["paladin", Config.HUNTER_CLASS] as Array[String]:  # refused, and hurt
			var by: Player = _player(a.data, class_id, Vector2(160, 160))
			var r: CreatureSim = a.herd.spawn(rare, by.sim_position + east)
			thirds = a.stat("third_hits")
			var shown: int = a.bursts.size()
			for i: int in 3:
				r.hp = 1000
				r.pos = by.sim_position + east
				_strike(a, by, item, 1)
			check(a.stat("third_hits") == thirds and a.bursts.size() == shown and r.stun_ticks == 0 and r.slow_pct == 0, "%s of the %s on a rare one: nothing" % [item, class_id])
			a.herd.list.erase(r)
	# the arrow through one animal into the next, the bolt's spread on one, neither on a rare one
	for item: StringName in [&"bow", &"holy_light"] as Array[StringName]:
		var p: Player = _player(a.data, "archer" if item == &"bow" else "cleric", Vector2(100, 160))
		var dmg: int = Combat.attack_for(item).damage
		for kind: StringName in [plain, rare] as Array[StringName]:
			var h: HereticSim = _foe(a, p.sim_position + Vector2(40, 0))
			var c: CreatureSim = a.herd.spawn(kind, h.pos + Vector2(22, 0))
			c.hp = 1000
			for i: int in 3:
				h.pos = p.sim_position + Vector2(40, 0)
				_strike(a, p, item, 1)
			var want: int = dmg / 2 if item == &"holy_light" and kind == plain else 0
			if item == &"holy_light":
				check_eq([1000 - c.hp, c.refused_ticks], [want, 0], "%s: spread on a %s, and nothing refused" % [item, kind])
			elif kind == plain:
				check(c.hp < 1000, "%s: on into a %s" % [item, kind])
			a.heretics.erase(h)
			c.pos = p.sim_position + Vector2(40, 0)
			var was: int = a.stat("third_hits")
			for i: int in 3:
				c.hp = 1000
				c.pos = p.sim_position + Vector2(40, 0)
				_strike(a, p, item, 1)
			check_eq(a.stat("third_hits") - was, int(kind == plain), "%s: three on a %s itself" % [item, kind])
			a.herd.list.erase(c)


func _check_sword() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "paladin", Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(6, 0))
	_strike(a, p, &"sword", 2)
	var was: float = h.pos.x
	check_between(was - p.sim_position.x, 13.9, 14.1, "two small pushes")
	_strike(a, p, &"sword", 1)
	check_between(h.pos.x - was, ThirdHit.num(&"sword", "push_px") - 0.1, ThirdHit.num(&"sword", "push_px") + 0.1, "the third throws it back")
	check_eq(a.bursts.size(), 1, "and it shows")


func _check_pickaxe() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "miner", Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(6, 0))
	_strike(a, p, &"pickaxe", 2)
	h.state = HereticSim.State.ATTACK
	_strike(a, p, &"pickaxe", 1)
	check(h.stun_ticks > 0 and h.state != HereticSim.State.ATTACK, "the third cuts off what it was about to do")
	var other: HereticSim = _foe(a, p.sim_position + Vector2(8, 10))
	h.pos = p.sim_position + Vector2(-2, 0)
	a.bursts.clear()
	_strike(a, p, &"pickaxe", 2)
	h.pos = p.sim_position + Vector2(6, 0)
	_strike(a, p, &"pickaxe", 1)
	check_eq(a.bursts.map(func(b: Arena.Burst) -> Vector2: return b.pos), [h.pos, other.pos], "the stars over each it stunned, where he stands")
	check(a.bursts.all(func(b: Arena.Burst) -> bool: return b.blow and b.kind == Arena.BurstKind.DAZE and b.radius == Config.SKILL_HEAL_SHOW_RADIUS_PX),
		"a basic blow's, as big as any daze's")


func _check_sickle() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "herbalist", Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(6, 0))
	_strike(a, p, &"sickle", 2)
	check_eq(h.slow_pct, 0, "two blows slow nobody")
	_strike(a, p, &"sickle", 1)
	check(a.bursts.size() == 1 and a.bursts[0].blow and a.bursts[0].arc_deg == Combat.attack_for(&"sickle").arc_deg, "its band is as wide as the swing")
	check(h.slow_pct == roundi(ThirdHit.num(&"sickle", "slow_pct")) and h.slow_ticks == roundi(ThirdHit.num(&"sickle", "slow_ticks")), "the third does")
	# a stronger slow (Slow.add) neither gives way to the third's nor lasts longer for it
	var mine: Vector2i = Vector2i(roundi(ThirdHit.num(&"sickle", "slow_pct")), roundi(ThirdHit.num(&"sickle", "slow_ticks")))
	for left: int in [mine.y * 3, mine.y / 2] as Array[int]:
		var foe: HereticSim = _foe(a, p.sim_position + Vector2(6, 0))
		h.hp = 0
		h = foe
		_strike(a, p, &"sickle", 2)
		a.slow_heretic(foe, mine.x + 30, left)
		_strike(a, p, &"sickle", 1)
		check_eq(Vector2i(foe.slow_pct, foe.slow_ticks), Vector2i(mine.x + 30, left), "a stronger slow with %d ticks left stays as it was" % left)
		check_eq(foe.slow_next, mine if left < mine.y else Vector2i.ZERO, "the third's waits only when it outlasts it")


## A priest's shield that takes the whole third blow takes what comes with it, whether it breaks just then or stands; one the blow goes through does
## not. It is a blow all the same.
func _check_shield() -> void:
	for item: StringName in [&"sword", &"pickaxe", &"sickle"] as Array[StringName]:
		for over: int in [16, 0, -1] as Array[int]:  # how much more than the blow it takes
			var holds: bool = over >= 0
			var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
			var p: Player = _player(a.data, "paladin", Vector2(160, 160))
			var h: HereticSim = _foe(a, p.sim_position + Vector2(6, 0))
			_strike(a, p, item, 2)
			h.shield = Combat.attack_for(item).damage + over
			h.shield_ticks = 600
			var was: Vector2 = h.pos
			a.bursts.clear()
			_strike(a, p, item, 1)
			var said: String = "%s on a shield that %s" % [item, "takes %+d" % over]
			check_eq(a.stat("third_hits"), 1, said + ": the third")
			var thrown: bool = h.pos.x - was.x > Config.HIT_PUSH_PX + 0.1
			check_eq(thrown or h.stun_ticks > 0 or h.slow_pct > 0, not holds, said + ": felt or not")
			check_eq(a.bursts.any(func(b: Arena.Burst) -> bool: return b.blow), not holds, said + ": shown or not")


func _check_bow() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "archer", Vector2(100, 160))
	var foes: Array[HereticSim] = []
	for px: float in [30.0, 60.0, 90.0] as Array[float]:
		foes.append(_foe(a, p.sim_position + Vector2(px, 0)))
	var dmg: int = Combat.attack_for(&"bow").damage
	_strike(a, p, &"bow", 2)
	check_eq(foes.map(func(h: HereticSim) -> int: return 1000 - h.hp), [2 * dmg, 0, 0], "two arrows stop at the first")
	_strike(a, p, &"bow", 1)
	check_eq(foes.map(func(h: HereticSim) -> int: return 1000 - h.hp), [3 * dmg, dmg, 0], "the third goes on to one more, each hit once")
	check(a.bursts.size() == 1 and a.bursts[0].kind == Arena.BurstKind.RAIN and a.bursts[0].blow, "and shows where it went through")
	_strike(a, p, &"bow", 2)
	check_eq(a.stat("third_hits"), 1, "what it met behind was no blow of its own")


func _check_holy_light() -> void:
	# a wall to the south of the one struck, 16 px thick, and one flush on its other side: 22 px off
	for walled: bool in [true, false]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		if walled:
			for x: int in range(6, 12):
				C.wall(d, Vector2i(x, 11))
		var a: Arena = _arena(d)
		var p: Player = _player(d, "cleric", Vector2(100, 11 * 16))
		var first: HereticSim = _foe(a, p.sim_position + Vector2(40, 0))
		var near: HereticSim = _foe(a, first.pos + Vector2(8, -18))
		var far: HereticSim = _foe(a, first.pos + Vector2(8, -40))
		var behind: HereticSim = _foe(a, first.pos + Vector2(0, 16 + Config.FEET_HEIGHT + 2))
		var wide: float = ThirdHit.num(&"holy_light", "spread_px")
		check(behind.pos.distance_to(first.pos) < wide - 1.0 and near.pos.distance_to(first.pos) < wide, "setup: both within its reach")
		var dmg: int = Combat.attack_for(&"holy_light").damage
		_strike(a, p, &"holy_light", 2)
		check(1000 - first.hp == 2 * dmg and near.hp == 1000, "two bolts: the one they meet")
		first.pos = p.sim_position + Vector2(40, 0)
		_strike(a, p, &"holy_light", 1)
		check(1000 - first.hp == 3 * dmg and 1000 - near.hp == dmg / 2, "the third spreads by half (%d)" % (1000 - near.hp))
		check(a.bursts.size() == 1 and a.bursts[0].kind == Arena.BurstKind.HOLY and a.bursts[0].blow and a.bursts[0].radius == wide, "and shows how far")
		check_eq([far.hp, 1000 - behind.hp], [1000, 0 if walled else dmg / 2], "not farther, nor through a wall (%s)" % walled)


## In a heap only the nearest feel it, whichever came first.
func _check_spread() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, "cleric", Vector2(100, 160))
	var first: HereticSim = _foe(a, p.sim_position + Vector2(40, 0))
	var round_: Array[HereticSim] = []
	for off: Vector2 in [Vector2(22, 0), Vector2(0, -10), Vector2(0, 20), Vector2(0, 12), Vector2(0, -21)] as Array[Vector2]:
		round_.append(_foe(a, first.pos + off))
	for i: int in 3:
		first.pos = p.sim_position + Vector2(40, 0)
		_strike(a, p, &"holy_light", 1)
	var dmg: int = Combat.attack_for(&"holy_light").damage
	check_eq(round_.map(func(h: HereticSim) -> int: return 1000 - h.hp), [0, dmg / 2, 0, dmg / 2, 0], "the two nearest of five")
	check_eq(Config.THIRD_SPREAD_MOST, 2, "as its card says")


## A leader is counted and takes his blow as always.
func _check_leader() -> void:
	var d: WorldData = P.open_dungeon()
	var a: Arena = P.fight_on(d, P.test_room([P.SPOT] as Array[Vector2i]))
	a.third.on = true
	var p: Player = _player(d, "paladin", a.boss.sim.pos + Vector2(-12, 0))
	a.boss.wake([p] as Array[Player])
	a.boss.frozen = true
	var hp: int = a.boss.sim.hp
	var at: Vector2 = a.boss.sim.pos
	_strike(a, p, &"sword", 3)
	check(a.stat("third_hits") == 1 and hp - a.boss.sim.hp == 3 * Combat.attack_for(&"sword").damage and a.boss.sim.pos == at and not a.boss.sim.stunned(),
		"three blows, no more, neither pushed nor stunned")
	check(a.bursts.is_empty(), "and nothing shows")
	for row: Array in [["archer", &"bow"], ["cleric", &"holy_light"]]:
		var cls: String = row[0]
		var item: StringName = row[1]
		var q: Player = _player(d, cls, a.boss.sim.pos + Vector2(-40, 0))
		var had: int = a.stat("third_hits")
		_strike(a, q, item, 3)
		check(a.stat("third_hits") == had + 1 and a.shots.is_empty() and a.bursts.is_empty(), "%s: the third shot stops in it like any, and nothing shows" % item)


## The weapon's card tells of it, where it works.
func _check_card() -> void:
	var p: Player = _player(C.open_world(), "archer", Vector2(100, 160))
	for item: StringName in Config.THIRD_HITS:
		var words: String = NamesKo.THIRD_HITS[item]
		for id: StringName in [item, StringName(item + "_t2")] as Array[StringName]:
			var s: ItemStack = ItemStack.new(id, 1, 0)
			p.third_on = true
			check(str(InfoCard.of_gear(s, p.inventory, p).blocks).contains(words.left(8)), "%s: its third" % id)
			p.third_on = false
			check(not str(InfoCard.of_gear(s, p.inventory, p).blocks).contains(words.left(8)), "%s: only there" % id)
	check(NamesKo.THIRD_HITS[&"sickle"].contains(NamesKo.span(roundi(ThirdHit.num(&"sickle", "slow_ticks")))), "the sickle's second is the table's")


## The game played alone has it, on every map with fights, and its card tells of it; so has a session (the host's arenas: tests/test_net_skills.gd).
func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_third"), "--test-no-spawns"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	check(main.arenas.size() > 1 and main.arenas.values().all(func(a: Arena) -> bool: return a.third.on), "played alone: on, on every map")
	main._physics_process(1.0 / 60.0)
	check(main.player.third_on and main.player.swat_on, "and the card tells of it, and of what Swat does")
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	main._physics_process(1.0 / 60.0)
	check(main.player.third_on and main.player.swat_on, "in a session too")
	main.net.client = null
	main.net.role = NetSession.Role.OFFLINE
	check(not Arena.new().third.on and not Arena.mirror(main.world.data).third.on, "an arena by itself and a client's mirror have none")


## What a foe sounds like as it is struck: higher at his second of three, whatever his weapon; not another's, not a skill's, not a rare creature's, not the poison's.
func _check_second() -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	var feel: Feel = add_node(Feel.new()) as Feel
	sfx.open = true
	sfx.clock_ms = 0
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, "paladin", Vector2(160, 160))
	var other: Player = _player(a.data, "paladin", Vector2(160, 176))
	p.inventory.slots[p.inventory.selected] = ItemStack.new(&"sword_t2", 1, 0)
	var cam: PlayerCamera = add_node(PlayerCamera.new()) as PlayerCamera
	cam.target = p
	var root: Node2D = Node2D.new()
	(add_node(Node2D.new()) as Node2D).add_child(root)  # what lies on the ground goes beside it
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, root)
	var foe: HereticSim = _foe(a, Vector2(168, 160))
	view.sync([p, other])
	for item: StringName in [&"sword_t2", &"bow", &"holy_light"]:
		p.strokes = Strokes.new()
		p.action_item = item
		var heard: Array[int] = []
		for i: int in 6:
			foe.pos = Vector2(168, 160)
			_strike(a, p, item, 1)
			heard.append(_struck_up(sfx, view, p, other, &"hit"))
			for t: int in 30:
				a._age_bursts([p])
		check_eq(heard, [0, 4, 0, 0, 4, 0] as Array[int], "%s: the second of three is higher" % item)
	p.action_item = &"sword_t2"
	p.strokes = Strokes.new()
	_strike(a, p, &"sword_t2", 1)
	_struck_up(sfx, view, p, other, &"hit")
	foe.pos = Vector2(168, 160)
	_strike(a, p, &"sword_t2", 1)
	feel._metal_frame = -Feel.METAL_SWING_FRAMES
	check_eq(_struck_up(sfx, view, p, other, &"blow_silver"), 4, "the metal over it as well")
	foe.pos = Vector2(168, 176)
	_strike(a, other, &"sword", 1)
	check_eq(_struck_up(sfx, view, p, other, &"hit"), 0, "another's blow then: as it is")
	a.striking = HereticSim.Struck.HAND_SKILL
	a.hit_heretic(foe, 3, p.get_instance_id())
	check_eq(_struck_up(sfx, view, p, other, &"hit"), 0, "his skill's: as it is")
	a.striking = HereticSim.Struck.BY_HAND
	foe.hurt_by = p.get_instance_id()
	foe.hurt_how = HereticSim.Struck.BY_HAND
	foe.poison_ticks = 100
	view.sync([p, other])
	foe.hp -= 1
	check_eq(_struck_up(sfx, view, p, other, &"hit"), 0, "the poison's: as it is")
	p.action_item = &"torch"
	foe.poison_ticks = 0
	view.sync([p, other])
	foe.hp -= 1
	check_eq(_struck_up(sfx, view, p, other, &"hit"), 0, "with what has no third: as it is")
	p.action_item = &"sword_t2"
	view.sync([p, other])
	check(Feel.second_shown, "setup: still his second")
	a.third.on = false
	view.sync([p, other])
	check(not Feel.second_shown, "where nobody counts: never")
	sfx.get_parent().remove_child(sfx)
	sfx.free()


## How many semitones over its own the last `ev` was heard, once the views have shown what was done.
func _struck_up(sfx: Sfx, view: CombatView, p: Player, other: Player, ev: StringName) -> int:
	sfx.clock_ms += 5000
	view.sync([p, other])
	for v: Sfx.Voice in sfx._voices:
		if (v.ev == ev or ev == &"hit" and v.ev == Feel.SECOND_HIT) and v.from_ms == sfx.clock_ms:
			return roundi((log(v.world.pitch_scale) / log(2.0) * 12.0 - SfxTable.semitones(ev)) / 4.0) * 4
	return -100


## An archer hears it in the string as he begins to draw, while the arrow still goes with his mouse, whether the ones before have met somebody or are on their way.
func _check_told() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures", "--class=archer"]))
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.inventory.slots[0] = ItemStack.new(&"bow", 1, 0)
	p.inventory.select(0)
	var a: Arena = main.arenas[main.current_map]
	var way: Vector2 = Vector2.ZERO  # one with nothing in it
	for to: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]:
		if way == Vector2.ZERO and range(0, 150, 4).all(func(px: int) -> bool: return not Movement.is_blocked(a.data, Aim.cell_of(p.sim_position + to * px))):
			way = to
	check(way != Vector2.ZERO, "setup: a way with nothing in it")
	for far: float in [30.0, 130.0]:  # the one before is there ere the next draw begins, or 5 ticks into it
		p.strokes = Strokes.new()
		await tree.physics_frame
		a.heretics.clear()
		var h: HereticSim = _foe(a, p.sim_position + way * far)
		p.test_aim = way * far
		var heard: Array[Vector2i] = []  # in which draw, at which of its ticks
		var plain: Array[int] = []
		var thirds: Array[int] = []
		var draws: int = 0
		var was: Array[int] = [_played(&"bow_draw_third"), _played(&"bow_draw"), a.stat("third_hits")]
		var tick_was: int = 1000
		Input.action_press(&"use_item")
		for t: int in 420:
			h.pos = p.sim_position + way * far
			h.stun_ticks = 10
			await tree.physics_frame
			var tick: int = p.action_tick if p.action_anim >= 0 else 1000
			draws += int(tick < tick_was)
			tick_was = tick
			if draws > 7:
				break
			var now: Array[int] = [_played(&"bow_draw_third"), _played(&"bow_draw"), a.stat("third_hits")]
			if now[0] > was[0]:
				heard.append(Vector2i(draws, tick))
			if now[1] > was[1]:
				plain.append(draws)
			if now[2] > was[2]:
				thirds.append(draws)
			was = now
		Input.action_release(&"use_item")
		var by_ear: Array = heard.map(func(at: Vector2i) -> int: return at.x)
		check_eq(by_ear, [3, 6], "%d px off: the third and the sixth draw (%s; the third blows met in %s)" % [far, heard, thirds])
		check(heard.all(func(at: Vector2i) -> bool: return at.y <= 1), "%d px off: as it begins (%s)" % [far, heard])
		check_eq(plain, [1, 2, 4, 5, 7], "%d px off: the others as they were" % far)
		await tree.physics_frame
		while p.action_anim >= 0:
			await tree.physics_frame
	p.strokes._turn = 2
	for item: StringName in [&"bow", Skills.FAN_SHOT]:
		p.action_item = item
		check_eq(p.third_drawn(), item == &"bow", "%s, the third of his arrows the next" % item)
	p.third_on = false
	p.action_item = &"bow"
	check(not p.third_drawn(), "nor where it does nothing")
	main.get_parent().remove_child(main)
	main.free()


static func _played(ev: StringName) -> int:
	return Sfx._live.played.get(ev, 0) if Sfx._live != null else -1
