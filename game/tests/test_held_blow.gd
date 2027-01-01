extends "res://tests/base_test.gd"
## The attack held down while he walks: the next blow by hand waits till it would meet somebody (combat/held_blow.gd, docs/design/combat.md "누른 채 다가가기").

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
const HERE: Vector2i = Vector2i(12, 10)
const TICK: float = 1.0 / Config.NET_TICK_RATE

var _begun: int = 0


func run() -> Array[String]:
	_check_walks_up()
	_check_mashes()
	_check_keeps_off()
	_check_fire()
	_check_as_ever()
	_check_what_stands()
	_check_boss()
	return failures


func _hand(a: Arena, item: StringName, class_id: String = "paladin") -> Player:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(a.data, class_id, C.feet(HERE))
	p.arena_provider = func() -> Arena: return a
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.selected = 0
	p.action_started.connect(func(_item: StringName, _anim: int, _cell: Vector2i) -> void: _begun += 1)
	add_node(p)
	_begun = 0
	return p


func _gone(p: Player) -> void:
	p.get_parent().remove_child(p)
	p.free()


## `n` ticks with the attack held, pressed on the first if `press`, the walk keys at `dir` and the mouse on `at`; each time `each` first. How many blows began.
func _hold(p: Player, n: int, dir: Vector2i, at: Callable, press: bool = true, each: Callable = Callable()) -> int:
	var was: int = _begun
	for t: int in n:
		if each.is_valid():
			each.call()
		var mouse: Vector2 = at.call()
		p.begin_tick()
		p.tick_controls(dir, mouse, true, press and t == 0, true, TICK)
	return _begun - was


## One that stands five tiles off: the press cuts the air, then he walks, and the next begins as soon as it is under his blade.
func _check_walks_up() -> void:
	for id: StringName in [&"sword", &"pickaxe", &"sickle"] as Array[StringName]:
		for was: bool in [true, false] as Array[bool]:
			HeldBlow.off = was
			var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
			var p: Player = _hand(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(80, 0))
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			var swing: int = Player.action_ticks(ItemDB.get_def(id).action)
			check_eq(_hold(p, swing, Vector2i.RIGHT, at), 1, "%s: the press is a blow at once" % id)
			var more: int = _hold(p, 70, Vector2i.RIGHT, at, false)
			var far: float = foe.pos.distance_to(p.sim_position)
			if was:
				check(more > 0 and far > 75.0, "%s, as it was: he stands and cuts the air (%d blows, %.0f px off)" % [id, more, far])
			else:
				check(more == 1 and far <= Combat.attack_for(id).reach and far > Combat.attack_for(id).reach - 3.0, "%s: one more, and that as he comes to it (%d, %.1f px)" % [id, more, far])
			_gone(p)
	HeldBlow.off = false


## Clicks one upon another are the button held on; one by itself is a blow, whoever is there.
func _check_mashes() -> void:
	for every: int in [10, HeldBlow.MASH_TICKS - 1, HeldBlow.MASH_TICKS, 60] as Array[int]:
		var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
		var p: Player = _hand(a, &"sword")
		var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(80, 0))
		for t: int in 125:
			p.begin_tick()
			p.tick_controls(Vector2i.RIGHT, Combat.body_centre(foe.pos), true, t % every == 0, false, TICK)
		var far: float = foe.pos.distance_to(p.sim_position)
		if every < HeldBlow.MASH_TICKS:
			check(_begun == 2 and far <= Combat.attack_for(&"sword").reach, "a click every %d ticks: the first, and one as he comes to it (%d, %.1f px)" % [every, _begun, far])
		else:
			check_eq(_begun, 3, "a click every %d ticks: a blow each time he can" % every)
		_gone(p)


## One that backs off as he comes: not while it would be out of his reach by then, and as soon as it stands.
func _check_keeps_off() -> void:
	var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
	var p: Player = _hand(a, &"sword")
	var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(20, 0))
	var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
	var pace: Array[float] = [Config.WALK_SPEED * TICK]
	var backs: Callable = func() -> void: foe.pos.x += pace[0]
	_hold(p, 1, Vector2i.ZERO, at, false, backs)
	p.action_anim = -1
	p.action_tick = 0
	check_eq(_hold(p, 12, Vector2i.RIGHT, at, false, backs), 0, "it walks off as fast as he comes: he keeps on")
	check(foe.pos.distance_to(p.sim_position) < Combat.attack_for(&"sword").reach, "though it is under his blade now")
	pace[0] = 0.0
	check_eq(_hold(p, HeldBlow.WATCH_TICKS + 1, Vector2i.RIGHT, at, false, backs), 1, "it stands: now")
	_gone(p)


