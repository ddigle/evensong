extends "res://tests/base_test.gd"
## M6a, crafting (offline first): the recipes (inputs, grades, who may brew: ● gameplay-design §3.0 herbalist row),
## the craft rule (atomic, inputs from the last slots first, no room = refused), the unlock rule (○ §3.5 as
## Config.RECIPES_UNLOCK_ON_FIRST_GET), station reach for Tab (Config.STATION_REACH_TILES), the alchemy table
## (placement like a torch: footprint, open floor, bodies, never touching another; it blocks walking and shots;
## drawn on its footprint), and main.tscn (Tab at the table opens the panel and stands the player, keys and a
## click craft, walking away or Tab closes it, Tab elsewhere is the inventory; M6b: the table placed by the host in a
## session, a potion's USE a drink there; tests/test_net_potions.gd has the rest of the session's crafting).

const SessionHostScript := preload("res://net/session_host.gd")
const TICK: float = 1.0 / 60.0

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_recipes()
	_check_own_first()
	_check_ore_tells()
	_check_due_first()
	_check_craft_rules()
	_check_no_room()
	_check_unlock()
	_check_station_reach()
	_check_table_placement()
	_check_station_aim()
	_check_reserved_spots()
	_check_table_blocks()
	_check_opens_on()
	await _check_table_drawn()
	await _check_main_tab()
	await _check_session_table()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## Playtest 12-11 (craft-4): a panel opens on the row to make: the relic bench on the upgrade whose relic is in the bag (not on the torches it
## can also make), the alchemy table on the fine potion when the herbs are fine, the first row when nothing can be made.
func _check_opens_on() -> void:
	var panel: CraftingPanel = add_node(CraftingPanel.new()) as CraftingPanel
	var bench: Crafting.StationAt = Crafting.StationAt.new()
	bench.kind = Crafting.RELIC
	bench.rect = Rect2i(10, 10, 2, 1)
	var progress: WorldProgress = WorldProgress.new()
	progress.raise_altar()
	panel.progress = progress
	var relics: Inventory = inv_with([[Config.SAINT_RELIC, 1], [&"ingot_copper", 2], [&"planks", 2], [&"log", 3]])
	panel.open_for(bench, relics, "paladin")
	var r: Crafting.Recipe = panel.selected_recipe()
	check(r != null and r.upgrade == Config.ALTAR_UPGRADE2, "the relic bench opens on the saint's relic's upgrade: %s" % (r.id if r != null else "none"))
	progress.raise_altar()  # tier 2: that upgrade is done
	panel.open_for(bench, relics, "paladin")
	r = panel.selected_recipe()
	check(r != null and not r.is_upgrade() and Crafting.refusal(r, "paladin", relics, progress).is_empty(), "once it is done, a row it can make")
	var table: Crafting.StationAt = Crafting.StationAt.new()
	table.kind = Crafting.ALCHEMY
	table.rect = Rect2i(10, 10, 1, 1)
	var herbs: Inventory = inv_with([[&"wild_healing", 13, ItemDB.Grade.FINE]])
	panel.open_for(table, herbs, "herbalist")
	r = panel.selected_recipe()
	check(r != null and r.out_grade == ItemDB.Grade.FINE and r.output == &"potion_healing", "fine herbs: the fine potion's row")
	var none: Inventory = inv_with([[&"wild_healing", 1]])
	panel.open_for(table, none, "herbalist")
	check_eq(panel.selected, 0, "nothing to make: the first row")
	panel.close()


static func inv_with(items: Array) -> Inventory:
	var inv: Inventory = Inventory.new()
	for e: Array in items:
		var id: StringName = e[0]
		var n: int = e[1]
		var g: int = e[2] if e.size() > 2 else -1
		inv.add(id, n, g)
	return inv


## The whole inventory as text (slots and selection) to see that a refused craft changed nothing.
static func inv_text(inv: Inventory) -> String:
	return "%s | sel %d" % [inv.describe(), inv.selected]


## The anvil's panel begins with the player's own weapon, whatever he has, and ends with those that only others fight with; the rest stands as it stood, and no
## index moves.
## docs/gameplay-design.md §3.5: who had an ore knows its bar. The anvil shows him what it makes of that as it would once he had melted one: the same rows, his
## own weapon on top, which opens picked; it is made of the ore in one press. A bar he was given tells nothing of its ore.
func _check_ore_tells() -> void:
	check_eq([Crafting.ore_of(&"ingot_iron"), Crafting.ore_of(&"ingot_copper"), Crafting.ore_of(&"ingot_silver"), Crafting.ore_of(&"planks"), Crafting.ore_of(&"ore_iron")],
		[&"ore_iron", &"ore_copper", &"ore_silver", &"", &""], "the bars, and nothing else")
	for class_id: String in Config.CLASS_WEAPONS:
		for ores: Array in [[&"ore_iron"], [&"ore_iron", &"ore_copper"], [&"ore_iron", &"ore_copper", &"ore_silver"]]:
			var raw: Inventory = Inventory.new()
			var melted: Inventory = Inventory.new()
			for id: StringName in ([&"log", &"planks", &"stone_a"] as Array[StringName]):
				raw.note_seen(id)
				melted.note_seen(id)
			for id: StringName in ores:
				raw.note_seen(id)
				melted.note_seen(id)
				melted.note_seen(StringName(str(id).replace("ore_", "ingot_")))
			for kind: StringName in [Crafting.ANVIL, Crafting.WORKBENCH] as Array[StringName]:
				check_eq(Crafting.shown_recipes(kind, raw), Crafting.shown_recipes(kind, melted), "%s, %s, %s: no row more or less than with the bars" % [class_id, kind, ores])
		var first: Inventory = Inventory.new()
		first.add(&"planks", 4)
		first.add(&"ore_iron", 4)
		var panel: CraftingPanel = CraftingPanel.new()
		add_node(panel)
		var at: Crafting.StationAt = Crafting.StationAt.new()
		at.kind = Crafting.ANVIL
		panel.open_for(at, first, class_id)
		var own: Crafting.Recipe = Crafting.recipe(Main.weapon_wanted(first, class_id))
		if Crafting.unlocked(own, first):
			check(panel.recipes[0] == own and panel.selected_recipe() == own, "%s: his own on top, and picked (%s)" % [class_id, panel.recipes[0].id])
			check(Crafting.craft(own, class_id, first).ok() and first.count_of(own.output) == 1, "%s: made of the ore" % class_id)
		else:
			check(own.inputs.any(func(i: Crafting.Ingredient) -> bool: return i.item == &"ingot_copper"), "%s: %s waits for the copper" % [class_id, own.id])
		panel.close()
	var given: Inventory = Inventory.new()
	given.note_seen(&"ingot_iron")
	given.note_seen(&"planks")
	check(Crafting.unlocked(Crafting.recipe(&"sword_t1"), given) and not Crafting.unlocked(Crafting.recipe(&"ingot_iron"), given), "a bar he was given: the sword, not the melting")


