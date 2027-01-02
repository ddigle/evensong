class_name ItemDB
extends RefCounted
## Item definitions (M2a): one typed table of every item the slice has so far. Constants and pure
## functions only; per-player state is in items/inventory.gd.
##
## Kinds: TOOL (held in the hotbar, "use" plays its body action, gameplay-design §1 ○ "좌클릭 = 들고
## 있는 도구 사용"), MATERIAL (made or bought, kept), GATHERABLE (picked up in the world, §3.4 ○).
## M6a: POTION (brewed at the alchemy table, items/crafting.gd; drunk or thrown, items/potions.gd) and the
## alchemy table, a PLACEABLE like the torch.
## M2a has no gathering, crafting or world effect: items come from the debug give (--give, F5).
##
## Tools = the hand tools that have a body action of their own (● brief §5.6 R25: the tool is drawn
## into the action). The magic and throw actions have no hand tool (cleric prayer / heal, herbalist
## potion throw: skills and potions, not M2), so no item plays them (README "임시값"). M4a: the cleric's
## basic attack is a tool kind item too, `holy_light` (PROVISIONAL, Config.CLASS_WEAPONS), which plays
## the magic action and lets a bolt go (combat/combat.gd). Throw still has none.
## Icons: items/item_icons.gd, by the item's id.
##
## Grade (● gameplay-design §3.4 / §3.0: a herb the herbalist picks is 상급, anyone else's 일반): only
## herbs are graded. Whether mushrooms, stones or tools have grades is not in the docs (PROVISIONAL:
## no). Stacks of different grades do not merge.

## M3a: PLACEABLE = put on a floor tile by "use" (the torch; M6a: the alchemy table).
## M6a: POTION = drunk with "use" (left click), thrown with the herbalist's skill (items/potions.gd).
## M5b: CONSUMABLE = used up on a target tile with "use" (holy water purifies the corrupted tiles around it,
## items/purify.gd).
## M7a: ARMOR = worn in the inventory's armour slot (items/gear.gd; a click while it is selected puts it on).
## M7a also adds the wood and the ingots (MATERIAL), the three stations and the storage chest (PLACEABLE, items/crafting.gd,
## items/storage.gd) and the tier-1 weapons (TOOL: each plays its base weapon's action, Config.GEAR_T1_BASE), all at the
## end of the table (the wire sends items by index).
## M7b: BUILD = a build piece (items/building.gd: a click puts one down on the target tile, at the light's cost; right-click
## takes a built one down): the stone wall, the door, the stone floor and the lantern post. The axe (TOOL, its own body
## action RigData.Anim.AXE) chops trees (world/forest.gd). Both appended at the end.
## M8a: MONEY = the currency (● gameplay-design §3.0 R41: money; its name is not decided, PROVISIONAL NamesKo.ITEMS): an item
## like any other (it stacks, drops, goes into the chest and half of it into the death bag), paid to and by the merchant
## (items/shop.gd). "Use" does nothing with it. Appended at the end of the table.
## M11a: FOOD = eaten with "use" through the M6 drink path (items/potions.gd: a click, Config.DRINK_ANIM, it works on the effect
## frame); it is no potion (nobody throws it, it does not splash). The hides are materials.
## M11b: the snare (CONSUMABLE, thrown at a rare creature with "use": items/capture.gd), the rare material (MATERIAL) and the rare armour
## (ARMOR), appended at the end of the table.
## M12a: RELIC = the boss's relic (Config.BOSS_RELIC, its shown name in NamesKo.ITEMS): kept, used up only by the relic bench's
## altar upgrade (items/crafting.gd); "use" does nothing with it; it stays in the inventory on death (○ gameplay-design §2.6 "퀘스트 아이템
## 제외", WorldItems.death_drop_counts); the merchant neither sells nor buys it; the chest takes it. Appended at the end of the table.
enum Kind { TOOL, MATERIAL, GATHERABLE, PLACEABLE, POTION, SEED, CONSUMABLE, ARMOR, BUILD, MONEY, FOOD, RELIC }
## NONE = the item has no grade. COMMON = 일반, FINE = 상급.
enum Grade { NONE, COMMON, FINE }

