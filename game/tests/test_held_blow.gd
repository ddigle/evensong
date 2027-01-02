extends "res://tests/base_test.gd"
## The attack held down while he walks: the next blow by hand waits till it would meet somebody (combat/held_blow.gd, docs/design/combat.md "누른 채 다가가기").

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
const HERE: Vector2i = Vector2i(12, 10)
const TICK: float = 1.0 / Config.NET_TICK_RATE

var _lit: int = 0
var _begun: int = 0


func run() -> Array[String]:
	_check_walks_up()
	_check_first_press()
	_check_mashes()
	_check_keeps_off()
	_check_click()
	_check_fire()
	_check_round_shield()
	_check_as_ever()
	_check_what_stands()
	_check_past_walls()
	_check_out_of_shot()
	_check_stuck()
	_check_boss()
	_check_skills()
	_check_skill_at_once()
	_check_skill_given_up()
	_check_keys_lifted()
	_check_skill_lost_sight()
	_check_guest()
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


## One that stands six tiles off: the press cuts the air, then he walks, and the next begins as soon as it is under his blade. Nearer the first is that one.
func _check_walks_up() -> void:
	for id: StringName in [&"sword", &"pickaxe", &"sickle"] as Array[StringName]:
		for was: bool in [true, false] as Array[bool]:
			HeldBlow.off = was
			var b: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
			var q: Player = _hand(b, id)
			var near: HereticSim = b.spawn_heretic(q.sim_position + Vector2(HeldBlow.NEAR_PX - 2.0, 0))
			var on: Callable = func() -> Vector2: return Combat.body_centre(near.pos)
			if was:
				check_eq(_hold(q, 1, Vector2i.RIGHT, on), 1, "%s, as it was: the press is a blow, whoever is near" % id)
			else:
				var reach: float = Combat.attack_for(id).reach
				check_eq(_hold(q, floori((HeldBlow.NEAR_PX - 2.0 - reach) / (Config.WALK_SPEED * TICK)), Vector2i.RIGHT, on), 0, "%s: no blow on the way to one that is near" % id)
				check_eq(_hold(q, 4, Vector2i.RIGHT, on, false), 1, "%s: the first as he comes to it" % id)
				check(near.pos.distance_to(q.sim_position) <= reach, "%s: and it meets it (%.1f px)" % [id, near.pos.distance_to(q.sim_position)])
			_gone(q)
			var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
			var p: Player = _hand(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(96, 0))
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			var swing: int = Player.action_ticks(ItemDB.get_def(id).action)
			check_eq(_hold(p, swing, Vector2i.RIGHT, at), 1, "%s: the press is a blow at once" % id)
			var more: int = _hold(p, 84, Vector2i.RIGHT, at, false)
			var far: float = foe.pos.distance_to(p.sim_position)
			if was:
				check(more > 0 and far > 75.0, "%s, as it was: he stands and cuts the air (%d blows, %.0f px off)" % [id, more, far])
			else:
				check(more == 1 and far <= Combat.attack_for(id).reach and far > Combat.attack_for(id).reach - 3.0, "%s: one more, and that as he comes to it (%d, %.1f px)" % [id, more, far])
			_gone(p)
	HeldBlow.off = false


## Somebody near whom he does not reach yet, and the button down for so many ticks: let go soon it was a click, and the blow goes then; later it owes him none.
## It is shown to wait as long as it does, and never while he stands, or with nobody before him.
func _check_first_press() -> void:
	for row: Array in [["let go soon", 5, 66.0, Vector2i.RIGHT, 5], ["let go at the last", HeldBlow.HELD_TICKS - 1, 76.0, Vector2i.RIGHT, HeldBlow.HELD_TICKS - 1], ["let go late", HeldBlow.HELD_TICKS + 2, 78.0, Vector2i.RIGHT, -1],
			["let go late, and close from the first", HeldBlow.HELD_TICKS + 2, 48.0, Vector2i.RIGHT, 19],
			["nobody near", 40, HeldBlow.NEAR_PX + 4.0, Vector2i.RIGHT, 0], ["he stands", 40, 66.0, Vector2i.ZERO, 0], ["behind him", 40, -66.0, Vector2i.RIGHT, 0],
			["a hound", 40, 66.0, Vector2i.RIGHT, 0, HereticSim.HOUND], ["a hound a step or two off, as a click", 40, 48.0, Vector2i.RIGHT, 19, HereticSim.HOUND],
			["a hound, and somebody behind it", 5, 62.0, Vector2i.RIGHT, 5, HereticSim.HOUND, 70.0]] as Array[Array]:
		var what: String = row[0]
		var down: int = row[1]
		var far: float = row[2]
		var dir: Vector2i = row[3]
		var goes: int = row[4]
		var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
		var p: Player = _hand(a, &"sword")
		var kind: StringName = row[5] if row.size() > 5 else HereticSim.KNIFE
		var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(far, 0), kind)
		if row.size() > 6:
			var behind: float = row[6]
			a.spawn_heretic(p.sim_position + Vector2(behind, 0))
		var began: int = -1
		var lit: int = 0
		for t: int in down + 6:
			p.begin_tick()
			p.tick_controls(dir, Combat.body_centre(foe.pos), true, t == 0, t < down, TICK)
			lit += int(p.click_waits)
			if p.action_anim >= 0:
				began = t
				break
		check_eq(began, goes, "%s: its blow" % what)
		check_eq(lit, goes if goes >= 0 else down, "%s: shown to wait" % what)
		_gone(p)
	var b: Arena = K.kind_arena(C.open_world(Vector2i(40, 20)))
	var q: Player = _hand(b, &"sword")
	var gone: HereticSim = b.spawn_heretic(q.sim_position + Vector2(70, 0))
	var at: Callable = func() -> Vector2: return Combat.body_centre(gone.pos)
	_hold(q, HeldBlow.HELD_TICKS + 1, Vector2i.RIGHT, at)
	gone.hp = 0
	gone.state = HereticSim.State.DEAD
	check_eq(_hold(q, 30, Vector2i.RIGHT, at, false), 0, "it fell to somebody else: no blow at the air")
	_gone(q)