func _check_own_first() -> void:
	var index: Array = Crafting.recipes().map(func(r: Crafting.Recipe) -> StringName: return r.id)
	var classes: Array[String] = [Thief.ID]
	classes.append_array(Config.CLASS_WEAPONS.keys())
	for class_id: String in classes:
		ItemDB.set_trial(class_id == Thief.ID)  # his blades are in the table for his trial only
		var orders: Array[Array] = []
		for rich: bool in [false, true]:
			var panel: CraftingPanel = CraftingPanel.new()
			add_node(panel)
			var inv: Inventory = Inventory.new()
			for r: Crafting.Recipe in Crafting.recipes_for(Crafting.ANVIL):
				for i: Crafting.Ingredient in r.inputs:
					for item: StringName in i.items():
						inv.seen[item] = true
			if rich:
				for item: StringName in [&"ingot_iron", &"planks", &"hide_fine", &"ingot_silver"] as Array[StringName]:
					inv.add(item, 12)
			var at: Crafting.StationAt = Crafting.StationAt.new()
			at.kind = Crafting.ANVIL
			panel.open_for(at, inv, class_id)
			orders.append(panel.recipes.map(func(r: Crafting.Recipe) -> StringName: return r.id))
			var own: int = 0
			while own < panel.recipes.size() and Gear.base(panel.recipes[own].output) == Combat.class_weapon(class_id):
				own += 1
			check(own == (2 if class_id == Thief.ID else 3) and not panel.recipes.slice(own).any(func(r: Crafting.Recipe) -> bool: return not r.is_repair() and Gear.base(r.output) == Combat.class_weapon(class_id)),
				"%s: his iron and his silver weapon first, and what that is forged to (%s)" % [class_id, orders[-1].slice(0, 4)])
			var rest: Array = Crafting.shown_recipes(Crafting.ANVIL, inv).map(func(r: Crafting.Recipe) -> StringName: return r.id)
			for id: StringName in orders[-1].slice(0, own):
				rest.erase(id)
			var others: Array = rest.filter(func(id: StringName) -> bool: return ["sword", "bow", "holy_light"].any(func(w: String) -> bool: return String(id).begins_with(w)))
			check_eq(others.size(), 6 if class_id in ["paladin", "archer", "cleric"] else 9, "%s: the three of each of the others" % class_id)
			rest = rest.filter(func(id: StringName) -> bool: return not others.has(id))
			check_eq(orders[-1].slice(own), rest + others, "%s: the tools and the armour as they stood, and the others' weapons last" % class_id)
		check_eq(orders[0], orders[1], "%s: the same order with the materials and without" % class_id)
	ItemDB.set_trial(false)
	check_eq(Crafting.recipes().map(func(r: Crafting.Recipe) -> StringName: return r.id), index, "a CRAFT's index means what it did")


## What the prompt beside the anvil counts is what its panel begins with (Gear.due): the most worn first, in their places while it is open, whatever is mended; a
## scratched piece stays down where it was. It opens on the first of them there is the material for.
func _check_due_first() -> void:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	for class_id: String in Config.CLASS_WEAPONS:
		var weapon: StringName = StringName("%s_t2" % Config.CLASS_WEAPONS[class_id])
		var orders: Array[Array] = []
		for worn: bool in [false, true]:
			for silver: int in [0, 12] as Array[int]:
				var inv: Inventory = Inventory.new()
				for r: Crafting.Recipe in Crafting.recipes_for(Crafting.ANVIL):
					for i: Crafting.Ingredient in r.inputs:
						for item: StringName in i.items():
							inv.seen[item] = true
				for pair: Array in [[weapon, 45], [&"armor_t2", 0], [&"hat_t2", 30], [&"sword_t1" if weapon != &"sword_t2" else &"bow_t1", 90]]:
					var id: StringName = pair[0]
					var left: int = pair[1]
					var s: ItemStack = ItemStack.new(Element.variant(id, Element.ALL[0]) if id == weapon else id, 1, 0)
					s.durability = s.max_durability() * (left if worn else 100) / 100
					inv.note_seen(id)
					if Gear.is_armor(id):
						inv.wear(s)
					else:
						inv.slots[inv.slots.find(null)] = s
				inv.add(&"ingot_iron", 6)
				inv.add(&"ingot_copper", 6)
				inv.add(&"ingot_silver", silver)
				var panel: CraftingPanel = CraftingPanel.new()
				add_node(panel)
				panel.open_for(at, inv, class_id)
				var ids: Callable = func() -> Array: return panel.recipes.map(func(r: Crafting.Recipe) -> StringName: return r.id)
				orders.append(ids.call())
				if not worn:
					check_eq(panel.rule_rect().size, Vector2i.ZERO, class_id + ": nothing to mend, no line")
					continue
				var label: String = "%s, %d silver" % [class_id, silver]
				var top: Array = [&"repair_armor_t2", &"repair_hat_t2", StringName("repair_%s" % weapon)]
				check(orders[-1].slice(0, 3) == top and Gear.to_repair(inv) == 3, "%s: the three he is told of, the broken one first (%s)" % [label, orders[-1].slice(0, 5)])
				check(orders[-1].slice(3).filter(func(id: StringName) -> bool: return String(id).begins_with("repair")).size() == 1, label + ": the scratched one among the rest")
				check_eq(orders[-1].slice(3).filter(func(id: StringName) -> bool: return not String(id).begins_with("repair")), orders[0], label + ": and the rest as without them")
				var on: Crafting.Recipe = panel.selected_recipe()
				if silver == 0:
					check(not on.is_repair() and (Gear.base(on.output) == Combat.class_weapon(class_id) or not Crafting.OTHERS_WEAPONS.has(Gear.base(on.output))), "%s: nothing to mend them with, and no other's weapon (%s)" % [label, on.id])
					continue
				check_eq(on.id, top[0], label + ": it opens on the first")
				check(panel.rule_rect().position.y == panel.row_rect(2).end.y and panel.rule_rect().end.y <= panel.row_rect(3).position.y, label + ": a line under the three, between two rows")
				panel.first = 3
				check_eq(panel.rule_rect().size, Vector2i.ZERO, label + ": rolled past them, none")
				panel.first = 0
				var before: Array = ids.call()
				var after: Array = []
				check(Crafting.craft(on, class_id, inv).ok(), "setup: mended")
				panel.refresh()
				after = ids.call()
				check(after == before and panel.selected == 0, label + ": mended, it keeps its place while the window is open")
				panel.close()
				panel.open_for(at, inv, class_id)
				var now: Array = ids.call()
				check(now.slice(0, 2) == top.slice(1) and not now.has(top[0]), "%s: the next time the other two (%s)" % [label, now.slice(0, 3)])