const KIND_NAMES: PackedStringArray = ["tool", "material", "gatherable", "placeable", "potion", "seed", "consumable", "armor",
	"build", "money", "food", "relic"]
## M7a: the placeable stations and the chest, by item: what they put down.
const STATION_ITEMS: Dictionary[StringName, int] = {
	&"workbench": WorldData.PLACEABLE_WORKBENCH,
	&"anvil": WorldData.PLACEABLE_ANVIL,
	&"relic_bench": WorldData.PLACEABLE_RELIC,
	&"storage_chest": WorldData.PLACEABLE_CHEST,
}
## IMPL (M3-fix): inventory slots the debug kit leaves free (debug_kit()). M4a: 3 on an empty inventory,
## so the offline player's start weapon (Config.START_WEAPON_SLOT) still leaves the M3-fix two.
const DEBUG_KIT_FREE_SLOTS: int = 3
const GRADE_NAMES: PackedStringArray = ["none", "common", "fine"]
## M8a: the money item's id (items/shop.gd).
const MONEY: StringName = &"money"


## One item kind.
class ItemDef:
	extends RefCounted
	var id: StringName
	var kind: int
	var stack_max: int
	var graded: bool
	## RigData body action played by "use" (-1: none).
	var action: int
	## M3a: WorldData placeable value "use" puts on the target tile (PLACEABLE_NONE: none).
	var place: int = WorldData.PLACEABLE_NONE
	## M6a: a potion's effect (Potions.Effect; -1: not a potion).
	var effect: int = -1
	## M7a: full durability (0 = none: only the tier-1 gear has it, Config.GEAR_DURABILITY), the base item a tier-1 weapon
	## stands for (&"" = itself; Gear.base) and its tier (0 = the basic items).
	var durability: int = 0
	var base: StringName = &""
	var tier: int = 0
	## R89: the element on it and the item it is without (&"" = none; items/element.gd).
	var element: StringName = &""
	var plain: StringName = &""
	## format-29: the part an armour is worn on (Gear.PARTS: 0 the top, then hat, gloves, bottom, shoes, cloak). This build has tops and
	## hats: the other four have their places (Inventory.worn, the character's file, the wire) and no piece yet.
	var part: int = 0

	func _init(p_id: StringName, p_kind: int, p_stack: int, p_graded: bool = false, p_action: int = -1) -> void:
		id = p_id
		kind = p_kind
		stack_max = p_stack
		graded = p_graded
		action = p_action

	## R89: this piece of gear with `p_element` on it: an item of its own, otherwise the same.
	func with_element(p_element: StringName) -> ItemDef:
		var d: ItemDef = ItemDef.new(StringName("%s_%s" % [id, p_element]), kind, stack_max, graded, action)
		d.durability = durability
		d.base = base
		d.tier = tier
		d.element = p_element
		d.plain = id
		d.part = part
		return d

	func is_tool() -> bool:
		return kind == Kind.TOOL

	func is_potion() -> bool:
		return kind == Kind.POTION

	## M7a: worn in the armour slot.
	func is_armor() -> bool:
		return kind == Kind.ARMOR

	## M7b: a build piece (items/building.gd).
	func is_build() -> bool:
		return kind == Kind.BUILD

	## M8a: the currency (items/shop.gd).
	func is_money() -> bool:
		return kind == Kind.MONEY

	## M11a: eaten through the drink path (items/potions.gd).
	func is_food() -> bool:
		return kind == Kind.FOOD

	## M12a: the boss's relic (kept out of the death bag).
	func is_relic() -> bool:
		return kind == Kind.RELIC