## Clicks one upon another are the button held on; one by itself, and nobody close before him, is a blow.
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


## A click by itself, WATCH_TICKS after he set out `dir`: how many ticks later its blow began (-1: never). `foe` walks `pace` px a tick to the right;
## he dashes in tick `dash` after the click, and lets go of the walk keys in tick `stops`. _lit: in how many ticks it was shown to wait.
func _click(p: Player, n: int, dir: Vector2i, foe: HereticSim, pace: float, dash: int, stops: int) -> int:
	_lit = 0
	for t: int in range(-HeldBlow.WATCH_TICKS, n):
		foe.pos.x += pace
		var mouse: Vector2 = Combat.body_centre(foe.pos)
		p.begin_tick()
		p.tick_controls(dir if t < stops else Vector2i.ZERO, mouse, true, t == 0, t >= 0 and t < 4, TICK, t == dash)
		_lit += int(p.click_waits)
		if p.action_anim >= 0:
			return t
	return -1


## On the way to somebody just before him it waits for the steps he is short, and for one that backs off slower than he comes; else it swings at once, as ever.
func _check_click() -> void:
	for id: StringName in [&"sword", &"pickaxe", &"sickle"] as Array[StringName]:
		var reach: float = Combat.attack_for(id).reach
		for row: Array in [["a step short", reach + 14.0, 0.0, Vector2i.RIGHT], ["it backs off", reach - 3.0, 0.5, Vector2i.RIGHT], ["it runs as fast", reach - 3.0, 1.2, Vector2i.RIGHT],
				["two steps more", reach + HeldBlow.CLICK_PX + 3.0, 0.0, Vector2i.RIGHT], ["far off", HeldBlow.NEAR_PX + 3.0, 0.0, Vector2i.RIGHT], ["he stands", reach + 14.0, 0.0, Vector2i.ZERO], ["he walks away", reach + 14.0, 0.0, Vector2i.LEFT],
				["in his reach", reach - 4.0, 0.0, Vector2i.RIGHT], ["he dashes", reach + 14.0, 0.0, Vector2i.RIGHT], ["he stops", reach + 14.0, 0.0, Vector2i.RIGHT]] as Array[Array]:
			var what: String = row[0]
			var far: float = row[1]
			var pace: float = row[2]
			var dir: Vector2i = row[3]
			var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
			var p: Player = _hand(a, id)
			var nears: float = (dir.x * Config.WALK_SPEED * TICK - pace) * HeldBlow.WATCH_TICKS  # till the click
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(far + nears, 0))
			var t: int = _click(p, 60, dir, foe, pace, 2 if what == "he dashes" else 999, 3 if what == "he stops" else 999)
			var lands: float = foe.pos.distance_to(p.sim_position) + pace * Combat.impact_tick(id)
			match what:
				"a step short":
					check(t > 5 and t < 16 and lands <= reach, "%s, %s: as he comes to it (tick %d, %.1f px)" % [id, what, t, lands])
				"two steps more":  # within the click's own way by the time it is let go
					check(t > 15 and t < HeldBlow.CLICK_TICKS and lands <= reach, "%s, %s: as he comes to it (tick %d, %.1f px)" % [id, what, t, lands])
				"it backs off":
					check(t > 0 and t < HeldBlow.CLICK_TICKS and lands <= reach, "%s, %s: when it will meet it (tick %d, %.1f px)" % [id, what, t, lands])
				"it runs as fast":
					check(t > HeldBlow.CLICK_TICKS - 4 and t < HeldBlow.CLICK_TICKS, "%s, %s: after all (tick %d)" % [id, what, t])
				"he dashes":
					check_eq(t, -1, "%s, %s: never after" % [id, what])
				"he stops":
					check_eq(t, 3, "%s, %s: where he stands" % [id, what])
				_:
					check_eq(t, 0, "%s, %s: at once" % [id, what])
			check_eq(_lit, 2 if what == "he dashes" else t, "%s, %s: it is shown from the click till it goes" % [id, what])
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
			check_eq(_hold(p, HeldBlow.LIFT_TICKS, Vector2i.ZERO, at, false), 0, "%s: the keys only just up, and he may walk on yet" % what)
			check_eq(_hold(p, 2, Vector2i.ZERO, at, false), 1, "%s: standing still, as ever" % what)
			_gone(p)
	var b: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
	var q: Player = _hand(b, &"bow", "archer")
	q.gear_on = true
	b.add_pool(q.sim_position, 20.0, 600, 30, 4)
	q.inventory.armor = ItemStack.new(Config.STEADY_ARMOR[0], 1, 0)
	check(not b.burns(q), "a pool under one it does not have reel")
	b._lay_fire(q.sim_position, 4)
	check(b.burns(q), "a fire does, in silver")
	q.inventory.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t3", 1, 0))
	check(not b.burns(q), "and breaks off no blow under the hat that holds against it")
	_gone(q)