func _check_recipes() -> void:
	var all: Array[Crafting.Recipe] = Crafting.recipes().slice(0, 6)  # M7a: the workbench chain's come after (test_workbench.gd)
	check_eq(Crafting.recipes_for(Crafting.ALCHEMY).size(), 6, "six alchemy recipes: three potions x two grades")
	check_eq(Crafting.recipes().size(), 6 + Config.STATION_RECIPES.size() + Config.GEAR_REPAIR_MATERIAL.size()
		+ Config.BUILD_RECIPES.size() + Config.COLLECTION_RECIPES.size() + Config.GEAR_REPAIR_RARE.size() + Config.ALTAR_UPGRADE_RECIPES.size()
		+ Config.SILVER_RECIPES.size() + Config.GEAR_REPAIR_SILVER.size() + Config.ALTAR_UPGRADE2_RECIPES.size() + Config.ALTAR_UPGRADE3_RECIPES.size() + Config.FARM_RECIPES.size()
		+ Config.CIRCLE_RECIPES.size() + 13 * Element.ALL.size() + Config.DUST_RECIPES.size() + Config.CALL_RECIPES.size()  # R89: thirteen pieces of gear
		+ Config.HAT_RECIPES.size() + Config.GEAR_REPAIR_HAT.size() + Config.HAT_RECIPES.size() * Element.ALL.size() + Config.FOOD_RECIPES.size() + Config.VOWS.size() + Config.DAY_VOWS.size()
		+ 8 * Element.ALL.size()  # an element moved up: five weapons, two coats and a hat
		+ Config.SILVER_TOOL_RECIPES.size() + 8  # a rune stone into the five weapons, the two coats and the hat of the better gear
		+ Config.THIRD_RECIPES.size() + Config.THIRD_FORGES.size() * (2 + Element.ALL.size() + 1)  # the third dungeon's: forged, mended, enchanted, a rune stone in it
		+ 2 * (2 * (Config.CLASSES.size() + 2) + Config.CLASSES.size()),  # (and the third's) the elites' talents: two for each class's silver weapon, for the armour and for the hat; and the gleam of the name each class's goes by
		"M7a: after them the chain's recipes and the repairs (M7b: then the build pieces, the axe; M11b: then the snare, the rare armour and its repair; M12a: the altar upgrade; 2-3: the silver rows, their repairs, the second upgrade; the hats, their repairs, their elements)")
	var want: Dictionary[StringName, Array] = {  # id: [herb, potion, grade, herbalist only]
		&"potion_healing_common": [&"wild_healing", &"potion_healing", ItemDB.Grade.COMMON, not Config.COMMON_POTIONS_ANYONE],
		&"potion_healing_fine": [&"wild_healing", &"potion_healing", ItemDB.Grade.FINE, true],
		&"potion_buff_common": [&"wild_buff", &"potion_buff", ItemDB.Grade.COMMON, not Config.COMMON_POTIONS_ANYONE],
		&"potion_buff_fine": [&"wild_buff", &"potion_buff", ItemDB.Grade.FINE, true],
		&"potion_poison_common": [&"wild_poison", &"potion_poison", ItemDB.Grade.COMMON, true],
		&"potion_poison_fine": [&"wild_poison", &"potion_poison", ItemDB.Grade.FINE, true],
	}
	for r: Crafting.Recipe in all:
		if not check(want.has(r.id), "known recipe %s" % r.id):
			continue
		var w: Array = want[r.id]
		check_eq(r.station, Crafting.ALCHEMY, "%s at the alchemy table" % r.id)
		check_eq(r.inputs.size(), 1, "%s: one kind of input" % r.id)
		check_eq(r.inputs[0].item, w[0], "%s: from its herb" % r.id)
		check_eq(r.inputs[0].count, Config.POTION_HERBS, "%s: POTION_HERBS herbs" % r.id)
		check_eq(r.inputs[0].grade, w[2], "%s: herbs of that grade" % r.id)
		check_eq(r.output, w[1], "%s: makes its potion" % r.id)
		check_eq(r.out_count, 1, "%s: one potion" % r.id)
		check_eq(r.out_grade, w[2], "%s: the grade follows the herbs" % r.id)
		var only: bool = w[3]
		check_eq(r.classes.has("herbalist") and r.classes.size() == 1, only, "%s herbalist only (● §3.0)" % r.id)
		for c: String in Config.CLASSES:
			check_eq(r.allows(c), not only or c == "herbalist", "%s allowed for %s" % [r.id, c])
	check_eq(Crafting.recipes_for(Crafting.ALCHEMY).size(), 6, "the alchemy table has all six")
	check_eq(Crafting.recipes_for(&"alchemy").size(), 6, "M7a: no chain recipe at the alchemy table")
	check_eq(Crafting.station_kind(WorldData.PLACEABLE_ALCHEMY), Crafting.ALCHEMY, "the table is a station")
	for p: int in [WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_ALTAR, WorldData.PLACEABLE_SHRINE, WorldData.PLACEABLE_BAG]:
		check(Crafting.station_kind(p).is_empty(), "%s is no station" % WorldData.PLACEABLE_NAMES[p])


func _check_craft_rules() -> void:
	var r_heal: Crafting.Recipe = Crafting.recipe(&"potion_healing_common")
	var r_fine: Crafting.Recipe = Crafting.recipe(&"potion_healing_fine")
	var r_poison: Crafting.Recipe = Crafting.recipe(&"potion_poison_common")
	# Anyone: two COMMON herbs make one COMMON potion; they come from the last matching slot first.
	var inv: Inventory = inv_with([[&"sword", 1], [&"wild_healing", 3], [&"stone_a", 5]])
	inv.add(&"wild_healing", 99)  # tops up slot 1 to 99, the rest (3) to slot 3
	check_eq(inv.stack_at(3).count, 3, "setup: a second herb stack in slot 3")
	var o: Crafting.Outcome = Crafting.craft(r_heal, "miner", inv)
	check(o.ok(), "a miner brews a COMMON healing potion (%s)" % o.why)
	check_eq([o.item, o.count, o.grade], [&"potion_healing", 1, ItemDB.Grade.COMMON], "the outcome")
	check_eq(inv.count_of(&"wild_healing"), 100, "two herbs used")
	check_eq(inv.stack_at(3).count, 1, "taken from the last stack first (backpack before hotbar)")
	check_eq(inv.count_of(&"potion_healing", ItemDB.Grade.COMMON), 1, "one potion in")
	check_eq(inv.stack_at(4).id, &"potion_healing", "the potion went to the first empty slot (the hotbar)")
	# Missing inputs: nothing changes.
	var few: Inventory = inv_with([[&"wild_healing", 1]])
	var before: String = inv_text(few)
	check_eq(Crafting.craft(r_heal, "paladin", few).why, Crafting.WHY_MISSING, "one herb is not enough")
	check_eq(inv_text(few), before, "a refused craft changes nothing")
	# R83 (craft-4): FINE herbs do for a COMMON potion (the common ones taken first); COMMON herbs never make a FINE one.
	var fine: Inventory = inv_with([[&"wild_healing", 2, ItemDB.Grade.FINE]])
	check_eq(Crafting.refusal(r_heal, "paladin", fine), "", "FINE herbs make a COMMON potion")
	var mixed: Inventory = inv_with([[&"wild_healing", Config.POTION_HERBS, ItemDB.Grade.FINE], [&"wild_healing", 1]])
	check(Crafting.craft(r_heal, "paladin", mixed).ok() and mixed.count_of(&"wild_healing", ItemDB.Grade.COMMON) == 0
		and mixed.count_of(&"wild_healing", ItemDB.Grade.FINE) == 1, "the common herb goes first, then fine ones")
	check_eq(Crafting.refusal(r_fine, "herbalist", inv_with([[&"wild_healing", 4]])), Crafting.WHY_MISSING,
		"COMMON herbs do not make a FINE potion")
	# ● §3.0: FINE potions are the herbalist's even with FINE herbs in hand (given, dropped by a herbalist).
	before = inv_text(fine)
	check_eq(Crafting.craft(r_fine, "cleric", fine).why, Crafting.WHY_CLASS, "a cleric may not brew a FINE potion")
	check_eq(inv_text(fine), before, "nothing used")
	var made: Crafting.Outcome = Crafting.craft(r_fine, "herbalist", fine)
	check(made.ok() and made.grade == ItemDB.Grade.FINE and fine.count_of(&"wild_healing") == 0,
		"the herbalist brews the FINE one (%s)" % made.why)
	# With both grades held (the COMMON ones in a later slot, taken first otherwise) the FINE ones are used.
	var both: Inventory = inv_with([[&"wild_healing", 2, ItemDB.Grade.FINE], [&"wild_healing", 5]])
	check(Crafting.craft(r_fine, "herbalist", both).ok(), "a FINE potion with COMMON herbs held too")
	check_eq([both.count_of(&"wild_healing", ItemDB.Grade.FINE), both.count_of(&"wild_healing", ItemDB.Grade.COMMON)], [0, 5], "the FINE herbs used")
	# ● §3.0: the status (poison) potion is the herbalist's at any grade.
	var tox: Inventory = inv_with([[&"wild_poison", 2]])
	check_eq(Crafting.craft(r_poison, "paladin", tox).why, Crafting.WHY_CLASS, "a paladin may not brew poison")
	check(Crafting.craft(r_poison, "herbalist", tox).ok(), "the herbalist brews COMMON poison")
	# PROVISIONAL Config.COMMON_POTIONS_ANYONE: the COMMON buff potion for anyone.
	var buff: Inventory = inv_with([[&"wild_buff", 2]])
	check_eq(Crafting.craft(Crafting.recipe(&"potion_buff_common"), "archer", buff).ok(), Config.COMMON_POTIONS_ANYONE,
		"an archer brews the COMMON buff potion (Config.COMMON_POTIONS_ANYONE)")
	check_eq(Crafting.craft(null, "herbalist", buff).why, Crafting.WHY_BAD_RECIPE, "no recipe")
	# Potions stack to Config.STACK_POTION.
	var many: Inventory = inv_with([[&"wild_healing", 2 * (Config.STACK_POTION + 1)]])
	for i: int in Config.STACK_POTION + 1:
		Crafting.craft(r_heal, "miner", many)
	check_eq(many.count_of(&"potion_healing"), Config.STACK_POTION + 1, "eleven potions")
	var biggest: int = 0
	for i2: int in many.size():
		if many.stack_at(i2) != null and many.stack_at(i2).id == &"potion_healing":
			biggest = maxi(biggest, many.stack_at(i2).count)
	check_eq(biggest, Config.STACK_POTION, "a full potion stack is STACK_POTION")


