extends "res://tests/base_test.gd"
## Items (M2a): the item table (kinds, stacks, grades, the tool -> body action map), the icons (16x16 files, the
## code-drawn pictures only warm palette colours), the inventory (stacking, grades,
## overflow, full, remove, split, move / merge / swap, counts), the hotbar (select, Q / E wrap, the
## selected item's action), the HUD layout, the --give flag and the debug kit, and in main.tscn the
## hotbar keys, Tab and F5. M8a: money (kind MONEY). M11a: the hides and the meat (appended last).

const TOOLS: Dictionary[StringName, int] = {
	&"pickaxe": RigData.Anim.PICKAXE, &"hoe": RigData.Anim.HOE, &"sickle": RigData.Anim.SICKLE,
	&"watering_can": RigData.Anim.WATERING, &"sword": RigData.Anim.SWORD, &"bow": RigData.Anim.BOW,
}
## M4a: the cleric's basic attack, a tool kind item playing the magic action (not in the debug kit).
const M4_TOOLS: Dictionary[StringName, int] = {&"holy_light": RigData.Anim.MAGIC}
## Gatherables and materials.
const ART: Array[StringName] = [&"stone_block", &"wild_healing", &"wild_buff", &"wild_poison", &"herb_clump", &"mushroom_a", &"mushroom_b", &"mushroom_c", &"mushroom_d",
	&"mushroom_ash", &"stone_a", &"stone_b", &"stone_c", &"stone_mossy", &"stone_veined", &"stone_mould", &"ore_copper", &"ore_iron"]
## M3a: materials (the rest of ART are gatherables) and placeables (the placeable they put).
const MATERIALS: Array[StringName] = [&"stone_block", &"ore_copper", &"ore_iron"]
const PLACEABLES: Dictionary[StringName, int] = {&"torch": WorldData.PLACEABLE_TORCH,
	&"alchemy_table": WorldData.PLACEABLE_ALCHEMY}
## M6a: the potions (kind POTION, graded like their herbs).
const POTIONS: Array[StringName] = [&"potion_healing", &"potion_buff", &"potion_poison"]
## M5a: the seeds (kind SEED, no grade) and the crop each plants, from 0.
const SEEDS: Dictionary[StringName, int] = {&"seed_healing": 0, &"seed_buff": 1, &"seed_poison": 2}
## M5b: holy water (kind CONSUMABLE, no grade), appended after the seeds.
const CONSUMABLES: Array[StringName] = [&"holy_water"]
const HERBS: Array[StringName] = [&"wild_healing", &"wild_buff", &"wild_poison", &"herb_clump"]
## M7a (appended after holy water): wood and ingots (materials), the stations and the chest (placeables), the tier-1 weapons
## (tools playing their base weapon's action) and the armour (kind ARMOR). Written out here on purpose.
const M7_MATERIALS: Array[StringName] = [&"log", &"planks", &"ingot_copper", &"ingot_iron"]
const M7_PLACEABLES: Dictionary[StringName, int] = {&"workbench": WorldData.PLACEABLE_WORKBENCH, &"anvil": WorldData.PLACEABLE_ANVIL,
	&"relic_bench": WorldData.PLACEABLE_RELIC, &"storage_chest": WorldData.PLACEABLE_CHEST}
const M7_WEAPONS: Dictionary[StringName, StringName] = {&"sword_t1": &"sword", &"bow_t1": &"bow",
	&"holy_light_t1": &"holy_light", &"pickaxe_t1": &"pickaxe", &"sickle_t1": &"sickle"}
const M7_ARMOR: Array[StringName] = [&"armor_t1"]
## M7b (appended after the armour): the axe (a tool with its own action) and the four build pieces (kind BUILD,
## stack 99). Written out here on purpose.
const M7B_TOOLS: Dictionary[StringName, int] = {&"axe": RigData.Anim.AXE}
const M7B_PIECES: Array[StringName] = [&"stone_wall", &"door", &"stone_floor", &"lantern"]
## M8a (appended after the build pieces): money (kind MONEY, stack Config.STACK_MONEY). Written out here.
const M8_MONEY: Array[StringName] = [&"money"]
## M11a (appended after money): the two hides (materials, no grade) and the meat (kind FOOD, eaten through
## the drink path). Written out here.
const M11_HIDES: Array[StringName] = [&"hide_fine", &"hide_worn"]
const M11_FOOD: Array[StringName] = [&"meat"]
## M11b (appended after them): the snare (a consumable the capture spends), the rare material, the rare armour, their kinds and stacks.
## Written out here.
const M11B: Dictionary[StringName, Array] = {&"snare": [ItemDB.Kind.CONSUMABLE, 20], &"rare_essence": [ItemDB.Kind.MATERIAL, 99],
	&"armor_rare": [ItemDB.Kind.ARMOR, 1]}
## M12a: the boss's relic (its own kind), appended at the table's end.
const M12_RELIC: Array[StringName] = [Config.BOSS_RELIC]
## 2-3 (R75, appended): silver ore (a material).
const R75_ORES: Array[StringName] = [&"ore_silver"]
## R77: the corrupted saint's relic.
const R77_RELIC: Array[StringName] = [Config.SAINT_RELIC]
## R79 (appended): the silver ingot, the silver weapons (their base) and the silver armour. Written out here.
const R89: Array[StringName] = [&"crystal_fire", &"crystal_ice", &"crystal_earth", &"magic_circle"]
## The silver axe (docs/design/gear-late.md), last of all.
const SILVER_TOOLS: Array[StringName] = [&"axe_t2"]
## The third dungeon's ore (docs/design/foes.md 4), after it.
const THIRD_ORES: Array[StringName] = [&"ore_third"]
## The merchant's rune stones (RuneStone), after it.
const RUNE_STONES: Array[StringName] = [&"rune_steady"]
## The third dungeon's bar and gear (docs/design/gear-third.md), after them; then those seven with each element on them.
const THIRD_GEAR: Array[StringName] = [&"ingot_third", &"sword_t3", &"bow_t3", &"holy_light_t3", &"pickaxe_t3", &"sickle_t3", &"armor_t3", &"hat_t3"]
## What the boss there leaves (docs/design/foes.md 8), after those.
const THIRD_RELIC: Array[StringName] = [Config.DEMON_RELIC]
## The dishes (docs/design/life.md 7).
const DISHES: Array[StringName] = [&"roast_meat", &"mushroom_soup", &"pot_stew"]
## The hats (docs/design/gear.md 1), after the rest with their elements.
const HATS: Array[StringName] = [&"hat_t1", &"hat_t2"]
const R79_SILVER: Array[StringName] = [&"ingot_silver", &"sword_t2", &"bow_t2", &"holy_light_t2", &"pickaxe_t2", &"sickle_t2", &"armor_t2"]
const R79_WEAPONS: Dictionary[StringName, StringName] = {&"sword_t2": &"sword", &"bow_t2": &"bow", &"holy_light_t2": &"holy_light",
	&"pickaxe_t2": &"pickaxe", &"sickle_t2": &"sickle"}


func run() -> Array[String]:
	_check_table()
	_check_icons()
	_check_slot_outlines()
	_check_add_and_stack()
	_check_grades()
	_check_full()
	_check_remove_split_move()
	_check_same_stack()
	_check_stack_fields()
	_check_hotbar()
	_check_swap()
	_check_hud_layout()
	_check_give_flag()
	await _check_main_keys()
	return failures


