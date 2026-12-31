extends "res://tests/test_steady.gd"
## The hats (docs/design/gear.md 1, Config.HAT_RECIPES): what the armours gave alone is the armour's and its hat's together, and a hat keeps what its
## wearer does from being broken off: with the hands by any blow (Player.hands_busy: drinking, eating, pouring holy water, purifying, getting a fallen
## one up), the silver one whatever he does by what flies at him. The blow hurts, wears and gives its moment of invulnerability all the same. A
## character from before them is given one, once. On the screen: the two parts' places beside the bag, a click takes that part off.

const B := preload("res://tests/test_boss.gd")
const B2 := preload("res://tests/test_boss2.gd")
const HOWS: Array[Element.Hit] = [Element.Hit.BLOW, Element.Hit.SHOT, Element.Hit.NONE]


func run() -> Array[String]:
	_check_sets()
	_check_holds()
	_check_revive_holds()
	_check_blow()
	_check_what_flies()
	await _check_shown()
	await _check_held_said()
	_check_wear()
	_check_elements()
	_check_given()
	_check_rows()
	await _check_screen()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## Three sets as they were alone before there were hats: the defence, and the bars they take.
func _check_sets() -> void:
	for row: Array in [[&"armor_t1", 4, {&"ingot_iron": 3, &"ingot_copper": 2}], [&"armor_rare", 5, {}], [&"armor_t2", 5, {&"ingot_silver": 6}]]:
		var top: StringName = row[0]
		var hat: StringName = Config.HAT_OF[top]
		var inv: Inventory = Inventory.new()
		inv.wear(ItemStack.new(top, 1, 0))
		inv.wear(ItemStack.new(hat, 1, 0))
		check_eq([inv.armor.id, inv.piece(Gear.PART_HAT).id, Gear.defence(inv)], [top, hat, row[1]], "%s and %s, each on its part" % [top, hat])
		var bars: Dictionary[StringName, int] = {}
		var want: Dictionary = row[2]
		for id: StringName in [top, hat]:
			for i: Crafting.Ingredient in Crafting.recipe(id).inputs:
				bars[i.item] = bars.get(i.item, 0) + i.count
		check(want.is_empty() or str(bars) == str(want), "%s and its hat take %s" % [top, bars])


## `what` under way, just begun, in a pool that has just pulsed.
func _doing(what: String, class_id: String, hat: StringName, left: int = -1) -> InPool:
	var item: StringName = {"drink": &"potion_healing", "eat": &"meat", "pour": &"holy_water", "shoot": &"bow", }.get(what, &"")
	var s: InPool = in_pool(class_id, &"", item)
	s.p.potions_on = true
	if not hat.is_empty():
		s.p.inventory.wear(ItemStack.new(hat, 1, 0, left))
	s.to_pulse(1)
	s.tick(Vector2(40, 0))
	while s.p.vitals.staggered() or s.p.vitals.invulnerable():
		s.tick(Vector2(40, 0))
	s.p.vitals.hp = 60
	if what == "purify":
		s.p.request_channel()
		s.tick(Vector2(8, 0))
	elif what != "stand":
		s.tick(Vector2(0, 4), Vector2i.ZERO, true)
	return s


static func _goes_on(what: String, p: Player) -> bool:
	return not p.vitals.staggered() and (what == "stand" or (p.channel_tick > 0 if what == "purify" else p.action_anim >= 0))