func _check_no_room() -> void:
	var r_heal: Crafting.Recipe = Crafting.recipe(&"potion_healing_common")
	# Every slot full, the herbs in a stack of 5: taking two frees no slot, so the potion has no room.
	var full: Inventory = Inventory.new()
	full.add(&"wild_healing", 5)
	for i: int in Config.INVENTORY_SLOTS - 1:
		full.add(&"sword" if i % 2 == 0 else &"bow", 1)
	check_eq(full.free_slots(), 0, "setup: full")
	var before: String = inv_text(full)
	check_eq(Crafting.craft(r_heal, "miner", full).why, Crafting.WHY_NO_ROOM, "no room for the potion: refused")
	check_eq(inv_text(full), before, "and nothing used (atomic)")
	# The same with a stack of exactly two herbs: using them frees the slot the potion goes into.
	var tight: Inventory = Inventory.new()
	tight.add(&"wild_healing", 2)
	for i2: int in Config.INVENTORY_SLOTS - 1:
		tight.add(&"sword", 1)
	var o: Crafting.Outcome = Crafting.craft(r_heal, "miner", tight)
	check(o.ok() and tight.stack_at(0) != null and tight.stack_at(0).id == &"potion_healing",
		"the slot the herbs leave takes the potion (%s)" % o.why)
	# A potion stack with room takes it even when no slot is free.
	var stacked: Inventory = Inventory.new()
	stacked.add(&"potion_healing", 1, ItemDB.Grade.COMMON)
	stacked.add(&"wild_healing", 5)
	for i3: int in Config.INVENTORY_SLOTS - 2:
		stacked.add(&"sword", 1)
	check(Crafting.craft(r_heal, "miner", stacked).ok() and stacked.count_of(&"potion_healing") == 2,
		"a full inventory with a potion stack that has room")


func _check_unlock() -> void:
	var inv: Inventory = Inventory.new()
	var shown: Array[Crafting.Recipe] = Crafting.shown_recipes(Crafting.ALCHEMY, inv)
	if Config.RECIPES_UNLOCK_ON_FIRST_GET:
		check_eq(shown.size(), 0, "an empty inventory has unlocked no recipe (○ §3.5)")
		inv.add(&"wild_buff", 1)
		shown = Crafting.shown_recipes(Crafting.ALCHEMY, inv)
		check_eq(shown.size(), 2, "one buff herb unlocks both buff recipes (any grade)")
		check(shown[0].output == &"potion_buff" and shown[1].output == &"potion_buff", "the buff ones")
		inv.remove(0, 1)
		check_eq(Crafting.shown_recipes(Crafting.ALCHEMY, inv).size(), 2, "still unlocked after the herb is gone")
		check_eq(Crafting.refusal(Crafting.recipe(&"potion_healing_common"), "miner", inv), Crafting.WHY_LOCKED,
			"a locked recipe is refused")
		inv.add(&"wild_healing", 1, ItemDB.Grade.FINE)
		inv.add(&"wild_poison", 1)
		var ids: Array[StringName] = []
		for r: Crafting.Recipe in Crafting.shown_recipes(Crafting.ALCHEMY, inv):
			ids.append(r.id)
		check_eq(ids, [&"potion_healing_common", &"potion_healing_fine", &"potion_buff_common", &"potion_buff_fine",
			&"potion_poison_common", &"potion_poison_fine"] as Array[StringName], "all six in panel order")
		check(not inv.has_seen(&"potion_healing"), "seen only what was added")
		check(Crafting.copy_of(inv).has_seen(&"wild_poison"), "a trial copy knows what was seen")
	else:
		check_eq(shown.size(), 6, "the unlock switch is off: every recipe shows")


func _check_station_reach() -> void:
	var d: WorldData = WorldData.new(Vector2i(30, 20))
	d.put_placeable(Rect2i(10, 10, 3, 1), WorldData.PLACEABLE_ALCHEMY)
	var reach: int = Config.STATION_REACH_TILES
	var near: int = 0
	var far: int = 0
	for y: int in range(4, 17):
		for x: int in range(3, 20):
			var c: Vector2i = Vector2i(x, y)
			if Movement.is_blocked(d, c):
				continue
			var at: Crafting.StationAt = Crafting.station_near(d, Arena.spawn_feet(c))
			var want: bool = Crafting.tiles_to(c, Rect2i(10, 10, 3, 1)) <= reach
			if want:
				near += 1
			else:
				far += 1
			if not check_eq(at != null, want, "tile %s at the table: %s" % [c, want]):
				return
			if at != null:
				check(at.kind == Crafting.ALCHEMY and at.rect == Rect2i(10, 10, 3, 1), "the table's footprint")
	check(near > 20 and far > 100, "tiles near / far (%d / %d)" % [near, far])
	# Two tables: the nearer one.
	d.put_placeable(Rect2i(16, 10, 3, 1), WorldData.PLACEABLE_ALCHEMY)
	var mid: Crafting.StationAt = Crafting.station_near(d, Arena.spawn_feet(Vector2i(15, 11)))
	check(mid != null and mid.rect.position == Vector2i(16, 10), "the nearer of two tables")
	check(Crafting.still_at(d, Arena.spawn_feet(Vector2i(15, 11)), mid), "still at it")
	check(not Crafting.still_at(d, Arena.spawn_feet(Vector2i(25, 11)), mid), "walked away")
	d.put_placeable(Rect2i(16, 10, 3, 1), WorldData.PLACEABLE_NONE)
	check(not Crafting.still_at(d, Arena.spawn_feet(Vector2i(15, 11)), mid), "that table gone")
	check(Crafting.station_near(null, Vector2.ZERO) == null, "no data")
	# M6-fix: a footprint of any size within reach counts (M6b's window was sized for 3 tiles and looked only at the
	# top-left tile: a 5-wide one 2 tiles off its east end was missed).
	var wide: WorldData = WorldData.new(Vector2i(30, 20))
	wide.put_placeable(Rect2i(10, 10, 5, 1), WorldData.PLACEABLE_ALCHEMY)
	var east: Vector2 = Arena.spawn_feet(Vector2i(16, 10))
	var w_at: Crafting.StationAt = Crafting.station_near(wide, east)
	check(w_at != null and w_at.rect == Rect2i(10, 10, 5, 1), "a 5-tile footprint, the feet 2 tiles off its east end: at it")
	check(Crafting.station_near(wide, Arena.spawn_feet(Vector2i(17, 10))) == null, "3 tiles off: not")
	# station_of_kind_near: only that kind (the host's CRAFT check: the recipe's station, whatever is nearer).
	check(Crafting.station_of_kind_near(wide, east, Crafting.ALCHEMY) != null, "of its kind: found")
	check(Crafting.station_of_kind_near(wide, east, &"anvil") == null, "of another kind: none")
	# Two as near: the first footprint row by row; still_at stays with the one the panel opened at.
	var two: WorldData = WorldData.new(Vector2i(30, 20))
	two.put_placeable(Rect2i(10, 10, 3, 1), WorldData.PLACEABLE_ALCHEMY)
	two.put_placeable(Rect2i(14, 10, 3, 1), WorldData.PLACEABLE_ALCHEMY)
	var between: Vector2 = Arena.spawn_feet(Vector2i(13, 11))
	var first: Crafting.StationAt = Crafting.station_near(two, between)
	check(first != null and first.rect.position == Vector2i(10, 10), "two tables as near: the first row by row")
	var opened: Crafting.StationAt = Crafting.station_near(two, Arena.spawn_feet(Vector2i(17, 11)))
	check(opened != null and opened.rect.position == Vector2i(14, 10), "the east one from its east side")
	check(Crafting.still_at(two, between, opened), "still at the east one where the west one is as near")
	check(not Crafting.still_at(two, Arena.spawn_feet(Vector2i(10, 12)), opened), "away from it (at the west one): not")
	var moved: Crafting.StationAt = Crafting.StationAt.new()
	moved.kind = opened.kind
	moved.rect = opened.rect
	moved.map = Config.MAP_DUNGEON
	check(not Crafting.still_at(two, between, moved), "another map: not")