func _check_table() -> void:
	var ids: Array[StringName] = ItemDB.ids()
	var m7: int = M7_MATERIALS.size() + M7_PLACEABLES.size() + M7_WEAPONS.size() + M7_ARMOR.size()
	var m7b: int = M7B_TOOLS.size() + M7B_PIECES.size()
	var m8: int = M8_MONEY.size()
	var m11: int = M11_HIDES.size() + M11_FOOD.size() + M11B.size()
	var m12: int = M12_RELIC.size() + R75_ORES.size() + R77_RELIC.size() + R79_SILVER.size()
	var r89: int = R89.size() + 3 * (M7_WEAPONS.size() + M7_ARMOR.size() + R79_WEAPONS.size() + 2) + Dust.ALL.size()  # armor_rare and armor_t2 too
	var hats: int = HATS.size() * (1 + Element.ALL.size())
	check_eq(ids.size(), TOOLS.size() + M4_TOOLS.size() + ART.size() + PLACEABLES.size() + POTIONS.size() + SEEDS.size()
		+ CONSUMABLES.size() + m7 + m7b + m8 + m11 + m12 + r89 + hats + DISHES.size() + SILVER_TOOLS.size() + THIRD_ORES.size() + RUNE_STONES.size() + THIRD_GEAR.size() + 7 * Element.ALL.size() + THIRD_RELIC.size(),
		"item count = 6 tools (M4a: + holy_light) + 3 materials (M3a: 2 ores) + 15 gatherables + 1 placeable (M3a: the torch; M6a: + the alchemy table) + 3 potions (M6a) + 3 seeds (M5a) + holy water (M5b) + 14 (M7a) + 5 (M7b) + money (M8a) + 3 (M11a) + 3 (M11b) + the relic (M12a)")
	var before_m7: int = ids.size() - m7 - m7b - m8 - m11 - m12 - r89 - hats - DISHES.size() - SILVER_TOOLS.size() - THIRD_ORES.size() - RUNE_STONES.size() - THIRD_GEAR.size() - 7 * Element.ALL.size() \
		- THIRD_RELIC.size()
	check_eq(ids.slice(124, 127), DISHES, "the dishes after the 124 there were")
	check_eq(ids.slice(127, 128), SILVER_TOOLS, "the silver axe after the 127 there were")
	check_eq(ids.slice(128, 129), THIRD_ORES, "the third ore after the 128 there were")
	check_eq(ids.slice(129, 130), RUNE_STONES, "the rune stones after the 129")
	check_eq(ids.slice(130, 138), THIRD_GEAR, "the third dungeon's bar and gear after the 130")
	check(ids.slice(138, 159).all(func(id: StringName) -> bool: return THIRD_GEAR.has(Element.plain(id)) and not Element.of(id).is_empty()), "and then with an element on it: 159 (%s)" % [ids.slice(138, 159)])
	check_eq(ids.slice(159), THIRD_RELIC, "the third relic after the 159")
	check_eq(ids.slice(116, 124), [&"hat_t1", &"hat_t2", &"hat_t1_fire", &"hat_t1_ice", &"hat_t1_earth", &"hat_t2_fire", &"hat_t2_ice", &"hat_t2_earth"]
		as Array[StringName], "the hats and theirs with an element after the 116 before them")
	check_eq(ItemDB.index_of(&"armor_t1"), 47, "M7b: the M7a items keep their wire indices")
	check_eq(ItemDB.ids().slice(48, 53), [&"axe", &"stone_wall", &"door", &"stone_floor", &"lantern"] as Array[StringName],
		"M7b: the axe and the build pieces appended at the end")
	check_eq(ItemDB.ids().slice(53, 54), M8_MONEY, "M8a: money appended after them (every earlier wire index unchanged)")
	check_eq(ItemDB.ids().slice(54, 57), [&"hide_fine", &"hide_worn", &"meat"] as Array[StringName],
		"M11a: the hides and the meat appended after it (every earlier wire index unchanged)")
	check_eq(ItemDB.ids().slice(57, 60), [&"snare", &"rare_essence", &"armor_rare"] as Array[StringName],
		"M11b: the snare, the material and the armour appended after them (every earlier wire index unchanged)")
	check_eq(ItemDB.ids().slice(60, 70), M12_RELIC + R75_ORES + R77_RELIC + R79_SILVER,
		"M12a: the relic, R75: silver ore, R77: the saint's relic, R79: the silver things appended after them (every earlier wire index unchanged)")
	check_eq(ItemDB.ids().slice(before_m7 - 4, before_m7 - 1), [&"seed_healing", &"seed_buff", &"seed_poison"] as Array[StringName],
		"M5a: the seeds appended at the end (the wire's item indices of the others unchanged)")
	check_eq(ItemDB.ids().slice(before_m7 - 1, before_m7), [&"holy_water"] as Array[StringName], "M5b: holy water appended after them")
	check_eq(ItemDB.ids().slice(70, 74), R89, "R89: the crystals and the magic circle after them, then the gear with an element on it (test_element)")
	check_eq(ItemDB.index_of(&"seed_poison"), 32, "M5b: the earlier items keep their wire indices")
	check_eq(ItemDB.index_of(&"holy_water"), 33, "M7a: holy water keeps its wire index")
	check_eq(ItemDB.index_of(&"log"), 34, "M7a: the new items come after it")
	var kinds: Dictionary[int, int] = {}
	for id: StringName in ids:
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		if not check(def != null and def.id == id, "%s has a definition" % id):
			continue
		check(NamesKo.ITEMS.has(Element.plain(id)), "2-1a: %s has a Korean name" % id)
		var seen: int = kinds.get(def.kind, 0)
		kinds[def.kind] = seen + 1
		if R89.has(id) or not Element.of(id).is_empty() or Dust.is_dust(id):
			continue  # test_element, test_dust
		if M7_MATERIALS.has(id):
			check_eq(def.kind, ItemDB.Kind.MATERIAL, "M7a: %s is a material" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M7a: %s stack size" % id)
			check(not def.graded and def.durability == 0 and def.action == -1, "M7a: %s no grade, durability, action" % id)
			continue
		if M7_PLACEABLES.has(id):
			check_eq(def.kind, ItemDB.Kind.PLACEABLE, "M7a: %s is a placeable" % id)
			check_eq(def.place, M7_PLACEABLES[id], "M7a: %s puts its placeable down" % id)
			check_eq(def.action, -1, "M7a: %s no action" % id)
			continue
		if M7_WEAPONS.has(id):
			var base_def: ItemDB.ItemDef = ItemDB.get_def(M7_WEAPONS[id])
			check_eq(def.kind, ItemDB.Kind.TOOL, "M7a: %s is a tool" % id)
			check_eq(def.action, base_def.action, "M7a: %s plays its base weapon's action" % id)
			check_eq(def.base, base_def.id, "M7a: %s base" % id)
			check_eq(Gear.base(id), base_def.id, "M7a: Gear.base(%s)" % id)
			check_eq(def.tier, 1, "M7a: %s tier 1" % id)
			check_eq(def.durability, Config.GEAR_DURABILITY[id], "M7a: %s durability" % id)
			check_eq(def.stack_max, Config.STACK_TOOL, "M7a: %s stacks to one" % id)
			continue
		if M7B_TOOLS.has(id):
			check_eq(def.kind, ItemDB.Kind.TOOL, "M7b: %s is a tool" % id)
			check_eq(def.action, M7B_TOOLS[id], "M7b: %s plays the axe action" % id)
			check_eq(def.stack_max, Config.STACK_TOOL, "M7b: %s stacks to one" % id)
			check(def.durability == 0 and def.tier == 0 and not def.graded, "M7b: %s no durability, tier, grade" % id)
			continue
		if M7B_PIECES.has(id):
			check_eq(def.kind, ItemDB.Kind.BUILD, "M7b: %s is a build piece" % id)
			check(def.is_build() and not def.is_tool() and def.action == -1 and def.place == WorldData.PLACEABLE_NONE,
				"M7b: %s is put down by the building rules, not as a placeable or an action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M7b: %s stack size" % id)
			check(Building.is_piece(id), "M7b: Building knows %s" % id)
			continue
		if THIRD_GEAR.has(id):
			var silver: ItemDB.ItemDef = ItemDB.get_def(StringName(String(id).replace("_third", "_silver").replace("_t3", "_t2")))
			check_eq([def.kind, def.action, def.base, def.part, def.stack_max, def.graded, def.tier, def.durability], [silver.kind, silver.action, silver.base, silver.part, silver.stack_max, silver.graded,
				silver.tier + int(silver.tier > 0), Config.GEAR_DURABILITY.get(id, 0)], "%s: the silver one's like, a tier above" % id)
			continue
		if RUNE_STONES.has(id):
			check(def.kind == ItemDB.Kind.MATERIAL and def.stack_max == Config.STACK_RUNE and not def.graded and def.action == -1 and def.durability == 0, "%s is a material, a few to a slot" % id)
			continue
		if M11_HIDES.has(id):
			check_eq(def.kind, ItemDB.Kind.MATERIAL, "M11a: %s is a material" % id)
			check(not def.graded and def.action == -1, "M11a: %s has no grade and no action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M11a: %s stack size" % id)
			continue
		if R75_ORES.has(id) or THIRD_ORES.has(id):
			check(def.kind == ItemDB.Kind.MATERIAL and def.stack_max == Config.STACK_MATERIAL and not def.graded and def.action == -1,
				"R75: %s is a material like the other ores" % id)
			continue
		if R79_WEAPONS.has(id):
			var silver_base: ItemDB.ItemDef = ItemDB.get_def(R79_WEAPONS[id])
			check(def.kind == ItemDB.Kind.TOOL and def.action == silver_base.action and def.base == silver_base.id and Gear.base(id) == silver_base.id
				and def.tier == 2 and def.stack_max == Config.STACK_TOOL and not def.graded,
				"R79: %s is its base weapon made better (tier 2)" % id)
			check_eq(def.durability, Config.GEAR_DURABILITY[id], "R79: %s durability" % id)
			continue
		if HATS.has(id):
			check(def.is_armor() and not def.is_tool() and def.action == -1 and def.part == Gear.PART_HAT and def.tier == HATS.find(id) + 1 and def.stack_max == 1
				and def.durability == Config.GEAR_DURABILITY[id] and not def.graded, "%s is worn on the head, not used" % id)
			continue
		if id == &"armor_t2":
			check(def.is_armor() and not def.is_tool() and def.action == -1 and def.tier == 2 and def.stack_max == 1
				and def.durability == Config.GEAR_DURABILITY[id], "R79: the silver armour is worn, not used")
			continue
		if id == &"ingot_silver":
			check(def.kind == ItemDB.Kind.MATERIAL and def.stack_max == Config.STACK_MATERIAL and not def.graded and def.action == -1,
				"R79: the silver ingot is a material")
			continue
		if M12_RELIC.has(id) or R77_RELIC.has(id) or THIRD_RELIC.has(id):
			check_eq(def.kind, ItemDB.Kind.RELIC, "M12a: %s is a relic" % id)
			check(def.is_relic() and not def.is_tool() and def.action == -1 and def.place == WorldData.PLACEABLE_NONE,
				"M12a: %s is neither used nor placed" % id)
			check_eq(def.stack_max, Config.STACK_RELIC, "M12a: %s stack size" % id)
			check(not def.graded and def.durability == 0, "M12a: %s no grade, no durability" % id)
			continue
		if M11B.has(id):
			check_eq(def.kind, M11B[id][0], "M11b: %s kind" % id)
			check_eq(def.stack_max, M11B[id][1], "M11b: %s stack size" % id)
			check(not def.graded and def.action == -1, "M11b: %s no grade, no tool action (the click is its own)" % id)
			continue
		if M11_FOOD.has(id) or DISHES.has(id):
			check_eq(def.kind, ItemDB.Kind.FOOD, "M11a: %s is food" % id)
			check(def.is_food() and not def.is_potion() and def.action == -1, "M11a: %s is eaten by a click, no tool action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M11a: %s stack size" % id)
			continue
		if M8_MONEY.has(id):
			check_eq(def.kind, ItemDB.Kind.MONEY, "M8a: %s is money" % id)
			check(def.is_money() and not def.is_tool() and def.action == -1 and def.place == WorldData.PLACEABLE_NONE,
				"M8a: %s is neither used nor placed" % id)
			check_eq(def.stack_max, Config.STACK_MONEY, "M8a: %s stack size" % id)
			check(Config.STACK_MONEY <= 255, "M8a: a stack of %s fits the one-byte counts of drops, chests and the wire" % id)
			check(not def.graded and def.durability == 0 and def.tier == 0, "M8a: %s no grade, durability, tier" % id)
			continue
		if SILVER_TOOLS.has(id):
			check(def.is_tool() and def.action == RigData.Anim.AXE and Gear.base(id) == Forest.AXE and def.tier == 2, "%s is an axe, of silver's tier" % id)
			check(def.durability == 0 and not Gear.is_silver(id) and Combat.attack_for(id) == null and not Config.SHOP_BUYS.has(id), "%s: no weapon, never worn, not bought back, no first silver" % id)
			continue
		if M7_ARMOR.has(id):
			check_eq(def.kind, ItemDB.Kind.ARMOR, "M7a: %s is armour" % id)
			check(def.is_armor() and not def.is_tool() and def.action == -1, "M7a: %s worn, not used" % id)
			check_eq(def.durability, Config.GEAR_DURABILITY[id], "M7a: %s durability" % id)
			continue
		if TOOLS.has(id) or M4_TOOLS.has(id):
			var want_action: int = TOOLS[id] if TOOLS.has(id) else M4_TOOLS[id]
			check_eq(def.kind, ItemDB.Kind.TOOL, "%s is a tool" % id)
			check_eq(def.action, want_action, "%s plays the %s action" % [id, RigData.ANIM_NAMES[want_action]])
			check_eq(def.stack_max, Config.STACK_TOOL, "%s stacks to STACK_TOOL" % id)
			check(not def.graded, "%s has no grade" % id)
		elif PLACEABLES.has(id):
			check_eq(def.kind, ItemDB.Kind.PLACEABLE, "%s is a placeable" % id)
			check_eq(def.place, PLACEABLES[id], "%s puts its placeable down" % id)
			check_eq(def.action, -1, "%s plays no action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "%s stack size" % id)
		elif POTIONS.has(id):
			check_eq(def.kind, ItemDB.Kind.POTION, "%s is a potion" % id)
			check(def.is_potion() and not def.is_tool(), "%s: potion, not tool" % id)
			check_eq(def.action, -1, "%s plays no tool action (drink / throw are Potions')" % id)
			check_eq(def.stack_max, Config.STACK_POTION, "%s stack size" % id)
			check(def.graded, "%s graded (COMMON / FINE, like its herbs)" % id)
			check(ItemView.world_picture(id) == null, "%s grows nowhere" % id)
		elif SEEDS.has(id):
			check_eq(def.kind, ItemDB.Kind.SEED, "%s is a seed" % id)
			check_eq(def.action, -1, "%s plays no action (a click plants)" % id)
			check_eq(def.stack_max, Config.STACK_SEED, "%s stack size" % id)
			check(not def.graded, "%s has no grade (the harvest's grade is the harvester's)" % id)
			check_eq(Farming.seed_kind(id), SEEDS[id] + 1, "%s plants crop %d" % [id, SEEDS[id] + 1])
		elif CONSUMABLES.has(id):
			check_eq(def.kind, ItemDB.Kind.CONSUMABLE, "%s is a consumable" % id)
			check_eq(def.action, -1, "%s plays no tool action (pouring is Purify's)" % id)
			check_eq(def.stack_max, Config.STACK_HOLY_WATER, "%s stack size" % id)
			check(not def.graded, "%s has no grade" % id)
			check(Purify.is_holy_water(id) and not Potions.is_potion(id), "%s: holy water, not a potion" % id)
		else:
			check_eq(def.action, -1, "%s plays no action" % id)
			check(ART.has(id), "%s is known here" % id)
			var want_kind: int = ItemDB.Kind.MATERIAL if MATERIALS.has(id) else ItemDB.Kind.GATHERABLE
			check_eq(def.kind, want_kind, "%s kind" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL if want_kind == ItemDB.Kind.MATERIAL else Config.STACK_GATHERABLE,
				"%s stack size" % id)
			check_eq(def.graded, HERBS.has(id), "%s graded only if a herb" % id)
	check_eq([kinds.get(ItemDB.Kind.TOOL, 0), kinds.get(ItemDB.Kind.MATERIAL, 0), kinds.get(ItemDB.Kind.GATHERABLE, 0),
		kinds.get(ItemDB.Kind.PLACEABLE, 0), kinds.get(ItemDB.Kind.POTION, 0), kinds.get(ItemDB.Kind.SEED, 0),
		kinds.get(ItemDB.Kind.CONSUMABLE, 0), kinds.get(ItemDB.Kind.ARMOR, 0), kinds.get(ItemDB.Kind.BUILD, 0),
		kinds.get(ItemDB.Kind.MONEY, 0), kinds.get(ItemDB.Kind.FOOD, 0)],
		[69, 18, 15, 7, 3, 3, 5, 28, 4, 1, 4],  # the silver axe, a tool; the third ore, its bar and a rune stone, materials; its gear, 20 tools and 8 worn. The hats: + 8 worn. R89: + 3 dusts, 30 tools and 9 armours with an element, 3 crystals, the magic circle
		"items per kind (tool (M4a: 7, M7a: + 5 tier-1, M7b: + axe; R79: + 5 silver), material (M7a: + wood, ingots; R79: + silver), gatherable, placeable (M6a: + table, M7a: + 3 stations, chest), potion (M6a), seed (M5a), consumable (M5b, M11b: + the snare), armour (M7a, M11b: + the rare one, R79: + silver), build (M7b), money (M8a), food (M11a))")
	# Every action with a hand tool has exactly one tool; throw has none (README). M4a: magic has the
	# cleric's holy light.
	var actions: Array[int] = []
	for id: StringName in ids:
		var a: int = ItemDB.get_def(id).action
		if a >= 0 and ItemDB.get_def(id).tier == 0:  # M7a: a tier-1 weapon plays its base's action (counted once)
			check(not actions.has(a), "one tool per action (%s)" % RigData.ANIM_NAMES[a])
			actions.append(a)
	check(not actions.has(RigData.Anim.THROW), "no item plays throw")
	check_eq(ItemDB.get_def(&"holy_light").action, RigData.Anim.MAGIC, "M4a: the holy light plays magic")
	check(ItemDB.get_def(&"nothing") == null and not ItemDB.has(&"nothing"), "unknown id")
	check_eq(ItemDB.normalize_grade(&"stone_a", ItemDB.Grade.FINE), ItemDB.Grade.NONE, "ungraded items drop the grade")
	check_eq(ItemDB.normalize_grade(&"wild_buff"), ItemDB.Grade.COMMON, "herbs default to common")
	check_eq(ItemDB.normalize_grade(&"wild_buff", ItemDB.Grade.FINE), ItemDB.Grade.FINE, "fine herb")
	check_eq(ItemDB.normalize_grade(&"nothing"), -1, "unknown item has no grade")


## The outlines of the empty parts' slots of "내 장비" (docs/design/gear.md on the branch docs/design-gear; drawn by fable-icons/src/slots.py): six 16x16 files, byte copies of
## fable-icons/, a line one dot thick in UiText.DIM alone, the two outermost dots empty. They are no items: WornPanel reads them (ItemIcons.outline_of;
## tests/test_slots.gd).
func _check_slot_outlines() -> void:
	var src_dir: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/05-ui/fable-icons")
	for part: String in ["hat", "armor", "gloves", "bottom", "shoes", "cloak"]:
		var path: String = ItemIcons.FABLE_DIR + "slot_%s_f01.png" % part
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if not check(tex != null, "the %s slot has its outline" % part):
			continue
		var src: String = src_dir.path_join(path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(path) == FileAccess.get_md5(src), "%s: a byte copy of fable-icons/%s" % [part, path.get_file()])
		var img: Image = tex.get_image()
		if not check_eq(img.get_size(), Vector2i(16, 16), "%s: 16x16" % part):
			continue
		var dots: int = 0
		var odd: int = 0
		var edge: int = 0
		var blocks: int = 0
		for y: int in 16:
			for x: int in 16:
				var c: Color = img.get_pixel(x, y)
				if c.a8 == 0:
					continue
				dots += 1
				odd += int(c.a8 != 255 or c.to_html(false) != UiText.DIM.to_html(false))
				edge += int(x < 2 or y < 2 or x > 13 or y > 13)
				blocks += int(x < 15 and y < 15 and img.get_pixel(x + 1, y).a8 > 0 and img.get_pixel(x, y + 1).a8 > 0 and img.get_pixel(x + 1, y + 1).a8 > 0)
		check(dots >= 30, "%s: a drawing (%d dots)" % [part, dots])
		check_eq([odd, edge, blocks], [0, 0, 0], "%s: only UiText.DIM, two dots of edge empty (the slot's inner frame runs over the outer one), a line and no filled face (dots of another colour, on the edge, 2x2 blocks)" % part)


## 2-3 (● R70): every item's icon is its own file (16x16, a byte copy of assets/concept/05-ui/fable-icons), the mushrooms and stones
## but mushroom_d and mushroom_ash are their world pictures byte for byte. The code pictures that are no item (ItemIcons.MAPS): 16x16, only palette colours, outline present, no
## cool grey (B > R) anywhere.
func _check_icons() -> void:
	var src_dir: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/05-ui/fable-icons")
	for id: StringName in ItemDB.ids():
		var tex: Texture2D = ItemIcons.texture_for(id)
		if not check(tex != null, "%s has an icon" % id):
			continue
		check_eq(Vector2i(tex.get_size()), Vector2i(16, 16), "%s icon is 16x16" % id)
		check(ItemIcons.texture_for(id) == tex, "%s icon cached" % id)
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		if def.kind == ItemDB.Kind.GATHERABLE:
			var world: Texture2D = ItemView.world_picture(id)
			check(world != null and Vector2i(world.get_size()) == Vector2i(16, 16), "%s world picture 16x16" % id)
		if not Element.of(id).is_empty():  # R89: composed from its plain item's (test_element)
			continue
		var path: String = ItemIcons.fable_path(id)
		if THIRD_GEAR.has(id) or THIRD_ORES.has(id):  # till they have their own: the silver one's with its metal red
			var silver_icon: Texture2D = load(path)
			check(tex.resource_path.is_empty() and ItemIcons.BORROWED.has(id) and tex.get_image().get_data() != LightGen.to_rgba8(silver_icon.get_image()).get_data(), "%s is not to be taken for the silver one" % id)
		else:
			check_eq(tex.resource_path, path, "%s draws its own file" % id)
		var src: String = src_dir.path_join(path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(path) == FileAccess.get_md5(src),
			"the icon of %s is a byte copy of fable-icons/%s" % [id, path.get_file()])
		if ItemView.FABLE_WORLD.has(String(id)) and not HERBS.has(id) and id not in [&"mushroom_d", &"mushroom_ash", &"stone_a", &"stone_b"]:  # the grey mushroom is as the fine picture of it stands in the fields (FineFinds), the herbs are carried as a picked sprig, the long mushroom reads as a mallet in a slot, the stone and the pebbles as switched off
			check_eq(FileAccess.get_md5(path), FileAccess.get_md5(RigData.ART_DIR + "item_%s_f01.png" % id), "the %s icon is its world picture" % id)
	check(ItemIcons.texture_for(&"nothing") == null, "no icon for an unknown item")
	for row_id: StringName in [Config.ALTAR_UPGRADE, Config.ALTAR_UPGRADE2, Config.TOMB_ROOT, Config.CALL_LEADER, Config.CALL_SAINT, Config.CALL_DEMON]:
		check(not ItemDB.has(row_id) and ItemIcons.texture_for(row_id) != null, "%s: a picture that is no item" % row_id)
	for row_id: StringName in ItemIcons.ROWS:
		var file: String = ItemIcons.fable_path(row_id)
		check_eq(ItemIcons.texture_for(row_id).resource_path, file, "%s draws its own file" % row_id)
		check_eq(FileAccess.get_md5(file), FileAccess.get_md5(src_dir.path_join(file.get_file())), "%s is a byte copy of fable-icons" % row_id)
	for code: StringName in ItemIcons.MAPS:
		var rows: Array = ItemIcons.MAPS[code]
		check_eq(rows.size(), 16, "%s map has 16 rows" % code)
		var opaque: int = 0
		var cool: int = 0
		var outline: int = 0
		var unknown: int = 0
		for row_v: Variant in rows:
			var row: String = row_v
			check_eq(row.length(), 16, "%s map row is 16 wide" % code)
			for ch: String in row:
				if ch == ".":
					continue
				if not ItemIcons.PALETTE.has(ch):
					unknown += 1
					continue
				var c: Color = ItemIcons.PALETTE[ch]
				opaque += 1
				if c.b8 > c.r8:
					cool += 1
				if ch == "k":
					outline += 1
		check_eq(unknown, 0, "%s map uses palette letters only" % code)
		check_eq(cool, 0, "%s icon has no cool colour" % code)
		check(opaque >= 30 and outline >= opaque / 3, "%s icon is a solid outlined shape (%d px, %d outline)" % [code, opaque, outline])
		var img: Image = ItemIcons.image_from_map(code)
		check_eq(LightGen.count_opaque(img), opaque, "%s image = map" % code)


func _check_add_and_stack() -> void:
	var inv: Inventory = Inventory.new(6, 3)
	var emitted: Array[int] = [0]
	inv.changed.connect(func() -> void: emitted[0] += 1)
	check_eq(inv.size(), 6, "inventory size")
	check_eq(inv.free_slots(), 6, "empty inventory")
	check_eq(inv.add(&"stone_a", 30), 0, "30 stones fit")
	check_eq(emitted[0], 1, "add emits changed")
	check_eq(inv.add(&"stone_a", 80), 0, "80 more fit")
	check_eq([inv.stack_at(0).count, inv.stack_at(1).count], [99, 11], "stones fill slot 0 to 99, then slot 1")
	check_eq(inv.add(&"pickaxe", 2), 0, "two pickaxes fit")
	check(inv.stack_at(2).id == &"pickaxe" and inv.stack_at(3).id == &"pickaxe", "tools do not stack (one per slot)")
	check_eq([inv.stack_at(2).count, inv.stack_at(3).count], [1, 1], "one pickaxe each")
	check_eq(inv.add(&"stone_a", 5), 0, "5 more stones")
	check_eq(inv.stack_at(1).count, 16, "joined the partial stack, not a new slot")
	check_eq(inv.count_of(&"stone_a"), 115, "count_of")
	check_eq(inv.add(&"nothing", 4), 4, "unknown items do not fit")
	check_eq(inv.add(&"stone_a", 0), 0, "adding 0 does nothing")
	var before: int = emitted[0]
	inv.add(&"stone_a", -3)
	check_eq(emitted[0], before, "adding a negative count changes nothing")
	check_eq(inv.room_for(&"stone_a"), 83 + 2 * 99, "room for stones: partial stack + 2 empty slots")
	check_eq(inv.room_for(&"sword"), 2, "room for swords: 2 empty slots")
	check(inv.describe().contains("0:stone_a x99"), "describe lists the slots")


func _check_grades() -> void:
	var inv: Inventory = Inventory.new(4, 2)
	inv.add(&"wild_healing", 10)
	inv.add(&"wild_healing", 3, ItemDB.Grade.FINE)
	inv.add(&"wild_healing", 2, ItemDB.Grade.COMMON)
	check_eq(inv.stack_at(0).grade, ItemDB.Grade.COMMON, "herbs default to common")
	check_eq(inv.stack_at(0).count, 12, "common herbs stack together")
	check_eq([inv.stack_at(1).grade, inv.stack_at(1).count], [ItemDB.Grade.FINE, 3], "fine herbs get their own stack")
	check_eq(inv.count_of(&"wild_healing"), 15, "count of all grades")
	check_eq(inv.count_of(&"wild_healing", ItemDB.Grade.FINE), 3, "count of fine")
	inv.add(&"stone_b", 4, ItemDB.Grade.FINE)
	check_eq(inv.stack_at(2).grade, ItemDB.Grade.NONE, "a grade on an ungraded item is dropped")
	inv.add(&"stone_b", 4)
	check_eq(inv.stack_at(2).count, 8, "and it stacks with the rest")
	# Moving fine onto common swaps instead of merging.
	check(inv.move(1, 0), "move fine onto common")
	check_eq([inv.stack_at(0).grade, inv.stack_at(1).grade], [ItemDB.Grade.FINE, ItemDB.Grade.COMMON], "different grades swap")


func _check_full() -> void:
	var inv: Inventory = Inventory.new(3, 3)
	check_eq(inv.add(&"sword", 1), 0, "sword")
	check_eq(inv.add(&"bow", 1), 0, "bow")
	check_eq(inv.add(&"mushroom_a", 150), 51, "150 mushrooms: 99 fit in the last slot, 51 left over")
	check_eq(inv.free_slots(), 0, "full")
	check_eq(inv.add(&"hoe", 1), 1, "a tool does not fit a full inventory")
	check_eq(inv.add(&"mushroom_a", 1), 1, "a full stack takes no more")
	check_eq(inv.room_for(&"mushroom_a"), 0, "no room")
	inv.remove(2, 10)
	check_eq(inv.add(&"mushroom_a", 25), 15, "room for 10 again")
	check_eq(inv.split(2, 5), -1, "no split into a full inventory")
	check_eq(inv.stack_at(2).count, 99, "the stack is unchanged after a refused split")
	inv.clear()
	check_eq(inv.free_slots(), 3, "clear")


func _check_remove_split_move() -> void:
	var inv: Inventory = Inventory.new(5, 2)
	inv.add(&"stone_c", 20)
	check_eq(inv.remove(0, 5), 5, "remove 5")
	check_eq(inv.stack_at(0).count, 15, "15 left")
	check_eq(inv.remove(0, 50), 15, "remove more than there is")
	check(inv.is_empty_slot(0), "the emptied slot is free")
	check_eq(inv.remove(0, 1), 0, "remove from an empty slot")
	check_eq(inv.remove(9, 1), 0, "remove from a slot out of range")
	inv.add(&"stone_c", 20)
	var to: int = inv.split(0, 7)
	check_eq(to, 1, "split goes to the first empty slot")
	check_eq([inv.stack_at(0).count, inv.stack_at(1).count], [13, 7], "13 + 7")
	check(inv.stack_at(1) != inv.stack_at(0) and inv.stack_at(1).id == &"stone_c", "a new stack of the same item")
	check_eq(inv.split(0, 0), -1, "split 0 is refused")
	check_eq(inv.split(0, 13), -1, "split of the whole stack is refused")
	check_eq(inv.split(4, 1), -1, "split of an empty slot is refused")
	check_eq(inv.split_half(0), 2, "split half")
	check_eq([inv.stack_at(0).count, inv.stack_at(2).count], [7, 6], "13 -> 7 + 6")
	inv.add(&"pickaxe", 1)
	check_eq(inv.stack_at(3).id, &"pickaxe", "pickaxe in slot 3")
	check_eq(inv.split_half(3), -1, "a single item does not split")
	# format-29 (review): what splits off is part of the stack it came from, not a new stack of that item (a piece that wears lies one to a
	# slot, so no game move splits one: two forced into a slot show the rule).
	var worn: Inventory = Inventory.new(3, 1)
	worn.slots[0] = ItemStack.new(&"sword_t1", 2, ItemDB.Grade.NONE, 17)
	worn.slots[0].rune = 9
	worn.slots[0].element2 = 2
	worn.slots[0].tempered = 3
	var half: int = worn.split(0, 1)
	check(half == 1 and worn.stack_at(0).count == 1 and Storage.same_stack(worn.stack_at(1), worn.stack_at(0)) and worn.stack_at(1) != worn.stack_at(0)
		and worn.stack_at(1).durability == 17 and worn.stack_at(1).rune == 9 and worn.stack_at(1).element2 == 2 and worn.stack_at(1).tempered == 3,
		"format-29: what a split takes off keeps the stack's durability, inscription and tempered uses (%s | %s)" % [worn.stack_at(0), worn.stack_at(1)])
	# Merge, partial merge, move to empty, swap, no-ops.
	check(inv.move(2, 1), "merge 6 onto 7")
	check(inv.is_empty_slot(2) and inv.stack_at(1).count == 13, "merged into 13, source emptied")
	inv.stack_at(0).count = 95
	check(inv.move(1, 0), "partial merge")
	check_eq([inv.stack_at(0).count, inv.stack_at(1).count], [99, 9], "merge fills to 99, the rest stays")
	check(inv.move(3, 4), "move to an empty slot")
	check(inv.is_empty_slot(3) and inv.stack_at(4).id == &"pickaxe", "moved")
	check(inv.move(4, 0), "swap different items")
	check(inv.stack_at(0).id == &"pickaxe" and inv.stack_at(4).id == &"stone_c", "swapped")
	inv.stack_at(1).count = 99
	check(not inv.move(4, 1), "merge onto a full stack changes nothing")
	check(not inv.move(2, 0), "move from an empty slot")
	check(not inv.move(0, 0), "move onto itself")
	check(not inv.move(0, 7), "move out of range")
	inv.select(1)
	inv.stack_at(4).count = 40
	check(inv.swap_with_hand(4) and inv.stack_at(1).count == 40 and inv.stack_at(4).count == 99, "a full stack in hand changes places with more of it")
	check(inv.swap_with_hand(4) and inv.stack_at(1).count == 99 and inv.stack_at(4).count == 40, "one with room is filled up")


## 2-1b: X (Main.swap_slot): from anything else to the class weapon (any tier); from the weapon back to the slot X remembered, if it
## still holds something; no weapon: nothing.
## format-29 (review): Storage.same_stack is what most checks of a piece's cells ask (the wire, the files, a chest): it tells two stacks apart by
## every field, the three cells too.
func _check_same_stack() -> void:
	var a: ItemStack = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 17)
	a.rune = 9
	a.element2 = 2
	a.tempered = 7
	check(Storage.same_stack(null, null) and not Storage.same_stack(a, null) and not Storage.same_stack(null, a), "same_stack: two empty slots are the same, one is not")
	check(Storage.same_stack(a, a.copy()) and Storage.same_stack(a.copy(), a), "same_stack: a stack and its copy")
	var others: Dictionary[String, ItemStack] = {}
	for what: String in ["item", "count", "grade", "durability", "rune", "second element", "tempered uses"]:
		others[what] = a.copy()
	others["item"].id = &"bow_t1"
	others["count"].count = 2
	others["grade"].grade = ItemDB.Grade.FINE
	others["durability"].durability = 16
	others["rune"].rune = 8
	others["second element"].element2 = 0
	others["tempered uses"].tempered = 6
	for what: String in others:
		check(not Storage.same_stack(a, others[what]) and not Storage.same_stack(others[what], a), "same_stack: another %s is another stack" % what)


## format-29 (review): the fields of a stack, each with a value it can hold other than a new stack's and the stack that can carry it through
## every codec ("piece": one that wears, one to a slot, without a grade; "pile": some of a graded item). ItemStack's fields are listed by hand
## wherever a stack is copied, compared, written or read (STACK_PLACES): a field it gains fails _check_stack_fields until it is here, and
## that check then says which of the places drops it.
const STACK_FIELDS: Dictionary[String, Array] = {
	"id": ["piece", &"bow_t1"], "count": ["pile", 7], "grade": ["pile", ItemDB.Grade.FINE], "durability": ["piece", 17],
	"tempered": ["piece", 7], "rune": ["piece", 9], "element2": ["piece", 2], "stone": ["piece", 3]}
## Those that no place carries on purpose: a new stack begins again (ItemStack.spared, whose loss costs one use at the most).
const STACK_PASSING: PackedStringArray = ["spared"]
const STACK_PLACES: String = "ItemStack.copy (part() goes through it), Storage.same_stack, EditLog.write_stack, read_stack and valid_stack (a chest's cell), " \
	+ "NetProtocol.write_slot and read_slot (the bag's slot on the wire), CharacterSave._stack_json and _read_stack (the character file)"


static func _fields_base(kind: String) -> ItemStack:
	return ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE, 5) if kind == "piece" else ItemStack.new(&"wild_healing", 3, ItemDB.Grade.COMMON)


