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
## the magic action and lets a bolt go (combat/combat.gd); its icon is drawn in code. Throw still has none.
## Tool icons: no art exists, so they are PROVISIONAL placeholders drawn in code (items/item_icons.gd).
## Gatherable and material art: 04-env "본 제작" candidates (not yet adopted), copied to art/items/.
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
## (ARMOR), appended at the end of the table, their icons drawn in code (PLACEHOLDERS).
## M12a: RELIC = the boss's relic (Config.BOSS_RELIC, its shown name in NamesKo.ITEMS): kept, used up only by the relic bench's
## altar upgrade (items/crafting.gd); "use" does nothing with it; it stays in the inventory on death (○ gameplay-design §2.6 "퀘스트 아이템
## 제외", WorldItems.death_drop_counts); the merchant neither sells nor buys it; the chest takes it. Appended at the end of the table.
enum Kind { TOOL, MATERIAL, GATHERABLE, PLACEABLE, POTION, SEED, CONSUMABLE, ARMOR, BUILD, MONEY, FOOD, RELIC }
## NONE = the item has no grade. COMMON = 일반, FINE = 상급.
enum Grade { NONE, COMMON, FINE }

const KIND_NAMES: PackedStringArray = ["tool", "material", "gatherable", "placeable", "potion", "seed", "consumable", "armor",
	"build", "money", "food", "relic"]
## M7a: the icons of the wood and the ingots (04-env 묶음 2 #62 log, #46 planks, #42 / #44 ingots: the 3/4 icons v02, like the
## stone block and the ores; whether material icons are 3/4 v02 or front v03 is ○ brief §5.7).
const WOOD_ICONS: Dictionary[StringName, String] = {
	&"log": "item_log_v02.png", &"planks": "item_planks_a_v02.png",
	&"ingot_copper": "item_ingot_copper_a_v02.png", &"ingot_iron": "item_ingot_iron_a_v02.png",
}
## M7a: the placeable stations and the chest, by item, with the 04-env picture their inventory icon is shrunk from
## (ItemIcons.fit_icon: a PLACEHOLDER composed from the placed picture; no icon art exists).
const STATION_ITEMS: Dictionary[StringName, Array] = {
	&"workbench": [WorldData.PLACEABLE_WORKBENCH, "res://art/env/workbench_v03.png"],
	&"anvil": [WorldData.PLACEABLE_ANVIL, "res://art/env/anvil_v03.png"],
	&"relic_bench": [WorldData.PLACEABLE_RELIC, "res://art/env/relic_bench_v03.png"],
	&"storage_chest": [WorldData.PLACEABLE_CHEST, "res://art/env/storage_chest_v02.png"],
}
## M7b: the build pieces' icons (PLACEHOLDERS composed from our art: no icon art exists): parts of the build sheet
## (04-env build_stone_candA_v02: the stone wall = the lone wall top's upper rows over the lone face's lower rows, the door =
## the closed door's arch over its threshold rows, the floor = floor piece A) and of the lantern post (its lantern head), as
## [source rect, place in the 16x16 icon] pairs (ItemIcons.texture_for).
const BUILD_SHEET: String = "res://art/env/build_stone_candA_v02.png"
const LANTERN_POST: String = "res://art/env/prop_lantern_post_c_v03_lit.png"
const BUILD_ICONS: Dictionary[StringName, Array] = {
	&"stone_wall": [BUILD_SHEET, [[Rect2i(0, 0, 16, 7), Vector2i(0, 0)], [Rect2i(0, 63, 16, 9), Vector2i(0, 7)]]],
	&"door": [BUILD_SHEET, [[Rect2i(64, 48, 16, 8), Vector2i(0, 0)], [Rect2i(64, 64, 16, 8), Vector2i(0, 8)]]],
	&"stone_floor": [BUILD_SHEET, [[Rect2i(64, 32, 16, 16), Vector2i(0, 0)]]],
	&"lantern": [LANTERN_POST, [[Rect2i(8, 5, 16, 16), Vector2i(0, 0)]]],
}
## M5b: holy water's icon (04-env 묶음 2 #58 "a small glass vial of holy water", 판정 좋음; the a / b / c vials are
## candidates, a is the first of the two marked good).
const HOLY_WATER_ICON: String = "item_holy_water_a_v02.png"
## M6a: the 04-env items strip (items_v04_strip.png, 18 icons of 16x16 in a row) holds the potion icons:
## its 4th, 5th and 6th icons are the red, amber and poison potions (04-env/prompts.md "1차 판정 뒤 손질"
## 작은 것 #21, #22, #23; v04 = the last touch-up, the poison cork rust). The file is copied whole
## (byte-identical) and an icon is a region of it.
const ITEMS_STRIP: String = "items_v04_strip.png"
const STRIP_POTIONS: Dictionary[StringName, int] = {&"potion_healing": 3, &"potion_buff": 4, &"potion_poison": 5}
## M5a: the strip's first three icons are the seed bags of the three crops (04-env prompts.md 1차 시험 #18~#20 "씨앗
## 봉투", bands in the crop colours: healing red, buff amber, poison yellow with rust; v03/v04 손질).
const STRIP_SEEDS: Dictionary[StringName, int] = {&"seed_healing": 0, &"seed_buff": 1, &"seed_poison": 2}
## IMPL (M3-fix): inventory slots the debug kit leaves free (debug_kit()). M4a: 3 on an empty inventory,
## so the offline player's start weapon (Config.START_WEAPON_SLOT) still leaves the M3-fix two.
const DEBUG_KIT_FREE_SLOTS: int = 3
const GRADE_NAMES: PackedStringArray = ["none", "common", "fine"]
## M8a: the money item's id (items/shop.gd).
const MONEY: StringName = &"money"
const ART_DIR: String = "res://art/items/"