## playtest (craft-2): a station aimed east or west of the feet goes down beside them, away from them (WorldItems.place_rect_from), not over
## the placer (WHY_BODY "누가 서 있습니다" before, alone in the field); its own feet still under it are WHY_SELF, someone else's WHY_BODY;
## the start village's ground is WHY_VILLAGE (the same refusal as before, its own words).
func _check_station_aim() -> void:
	var feet: Vector2 = Arena.spawn_feet(Vector2i(10, 10))
	var rows: Array = [[&"workbench", Vector2i(11, 10), Rect2i(11, 10, 3, 1)], [&"workbench", Vector2i(9, 10), Rect2i(7, 10, 3, 1)],
		[&"anvil", Vector2i(11, 10), Rect2i(11, 10, 2, 1)], [&"anvil", Vector2i(9, 10), Rect2i(8, 10, 2, 1)],
		[&"workbench", Vector2i(10, 11), Rect2i(9, 11, 3, 1)], [&"workbench", Vector2i(11, 11), Rect2i(10, 11, 3, 1)]]
	for row: Array in rows:
		var id: StringName = row[0]
		var c: Vector2i = row[1]
		var want: Rect2i = row[2]
		var value: int = ItemDB.get_def(id).place
		check_eq(WorldItems.place_rect_from(value, c, feet), want, "%s aimed at %s: its footprint" % [id, c])
		var d: WorldData = WorldData.new(Vector2i(30, 20))
		d.map_id = Config.MAP_DUNGEON
		var o: WorldItems.Outcome = WorldItems.place(d, feet, inv_with([[id, 1]]), 0, c)
		if check(o.ok(), "%s aimed at %s from the feet beside it: placed (%s)" % [id, c, o.why]):
			for e: EditLog.WorldEdit in o.edits:
				EditLog.apply_to_data(d, e)
			check_eq(d.footprints(value), [want] as Array[Rect2i], "%s aimed at %s: where it stands" % [id, c])
	# Standing at the east edge of the feet tile, the feet box reaches into the next tile: aimed east, only the placer is under it.
	var edge: Vector2 = Vector2(10 * Config.TILE + Config.TILE - 2, feet.y)
	var d2: WorldData = WorldData.new(Vector2i(30, 20))
	d2.map_id = Config.MAP_DUNGEON
	check_eq(WorldItems.place(d2, edge, inv_with([[&"workbench", 1]]), 0, Vector2i(11, 10)).why, WorldItems.WHY_SELF,
		"the placer's own feet under it: step back")
	var other: Array[Vector2] = [Arena.spawn_feet(Vector2i(12, 10))]
	check_eq(WorldItems.place(d2, feet, inv_with([[&"workbench", 1]]), 0, Vector2i(11, 10), other).why, WorldItems.WHY_BODY,
		"someone else under it: someone stands there")
	check_eq(WorldItems.place_refusal(d2, edge, WorldData.PLACEABLE_WORKBENCH, Vector2i(11, 10)), WorldItems.WHY_SELF,
		"the dry run says the same")
	# The start village's ground: refused as before (nothing goes there, ● R68), now saying so.
	for p: int in [WorldData.PLACEABLE_VILLAGE_FLOOR, WorldData.PLACEABLE_VILLAGE, WorldData.PLACEABLE_VILLAGE_WATER]:
		var v: WorldData = WorldData.new(Vector2i(30, 20))
		v.map_id = Config.MAP_SURFACE
		v.set_value(WorldData.Layer.PLACEABLE, Vector2i(10, 11), p)
		var inv: Inventory = inv_with([[&"workbench", 1], [&"torch", 1]])
		check_eq(WorldItems.place(v, feet, inv, 0, Vector2i(10, 11)).why, WorldItems.WHY_VILLAGE, "a station on %s" % WorldData.PLACEABLE_NAMES[p])
		check_eq(WorldItems.place(v, feet, inv, 1, Vector2i(10, 11)).why, WorldItems.WHY_VILLAGE, "a torch on %s" % WorldData.PLACEABLE_NAMES[p])
		check_eq(inv.count_of(&"workbench") + inv.count_of(&"torch"), 2, "nothing used on %s" % WorldData.PLACEABLE_NAMES[p])