## Whether `st` is a stack whose `field` holds `value`.
static func _field_is(st: ItemStack, field: String, value: Variant) -> bool:
	if st == null:
		return false
	var got: Variant = st.get(field)
	var same: bool = got == value
	return same


## format-29 (review): every script variable of ItemStack, set to a value of its own, survives copy() and part(), tells in Storage.same_stack,
## and comes back from a chest's cell, the bag's slot on the wire and the character file.
func _check_stack_fields() -> void:
	var script: Script = _fields_base("piece").get_script()
	var found: PackedStringArray = []
	for prop: Dictionary in script.get_script_property_list():
		var usage: int = prop["usage"]
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var field: String = prop["name"]
		if STACK_PASSING.has(field):
			continue
		found.append(field)
		if not check(STACK_FIELDS.has(field), ("ItemStack has a field `%s` this test does not know. Add it to STACK_FIELDS (tests/test_items.gd) with a value, "
				+ "and carry it in every place that lists a stack's fields by hand: %s") % [field, STACK_PLACES]):
			continue
		var kind: String = STACK_FIELDS[field][0]
		var value: Variant = STACK_FIELDS[field][1]
		var base: ItemStack = _fields_base(kind)
		var st: ItemStack = _fields_base(kind)
		st.set(field, value)
		if not check(_field_is(st, field, value) and not _field_is(base, field, value) and EditLog.valid_stack(st),
				"stack field %s: %s is a value a %s can hold, and not a new one's (%s)" % [field, value, kind, st]):
			continue
		check(not Storage.same_stack(st, base) and not Storage.same_stack(base, st), "stack field %s: Storage.same_stack tells the two apart" % field)
		var copied: ItemStack = st.copy()
		check(copied != st and _field_is(copied, field, value) and Storage.same_stack(copied, st), "stack field %s: copy() keeps it (%s)" % [field, copied])
		var whole: ItemStack = st.part(st.count)
		check(whole != st and _field_is(whole, field, value) and Storage.same_stack(whole, st), "stack field %s: part() keeps it (%s)" % [field, whole])
		var cell: PackedByteArray = PackedByteArray()
		cell.resize(EditLog.STACK_BYTES)
		EditLog.write_stack(cell, 0, st)
		var cell_read: Array = EditLog.read_stack(cell, 0)
		var from_cell: ItemStack = cell_read[0]
		var cell_valid: bool = cell_read[1]
		check(cell_valid and from_cell != null and _field_is(from_cell, field, value) and Storage.same_stack(from_cell, st),
			"stack field %s: a chest's cell carries it (EditLog.write_stack / read_stack: %s)" % [field, from_cell])
		var slot: PackedByteArray = PackedByteArray()
		NetProtocol.write_slot(slot, st)
		var slot_read: Array = NetProtocol.read_slot(slot, 0)
		var from_slot: ItemStack = slot_read[0]
		var slot_size: int = slot_read[1]
		check(slot_size == slot.size() and from_slot != null and _field_is(from_slot, field, value) and Storage.same_stack(from_slot, st),
			"stack field %s: the bag's slot on the wire carries it (NetProtocol.write_slot / read_slot: %s)" % [field, from_slot])
		var sheet: CharacterSave.Sheet = CharacterSave.Sheet.new()
		sheet.name = "fields"
		sheet.class_id = "paladin"
		sheet.stacks[0] = st
		var file: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(sheet))
		var from_file: ItemStack = file.character.stacks[0] if file.ok() else null
		check(file.ok() and file.fitted.is_empty() and from_file != null and _field_is(from_file, field, value) and Storage.same_stack(from_file, st),
			"stack field %s: the character file carries it (CharacterSave: %s %s)" % [field, from_file, file.error])
	var known: PackedStringArray = PackedStringArray(STACK_FIELDS.keys())
	found.sort()
	known.sort()
	check_eq(found, known, "ItemStack's fields are the ones this test walks (one that left it goes out of STACK_FIELDS)")
	note("format-29: %d fields of a stack through copy, part, same_stack, a chest's cell, the bag's slot and the character file" % found.size())