func _check_holds() -> void:
	for what: String in ["drink", "eat", "pour", "purify", "shoot", "stand"]:
		var hands: bool = what in ["drink", "eat", "pour", "purify"]
		for hat: StringName in [&"", &"hat_t1", &"hat_t1_fire", &"hat_t2", &"hat_t2_ice"] as Array[StringName]:
			for left: int in [-1, 0] if not hat.is_empty() else [-1]:
				for how: Element.Hit in HOWS:
					var s: InPool = _doing(what, "archer" if what == "shoot" else "paladin", hat, left)
					var named: String = "%s, %s%s, a hit of kind %d" % [what, hat, " broken" if left == 0 else "", how]
					if not check(_goes_on(what, s.p) and s.p.hands_busy() == hands, "setup: %s: under way, with the hands or not" % named):
						continue
					var hp: int = s.p.vitals.hp
					var events: int = s.p.take_hit(Config.HERETIC_DAMAGE, true, false, how)
					var works: bool = not hat.is_empty() and left != 0
					var holds: bool = works and (hands or String(hat).begins_with("hat_t2") and how == Element.Hit.SHOT)
					check(events & PlayerSim.HURT != 0 and s.p.vitals.hp < hp and s.p.vitals.flash_ticks > 0, "%s: it hurts" % named)
					check_eq(_goes_on(what, s.p), holds, "%s: goes on" % named)
					check_eq(s.p.vitals.invuln_ticks, Config.HURT_INVULN_TICKS, "%s: a moment of invulnerability as after any" % named)
	# To the end: the potion is drunk through a knife with a hat on, and not without.
	for hat: StringName in [&"", &"hat_t1"] as Array[StringName]:
		var s: InPool = _doing("drink", "paladin", hat)
		s.a.pools.clear()
		var drunk: Array[StringName] = []
		s.p.action_impact.connect(func(i: StringName, _an: int, _t: Vector2i) -> void: drunk.append(i))
		s.p.take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.BLOW)
		for i: int in 90:
			s.tick(Vector2(40, 0))
		check_eq(drunk.has(&"potion_healing"), not hat.is_empty(), "'%s': the potion is drunk through it" % hat)
	# A pool's pulse: the hat holds the hands' things, and leaves no invulnerability, as ever.
	var pool: InPool = _doing("drink", "paladin", &"hat_t1")
	pool.p.take_hit(4, false, true)
	check(_goes_on("drink", pool.p) and pool.p.vitals.invuln_ticks == 0, "a pool's pulse: the drink goes on, no shield of it")
	# A skill that plays the drink's action is no drink.
	var cast: InPool = _doing("stand", "cleric", &"hat_t1")
	cast.p.action_anim = Config.DRINK_ANIM
	cast.p.action_item = &"holy_light"
	check(not cast.p.hands_busy(), "the holy light's own action: not one of them")


## The one who gets a fallen one up, holding F; F held by itself is nothing.
func _check_revive_holds() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for hat: StringName in [&"", &"hat_t1"] as Array[StringName]:
		for fallen: bool in [true, false]:
			var a: Arena = K.kind_arena(d)
			var all: Array[Player] = []
			for i: int in 3:
				var p: Player = Player.new()
				p.setup(d, "paladin", C.feet(Vector2i(12, 10)) + Vector2(0.0 if i == 0 else Config.REVIVE_REACH_PX - 1.0 - i, 0))
				p.gear_on = true
				_nodes.append(p)
				all.append(p)
			if fallen:
				all[0].vitals.life = Vitals.Life.DOWN
				all[0].vitals.hp = 0
			for p: Player in [all[1], all[2]] as Array[Player]:
				if not hat.is_empty():
					p.inventory.wear(ItemStack.new(hat, 1, 0))
				p.interact_held = true
			a._revive(all)
			a._revive(all)
			check_eq([all[1].reviving, all[2].reviving, all[0].reviving], [fallen, false, false], "'%s', %s: the one who does it, alone" % [hat, fallen])
			all[1].take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.BLOW)
			all[2].take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.BLOW)
			check_eq(all[1].vitals.staggered(), hat.is_empty() or not fallen, "'%s', a fallen one there: %s: the blow breaks it off" % [hat, fallen])
			check(all[2].vitals.staggered(), "'%s': F held for nothing keeps nothing" % hat)
			a._revive(all)
			check_eq(all[0].vitals.revive_ticks, 3 if fallen and not hat.is_empty() else 0, "'%s', %s: and the fallen one is as far as that" % [hat, fallen])
			all[1].interact_held = false
			a._revive(all)
			check(not all[1].reviving, "F let go: no more")


## What the hat does not change: three bolts at once land one, a blow that fells fells, and a session's clients are told of the wear.
func _check_blow() -> void:
	var s: InPool = _doing("shoot", "archer", &"hat_t2")
	var hp: int = s.p.vitals.hp
	var landed: int = 0
	for i: int in 3:
		landed += int(s.p.take_hit(10, true, false, Element.Hit.SHOT) != 0)
	check_eq([landed, hp - s.p.vitals.hp, _goes_on("shoot", s.p)], [1, 10 - Config.ARMOR_DEFENCE[&"hat_t2"], true], "three bolts at once: one lands, the bow is still drawn")
	s = _doing("drink", "paladin", &"hat_t2")
	s.p.vitals.hp = 3
	var events: int = s.p.take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.SHOT)
	check(events & PlayerSim.DOWNED != 0 and s.p.vitals.life == Vitals.Life.DOWN and s.p.action_anim < 0, "the last of his health: down, the potion with it")
	# With no gear in the game nothing of it works.
	s = _doing("drink", "paladin", &"hat_t2")
	s.p.gear_on = false
	s.p.take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.SHOT)
	check(s.p.vitals.staggered(), "no gear in this game: no hat's hold")