## In a fire or a pool on the ground he walks out before he does anything else, whoever is there; who stands still does as ever.
func _check_fire() -> void:
	for id: StringName in [&"sword", &"bow", &"holy_light"] as Array[StringName]:
		var class_id: String = {&"sword": "paladin", &"bow": "archer", &"holy_light": "cleric"}[id]
		for pool: bool in [false, true] as Array[bool]:
			var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
			var p: Player = _hand(a, id, class_id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(20, 0))
			var what: String = "%s in a %s" % [id, "pool" if pool else "fire"]
			if pool:
				a.add_pool(p.sim_position, 20.0, 600, 30, 4)
			else:
				a._lay_fire(p.sim_position, 4)
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			check(a.burns(p), "%s: it burns him" % what)
			var out: int = ceili(20.0 / (Config.WALK_SPEED * TICK))
			check_eq(_hold(p, out, Vector2i.LEFT, at, false), 0, "%s: he walks out first" % what)
			check(not a.burns(p), "%s: and is out of it (%.1f px)" % [what, p.sim_position.distance_to(C.feet(HERE))])
			p.teleport(C.feet(HERE))
			check_eq(_hold(p, 2, Vector2i.ZERO, at, false), 1, "%s: standing still, as ever" % what)
			_gone(p)
	var b: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
	var q: Player = _hand(b, &"bow", "archer")
	q.gear_on = true
	b.add_pool(q.sim_position, 20.0, 600, 30, 4)
	q.inventory.armor = ItemStack.new(Config.STEADY_ARMOR[0], 1, 0)
	check(not b.burns(q), "a pool under one it does not have reel")
	b._lay_fire(q.sim_position, 4)
	check(b.burns(q), "a fire does, whatever he wears")
	_gone(q)


## What waits for nobody.
func _check_as_ever() -> void:
	var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
	var nobody: Callable = func() -> Vector2: return C.feet(HERE) + Vector2(60, 0)
	for row: Array in [[&"sword", "paladin", Vector2i.ZERO, true, "he stands"], [&"bow", "archer", Vector2i.RIGHT, true, "a bow"], [&"holy_light", "cleric", Vector2i.RIGHT, true, "a staff"],
			[Forest.AXE, "miner", Vector2i.ZERO, true, "an axe, he stands"], [Forest.AXE, "miner", Vector2i.RIGHT, false, "an axe and no tree (RightTool.idle)"], [&"sword", "paladin", Vector2i.RIGHT, false, "a sword, and he walks"]] as Array[Array]:
		var item: StringName = row[0]
		var class_id: String = row[1]
		var dir: Vector2i = row[2]
		var p: Player = _hand(a, item, class_id)
		var n: int = _hold(p, Player.action_ticks(ItemDB.get_def(item).action) * 2 + 2, dir, nobody)
		check_eq(n, 3 if row[3] else 1, "%s: %s" % [row[4], "one after the other" if row[3] else "the press alone"])
		_gone(p)
	var q: Player = _hand(a, &"sword")
	q.arena_provider = Callable()
	check_eq(_hold(q, Player.action_ticks(RigData.Anim.SWORD) * 2 + 2, Vector2i.RIGHT, nobody), 3, "nobody to ask who is there: as it was")
	_gone(q)


## What is no foe: an animal, a root, a wall to mine, a crop to cut. And a wall for one who does not mine.
func _check_what_stands() -> void:
	var d: WorldData = C.open_world(Vector2i(30, 20))
	var a: Arena = K.kind_arena(d)
	a.herd = Creatures.mirror(d)
	var deer: CreatureSim = CreatureSim.new()
	deer.id = 3
	deer.kind = &"deer"
	deer.hp = deer.hp_max()
	deer.pos = C.feet(HERE) + Vector2(16, 0)
	check_eq(_next(a, &"sword"), true, "nothing there")
	a.herd.list.append(deer)
	check_eq(_next(a, &"sword"), false, "an animal")
	a.herd.list.clear()
	var root: HereticSim = a.spawn_heretic(C.feet(HERE) + Vector2(16, 0), HereticSim.ROOT)
	check_eq(_next(a, &"pickaxe"), false, "a root")
	root.hp = 0
	root.state = HereticSim.State.DEAD
	check_eq(_next(a, &"pickaxe"), true, "a dead one")
	a.heretics.clear()
	d.set_value(WorldData.Layer.VEGETATION, HERE + Vector2i.RIGHT, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
	check_eq([_next(a, &"sickle"), _next(a, &"sword")], [false, true], "a crop: the sickle's only")
	C.wall(d, HERE + Vector2i.RIGHT)
	check_eq([_next(a, &"pickaxe"), _next(a, &"sword")], [false, true], "a wall: the pickaxe's only")
	a.spawn_heretic(C.feet(HERE) + Vector2(-16, 0))
	check_eq(_next(a, &"sword"), true, "a foe behind his back")


## Whether the next blow to the right with `item` waits.
func _next(a: Arena, item: StringName) -> bool:
	var p: Player = _hand(a, item, "miner" if item == &"pickaxe" else "herbalist" if item == &"sickle" else "paladin")
	p.held_blow.watch(a, p.sim_position)
	var waits: bool = p.held_blow.waits(a, p, p.inventory.selected_stack(), Combat.aim_code(Vector2.RIGHT), HERE + Vector2i.RIGHT)
	_gone(p)
	return waits


func _check_boss() -> void:
	var d: WorldData = B.open_dungeon()
	var a: Arena = B.fight_on(d, B.test_room())
	var p: Player = _hand(a, &"sword")
	B.wake_frozen(a, [p] as Array[Player])
	for far: float in [20.0, 90.0] as Array[float]:
		p.teleport(a.boss.sim.pos + Vector2(-far, 0))
		p.held_blow.watch(a, p.sim_position)
		check_eq(p.held_blow.waits(a, p, p.inventory.selected_stack(), Combat.aim_code(Vector2.RIGHT), Aim.feet_cell(p.sim_position) + Vector2i.RIGHT), far > 50.0, "the leader %.0f px off" % far)
	_gone(p)