func _check_swap() -> void:
	var inv: Inventory = Inventory.new(Config.INVENTORY_SLOTS, Config.HOTBAR_SLOTS)
	check_eq(Main.swap_slot(inv, "paladin", -1), -1, "X with no weapon: nothing")
	inv.add(&"hoe", 1)
	inv.add(&"bow", 1)
	inv.add(&"sword_t1", 1)
	var sword: int = slot_of_item(inv, &"sword_t1")
	check_eq(Main.weapon_slot(inv, "paladin"), sword, "the paladin's weapon: the tier-1 sword before another class's bow")
	check_eq(Main.weapon_slot(inv, "miner"), slot_of_item(inv, &"bow"), "no class weapon: the first weapon")
	inv.select(slot_of_item(inv, &"hoe"))
	check_eq(Main.swap_slot(inv, "paladin", -1), sword, "X holding the hoe: the sword")
	inv.select(sword)
	check_eq(Main.swap_slot(inv, "paladin", slot_of_item(inv, &"hoe")), slot_of_item(inv, &"hoe"), "X holding the sword: back to the hoe")
	check_eq(Main.swap_slot(inv, "paladin", -1), -1, "X holding the sword, nothing remembered: nothing")
	var empty: int = inv.hotbar_size - 1
	check_eq(Main.swap_slot(inv, "paladin", empty), -1, "the remembered slot emptied: nothing")
	inv.slots[empty] = ItemStack.new(&"sword", 1, 0)
	inv.stack_at(sword).durability = 0
	check_eq(Main.weapon_slot(inv, "paladin"), empty, "the first sword broken: the whole one after it")
	inv.slots[empty] = ItemStack.new(&"sword_t2", 1, 0)
	inv.slots[empty].durability = 0
	check_eq(Main.weapon_slot(inv, "paladin"), sword, "both broken: the first, not another class's whole bow")
	inv.stack_at(sword).durability = 1
	check_eq(Main.weapon_slot(inv, "paladin"), sword, "the first mended: that one")