## The three things that fly, from who sends them (Element.Hit at their own take_hit): a crossbow's bolt, the leader's three, the saint's cross. A bow
## half drawn goes on in silver and not in iron.
func _check_what_flies() -> void:
	for what: String in ["bolt", "volley", "cross"]:
		for hat: StringName in [&"hat_t1", &"hat_t2"] as Array[StringName]:
			var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 20))) if what == "bolt" else B.fight_on(B.open_dungeon(), B.test_room()) if what == "volley" else B2.saint_on()
			var p: Player = Player.new()
			p.setup(a.data, "archer", C.feet(Vector2i(16, 10)) if what == "bolt" else B.near_home(a, Vector2(-70, 0)))
			_nodes.append(p)
			p.gear_on = true
			p.inventory.wear(ItemStack.new(hat, 1, 0))
			p.inventory.add(&"bow", 1)
			p.inventory.select(p.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"bow"))
			p.begin_tick()
			p.step_frame(p.make_frame(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, true, true), TICK)
			check(p.action_anim == RigData.Anim.BOW, "setup: %s: the bow is being drawn" % what)
			var all: Array[Player] = [p]
			if what == "bolt":
				a.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.CROSSBOW)
			else:
				a.boss.wake(all)
				a.boss.begin_attack(BossSim.Attack.VOLLEY if what == "volley" else BossSim.Attack.CROSS, p, all)
				a.boss.sim.recover = 9999
			for i: int in 240:  # he is held at that moment of his action
				if p.vitals.hp < Config.PLAYER_HP_MAX:
					break
				a.step(all)
			check(p.vitals.hp < Config.PLAYER_HP_MAX, "setup: %s: it hit" % what)
			check_eq(_goes_on("shoot", p), hat == &"hat_t2", "%s, %s: the shot goes on" % [what, hat])


## Feel.player_hp: a blow the hat held against looks like any other (the red number, the spark), not like poison.
func _check_shown() -> void:
	for row: Array in [["drink", &"", Element.Hit.BLOW], ["drink", &"hat_t1", Element.Hit.BLOW], ["stand", &"hat_t1", Element.Hit.SHOT], ["stand", &"hat_t2", Element.Hit.SHOT],
			["poison", &"hat_t2", Element.Hit.NONE]]:
		var hat: StringName = row[1]
		var how: Element.Hit = row[2]
		var poison: bool = row[0] == "poison"
		var s: InPool = _doing("stand" if poison else str(row[0]), "paladin", hat)
		s.a.pools.clear()
		_nodes.erase(s.p)
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var feel: Feel = Feel.new()
		root.add_child(feel)
		root.add_child(s.p)
		await await_frames(2)
		Arena.ground_frame = Engine.get_physics_frames() - 100
		s.p.teleport(s.p.sim_position)
		feel.played.clear()
		for n: Node in feel.get_children():  # (the health _doing set: the number would go into that one)
			feel.remove_child(n)
			n.queue_free()
		if poison:
			s.p.vitals.hp -= 3
		else:
			s.p.take_hit(Config.HERETIC_DAMAGE, true, false, how)
		s.p.teleport(s.p.sim_position)
		var tones: Array[int] = []
		for n: Node in feel.get_children():
			if n is Feel.Number:
				tones.append((n as Feel.Number).tone)
		check_eq(tones, [Feel.Tone.POISON if poison else Feel.Tone.HURT] as Array[int], "%s with '%s': the number's colour" % [row[0], hat])
		check_eq(feel.played.get(&"player_hurt", 0), 0 if poison else 1, "%s with '%s': the spark and the shake" % [row[0], hat])
		root.queue_free()
		await await_frames(2)