## The horned one at its attack, its shield to him: with the button held he strikes it if he walks at it, and walks on if he goes round it, till its back is to him.
func _check_round_shield() -> void:
	for row: Array in [[&"sword", "paladin"], [&"pickaxe", "miner"], [&"sickle", "herbalist"]] as Array[Array]:
		var id: StringName = row[0]
		var class_id: String = row[1]
		var a: Arena = K.kind_arena(C.open_world(Vector2i(30, 20)))
		var p: Player = _hand(a, id, class_id)
		var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(17, 7), HereticSim.HORNED)  # 22 degrees off straight right
		var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
		for c: Array in [["it turns with him yet", HereticSim.State.CHASE, RigData.Dir.WEST, 0, Vector2i(1, -1), 1], ["past its front", HereticSim.State.ATTACK, RigData.Dir.WEST, 0, Vector2i(1, -1), 0],
				["straight at it", HereticSim.State.ATTACK, RigData.Dir.WEST, 0, Vector2i.RIGHT, 1], ["its back to him", HereticSim.State.ATTACK, RigData.Dir.EAST, 0, Vector2i(1, -1), 1],
				["stunned", HereticSim.State.ATTACK, RigData.Dir.WEST, 30, Vector2i(1, -1), 1], ["he stands", HereticSim.State.ATTACK, RigData.Dir.WEST, 0, Vector2i.ZERO, 1]] as Array[Array]:
			_fresh(p)
			foe.state = c[1]
			foe.facing = c[2]
			foe.stun_ticks = c[3]
			var way: Vector2i = c[4]
			var wanted: int = c[5]
			check_eq(_hold(p, 4 if way != Vector2i.ZERO else HeldBlow.LIFT_TICKS + 2, way, at, false), wanted, "%s, %s: held" % [id, c[0]])
			if c[0] == "past its front":
				_fresh(p)
				check_eq(_one_click(p, way, at), 1, "%s: a click by itself strikes the shield" % id)
				_fresh(p)
				var other: HereticSim = a.spawn_heretic(p.sim_position + Vector2(16, 10))
				check_eq(_hold(p, 4, way, at, false), 1, "%s: and who stands beside it is struck" % id)
				a.heretics.erase(other)
		_gone(p)


## As he stood at first, no blow and no click of his behind him.
func _fresh(p: Player) -> void:
	for t: int in 60:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, p.sim_position, true, false, false, TICK)
	p.teleport(C.feet(HERE))


## One tick with the button, `dir` held, and three without: the blows begun.
func _one_click(p: Player, dir: Vector2i, at: Callable) -> int:
	var was: int = _begun
	for t: int in 4:
		var mouse: Vector2 = at.call()
		p.begin_tick()
		p.tick_controls(dir, mouse, true, t == 0, t == 0, TICK)
	return _begun - was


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
	check_eq([_next(a, &"sword"), _next(a, &"sickle")], [false, false], "under a blade it is as anybody")
	root.pos = C.feet(HERE) + Vector2(32, 0)
	check_eq([_next(a, &"pickaxe"), _next(a, &"sword"), _next(a, &"sickle")], [false, true, true], "a root two tiles off, the mouse on the tile between: dug out, and no blade comes to it")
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