static func slot_of_item(inv: Inventory, id: StringName) -> int:
	for i: int in inv.hotbar_size:
		var st: ItemStack = inv.stack_at(i)
		if st != null and st.id == id:
			return i
	return -1


func _check_hotbar() -> void:
	var inv: Inventory = Inventory.new(Config.INVENTORY_SLOTS, Config.HOTBAR_SLOTS)
	check_eq(inv.hotbar_size, Config.HOTBAR_SLOTS, "hotbar size")
	check_eq(inv.selected, 0, "slot 0 selected at first")
	check(inv.selected_stack() == null and inv.selected_action() == -1, "empty hand: no action")
	for id: StringName in TOOLS:
		inv.add(id, 1)
	inv.add(&"wild_healing", 4)
	for i: int in TOOLS.size():
		inv.select(i)
		var id: StringName = inv.selected_stack().id
		check_eq(inv.selected_action(), TOOLS[id], "slot %d (%s) plays its action" % [i, id])
	inv.select(6)
	check_eq(inv.selected_action(), -1, "a gatherable plays no action")
	inv.select(0)
	inv.select_offset(-1)
	check_eq(inv.selected, Config.HOTBAR_SLOTS - 1, "Q from the first slot wraps to the last")
	inv.select_offset(1)
	check_eq(inv.selected, 0, "E from the last slot wraps to the first")
	inv.select_offset(3)
	check_eq(inv.selected, 3, "E three times")
	inv.select(Config.HOTBAR_SLOTS)
	check_eq(inv.selected, 3, "slots past the hotbar cannot be selected")
	inv.select(-1)
	check_eq(inv.selected, 3, "negative slot ignored")
	var emitted: Array[int] = [0]
	inv.changed.connect(func() -> void: emitted[0] += 1)
	inv.select(3)
	check_eq(emitted[0], 0, "selecting the same slot emits nothing")
	inv.select(4)
	check_eq(emitted[0], 1, "selecting another slot emits changed")
	# The items go to the hotbar first.
	var fresh: Inventory = Inventory.new()
	fresh.add(&"sword", 1)
	check_eq(fresh.stack_at(0).id, &"sword", "first item lands in hotbar slot 0")