func _check_table_placement() -> void:
	var d: WorldData = WorldData.new(Vector2i(30, 20))
	d.map_id = Config.MAP_DUNGEON
	var feet: Vector2 = Arena.spawn_feet(Vector2i(10, 10))
	var inv: Inventory = inv_with([[&"alchemy_table", 3]])
	check_eq(WorldItems.placeable_in(inv, 0), WorldData.PLACEABLE_ALCHEMY, "the item puts the table down")
	check_eq(WorldItems.place_rect(WorldData.PLACEABLE_ALCHEMY, Vector2i(10, 11)), Rect2i(9, 11, 3, 1),
		"the target tile is the middle of the footprint's bottom row")
	check_eq(WorldItems.place_rect(WorldData.PLACEABLE_TORCH, Vector2i(10, 11)), Rect2i(10, 11, 1, 1), "a torch: its tile")
	# playtest (craft-2): aimed east the footprint no longer covers the placer's own feet tile (centred on the target it did: WHY_BODY); it
	# starts at the target and runs east (_check_station_aim).
	var east_d: WorldData = WorldData.new(Vector2i(30, 20))
	east_d.map_id = Config.MAP_DUNGEON
	var east: WorldItems.Outcome = WorldItems.place(east_d, feet, inv_with([[&"alchemy_table", 1]]), 0, Vector2i(11, 10))
	check(east.ok() and east.edits.size() == 3 and east.edits[0].cell == Vector2i(11, 10),
		"aimed east of the feet: placed east of them (%s)" % east.why)
	check_eq(WorldItems.place(d, feet, inv, 0, Vector2i(10, 13)).why, WorldItems.WHY_REACH, "out of reach")
	check_eq(WorldItems.place(d, Arena.spawn_feet(Vector2i(1, 10)), inv, 0, Vector2i(0, 11)).why, WorldItems.WHY_OUTSIDE,
		"a footprint off the map's edge")
	var wall_at: WorldData = WorldData.new(Vector2i(30, 20))
	wall_at.set_value(WorldData.Layer.WALL, Vector2i(11, 11), Walls.pack(Walls.KIND_ROCK, 0))
	check_eq(WorldItems.place(wall_at, feet, inv, 0, Vector2i(10, 11)).why, WorldItems.WHY_NOT_OPEN, "a wall in the footprint")
	var plant: WorldData = WorldData.new(Vector2i(30, 20))
	plant.set_value(WorldData.Layer.VEGETATION, Vector2i(9, 11), WorldItems.value_of(&"wild_buff"))
	check_eq(WorldItems.place(plant, feet, inv, 0, Vector2i(10, 11)).why, WorldItems.WHY_NOT_OPEN, "a gatherable in it")
	var dropped: WorldData = WorldData.new(Vector2i(30, 20))
	var dr: WorldData.Drop = WorldData.Drop.new(1, &"stone_a", 2, 0, Vector2i(11 * 16 + 8, 11 * 16 + 8))
	dropped.drops[dr.id] = dr
	check_eq(WorldItems.place(dropped, feet, inv, 0, Vector2i(10, 11)).why, WorldItems.WHY_NOT_OPEN,
		"a drop under it (it could not be picked up)")
	var other: Array[Vector2] = [Arena.spawn_feet(Vector2i(11, 11))]
	check_eq(WorldItems.place(d, feet, inv, 0, Vector2i(10, 11), other).why, WorldItems.WHY_BODY, "not on someone else")
	var aside: Array[Vector2] = [Arena.spawn_feet(Vector2i(13, 11))]
	var o: WorldItems.Outcome = WorldItems.place(d, feet, inv, 0, Vector2i(10, 11), aside)
	check(o.ok() and o.edits.size() == 3, "south of the feet, someone beside it: placed (%s)" % o.why)
	for e: EditLog.WorldEdit in o.edits:
		EditLog.apply_to_data(d, e)
	check_eq(d.footprints(WorldData.PLACEABLE_ALCHEMY), [Rect2i(9, 11, 3, 1)] as Array[Rect2i], "its footprint")
	check_eq(inv.count_of(&"alchemy_table"), 2, "one used")
	# Never touching another table (footprint_at would merge them): one tile between is needed.
	var near_feet: Vector2 = Arena.spawn_feet(Vector2i(13, 10))
	check_eq(WorldItems.place(d, near_feet, inv, 0, Vector2i(13, 11)).why, WorldItems.WHY_TOO_CLOSE, "right beside it")
	check_eq(WorldItems.place(d, Arena.spawn_feet(Vector2i(13, 11)), inv, 0, Vector2i(13, 12)).why, WorldItems.WHY_TOO_CLOSE,
		"diagonally touching")
	var two_off: Vector2 = Arena.spawn_feet(Vector2i(14, 10))
	var ok2: WorldItems.Outcome = WorldItems.place(d, two_off, inv, 0, Vector2i(14, 11))
	check(ok2.ok(), "one tile apart: placed (%s)" % ok2.why)
	check_eq(WorldItems.place(d, feet, inv, 0, Vector2i(10, 11)).why, WorldItems.WHY_NOT_OPEN, "not on a table")
	# The torch is unchanged by M6a: one tile, does not block, may stand next to a table.
	var t_inv: Inventory = inv_with([[&"torch", 2]])
	var t: WorldItems.Outcome = WorldItems.place(d, feet, t_inv, 0, Vector2i(11, 10))
	check(t.ok() and t.edits.size() == 1, "a torch beside the table and on the placer's side (%s)" % t.why)


## M6-fix: a table may not cover a feet point where players appear without walking there (WorldItems.reserved_feet,
## WHY_RESERVED): the arrival below the way in on each map (seed 1: the surface entrance, the dungeon's exit stairs)
## and the altar's nine spawn slots. For each point, every footprint that covers its feet box, tried by a placer on
## each free tile next to the target: some refused as reserved, none placed. Before, a table went down on the
## dungeon's arrival and on every spawn slot (the player who then arrived stood inside it).
func _check_reserved_spots() -> void:
	var surface: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var dungeon: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var on_surface: Array[Vector2] = WorldItems.reserved_feet(surface)
	var below: Array[Vector2] = WorldItems.reserved_feet(dungeon)
	check_eq(on_surface.size(), 1 + Config.SPAWN_SLOTS.size(), "surface: the arrival below the entrance and the spawn slots")
	check_eq(below.size(), 1, "dungeon: the arrival below the exit stairs")
	if on_surface.is_empty() or below.is_empty():
		return
	check_eq(on_surface[0], DungeonGen.arrival_below(SurfaceGen.entrance_rect(surface)), "the surface's arrival point")
	check_eq(on_surface[1], surface.altar_center_px() + Vector2(Config.SPAWN_SLOTS[0]), "spawn slot 0 (GameWorld.spawn_point)")
	check_eq(below[0], DungeonGen.arrival_point(dungeon), "the dungeon's arrival point")
	check(WorldItems.reserved_feet(WorldData.new(Vector2i(30, 20))).is_empty(), "a map with no way in and no altar: none")
	var inv: Inventory = inv_with([[&"alchemy_table", 1]])
	var bad: PackedStringArray = []
	var points: int = 0
	var refused: int = 0
	for d: WorldData in [surface, dungeon]:
		for r: Vector2 in WorldItems.reserved_feet(d):
			points += 1
			if not Movement.can_stand(d, r):
				bad.append("%s %s: cannot stand there" % [Config.MAP_NAMES[d.map_id], r])
				continue
			var box: Rect2 = Movement.feet_box(r)
			var f: Vector2i = Aim.feet_cell(r)
			var reserved: int = 0
			for ty: int in range(f.y - 1, f.y + 2):
				for tx: int in range(f.x - 2, f.x + 3):
					var t: Vector2i = Vector2i(tx, ty)
					var rect: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_ALCHEMY, t)
					var px: Rect2 = Rect2(Vector2(rect.position * Config.TILE), Vector2(rect.size * Config.TILE))
					if not px.intersects(box):
						continue
					for o: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1),
							Vector2i(-1, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
						var pf: Vector2 = Arena.spawn_feet(t + o)
						if px.intersects(Movement.feet_box(pf)) or not Movement.can_stand(d, pf):
							continue
						var why: String = WorldItems.place(d, pf, inv, 0, t).why
						if why == WorldItems.WHY_RESERVED:
							reserved += 1
						elif why.is_empty():
							bad.append("%s %s: placed on target %s" % [Config.MAP_NAMES[d.map_id], r, t])
			if reserved == 0:
				bad.append("%s %s: no try refused as reserved" % [Config.MAP_NAMES[d.map_id], r])
			refused += reserved
	check(bad.is_empty() and points == 11, "every point where players appear (%d) kept clear: %d tries refused as reserved, none placed %s" % [
		points, refused, bad])
	check_eq(inv.count_of(&"alchemy_table"), 1, "nothing used")
	# Two tiles south of the dungeon's arrival (its feet clear) the same table goes down.
	var arrive: Vector2i = Aim.feet_cell(below[0])
	var near_ok: WorldItems.Outcome = WorldItems.place(dungeon, Arena.spawn_feet(arrive + Vector2i(0, 1)), inv, 0, arrive + Vector2i(0, 2))
	check(near_ok.ok(), "two tiles south of the arrival: placed (%s)" % near_ok.why)


func _check_table_blocks() -> void:
	var d: WorldData = WorldData.new(Vector2i(30, 20))
	d.map_id = Config.MAP_DUNGEON
	d.put_placeable(Rect2i(9, 11, 3, 1), WorldData.PLACEABLE_ALCHEMY)
	check(WorldData.placeable_blocks(WorldData.PLACEABLE_ALCHEMY), "the table blocks")
	for x: int in range(9, 12):
		check(Movement.is_blocked(d, Vector2i(x, 11)) and Combat.blocks_line(d, Vector2i(x, 11)), "tile %d,11 blocks" % x)
	check(not Movement.is_blocked(d, Vector2i(10, 10)), "the tile behind it does not (its art stands over it)")
	# Walking south into it stops flush on its top edge; a shot stops on it.
	var p: PlayerSim = PlayerSim.new()
	p.pos = Arena.spawn_feet(Vector2i(10, 9))
	for t: int in 60:
		p.step(d, Vector2i(0, 1), -1, -1, Vector2i.ZERO, TICK)
	check_eq(p.pos.y, 11.0 * Config.TILE, "walking south stops flush against it")
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(10, 14)))
	var shooter: Player = Player.new()
	_nodes.append(shooter)
	shooter.setup(d, "archer", Arena.spawn_feet(Vector2i(10, 8)))
	a.player_attack(shooter, &"bow", Combat.aim_code(Vector2(0, 1)))
	var none: Array[Player] = []
	for t2: int in 60:
		a.step(none)
	check(a.stat("shot_wall") == 1 and h.hp == Config.HERETIC_HP, "an arrow stops on the table")