## The tile beside him is a wall's or a crop's, and somebody is farther on: whom he walks at, and when he digs or cuts all the same.
func _check_past_walls() -> void:
	var side: Vector2i = HERE + Vector2i(1, 1)
	for row: Array in [["rock", Walls.KIND_ROCK, &"pickaxe", Vector2(60, 0), true], ["rock, nobody there", Walls.KIND_ROCK, &"pickaxe", Vector2.ZERO, false],
			["rock, and one off to the side", Walls.KIND_ROCK, &"pickaxe", Vector2(30, -52), false], ["rock, and one too far", Walls.KIND_ROCK, &"pickaxe", Vector2(HeldBlow.SKILL_NEAR_PX + 4.0, 0), false],
			["rock, and one behind rock", Walls.KIND_ROCK, &"pickaxe", Vector2(60, 0), false, true],
			["what nobody breaks", Walls.KIND_BEDROCK, &"pickaxe", Vector2(60, 0), true, true], ["his own wall", Walls.KIND_STONE, &"pickaxe", Vector2(60, 0), true, true],
			["what nobody breaks, nobody there", Walls.KIND_BEDROCK, &"pickaxe", Vector2.ZERO, false],
			["a ripe crop", Walls.KIND_NONE, &"sickle", Vector2(60, 0), true], ["a ripe crop, nobody there", Walls.KIND_NONE, &"sickle", Vector2.ZERO, false]] as Array[Array]:
		var what: String = row[0]
		var kind: int = row[1]
		var item: StringName = row[2]
		var off: Vector2 = row[3]
		var d: WorldData = C.open_world(Vector2i(30, 20))
		if kind == Walls.KIND_NONE:
			d.set_value(WorldData.Layer.VEGETATION, side, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
		else:
			d.set_value(WorldData.Layer.WALL, side, Walls.pack(kind, 0))
		if row.size() > 5:
			for y: int in range(-2, 3):
				C.wall(d, HERE + Vector2i(2, y))
		var a: Arena = K.kind_arena(d)
		if off != Vector2.ZERO:
			a.spawn_heretic(C.feet(HERE) + off)
		check_eq(_next(a, item, side), row[4], "beside him %s: he goes on" % what)
	var e: WorldData = C.open_world(Vector2i(30, 20))
	var b: Arena = K.kind_arena(e)
	b.spawn_heretic(C.feet(HERE) + Vector2(32, 0), HereticSim.ROOT)
	check_eq(_next(b, &"pickaxe"), false, "a root two tiles off is dug at")
	e.set_value(WorldData.Layer.PLACEABLE, HERE + Vector2i.RIGHT, WorldData.PLACEABLE_TREE)
	check_eq(_next(b, &"pickaxe"), true, "and not past a tree: no swing of his gets there")
	for somebody: bool in [false, true] as Array[bool]:
		var g: WorldData = C.open_world(Vector2i(30, 20))
		for y: int in Config.SHRINE_FOOTPRINT.y:
			for x: int in Config.SHRINE_FOOTPRINT.x:
				g.set_value(WorldData.Layer.PLACEABLE, HERE + Vector2i(x + 1, y + 1), WorldData.PLACEABLE_SHRINE)
		var f: Arena = K.kind_arena(g)
		check(f.shrine_rect().has_area(), "setup: a shrine")
		if somebody:
			f.spawn_heretic(C.feet(HERE) + Vector2(60, 0), HereticSim.PRIEST)
		check_eq(_next(f, &"sword"), somebody, "a shrine beside him, and %s" % ["a priest he walks after: he goes on" if somebody else "nobody: he strikes it"])
		var p: Player = _hand(f, &"sword")
		p.held_blow.watch(f, p.sim_position)
		check_eq(p.held_blow.skill_waits(f, p, Skills.CRUSHING_BLOW, Combat.aim_code(Vector2.RIGHT)), somebody, "so with his skill")
		_gone(p)


## Who shoots walks on at one round a corner or out of his range, and shoots as soon as it would get there; at nobody, as ever.
func _check_out_of_shot() -> void:
	for row: Array in [["one in the open", [Vector2(60, 0)], "", false], ["nobody", [], "", false], ["one behind rock", [Vector2(60, 0)], "rock", true], ["nobody behind rock", [], "rock", false],
			["one behind rock and one before it", [Vector2(60, 0), Vector2(20, 0)], "rock", false], ["one seen past the rock his shot would strike", [Vector2(60, 21)], "stub", true],
			["one behind rock, and a deer before it", [Vector2(60, 0)], "deer", false], ["one behind a shrine", [Vector2(70, 0)], "shrine", false],
			["one he sees, too far for the staff", [Vector2(128, 0)], "", true, true], ["one too far for either", [Vector2(200, 0)], "", true], ["one off the picture", [Vector2(HeldBlow.SHOOT_ON_PX + 4.0, 0)], "", false],
			["one behind his back, behind rock", [Vector2(-60, 0)], "rock", false]] as Array[Array]:
		for item: StringName in [&"bow", &"holy_light"] as Array[StringName]:
			var what: String = row[0]
			var at: Array = row[1]
			var what_stands: String = row[2]
			var want: bool = row[3] and (row.size() < 5 or item == &"holy_light")
			var d: WorldData = C.open_world(Vector2i(40, 20))
			match what_stands:
				"rock", "deer":
					for y: int in range(-2, 3):
						C.wall(d, HERE + Vector2i(2, y))
						C.wall(d, HERE + Vector2i(-2, y))
				"stub":
					C.wall(d, HERE + Vector2i(3, -1))  # its face is the tile below it
				"shrine":
					for y: int in Config.SHRINE_FOOTPRINT.y:
						for x: int in Config.SHRINE_FOOTPRINT.x:
							d.set_value(WorldData.Layer.PLACEABLE, HERE + Vector2i(x + 1, y), WorldData.PLACEABLE_SHRINE)
			var a: Arena = K.kind_arena(d)
			if what_stands == "deer":
				a.herd = Creatures.mirror(d)
				var deer: CreatureSim = CreatureSim.new()
				deer.kind = &"deer"
				deer.hp = deer.hp_max()
				deer.pos = C.feet(HERE) + Vector2(16, 0)
				a.herd.list.append(deer)
			for off: Vector2 in at:
				a.spawn_heretic(C.feet(HERE) + off)
			check_eq(_next(a, item), want, "%s, %s: he walks on" % [item, what])
			if want:
				var p: Player = _hand(a, item, "archer" if item == &"bow" else "cleric")
				var mouse: Callable = func() -> Vector2: return Combat.aim_origin(p.sim_position) + Vector2(60, 0)
				check_eq(_hold(p, 3, Vector2i.ZERO, mouse, false), 1, "%s, %s: but standing he shoots" % [item, what])
				_gone(p)


## Who walks at somebody and is up against something: after HeldBlow.STUCK_TICKS his blows come as if he stood, one upon the other, till he turns another way.
func _check_stuck() -> void:
	for item: StringName in [&"sword", &"sickle", &"bow"] as Array[StringName]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		for y: int in range(-4, 5):
			d.set_value(WorldData.Layer.WALL, HERE + Vector2i(1, y), Walls.pack(Walls.KIND_BEDROCK, 0))
		var a: Arena = K.kind_arena(d)
		var p: Player = _hand(a, item, "paladin" if item == &"sword" else "herbalist" if item == &"sickle" else "archer")
		a.spawn_heretic(C.feet(HERE) + Vector2(60, 0))
		var at: Callable = func() -> Vector2: return Combat.body_centre(C.feet(HERE) + Vector2(60, 0))
		var ticks: int = 0  # since his feet got on
		var was: Vector2 = Vector2.ZERO
		while _hold(p, 1, Vector2i.RIGHT, at, false) == 0 and ticks < 60:
			ticks = ticks + 1 if p.sim_position == was else 0
			was = p.sim_position
		check(absi(ticks - HeldBlow.STUCK_TICKS) <= 1, "%s, up against a wall: his blow comes (after %d ticks)" % [item, ticks])
		var long: int = p.action_ticks(p.action_anim)
		check_eq(_hold(p, long * 2 + 2, Vector2i.RIGHT, at, false), 2, "%s: and the next ones at once" % item)
		while p.mid_action():
			_hold(p, 1, Vector2i.UP, at, false)
		was = p.sim_position
		check_eq(_hold(p, 6, Vector2i.UP, at, false), 0, "%s, another way: he waits again" % item)
		check(p.sim_position.y < was.y - 4.0, "%s: and walks" % item)
		_gone(p)


## Whether the next blow to the right with `item` waits, the tile beside him that is marked `cell`.
func _next(a: Arena, item: StringName, cell: Vector2i = HERE + Vector2i.RIGHT) -> bool:
	var p: Player = _hand(a, item, "miner" if item == &"pickaxe" else "herbalist" if item == &"sickle" else "archer" if item == &"bow" else "cleric" if item == &"holy_light" else "paladin")
	p.held_blow.watch(a, p.sim_position)
	var waits: bool = p.held_blow.waits(a, p, p.inventory.selected_stack(), Combat.aim_code(Vector2.RIGHT), cell)
	_gone(p)
	return waits


## `n` ticks walking to the right with skill slot `slot` pressed on the first, the mouse on `at`. In which of them it began (-1: in none).
func _press(p: Player, slot: int, n: int, at: Callable, dir: Vector2i = Vector2i.RIGHT, each: Callable = Callable()) -> int:
	for t: int in n:
		if each.is_valid():
			each.call()
		var mouse: Vector2 = at.call()
		p.begin_tick()
		p.tick_controls(dir, mouse, true, false, false, TICK, false, false, false, slot if t == 0 else -1)
		if not p.action_skill.is_empty():
			return t
	return -1


func _caster(a: Arena, id: StringName) -> Player:
	var class_id: String = {Skills.CRUSHING_BLOW: "paladin", Skills.SWEEP: "herbalist"}.get(id, "miner")
	var p: Player = _hand(a, Combat.class_weapon(class_id), class_id)
	p.skills_on = true
	return p


static func _slot(id: StringName) -> int:
	return Skills.Slot.WEAPON if id in HeldBlow.SKILLS else Skills.Slot.IDENTITY


## A skill by hand pressed on the way to somebody: he walks on, its slot framed, and it goes as he comes to him. He who gets away costs him nothing.
func _check_skills() -> void:
	for id: StringName in HeldBlow.SKILLS:
		var reach: float = Skills.num_f(id, "reach_px")
		for was: bool in [true, false] as Array[bool]:
			HeldBlow.off = was
			var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
			var p: Player = _caster(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(90, 0))
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			var t: int = _press(p, _slot(id), 2, at)
			check_eq([t, p.waiting_skill()], [0, -1] if was else [-1, _slot(id)], "%s%s: at the press" % [id, ", as it was" if was else ""])
			if not was:
				t = _press(p, -1, HeldBlow.SKILL_TICKS, at)
				var far: float = foe.pos.distance_to(p.sim_position)
				check(t > 0 and far <= reach and far > reach - 4.0, "%s: as he comes to it (tick %d, %.1f of %.0f px)" % [id, t, far, reach])
				check_eq(p.waiting_skill(), -1, "%s: and waits no more" % id)
			_gone(p)
		HeldBlow.off = false
		var b: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
		var q: Player = _caster(b, id)
		var runs: HereticSim = b.spawn_heretic(q.sim_position + Vector2(90, 0))
		var on_it: Callable = func() -> Vector2: return Combat.body_centre(runs.pos)
		var away: Callable = func() -> void: runs.pos.x += Config.WALK_SPEED * TICK
		check_eq(_press(q, _slot(id), HeldBlow.SKILL_TICKS + 30, on_it, Vector2i.RIGHT, away), -1, "%s: one that gets away: not at all" % id)
		check_eq([q.waiting_skill(), Skills.refusal(q, _slot(id))], [-1, ""], "%s: the key is let go, and the skill is still his" % id)
		_gone(q)
		# One that walks into it by the time it comes down: now, though it is not there yet.
		q = _caster(b, id)
		runs.pos = q.sim_position + Vector2(reach + 26.0, 0)
		var comes: Callable = func() -> void: runs.pos.x -= 0.8
		var then: int = _press(q, _slot(id), 40, on_it, Vector2i.RIGHT, comes)
		var off: float = runs.pos.distance_to(q.sim_position)
		runs.pos.x -= 0.8 * Skills.num_i(id, "impact") * Config.ACTION_FRAME_TICKS
		check(then > 3 and off > reach and runs.pos.distance_to(q.sim_position) <= reach, "%s: one that comes to him is met halfway (tick %d: %.1f px off, %.1f as it lands)" % [id, then, off,
			runs.pos.distance_to(q.sim_position)])
		_gone(q)


## He waits no longer: who stops goes at it there; a dash or a blow that has him reel takes the press, and it does not come after either.
func _check_skill_given_up() -> void:
	for id: StringName in HeldBlow.SKILLS:
		for what: String in ["stops", "turns", "dashes", "reels"] as Array[String]:
			var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
			var p: Player = _caster(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(100, 0))
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			check_eq(_press(p, _slot(id), 1 if what == "dashes" else 15, at), -1, "%s: he waits" % id)
			match what:
				"stops":
					check_eq(_press(p, -1, 20, at, Vector2i.ZERO), HeldBlow.STOOD_TICKS - 1, "%s, he stops: there" % id)
				"turns":
					check_eq(_press(p, -1, HeldBlow.STOOD_TICKS - 1, at, Vector2i.ZERO), -1, "%s, the keys up between two ways: not yet" % id)
					check_eq([_press(p, -1, 4, at, Vector2i(1, 1)), p.waiting_skill()], [-1, _slot(id)], "%s, and on: he waits still" % id)
				"dashes", "reels":
					p.begin_tick()
					if what == "dashes":
						p.tick_controls(Vector2i.LEFT, foe.pos, true, false, false, TICK, true)
						check(p.vitals.dashing(), "%s: he dashes" % id)
					else:
						p.take_hit(1)
						check(p.vitals.staggered(), "%s: he reels" % id)
					check_eq(_press(p, -1, HeldBlow.SKILL_TICKS + 30, func() -> Vector2: return p.sim_position + Vector2(40, 0), Vector2i.ZERO), -1, "%s, he %s: never after" % [id, what])
					check_eq([p.waiting_skill(), Skills.refusal(p, _slot(id))], [-1, ""], "%s, he %s: and it is still his" % [id, what])
			_gone(p)


## The finger that holds W or S presses 2, and for a moment no walk key is down: pressed within LIFT_TICKS of that it waits all the same, till BACK_TICKS for the keys to come
## down again; pressed later, or with a controller, it goes there and then. Nor does the attack he holds begin in those LIFT_TICKS, unless it would meet somebody.
func _check_keys_lifted() -> void:
	var pad_was: bool = Pad.on
	for id: StringName in HeldBlow.SKILLS:
		for row: Array in [[1, 10, false], [HeldBlow.LIFT_TICKS, HeldBlow.BACK_TICKS - 1, false], [HeldBlow.LIFT_TICKS, 40, false], [HeldBlow.LIFT_TICKS + 1, 10, false], [4, 10, true]] as Array[Array]:
			var up: int = row[0]
			var back: int = row[1]
			Pad.on = row[2]
			var what: String = "%s, the keys up %d ticks before and %d after%s" % [id, up, back, " on a controller" if Pad.on else ""]
			var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
			var p: Player = _caster(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(100, 0))
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			check_eq(_press(p, -1, 12, at), -1, what)
			check_eq(_press(p, -1, up - 1, at, Vector2i.ZERO), -1, what)
			var t: int = _press(p, _slot(id), back, at, Vector2i.ZERO)
			if up > HeldBlow.LIFT_TICKS or Pad.on:
				check_eq(t, 0, "%s: at once" % what)
			elif back > HeldBlow.BACK_TICKS:
				check_eq(t, HeldBlow.BACK_TICKS - 1, "%s: there, when they do not come back" % what)
			else:
				check_eq([t, p.waiting_skill()], [-1, _slot(id)], "%s: he waits" % what)
				t = _press(p, -1, HeldBlow.SKILL_TICKS, at)
				var far: float = foe.pos.distance_to(p.sim_position)
				var reach: float = Skills.num_f(id, "reach_px")
				check(t > 0 and far <= reach and far > reach - 4.0, "%s: and it goes as he comes to it (tick %d, %.1f of %.0f px)" % [what, t, far, reach])
			_gone(p)
		Pad.on = false
		var c: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
		var near: Player = _caster(c, id)
		var there: HereticSim = c.spawn_heretic(near.sim_position + Vector2(100, 0))
		var on_him: Callable = func() -> Vector2: return Combat.body_centre(there.pos)
		_press(near, -1, 12, on_him)
		_press(near, -1, 3, on_him, Vector2i.ZERO)
		there.pos = near.sim_position + Vector2(Skills.num_f(id, "reach_px") - 6.0, 0)
		check_eq(_press(near, _slot(id), 2, on_him, Vector2i.ZERO), 0, "%s, the keys up 4 ticks before, and somebody under it already: at once" % id)
		_gone(near)
	for off: float in [60.0, 20.0] as Array[float]:
		var b: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
		var q: Player = _hand(b, &"sword")
		var it: HereticSim = b.spawn_heretic(q.sim_position + Vector2(100, 0))
		var on_it: Callable = func() -> Vector2: return Combat.body_centre(it.pos)
		_hold(q, 12, Vector2i.RIGHT, on_it, false)
		it.pos = q.sim_position + Vector2(off, 0)
		var began: int = _hold(q, HeldBlow.LIFT_TICKS, Vector2i.ZERO, on_it, false)
		check_eq(began, 0 if off > 26.0 else 1, "the attack held, %d px off, the keys up for so long: %s" % [int(off), "not yet" if off > 26.0 else "he strikes"])
		check_eq(began + _hold(q, 1, Vector2i.ZERO, on_it, false), 1, "and a tick later he strikes where he stands")
		_gone(q)
	Pad.on = pad_was


## He whom it was for is out of his sight, or falls to somebody else: it does not go at nobody, but at him as he comes round, or not at all.
func _check_skill_lost_sight() -> void:
	for id: StringName in HeldBlow.SKILLS:
		for falls: bool in [false, true] as Array[bool]:
			var d: WorldData = C.open_world(Vector2i(60, 20))
			var a: Arena = K.kind_arena(d)
			var p: Player = _caster(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(90, 0))
			var at: Callable = func() -> Vector2: return Combat.body_centre(foe.pos)
			check_eq(_press(p, _slot(id), 5, at), -1, "%s: he waits" % id)
			if falls:
				foe.hp = 0
				foe.state = HereticSim.State.DEAD
				check(not foe.alive(), "%s: it fell" % id)
				check_eq(_press(p, -1, HeldBlow.SKILL_TICKS + 30, at), -1, "%s, it fell: not at all" % id)
				check_eq([p.waiting_skill(), Skills.refusal(p, _slot(id))], [-1, ""], "%s, it fell: and it is still his" % id)
			else:
				var rock: Vector2i = HERE + Vector2i(3, 0)
				C.wall(d, rock)
				check_eq(_press(p, -1, 10, at), -1, "%s, rock between: he waits on" % id)
				d.set_value(WorldData.Layer.WALL, rock, 0)
				var t: int = _press(p, -1, HeldBlow.SKILL_TICKS, at)
				check(t > 0 and foe.pos.distance_to(p.sim_position) <= Skills.num_f(id, "reach_px"), "%s, and round it: as he comes to him (tick %d)" % [id, t])
			_gone(p)


## What goes at the press, as ever.
func _check_skill_at_once() -> void:
	for id: StringName in HeldBlow.SKILLS + [Skills.GROUND_SLAM] as Array[StringName]:
		for row: Array in [["nobody near", 400.0, Vector2i.RIGHT], ["he stands", 90.0, Vector2i.ZERO], ["somebody he reaches", 20.0, Vector2i.RIGHT], ["a foe behind a wall", 60.0, Vector2i.RIGHT],
				["a loose roof over him", 60.0, Vector2i.RIGHT], ["a foe he walks to", 60.0, Vector2i.RIGHT]] as Array[Array]:
			var what: String = row[0]
			var far: float = row[1]
			var dir: Vector2i = row[2]
			var d: WorldData = C.open_world(Vector2i(60, 20))
			var a: Arena = K.kind_arena(d)
			var p: Player = _caster(a, id)
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(far, 0))
			if what.contains("wall"):
				C.wall(d, HERE + Vector2i(2, 0))
				C.wall(d, HERE + Vector2i(2, -1))
			var at_once: bool = not what.contains("walks to") or id == Skills.GROUND_SLAM
			if what.contains("roof"):
				a.roof = LooseRoof.new()
				a.roof.places = [HERE + Vector2i(0, 1)]
				at_once = LooseRoof.SHAKERS.has(id)
			var t: int = _press(p, _slot(id), 2, func() -> Vector2: return Combat.body_centre(foe.pos), dir)
			check_eq(t, 0 if at_once else -1, "%s, %s: %s" % [id, what, "at once" if at_once else "it waits"])
			_gone(p)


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