## Slots: the hotbar centred at the bottom, the inventory rows above it, all inside the view.
func _check_hud_layout() -> void:
	for view: Vector2i in [Vector2i(480, 270), Vector2i(480, 336), Vector2i(581, 270)]:
		var h: int = Config.HOTBAR_SLOTS
		var first: Vector2i = Hud.slot_origin(0, h, view)
		var last: Vector2i = Hud.slot_origin(h - 1, h, view)
		check_eq(first.y + Hud.SLOT + Hud.BOTTOM, view.y, "hotbar sits %d px above the bottom (%s)" % [Hud.BOTTOM, view])
		check(absi(first.x - (view.x - (last.x + Hud.SLOT))) <= 1, "hotbar centred (%s)" % view)
		var rects: Array[Rect2i] = []
		for i: int in Config.INVENTORY_SLOTS:
			var r: Rect2i = Rect2i(Hud.slot_origin(i, h, view), Vector2i(Hud.SLOT, Hud.SLOT))
			check(Rect2i(Vector2i.ZERO, view).encloses(r), "slot %d inside the view %s" % [i, view])
			for other: Rect2i in rects:
				check(not other.intersects(r), "slot %d does not overlap another" % i)
			rects.append(r)
		check(Hud.slot_origin(h, h, view).y < first.y - Hud.SLOT, "inventory rows above the hotbar")
	var hud: Hud = Hud.new()
	add_node(hud)
	var inv: Inventory = Inventory.new()
	hud.bind(inv)
	check(inv.changed.is_connected(hud._redraw_soon), "the HUD redraws when the inventory changes")
	var other: Inventory = Inventory.new()
	hud.bind(other)
	check(not inv.changed.is_connected(hud._redraw_soon), "rebinding disconnects the old inventory")
	check_eq(hud.layer, 10, "HUD on its own canvas layer (no camera, no evening)")
	hud.toggle_open()
	check(hud.open, "toggle opens")
	hud.toggle_open()
	check(not hud.open, "toggle closes")
	check_eq(Hud.DIGITS.size(), 10, "ten digits")