func _check_table_drawn() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	var feet: Vector2 = world.data.altar_center_px() + Vector2(0, 80)
	var inv: Inventory = inv_with([[&"alchemy_table", 1]])
	var o: WorldItems.Outcome = WorldItems.place(world.data, feet, inv, 0, Aim.feet_cell(feet) + Vector2i(0, 1))
	if not check(o.ok(), "placed south of the altar (%s)" % o.why):
		return
	for e: EditLog.WorldEdit in o.edits:
		world.apply_edit(e)
	var rect: Rect2i = world.data.footprints(WorldData.PLACEABLE_ALCHEMY)[0]
	var node: Node2D = world.fixtures.nodes.get(rect.position, null)
	if not check(node != null, "the table is drawn"):
		return
	check_eq(node.position, FixtureView.foot_of(rect), "sorted at its footprint's bottom edge")
	var sprite: Sprite2D = node.get_node(^"Sprite") as Sprite2D
	check(sprite.texture == FixtureView.FABLE_FURNITURE[WorldData.PLACEABLE_ALCHEMY], "the alchemy table's picture")
	var top_left: Vector2 = node.position + sprite.position
	check_eq(Vector2i(top_left), FixtureView.table_origin(rect), "its art centred on the footprint")
	check_eq(int(top_left.y) + FixtureView.FURNITURE_BOTTOM_ROW, rect.end.y * Config.TILE - 1, "its opaque bottom row on the footprint's bottom")
	check_eq(world.fixtures.verify()["mismatches"], 0, "fixture view = data")
	check(node.get_parent() == world.entities, "y-sorted with the characters")


## main.tscn offline: put the table down, Tab at it opens the panel, keys and a click craft, it closes.
func _check_main_tab() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	if not check(p != null and p.potions_on, "main has an offline player with potions on"):
		return
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	# Tab away from any station: the inventory (M2a).
	main.toggle_tab()
	check(main.hud.open and not main.crafting_open(), "Tab with no station: the inventory")
	main.toggle_tab()
	check(not main.hud.open, "Tab again hides it")
	# The table goes down south of the player (a click with it selected).
	var feet: Vector2 = main.world.data.altar_center_px() + Vector2(0, 80)
	p.teleport(feet)
	p.inventory.add(&"alchemy_table", 1)
	var slot: int = 0
	for i: int in p.inventory.hotbar_size:
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == &"alchemy_table":
			slot = i
	p.inventory.select(slot)
	var south: Vector2 = feet + Vector2(0, 16)
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, south, true, true, true, TICK)
	var rects: Array[Rect2i] = main.world.data.footprints(WorldData.PLACEABLE_ALCHEMY)
	if not check_eq(rects.size(), 1, "a click put the table down"):
		return
	check(main.world.fixtures.nodes.has(rects[0].position), "and it is drawn")
	# Tab at it: the crafting panel (and the inventory), the player stands.
	main.toggle_tab()
	check(main.crafting_open() and main.hud.open and p.ui_locked, "Tab at the table: crafting panel open, the player stands")
	check_eq(main.hud.crafting.recipes.size(), 0 if Config.RECIPES_UNLOCK_ON_FIRST_GET else 6, "nothing unlocked yet")
	p.inventory.add(&"wild_healing", 5)
	p.inventory.add(&"wild_poison", 2)
	check_eq(main.hud.crafting.recipes.size(), 4, "the herbs unlocked four (the panel follows the inventory)")
	var before: Vector2 = p.sim_position
	for t: int in 20:
		p.begin_tick()
		p.tick_controls(Vector2i(1, 0), south, true, true, true, TICK, true, true, true)
		main.step_combat(TICK)
	check_eq(p.sim_position, before, "no walking, dashing or using while the panel is open")
	check_eq(p.action_anim, -1, "no action")
	# Keys: S moves down a row, Space crafts the selected one (the paladin: COMMON healing only).
	main._crafting_input(_action_event(&"move_down"))
	check_eq(main.hud.crafting.selected, 1, "S: the next row")
	main._crafting_input(_action_event(&"move_up"))
	_key(main, KEY_SPACE)
	check_eq(p.inventory.count_of(&"potion_healing", ItemDB.Grade.COMMON), 1, "Space crafts the selected row")
	check_eq(p.inventory.count_of(&"wild_healing"), 3, "two herbs used")
	main.hud.crafting.selected = 2  # poison, the herbalist's
	_key(main, KEY_ENTER)
	check_eq(p.inventory.count_of(&"potion_poison"), 0, "the paladin may not brew poison")
	check_eq(p.inventory.count_of(&"wild_poison"), 2, "nothing used")
	# A click on the first row crafts it.
	var row: Rect2i = main.hud.crafting.row_rect(0)
	check_eq(main.hud.crafting.click_at(Vector2(row.get_center())), 0, "a click on row 1")
	check_eq(p.inventory.count_of(&"potion_healing", ItemDB.Grade.COMMON), 2, "the click crafted it")
	check_eq(main.hud.crafting.click_at(Vector2(main.hud.crafting.panel_rect().position) - Vector2(10, 10)), -1,
		"a click outside the panel crafts nothing")
	_check_f(main)
	# Tab closes it; the player walks again.
	main._crafting_input(_action_event(&"toggle_inventory"))
	check(not main.crafting_open() and not main.hud.open and not p.ui_locked, "Tab closes the panel")
	# Walking away (reach) closes it.
	main.toggle_tab()
	check(main.crafting_open(), "open again")
	p.teleport(feet + Vector2(0, -16 * (Config.STATION_REACH_TILES + 3)))
	main._physics_process(TICK)
	check(not main.crafting_open() and not p.ui_locked, "too far from the table: closed")
	main.toggle_tab()
	check(main.hud.open and not main.crafting_open(), "Tab there: the inventory")
	main.toggle_tab()
	# playtest2 base-2: a blow (the flinch) closes it, the hand panel too, so the move keys walk out of a fire again.
	p.teleport(feet)
	main.toggle_tab()
	check(main.crafting_open() and p.ui_locked, "setup: open at the table")
	p.take_hit(5)
	main._physics_process(TICK)
	check(not main.crafting_open() and not p.ui_locked, "a blow: closed, the player walks again")
	for t2: int in Config.HURT_INVULN_TICKS + 2:
		main._physics_process(TICK)
	p.inventory.add(&"stone_a", 1)  # the axe's recipe: something for the hand panel
	main.toggle_hand()
	check(main.crafting_open() and p.ui_locked, "setup: the hand panel open")
	p.take_hit(5)
	main._physics_process(TICK)
	check(not main.crafting_open() and not p.ui_locked, "a blow: the hand panel closed too")
	for t3: int in Config.HURT_INVULN_TICKS + 2:
		main._physics_process(TICK)
	# Review (12-12): the collection panel holds the move keys too: a blow closes it.
	main.toggle_collection()
	check(main.collection_open() and p.ui_locked, "setup: the collection open")
	p.take_hit(5)
	main._physics_process(TICK)
	check(not main.collection_open() and not p.ui_locked, "a blow: the collection closed too")
	for t4: int in Config.HURT_INVULN_TICKS + 2:
		main._physics_process(TICK)
	# Going down closes it.
	main.toggle_tab()
	p.take_hit(Config.PLAYER_HP_MAX)
	main._physics_process(TICK)
	check(not main.crafting_open(), "down: closed")
	_check_main_aimed_station(main)


