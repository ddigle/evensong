extends "res://tests/base_test.gd"
## The three dishes (items/meal.gd, docs/design/life.md "요리와 사육"): how each is made, when it can be eaten and what it does with time. The numbers are
## written out here on purpose.

const SEC: int = 60


func run() -> Array[String]:
	_check_recipes()
	_check_roast()
	_check_soup()
	_check_stew()
	_check_foes()
	_check_words()
	await _check_played()
	return failures


## Bare ground, no altar on it.
func _ground() -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(40, 40))
	d.map_id = Config.MAP_DUNGEON
	return d


## A miner with `hp` on tile `at`.
func _one(d: WorldData, hp: int, at: Vector2i = Vector2i(12, 12)) -> Player:
	var p: Player = Player.new()
	add_node(p)
	p.setup(d, "miner", Arena.spawn_feet(at))
	p.vitals.hp = hp
	return p


func _arena(d: WorldData) -> Arena:
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	return a


func _run(a: Arena, players: Array[Player], ticks: int) -> void:
	for t: int in ticks:
		a.step(players)


## What a click with the dish in hand comes to on its frame (Potions.release): "" and one fewer, or why not and none used.
func _eat(p: Player, id: StringName) -> String:
	p.inventory.add(id, 1)
	p.inventory.select(p.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == id))
	p.action_slot = p.inventory.selected
	p.action_grade = 0
	var had: int = p.inventory.count_of(id)
	var r: Potions.Released = Potions.release(p, id, Config.DRINK_ANIM, null)
	check_eq(p.inventory.count_of(id), had - 1 if r.ok() else had, "%s: one used if it was eaten (%s)" % [id, r.why])
	return r.why


func _check_recipes() -> void:
	var want: Dictionary[StringName, Vector3i] = {  # meat, mushrooms, healing herbs
		&"roast_meat": Vector3i(1, 0, 1), &"mushroom_soup": Vector3i(1, 2, 0), &"pot_stew": Vector3i(2, 4, 2)}
	var kinds: Array[StringName] = [&"mushroom_a", &"mushroom_c", &"mushroom_b", &"mushroom_d"]
	check_eq(Meal.DISHES, want.keys(), "the three, in the order of their numbers")
	for id: StringName in want:
		var r: Crafting.Recipe = Crafting.recipe(id)
		if not check(r != null and r.station == Crafting.WORKBENCH and r.classes.is_empty() and r.out_count == 1, "%s: anyone's, at the workbench" % id):
			continue
		var inv: Inventory = Inventory.new()
		inv.add(&"meat", want[id].x)
		for i: int in want[id].y:
			inv.add(kinds[i], 1)
		if want[id].z > 0:
			inv.add(&"wild_healing", 1, ItemDB.Grade.FINE)
			inv.add(&"wild_healing", 2, ItemDB.Grade.COMMON)
		check_eq(Crafting.craft(r, "miner", inv).why, "", "%s is made, of any mushrooms" % id)
		check(inv.count_of(id) == 1 and inv.count_of(&"meat") == 0 and inv.count_of(&"mushroom_a") + inv.count_of(&"mushroom_c") + inv.count_of(&"mushroom_b") == 0,
			"%s: and what goes into it is gone" % id)
		check_eq(inv.count_of(&"wild_healing"), 3 - want[id].z if want[id].z > 0 else 0, "%s: its herbs" % id)
		if want[id].z > 0:
			check(inv.slots.any(func(s: ItemStack) -> bool: return s != null and s.id == &"wild_healing" and s.grade == ItemDB.Grade.FINE), "%s: the fine herb is kept while there are common ones" % id)
	var ash: Inventory = Inventory.new()
	ash.add(&"meat", 1)
	ash.add(&"mushroom_ash", 4)
	check(not Crafting.craft(Crafting.recipe(Meal.SOUP), "miner", ash).ok(), "what grew on corrupted land makes no soup")
	check(Shop.pays_for(Meal.SOUP) == 0 and Shop.pays_for(Meal.ROAST) == 0 and Shop.pays_for(Meal.STEW) == 0, "the merchant buys none")