func _check_give_flag() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--give=pickaxe,stone_a:30,wild_healing:3:fine,wild_buff:2:common"]))
	check_eq(o.errors.size(), 0, "--give parses (%s)" % str(o.errors))
	check_eq(o.give.size(), 4, "four entries")
	if o.give.size() == 4:
		check_eq(o.give[0], [&"pickaxe", 1, -1], "count defaults to 1")
		check_eq(o.give[1], [&"stone_a", 30, -1], "count")
		check_eq(o.give[2], [&"wild_healing", 3, ItemDB.Grade.FINE], "grade fine")
		check_eq(o.give[3], [&"wild_buff", 2, ItemDB.Grade.COMMON], "grade common")
	for bad: String in ["--give=", "--give=nothing", "--give=stone_a:0", "--give=stone_a:x", "--give=stone_a:3:fine",
			"--give=wild_healing:3:best", "--give=wild_healing:3:fine:x", "--give=pickaxe,,hoe"]:
		check_eq(CliOptions.parse(PackedStringArray([bad])).errors.size(), 1, "%s is one error" % bad)
	var o2: CliOptions = CliOptions.parse(PackedStringArray(["--test-select=3", "--test-inventory", "--test-aim=20,-4",
		"--test-action=sword:2", "--test-action-lineup"]))
	check_eq(o2.errors.size(), 0, "test flags parse (%s)" % str(o2.errors))
	check_eq([o2.test_select, o2.test_inventory, o2.test_aim], [3, true, Vector2(20, -4)], "select, inventory, aim")
	check_eq(o2.test_action, [RigData.Anim.SWORD, 1] as Array[int], "--test-action=sword:2 = frame index 1")
	check_eq(o2.test_action_lineup, -1, "--test-action-lineup without a frame = middle")
	check_eq(CliOptions.parse(PackedStringArray(["--test-action=throw"])).test_action, [RigData.Anim.THROW, -1] as Array[int],
		"--test-action without a frame = middle")
	check_eq(CliOptions.parse(PackedStringArray(["--test-action-lineup=6"])).test_action_lineup, 5, "lineup frame 6")
	for bad: String in ["--test-select=0", "--test-select=%d" % (Config.HOTBAR_SLOTS + 1), "--test-aim=3", "--test-aim=a,b",
			"--test-action=walk", "--test-action=dance", "--test-action=pickaxe:7", "--test-action=sword:0",
			"--test-action-lineup=7"]:
		check_eq(CliOptions.parse(PackedStringArray([bad])).errors.size(), 1, "%s is one error" % bad)
	var kit: Inventory = Inventory.new()
	var lost: int = 0
	for entry: Array in ItemDB.debug_kit():
		var id: StringName = entry[0]
		var count: int = entry[1]
		var grade: int = entry[2] if entry.size() > 2 else -1
		check(ItemDB.has(id), "debug kit item %s exists" % id)
		lost += kit.add(id, count, grade)
	check_eq(lost, 0, "the debug kit fits an empty inventory")
	check_eq(kit.free_slots(), ItemDB.DEBUG_KIT_FREE_SLOTS, "M3-fix: the debug kit leaves %d slots free" % ItemDB.DEBUG_KIT_FREE_SLOTS)
	# A herbalist with the kit picks the two herbs the kit holds only as common: both FINE stacks find a
	# slot (with the kit filling all 24 slots, M3a, both were refused as "inventory full").
	var field: WorldData = WorldData.new(Vector2i(8, 8))
	field.set_value(WorldData.Layer.VEGETATION, Vector2i(5, 4), WorldItems.value_of(&"wild_buff"))
	field.set_value(WorldData.Layer.VEGETATION, Vector2i(3, 4), WorldItems.value_of(&"wild_poison"))
	var feet: Vector2 = Vector2(4 * Config.TILE + 8, 4 * Config.TILE + 12)
	var buff: WorldItems.Outcome = WorldItems.pickup(field, feet, WorldItems.HERB_CLASS, kit, Vector2i(5, 4))
	var poison: WorldItems.Outcome = WorldItems.pickup(field, feet, WorldItems.HERB_CLASS, kit, Vector2i(3, 4))
	check(buff.ok() and buff.grade == ItemDB.Grade.FINE and poison.ok() and poison.grade == ItemDB.Grade.FINE,
		"a herbalist with the debug kit picks wild_buff and wild_poison as FINE (%s, %s)" % [buff.why, poison.why])
	for i: int in TOOLS.size():
		check_eq(kit.stack_at(i).def().kind, ItemDB.Kind.TOOL, "debug kit: hotbar slot %d holds a tool" % i)


