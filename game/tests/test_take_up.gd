extends "res://tests/base_test.gd"
## docs/design/gear.md 발굴 "만든 것을 바로 쥔다": gear he has just made that is better than what he has goes on, or to where his weapon is (Main._watch_up,
## Gear.to_take_up). In a session: test_hammer.

const IRON: StringName = &"armor_t1"
const SILVER: StringName = &"armor_t2"


func run() -> Array[String]:
	_check_rule()
	_check_steps()
	await _check_main()
	return failures


static func piece(id: StringName, left: int = -1) -> ItemStack:
	return ItemStack.new(id, 1, 0, left)


func _check_rule() -> void:
	for row: Array in [["nothing worn", &"", IRON, true], ["iron to silver", IRON, SILVER, true], ["silver to iron", SILVER, IRON, false], ["alike", IRON, IRON, false],
			["fire on the old one", &"armor_t1_fire", SILVER, false], ["fire, and ice on the new one", &"armor_t1_fire", &"armor_t2_ice", false], ["fire on both", &"armor_t1_fire", &"armor_t2_fire", true], ["a hat beside a top", SILVER, &"hat_t1", true]]:
		var inv: Inventory = Inventory.new()
		var was: StringName = row[1]
		var made: StringName = row[2]
		if not was.is_empty():
			inv.wear(piece(was))
		inv.slots[9] = piece(made)
		check_eq(Gear.to_take_up(inv, inv.slots[9], "paladin"), row[3], str(row[0]))
	var bag: Inventory = Inventory.new()
	bag.wear(piece(IRON, 0))
	bag.slots[9] = piece(IRON)
	check(Gear.to_take_up(bag, bag.slots[9], "paladin"), "the like of a broken one")
	# What he has stays: an inscription the new one has not, a vow he fights under.
	bag.armor.rune = 1
	check(not Gear.to_take_up(bag, bag.slots[9], "paladin"), "cut into the old one")
	bag.armor.rune = 0
	check(not Gear.to_take_up(bag, bag.slots[9], "paladin", &"few_wounds"), "under a vow what he has on stays")
	bag.put_on(Gear.PART_TOP, null)
	check(Gear.to_take_up(bag, bag.slots[9], "paladin", &"few_wounds"), "with nothing on it goes on under one")
	check(not Gear.to_take_up(bag, bag.slots[9], "paladin", &"pack_bare"), "the day's: nothing on")
	bag.slots[9] = piece(SILVER)
	check(not Gear.to_take_up(bag, bag.slots[9], "paladin", &"remembers_iron"), "a vow of iron")
	bag.clear()
	bag.slots[0] = piece(&"sword_t1")
	bag.slots[9] = piece(&"sword_t2")
	check(Gear.to_take_up(bag, bag.slots[9], "paladin") and not Gear.to_take_up(bag, bag.slots[9], "miner"), "his class's weapon alone")
	_check_no_loss()


