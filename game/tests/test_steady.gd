extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §7 R79): who wears the silver armour does not flinch from a corruption pool's pulses (Arena._burn, Player.take_hit,
## PlayerSim.hurt `steady`): a bow shot, a holy water pour, the paladin's channel, a dash and a walk go on through them; the damage, the flash, the
## armour's wear and going down stay; no moment of invulnerability comes of it (another blow lands whole) and two pools over each other hurt no faster
## than one. Everyone else (tier-1 armour, the silver broken, none) flinches as before, and so does its wearer from fire and from a knife.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const D2 := preload("res://tests/test_dungeon2.gd")
const TICK: float = 1.0 / 60.0

var _nodes: Array[Node] = []


## A player on a fresh pool's middle in an open map.
class InPool:
	extends RefCounted
	var a: Arena
	var p: Player

	## One tick: the player's input (a click at `mouse`, a walk `dir`), then the arena.
	func tick(mouse: Vector2, dir: Vector2i = Vector2i.ZERO, click: bool = false) -> void:
		p.begin_tick()
		p.step_frame(p.make_frame(dir, p.sim_position + mouse, true, click, click), TICK)
		a.step([p] as Array[Player])

	## Stands until the pool's next pulse comes on the `left`-th tick from now.
	func to_pulse(left: int) -> void:
		var fire: Arena.Fire = a.pools[0]
		while (fire.age + left - 1) % fire.interval != 0:
			tick(Vector2(40, 0))


func run() -> Array[String]:
	_check_rule()
	_check_actions()
	_check_shield()
	_check_others()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## `armor`: &"" = none; `durability`: -1 = whole.
func in_pool(class_id: String, armor: StringName, item: StringName = &"", durability: int = -1) -> InPool:
	var s: InPool = InPool.new()
	var d: WorldData = C.open_world(Vector2i(40, 20))
	s.a = K.kind_arena(d)
	var at: Vector2 = C.feet(Vector2i(12, 10))
	D2.put_pool(s.a, at)
	s.p = Player.new()
	s.p.setup(d, class_id, at)
	_nodes.append(s.p)
	s.p.gear_on = true
	s.p.purify_on = true
	if not armor.is_empty():
		s.p.inventory.wear(ItemStack.new(armor, 1, 0))
		if durability >= 0:
			s.p.inventory.armor.durability = durability
	if not item.is_empty():
		s.p.inventory.add(item, 1)
		s.p.inventory.select(0)
	return s


func _check_rule() -> void:
	var inv: Inventory = Inventory.new()
	check(not Gear.steady(inv), "no armour: not steady")
	for item: StringName in [&"armor_t1", &"armor_rare", &"armor_t2"]:
		inv.wear(ItemStack.new(item, 1, 0))
		check_eq(Gear.steady(inv), item == &"armor_t2", "%s: steady only in silver" % item)
	inv.armor.durability = 0
	check(not Gear.steady(inv), "broken silver: not")


## The same thing done in a pool in silver (it finishes) and in tier-1 armour (the pulse cuts it off), both hurt.
func _check_actions() -> void:
	for armor: StringName in [&"armor_t2", &"armor_t1"]:
		var silver: bool = armor == &"armor_t2"
		# a bow shot
		var s: InPool = in_pool("archer", armor, &"bow")
		s.to_pulse(10)
		var landed: Array[StringName] = []
		s.p.action_impact.connect(func(i: StringName, _an: int, _t: Vector2i) -> void: landed.append(i))
		var hp: int = s.p.vitals.hp
		s.tick(Vector2(60, 0), Vector2i.ZERO, true)
		check_eq(s.p.action_anim, RigData.Anim.BOW, "%s: drawing in the pool" % armor)
		for i: int in 45:
			s.tick(Vector2(60, 0))
		check(hp > s.p.vitals.hp and s.p.inventory.armor.durability < Gear.max_durability(armor), "%s: the pulse hurt (%d) and wore it" % [armor, hp - s.p.vitals.hp])
		check_eq(landed.has(&"bow"), silver, "%s: the arrow" % armor)
		# holy water
		s = in_pool("cleric", armor, Purify.HOLY_WATER)
		s.to_pulse(3)
		landed.clear()
		s.p.action_impact.connect(func(i: StringName, _an: int, _t: Vector2i) -> void: landed.append(i))
		s.tick(Vector2(0, 4), Vector2i.ZERO, true)
		check_eq(s.p.action_anim, Config.HOLY_WATER_ANIM, "%s: pouring" % armor)
		for i2: int in 45:
			s.tick(Vector2(0, 4))
		check_eq(landed.has(Purify.HOLY_WATER), silver, "%s: the pour" % armor)
		# the purification: three seconds in it (the pool outlives it)
		s = in_pool("paladin", armor)
		var ends: Array[String] = []
		s.p.channel_done.connect(func(_c: Vector2i) -> void: ends.append("done"))
		s.p.channel_broken.connect(func(why: String) -> void: ends.append(why))
		hp = s.p.vitals.hp
		s.p.request_channel()
		for i3: int in Config.PURIFY_CHANNEL_TICKS + 5:
			s.tick(Vector2(8, 0))
		check_eq(ends, ["done" if silver else "hit"] as Array[String], "%s: the purification" % armor)
		check(s.p.vitals.hp < hp, "%s: it hurt (%d)" % [armor, hp - s.p.vitals.hp])
		# a walk: every tick moves it on
		s = in_pool("miner", armor)
		s.to_pulse(3)
		var stood: int = 0
		for i4: int in 8:
			var from: Vector2 = s.p.sim_position
			s.tick(Vector2(60, 0), Vector2i.RIGHT)
			stood += 1 if s.p.sim_position == from else 0
		check(s.p.vitals.hp < Config.PLAYER_HP_MAX and (stood == 0) == silver, "%s: the walk (%d ticks stood)" % [armor, stood])
		# a dash
		var sim: PlayerSim = s.p.to_sim()
		sim.vit.dash_ticks = 5
		sim.vit.dash_dir = Vector2i.RIGHT
		sim.vit.invuln_ticks = 0
		check(sim.hurt(4, silver) == 0 and sim.vit.dash_ticks == 5, "%s: a dash dodges a pulse, as before" % armor)