## main.tscn: Q / E move the hotbar selection, Tab opens the inventory grid, F5 gives the debug kit,
## the HUD shows the local player's inventory.
func _check_main_keys() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var player: Player = main.player
	if not check(player != null and main.hud != null, "main has a player and a HUD"):
		return
	check(main.hud.inventory == player.inventory, "HUD shows the local player's inventory")
	check(player.controls, "the offline local player has controls")
	check_eq(player.inventory.free_slots(), Config.INVENTORY_SLOTS - _given_slots() - 2,
		"starts with the --give items, (M4a) the class weapon and (R82) the torches only")
	check_eq(player.inventory.stack_at(Config.START_WEAPON_SLOT).id, Combat.class_weapon(player.class_id()),
		"M4a: the class weapon in its hotbar slot")
	check_eq(player.inventory.selected, Config.START_WEAPON_SLOT, "playtest start-1: and in hand")
	_press(&"debug_give")
	await await_frames(1)
	check_eq(player.inventory.stack_at(0).id, &"pickaxe", "F5 gives the debug kit (pickaxe first)")
	player.inventory.select(0)
	_press(&"hotbar_next")
	await await_frames(1)
	check_eq(player.inventory.selected, 1, "E selects the next slot")
	_press(&"hotbar_prev")
	_press(&"hotbar_prev")
	await await_frames(1)
	check_eq(player.inventory.selected, Config.HOTBAR_SLOTS - 1, "Q twice wraps to the last slot")
	_press(&"toggle_inventory")
	await await_frames(1)
	check(main.hud.open, "Tab opens the inventory")
	_press(&"toggle_inventory")
	await await_frames(1)
	check(not main.hud.open, "Tab closes it")
	# X (● §1, R58): the tool held -> the weapon -> that tool again, with the real keys from here on.
	var inv: Inventory = player.inventory
	var weapon: int = Main.weapon_slot(inv, player.class_id())
	var tool: int = -1
	for i: int in inv.hotbar_size:
		if i != weapon and inv.stack_at(i) != null and Gear.base(inv.stack_at(i).id) == &"hoe":
			tool = i
	if check(weapon >= 0 and tool > 0, "setup: the weapon and the hoe in the hotbar (%d, %d)" % [weapon, tool]):
		inv.select(tool)
		_key(KEY_X)
		await await_frames(1)
		check_eq(inv.selected, weapon, "X: the hoe -> the weapon")
		_key(KEY_X)
		await await_frames(1)
		check_eq(inv.selected, tool, "X again: back to the hoe")
		# The weapon breaks in his hand with another behind it: X takes that, and X again goes back to the hoe, not to the broken one.
		var free: int = inv.hotbar_size - 1
		var kept: Array[ItemStack] = [inv.slots[weapon], inv.slots[free]]
		inv.slots[weapon] = ItemStack.new(&"sword_t2", 1, 0)
		inv.slots[free] = ItemStack.new(&"sword_t1", 1, 0)
		for second_too: bool in [false, true]:
			inv.select(tool)
			_key(KEY_X)
			await await_frames(1)
			check_eq(inv.selected, weapon, "X: the silver sword")
			inv.slots[weapon].durability = 0
			inv.slots[free].durability = 0 if second_too else 1
			_key(KEY_X)
			await await_frames(1)
			check_eq(inv.selected, tool if second_too else free, "it breaks, X: %s" % ("nothing whole to go to: the hoe, as ever" if second_too else "the iron one"))
			_key(KEY_X)
			await await_frames(1)
			check_eq(inv.selected, weapon if second_too else tool, "and X again: %s" % ("the broken one" if second_too else "the hoe"))
			inv.slots[weapon].durability = 1
		# No weapon at all, a broken thing in his hand: X does nothing.
		var bag: Array[ItemStack] = inv.slots.duplicate()
		inv.slots.fill(null)
		inv.slots[tool] = ItemStack.new(&"armor_t1", 1, 0)
		inv.slots[tool].durability = 0
		inv.select(tool)
		_key(KEY_X)
		await await_frames(1)
		check_eq(inv.selected, tool, "no weapon: X does nothing")
		inv.slots.assign(bag)
		inv.slots[weapon] = kept[0]
		inv.slots[free] = kept[1]
		inv.select(tool)
	# C: the hand panel. While it is open a skill key is refused, marked on its own slot.
	inv.add(&"log", 9)
	_key(KEY_C)
	await await_frames(1)
	check(main.crafting_open() and main.hud.crafting.station.kind == Crafting.HAND, "C opens the hand panel")
	var slots: Dictionary[int, int] = {KEY_1: Skills.Slot.IDENTITY, KEY_2: Skills.Slot.WEAPON, KEY_3: Skills.Slot.CHOICE, KEY_R: Skills.Slot.SIGNATURE}
	for code: int in slots:
		await await_frames(1)  # out of the physics frame: after a slow frame several physics steps run before a key is read
		player.skills.refused_slot = -1
		_key(code as Key)
		for t: int in 3:
			await tree.physics_frame
		check_eq(player.skills.refused_slot, slots[code], "%s is its own skill slot" % OS.get_keycode_string(code as Key))
	_key(KEY_C)
	await await_frames(2)  # from a physics frame: the key is read in the next frame
	check(not main.crafting_open(), "C closes the panel")
	main.spawn("archer")
	check(main.hud.inventory == main.player.inventory, "respawn rebinds the HUD")


func _given_slots() -> int:
	var inv: Inventory = Inventory.new()
	for entry: Array in CliOptions.current().give:
		var id: StringName = entry[0]
		var count: int = entry[1]
		var grade: int = entry[2]
		inv.add(id, count, grade)
	return Config.INVENTORY_SLOTS - inv.free_slots()


## The key itself, down and up (the project's input map decides what it is).
static func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)


static func _press(action: StringName) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up: InputEventAction = InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