static var _table: Dictionary[StringName, ItemDef] = {}
static var _order: Array[StringName] = []
## Where the trial's items begin in _order (set_trial); 0: there are none. 0 and nothing else: that is what it reads as before this script's own values are
## set, and the recipes may be built that early (which script is loaded first is not ours to say).
static var _trial_from: int = 0


## Every item id in table order (tools, material, gatherables).
static func ids() -> Array[StringName]:
	_build()
	return _order.duplicate()


static func has(id: StringName) -> bool:
	_build()
	return _table.has(id)


## Number of items (the wire sends an item as its index in table order, M2b).
static func count() -> int:
	_build()
	return _order.size()


## Index of `id` in table order, or -1.
static func index_of(id: StringName) -> int:
	_build()
	return _order.find(id)


## Item id at table index `index`, or &"" outside the table.
static func id_at(index: int) -> StringName:
	_build()
	return _order[index] if index >= 0 and index < _order.size() else &""


## Whether `grade` is a grade an item `id` can be stored with (ungraded: NONE; graded: COMMON / FINE).
static func valid_grade(id: StringName, grade: int) -> bool:
	var def: ItemDef = get_def(id)
	if def == null:
		return false
	return grade == Grade.NONE if not def.graded else (grade == Grade.COMMON or grade == Grade.FINE)


## The definition of `id`, or null.
static func get_def(id: StringName) -> ItemDef:
	_build()
	return _table.get(id, null)


## The stored grade of `id` for a requested grade (-1 = default): ungraded items are always NONE,
## graded ones COMMON unless FINE was asked for. An unknown item gives -1.
static func normalize_grade(id: StringName, grade: int = -1) -> int:
	var def: ItemDef = get_def(id)
	if def == null:
		return -1
	if not def.graded:
		return Grade.NONE
	return Grade.FINE if grade == Grade.FINE else Grade.COMMON


## Grade from its name in GRADE_NAMES ("--give=wild_healing:3:fine"), -1 if unknown.
static func grade_from_name(text: String) -> int:
	return GRADE_NAMES.find(text)


## Debug kit (F5): every tool, (M3a) ten torches right after them (in the hotbar, slot 7), a few of most
## gatherable kinds, the material. It leaves DEBUG_KIT_FREE_SLOTS of the Config.INVENTORY_SLOTS slots
## free (M3-fix: with the torches it had filled all 24, so a herbalist's first FINE herb of a kind and
## every ore from mining found no slot): the two ash-side stones (stone_veined, stone_mould, which lie
## on the surface's ash zones) are left out for that. M4a: the mossy stone (it lies on the surface's
## grass) is left out too, for the offline start weapon's slot. The cleric's holy light is not in it
## (the cleric starts with it; --give=holy_light gives it to anyone).
static func debug_kit() -> Array[Array]:
	return [
		[&"pickaxe", 1], [&"hoe", 1], [&"sickle", 1], [&"watering_can", 1], [&"sword", 1], [&"bow", 1], [&"torch", 10],
		[&"wild_healing", 12], [&"mushroom_a", 5], [&"stone_a", 30], [&"stone_block", 8],
		[&"wild_healing", 3, Grade.FINE], [&"wild_buff", 4], [&"wild_poison", 2], [&"herb_clump", 6],
		[&"mushroom_b", 3], [&"mushroom_c", 2], [&"mushroom_d", 1], [&"mushroom_ash", 2],
		[&"stone_b", 4], [&"stone_c", 4],
	]