func _check_shield() -> void:
	var s: InPool = in_pool("paladin", &"armor_t2")
	s.to_pulse(1)
	var hp: int = s.p.vitals.hp
	s.tick(Vector2(40, 0))
	check(s.p.vitals.hp < hp and s.p.vitals.flash_ticks > 0 and not s.p.vitals.invulnerable() and not s.p.vitals.staggered(),
		"a pulse: hurt and flashed, no shield, no stagger")
	hp = s.p.vitals.hp
	check(s.p.take_hit(Config.HERETIC_DAMAGE, true) & PlayerSim.HURT != 0 and hp - s.p.vitals.hp == 7 and s.p.vitals.staggered() and s.p.vitals.invulnerable(),
		"a knife in the same tick lands whole, and staggers")
	# pools over each other: as fast as one
	var lost: Array[int] = []
	for pools: int in [1, 3]:
		s = in_pool("paladin", &"armor_t2")
		for k: int in pools - 1:
			for i: int in 7:
				s.tick(Vector2(40, 0))
			D2.put_pool(s.a, s.p.sim_position)
		s.to_pulse(1)
		hp = s.p.vitals.hp
		for i2: int in 150:
			s.tick(Vector2(40, 0))
		lost.append(hp - s.p.vitals.hp)
	check(lost[0] > 0 and lost[1] <= lost[0] + 1, "three pools hurt no faster than one: %s" % str(lost))
	# it can still take the last HP
	s = in_pool("cleric", &"armor_t2")
	s.p.vitals.hp = 1
	s.to_pulse(1)
	s.tick(Vector2(40, 0))
	check_eq(s.p.vitals.life, Vitals.Life.DOWN, "at 1 HP: down")


func _check_others() -> void:
	for how: String in ["none", "tier 1", "broken", "gear off"]:
		var armor: StringName = {"none": &"", "tier 1": &"armor_t1"}.get(how, &"armor_t2")
		var s: InPool = in_pool("paladin", armor, &"", 0 if how == "broken" else -1)
		s.p.gear_on = how != "gear off"
		s.to_pulse(1)
		s.tick(Vector2(40, 0))
		check(s.p.vitals.staggered() and not s.p.vitals.invulnerable() and s.a.stat("steady_hits") == 0,
			"%s: a pulse staggers as before (R84: no invulnerability after it)" % how)
	# loop 12-23: since R84's pulses shield nobody, pools over each other hurt (and held) everyone but the silver armour once each
	for armor2: StringName in [&"", &"armor_t1"] as Array[StringName]:
		var lost: Array[int] = []
		for pools: int in [1, 2, 3]:
			var o: InPool = in_pool("paladin", armor2)
			for k: int in pools - 1:
				for i: int in 15:  # half a pulse apart: what the saint's second phase leaves (two scatters 75 ticks apart)
					o.tick(Vector2(40, 0))
				D2.put_pool(o.a, o.p.sim_position)
			o.to_pulse(1)
			var hp: int = o.p.vitals.hp
			for i2: int in 150:
				o.tick(Vector2(40, 0))
			lost.append(hp - o.p.vitals.hp)
			var from: Vector2 = o.p.sim_position
			for i3: int in 60:
				o.tick(Vector2(40, 0), Vector2i.RIGHT)
			check(o.p.sim_position.distance_to(from) > o.a.pools[0].radius if not o.a.pools.is_empty() else true,
				"%s: out of %d pools on foot (%.0f px in a second)" % [armor2, pools, o.p.sim_position.distance_to(from)])
		check(lost[0] > 0 and lost[1] <= lost[0] + 1 and lost[2] <= lost[0] + 1, "'%s': pools over each other hurt no faster than one: %s" % [armor2, lost])
	# burning ground is no pool
	var f: InPool = in_pool("paladin", &"armor_t2")
	f.a._burn(f.a.pools[0], [f.p] as Array[Player])  # as Arena steps `fires`
	check(f.p.vitals.staggered() and f.p.vitals.invulnerable(), "burning ground staggers the silver armour too")