## A guest waits for one that backs off till it is so much nearer as it has walked off by then over there, but never for one nearer than CLOSE_PX; as late as he is
## on a line without delay, he does as the host; and what stands is struck from as far off, however late he is.
func _check_guest() -> void:
	var at_: Dictionary[Array, float] = {}
	for pace: float in [0.0, 0.5] as Array[float]:
		for late: int in [0, HeldBlow.LATE_COVERED, HeldBlow.LATE_COVERED + 8, 60] as Array[int]:
			var a: Arena = K.kind_arena(C.open_world(Vector2i(60, 20)))
			var p: Player = _hand(a, &"sword")
			p.held_blow.late = late
			var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(40, 0))
			for t: int in 90:
				foe.pos.x += pace
				p.begin_tick()
				p.tick_controls(Vector2i.RIGHT, Combat.body_centre(foe.pos), true, false, true, TICK)
				if p.action_anim >= 0:
					at_[[pace, late]] = foe.pos.x - p.sim_position.x
					break
			_gone(p)
	check(at_.size() == 8, "each of them strikes in the end (%s)" % at_)
	for late: int in [HeldBlow.LATE_COVERED, HeldBlow.LATE_COVERED + 8, 60] as Array[int]:
		check_eq(at_.get([0.0, late]), at_[[0.0, 0]], "one that stands, %d ticks late: from as far off" % late)
	check_eq(at_.get([0.5, HeldBlow.LATE_COVERED]), at_[[0.5, 0]], "one that backs off, no later than his reach makes up for: as the host")
	var nearer: float = at_[[0.5, 0]] - at_[[0.5, HeldBlow.LATE_COVERED + 8]]
	check(absf(nearer - 4.0) < 1.3, "eight ticks later: nearer by what it walks in them (%.1f px)" % nearer)
	check(absf(at_[[0.5, 60]] - HeldBlow.CLOSE_PX) < 1.3, "a second late: no nearer than near enough (%.1f px)" % at_[[0.5, 60]])