## Whatever he has and whatever he makes, of every class: what takes a thing's place is nowhere worse than it, and nothing is lost by it.
func _check_no_loss() -> void:
	var made: Array[StringName] = []
	var had: Array[StringName] = []
	for r: Crafting.Recipe in Crafting.recipes():
		if Gear.max_durability(r.output) > 0 and not r.is_repair() and not r.enchants() and not made.has(r.output):
			made.append(r.output)
	for def: StringName in ItemDB.ids():
		if Gear.max_durability(def) > 0:
			had.append(def)
	check(made.size() >= 10 and had.size() > made.size(), "setup: gear to make (%d) and to have (%d)" % [made.size(), had.size()])
	var taken: int = 0
	for class_id: String in Config.CLASSES:
		for old_id: StringName in had:
			for new_id: StringName in made:
				var inv: Inventory = Inventory.new()
				var old: ItemStack = piece(old_id)
				var fresh: ItemStack = piece(new_id)
				if Gear.is_armor(old_id):
					inv.put_on(Gear.part_of(old_id), old)
				else:
					inv.slots[2] = old
				inv.slots[9] = fresh
				if not Gear.to_take_up(inv, fresh, class_id):
					continue
				var steps: Array[Vector2i] = Gear.hand_steps(inv, fresh, class_id) if not Gear.is_armor(new_id) else ([] as Array[Vector2i])
				if Gear.is_armor(new_id):
					Gear.equip(inv, 9, true)
				for step: Vector2i in steps:
					inv.swap_with_hand(step.x, step.y)
				var what: String = "%s: %s for %s" % [class_id, new_id, old_id]
				var all: Array[ItemStack] = Gear.all_of(inv).filter(func(s: ItemStack) -> bool: return s != null)
				if not all.has(old) or not all.has(fresh) or all.size() != 2:
					check(false, "%s: both are his still" % what)
				if Gear.is_armor(new_id) and Gear.part_of(new_id) == Gear.part_of(old_id) or Gear.base(new_id) == Gear.base(old_id):
					taken += 1
					check(inv.slots.has(old) and not inv.slots.slice(0, inv.hotbar_size).has(old), "%s: the old one in the bag" % what)
					check(Gear.defence_of(fresh) >= Gear.defence_of(old) and Gear.attack_damage(fresh, 100) >= Gear.attack_damage(old, 100)
						and Gear.dash_cost(fresh) <= Gear.dash_cost(old) and int(Gear.steady_piece(fresh)) >= int(Gear.steady_piece(old))
						and int(Gear.firm_hands(fresh)) >= int(Gear.firm_hands(old)) and int(Gear.firm_shot(fresh)) >= int(Gear.firm_shot(old))
						and (Element.of(old_id).is_empty() or Element.of(old_id) == Element.of(new_id)), "%s: no worse in anything" % what)
	for id: StringName in made:
		check(maxi(UiText.width(NamesKo.taken_up(id)), UiText.width(NamesKo.taken_up(id, 7))) <= Hud.note_room(Vector2i(480, 270)), "%s: its note fits" % id)
		var first: String = NamesKo.first_silver(id, NamesKo.taken_how(id, 7))
		check(UiText.width(first) <= Hud.note_room(Vector2i(480, 270)), "%s: so does the first silver's: %s" % [id, first])
	check(taken >= Config.CLASSES.size() * 3, "setup: some do take a place (%d)" % taken)


