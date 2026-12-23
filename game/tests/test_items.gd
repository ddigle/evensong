extends "res://tests/base_test.gd"
## Items (M2a): the item table (kinds, stacks, grades, the tool -> body action map, icons: art files
## are 16x16 and code-drawn ones use only warm palette colours), the inventory (stacking, grades,
## overflow, full, remove, split, move / merge / swap, counts), the hotbar (select, Q / E wrap, the
## selected item's action), the HUD layout, the --give flag and the debug kit, and in main.tscn the
## hotbar keys, Tab and F5. M8a: money (kind MONEY). M11a: the hides and the meat (appended last).

const TOOLS: Dictionary[StringName, int] = {
	&"pickaxe": RigData.Anim.PICKAXE, &"hoe": RigData.Anim.HOE, &"sickle": RigData.Anim.SICKLE,
	&"watering_can": RigData.Anim.WATERING, &"sword": RigData.Anim.SWORD, &"bow": RigData.Anim.BOW,
}
## M4a: the cleric's basic attack, a tool kind item playing the magic action (not in the debug kit).
const M4_TOOLS: Dictionary[StringName, int] = {&"holy_light": RigData.Anim.MAGIC}
## Item -> [icon file, world file] (04-env "본 제작" names), written out here on purpose.
const ART: Dictionary[StringName, Array] = {
	&"stone_block": ["item_stone_block_v02.png", "item_stone_block_v02.png"],
	&"wild_healing": ["item_sprig_healing_v02.png", "item_wild_healing_v02.png"],
	&"wild_buff": ["item_sprig_buff_v02.png", "item_wild_buff_v02.png"],
	&"wild_poison": ["item_sprig_poison_v02.png", "item_wild_poison_v02.png"],
	&"herb_clump": ["item_wild_herb_clump_v02.png", "item_wild_herb_clump_v02.png"],
	&"mushroom_a": ["item_mushroom_a_v02.png", "item_mushroom_a_v02.png"],
	&"mushroom_b": ["item_mushroom_b_v02.png", "item_mushroom_b_v02.png"],
	&"mushroom_c": ["item_mushroom_c_v02.png", "item_mushroom_c_v02.png"],
	&"mushroom_d": ["item_mushroom_d_v02.png", "item_mushroom_d_v02.png"],
	&"mushroom_ash": ["item_mushroom_ash_v02.png", "item_mushroom_ash_v02.png"],
	&"stone_a": ["item_stone_a_v02.png", "item_stone_a_v02.png"],
	&"stone_b": ["item_stone_b_v02.png", "item_stone_b_v02.png"],
	&"stone_c": ["item_stone_c_v02.png", "item_stone_c_v02.png"],
	&"stone_mossy": ["item_stone_mossy_v02.png", "item_stone_mossy_v02.png"],
	&"stone_veined": ["item_stone_veined_v02.png", "item_stone_veined_v02.png"],
	&"stone_mould": ["item_stone_mould_v02.png", "item_stone_mould_v02.png"],
	&"ore_copper": ["item_ore_copper_a_v02.png", "item_ore_copper_a_v02.png"],
	&"ore_iron": ["item_ore_iron_a_v02.png", "item_ore_iron_a_v02.png"],
}
## M3a: materials (the rest of ART are gatherables) and placeables (code icon, the placeable they put).
const MATERIALS: Array[StringName] = [&"stone_block", &"ore_copper", &"ore_iron"]
const PLACEABLES: Dictionary[StringName, int] = {&"torch": WorldData.PLACEABLE_TORCH,
	&"alchemy_table": WorldData.PLACEABLE_ALCHEMY}
