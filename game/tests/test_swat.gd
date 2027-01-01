extends "res://tests/base_test.gd"
## A swing knocks a crossbow's bolt out of the air (Swat; docs/design/combat.md "화살 쳐 내기"): when, from where and which not, and what is seen of it (Stuck3D).

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

const HERE: Vector2i = Vector2i(20, 15)

var _a: Arena
var _p: Player
var _all: Array[Player] = []


func run() -> Array[String]:
	_check_when()
	_check_slowed()
	_check_over()
	_check_where()
	_check_which()
	_check_arrow()
	_check_seen()
	_check_card()
	return failures


func _setup(class_id: String = "paladin") -> void:
	_a = K.kind_arena(C.open_world(Vector2i(40, 30)))
	_a.swat.ticks = Swat.TICKS
	_p = Player.new()
	_p.setup(_a.data, class_id, C.feet(HERE))
	add_node(_p)
	_all.assign([_p])


## A crossbow's bolt let go `far` px from him, that flies at him along `way`.
func _bolt(way: Vector2, far: float) -> BossFight.Bolt:
	var h: HereticSim = HereticSim.new()
	h.kind = HereticSim.CROSSBOW
	h.pos = _p.sim_position - way * far
	var b: BossFight.Bolt = _a._bolt_of(h, way)
	_a.bolts.append(b)
	return b


## Bolt `b` flies; he swings `item` toward `aim` before tick `at` (-1: never). What stopped it.
func _fly(b: BossFight.Bolt, at: int, aim: Vector2, item: StringName = &"sword") -> String:
	_p.vitals.hp = 100
	_p.vitals.invuln_ticks = 0
	_a.swat._swings.clear()
	for t: int in 80:
		if t == at:
			_a.player_attack(_p, item, Combat.aim_code(aim), _all)
		_a.bolts = _a._step_bolts(_a.bolts, _all)
		_a.swat.step()
		if b.done:
			break
	return b.stopped_by


## A bolt that a talent slows near him (Talents.SPITS) is easier to take, but not by any swing, and one swing takes it once.
func _check_slowed() -> void:
	_setup()
	var plain: int = _ticks(Vector2.RIGHT).size()
	var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0)
	hat.rune = Talents.SPITS
	_p.gear_on = true
	_p.talents = Talents.new()
	_p.inventory.wear(hat)
	var slow: int = _ticks(Vector2.RIGHT).size()
	note("a sword takes a bolt at %d ticks, a slowed one at %d" % [plain, slow])
	check(slow > plain and slow <= plain * 2, "a slowed one at more of the ticks, twice as many at the most (%d, %d)" % [plain, slow])
	var before: int = _a.stat("bolt_struck")
	var at: PackedInt32Array = _ticks(Vector2.RIGHT)
	check_eq(_a.stat("bolt_struck") - before, at.size(), "each once")
	_p.inventory.wear(ItemStack.new(&"hat_t2", 1, 0))
	_p.talents = null


## The ticks at which a swing takes a bolt that comes along `way`.
func _ticks(way: Vector2, item: StringName = &"sword") -> PackedInt32Array:
	var out: PackedInt32Array = []
	for at: int in 40:
		if _fly(_bolt(way, 80.0), at, -way, item) == "struck":
			out.append(at)
	return out


func _check_when() -> void:
	check(Arena.new().swat.ticks < 0, "no arena has it by itself: Main and a session's host turn it on")
	_setup()
	check(_fly(_bolt(Vector2.LEFT, 80.0), -1, Vector2.RIGHT) == "player" and _p.vitals.hp < 100, "without a swing it hits him")
	check(_fly(_bolt(Vector2.LEFT, 80.0), 20, Vector2.RIGHT) == "struck" and _p.vitals.hp == 100, "one in time takes it and he is not hurt")
	for way: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(0.8, 0.6)] as Array[Vector2]:
		var ticks: PackedInt32Array = _ticks(way)
		if check(not ticks.is_empty(), "%s: some do" % way):
			check(ticks.size() in range(10, 17) and ticks[-1] - ticks[0] == ticks.size() - 1, "%s: any within a fifth of a second (%s)" % [way, ticks])
	var wide: int = _ticks(Vector2.LEFT).size()
	_a.swat.ticks = 0
	check(_ticks(Vector2.LEFT).size() == wide - Swat.TICKS, "so many of them after it has landed")
	_a.swat.ticks = -1
	check(_ticks(Vector2.LEFT).is_empty(), "where it is off none does")