## The word when a hat kept on what he was at (Player._show_held): not for a blow that broke it off, nor with nothing begun, nor for another hat's work.
func _check_held_said() -> void:
	for row: Array in [["drink", &"", Element.Hit.BLOW, 0], ["drink", &"hat_t1", Element.Hit.BLOW, 1], ["drink", &"hat_t2", Element.Hit.SHOT, 1],
			["purify", &"hat_t1", Element.Hit.BLOW, 1], ["raise", &"hat_t1", Element.Hit.BLOW, 1], ["shoot", &"hat_t1", Element.Hit.SHOT, 0], ["shoot", &"hat_t2", Element.Hit.SHOT, 1],
			["stand", &"hat_t2", Element.Hit.SHOT, 0], ["last", &"hat_t1", Element.Hit.BLOW, 1], ["broken", &"hat_t1", Element.Hit.BLOW, 0],
			["poison", &"hat_t2", Element.Hit.NONE, 0], ["pool", &"hat_t1", Element.Hit.NONE, 0], ["down", &"hat_t2", Element.Hit.SHOT, 0], ["boon", &"hat_t1", Element.Hit.BLOW, 0], ["boon", &"hat_t2", Element.Hit.BLOW, 0], ["spent", &"hat_t1", Element.Hit.BLOW, 0], ["late", &"", Element.Hit.BLOW, 0],
			["idle", &"hat_t1", Element.Hit.BLOW, 0], ["idle", &"hat_t2", Element.Hit.SHOT, 0], ["raise", &"hat_t2", Element.Hit.SHOT, 1], ["friend", &"hat_t2", Element.Hit.SHOT, 0]]:
		var what: String = row[0]
		var hat: StringName = row[1]
		var how: Element.Hit = row[2]
		var doing: String = "stand" if what in ["raise", "idle"] else "purify" if what == "boon" else what if what in ["drink", "purify", "shoot", "stand"] else "drink"
		var s: InPool = _doing(doing, "archer" if what == "shoot" else "paladin", hat)
		s.a.pools.clear()
		if what == "boon":  # the paladin's page keeps his prayer on, with his hat broken (the iron one) and with it whole
			if s.p.data.collection == null:
				s.p.data.collection = Collection.new()
			s.p.data.collection.put_test_page("paladin")
		if what in ["last", "broken"] or what == "boon" and hat == &"hat_t1":  # the last blow it has left; none left
			s.p.inventory.piece(Gear.PART_HAT).durability = int(what == "last")
		_nodes.erase(s.p)
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var feel: Feel = Feel.new()
		root.add_child(feel)
		root.add_child(s.p)
		var cam: PlayerCamera = PlayerCamera.new()
		cam.target = s.p if what != "friend" else null
		root.add_child(cam)
		await await_frames(2)
		Arena.ground_frame = Engine.get_physics_frames() - 100
		s.p.teleport(s.p.sim_position)
		feel.played.clear()
		if what in ["raise", "idle"]:  # as a guest's own machine has it: his frame says F, nothing here says `reviving`
			s.p.make_frame(Vector2i.ZERO, s.p.sim_position + Vector2(40, 0), false, false, false, false, true)
			s.p.reviving = what == "raise"  # (for the rule: the host's; `idle` holds F for nothing)
		if what == "raise":
			var fallen: Player = Player.new()
			fallen.setup(s.p.data, "cleric", s.p.sim_position + Vector2(Config.REVIVE_REACH_PX - 1.0, 0))
			fallen.vitals.hp = 0
			fallen.vitals.life = Vitals.Life.DOWN
			root.add_child(fallen)
		if what == "spent":  # the potion has worked, he is only putting the bottle away
			s.p.action_tick = Player.impact_tick_of(s.p.action_item, s.p.action_anim)
			s.p.teleport(s.p.sim_position)
		if what == "last":  # what else may be over his head then
			s.p.show_near_miss()
			Feel.run_broken(s.p)
		if what == "down":
			s.p.vitals.hp = 1
			s.p.teleport(s.p.sim_position)
		if what == "poison":
			s.p.vitals.hp -= 3
		elif what == "late":  # a guest's state that came late: the stagger is over in it, the invulnerability is not
			s.p.vitals.hp -= 9
			s.p.vitals.invuln_ticks = 5
		elif what == "pool":
			s.p.take_hit(8, false, true)
		else:
			s.p.take_hit(Config.HERETIC_DAMAGE, true, false, how)
		if what == "last":
			check(s.p.inventory.piece(Gear.PART_HAT).broken(), "setup: that blow broke it")
		if what in ["boon", "idle"]:
			check_eq(s.p.vitals.staggered(), what == "idle" and hat == &"hat_t1", "setup: %s with '%s': staggered or not" % [what, hat])
		if what == "spent":
			check(s.p.action_anim >= 0 and not s.p.vitals.staggered(), "setup: spent: still at it")
		s.p.teleport(s.p.sim_position)
		var words: int = feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Number and (n as Feel.Number).text == NamesKo.HAT_HELD).size()
		check_eq([feel.played.get(&"hat_held", 0), words], [row[3], row[3]], "%s with '%s': said" % [what, hat])
		if what == "last":
			var over: Array[Feel.Number] = []
			over.assign(feel.get_children().filter(func(n: Node) -> bool: return n is Feel.Number))
			check_eq(over.size(), 4, "the blow passed by, the run, the number and the hat")
			for i: int in over.size():
				for k: int in i:
					check(absf(over[i].at.y - over[k].at.y) >= Config.NUMBER_LINE_PX - 0.01, "'%s' and '%s' do not lie on each other" % [over[i].text, over[k].text])
		if what == "drink" and hat == &"hat_t1":  # once a potion; the next one says it again
			s.p.vitals.invuln_ticks = 0
			s.p.teleport(s.p.sim_position)
			s.p.take_hit(Config.HERETIC_DAMAGE, true, false, how)
			check(s.p.action_anim >= 0, "setup: still drinking")
			check_eq(feel.played.get(&"hat_held", 0), 1, "a second blow in the same potion: said once")
			s.p.action_anim = -1
			s.p.vitals.invuln_ticks = 0
			s.p.teleport(s.p.sim_position)
			s.p.action_anim = Config.DRINK_ANIM
			s.p.teleport(s.p.sim_position)
			s.p.take_hit(Config.HERETIC_DAMAGE, true, false, how)
			check_eq(feel.played.get(&"hat_held", 0), 2, "the next potion: again")
		root.queue_free()
		await await_frames(2)