## M6a: the potions (kind POTION, graded like their herbs, icons: regions of the 04-env items strip).
const POTIONS: Dictionary[StringName, int] = {&"potion_healing": 3, &"potion_buff": 4, &"potion_poison": 5}
## M5a: the seeds (kind SEED, no grade, icons: the strip's first three, the seed bags).
const SEEDS: Dictionary[StringName, int] = {&"seed_healing": 0, &"seed_buff": 1, &"seed_poison": 2}
## M5b: holy water (kind CONSUMABLE, no grade, the 04-env vial a), appended after the seeds.
const CONSUMABLES: Dictionary[StringName, String] = {&"holy_water": "item_holy_water_a_v02.png"}
const HERBS: Array[StringName] = [&"wild_healing", &"wild_buff", &"wild_poison", &"herb_clump"]
## M7a (appended after holy water): wood and ingots (materials, 04-env v02 icons), the stations and the chest (placeables
## whose icon is their placed picture shrunk), the tier-1 weapons (tools playing their base weapon's action, the base's
## code icon) and the armour (kind ARMOR, a code icon). Written out here on purpose.
const M7_MATERIALS: Dictionary[StringName, String] = {&"log": "item_log_v02.png", &"planks": "item_planks_a_v02.png",
	&"ingot_copper": "item_ingot_copper_a_v02.png", &"ingot_iron": "item_ingot_iron_a_v02.png"}
const M7_PLACEABLES: Dictionary[StringName, Array] = {
	&"workbench": [WorldData.PLACEABLE_WORKBENCH, "res://art/env/workbench_v03.png"],
	&"anvil": [WorldData.PLACEABLE_ANVIL, "res://art/env/anvil_v03.png"],
	&"relic_bench": [WorldData.PLACEABLE_RELIC, "res://art/env/relic_bench_v03.png"],
	&"storage_chest": [WorldData.PLACEABLE_CHEST, "res://art/env/storage_chest_v02.png"]}
const M7_WEAPONS: Dictionary[StringName, StringName] = {&"sword_t1": &"sword", &"bow_t1": &"bow",
	&"holy_light_t1": &"holy_light", &"pickaxe_t1": &"pickaxe", &"sickle_t1": &"sickle"}
const M7_ARMOR: Array[StringName] = [&"armor_t1"]
## M7b (appended after the armour): the axe (a tool with its own action, a code icon) and the four build pieces (kind BUILD,
## stack 99, icons composed from their placed art). Written out here on purpose.
const M7B_TOOLS: Dictionary[StringName, int] = {&"axe": RigData.Anim.AXE}
const M7B_PIECES: Dictionary[StringName, String] = {&"stone_wall": "res://art/env/build_stone_candA_v02.png",
	&"door": "res://art/env/build_stone_candA_v02.png", &"stone_floor": "res://art/env/build_stone_candA_v02.png",
	&"lantern": "res://art/env/prop_lantern_post_c_v03_lit.png"}
## M8a (appended after the build pieces): money (kind MONEY, stack Config.STACK_MONEY, a code-drawn coin). Written out here.
const M8_MONEY: Array[StringName] = [&"money"]
## M11a (appended after money): the two hides (materials, 04-env icons, no grade) and the meat (kind FOOD, a code icon, eaten through
## the drink path). Written out here.
const M11_HIDES: Dictionary[StringName, String] = {&"hide_fine": "item_leather_a_v02.png", &"hide_worn": "item_leather_c_v03.png"}
const M11_FOOD: Array[StringName] = [&"meat"]
## M11b (appended after them): the snare (a consumable the capture spends), the rare material, the rare armour, their kinds and stacks; icons
## drawn in code. Written out here.
const M11B: Dictionary[StringName, Array] = {&"snare": [ItemDB.Kind.CONSUMABLE, 20], &"rare_essence": [ItemDB.Kind.MATERIAL, 99],
	&"armor_rare": [ItemDB.Kind.ARMOR, 1]}