static func _build() -> void:
	if not _table.is_empty():
		return
	# Tools: one per body action that draws a hand tool (● brief §5.6 R25, 03-pixel/prompts.md 10차).
	_tool(&"pickaxe", RigData.Anim.PICKAXE)
	_tool(&"hoe", RigData.Anim.HOE)
	_tool(&"sickle", RigData.Anim.SICKLE)
	_tool(&"watering_can", RigData.Anim.WATERING)
	_tool(&"sword", RigData.Anim.SWORD)
	_tool(&"bow", RigData.Anim.BOW)
	# Material: the cut stone block.
	_plain(&"stone_block", Kind.MATERIAL, Config.STACK_MATERIAL, false)
	# Gatherables: the wild herbs are carried as a picked sprig; the herb clump, mushrooms and stones look the same in the
	# world and in the inventory.
	_plain(&"wild_healing", Kind.GATHERABLE, Config.STACK_GATHERABLE, true)
	_plain(&"wild_buff", Kind.GATHERABLE, Config.STACK_GATHERABLE, true)
	_plain(&"wild_poison", Kind.GATHERABLE, Config.STACK_GATHERABLE, true)
	_plain(&"herb_clump", Kind.GATHERABLE, Config.STACK_GATHERABLE, true)
	for m: String in ["a", "b", "c", "d", "ash"]:
		_plain(StringName("mushroom_" + m), Kind.GATHERABLE, Config.STACK_GATHERABLE, false)
	for s: String in ["a", "b", "c", "mossy", "veined", "mould"]:
		_plain(StringName("stone_" + s), Kind.GATHERABLE, Config.STACK_GATHERABLE, false)
	# M3a (appended: the wire sends items by index). Ores from mining, materials like the stone block.
	_plain(&"ore_copper", Kind.MATERIAL, Config.STACK_MATERIAL, false)
	_plain(&"ore_iron", Kind.MATERIAL, Config.STACK_MATERIAL, false)
	# The torch (gameplay-design §3.0 ● R11: "기본 키트 (횃불, 발판)"; M8a: the merchant sells it, items/shop.gd): the
	# debug kit and --give hand it out too (debug). PROVISIONAL stack size (99, the
	# materials' Config.STACK_MATERIAL) and kind PLACEABLE (README "임시값" M3a 횃불).
	var torch: ItemDef = ItemDef.new(&"torch", Kind.PLACEABLE, Config.STACK_MATERIAL)
	torch.place = WorldData.PLACEABLE_TORCH
	_add(torch)
	# M4a (appended): the cleric's basic attack (Config.CLASS_WEAPONS, PROVISIONAL): plays the magic action
	# (03-pixel base_body_v03_magic, no hand tool drawn) and lets a holy-light bolt go (Combat).
	_tool(&"holy_light", RigData.Anim.MAGIC)
	# M6a (appended): the three potions (● game-concept §12 R28: one per crop, healing / buff / status = poison;
	# ● brief §5.7 R29: their colours follow the crops). Graded like the herbs they are brewed from (COMMON /
	# FINE). Kind POTION: "use" drinks, the
	# herbalist's skill throws (items/potions.gd); they play no tool action (def.action -1).
	var potions: Array[StringName] = [&"potion_healing", &"potion_buff", &"potion_poison"]
	var effects: Array[int] = [Potions.Effect.HEAL, Potions.Effect.BUFF, Potions.Effect.POISON]
	for i: int in potions.size():
		var def: ItemDef = ItemDef.new(potions[i], Kind.POTION, Config.STACK_POTION, true)
		def.effect = effects[i]
		_add(def)
	# M6a: the alchemy table (○ game-concept §9.7: the herbalist brews at it), a crafting station put down like
	# the torch (R81: made at the workbench, Config.FARM_RECIPES; also --give=alchemy_table).
	var table: ItemDef = ItemDef.new(&"alchemy_table", Kind.PLACEABLE, Config.STACK_MATERIAL)
	table.place = WorldData.PLACEABLE_ALCHEMY
	_add(table)
	# M5a (appended): the three crops' seeds (● game-concept §12 R28 crops; who may plant which is ● R37, Farming).
	# Kind SEED, no grade (PROVISIONAL: the grade is the harvest's, Config.CROP_GRADE_BY_HARVESTER), stack
	# Config.STACK_SEED. No action: a click plants (like the torch).
	for seed_id: StringName in [&"seed_healing", &"seed_buff", &"seed_poison"] as Array[StringName]:
		var s: ItemDef = ItemDef.new(seed_id, Kind.SEED, Config.STACK_SEED)
		_add(s)
	# M5b (appended): holy water (● gameplay-design §3.0 R11 paladin row: anyone purifies a few tiles with it; the shop
	# that sells it: M8a, items/shop.gd). Kind CONSUMABLE, no grade, stack Config.STACK_HOLY_WATER. No action of its own: a click
	# pours it (Config.HOLY_WATER_ANIM, items/purify.gd). How it is had is PROVISIONAL (README "M5b 성수 얻기": --give only; M8a:
	# the merchant, --give staying a debug path).
	_plain(&"holy_water", Kind.CONSUMABLE, Config.STACK_HOLY_WATER, false)
	# M7a (appended): wood (logs: the tree is M7b, until then --give; planks are sawn at the workbench) and the ingots
	# smelted at the anvil (README "임시값" M7a 작업대 체인), materials like the ores.
	for wood_id: StringName in [&"log", &"planks", &"ingot_copper", &"ingot_iron"] as Array[StringName]:
		_plain(wood_id, Kind.MATERIAL, Config.STACK_MATERIAL, false)
	# M7a: the three stations and the storage chest, put down like the alchemy table (PROVISIONAL: made at the previous
	# station, the workbench by hand; --give gives them too).
	for station_id: StringName in STATION_ITEMS:
		var st: ItemDef = ItemDef.new(station_id, Kind.PLACEABLE, Config.STACK_MATERIAL)
		st.place = STATION_ITEMS[station_id]
		_add(st)
	# M7a: the tier-1 weapons (● gameplay-design §3.5: tier 1 anyone's at the anvil): each plays its base weapon's body
	# action and attacks like it, harder (Config.GEAR_T1_BASE, GEAR_T1_DAMAGE_PCT), and wears (Config.GEAR_DURABILITY).
	# No new looks (● R21).
	_weapons(Config.GEAR_T1_BASE, 1)
	# M7a: the one armour piece (○ gameplay-design §2.4 "방어력"; README "임시값" M7a 갑옷), worn in the armour slot.
	_armor(&"armor_t1", 1)
	# M7b (appended): the axe (○ game-concept §12 R37 "벌목 도구는 도끼"; a hand recipe from stones, Config.BUILD_RECIPES): a
	# hand tool with its own body action (03-pixel base_body_v03_axe, ● brief §5.6 R25: the tool is drawn into the action).
	_tool(&"axe", RigData.Anim.AXE)
	# M7b: the four build pieces (○ gameplay-design §3.3 "벽·바닥·문·작업대·조명은 공용"; ● R37 walls are stone only), made at
	# the basic workbench (Config.BUILD_RECIPES). Stack Config.STACK_MATERIAL.
	for piece_id: StringName in [&"stone_wall", &"door", &"stone_floor", &"lantern"] as Array[StringName]:
		var b: ItemDef = ItemDef.new(piece_id, Kind.BUILD, Config.STACK_MATERIAL)
		_add(b)
	# M8a (appended): money (● R41; PROVISIONAL Config.STACK_MONEY, the shown name in NamesKo.ITEMS).
	var money: ItemDef = ItemDef.new(MONEY, Kind.MONEY, Config.STACK_MONEY)
	_add(money)
	# M11a (appended): the hides (● gameplay-design §3.0 R11 archer row, §3.4: the archer's kill leaves the hide whole, anyone else's
	# damages it; the worn hide is also the shop's 일반 가죽, the same item, README "M11a 일반 가죽"), materials. The meat: eaten
	# with left click (Kind.FOOD, Config.MEAT_HEAL_HP).
	_plain(&"hide_fine", Kind.MATERIAL, Config.STACK_MATERIAL, false)
	_plain(&"hide_worn", Kind.MATERIAL, Config.STACK_MATERIAL, false)
	var meat: ItemDef = ItemDef.new(&"meat", Kind.FOOD, Config.STACK_MATERIAL)
	meat.effect = Potions.Effect.HEAL
	_add(meat)
	# M11b (appended): the archer's snare (○ gameplay-design §3.4 "올가미"; ○ 덫 is not built), the rare material a capture gives (● game-concept
	# §4; the placeholder name 희귀 정수) and the rare armour it is required for (Config.ARMOR_DEFENCE, GEAR_DURABILITY; ● R21 no new looks).
	var snare: ItemDef = ItemDef.new(Capture.SNARE, Kind.CONSUMABLE, Config.STACK_SNARE)
	_add(snare)
	var essence: ItemDef = ItemDef.new(Config.RARE_MATERIAL, Kind.MATERIAL, Config.STACK_MATERIAL)
	_add(essence)
	_armor(&"armor_rare", 2)
	# M12a (appended): the boss's relic (● game-concept §9.3 R49: the boss drop is what the altar's next tier needs; ○ gameplay-design §5 one per
	# player; the shown name in NamesKo.ITEMS).
	var relic: ItemDef = ItemDef.new(Config.BOSS_RELIC, Kind.RELIC, Config.STACK_RELIC)
	_add(relic)
	# 2-3 (appended; ● gameplay-design §7 R75's dungeon): silver ore, mined only in the second dungeon (Walls.ORE_SILVER); R79: smelted for the
	# silver gear below.
	var silver: ItemDef = ItemDef.new(&"ore_silver", Kind.MATERIAL, Config.STACK_MATERIAL)
	_add(silver)
	# 2-3 (appended; ● gameplay-design §9 R77): the corrupted saint's relic, one per player at its kill; ● R79: the relic bench raises a tier-1
	# altar with it.
	var saint: ItemDef = ItemDef.new(Config.SAINT_RELIC, Kind.RELIC, Config.STACK_RELIC)
	_add(saint)
	# 2-3 (appended; ● gameplay-design §7 R79): the silver ingot, the five silver weapons (the tier-1 weapons' rule: Config.GEAR_T2_BASE) and the
	# silver armour.
	var ingot: ItemDef = ItemDef.new(&"ingot_silver", Kind.MATERIAL, Config.STACK_MATERIAL)
	_add(ingot)
	_weapons(Config.GEAR_T2_BASE, 2)
	_armor(&"armor_t2", 2)
	# R89 (appended; docs/loop.md B): the element crystals, the magic circle and every better weapon and armour with each element on it (Element).
	# An item's index + 1 is one byte on the wire and in the files, and 255 is never an item: at most NetProtocol.ITEMS_MAX (254) items (v29;
	# until then the altar carrier's flag shared the held-item byte: 127).
	for crystal: StringName in Element.CRYSTALS:
		_plain(crystal, Kind.MATERIAL, Config.STACK_MATERIAL, false)
	var circle: ItemDef = ItemDef.new(&"magic_circle", Kind.PLACEABLE, Config.STACK_MATERIAL)
	circle.place = WorldData.PLACEABLE_CIRCLE
	_add(circle)
	for gear_id: StringName in _order.filter(func(id: StringName) -> bool: return _table[id].durability > 0):
		for element: StringName in Element.ALL:
			_add(_table[gear_id].with_element(element))
	for dust: StringName in Dust.ALL:  # R89
		_plain(dust, Kind.CONSUMABLE, Config.STACK_DUST, false)
	# The hats (appended; docs/design/gear.md 1), then each with each element on it.
	_armor(&"hat_t1", 1, Gear.PART_HAT)
	_armor(&"hat_t2", 2, Gear.PART_HAT)
	for hat: StringName in [&"hat_t1", &"hat_t2"] as Array[StringName]:
		for element: StringName in Element.ALL:
			_add(_table[hat].with_element(element))
	for dish: StringName in Meal.DISHES:  # appended: 127 of 254 (NetProtocol.ITEMS_MAX)
		_plain(dish, Kind.FOOD, Config.STACK_MATERIAL, false)
	_weapons(Config.SILVER_TOOL_BASE, 2)  # appended, the 128th: the silver axe (no durability: Config.GEAR_DURABILITY has none of it)
	_plain(&"ore_third", Kind.MATERIAL, Config.STACK_MATERIAL, false)  # appended, the 129th: the third dungeon's ore (Walls.ORE_THIRD)
	_plain(&"rune_steady", Kind.MATERIAL, Config.STACK_RUNE, false)  # appended, the 130th: the first rune stone (RuneStone)
	# The third dungeon's bar and gear (appended, 131 to 159; docs/design/gear-third.md), then each piece with each element on it.
	_plain(&"ingot_third", Kind.MATERIAL, Config.STACK_MATERIAL, false)
	_weapons(Config.GEAR_T3_BASE, 3)
	_armor(&"armor_t3", 3)
	_armor(&"hat_t3", 3, Gear.PART_HAT)
	for third: StringName in Config.GEAR_REPAIR_THIRD:
		for element: StringName in Element.ALL:
			_add(_table[third].with_element(element))
	_add(ItemDef.new(Config.DEMON_RELIC, Kind.RELIC, Config.STACK_RELIC))  # appended, the 160th: what the third dungeon's boss leaves