## A hit wears both pieces, a death both; one that is broken gives nothing and wears no more. The hat that breaks of a blow still held against it.
func _check_wear() -> void:
	var s: InPool = _doing("drink", "paladin", &"hat_t1")
	s.p.inventory.piece(Gear.PART_HAT).durability = 1
	s.p.inventory.wear(ItemStack.new(&"armor_t1", 1, 0, 50))
	s.p.take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.BLOW)
	var hat: ItemStack = s.p.inventory.piece(Gear.PART_HAT)
	check(hat.broken() and s.p.inventory.armor.durability == 49 and _goes_on("drink", s.p), "both wore 1; the hat's last point still held")
	check_eq([Gear.defence(s.p.inventory), Gear.frailest(s.p.inventory)], [Config.ARMOR_T1_DEFENCE, hat], "broken it gives nothing, and is what the slot shows")
	s.p.vitals.invuln_ticks = 0
	s.p.take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.BLOW)
	check(hat.durability == 0 and s.p.inventory.armor.durability == 48 and s.p.vitals.staggered(), "and holds no more")
	var bag: Inventory = Inventory.new()
	bag.add(&"sword_t1", 1)
	bag.wear(ItemStack.new(&"armor_t2", 1, 0))
	bag.wear(ItemStack.new(&"hat_t2", 1, 0))
	check_eq(Gear.wear_on_death(bag, Gear.in_use(bag, "paladin")), 3, "a death wears the weapon and both")
	check_eq([bag.stack_at(0).durability, bag.armor.durability, bag.piece(Gear.PART_HAT).durability], [96, 104, 104], "by a fifth each")
	check(Gear.frailest(bag) == bag.armor, "two alike: the top")
	bag.piece(Gear.PART_HAT).durability = 3
	check_eq([Gear.to_repair(bag), Gear.most_worn(bag, &"hat_t2")], [1, bag.piece(Gear.PART_HAT)], "the hat counts among what wants mending")
	check(not Gear.first_silver(Inventory.new(), &"hat_t1") and Gear.first_silver(Inventory.new(), &"hat_t2") and not Gear.first_silver(bag, &"hat_t2"), "a silver hat is silver")


