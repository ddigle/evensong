extends "res://tests/base_test.gd"
## docs/design/combat.md "기본 공격의 셋째 타": the third blow in a row that meets a foe does what its weapon does (Config.THIRD_HITS), the first two and
## a slow third do not, its damage is the same, and a leader, a rare creature and an arena without it feel nothing.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const P := preload("res://tests/test_pillars.gd")

const SWINGS: Dictionary[StringName, int] = {&"sword": RigData.Anim.SWORD, &"bow": RigData.Anim.BOW, &"holy_light": RigData.Anim.MAGIC,
	&"pickaxe": RigData.Anim.PICKAXE, &"sickle": RigData.Anim.SICKLE}

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_run()
	_check_sword()
	_check_pickaxe()
	_check_sickle()
	_check_bow()
	_check_holy_light()
	_check_leader()
	_check_card()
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
		a.player_attack(p, item, Combat.aim_code(Vector2.RIGHT))
		while not a.shots.is_empty():
			for s: Arena.Shot in a.shots.duplicate():
				a._step_shot(s, [])
				if s.done:
					a.shots.erase(s)
		a.third.clock += 30


func _check_run() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "paladin", Vector2(160, 160))
	_strike(a, p, &"sword", 5)
	check_eq(a.stat("third_hits"), 0, "blows in the air count for nothing")
	var h: HereticSim = _foe(a, p.sim_position + Vector2(8, 0))
	var had: int = h.hp
	for want: int in [0, 0, 1, 1, 1, 2]:
		h.pos = p.sim_position + Vector2(8, 0)
		_strike(a, p, &"sword", 1)
		check_eq(a.stat("third_hits"), want, "every third")
	check_eq(had - h.hp, 6 * Combat.attack_for(&"sword").damage, "and not a point more")
	_strike(a, p, &"sword", 2)
	a.third.clock += Config.THIRD_GAP_TICKS
	h.pos = p.sim_position + Vector2(8, 0)
	_strike(a, p, &"sword", 1)
	check_eq(a.stat("third_hits"), 2, "after a rest it begins anew")
	var off: Arena = K.kind_arena(d)
	_foe(off, p.sim_position + Vector2(8, 0))
	_strike(off, p, &"sword", 6)
	check_eq(off.stat("third_hits"), 0, "a session's arena has none")
	for class_id: String in Config.CLASS_WEAPONS:
		var item: StringName = Config.CLASS_WEAPONS[class_id]
		check(Config.THIRD_HITS.has(item) and Config.THIRD_GAP_TICKS >= Player.action_ticks(SWINGS[item]) * 3 / 2, "%s has one, and time for the next blow (%d)" % [
			class_id, Player.action_ticks(SWINGS[item])])
	check(ThirdHit.num(&"sword_t2", "push_px") == ThirdHit.num(&"sword", "push_px") and ThirdHit.num(&"sword", "push_px") > 0.0, "a silver one the same")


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


func _check_sickle() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "herbalist", Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(6, 0))
	_strike(a, p, &"sickle", 2)
	check_eq(h.slow_pct, 0, "two blows slow nobody")
	_strike(a, p, &"sickle", 1)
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
	_strike(a, p, &"bow", 2)
	check_eq(a.stat("third_hits"), 1, "what it met behind was no blow of its own")


func _check_holy_light() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	C.wall(d, Vector2i(8, 11))
	C.wall(d, Vector2i(9, 11))
	var a: Arena = _arena(d)
	var p: Player = _player(d, "cleric", Vector2(100, 170))
	var first: HereticSim = _foe(a, p.sim_position + Vector2(40, 0))
	var near: HereticSim = _foe(a, first.pos + Vector2(8, -18))
	var far: HereticSim = _foe(a, first.pos + Vector2(8, -40))
	var behind: HereticSim = _foe(a, Vector2(8.5 * 16, 12 * 16 + 6))
	var dmg: int = Combat.attack_for(&"holy_light").damage
	_strike(a, p, &"holy_light", 2)
	check(1000 - first.hp == 2 * dmg and near.hp == 1000, "two bolts: the one they meet")
	first.pos = p.sim_position + Vector2(40, 0)
	near.pos = first.pos + Vector2(8, -18)
	_strike(a, p, &"holy_light", 1)
	check(1000 - first.hp == 3 * dmg and 1000 - near.hp == dmg / 2, "the third spreads by half (%d)" % (1000 - near.hp))
	check(far.hp == 1000 and behind.hp == 1000, "not farther, nor through a wall")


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
			check(not str(InfoCard.of_gear(s, p.inventory, p).blocks).contains(words.left(8)), "%s: not in a session" % id)
	check(NamesKo.THIRD_HITS[&"sickle"].contains(NamesKo.span(roundi(ThirdHit.num(&"sickle", "slow_ticks")))), "the sickle's second is the table's")