## The thief's blades (Config.THIEF_GEAR) stand at the end of the table in a game with --test-thief only (Main, by its own flags; the menu puts
## them away). Their numbers are not kept for them: what comes to the table next takes them, so no file is written while they are here
## (SaveStore.stage), and the flag plays in no session (CliOptions).
static func set_trial(on: bool) -> void:
	_build()
	if on == trial():
		return
	Collection.test_entries = Config.COLLECTION_TEST_ENTRIES if on else []  # and his collection page with them
	if on:
		_trial_from = _order.size()
		for id: StringName in Config.THIEF_GEAR:
			var like: ItemDef = _table[Config.THIEF_GEAR[id]]
			if like.tier == 0:
				_tool(id, like.action)
			else:
				_weapons({id: Config.THIEF_WEAPON} as Dictionary[StringName, StringName], like.tier)
		for gear_id: StringName in _order.slice(_trial_from + 1):
			for element: StringName in Element.ALL:
				_add(_table[gear_id].with_element(element))
	else:
		for id: StringName in _order.slice(_trial_from):
			_table.erase(id)
		_order.resize(_trial_from)
		_trial_from = 0
	Crafting.forget()


static func trial() -> bool:
	return _trial_from > 0


## The better weapons of `bases` (item -> its basic weapon) at tier `tier`: each plays its base's body action and attacks like it (Gear).
static func _weapons(bases: Dictionary[StringName, StringName], tier: int) -> void:
	for id: StringName in bases:
		var base_def: ItemDef = _table[bases[id]]
		var w: ItemDef = ItemDef.new(id, Kind.TOOL, Config.STACK_TOOL, false, base_def.action)
		w.base = base_def.id
		w.tier = tier
		w.durability = Config.GEAR_DURABILITY.get(Config.THIEF_GEAR.get(id, id), 0)
		_add(w)


## An armour piece (Config.ARMOR_DEFENCE), worn on `part` (Gear.PARTS' place).
static func _armor(id: StringName, tier: int, part: int = Gear.PART_TOP) -> void:
	var a: ItemDef = ItemDef.new(id, Kind.ARMOR, Config.STACK_TOOL)
	a.part = part
	a.tier = tier
	a.durability = Config.GEAR_DURABILITY.get(id, 0)
	_add(a)


static func _tool(id: StringName, action: int) -> void:
	var def: ItemDef = ItemDef.new(id, Kind.TOOL, Config.STACK_TOOL, false, action)
	_add(def)


static func _plain(id: StringName, kind: int, stack: int, graded: bool) -> void:
	_add(ItemDef.new(id, kind, stack, graded))


static func _add(def: ItemDef) -> void:
	_table[def.id] = def
	_order.append(def.id)