## Through the arena's own tick, and nothing in the air while he swings: each swing is over in its time, and none waits for the first bolt.
func _check_over() -> void:
	_setup()
	for i: int in 3:
		_a.player_attack(_p, &"sword", Combat.aim_code(Vector2.RIGHT), _all)
		for t: int in 20:
			_a.step(_all)
	check(_a.swat._swings.is_empty(), "no swing is left when it is over (%d)" % _a.swat._swings.size())
	_p.vitals.hp = 100
	var b: BossFight.Bolt = _bolt(Vector2.LEFT, 14.0)
	for t: int in 6:
		_a.step(_all)
	check(b.stopped_by == "player" and _p.vitals.hp < 100, "an old swing takes nothing (%s)" % b.stopped_by)


func _check_where() -> void:
	_setup()
	check(_fly(_bolt(Vector2.LEFT, 80.0), 22, Vector2.LEFT) == "player", "not one that comes from behind")
	check(_fly(_bolt(Vector2.LEFT, 80.0), 22, Vector2(0.6, 0.8)) == "struck", "one from the side of where he swings does")
	check(_fly(_bolt(Vector2.LEFT, 22.0), 2, Vector2.RIGHT) == "struck", "one let go right before him as well, as he swings")
	check(_fly(_bolt(Vector2.LEFT, 22.0), 30, Vector2.RIGHT) == "player", "but not by itself")
	for c: Vector2i in [HERE + Vector2i(1, 0)] as Array[Vector2i]:
		C.wall(_a.data, c)
	check(_fly(_bolt(Vector2.LEFT, 80.0), 20, Vector2.RIGHT) == "wall", "nor through a wall")


func _check_which() -> void:
	for with: Array in [["miner", &"pickaxe", true], ["herbalist", &"sickle", true], ["archer", &"bow", false], ["cleric", &"holy_light", false]]:
		var class_id: String = with[0]
		var item: StringName = with[1]
		var takes: bool = with[2]
		_setup(class_id)
		var ticks: PackedInt32Array = _ticks(Vector2.LEFT, item)
		check(ticks.is_empty() != takes, "%s: %s" % [class_id, ticks])
	_setup()
	var b: BossFight.Bolt = _bolt(Vector2.LEFT, 80.0)
	_a.bolts.clear()
	_a.spits.append(b)
	for t: int in 40:
		if t == 20:
			_a.player_attack(_p, &"sword", Combat.aim_code(Vector2.RIGHT), _all)
		_a.spits = _a._step_bolts(_a.spits, _all)
		_a.swat.step()
	check(b.stopped_by == "player", "not a root's spit (%s)" % b.stopped_by)
	_a.swat.swung(_p, Vector2.RIGHT, Combat.attack_for(&"sword"))
	var first: BossFight.Bolt = _bolt(Vector2.LEFT, 40.0)
	first.pos = _p.sim_position + Vector2(16.0, 0.0)
	check(_a.swat.takes(_a.data, first) == _p, "his")
	_p.vitals.life = Vitals.Life.DOWN
	check(_a.swat.takes(_a.data, first) == null, "not one's who is down")


## An archer's arrow along `aim` at tick `at` while bolt `b` comes: what stopped the bolt. `item`: the piercing arrow, or the plain one of his bow.
func _meet(b: BossFight.Bolt, at: int, aim: Vector2, pierces: bool) -> String:
	_p.vitals.hp = 100
	_p.vitals.invuln_ticks = 0
	for t: int in 80:
		if t == at:
			_a.skill_shot(_p, Skills.PIERCING_ARROW, Combat.aim_code(aim), 13, Skills.num_f(Skills.PIERCING_ARROW, "reach_px"), Skills.num_f(Skills.PIERCING_ARROW, "speed"), pierces)
		_a.step(_all)
		if b.done:
			break
	return b.stopped_by