## playtest2 base-6: between a workbench and an anvil one free tile apart, Tab opens the aimed one (in reach), not the one a pixel nearer,
## and the prompt names the station Tab opens.
func _check_main_aimed_station(main: Main) -> void:
	var p: Player = main.player
	p.respawn_vitals()  # up again after the check before
	var d: WorldData = main.world.data
	var c: Vector2i = Aim.feet_cell(d.altar_center_px()) + Vector2i(0, 9)
	for x: int in range(c.x - 2, c.x + 4):
		d.put_placeable(Rect2i(x, c.y, 1, 1), WorldData.PLACEABLE_NONE)
	d.put_placeable(Rect2i(c.x + 1, c.y, 3, 1), WorldData.PLACEABLE_WORKBENCH)
	d.put_placeable(Rect2i(c.x - 2, c.y, 2, 1), WorldData.PLACEABLE_ANVIL)
	var feet: Vector2 = Arena.spawn_feet(c) + Vector2(4, 0)  # a little nearer the workbench
	p.teleport(feet)
	var tab: String = GameSettings.action_label(&"toggle_inventory")
	var f: String = GameSettings.action_label(&"interact")
	for row: Array in [[Vector2(-16, 0), Crafting.ANVIL], [Vector2(16, 0), Crafting.WORKBENCH]]:
		var to: Vector2 = row[0]
		var kind: StringName = row[1]
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, feet + to, true, false, false, TICK)
		check_eq(main.prompt_for(p), PackedStringArray([f, "제작 · " + NamesKo.item(Crafting.station_icon(kind))]),
			"aimed at the %s: the prompt names it (R82: F opens it too)" % kind)
		main.toggle_tab()
		check(main.crafting_open() and main.hud.crafting.station.kind == kind, "aimed at the %s: Tab opens it (%s)" % [kind,
			main.hud.crafting.station.kind if main.crafting_open() else &"none"])
		main.close_crafting()
		check(main.pick_up() and main.crafting_open() and main.hud.crafting.station.kind == kind,
			"R82 (craft-5): aimed at the %s, F opens it" % kind)
		main.close_crafting()
	# Aimed at neither (south): the nearer one, as before (its prompt is Tab's: F there has nothing to open).
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, feet + Vector2(0, 16), true, false, false, TICK)
	check_eq(main.prompt_for(p), PackedStringArray([tab, "제작 · " + NamesKo.item(Crafting.station_icon(Crafting.WORKBENCH))]),
		"aimed at neither: the prompt is Tab's")
	main.toggle_tab()
	check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.WORKBENCH, "aimed at neither: the nearer one")
	main.close_crafting()


static func _action_event(action: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


## A session: M6a's host refused a client's alchemy table and took a potion's USE for "not a tool"; M6b places the
## table (an edit on the member's map) and takes the USE as a drink (refused at full HP, the drink action below it).
func _check_session_table() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	s.name = &"CraftTestNet"
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var start: Vector2 = world.data.altar_center_px() + Vector2(0, 80)
	var m: NetMember = s.add_member(2, 7, "herbalist", start, RigData.Dir.SOUTH)
	m.gate = InputGate.new()
	m.player.inventory.add(&"alchemy_table", 1)
	m.player.inventory.add(&"potion_healing", 2)
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(1, Vector2i.ZERO)
	f.op = NetProtocol.Op.USE
	f.slot = 0
	f.cell = Aim.feet_cell(start) + Vector2i(0, 1)
	f.map = Config.MAP_SURFACE
	m.player.begin_tick()
	host.run_frame(m, f)
	check_eq(m.ops_refused.size(), 0, "M6b: the host places the table in a session (%s)" % m.ops_refused)
	check_eq(world.data.footprints(WorldData.PLACEABLE_ALCHEMY).size(), 1, "M6b: the table stands on the host's map")
	check_eq(s.log_for(Config.MAP_SURFACE).size(), Config.ALCHEMY_FOOTPRINT.x * Config.ALCHEMY_FOOTPRINT.y,
		"one edit per footprint tile in the map's log")
	var drink: NetProtocol.InputFrame = NetProtocol.InputFrame.new(2, Vector2i.ZERO)
	drink.op = NetProtocol.Op.USE
	drink.slot = 1
	drink.cell = Aim.feet_cell(start) + Vector2i(0, 1)
	drink.map = Config.MAP_SURFACE
	m.player.begin_tick()
	host.run_frame(m, drink)
	check_eq(m.refused(Potions.WHY_FULL_HP), 1, "M6b: a potion's USE is a drink: at full HP refused")
	check_eq(m.player.action_anim, -1, "no action")
	m.player.vitals.hp = 40
	drink.seq = 3
	m.player.begin_tick()
	host.run_frame(m, drink)
	check_eq(m.player.action_anim, Config.DRINK_ANIM, "M6b: below full HP the host starts the drink")


## F opens the window of the station he looks at, and closes it: one press one thing, however long it is held or how fast it comes again, and nothing is ever made
## by it. Space makes, but with a foe after him it closes the window: he means to dash.
func _check_f(main: Main) -> void:
	var p: Player = main.player
	var had: String = p.inventory.describe()
	main.close_crafting()
	main.hud.crafting.selected = 0
	for press: int in 6:
		_key(main, KEY_F)
		for held: int in 4:
			_key(main, KEY_F, true)
		check_eq(main.crafting_open(), press % 2 == 0, "press %d of F, and held: %s" % [press + 1, "open" if press % 2 == 0 else "closed"])
		check_eq(p.inventory.describe(), had, "nothing made by it")
	main.toggle_tab()
	main.hud.crafting.selected = 0
	var a: Arena = main.arenas[main.current_map]
	var was: Array[HereticSim] = a.heretics.duplicate()
	var foe: HereticSim = HereticSim.new()
	foe.pos = p.sim_position + Vector2(40, 0)
	foe.state = HereticSim.State.CHASE
	foe.has_target = true
	a.heretics.append(foe)
	_key(main, KEY_SPACE)
	check(not main.crafting_open() and p.inventory.describe() == had, "a foe after him: Space closes the window and makes nothing")
	main.open_shop(Aim.feet_cell(p.sim_position))
	check(main.shop_open(), "setup: the shop's window")
	_key(main, KEY_SPACE)
	check(not main.shop_open(), "and the shop's")
	a.heretics.erase(foe)
	main.open_shop(Aim.feet_cell(p.sim_position))
	_key(main, KEY_SPACE)
	check(main.shop_open(), "nobody after him: it stays")
	main.close_shop()
	main.toggle_tab()
	a.heretics.assign(was)
	check(main.crafting_open() and NamesKo.hint("craft") == "클릭 · Space · Enter: 만들기", "open again; the card names the keys: %s" % NamesKo.hint("craft"))


static func _key(main: Main, code: Key, echo: bool = false) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	e.echo = echo
	main.get_viewport().push_input(e, true)