## Where a new sword comes to lie and the old one goes, by the changes of place asked for.
func _check_steps() -> void:
	for row: Array in [["both on the hotbar", {2: &"sword", 0: &"sword_t1"}, 2, 2, true], ["the new one in the bag", {2: &"sword", 11: &"sword_t1"}, 2, 2, true],
			["none before, new in the bag", {0: &"torch", 11: &"sword_t1"}, 0, 1, true], ["the new one before the old", {2: &"sword", 1: &"sword_t1"}, 5, 2, true],
			["the old one in hand, another before", {0: &"sword", 2: &"sword", 11: &"sword_t1"}, 2, 2, true], ["only in the bag before", {10: &"sword", 11: &"sword_t1"}, 0, 0, true], ["none before, new on the hotbar", {1: &"sword_t1"}, 0, 1, false]]:
		var inv: Inventory = Inventory.new()
		var lies: Dictionary = row[1]
		for i: int in lies:
			var id: StringName = lies[i]
			inv.slots[i] = piece(id)
		var held: int = row[2]
		inv.select(held)
		var new_one: ItemStack = inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t1")]
		var steps: Array[Vector2i] = Gear.hand_steps(inv, new_one, "paladin")
		check_eq(not steps.is_empty(), row[4], "%s: something to do" % row[0])
		for step: Vector2i in steps:
			check(step.x >= inv.hotbar_size and step.y < inv.hotbar_size, "%s: a SWAP a host takes: %s" % [row[0], step])
			inv.swap_with_hand(step.x, step.y)
		check(inv.slots[int(str(row[3]))] == new_one, "%s: where he had one (%s)" % [row[0], inv.describe()])
		check(inv.slots.count(null) == inv.size() - lies.size(), "%s: nothing lost" % row[0])
		if lies.values().count(&"sword") == 1:
			check(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword") >= inv.hotbar_size, "%s: the old one in the bag" % row[0])
	var full: Inventory = Inventory.new()
	full.slots.fill(null)
	for i: int in full.size():
		full.slots[i] = piece(&"pickaxe")
	full.slots[2] = piece(&"sword")
	full.slots[0] = piece(&"sword_t1")
	full.select(2)
	check(Gear.hand_steps(full, full.slots[0], "paladin").is_empty(), "no room in the bag for the old one: they stay")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var inv: Inventory = main.player.inventory
	inv.clear()
	for i: int in Gear.PARTS.size():
		inv.put_on(i, null)
	inv.slots[2] = piece(&"sword")
	inv.select(5)
	for id: StringName in [&"sword_t1", IRON, &"hat_t1", SILVER] as Array[StringName]:
		for i: Crafting.Ingredient in Crafting.recipe(id).inputs:
			inv.add(i.item, i.count)
	var at: Crafting.StationAt = _anvil(main)
	main.open_crafting(at)
	_makes(main, &"sword_t1")
	var new_one: ItemStack = inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t1")]
	_ticks(main, Main.UP_AFTER_TICKS - 1)
	check(inv.slots[2].id == &"sword", "it flies to its slot first")
	_ticks(main, 1)
	_ticks(main, Config.HAMMER_FROM_TICKS + 4 - main.hud.crafting.hammer.ticks)
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(&"sword_t1")))
	check_eq(new_one.tempered, Config.HAMMER_KEEPS, "the one more blow strikes it where it is now")
	check(inv.slots[2] == new_one and inv.selected == 5 and main.hud._note_texts.has(NamesKo.taken_up(&"sword_t1", 2)), "then it is where the old sword was (%s; %s)" % [inv.describe(), main.hud._note_texts])
	_makes(main, IRON)
	_makes(main, &"hat_t1")
	check(inv.armor == null and inv.piece(Gear.PART_HAT) == null, "two made in a row")
	_ticks(main, Main.UP_AFTER_TICKS)
	check(inv.armor.id == IRON and inv.piece(Gear.PART_HAT).id == &"hat_t1", "both on")
	check(main.hud._note_texts.has(NamesKo.taken_up(IRON)) and not main.hud._note_texts.has(NamesKo.taken_up(&"hat_t1")), "the hat's first says what it does instead (%s)" % main.hud._note_texts)
	_makes(main, SILVER)
	main.close_crafting()
	_ticks(main, Main.UP_AFTER_TICKS)
	check(inv.armor.id == SILVER and inv.count_of(IRON) == 1, "he shut the window and stands there still: on, the iron one in the bag")
	inv.clear()
	inv.slots[2] = piece(&"sword")
	inv.select(2)
	for i: Crafting.Ingredient in Crafting.recipe(&"sword_t1").inputs:
		inv.add(i.item, i.count)
	main.open_crafting(at)
	_makes(main, &"sword_t1")
	_ticks(main, Main.UP_AFTER_TICKS)
	check(inv.stack_at(inv.selected).id == &"sword_t1" and main.hud._note_texts.has(NamesKo.taken_up(&"sword_t1")), "the old one in his hand: the new one is (%s)" % main.hud._note_texts)
	# The first silver: one note for it and for where it went, where it goes anywhere.
	for i: int in Gear.PARTS.size():
		inv.put_on(i, null)
	for row: Array in [["an iron sword", &"sword_t1", " · 3번 칸에 놓았습니다"], ["one with an element, which he keeps", &"sword_t1_earth", ""],
			["no room on the hotbar", &"", ""]] as Array[Array]:
		inv.clear()
		inv.select(5)
		var old: StringName = row[1]
		if old.is_empty():
			for i: int in inv.hotbar_size:
				inv.slots[i] = piece(&"pickaxe")
		else:
			inv.slots[2] = piece(old)
		for i: Crafting.Ingredient in Crafting.recipe(&"sword_t2").inputs:
			inv.add(i.item, i.count)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.hud._kept_back.clear()
		main.open_crafting(at)
		_makes(main, &"sword_t2")
		check(main.hud.noting("첫 은 장비: 은 검"), "%s: the first silver is told at the blow (%s)" % [row[0], main.hud._note_texts])
		_ticks(main, Main.UP_AFTER_TICKS + 2)
		var told: Array = Array(main.hud._note_texts).filter(func(t: String) -> bool: return t.contains(NamesKo.item(&"sword_t2")))
		check_eq([told, inv.count_of(&"sword_t2")], [["첫 은 장비: 은 검" + str(row[2])], 1], "%s: then that note says where it is, if it went anywhere, and no other does" % row[0])
		var move: Crafting.Recipe = Crafting.move_to(&"sword_t2", inv)
		if check((move != null) == (old == &"sword_t1_earth"), "%s: an element to move, or none" % row[0]) and move != null:
			check(main.hud.notes_or_will(NamesKo.move_note(move)), "where its element can go is told after it")
			main.hud.next_hint = NamesKo.hint_move(move)
			check(not main.hud.notes_or_will(NamesKo.move_note(move)), "but not with the row saying so")
			main.hud.next_hint = ""
		main.close_crafting()
	# Not then, or not better: it stays in the bag, and nothing comes after.
	var home: Vector2 = main.player.sim_position
	for case: String in ["down", "hit", "in a blow", "gone from the anvil", "taken out of the bag", "worse", "one there already", "the day's: bare", "a vow of iron", "a vow"]:
		var id: StringName = SILVER if case == "a vow of iron" or case == "a vow" else IRON
		main.vow.taken = {"the day's: bare": &"pack_bare", "a vow of iron": &"remembers_iron", "a vow": &"few_wounds"}.get(case, &"")
		main.vow.world = main._vow_world()
		main._watch_firsts()  # as every step does
		inv.clear()
		inv.put_on(Gear.PART_HAT, null)
		inv.put_on(Gear.PART_TOP, piece(SILVER) if case == "worse" else piece(IRON) if case == "a vow" else null)
		if case == "one there already":
			inv.slots[12] = piece(IRON)
		for i: Crafting.Ingredient in Crafting.recipe(id).inputs:
			inv.add(i.item, i.count)
		main.open_crafting(at)
		_makes(main, id)
		check_eq(main._up_soon.has(id), case not in ["worse", "one there already", "the day's: bare", "a vow of iron", "a vow"], "%s: to go on, or not" % case)
		_ticks(main, 2)
		if case == "hit":
			main.player.vitals.invuln_ticks = Config.HURT_INVULN_TICKS
			_ticks(main, 1)
			main.player.vitals.invuln_ticks = 0
		_ticks(main, Main.UP_AFTER_TICKS - 5)
		match case:
			"down":
				main.player.vitals.life = Vitals.Life.DOWN
			"in a blow":
				main.player.action_anim = 0
			"gone from the anvil":
				main.player.teleport(home + Vector2(8 * Config.TILE, 0))
			"taken out of the bag":
				inv.clear()
		_ticks(main, 5)
		main.player.vitals.life = Vitals.Life.ALIVE
		main.player.action_anim = -1
		main.player.teleport(home)
		_ticks(main, 2 * Main.UP_AFTER_TICKS)
		check_eq(inv.armor.id if inv.armor != null else &"", {"worse": SILVER, "a vow": IRON}.get(case, &""), "%s: what he had" % case)
		check_eq([inv.count_of(id), main._up_soon.size()], [{"taken out of the bag": 0, "one there already": 2}.get(case, 1), 0], "%s: in the bag" % case)
		main.close_crafting()
	main.vow.taken = &""
	main._watch_firsts()
	# An iron sword that goes by a name: the silver one takes its place and goes by it too.
	inv.clear()
	inv.slots[2] = piece(&"sword_t1")
	inv.select(2)
	main.vow.names.assign([FirstDeed.AMBUSH])
	for i: Crafting.Ingredient in Crafting.recipe(&"sword_t2").inputs:
		inv.add(i.item, i.count)
	main.open_crafting(at)
	_makes(main, &"sword_t2")
	_ticks(main, Main.UP_AFTER_TICKS)
	check(inv.slots[2].id == &"sword_t2" and inv.count_of(&"sword_t1") == 1, "a named one: silver all the same (%s)" % inv.describe())
	check_eq([main.vow.goes_by(&"sword_t2", "paladin"), main.hud._name_held(inv.slots[2])],
		[FirstDeed.AMBUSH, NamesKo.item_of_deed(&"sword_t2", 0, FirstDeed.AMBUSH, "paladin")], "and it goes by the name")
	check(main.hud._name_held(inv.slots[2]) != NamesKo.item(&"sword_t2"), "setup: which is another than its own")
	main.close_crafting()
	main.vow.names.clear()
	# Two alike in a row: the first goes on, once.
	inv.clear()
	inv.put_on(Gear.PART_TOP, null)
	for i: Crafting.Ingredient in Crafting.recipe(IRON).inputs:
		inv.add(i.item, 3 * i.count)
	main.open_crafting(at)
	_makes(main, IRON)
	_makes(main, IRON)
	_ticks(main, Main.UP_AFTER_TICKS)
	var worn: ItemStack = inv.armor
	check(worn != null and worn.id == IRON and inv.count_of(IRON) == 1, "two alike at once: one on, one in the bag")
	_makes(main, IRON)
	_ticks(main, Main.UP_AFTER_TICKS + 1)
	check(inv.armor == worn and inv.count_of(IRON) == 2, "and a third changes nothing")
	inv.put_on(Gear.PART_TOP, null)
	main.close_crafting()
	# Mended or bought: nothing of the kind.
	inv.clear()
	inv.slots[10] = piece(IRON, 5)
	for i: Crafting.Ingredient in Crafting.recipe(&"repair_armor_t1").inputs:
		inv.add(i.item, i.count)
	main.open_crafting(at)
	_makes(main, &"repair_armor_t1")
	_ticks(main, Main.UP_AFTER_TICKS + 1)
	check(inv.armor == null and inv.slots[10].durability > 5, "mended: it stays where it lay")
	main.close_crafting()


static func _anvil(main: Main) -> Crafting.StationAt:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	at.map = main.current_map
	at.rect = Rect2i(Aim.feet_cell(main.player.sim_position) + Vector2i(1, 0), Vector2i(2, 1))
	for x: int in 2:
		var cell: Vector2i = at.rect.position + Vector2i(x, 0)
		for layer: int in [WorldData.Layer.WALL, WorldData.Layer.VEGETATION, WorldData.Layer.FLOOR_PIECE]:
			main.world.data.set_value(layer, cell, 0)
		main.world.data.set_value(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_ANVIL)
	return at


func _makes(main: Main, id: StringName) -> void:
	main.hud.crafting.hammer = null
	main.hud.crafting.refresh()
	var row: int = main.hud.crafting.recipes.find(Crafting.recipe(id))
	if check(row >= 0, "setup: a row for %s" % id):
		main.craft_row(row)


static func _ticks(main: Main, n: int) -> void:
	for i: int in n:
		main._ticks_run += 1
		main._check_crafting()