## One item kind.
class ItemDef:
	extends RefCounted
	var id: StringName
	var kind: int
	## Inventory icon (16x16). Empty for code-drawn icons (`icon_code`).
	var icon_path: String
	## Placeholder icon drawn in code (items/item_icons.gd), for items without art.
	var icon_code: StringName
	## How a gatherable looks where it grows or lies in the world (empty: same as the icon / none).
	var world_path: String
	var stack_max: int
	var graded: bool
	## RigData body action played by "use" (-1: none).
	var action: int
	## M3a: WorldData placeable value "use" puts on the target tile (PLACEABLE_NONE: none).
	var place: int = WorldData.PLACEABLE_NONE
	## M6a: the icon is this region of the icon file (an empty rect: the whole file).
	var icon_region: Rect2i = Rect2i()
	## M6a: a potion's effect (Potions.Effect; -1: not a potion).
	var effect: int = -1
	## M7a: full durability (0 = none: only the tier-1 gear has it, Config.GEAR_DURABILITY), the base item a tier-1 weapon
	## stands for (&"" = itself; Gear.base), its tier (0 = the basic items), and whether the icon is the placed picture
	## shrunk to 16x16 (icon_path then names that picture; ItemIcons.fit_icon).
	var durability: int = 0
	var base: StringName = &""
	var tier: int = 0
	var icon_fit: bool = false
	## M7b: the icon is composed from parts of icon_path ([Rect2i source, Vector2i place] pairs; empty = none).
	var icon_parts: Array = []
	## R89: the element on it and the item it is without (&"" = none; items/element.gd).
	var element: StringName = &""
	var plain: StringName = &""

	func _init(p_id: StringName, p_kind: int, p_stack: int, p_graded: bool = false, p_action: int = -1) -> void:
		id = p_id
		kind = p_kind
		stack_max = p_stack
		graded = p_graded
		action = p_action

	## R89: this piece of gear with `p_element` on it: an item of its own, otherwise the same.
	func with_element(p_element: StringName) -> ItemDef:
		var d: ItemDef = ItemDef.new(StringName("%s_%s" % [id, p_element]), kind, stack_max, graded, action)
		d.icon_path = icon_path
		d.icon_code = icon_code
		d.durability = durability
		d.base = base
		d.tier = tier
		d.element = p_element
		d.plain = id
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
	# Material: the cut stone block (04-env 묶음 2 #61, "건설 재료 덤"), the 3/4 icon v02 (whether
	# material icons are 3/4 v02 or front v03 is ○ brief §5.7).
	_art(&"stone_block", Kind.MATERIAL, Config.STACK_MATERIAL, false, "item_stone_block_v02.png")
	# Gatherables (04-env 묶음 2, size 16): wild herbs grow as item_wild_* and are carried as the
	# picked sprig item_sprig_*; the herb clump, mushrooms and stones look the same in the world and
	# in the inventory.
	_art(&"wild_healing", Kind.GATHERABLE, Config.STACK_GATHERABLE, true, "item_sprig_healing_v02.png",
		"item_wild_healing_v02.png")
	_art(&"wild_buff", Kind.GATHERABLE, Config.STACK_GATHERABLE, true, "item_sprig_buff_v02.png",
		"item_wild_buff_v02.png")
	_art(&"wild_poison", Kind.GATHERABLE, Config.STACK_GATHERABLE, true, "item_sprig_poison_v02.png",
		"item_wild_poison_v02.png")
	_art(&"herb_clump", Kind.GATHERABLE, Config.STACK_GATHERABLE, true, "item_wild_herb_clump_v02.png")
	for m: String in ["a", "b", "c", "d", "ash"]:
		_art(StringName("mushroom_" + m), Kind.GATHERABLE, Config.STACK_GATHERABLE, false, "item_mushroom_%s_v02.png" % m)
	for s: String in ["a", "b", "c", "mossy", "veined", "mould"]:
		_art(StringName("stone_" + s), Kind.GATHERABLE, Config.STACK_GATHERABLE, false, "item_stone_%s_v02.png" % s)
	# M3a (appended: the wire sends items by index). Ores from mining (04-env 묶음 2 item_ore_*_a, the
	# ones the 04-env dungeon mockup uses), materials like the stone block.
	_art(&"ore_copper", Kind.MATERIAL, Config.STACK_MATERIAL, false, "item_ore_copper_a_v02.png")
	_art(&"ore_iron", Kind.MATERIAL, Config.STACK_MATERIAL, false, "item_ore_iron_a_v02.png")
	# The torch (gameplay-design §3.0 ● R11: "기본 키트 (횃불, 발판)"; M8a: the merchant sells it, items/shop.gd): the
	# debug kit and --give hand it out too (debug). No torch item art exists: the icon is drawn in code
	# (items/item_icons.gd) and the placed torch is the 04-env ground lantern (lit), the only floor
	# light a player puts down in the 04-env art (world/fixture_view.gd). PROVISIONAL stack size (99, the
	# materials' Config.STACK_MATERIAL) and kind PLACEABLE (README "임시값" M3a 횃불).
	var torch: ItemDef = ItemDef.new(&"torch", Kind.PLACEABLE, Config.STACK_MATERIAL)
	torch.icon_code = &"torch"
	torch.place = WorldData.PLACEABLE_TORCH
	_add(torch)
	# M4a (appended): the cleric's basic attack (Config.CLASS_WEAPONS, PROVISIONAL): plays the magic action
	# (03-pixel base_body_v03_magic, no hand tool drawn) and lets a holy-light bolt go (Combat).
	_tool(&"holy_light", RigData.Anim.MAGIC)
	# M6a (appended): the three potions (● game-concept §12 R28: one per crop, healing / buff / status = poison;
	# ● brief §5.7 R29: their colours follow the crops). Graded like the herbs they are brewed from (COMMON /
	# FINE). Icons: regions of the 04-env items strip (STRIP_POTIONS). Kind POTION: "use" drinks, the
	# herbalist's skill throws (items/potions.gd); they play no tool action (def.action -1).
	var potions: Array[StringName] = [&"potion_healing", &"potion_buff", &"potion_poison"]
	var effects: Array[int] = [Potions.Effect.HEAL, Potions.Effect.BUFF, Potions.Effect.POISON]
	for i: int in potions.size():
		var def: ItemDef = ItemDef.new(potions[i], Kind.POTION, Config.STACK_POTION, true)
		def.icon_path = ART_DIR + ITEMS_STRIP
		def.icon_region = Rect2i(STRIP_POTIONS[potions[i]] * 16, 0, 16, 16)
		def.effect = effects[i]
		_add(def)
	# M6a: the alchemy table (○ game-concept §9.7: the herbalist brews at it), a crafting station put down like
	# the torch (R81: made at the workbench, Config.FARM_RECIPES; also --give=alchemy_table). No item art: the icon is
	# drawn in code; the placed table is 04-env alchemy_table_v05.
	var table: ItemDef = ItemDef.new(&"alchemy_table", Kind.PLACEABLE, Config.STACK_MATERIAL)
	table.icon_code = &"alchemy_table"
	table.place = WorldData.PLACEABLE_ALCHEMY
	_add(table)
	# M5a (appended): the three crops' seeds (● game-concept §12 R28 crops; who may plant which is ● R37, Farming).
	# Kind SEED, no grade (PROVISIONAL: the grade is the harvest's, Config.CROP_GRADE_BY_HARVESTER), stack
	# Config.STACK_SEED. Icons: the items strip's seed bags (STRIP_SEEDS). No action: a click plants (like the torch).
	for seed_id: StringName in STRIP_SEEDS:
		var s: ItemDef = ItemDef.new(seed_id, Kind.SEED, Config.STACK_SEED)
		s.icon_path = ART_DIR + ITEMS_STRIP
		s.icon_region = Rect2i(STRIP_SEEDS[seed_id] * 16, 0, 16, 16)
		_add(s)
	# M5b (appended): holy water (● gameplay-design §3.0 R11 paladin row: anyone purifies a few tiles with it; the shop
	# that sells it: M8a, items/shop.gd). Kind CONSUMABLE, no grade, stack Config.STACK_HOLY_WATER. No action of its own: a click
	# pours it (Config.HOLY_WATER_ANIM, items/purify.gd). How it is had is PROVISIONAL (README "M5b 성수 얻기": --give only; M8a:
	# the merchant, --give staying a debug path).
	_art(&"holy_water", Kind.CONSUMABLE, Config.STACK_HOLY_WATER, false, HOLY_WATER_ICON)
	# M7a (appended): wood (logs: the tree is M7b, until then --give; planks are sawn at the workbench) and the ingots
	# smelted at the anvil (README "임시값" M7a 작업대 체인), materials like the ores.
	for wood_id: StringName in WOOD_ICONS:
		_art(wood_id, Kind.MATERIAL, Config.STACK_MATERIAL, false, WOOD_ICONS[wood_id])
	# M7a: the three stations and the storage chest, put down like the alchemy table (PROVISIONAL: made at the previous
	# station, the workbench by hand; --give gives them too). Icons: the placed 04-env picture shrunk (PLACEHOLDER).
	for station_id: StringName in STATION_ITEMS:
		var st: ItemDef = ItemDef.new(station_id, Kind.PLACEABLE, Config.STACK_MATERIAL)
		st.place = STATION_ITEMS[station_id][0]
		st.icon_path = STATION_ITEMS[station_id][1]
		st.icon_fit = true
		_add(st)
	# M7a: the tier-1 weapons (● gameplay-design §3.5: tier 1 anyone's at the anvil): each plays its base weapon's body
	# action and attacks like it, harder (Config.GEAR_T1_BASE, GEAR_T1_DAMAGE_PCT), and wears (Config.GEAR_DURABILITY).
	# Icons: the base weapon's code icon with a gold tier mark (PLACEHOLDER, ItemIcons). No new looks (● R21).
	_weapons(Config.GEAR_T1_BASE, 1)
	# M7a: the one armour piece (○ gameplay-design §2.4 "방어력"; README "임시값" M7a 갑옷), worn in the armour slot.
	_armor(&"armor_t1", 1)
	# M7b (appended): the axe (○ game-concept §12 R37 "벌목 도구는 도끼"; a hand recipe from stones, Config.BUILD_RECIPES): a
	# hand tool with its own body action (03-pixel base_body_v03_axe, ● brief §5.6 R25: the tool is drawn into the action).
	# Icon drawn in code (PLACEHOLDER, no axe icon art).
	_tool(&"axe", RigData.Anim.AXE)
	# M7b: the four build pieces (○ gameplay-design §3.3 "벽·바닥·문·작업대·조명은 공용"; ● R37 walls are stone only), made at
	# the basic workbench (Config.BUILD_RECIPES). Stack Config.STACK_MATERIAL. Icons composed from the build art (BUILD_ICONS).
	for piece_id: StringName in BUILD_ICONS:
		var b: ItemDef = ItemDef.new(piece_id, Kind.BUILD, Config.STACK_MATERIAL)
		var spec: Array = BUILD_ICONS[piece_id]
		b.icon_path = spec[0]
		b.icon_parts = spec[1]
		_add(b)
	# M8a (appended): money (● R41; PROVISIONAL Config.STACK_MONEY, the shown name in NamesKo.ITEMS). No item art: a silver
	# coin drawn in code (ItemIcons, PLACEHOLDER).
	var money: ItemDef = ItemDef.new(MONEY, Kind.MONEY, Config.STACK_MONEY)
	money.icon_code = MONEY
	_add(money)
	# M11a (appended): the hides (● gameplay-design §3.0 R11 archer row, §3.4: the archer's kill leaves the hide whole, anyone else's
	# damages it; the worn hide is also the shop's 일반 가죽, the same item, README "M11a 일반 가죽"), materials. Icons: 04-env 묶음 2 #52
	# a tanned flat hide and #54 a dark folded one (ours, copied to art/items). The meat: no art, a code icon (PLACEHOLDER), eaten
	# with left click (Kind.FOOD, Config.MEAT_HEAL_HP).
	_art(&"hide_fine", Kind.MATERIAL, Config.STACK_MATERIAL, false, "item_leather_a_v02.png")
	_art(&"hide_worn", Kind.MATERIAL, Config.STACK_MATERIAL, false, "item_leather_c_v03.png")
	var meat: ItemDef = ItemDef.new(&"meat", Kind.FOOD, Config.STACK_MATERIAL)
	meat.icon_code = &"meat"
	meat.effect = Potions.Effect.HEAL
	_add(meat)
	# M11b (appended): the archer's snare (○ gameplay-design §3.4 "올가미"; ○ 덫 is not built), the rare material a capture gives (● game-concept
	# §4; the placeholder name 희귀 정수) and the rare armour it is required for (Config.ARMOR_DEFENCE, GEAR_DURABILITY; ● R21 no new looks).
	var snare: ItemDef = ItemDef.new(Capture.SNARE, Kind.CONSUMABLE, Config.STACK_SNARE)
	snare.icon_code = Capture.SNARE
	_add(snare)
	var essence: ItemDef = ItemDef.new(Config.RARE_MATERIAL, Kind.MATERIAL, Config.STACK_MATERIAL)
	essence.icon_code = Config.RARE_MATERIAL
	_add(essence)
	_armor(&"armor_rare", 2)
	# M12a (appended): the boss's relic (● game-concept §9.3 R49: the boss drop is what the altar's next tier needs; ○ gameplay-design §5 one per
	# player; the shown name in NamesKo.ITEMS). No art: a code icon (PLACEHOLDER, ItemIcons: a dark reliquary with the
	# demon-orange fire of the heretic side, ● brief §5.7 R49).
	var relic: ItemDef = ItemDef.new(Config.BOSS_RELIC, Kind.RELIC, Config.STACK_RELIC)
	relic.icon_code = Config.BOSS_RELIC
	_add(relic)
	# 2-3 (appended; ● gameplay-design §7 R75's dungeon): silver ore, mined only in the second dungeon (Walls.ORE_SILVER); R79: smelted for the
	# silver gear below. The old set's icon is a code picture (PLACEHOLDER).
	var silver: ItemDef = ItemDef.new(&"ore_silver", Kind.MATERIAL, Config.STACK_MATERIAL)
	silver.icon_code = &"ore_silver"
	_add(silver)
	# 2-3 (appended; ● gameplay-design §9 R77): the corrupted saint's relic, one per player at its kill; ● R79: the relic bench raises a tier-1
	# altar with it. The old set's icon is a code picture (PLACEHOLDER: a cracked halo over a torn vestment).
	var saint: ItemDef = ItemDef.new(Config.SAINT_RELIC, Kind.RELIC, Config.STACK_RELIC)
	saint.icon_code = Config.SAINT_RELIC
	_add(saint)
	# 2-3 (appended; ● gameplay-design §7 R79): the silver ingot, the five silver weapons (the tier-1 weapons' rule: Config.GEAR_T2_BASE) and the
	# silver armour. The old set's icons are code pictures (PLACEHOLDERS: a weapon's is its base's with a silver mark).
	var ingot: ItemDef = ItemDef.new(&"ingot_silver", Kind.MATERIAL, Config.STACK_MATERIAL)
	ingot.icon_code = &"ingot_silver"
	_add(ingot)
	_weapons(Config.GEAR_T2_BASE, 2)
	_armor(&"armor_t2", 2)
	# R89 (appended; docs/loop.md B): the element crystals, the magic circle and every better weapon and armour with each element on it (Element).
	# NetProtocol.CARRYING_FLAG leaves 7 bits for an item's index + 1: at most 127 items.
	for crystal: StringName in Element.CRYSTALS:
		_art(crystal, Kind.MATERIAL, Config.STACK_MATERIAL, false, "item_%s_f01.png" % crystal)
	var circle: ItemDef = ItemDef.new(&"magic_circle", Kind.PLACEABLE, Config.STACK_MATERIAL)
	circle.place = WorldData.PLACEABLE_CIRCLE
	circle.icon_path = "res://art/env/magic_circle_f01.png"
	circle.icon_fit = true
	_add(circle)
	for gear_id: StringName in _order.filter(func(id: StringName) -> bool: return _table[id].durability > 0):
		for element: StringName in Element.ALL:
			_add(_table[gear_id].with_element(element))
	for dust: StringName in Dust.ALL:  # R89, the last: 116 of 127
		_art(dust, Kind.CONSUMABLE, Config.STACK_DUST, false, "item_%s_f01.png" % dust)