func _check_roast() -> void:
	var d: WorldData = _ground()
	var a: Arena = _arena(d)
	var p: Player = _one(d, 50)
	var all: Array[Player] = [p]
	check_eq(_eat(p, Meal.ROAST), "", "eaten hurt")
	check_eq(p.vitals.hp, 50, "nothing at once")
	_run(a, all, 5 * SEC)
	check_eq(p.vitals.hp, 60, "half of it in five seconds")
	check_eq(_eat(p, Meal.ROAST), Meal.WHY_EATING, "not another over it")
	p.take_hit(10)
	_run(a, all, 5 * SEC)
	check_eq(p.vitals.hp, 60, "a blow does not stop it: 20 in ten seconds")
	check_eq(p.meal.wait, 1, "the blow is five seconds ago but for a tick")
	check_eq(_eat(p, Meal.ROAST), Meal.WHY_HURT, "so none is begun")
	_run(a, all, 5 * SEC)
	check_eq(p.vitals.hp, 60, "and it is over")
	check_eq(_eat(p, Meal.ROAST), "", "then it is")
	p.meal.roast = 0
	p.vitals.hp = Config.PLAYER_HP_MAX
	check_eq(_eat(p, Meal.ROAST), Potions.WHY_FULL_HP, "not at full HP")


func _check_soup() -> void:
	var d: WorldData = _ground()
	var a: Arena = _arena(d)
	var p: Player = _one(d, 100)
	var all: Array[Player] = [p]
	check_eq(_eat(p, Meal.SOUP), "", "at full HP too")
	check(p.vitals.idle(), "no timer of his vitals runs: a session sends nothing for it")
	check_eq(_eat(p, Meal.SOUP), Meal.WHY_FED, "not another while more than half of it is left")
	_run(a, all, 1)
	p.vitals.hp = 50
	_run(a, all, 5 * SEC)
	check_eq(p.vitals.hp, 50, "it rests after a loss of HP")
	_run(a, all, 40 * SEC)
	check_eq(p.vitals.hp, 60, "then one in four seconds")
	# With the roast: both work. Another map's arena goes on with it.
	_eat(p, Meal.ROAST)
	_run(_arena(_ground()), all, 20 * SEC)
	check_eq(p.vitals.hp, 60 + 20 + 5, "beside the roast, and through the stairs")
	check_eq(p.meal.soup, (600 - 65) * SEC - 1, "its time runs on all the while")
	p.meal.soup = 5 * 60 * SEC
	check_eq(_eat(p, Meal.SOUP), "", "half gone: another")
	check_eq(p.meal.soup, 600 * SEC, "from its start, not on top")
	p.vitals.hp = 90
	_run(a, all, 1)
	p.meal.soup = 1
	_run(a, all, 60 * SEC)
	check_eq(p.vitals.hp, 90, "over: no more")
	# Going down ends both.
	p.meal.wait = 0
	p.vitals.hp = 50
	p.meal.fill()
	p.meal.roast = 100
	p.vitals.life = Vitals.Life.DOWN
	_run(a, all, 1)
	check(p.meal.soup == 0 and p.meal.roast == 0, "down: nothing works any more")
	check_eq(_eat(p, Meal.SOUP), Potions.WHY_NOT_UP, "nor is anything eaten")


func _check_stew() -> void:
	var d: WorldData = _ground()
	var a: Arena = _arena(d)
	var p: Player = _one(d, 100)
	var near: Player = _one(d, 40, Vector2i(18, 12))
	var far: Player = _one(d, 40, Vector2i(19, 12))
	var down: Player = _one(d, 0, Vector2i(13, 12))
	down.vitals.life = Vitals.Life.DOWN
	var all: Array[Player] = [p, near, far, down]
	check_eq(_eat(p, Meal.STEW), "", "eaten")
	_run(a, all, 1)
	check(p.meal.soup > 0 and near.meal.soup > 0, "his and the one's six tiles off")
	check(far.meal.soup == 0 and down.meal.soup == 0, "not the seventh's, nor one's who is down")
	near.meal.soup = 0
	_run(a, all, 1)
	check_eq(near.meal.soup, 0, "once")