## An element works on either piece; the same on both works once.
func _check_elements() -> void:
	var inv: Inventory = Inventory.new()
	inv.wear(ItemStack.new(&"armor_t2_ice", 1, 0))
	inv.wear(ItemStack.new(&"hat_t2_ice", 1, 0))
	check_eq([Element.guard(inv, Element.Hit.SHOT), Element.guard(inv, Element.Hit.BLOW)], [Config.ELEMENT_ICE_SHOT_DEFENCE, 0], "ice twice is ice once")
	inv.wear(ItemStack.new(&"hat_t2_earth", 1, 0))
	check_eq([Element.guard(inv, Element.Hit.SHOT), Element.guard(inv, Element.Hit.BLOW)], [Config.ELEMENT_ICE_SHOT_DEFENCE, Config.ELEMENT_EARTH_BLOW_DEFENCE], "two are both")
	inv.piece(Gear.PART_HAT).durability = 0
	check_eq(Element.guard(inv, Element.Hit.BLOW), 0, "a broken one's is gone")
	check(not Element.glows(inv), "no fire: no wider light")
	inv.wear(ItemStack.new(&"hat_t1_fire", 1, 0))
	check(Element.glows(inv), "fire on the hat: it lights")
	# Put on the hat while both are on: the armour is no hat, and the piece stays where it is.
	inv.wear(ItemStack.new(&"armor_t1", 1, 0, 40))
	inv.wear(ItemStack.new(&"hat_t1", 1, 0, 30))
	inv.add(Element.crystal(Element.ICE), 9)
	var ice: Crafting.Recipe = Crafting.recipe(&"hat_t1_ice")
	check_eq(Crafting.have_input(inv, ice.inputs[0]), 1, "both on: the hat is there to put it on")
	check(Crafting.craft(ice, "miner", inv).ok(), "and it is put on")
	check_eq([inv.piece(Gear.PART_HAT).id, inv.piece(Gear.PART_HAT).durability, inv.armor.id, inv.armor.durability], [&"hat_t1_ice", 30, &"armor_t1", 40], "the hat alone, as worn as it was")


## CharacterSave.give_hat: a file from before the hats. What Main does with it: test_save_main.gd.
func _check_given() -> void:
	for row: Array in [[&"armor_t1", &"", &"hat_t1"], [&"armor_t1", &"armor_t2", &"hat_t2"], [&"armor_rare_ice", &"", &"hat_t2"], [&"", &"armor_t1_fire", &"hat_t1"],
			[&"armor_t2", &"armor_t1", &"hat_t2"], [&"", &"", &""], [&"", &"sword_t2", &""]]:
		var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
		c.class_id = "miner"
		var worn: StringName = row[0]
		var carried: StringName = row[1]
		var hat: StringName = row[2]
		c.armor = ItemStack.new(worn, 1, 0, 9) if not worn.is_empty() else null
		if not carried.is_empty():
			c.stacks[17] = ItemStack.new(carried, 1, 0)
		var named: String = "%s on, %s in the bag" % [worn, carried]
		check_eq(CharacterSave.give_hat(c), hat, named)
		var on: ItemStack = c.worn[Gear.PART_HAT - 1]
		check((on == null) == hat.is_empty() and (on == null or on.id == hat and not on.worn()) and c.gifts == PackedStringArray(["hat"]), "%s: on the head, whole, and written down" % named)
		c.worn[Gear.PART_HAT - 1] = null
		check(CharacterSave.give_hat(c).is_empty() and c.worn[Gear.PART_HAT - 1] == null, "%s: once" % named)
	var full: CharacterSave.Sheet = CharacterSave.Sheet.new()
	full.armor = ItemStack.new(&"armor_t2", 1, 0)
	full.worn[Gear.PART_HAT - 1] = ItemStack.new(&"hat_t1", 1, 0, 5)
	check(CharacterSave.give_hat(full).is_empty() and full.worn[Gear.PART_HAT - 1].durability == 5 and full.gifts.size() == 1, "one on already stays")


## The recipe table grows at its end; the panel shows each hat's row under its armour's.
func _check_rows() -> void:
	var all: Array[StringName] = []
	for r: Crafting.Recipe in Crafting.recipes():
		all.append(r.id)
	check_eq(all.slice(97, 107), [&"hat_t1", &"hat_t2", &"repair_hat_t1", &"repair_hat_t2", &"hat_t1_fire", &"hat_t1_ice", &"hat_t1_earth", &"hat_t2_fire", &"hat_t2_ice", &"hat_t2_earth"]
		as Array[StringName], "ten rows after the 97 there were")
	var shown: Array[StringName] = []
	for r: Crafting.Recipe in Crafting.recipes_for(Crafting.ANVIL):
		shown.append(r.id)
	for hat: StringName in Config.RECIPES_UNDER:
		check_eq(shown.find(hat), shown.find(Config.RECIPES_UNDER[hat]) + 1, "%s's row under %s's" % [hat, Config.RECIPES_UNDER[hat]])
	check_eq(shown.size(), all.filter(func(id: StringName) -> bool: return Crafting.recipe(id).station == Crafting.ANVIL).size(), "none twice, none left out")