## The better weapons of `bases` (item -> its basic weapon) at tier `tier`: each plays its base's body action and attacks like it (Gear).
static func _weapons(bases: Dictionary[StringName, StringName], tier: int) -> void:
	for id: StringName in bases:
		var base_def: ItemDef = _table[bases[id]]
		var w: ItemDef = ItemDef.new(id, Kind.TOOL, Config.STACK_TOOL, false, base_def.action)
		w.icon_code = base_def.icon_code
		w.base = base_def.id
		w.tier = tier
		w.durability = Config.GEAR_DURABILITY.get(id, 0)
		_add(w)


## An armour piece (Config.ARMOR_DEFENCE), its old icon the code picture of its own id.
static func _armor(id: StringName, tier: int) -> void:
	var a: ItemDef = ItemDef.new(id, Kind.ARMOR, Config.STACK_TOOL)
	a.icon_code = id
	a.tier = tier
	a.durability = Config.GEAR_DURABILITY.get(id, 0)
	_add(a)


static func _tool(id: StringName, action: int) -> void:
	var def: ItemDef = ItemDef.new(id, Kind.TOOL, Config.STACK_TOOL, false, action)
	def.icon_code = id
	_add(def)


static func _art(id: StringName, kind: int, stack: int, graded: bool, icon: String, world: String = "") -> void:
	var def: ItemDef = ItemDef.new(id, kind, stack, graded)
	def.icon_path = ART_DIR + icon
	def.world_path = ART_DIR + (world if not world.is_empty() else icon)
	_add(def)


static func _add(def: ItemDef) -> void:
	_table[def.id] = def
	_order.append(def.id)