## Nobody sits down to a meal in a fight; what was begun before it goes on, and raw meat is eaten as ever.
func _check_foes() -> void:
	var d: WorldData = _ground()
	var a: Arena = _arena(d)
	var p: Player = _one(d, 50)
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(9 * 16, 0), HereticSim.KNIFE, true)
	var seen: Arena = Arena.mirror(d)  # a guest's
	seen.heretics.append(h)
	h.has_target = true
	for state: int in HereticSim.State.values():
		h.state = state
		check_eq(Meal.foes_by(p, seen), state in [HereticSim.State.CHASE, HereticSim.State.ATTACK, HereticSim.State.HURT] and h.alive(), "in sight of it, %s" % state)
		h.has_target = false
		check_eq(Meal.foes_by(p, seen), state == HereticSim.State.ATTACK, "after nobody that is known, %s: only one that strikes" % state)
		h.has_target = true
		check_eq(Meal.foes_by(p, a), state in [HereticSim.State.CHASE, HereticSim.State.ATTACK, HereticSim.State.HURT] and h.alive(),
			"nine tiles off, %s" % HereticSim.State.keys()[state])
	h.state = HereticSim.State.CHASE
	h.pos = p.sim_position + Vector2(11 * 16, 0)
	check(not Meal.foes_by(p, a), "eleven tiles off: none of his")
	h.pos = p.sim_position + Vector2(5 * 16, 0)
	h.has_target = false
	check(not Meal.foes_by(p, a), "one that runs for help, or goes by on its way")
	h.has_target = true
	h.pos = p.sim_position + Vector2(5 * 16, 0)
	check_eq(_eat(p, Meal.ROAST), "", "before it is seen")
	h.stun_ticks = 900
	_run(a, [p] as Array[Player], 60)
	check(p.meal.foes and p.meal.roast > 0, "a foe comes: what he has eaten goes on")
	for id: StringName in Meal.DISHES:
		check_eq(_eat(p, id), Meal.WHY_FOES, "but no %s" % id)
	check_eq(_eat(p, &"meat"), "", "raw meat is no meal")
	a.heretics.clear()
	_run(a, [p] as Array[Player], 6)
	check_eq(_eat(p, Meal.SOUP), "", "gone: he eats")


func _check_words() -> void:
	for why: String in [Meal.WHY_FOES, Meal.WHY_HURT, Meal.WHY_EATING, Meal.WHY_FED]:
		check(NamesKo.knows_refusal(why), "'%s' has words" % why)
	for id: StringName in Meal.DISHES:
		check(NamesKo.item_does(id).begins_with("먹으면"), "%s: its card says first that it is eaten: %s" % [id, NamesKo.item_does(id)])
	check_eq([NamesKo.fed(600 * SEC), NamesKo.fed(600 * SEC - 1), NamesKo.fed(61 * SEC), NamesKo.fed(60 * SEC), NamesKo.fed(41 * SEC), NamesKo.fed(1)],
		["든든함 10분", "든든함 10분", "든든함 2분", "든든함 1분", "든든함 50초", "든든함 10초"], "how long it still works, rounded up")


## In the game: a click eats the soup, and the HUD says how long it works, dim while it rests.
func _check_played() -> void:
	Village.new_kind = Village.Kind.NEAR
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var p: Player = main.player
	p.inventory.add(Meal.SOUP, 2)
	p.inventory.select(p.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == Meal.SOUP))
	check(main.hud.signs().is_empty(), "nothing eaten: no line")
	main.potion_impact(p, Meal.SOUP, Config.DRINK_ANIM)
	check_eq(main.hud.signs().size(), 0 if p.meal.soup == 0 else 1, "a line")
	check(p.meal.soup > 0, "eaten")
	check_eq(main.hud.signs()[0][0] if not main.hud.signs().is_empty() else "", "든든함 10분", "its time")
	p.meal.wait = 10
	check_eq(main.hud.signs()[0][1] if not main.hud.signs().is_empty() else Color.BLACK, UiText.DIM, "dim after a blow")
	main.hud.show_shelter(true)
	for effects: int in 5:  # with both lines: each row once, none past the last, what is over beside the bars and clear of a boss's
		var ends: int = 0
		for i: int in 2:
			var at: Vector2i = main.hud.sign_at(i, effects)
			for k: int in effects:
				check(not Hud.note_plate(at, NamesKo.SHELTER, true).intersects(Hud.effect_plate(k, NamesKo.effect(EffectMarks.Kind.WARD))), "%d effects: line %d's plate clear of effect %d's" % [effects, i, k])
			if effects + i < Hud.SIGN_ROWS:
				check_eq(at.y - main.hud.sign_at(0, 0).y, (effects + i) * Hud.EFFECT_ROW, "%d effects: line %d in its row" % [effects, i])
				continue
			var says: String = main.hud.signs()[i][0]
			check(at.y < Hud.effect_icon_at(0).y - UiText.LINE + 4 and at.x > maxi(ends, Hud.BAR_AT.x + Hud.HP_BAR.x), "%d effects: line %d right of the bars: %s" % [effects, i, at])
			ends = at.x + UiText.width(says)
		check(ends < Hud.boss_bar_at(main.hud.view_size()).x, "%d effects: they end before a boss's bar (%d)" % [effects, ends])
	main.hud.show_shelter(false)
	p.meal.wait = 0
	var left: int = p.meal.soup
	check(main.travel(Config.MAP_DUNGEON) and main.current_map == Config.MAP_DUNGEON and main.player.meal.soup == left, "down the stairs with it")
	for t: int in 10:
		main._physics_process(1.0 / 60.0)
	check_eq(main.player.meal.soup, left - 10, "and it goes on down there")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