## The two places beside the bag, their cards, what a click on each takes off, the slot beside the hotbar, and the note of a hat put on.
func _check_screen() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	main.spawn("paladin")
	main.set_physics_process(false)
	var p: Player = main.player
	p.local_input = false
	var inv: Inventory = p.inventory
	var hud: Hud = main.hud
	var view: Vector2i = hud.view_size()
	hud.set_open(true)
	hud._refresh_worn()
	check_eq([hud.worn.shown(), hud.worn.slots().size()], [[&"hat", &"armor"] as Array[StringName], 2], "nothing on: two places, the hat's first")
	hud.hover_at(Rect2(hud.worn.slots()[0]).get_center())
	check(hud.card_now().says(NamesKo.PART_EMPTY) and hud.card_now().says("모자는 모루에서 만듭니다."), "an empty place: where one is made")
	check(not hud._part_clicked(Rect2(hud.worn.slots()[0]).get_center()), "a click on it takes nothing off")
	inv.slots[20] = ItemStack.new(&"hat_t1", 1, 0)
	check(hud.card_now().says("가방의 모자 Shift+클릭: 입기") and not hud.card_now().says(NamesKo.part_make(&"hat")), "with one in the bag: how it goes on")
	hud._watch_armor()
	check_eq(Gear.equip(inv, 20, true), "", "on")
	inv.wear(ItemStack.new(&"armor_t1", 1, 0, 60))
	hud._watch_armor()
	check(hud._note_texts.has(NamesKo.hat_note(&"hat_t1")), "told once what it does")
	hud._note_texts.clear()
	Gear.unequip(inv, Gear.PART_HAT)
	hud._watch_armor()
	Gear.equip(inv, inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"hat_t1"), true)
	hud._watch_armor()
	check(hud._note_texts.is_empty(), "not again")
	for id: StringName in Config.HATS_HANDS:
		check(UiText.width(NamesKo.hat_note(id)) <= UiText.width(NamesKo.STEADY_ARMOR_NOTE), "%s's note is a short one" % id)
	hud._refresh_worn()
	check_eq(str(hud.worn._lines[0][0]), NamesKo.worn_sum(Gear.defence(inv), Collection.defence_bonus(p.data)), "the sum of both")
	for part: int in [Gear.PART_HAT, Gear.PART_TOP]:
		var at: Vector2 = Rect2(hud.worn.slots()[hud.worn.shown().find(Gear.PARTS[part])]).get_center()
		hud.hover_at(at)
		check(hud.card_now().icon == inv.piece(part).id and hud.card_now().says("입고 있습니다 · 클릭하면 벗습니다"), "%s: its own card, and what a click does" % Gear.PARTS[part])
	# The slot beside the hotbar: the more worn of the two, and a click takes that one off.
	var slot: Vector2 = Vector2(Hud.armor_slot_origin(inv.hotbar_size, view)) + Vector2(9, 9)
	hud.hover_at(slot)
	check(hud.card_now().icon == &"armor_t1", "the slot: the armour, of which less is left")
	inv.piece(Gear.PART_HAT).durability = 20
	check(hud.card_now().icon == &"hat_t1", "now the hat")
	var hat: ItemStack = inv.piece(Gear.PART_HAT)
	p.local_input = true
	await _click(slot)
	check(inv.piece(Gear.PART_HAT) == null and inv.armor != null and inv.slots.has(hat), "a click: the hat off, into the bag")
	Gear.equip(inv, inv.slots.find(hat), true)
	hud._refresh_worn()
	await _click(Rect2(hud.worn.slots()[1]).get_center())
	check(inv.armor == null and inv.piece(Gear.PART_HAT) == hat and p.action_anim < 0, "a click on the top's place: the armour off alone, nothing else done")
	hud._refresh_worn()
	await _click(Rect2(hud.worn.slots()[0]).get_center())
	check(inv.piece(Gear.PART_HAT) == null, "and on the hat's: the hat")
	# The controller's click.
	inv.wear(ItemStack.new(&"hat_t2", 1, 0))
	hud._refresh_worn()
	Pad.on = true
	hud._pad_stand(hud.worn.slots()[0])
	hud.pad_click(false)
	check(inv.piece(Gear.PART_HAT) == null and inv.count_of(&"hat_t2") == 1, "the controller's: the same")
	Pad.on = false
	# --test-kit's gear: the set.
	for level: String in Config.READY_GEAR:
		inv.clear()
		Main.ready_kit(p, level)
		check(inv.armor != null and inv.piece(Gear.PART_HAT) != null and inv.piece(Gear.PART_HAT).id == Config.HAT_OF[inv.armor.id], "%s: the armour and its hat on" % level)
	inv.clear()
	inv.wear(ItemStack.new(&"hat_t1", 1, 0))
	check(not Main.has_silver_gear(inv), "an iron hat is no silver gear")
	inv.wear(ItemStack.new(&"hat_t2", 1, 0))
	check(Main.has_silver_gear(inv), "a silver one on is")
	_check_with_hat(main)
	# A blow closes the panel that holds the move keys, one the hat held against too.
	for hurt_by: Element.Hit in [Element.Hit.BLOW, Element.Hit.SHOT] as Array[Element.Hit]:
		p.vitals.reset()
		p.vitals.hp = Config.PLAYER_HP_MAX
		main.toggle_collection()
		main._check_crafting()
		check(main.collection_open(), "setup: open, and it stays open")
		p.gear_on = true
		p.take_hit(5, true, false, hurt_by)
		check_eq(p.vitals.staggered(), hurt_by == Element.Hit.BLOW, "setup: the silver hat holds what flies")
		main._check_crafting()
		check(not main.collection_open(), "hit (%d): the panel closes" % hurt_by)
	main.queue_free()
	await await_frames(2)