## M12a: the boss's relic (its own kind, a code icon), appended at the table's end.
const M12_RELIC: Array[StringName] = [Config.BOSS_RELIC]
## 2-3 (R75, appended): silver ore (a material, a code icon in the old set).
const R75_ORES: Array[StringName] = [&"ore_silver"]
## R77: the corrupted saint's relic.
const R77_RELIC: Array[StringName] = [Config.SAINT_RELIC]
## R79 (appended): the silver ingot, the silver weapons (their base) and the silver armour. Written out here.
const R89: Array[StringName] = [&"crystal_fire", &"crystal_ice", &"crystal_earth", &"magic_circle"]
const R79_SILVER: Array[StringName] = [&"ingot_silver", &"sword_t2", &"bow_t2", &"holy_light_t2", &"pickaxe_t2", &"sickle_t2", &"armor_t2"]
const R79_WEAPONS: Dictionary[StringName, StringName] = {&"sword_t2": &"sword", &"bow_t2": &"bow", &"holy_light_t2": &"holy_light",
	&"pickaxe_t2": &"pickaxe", &"sickle_t2": &"sickle"}


func run() -> Array[String]:
	_check_table()
	_check_icons()
	_check_fable_icons()
	_check_add_and_stack()
	_check_grades()
	_check_full()
	_check_remove_split_move()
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
	check_eq(ids.size(), TOOLS.size() + M4_TOOLS.size() + ART.size() + PLACEABLES.size() + POTIONS.size() + SEEDS.size()
		+ CONSUMABLES.size() + m7 + m7b + m8 + m11 + m12 + r89,
		"item count = 6 tools (M4a: + holy_light) + 3 materials (M3a: 2 ores) + 15 gatherables + 1 placeable (M3a: the torch; M6a: + the alchemy table) + 3 potions (M6a) + 3 seeds (M5a) + holy water (M5b) + 14 (M7a) + 5 (M7b) + money (M8a) + 3 (M11a) + 3 (M11b) + the relic (M12a)")
	var before_m7: int = ids.size() - m7 - m7b - m8 - m11 - m12 - r89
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
			check_eq(def.icon_path, ItemDB.ART_DIR + M7_MATERIALS[id], "M7a: %s icon file" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M7a: %s stack size" % id)
			check(not def.graded and def.durability == 0 and def.action == -1, "M7a: %s no grade, durability, action" % id)
			continue
		if M7_PLACEABLES.has(id):
			check_eq(def.kind, ItemDB.Kind.PLACEABLE, "M7a: %s is a placeable" % id)
			check_eq(def.place, M7_PLACEABLES[id][0], "M7a: %s puts its placeable down" % id)
			check_eq(def.icon_path, M7_PLACEABLES[id][1], "M7a: %s icon from its placed picture" % id)
			check(def.icon_fit and def.icon_code.is_empty() and def.action == -1, "M7a: %s icon shrunk, no action" % id)
			continue
		if M7_WEAPONS.has(id):
			var base_def: ItemDB.ItemDef = ItemDB.get_def(M7_WEAPONS[id])
			check_eq(def.kind, ItemDB.Kind.TOOL, "M7a: %s is a tool" % id)
			check_eq(def.action, base_def.action, "M7a: %s plays its base weapon's action" % id)
			check_eq(def.base, base_def.id, "M7a: %s base" % id)
			check_eq(Gear.base(id), base_def.id, "M7a: Gear.base(%s)" % id)
			check_eq(def.tier, 1, "M7a: %s tier 1" % id)
			check_eq(def.durability, Config.GEAR_DURABILITY[id], "M7a: %s durability" % id)
			check_eq(String(def.icon_code), String(base_def.icon_code), "M7a: %s icon = its base's map (+ the tier mark)" % id)
			check_eq(def.stack_max, Config.STACK_TOOL, "M7a: %s stacks to one" % id)
			continue
		if M7B_TOOLS.has(id):
			check_eq(def.kind, ItemDB.Kind.TOOL, "M7b: %s is a tool" % id)
			check_eq(def.action, M7B_TOOLS[id], "M7b: %s plays the axe action" % id)
			check_eq(def.stack_max, Config.STACK_TOOL, "M7b: %s stacks to one" % id)
			check(def.durability == 0 and def.tier == 0 and not def.graded, "M7b: %s no durability, tier, grade" % id)
			check_eq(String(def.icon_code), String(id), "M7b: %s icon drawn in code" % id)
			continue
		if M7B_PIECES.has(id):
			check_eq(def.kind, ItemDB.Kind.BUILD, "M7b: %s is a build piece" % id)
			check(def.is_build() and not def.is_tool() and def.action == -1 and def.place == WorldData.PLACEABLE_NONE,
				"M7b: %s is put down by the building rules, not as a placeable or an action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M7b: %s stack size" % id)
			check_eq(def.icon_path, M7B_PIECES[id], "M7b: %s icon from its placed art" % id)
			check(not def.icon_parts.is_empty() and def.icon_code.is_empty(), "M7b: %s icon composed of parts" % id)
			check(Building.is_piece(id), "M7b: Building knows %s" % id)
			continue
		if M11_HIDES.has(id):
			check_eq(def.kind, ItemDB.Kind.MATERIAL, "M11a: %s is a material" % id)
			check_eq(def.icon_path, ItemDB.ART_DIR + M11_HIDES[id], "M11a: %s icon file" % id)
			check(not def.graded and def.action == -1, "M11a: %s has no grade and no action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M11a: %s stack size" % id)
			continue
		if R75_ORES.has(id):
			check(def.kind == ItemDB.Kind.MATERIAL and def.stack_max == Config.STACK_MATERIAL and not def.graded and def.action == -1,
				"R75: %s is a material like the other ores" % id)
			check_eq(String(def.icon_code), String(id), "R75: %s icon drawn in code (old set)" % id)
			continue
		if R79_WEAPONS.has(id):
			var silver_base: ItemDB.ItemDef = ItemDB.get_def(R79_WEAPONS[id])
			check(def.kind == ItemDB.Kind.TOOL and def.action == silver_base.action and def.base == silver_base.id and Gear.base(id) == silver_base.id
				and def.tier == 2 and def.stack_max == Config.STACK_TOOL and def.icon_code == silver_base.icon_code and not def.graded,
				"R79: %s is its base weapon made better (tier 2)" % id)
			check_eq(def.durability, Config.GEAR_DURABILITY[id], "R79: %s durability" % id)
			continue
		if id == &"armor_t2":
			check(def.is_armor() and not def.is_tool() and def.action == -1 and def.tier == 2 and def.stack_max == 1
				and def.durability == Config.GEAR_DURABILITY[id] and def.icon_code == id, "R79: the silver armour is worn, not used")
			continue
		if id == &"ingot_silver":
			check(def.kind == ItemDB.Kind.MATERIAL and def.stack_max == Config.STACK_MATERIAL and not def.graded and def.action == -1
				and def.icon_code == id, "R79: the silver ingot is a material")
			continue
		if M12_RELIC.has(id) or R77_RELIC.has(id):
			check_eq(def.kind, ItemDB.Kind.RELIC, "M12a: %s is a relic" % id)
			check(def.is_relic() and not def.is_tool() and def.action == -1 and def.place == WorldData.PLACEABLE_NONE,
				"M12a: %s is neither used nor placed" % id)
			check_eq(def.stack_max, Config.STACK_RELIC, "M12a: %s stack size" % id)
			check(not def.graded and def.durability == 0, "M12a: %s no grade, no durability" % id)
			check_eq(String(def.icon_code), String(id), "M12a: %s icon drawn in code" % id)
			continue
		if M11B.has(id):
			check_eq(def.kind, M11B[id][0], "M11b: %s kind" % id)
			check_eq(def.stack_max, M11B[id][1], "M11b: %s stack size" % id)
			check(not def.graded and def.action == -1, "M11b: %s no grade, no tool action (the click is its own)" % id)
			check_eq(String(def.icon_code), String(id), "M11b: %s icon drawn in code" % id)
			continue
		if M11_FOOD.has(id):
			check_eq(def.kind, ItemDB.Kind.FOOD, "M11a: %s is food" % id)
			check(def.is_food() and not def.is_potion() and def.action == -1, "M11a: %s is eaten by a click, no tool action" % id)
			check_eq(def.icon_code, id, "M11a: %s icon drawn in code" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "M11a: %s stack size" % id)
			continue
		if M8_MONEY.has(id):
			check_eq(def.kind, ItemDB.Kind.MONEY, "M8a: %s is money" % id)
			check(def.is_money() and not def.is_tool() and def.action == -1 and def.place == WorldData.PLACEABLE_NONE,
				"M8a: %s is neither used nor placed" % id)
			check_eq(def.stack_max, Config.STACK_MONEY, "M8a: %s stack size" % id)
			check(Config.STACK_MONEY <= 255, "M8a: a stack of %s fits the one-byte counts of drops, chests and the wire" % id)
			check(not def.graded and def.durability == 0 and def.tier == 0, "M8a: %s no grade, durability, tier" % id)
			check_eq(String(def.icon_code), String(id), "M8a: %s icon drawn in code" % id)
			continue
		if M7_ARMOR.has(id):
			check_eq(def.kind, ItemDB.Kind.ARMOR, "M7a: %s is armour" % id)
			check(def.is_armor() and not def.is_tool() and def.action == -1, "M7a: %s worn, not used" % id)
			check_eq(def.durability, Config.GEAR_DURABILITY[id], "M7a: %s durability" % id)
			check_eq(String(def.icon_code), String(id), "M7a: %s icon drawn in code" % id)
			continue
		if TOOLS.has(id) or M4_TOOLS.has(id):
			var want_action: int = TOOLS[id] if TOOLS.has(id) else M4_TOOLS[id]
			check_eq(def.kind, ItemDB.Kind.TOOL, "%s is a tool" % id)
			check_eq(def.action, want_action, "%s plays the %s action" % [id, RigData.ANIM_NAMES[want_action]])
			check_eq(def.stack_max, Config.STACK_TOOL, "%s stacks to STACK_TOOL" % id)
			check(not def.graded, "%s has no grade" % id)
			check_eq(String(def.icon_code), String(id), "%s icon is drawn in code" % id)
		elif PLACEABLES.has(id):
			check_eq(def.kind, ItemDB.Kind.PLACEABLE, "%s is a placeable" % id)
			check_eq(def.place, PLACEABLES[id], "%s puts its placeable down" % id)
			check_eq(def.action, -1, "%s plays no action" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL, "%s stack size" % id)
			check_eq(String(def.icon_code), String(id), "%s icon is drawn in code" % id)
		elif POTIONS.has(id):
			check_eq(def.kind, ItemDB.Kind.POTION, "%s is a potion" % id)
			check(def.is_potion() and not def.is_tool(), "%s: potion, not tool" % id)
			check_eq(def.action, -1, "%s plays no tool action (drink / throw are Potions')" % id)
			check_eq(def.stack_max, Config.STACK_POTION, "%s stack size" % id)
			check(def.graded, "%s graded (COMMON / FINE, like its herbs)" % id)
			check_eq(def.icon_path, ItemDB.ART_DIR + ItemDB.ITEMS_STRIP, "%s icon from the items strip" % id)
			check_eq(def.icon_region, Rect2i(POTIONS[id] * 16, 0, 16, 16), "%s icon region" % id)
			check(def.world_path.is_empty(), "%s grows nowhere" % id)
		elif SEEDS.has(id):
			check_eq(def.kind, ItemDB.Kind.SEED, "%s is a seed" % id)
			check_eq(def.action, -1, "%s plays no action (a click plants)" % id)
			check_eq(def.stack_max, Config.STACK_SEED, "%s stack size" % id)
			check(not def.graded, "%s has no grade (the harvest's grade is the harvester's)" % id)
			check_eq(def.icon_path, ItemDB.ART_DIR + ItemDB.ITEMS_STRIP, "%s icon from the items strip" % id)
			check_eq(def.icon_region, Rect2i(SEEDS[id] * 16, 0, 16, 16), "%s icon region" % id)
			check_eq(Farming.seed_kind(id), SEEDS[id] + 1, "%s plants crop %d" % [id, SEEDS[id] + 1])
		elif CONSUMABLES.has(id):
			check_eq(def.kind, ItemDB.Kind.CONSUMABLE, "%s is a consumable" % id)
			check_eq(def.action, -1, "%s plays no tool action (pouring is Purify's)" % id)
			check_eq(def.stack_max, Config.STACK_HOLY_WATER, "%s stack size" % id)
			check(not def.graded, "%s has no grade" % id)
			check_eq(def.icon_path, ItemDB.ART_DIR + CONSUMABLES[id], "%s icon file" % id)
			check(Purify.is_holy_water(id) and not Potions.is_potion(id), "%s: holy water, not a potion" % id)
		else:
			check_eq(def.action, -1, "%s plays no action" % id)
			check(def.icon_code.is_empty(), "%s icon is art" % id)
			var files: Array = ART.get(id, ["?", "?"])
			check_eq(def.icon_path, ItemDB.ART_DIR + str(files[0]), "%s icon file" % id)
			check_eq(def.world_path, ItemDB.ART_DIR + str(files[1]), "%s world file" % id)
			var want_kind: int = ItemDB.Kind.MATERIAL if MATERIALS.has(id) else ItemDB.Kind.GATHERABLE
			check_eq(def.kind, want_kind, "%s kind" % id)
			check_eq(def.stack_max, Config.STACK_MATERIAL if want_kind == ItemDB.Kind.MATERIAL else Config.STACK_GATHERABLE,
				"%s stack size" % id)
			check_eq(def.graded, HERBS.has(id), "%s graded only if a herb" % id)
	check_eq([kinds.get(ItemDB.Kind.TOOL, 0), kinds.get(ItemDB.Kind.MATERIAL, 0), kinds.get(ItemDB.Kind.GATHERABLE, 0),
		kinds.get(ItemDB.Kind.PLACEABLE, 0), kinds.get(ItemDB.Kind.POTION, 0), kinds.get(ItemDB.Kind.SEED, 0),
		kinds.get(ItemDB.Kind.CONSUMABLE, 0), kinds.get(ItemDB.Kind.ARMOR, 0), kinds.get(ItemDB.Kind.BUILD, 0),
		kinds.get(ItemDB.Kind.MONEY, 0), kinds.get(ItemDB.Kind.FOOD, 0)],
		[48, 15, 15, 7, 3, 3, 5, 12, 4, 1, 1],  # R89: + 3 dusts, 30 tools and 9 armours with an element, 3 crystals, the magic circle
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


## Art icons: 16x16 files that load (and the world pictures); code-drawn tool icons: 16x16, only
## palette colours, outline present, no cool grey (B > R) anywhere.
func _check_icons() -> void:
	for id: StringName in ItemDB.ids():
		var tex: Texture2D = ItemIcons.texture_for(id)
		if not check(tex != null, "%s has an icon" % id):
			continue
		check_eq(Vector2i(tex.get_size()), Vector2i(16, 16), "%s icon is 16x16" % id)
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		if not def.world_path.is_empty():
			var world: Texture2D = load(def.world_path) as Texture2D
			check(world != null and Vector2i(world.get_size()) == Vector2i(16, 16), "%s world picture 16x16" % id)
		check(ItemIcons.texture_for(id) == tex, "%s icon cached" % id)
	check(ItemIcons.texture_for(&"nothing") == null, "no icon for an unknown item")
	# M6a: a potion icon is exactly its 16x16 region of the strip (pixel by pixel).
	var strip: Image = LightGen.to_rgba8((load(ItemDB.ART_DIR + ItemDB.ITEMS_STRIP) as Texture2D).get_image())
	check_eq(strip.get_size(), Vector2i(288, 16), "the 04-env items strip: 18 icons of 16")
	var strip_icons: Dictionary[StringName, int] = POTIONS.duplicate()
	strip_icons.merge(SEEDS)  # M5a: the seed bags too
	for potion: StringName in strip_icons:
		var icon: Image = LightGen.to_rgba8(ItemIcons.texture_for(potion).get_image())
		var region: Image = strip.get_region(Rect2i(strip_icons[potion] * 16, 0, 16, 16))
		var diff: int = 0
		var opaque_px: int = 0
		for y: int in 16:
			for x: int in 16:
				if icon.get_pixel(x, y) != region.get_pixel(x, y):
					diff += 1
				if icon.get_pixel(x, y).a8 > 0:
					opaque_px += 1
		check(diff == 0 and opaque_px > 40, "%s icon = strip icon %d (%d differ, %d opaque)" % [potion, strip_icons[potion] + 1, diff, opaque_px])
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


## 2-3 (● R70): with ArtStyle.fable every item's icon is its new-set file (16x16, a byte copy of assets/concept/05-ui/fable-icons), the
## mushrooms and stones are their fable world pictures byte for byte, and the old set is back (the same old textures) with it off.
func _check_fable_icons() -> void:
	var src_dir: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/05-ui/fable-icons")
	var was: bool = ArtStyle.fable
	var old: Dictionary[StringName, Texture2D] = {}
	ArtStyle.fable = false
	for id: StringName in ItemDB.ids():
		old[id] = ItemIcons.texture_for(id)
	var old_upgrade: Texture2D = ItemIcons.texture_for(Config.ALTAR_UPGRADE)
	ArtStyle.fable = true
	var same_as_old: int = 0
	for id: StringName in ItemDB.ids():
		var path: String = ItemIcons.fable_path(id)
		if not Element.of(id).is_empty():  # R89: composed from its plain item's (test_element)
			check(ItemIcons.texture_for(id) != old[id], "fable: %s: from the new set's icon" % id)
			continue
		if not check(ResourceLoader.exists(path), "fable icon of %s exists" % id):
			continue
		var src: String = src_dir.path_join(path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(path) == FileAccess.get_md5(src),
			"fable icon of %s is a byte copy of fable-icons/%s" % [id, path.get_file()])
		var tex: Texture2D = ItemIcons.texture_for(id)
		check(tex != null and tex.resource_path == path and Vector2i(tex.get_size()) == Vector2i(16, 16),
			"fable: %s draws its 16x16 new icon" % id)
		if tex == old[id]:
			same_as_old += 1
		var def: ItemDB.ItemDef = ItemDB.get_def(id)
		if ItemView.FABLE_WORLD.has(String(id)) and def.world_path == def.icon_path:  # the herbs are carried as a picked sprig
			check_eq(FileAccess.get_md5(path), FileAccess.get_md5(ArtStyle.DIR + "item_%s_f01.png" % id),
				"fable: the %s icon is its world picture" % id)
	check_eq(same_as_old, 0, "fable: no item keeps its old icon")
	check(old_upgrade != null and ItemIcons.texture_for(Config.ALTAR_UPGRADE) == old_upgrade and ItemIcons.texture_for(&"nothing") == null,
		"fable: a code picture that is no item (the altar upgrade row) keeps its old look, an unknown item has none")
	ArtStyle.fable = false
	var back: int = 0
	for id: StringName in ItemDB.ids():
		if ItemIcons.texture_for(id) == old[id]:
			back += 1
	check_eq(back, ItemDB.count(), "old set: every item's old icon is back")
	ArtStyle.fable = was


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