## The piercing arrow breaks a bolt it meets, far from him, and flies on; a plain arrow does not, nor one that goes another way, nor does any break a root's spit.
func _check_arrow() -> void:
	_setup("archer")
	var foe: HereticSim = _a.spawn_heretic(_p.sim_position + Vector2(140, 0), HereticSim.CROSSBOW)
	foe.stun_ticks = 600
	var was: int = foe.hp
	var b: BossFight.Bolt = _bolt(Vector2.LEFT, 130.0)
	check_eq(_meet(b, 2, Vector2.RIGHT, true), "struck", "it meets the bolt")
	check(_p.vitals.hp == 100 and b.pos.distance_to(_p.sim_position) > 40.0, "far from him (%.0f px)" % b.pos.distance_to(_p.sim_position))
	check(b.knocked.is_normalized() and b.knocked.dot(b.dir) < -0.5, "the bolt goes back, to a side (%s)" % b.knocked)
	for t: int in 40:
		_a.step(_all)
	check(foe.hp < was, "and the arrow flies on into who shot it")
	_setup("archer")
	check_eq(_meet(_bolt(Vector2.LEFT, 130.0), 2, Vector2.RIGHT, false), "player", "a plain arrow passes it by")
	_setup("archer")
	check_eq(_meet(_bolt(Vector2.LEFT, 130.0), 2, Vector2(0.9, 0.435), true), "player", "nor does one shot past it")
	_setup("archer")
	_a.swat.ticks = -1
	check_eq(_meet(_bolt(Vector2.LEFT, 130.0), 2, Vector2.RIGHT, true), "player", "not where no swing would (a guest's own arena: the host says)")
	_setup("archer")
	var spit: BossFight.Bolt = _bolt(Vector2.LEFT, 130.0)
	_a.bolts.clear()
	_a.spits.append(spit)
	check_eq(_meet(spit, 2, Vector2.RIGHT, true), "player", "nor a root's spit")
	check(NamesKo.skill_does(Skills.PIERCING_ARROW).contains("석궁의 화살"), "its card says so")


func _check_seen() -> void:
	_setup()
	var s: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
	s.setup(_a.data, Ground3D.new())
	var b: BossFight.Bolt = _bolt(Vector2.LEFT, 80.0)
	s.follow(_a, null, 0.01)
	if not check(_fly(b, 20, Vector2.RIGHT) == "struck", "it is knocked away"):
		return
	check(b.knocked.is_normalized() and b.knocked.dot(b.dir) < -0.5, "back, to a side (%s)" % b.knocked)
	s.follow(_a, null, 0.01)
	if not check(s.arrows.size() == 1 and s.arrows[0].turns != 0.0, "and seen to go"):
		return
	var one: Stuck3D.Arrow = s.arrows[0]
	var from: Transform3D = one.place
	check(Ground3D.px_of(from.origin).distance_to(b.pos) < 8.0 and one.look.r == Stuck3D.ENEMY and one.look.b > 0.95 and one.look.g > 0.95, "from where it was, as bright as it flew")
	var highest: float = 0.0
	for i: int in 40:
		s.follow(_a, null, Stuck3D.KNOCKED / 40.0)
		highest = maxf(highest, one.place.origin.y)
	check(highest > from.origin.y and one.place.origin.y < from.origin.y * 0.4, "up and down to the floor")
	check(is_equal_approx(one.look.b, Stuck3D.FOES) and one.at.distance_to(b.pos) > 20.0, "it lies there, dark")
	var lies: Vector3 = one.place.basis.x.normalized()
	check(absf(lies.y) < 0.6, "along the floor (%s)" % lies)
	s.follow(_a, null, Stuck3D.LIES)
	check(s.arrows.is_empty(), "and is soon gone")


## The card of a weapon that can says so, and only where it works: not with one that shoots, nor for a session's players, nor what is to be made.
func _check_card() -> void:
	for with: Array in [["paladin", &"sword"], ["miner", &"pickaxe_t2"], ["herbalist", &"sickle"], ["thief", &"dagger"], ["archer", &"bow"], ["cleric", &"holy_light_t2"]]:
		var class_id: String = with[0]
		var item: StringName = with[1]
		_setup(class_id)
		var s: ItemStack = ItemStack.new(item, 1, 0)
		var can: bool = class_id not in ["archer", "cleric"]
		_p.swat_on = true
		check((InfoCard.swat_line(s, _p) == NamesKo.SWAT) == can and Swat.can(_p, item) == can, "%s's %s: %s" % [class_id, item, can])
		if Gear.base(item) == item:
			check(InfoCard.of_gear(s, _p.inventory, _p).says(NamesKo.SWAT) == can, "%s's %s: on its card" % [class_id, item])
		_p.swat_on = false
		check(not InfoCard.of_gear(s, _p.inventory, _p).says(NamesKo.SWAT), "%s: not where it does nothing" % item)
	_p.swat_on = true
	for r: Crafting.Recipe in Crafting.recipes():
		if Swat.can(_p, r.output):
			check(not InfoCard.of_recipe(r, "paladin", _p.inventory, null).says(NamesKo.SWAT), "%s: not on what is to be made" % r.output)