## Every card an armour is on tells its defence with the hat, until one is on: the anvil's, the merchant's, the bag's, the worn one's.
func _check_with_hat(main: Main) -> void:
	var inv: Inventory = Inventory.new()
	for row: Array in [[&"armor_t1", "철 모자까지 입으면 방어 4"], [&"armor_rare", "은 모자까지 입으면 방어 5"], [&"armor_t2_fire", "은 모자까지 입으면 방어 5"]]:
		var id: StringName = row[0]
		var s: ItemStack = ItemStack.new(id, 1, 0)
		var line: String = row[1]
		check(UiText.width(line) <= InfoCard.row_width(), "'%s' on one line" % line)
		for hat: ItemStack in [null, ItemStack.new(&"hat_t1", 1, 0)] as Array[ItemStack]:
			inv.put_on(Gear.PART_HAT, hat)
			var cards: Array[InfoCard.Content] = [InfoCard.of_gear(s, inv, main.player), InfoCard.of_armor(s, "", inv), InfoCard.of_sale(s, inv, main.player)]
			if Element.of(s.id).is_empty():
				cards.append(InfoCard.of_recipe(Crafting.recipe(s.id), "paladin", inv, null))
			for i: int in Shop.offers().size():
				if Shop.offer_at(i).item == s.id:
					cards.append(InfoCard.of_offer(main.world_shop(), inv, i, 0, main.player))
			for i: int in cards.size():
				if s.id != &"armor_rare" or i != 3:  # (its card at the anvil has no row left)
					check_eq(cards[i].says(line), hat == null, "%s, card %d, a hat on: %s" % [s.id, i, hat != null])
				check(InfoCard.height_of(cards[i], InfoCard.rows_of(cards[i]).size()) <= (InfoCard.BESIDE_MAX_H if i == 3 and Element.of(s.id).is_empty() else InfoCard.BAG_MAX_H), "%s, card %d fits" % [s.id, i])
	inv.put_on(Gear.PART_HAT, null)
	check(InfoCard.with_hat(ItemStack.new(&"armor_t1", 1, 0, 0), inv).is_empty() and InfoCard.with_hat(ItemStack.new(&"hat_t1", 1, 0), inv).is_empty()
		and InfoCard.with_hat(ItemStack.new(&"sword_t1", 1, 0), inv).is_empty(), "nothing on a broken one's, a hat's or a sword's")


func _click(at: Vector2) -> void:
	var w: Vector2 = Aim.view_margin(tree.root.size) + at * float(Aim.view_scale(tree.root.size))
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = w
	m.global_position = w
	Input.parse_input_event(m)
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = w
		e.global_position = w
		Input.parse_input_event(e)
		await await_frames(3)
