class_name Crafting
extends RefCounted
## M6a: crafting (○ gameplay-design §3.5 "작업대 근처에서 Tab"): stations, recipes and the craft rule, pure
## functions on WorldData + Inventory like items/world_items.gd, so M6b's host and M7's workbench, anvil and
## relic bench use the same frame (a station kind per placeable fixture, recipes per station). M6b: a session's
## craft is a CRAFT request (the recipe's index, recipe_at) that the host checks with station_of_kind_near (M6-fix:
## a station of the recipe's kind within reach, whatever is nearer) on its own data and position of the player and
## craft() on the player's inventory (net/session_host.gd).
## M6-fix, what a new station still needs besides its STATION_OF / STATION_ICON / WorldItems.FOOTPRINT_OF entries and
## its recipes (README "제작 틀"): its art in world/fixture_view.gd (tables only so far), the panel's rows
## (ui/crafting_panel.gd draws one input per row and one class mark, the herbalist's pouch) and its place / scroll.
## (M7a did all three: FixtureView draws every station, the panel draws up to three inputs a row and scrolls.)
##
## Station: a placeable fixture whose WorldData value is in STATION_OF; a player is at it while its feet tile
## is within Config.STATION_REACH_TILES (Chebyshev) of the footprint (station_near). M6a has one, the alchemy
## table (○ game-concept §9.7, gameplay-design §3.8 "조제대"), WorldData.PLACEABLE_ALCHEMY.
## Recipe: inputs (item, count, grade: an exact grade, or -1 = any) -> one output stack (item, count, grade),
## and the classes that may craft it (empty = anyone). M6a's recipes are the three potions (● game-concept
## §12 R28: one per crop) from the wild herbs (farmed crops are M5), Config.POTION_HERBS of one herb for one
## potion, one recipe per grade: COMMON herbs make a COMMON potion, FINE herbs a FINE one (the grade follows
## the inputs). Who may brew (● gameplay-design §3.0 R11 herbalist row "상급·최상급 약제, 상태이상 약제" are
## the herbalist's): every FINE potion and the poison potion (the status potion) only the herbalist; the
## COMMON healing and buff potions anyone (Config.COMMON_POTIONS_ANYONE, PROVISIONAL).
## Unlock (○ §3.5 "레시피는 재료를 처음 획득했을 때 해금"): with Config.RECIPES_UNLOCK_ON_FIRST_GET a recipe shows
## once the player has had each of its input items (any grade) in its inventory (Inventory.seen).
## A craft is atomic (craft): the class may, every input is there, and the output fits once the inputs are
## out; then the inputs leave (from the last slots first, so hotbar stacks stay longest) and the output goes
## in. Anything missing refuses it and changes nothing (PROVISIONAL: no room = refused, nothing dropped).
##
## M7a, the workbench chain (○ gameplay-design §3.5 "기본 작업대 → 모루(대장간) → 성물 제작대"; the slice's "2~3단계",
## game-concept §12; PROVISIONAL README "임시값" M7a 작업대 체인): three more stations, the basic workbench, the anvil and the
## relic bench (WorldData.PLACEABLE_WORKBENCH / ANVIL / RELIC), and hand recipes (HAND: no station; Main opens them once one
## is unlocked: M7a with Tab away from every station, M7-fix with their own key C, Main.toggle_hand). Their recipes are
## Config.STATION_RECIPES (anyone may craft them: ● §3.0 R11 tier 1 is anyone's at the anvil, and nothing else in the chain
## is a class's), appended after the potions so a CRAFT request's index (M6b) keeps its meaning. Each station is made at the
## one before it (the workbench by hand). M7c: a session's host crafts every one of them (CRAFT, net/session_host.gd).
## Repair recipes (one per item with durability, at the anvil, Config.GEAR_REPAIR_MATERIAL): its material gives the most
## worn one of that item the player carries its full durability back (Gear.most_worn; nothing worn = refused, "nothing to
## repair"); they show only while there is something to repair. M7-fix: only with Gear.repair_on (Config.GEAR_REPAIR_AT_ANVIL;
## off: WHY_NO_REPAIR, never shown). M7-rf (the human's decision, 2026-10-26: ● §3.0 R11 "공용 수행 = 누구나, 낮은 효율"):
## on, anyone repairs at the higher common cost, Config.GEAR_REPAIR_COST_ANYONE of the material (M7a took 1); the engineer's
## cheaper repair is the class-only tier and comes with the engineer (not in the slice).
## M7b: the build pieces at the basic workbench and the axe by hand (Config.BUILD_RECIPES, PROVISIONAL README "임시값" M7b),
## appended after the repairs (26..30), anyone's.
## M11b: the snare (the archer's, like the herbalist's poison potion) and the rare armour (Config.COLLECTION_RECIPES), and the rare armour's
## repair, appended after those. An Ingredient may take any of several items (`others`: the snare's wood and hide).
## M12a: the altar upgrade at the relic bench (Config.ALTAR_UPGRADE_RECIPES, ● game-concept §9.3 R49: the boss drop is the one thing it needs),
## appended after everything else: an upgrade recipe (Recipe.upgrade) outputs no item; craft() takes its one relic and raises the world's
## altar tier (WorldProgress.raise_altar, the `progress` the caller passes: offline Main's world). Refused with nothing spent at the slice's
## maximum tier (WHY_TIER_MAX) and where there is no world progress to raise (WHY_NO_ALTAR: a session's host until M12c, a test's bare
## inventory). Unlocked like any recipe: once the relic has been in the inventory (Inventory.seen).
## 2-3 (● gameplay-design §7 R79): the silver ingot, the silver gear and its repairs (Config.SILVER_RECIPES, GEAR_REPAIR_SILVER: the anvil's,
## anyone's, whatever the altar's tier), then the second altar upgrade (Config.ALTAR_UPGRADE2: the saint's relic), appended after everything else;
## the third (ALTAR_UPGRADE3) after the third boss's call.
## Each upgrade raises from one tier only (Config.ALTAR_UPGRADE_FROM): a relic on another tier is refused and kept (WHY_TIER_LOW, WHY_TIER_PAST;
## relics follow a character between worlds, so both happen). The raise to Config.ALTAR_CLEANSE_TIER also cleans the new light's land: it needs
## the surface (`surface`) with the altar standing on it (WHY_ALTAR_CARRIED) and gives the edits with the outcome (Outcome.edits, `cleansed`: the
## caller applies them, offline Main and a session's host alike).

## Station kinds. M7a: the workbench, the anvil, the relic bench, and HAND (no station).
const ALCHEMY: StringName = &"alchemy"
const WORKBENCH: StringName = &"workbench"
const ANVIL: StringName = &"anvil"
const RELIC: StringName = &"relic"
## R89: the magic circle (items/element.gd).
const CIRCLE: StringName = &"circle"
const HAND: StringName = &"hand"
## The station each placeable fixture is (its footprint: WorldItems.FOOTPRINT_OF).
const STATION_OF: Dictionary[int, StringName] = {WorldData.PLACEABLE_ALCHEMY: ALCHEMY,
	WorldData.PLACEABLE_WORKBENCH: WORKBENCH, WorldData.PLACEABLE_ANVIL: ANVIL, WorldData.PLACEABLE_RELIC: RELIC,
	WorldData.PLACEABLE_CIRCLE: CIRCLE}
## M6-fix: the item whose icon heads each station's crafting panel (ui/crafting_panel.gd). M7a: the hand panel's is the log.
const STATION_ICON: Dictionary[StringName, StringName] = {ALCHEMY: &"alchemy_table", WORKBENCH: &"workbench",
	ANVIL: &"anvil", RELIC: &"relic_bench", HAND: &"log", CIRCLE: &"magic_circle"}
## The order the stations stand in over an open window (stations_near): that in which a player comes to have them.
const STATION_ORDER: Array[StringName] = [WORKBENCH, ANVIL, ALCHEMY, CIRCLE, RELIC]
## The class the ● §3.0 herbalist-only potions need.
const HERB_CLASS: String = "herbalist"

const WHY_NO_STATION: String = "no station"
const WHY_LOCKED: String = "locked"
## The refusal of a recipe only the herbalist may craft (M6-fix: Recipe.class_refusal makes it from the classes).
const WHY_CLASS: String = "herbalist only"
const WHY_MISSING: String = "missing inputs"
const WHY_NO_ROOM: String = "no room"
const WHY_BAD_RECIPE: String = "no such recipe"
## M7a: a repair recipe with no worn item of its kind.
const WHY_NOTHING_TO_REPAIR: String = "nothing to repair"
const WHY_BROKEN_PIECE: String = "broken: repair it first"
const WHY_HAS_ELEMENT: String = "it has that element already"
const WHY_HAS_TALENT: String = "it has that talent already"
const WHY_HAS_STONE: String = "it has that rune stone already"
const WHY_GLEAMS: String = "that name has its gleam already"
## M7-fix: a repair while Gear.repair_on is off (Config.GEAR_REPAIR_AT_ANVIL; M7-rf: on by the human's decision, so only a
## test that turns the switch off reaches it).
const WHY_NO_REPAIR: String = "repair is the engineer's work"
## M12a: an altar upgrade at the maximum tier (Config.ALTAR_TIER_MAX), and with no world progress to raise.
const WHY_TIER_MAX: String = "the altar is at its highest tier"
const WHY_NO_ALTAR: String = "no altar to raise here"
## 2-3: the altar is below the tier this relic raises from, or already past it; nobody has set the altar down.
## A boss that cannot be called back now: never killed here or in a session, already standing, someone in its room, something built on its places.
const WHY_NO_CALL: String = "no boss to call back here"
const WHY_CALLED: String = "the boss stands in its room already"
const WHY_CALL_PAID: String = "this class has paid for the boss already"
const WHY_CALL_AWAKE: String = "the boss is awake"
const WHY_ROOM_TAKEN: String = "someone is in the boss's room"
const WHY_ROOM_BUILT: String = "something is built where the boss or a pillar stands"
## The vow of that row, the tomb's or the day's, is taken already.
const WHY_VOW_HELD: String = "that vow is taken"
## Why a call is refused that a guest cannot see for itself, in the order a word of its host names them (NetProtocol.Note.CALL_REFUSED: append only).
const CALL_WHYS: Array[String] = [WHY_ROOM_TAKEN, WHY_ROOM_BUILT, WHY_CALL_AWAKE, WHY_CALLED, WHY_CALL_PAID]
const WHY_TIER_LOW: String = "the altar is below this relic's tier"
const WHY_TIER_PAST: String = "the altar is past this relic's tier"
## The same with the altar at tier 1 and at tier 2: another relic is named as the next.
const WHY_TIER_LOW1: String = "the altar is below this relic's tier, at tier 1"
const WHY_TIER_PAST2: String = "the altar is past this relic's tier, at tier 2"
## In this world the altar never goes as high as that relic raises it (WorldProgress.top_of): it was brought from another.
const WHY_TIER_NEVER: String = "the altar of this world never goes that high"
const WHY_ALTAR_CARRIED: String = "the altar is carried"


## One input of a recipe: `count` of `item` at `grade` (-1 = any grade). M11b: `others` = items that do as well (taken after `item`).
class Ingredient:
	extends RefCounted
	var item: StringName
	var count: int
	var grade: int
	var others: Array[StringName] = []
	## R83 (the human picked the 12-11 report's craft-4: the herbalist only ever gathers FINE herbs): a finer grade does too, taken after the
	## exact one (the COMMON potions' herbs).
	var or_finer: bool = false
	## R89: an enchant's gear: the worn piece does too, and it is not taken: it stays where it is, changed (Recipe.enchants).
	var stays: bool = false

	func _init(p_item: StringName, p_count: int, p_grade: int = -1) -> void:
		item = p_item
		count = p_count
		grade = p_grade

	## Every item that does, the first taken first.
	func items() -> Array[StringName]:
		var out: Array[StringName] = [item]
		out.append_array(others)
		return out


class Recipe:
	extends RefCounted
	var id: StringName
	var station: StringName
	var inputs: Array[Ingredient] = []
	var output: StringName
	var out_count: int = 1
	var out_grade: int = ItemDB.Grade.NONE
	## Classes that may craft it (empty = anyone).
	var classes: PackedStringArray = []
	## M7a: a repair recipe's item (&"" = an ordinary recipe): its input is the material, its output that item restored.
	var repair: StringName = &""
	## M12a: what an upgrade recipe raises (&"" = none; Config.ALTAR_UPGRADE: the world's altar tier). It outputs no item.
	var upgrade: StringName = &""

	## R89: an enchant (its first input the piece of gear, its output the same with the element on it).
	func enchants() -> bool:
		return not inputs.is_empty() and inputs[0].stays and not forges

	## What it cuts into that piece (Talents; 0 = none), whose element stays. The panel shows such a row only to whom it is open (CraftingPanel.talents), and a
	## host is never asked for one.
	var rune: int = 0
	## The rune stone it sets into that piece (RuneStone; 0 = none), which is its second input. The panel shows such a row to whoever has one there.
	var stone: int = RuneStone.NONE
	## It makes a better piece of the one he has, its first input, where that is and with all that is in it: the third dungeon's gear of the silver (forged).
	var forges: bool = false
	## It puts the gleam on the name that piece goes by (Vow.put_gleam), nothing on the piece.
	var gleams: bool = false

	## A row of the piece he has with him that says so itself, by what only his character knows or by what he has there: a talent's, a name's gleam, a rune stone's (CraftingPanel.refresh shows it).
	func for_him() -> bool:
		return rune > 0 or gleams or stone > RuneStone.NONE

	## An enchant whose element comes off an older piece (its second input, which stays too, plain) and takes no crystals.
	func moves() -> bool:
		return enchants() and inputs.size() == 2 and inputs[1].stays

	func allows(class_id: String) -> bool:
		return classes.is_empty() or classes.has(class_id)

	func is_repair() -> bool:
		return not repair.is_empty()

	## The boss it calls back (&"" = none; WorldProgress.CALLS). It outputs no item.
	var call: StringName = &""
	## The vow it is called back with (Vow; &"" = none). The panel shows such a row only where Main lets it be taken (CraftingPanel.vows).
	var vow: StringName = &""
	## It only takes `vow`, the one on the tomb's root: nothing goes in (whoever finds the tomb empty shuts it there: Tomb.renew) and no item comes out.
	var tomb: bool = false
	## The same with one of the day's (DayVow).
	var day: bool = false

	## It makes no item, but sets a fight: a boss's call, the tomb's root, the vow of the day.
	func sets_fight() -> bool:
		return not call.is_empty() or tomb or day

	## The item whose icon stands for it: what it makes, but for the day's vow what that promises.
	func icon() -> StringName:
		return Vow.gives(vow) if day else output

	## M12a: an upgrade (the altar's tier), no item out.
	func is_upgrade() -> bool:
		return not upgrade.is_empty()

	## 2-3: the altar tier an upgrade raises from (the only one it works on).
	func from_tier() -> int:
		return Config.ALTAR_UPGRADE_FROM.get(upgrade, 0)

	## 2-3 (● R79): an upgrade that also cleans the land of the new light.
	func cleanses() -> bool:
		return is_upgrade() and from_tier() + 1 >= Config.ALTAR_CLEANSE_TIER

	## M6-fix: why another class may not craft it ("<class>[/<class>...] only"; WHY_CLASS for the herbalist's).
	func class_refusal() -> String:
		return "%s only" % "/".join(classes)

	func describe() -> String:
		var parts: PackedStringArray = []
		for i: Ingredient in inputs:
			parts.append("%s x%d%s" % [i.item, i.count, "" if i.grade < 0 else " (%s)" % ItemDB.GRADE_NAMES[i.grade]])
		if is_repair():
			return "%s: %s -> %s repaired" % [id, ", ".join(parts), repair]
		if is_upgrade():
			return "%s: %s -> %s" % [id, ", ".join(parts), upgrade]
		return "%s: %s -> %s x%d (%s)" % [id, ", ".join(parts), output, out_count, ItemDB.GRADE_NAMES[out_grade]]


## A station a player stands at: its kind and footprint.
class StationAt:
	extends RefCounted
	var kind: StringName
	var rect: Rect2i
	var map: int = Config.MAP_SURFACE

	func same_as(o: StationAt) -> bool:
		return o != null and kind == o.kind and rect == o.rect and map == o.map


## What a craft did: ok, or why not; the output it made.
class Outcome:
	extends RefCounted
	var why: String = ""
	var item: StringName = &""
	var count: int = 0
	var grade: int = 0
	## 2-3 (Recipe.cleanses): the surface's corrupted tiles that go clean with the raise, and the edits that clean them.
	var cleansed: Array[Vector2i] = []
	var edits: Array[EditLog.WorldEdit] = []
	## How many of the inputs came out of storage chests (chests_near).
	var stored: int = 0
	## What was made first for it (Chain), one by one.
	var steps: Array[Recipe] = []
	## A boss's call: the first payment, which has it stand up again (WorldProgress.pay_call).
	var first: bool = false
	## The very piece of gear made or mended (Hammer), null for anything else.
	var piece: ItemStack = null

	func ok() -> bool:
		return why.is_empty()


static var _recipes: Array[Recipe] = []


## Every recipe, in panel order (per station: healing, buff, poison; COMMON then FINE). M7a: then the workbench chain's
## (Config.STATION_RECIPES order) and the repairs.
static func recipes() -> Array[Recipe]:
	if _recipes.is_empty():
		_build_potions()
		_build_chain()
	return _recipes.duplicate()


## What each potion is brewed of.
const HERB_OF: Dictionary[StringName, StringName] = {&"potion_healing": &"wild_healing", &"potion_buff": &"wild_buff", &"potion_poison": &"wild_poison"}


static func _build_potions() -> void:
	for potion: StringName in HERB_OF:
		for grade: int in [ItemDB.Grade.COMMON, ItemDB.Grade.FINE]:
			var r: Recipe = Recipe.new()
			r.id = StringName("%s_%s" % [potion, ItemDB.GRADE_NAMES[grade]])
			r.station = ALCHEMY
			var herb: Ingredient = Ingredient.new(HERB_OF[potion], Config.POTION_HERBS, grade)
			herb.or_finer = grade == ItemDB.Grade.COMMON  # R83
			r.inputs.append(herb)
			r.output = potion
			r.out_grade = grade
			r.classes = herbalist_only(potion, grade)
			_recipes.append(r)


## M7a: the workbench chain's recipes (Config.STATION_RECIPES, anyone's), then one repair recipe per item with durability
## (at the anvil, Config.GEAR_REPAIR_MATERIAL; M7-rf: Config.GEAR_REPAIR_COST_ANYONE of it, anyone's higher cost), after the
## potions (a CRAFT index of M6b keeps its meaning).
static func _build_chain() -> void:
	_add_rows(Config.STATION_RECIPES)
	for item: StringName in Config.GEAR_REPAIR_MATERIAL:
		_add_repair(item, Config.GEAR_REPAIR_MATERIAL[item])
	_add_rows(Config.BUILD_RECIPES)  # M7b
	_add_rows(Config.COLLECTION_RECIPES)  # M11b
	for rare_item: StringName in Config.GEAR_REPAIR_RARE:
		var hides: Array = Config.GEAR_REPAIR_RARE[rare_item]
		var first: StringName = hides[0]
		_add_repair(rare_item, first)
		for k: int in range(1, hides.size()):
			var other: StringName = hides[k]
			_recipes[_recipes.size() - 1].inputs[0].others.append(other)
	_add_upgrades(Config.ALTAR_UPGRADE_RECIPES)  # M12a: the altar's tier
	_add_rows(Config.SILVER_RECIPES)  # 2-3
	for silver_item: StringName in Config.GEAR_REPAIR_SILVER:
		_add_repair(silver_item, Config.GEAR_REPAIR_SILVER[silver_item], Config.GEAR_REPAIR_SILVER_COST)  # R84
	_add_upgrades(Config.ALTAR_UPGRADE2_RECIPES)
	_add_rows(Config.FARM_RECIPES)
	_add_rows(Config.CIRCLE_RECIPES)  # R89
	_add_enchants(Element.gear().filter(func(id: StringName) -> bool: return Gear.part_of(id) != Gear.PART_HAT and not Config.THIEF_GEAR.has(id) and not Gear.is_third(id)))
	_add_rows(Config.DUST_RECIPES)
	_add_calls(Config.CALL_RECIPES.slice(0, 2))
	_add_rows(Config.HAT_RECIPES)  # the hats, after everything
	for hat: StringName in Config.GEAR_REPAIR_HAT:
		_add_repair(hat, Config.GEAR_REPAIR_HAT[hat], Config.GEAR_REPAIR_HAT_COST)
	_add_enchants(Element.gear().filter(func(id: StringName) -> bool: return Gear.part_of(id) == Gear.PART_HAT and not Gear.is_third(id)))
	var dishes: int = _recipes.size()
	_add_rows(Config.FOOD_RECIPES)
	for dish: Recipe in _recipes.slice(dishes):
		for i: Ingredient in dish.inputs:
			if ItemDB.get_def(i.item).graded:
				i.grade = ItemDB.Grade.COMMON
				i.or_finer = true
	for vow: StringName in Config.VOWS:  # after everything: a CRAFT index keeps its meaning
		if Vow.boss_of(vow) == Config.TOMB_ROOT:
			_add_rows([["relic", Config.TOMB_ROOT, 1, []]])
			_recipes[-1].tomb = true
			_recipes[-1].vow = vow
			_recipes[-1].id = vow
			continue
		var plain: int = _recipes.find_custom(func(r: Recipe) -> bool: return r.call == Vow.boss_of(vow) and r.vow.is_empty())
		_add_rows([Config.CALL_RECIPES[Config.CALL_RECIPES.find_custom(func(row: Array) -> bool: return row[1] == _recipes[plain].call)]])
		_recipes[-1].call = _recipes[plain].call
		_recipes[-1].vow = vow
		_recipes[-1].id = vow
	_add_moves(Element.gear().filter(func(id: StringName) -> bool: return not Config.THIEF_GEAR.has(id) and not Gear.is_third(id)))
	for vow: StringName in Config.DAY_VOWS:
		_add_rows([["relic", Vow.boss_of(vow), 1, []]])
		_recipes[-1].day = true
		_recipes[-1].vow = vow
		_recipes[-1].id = vow
	_add_talents([&"armor_t2", &"hat_t2"], Vow.silver)
	for class_id: String in Config.CLASSES:
		_add_gleam(Vow.silver(class_id), class_id)
	_add_rows(Config.SILVER_TOOL_RECIPES)
	_add_stones(Element.gear().filter(func(id: StringName) -> bool: return not Config.THIEF_GEAR.has(id) and not Gear.is_third(id)))
	_build_third()
	_add_calls(Config.CALL_RECIPES.slice(2))  # the third boss's: a CRAFT index keeps its meaning
	_add_upgrades(Config.ALTAR_UPGRADE3_RECIPES)
	if ItemDB.trial():
		_build_blades()


static func _add_calls(rows: Array) -> void:
	var before: int = _recipes.size()
	_add_rows(rows)
	for r: Recipe in _recipes.slice(before):
		r.call = r.output


## The third dungeon's, after everything (docs/design/gear-third.md): its bar, its gear forged of the silver, and for that what the silver has, mended,
## enchanted, cut and set as it. No element is moved onto it: the silver's comes with it.
static func _build_third() -> void:
	_add_rows(Config.THIRD_RECIPES)
	_add_forges(Config.THIRD_FORGES)
	for item: StringName in Config.GEAR_REPAIR_THIRD:
		_add_repair(item, Config.GEAR_REPAIR_THIRD[item], Config.GEAR_REPAIR_THIRD_COST)
	var gear: Array[StringName] = Element.gear().filter(func(id: StringName) -> bool: return Gear.is_third(id) and not Config.THIEF_GEAR.has(id))
	_add_enchants(gear)
	_add_talents([&"armor_t3", &"hat_t3"], Vow.third)
	for class_id: String in Config.CLASSES:
		_add_gleam(Vow.third(class_id), class_id)
	_add_stones(gear)


## The rows of `rows` that forge a silver piece into another: it is changed where it lies, whatever element it has.
static func _add_forges(rows: Array) -> void:
	var before: int = _recipes.size()
	_add_rows(rows)
	for r: Recipe in _recipes.slice(before):
		r.forges = Gear.is_silver(r.inputs[0].item)  # a row with no silver piece in it just makes one
		if not r.forges:
			continue
		r.inputs[0].stays = true
		for element: StringName in Element.ALL:
			r.inputs[0].others.append(Element.variant(r.inputs[0].item, element))


## Whether `r` is the row that made `item`: what it gives, or what it forged with an element on it.
static func gives(r: Recipe, item: StringName) -> bool:
	return not r.is_repair() and (r.output == item or r.forges and r.output == Element.plain(item))


## What `piece` becomes when `r` forges it (docs/design/gear-third.md 3): its element, its talent, its stone and its tempered uses stay, and it is whole.
static func forged(r: Recipe, piece: ItemStack) -> ItemStack:
	var out: ItemStack = piece.copy()
	out.id = r.output if Element.of(piece.id).is_empty() else Element.variant(r.output, Element.of(piece.id))
	out.durability = out.max_durability()
	return out


## A talent cut into a piece of silver gear, at the anvil (Talents): a row for each class's own weapon (`weapon` of the class), for the armour and for the hat (`worn`).
static func _add_talents(worn: Array[StringName], weapon: Callable) -> void:
	for rune: int in range(1, Talents.LAST + 1):
		var owners: Dictionary[StringName, PackedStringArray] = {}
		for class_id: String in Config.CLASSES:
			var own: StringName = weapon.call(class_id)
			for item: StringName in [own] + worn:
				if Talents.fits(item, rune):
					owners[item] = PackedStringArray([class_id]) if not Gear.is_armor(item) else PackedStringArray()
		for item: StringName in owners:
			var r: Recipe = Recipe.new()
			r.id = StringName("talent_%d_%s" % [rune, item])
			r.station = ANVIL
			r.rune = rune
			r.output = item
			r.classes = owners[item]
			var piece: Ingredient = Ingredient.new(item, 1)
			piece.stays = true
			for element: StringName in Element.ALL:
				piece.others.append(Element.variant(item, element))
			var crystals: Ingredient = Ingredient.new(Element.CRYSTALS[0], Config.TALENT_CRYSTALS)
			crystals.others.append_array(Element.CRYSTALS.slice(1))
			r.inputs.append_array([piece, Ingredient.new(&"ingot_silver", Config.TALENT_INGOTS), crystals])
			_recipes.append(r)


## A rune stone set into a piece of the better gear, at the anvil, anyone's: a row for each piece of `gear` it may be in.
static func _add_stones(gear: Array[StringName]) -> void:
	for stone: int in range(1, RuneStone.ITEMS.size()):
		for item: StringName in gear.filter(func(id: StringName) -> bool: return RuneStone.fits(id, stone)):
			var r: Recipe = Recipe.new()
			r.id = StringName("stone_%d_%s" % [stone, item])
			r.station = ANVIL
			r.stone = stone
			r.output = item
			var piece: Ingredient = Ingredient.new(item, 1)
			piece.stays = true
			for element: StringName in Element.ALL:
				piece.others.append(Element.variant(item, element))
			r.inputs.append_array([piece, Ingredient.new(RuneStone.ITEMS[stone], 1)])
			_recipes.append(r)


## The piece that row `r`, an enchant, changes (Gear.to_enchant; null: he has none with him), and whether there are two for it to choose from.
static func piece_for(r: Recipe, inv: Inventory) -> ItemStack:
	return Gear.to_enchant(inv, r.inputs[0].items(), r.rune, r.stone)


static func two_for(r: Recipe, inv: Inventory) -> bool:
	return Gear.two_to_enchant(inv, r.inputs[0].items(), r.rune, r.stone)


## The gleam of the name `weapon`, the silver one of `class_id`, goes by (Vow.gleams), at the anvil.
static func _add_gleam(weapon: StringName, class_id: String) -> void:
	var r: Recipe = Recipe.new()
	r.id = StringName("gleam_%s" % weapon)
	r.station = ANVIL
	r.gleams = true
	r.output = weapon
	r.classes = PackedStringArray([class_id])
	var piece: Ingredient = Ingredient.new(weapon, 1)
	piece.stays = true
	for element: StringName in Element.ALL:
		piece.others.append(Element.variant(weapon, element))
	r.inputs.append_array([piece, Ingredient.new(&"ingot_silver", Config.GLEAM_INGOTS)])
	_recipes.append(r)


## The thief's blades, after everything else: made, mended and enchanted as the swords whose rows they go by (Config.THIEF_GEAR).
static func _build_blades() -> void:
	var better: Array[StringName] = Element.gear().filter(func(id: StringName) -> bool: return Config.THIEF_GEAR.has(id))
	for row: Array in Config.STATION_RECIPES + Config.SILVER_RECIPES:
		for id: StringName in better:
			if Config.THIEF_GEAR[id] == row[1]:
				var own: Array = row.duplicate()
				own[1] = id
				_add_rows([own])
	for row: Array in Config.THIRD_FORGES:
		for id: StringName in better:
			if Config.THIEF_GEAR[id] == row[1]:
				var own: Array = row.duplicate(true)
				own[1] = id
				own[3][0][0] = Config.THIEF_GEAR.find_key(own[3][0][0])
				_add_forges([own])
	for id: StringName in better:
		var mend: Recipe = _recipes[_recipes.find_custom(func(r: Recipe) -> bool: return r.repair == Config.THIEF_GEAR[id])]
		_add_repair(id, mend.inputs[0].item, mend.inputs[0].count)
	_add_enchants(better)
	_add_moves(better.filter(func(id: StringName) -> bool: return not Gear.is_third(id)))
	_add_gleam(Vow.silver(Thief.ID), Thief.ID)
	_add_gleam(Vow.third(Thief.ID), Thief.ID)


## The item table changed (ItemDB.set_trial): the rows are made anew.
static func forget() -> void:
	_recipes.clear()
	_makes_key.clear()
	_makes.clear()


## R89: one enchant per piece of `pieces` and element, at the magic circle, anyone's: the piece as it is (plain, or with another element) and
## Config.ELEMENT_CRYSTALS crystals. The panel shows the rows of the gear its player has with him (shown_recipes).
static func _add_enchants(pieces: Array[StringName]) -> void:
	for plain: StringName in pieces:
		for element: StringName in Element.ALL:
			var r: Recipe = Recipe.new()
			r.station = CIRCLE
			r.output = Element.variant(plain, element)
			r.id = r.output
			var piece: Ingredient = Ingredient.new(plain, 1)
			piece.stays = true
			for other: StringName in Element.ALL:
				if other != element:
					piece.others.append(Element.variant(plain, other))
			r.inputs.append(piece)
			r.inputs.append(Ingredient.new(Element.crystal(element), Config.ELEMENT_CRYSTALS))
			_recipes.append(r)


## An element off an older piece onto the one that takes its place, at the magic circle, anyone's: a row per pair of `pieces` (Gear.follows) and
## element. Only onto a plain piece, so nothing is lost but where the element was; a broken one has none to give (Gear.wear).
static func _add_moves(pieces: Array[StringName]) -> void:
	for better: StringName in pieces:
		for worse: StringName in pieces:
			if not Gear.follows(better, worse):
				continue
			for element: StringName in Element.ALL:
				var r: Recipe = Recipe.new()
				r.station = CIRCLE
				r.output = Element.variant(better, element)
				r.id = StringName("%s_from_%s" % [r.output, worse])
				for id: StringName in [better, Element.variant(worse, element)]:
					var piece: Ingredient = Ingredient.new(id, 1)
					piece.stays = true
					r.inputs.append(piece)
				_recipes.append(r)


## The row that would put an element of a piece `inv` has onto a new, plain `item` (null: none).
static func move_to(item: StringName, inv: Inventory) -> Recipe:
	for r: Recipe in recipes_for(CIRCLE):
		var old: ItemStack = Gear.to_enchant(inv, r.inputs[1].items()) if r.moves() and r.inputs[0].item == item else null
		if old != null and not old.broken():
			return r
	return null


## Upgrade recipes from `rows` (_add_rows' form): the output names what each raises.
static func _add_upgrades(rows: Array) -> void:
	var before: int = _recipes.size()
	_add_rows(rows)
	for i: int in range(before, _recipes.size()):
		_recipes[i].upgrade = _recipes[i].output


## One repair recipe for `item`, at the anvil, from `material`.
static func _add_repair(item: StringName, material: StringName, count: int = Config.GEAR_REPAIR_COST_ANYONE) -> void:
	var rr: Recipe = Recipe.new()
	rr.id = StringName("repair_%s" % item)
	rr.station = ANVIL
	rr.repair = item
	rr.inputs.append(Ingredient.new(material, count))
	rr.output = item
	_recipes.append(rr)


## Recipes from rows [station, output, count, [[input, count], ...]] (Config.STATION_RECIPES, BUILD_RECIPES), anyone's. M11b: a fifth column
## names the classes that may craft it (empty = anyone), and an input may be [[item, item, ...], count] (any of them).
static func _add_rows(rows: Array) -> void:
	for row: Array in rows:
		var r: Recipe = Recipe.new()
		var station_name: String = row[0]
		var out_item: StringName = row[1]
		var out_count: int = row[2]
		r.station = StringName(station_name)
		r.output = out_item
		r.out_count = out_count
		r.id = out_item
		var pairs: Array = row[3]
		for pair: Array in pairs:
			var names: Array = pair[0] if pair[0] is Array else [pair[0]]
			var in_item: StringName = names[0]
			var in_count: int = pair[1]
			var ing: Ingredient = Ingredient.new(in_item, in_count)
			for k: int in range(1, names.size()):
				var other: StringName = names[k]
				ing.others.append(other)
			r.inputs.append(ing)
		if row.size() > 4:
			var only: Array = row[4]
			for class_id: String in only:
				r.classes.append(class_id)
		_recipes.append(r)


## ● gameplay-design §3.0 R11 herbalist row: FINE potions and the status (poison) potion are the herbalist's;
## the COMMON healing and buff potions anyone's while Config.COMMON_POTIONS_ANYONE (PROVISIONAL).
static func herbalist_only(potion: StringName, grade: int) -> PackedStringArray:
	if grade == ItemDB.Grade.FINE or Potions.effect_of(potion) == Potions.Effect.POISON or not Config.COMMON_POTIONS_ANYONE:
		return PackedStringArray([HERB_CLASS])
	return PackedStringArray()


static func recipe(id: StringName) -> Recipe:
	for r: Recipe in recipes():
		if r.id == id:
			return r
	return null


## M6b: how many recipes there are (a CRAFT request's index is below it) and recipe `id`'s index (-1 = none).
static func recipe_count() -> int:
	if _recipes.is_empty():
		recipes()
	return _recipes.size()


static func index_of(id: StringName) -> int:
	if _recipes.is_empty():
		recipes()
	for i: int in _recipes.size():
		if _recipes[i].id == id:
			return i
	return -1


## M6b: recipe number `index` (a CRAFT request's), or null.
static func recipe_at(index: int) -> Recipe:
	if _recipes.is_empty():
		recipes()
	return _recipes[index] if index >= 0 and index < _recipes.size() else null


## The recipes of station `kind`, in order.
static func recipes_for(kind: StringName) -> Array[Recipe]:
	var out: Array[Recipe] = []
	for r: Recipe in recipes():
		if r.station == kind:
			out.append(r)
	for id: StringName in Config.RECIPES_UNDER:
		var from: int = out.find_custom(func(r: Recipe) -> bool: return r.id == id)
		if from >= 0:
			var row: Recipe = out.pop_at(from)
			out.insert(out.find_custom(func(r: Recipe) -> bool: return r.id == Config.RECIPES_UNDER[id]) + 1, row)
	if kind == CIRCLE:  # what takes no crystals first: over the row that would take two for the same
		var free: Array[Recipe] = out.filter(func(r: Recipe) -> bool: return r.moves())
		out = free + out.filter(func(r: Recipe) -> bool: return not r.moves())
	return out


## Whether `inv`'s player has unlocked recipe `r` (Config.RECIPES_UNLOCK_ON_FIRST_GET: had every input item, or the ore of a bar: knows). M7a: a
## repair recipe also needs its item seen.
static func unlocked(r: Recipe, inv: Inventory) -> bool:
	if not Config.RECIPES_UNLOCK_ON_FIRST_GET:
		return true
	for i: Ingredient in r.inputs:
		var seen_one: bool = false
		for id: StringName in i.items():
			seen_one = seen_one or knows(inv, id)
		if i.stays and inv.has_seen(r.output):
			seen_one = true  # he had it with this very element on (another's work): broken and mended it is the plain piece he never got
		if not seen_one:
			return false
	if not r.is_repair() or inv.has_seen(r.repair):
		return true
	return Element.ALL.any(func(e: StringName) -> bool: return inv.has_seen(Element.variant(r.repair, e)))  # R89: only ever had with an element on


## Whether `inv`'s player knows material `id`: he had it, or the ore it is the bar of. The same anvil melts that, and makes the sword of it in one press
## (Chain): with the bar alone to unlock them an anvil told him of no sword, nor of silver gear, before he had melted one (docs/gameplay-design.md §3.5).
static func knows(inv: Inventory, id: StringName) -> bool:
	return inv.has_seen(id) or inv.has_seen(ore_of(id))


## The ore that `bar` alone is melted from (&"": it is no bar).
static func ore_of(bar: StringName) -> StringName:
	if _ores.is_empty():
		for r: Recipe in recipes():
			if r.station == ANVIL and r.inputs.size() == 1 and not r.is_repair() and str(r.inputs[0].item).begins_with("ore_"):
				_ores[r.output] = r.inputs[0].item
	return _ores.get(bar, &"")


static var _ores: Dictionary[StringName, StringName] = {}


## `rows` as a panel shows them to a player of `class_id`: his own weapon's first, then the rest as they were, the weapons that only other classes fight with
## last (a pickaxe and a sickle are everybody's tools). By his class alone, never by what he has: a row stays where the hand learned it, but for what is to be
## mended above them all (due_first). An index (index_of: what is sent) is of recipes(), which this does not touch.
static func own_first(rows: Array[Recipe], class_id: String) -> Array[Recipe]:
	var weapon: StringName = Combat.class_weapon(class_id)
	var parts: Array[Array] = [[], [], []]
	for r: Recipe in rows:
		var base: StringName = Gear.base(r.output) if not r.is_repair() and not r.enchants() else &""
		parts[0 if not weapon.is_empty() and base == weapon else 2 if not weapon.is_empty() and OTHERS_WEAPONS.has(base) else 1].append(r)
	var out: Array[Recipe] = []
	out.assign(parts[0] + parts[1] + parts[2])
	return out


const OTHERS_WEAPONS: Array[StringName] = [&"sword", &"bow", &"holy_light"]


## The repairs station `kind` has for what the holder of `inv` is told of beside it (Gear.due), in that order, each once.
static func due(kind: StringName, inv: Inventory) -> Array[Recipe]:
	var out: Array[Recipe] = []
	for s: ItemStack in Gear.due(inv):
		var i: int = recipes().find_custom(func(r: Recipe) -> bool: return r.station == kind and r.repair == Element.plain(s.id))
		if i >= 0 and not out.has(recipes()[i]):
			out.append(recipes()[i])
	return out


## `rows` with those of `mends` that are among them on top, in their order.
static func due_first(rows: Array[Recipe], mends: Array[Recipe]) -> Array[Recipe]:
	var out: Array[Recipe] = mends.filter(func(r: Recipe) -> bool: return rows.has(r))
	out.append_array(rows.filter(func(r: Recipe) -> bool: return not mends.has(r)))
	return out


## `rows` with the talents and the gleam `cuts` in them, each under the row that makes its piece (as a vow stands under its call); at the end where there is none.
static func under_their_gear(rows: Array[Recipe], cuts: Array[Recipe]) -> Array[Recipe]:
	var out: Array[Recipe] = []
	var left: Array[Recipe] = cuts.duplicate()
	for r: Recipe in rows:
		out.append(r)
		if r.is_repair() or r.enchants():
			continue
		var its: Array[Recipe] = left.filter(func(c: Recipe) -> bool: return c.output == r.output)
		out.append_array(its)
		left = left.filter(func(c: Recipe) -> bool: return not its.has(c))
	out.append_array(left)
	return out


## `now`, the rows of a window that is open, with those of `before` where they stood in it: each new one comes under the row it follows in `now`, or under
## `at` (the one just pressed) where that would push `at` down. A second click in the same place met the row above it, and made that.
static func in_place(before: Array[Recipe], now: Array[Recipe], at: Recipe) -> Array[Recipe]:
	var out: Array[Recipe] = before.filter(func(r: Recipe) -> bool: return now.has(r))
	var over: Recipe = null
	var under: Recipe = at  # the last that went under it
	for r: Recipe in now:
		if not out.has(r):
			if out.find(over) <= out.find(at) and out.has(at):
				over = under
			if over == under:
				under = r
			out.insert(out.find(over) + 1, r)
		over = r
	return out


## The recipes of station `kind` the panel shows for `inv` (the unlocked ones, in order). M7a: a repair recipe only while
## `inv` holds a worn one of its item; M7-fix: and only with Gear.repair_on. A raise of the altar that this world's (`progress`) is past does nothing here
## any more: gone, but for who brought its relic from another world, whom the row tells why.
static func shown_recipes(kind: StringName, inv: Inventory, progress: WorldProgress = null) -> Array[Recipe]:
	var out: Array[Recipe] = []
	for r: Recipe in recipes_for(kind):
		if r.tomb or r.day or r.for_him():
			continue  # with a vow only, as a call's, or his own to know (CraftingPanel.refresh)
		if not r.call.is_empty():
			if r.vow.is_empty() and progress != null and progress.can_call(r.call):
				out.append(r)  # whoever killed it, whatever this player has held
			continue
		if r.is_upgrade() and progress != null and progress.altar_tier > r.from_tier() and not r.inputs.any(func(i: Ingredient) -> bool: return have_input(inv, i) >= i.count):
			continue
		if not unlocked(r, inv) or (r.is_repair() and (not Gear.repair_on or Gear.most_worn(inv, r.repair) == null)):
			continue
		if r.enchants() and Gear.to_enchant(inv, r.inputs[0].items()) == null or r.moves() and Gear.to_enchant(inv, r.inputs[1].items()) == null:
			continue
		out.append(r)
	return out


## What `id` is a material of, for a player of `class_id` with `inv`: [item, whether his class may and the materials are there
## (with `chests` beside the station)], those first, each once. A full bag is not looked at (refusal copies the bag). A card asks
## this every frame: it is counted again when the bag, what he has had, his class or the chests changed (_makes_key: what is in them, for a slot is also
## written without Inventory.changed). The list is shared: not to be changed.
## Only of the rows the stations show him (shown_recipes: unlocked), and of those what makes an item: no repair, enchant, raise or call.
static func makes(id: StringName, class_id: String, inv: Inventory, chests: Array[WorldData.Chest] = []) -> Array[Array]:
	var key: Array = [id, class_id, inv.seen.hash()]
	_note_slots(key, inv.slots)
	for chest: WorldData.Chest in chests:
		_note_slots(key, chest.slots)
	if key == _makes_key:
		return _makes
	makes_counted += 1
	var now: Dictionary[StringName, bool] = {}
	for r: Recipe in recipes():
		if r.is_repair() or r.enchants() or r.is_upgrade() or r.sets_fight() or not unlocked(r, inv) or r.forges and r.inputs[0].items().has(id) \
				or not r.inputs.any(func(i: Ingredient) -> bool: return i.items().has(id)):
			continue
		now[r.output] = now.get(r.output, false) or r.allows(class_id) and r.inputs.all(func(i: Ingredient) -> bool: return have_input(inv, i, chests) >= i.count)
	var out: Array[Array] = []
	for can: bool in [true, false]:
		for item: StringName in now:
			if now[item] == can:
				out.append([item, can])
	_makes_key = key
	_makes = out
	return out


static var _makes_key: Array = []
static var _makes: Array[Array] = []
## How many times it was counted (tests).
static var makes_counted: int = 0


static func _note_slots(key: Array, slots: Array[ItemStack]) -> void:
	for s: ItemStack in slots:
		if s != null:
			key.append(s.id)
			key.append(s.count)
			key.append(s.grade)
	key.append(-1)


## M7a: the hand "station" on map `map_id` (no fixture: Main.toggle_hand opens it, M7-fix's key C).
static func hand_station(map_id: int) -> StationAt:
	var at: StationAt = StationAt.new()
	at.kind = HAND
	at.rect = Rect2i()
	at.map = map_id
	return at


## The station value of placeable `p` (&"" for none).
static func station_kind(p: int) -> StringName:
	return STATION_OF.get(p, &"")


## M6-fix: the item whose icon stands for station `kind` (&"" for none).
static func station_icon(kind: StringName) -> StringName:
	return STATION_ICON.get(kind, &"")


## Chebyshev distance in tiles from tile `c` to footprint `rect` (0 = inside).
static func tiles_to(c: Vector2i, rect: Rect2i) -> int:
	var dx: int = maxi(maxi(rect.position.x - c.x, c.x - (rect.end.x - 1)), 0)
	var dy: int = maxi(maxi(rect.position.y - c.y, c.y - (rect.end.y - 1)), 0)
	return maxi(dx, dy)


## The nearest station a player with feet at `feet` stands at (its feet tile within
## Config.STATION_REACH_TILES of the footprint), or null. Tab opens its panel.
static func station_near(data: WorldData, feet: Vector2) -> StationAt:
	return _nearest(data, feet, &"")


## playtest2 base-6: the station Tab opens for a player with feet at `feet` aiming at tile `aim`: the one whose footprint holds the aimed tile
## when it is within reach (Config.STATION_REACH_TILES), else station_near (between two in reach, the aimed one, not the one a pixel nearer).
## View only: the host's CRAFT check stays station_of_kind_near.
static func station_for(data: WorldData, feet: Vector2, aim: Vector2i) -> StationAt:
	var at: StationAt = station_aimed(data, feet, aim)
	return at if at != null else station_near(data, feet)


## The station whose footprint holds the aimed tile `aim`, within reach (Config.STATION_REACH_TILES) of feet `feet`, else null: station_for's
## first choice, and what F opens (R82 craft-5, FKey.Does.STATION).
static func station_aimed(data: WorldData, feet: Vector2, aim: Vector2i) -> StationAt:
	if data == null or not data.in_bounds(aim):
		return null
	var k: StringName = station_kind(data.get_value(WorldData.Layer.PLACEABLE, aim))
	if k.is_empty():
		return null
	var rect: Rect2i = data.footprint_at(aim)
	if tiles_to(Aim.feet_cell(feet), rect) > Config.STATION_REACH_TILES:
		return null
	var at: StationAt = StationAt.new()
	at.kind = k
	at.rect = rect
	at.map = data.map_id
	return at


## M6-fix: the nearest station of kind `kind` a player with feet at `feet` stands at, or null: the host's check of a
## CRAFT (a recipe's station within reach counts, whatever other station is nearer). M7a: HAND is always "there".
static func station_of_kind_near(data: WorldData, feet: Vector2, kind: StringName) -> StationAt:
	if kind == HAND:
		return hand_station(data.map_id) if data != null else null
	return _nearest(data, feet, kind)


## Where station `at` stands, world px: the middle of its footprint's lower edge.
static func foot_of(at: StationAt) -> Vector2:
	return Vector2(at.rect.position * Config.TILE) + Vector2(at.rect.size * Config.TILE) * Vector2(0.5, 1.0)


## docs/design/gear.md "곁의 제작대로": the stations a player with feet at `feet` can go on to from the window of `at`, one of each kind (the nearest, as the
## host takes it for a CRAFT), in STATION_ORDER, `at` itself in its kind's place. None of the hand's window, which is no station's.
static func stations_near(data: WorldData, feet: Vector2, at: StationAt) -> Array[StationAt]:
	var out: Array[StationAt] = []
	if at == null or at.kind == HAND:
		return out
	for kind: StringName in STATION_ORDER:
		var there: StationAt = at if kind == at.kind else station_of_kind_near(data, feet, kind)
		if there != null:
			out.append(there)
	return out


## The nearest station (of kind `kind`, &"" = any) within reach of feet `feet`; between two as near in tiles, the one nearer in px (so the one
## stood against: a station is never taken down, and one no tile opened would be lost), then the one whose
## footprint's top-left tile comes first row by row. M6-fix: every tile within reach of the feet tile is looked at
## and a station tile there names its whole footprint (WorldData.footprint_at), so a footprint of any size counts
## (the tile of a footprint nearest the feet tile is within reach when the footprint is); before, the window was
## sized for the alchemy table's 3 tiles and looked only at each footprint's top-left tile.
static func _nearest(data: WorldData, feet: Vector2, kind: StringName) -> StationAt:
	if data == null:
		return null
	var f: Vector2i = Aim.feet_cell(feet)
	var reach: int = Config.STATION_REACH_TILES
	var best: StationAt = null
	var best_d: int = reach + 1
	var best_px: float = INF
	for y: int in range(f.y - reach, f.y + reach + 1):
		for x: int in range(f.x - reach, f.x + reach + 1):
			var c: Vector2i = Vector2i(x, y)
			var k: StringName = station_kind(data.get_value(WorldData.Layer.PLACEABLE, c))
			if k.is_empty() or (not kind.is_empty() and k != kind):
				continue
			var rect: Rect2i = data.footprint_at(c)
			var d: int = tiles_to(f, rect)
			if d > reach:
				continue
			var px: float = _px_to(feet, rect)
			if best == null or d < best_d or (d == best_d and (px < best_px or (px == best_px and _before(rect.position, best.rect.position)))):
				best_d = d
				best_px = px
				best = StationAt.new()
				best.kind = k
				best.rect = rect
				best.map = data.map_id
	return best


## The squared px from the middle of the feet box at `feet` to the nearest point of footprint `rect` (tiles).
static func _px_to(feet: Vector2, rect: Rect2i) -> float:
	var at: Vector2 = feet - Vector2(0, Config.FEET_HEIGHT / 2.0)
	return at.distance_squared_to(at.clamp(Vector2(rect.position * Config.TILE), Vector2(rect.end * Config.TILE)))


static func _before(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


## Whether the station `at` is still there (the same kind on the same footprint, on the same map) and `feet` still
## within reach of it (the panel closes otherwise). M6-fix: that station, not the nearest one (another station
## coming nearer does not close the panel). M7a: the hand panel goes wherever the player stands (same map).
static func still_at(data: WorldData, feet: Vector2, at: StationAt) -> bool:
	if data == null or at == null or data.map_id != at.map:
		return false
	if at.kind == HAND:
		return true
	if station_kind(data.get_value(WorldData.Layer.PLACEABLE, at.rect.position)) != at.kind \
			or data.footprint_at(at.rect.position) != at.rect:
		return false
	return tiles_to(Aim.feet_cell(feet), at.rect) <= Config.STATION_REACH_TILES


## One stack's share of an input: `count` of what lies in `slot` of `chest` (null: of the bag).
class Take:
	extends RefCounted
	var chest: WorldData.Chest = null
	var slot: int = -1
	var item: StringName = &""
	var grade: int = 0
	var count: int = 0


## The storage chests that crafting at station `at` may take from (docs/design/gear.md, ○): those within
## Config.CRAFT_CHEST_TILES of its footprint with no wall or door between, the nearest first, then row by row (an empty one too: it may be filled
## while this list is held). By hand (HAND: no station), or with the station gone: none. Whoever crafts passes them on: Main offline, a
## session's host for the station of the recipe's kind nearest the player (SessionHost._craft). Behind them the other stations as near (Beside).
static func chests_near(data: WorldData, at: StationAt) -> Array[WorldData.Chest]:
	var out: Array[WorldData.Chest] = []
	if data == null or at == null or at.kind == HAND or at.map != data.map_id \
			or station_kind(data.get_value(WorldData.Layer.PLACEABLE, at.rect.position)) != at.kind:
		return out
	out = chests_about(data, at.rect)
	for kind: StringName in _kinds_about(data, at):
		out.append(Beside.of(kind))
	return out


## Another station beside the one in use, among the chests there (docs/design/gear.md "곁의 것도 먼저"): nothing lies in it, and what is made at it of one thing
## alone can be made first for what is made here (made_here). One for each kind: the list is the same as long as the same stand there.
class Beside:
	extends WorldData.Chest
	static var _all: Dictionary[StringName, Beside] = {}
	var kind: StringName = &""

	func _init(p_kind: StringName) -> void:
		super(1)
		kind = p_kind

	static func of(p_kind: StringName) -> Beside:
		if not _all.has(p_kind):
			_all[p_kind] = Beside.new(p_kind)
		return _all[p_kind]


## The kinds of the other stations that stand as near to `at` as a chest it takes from may (chests_about), in STATION_ORDER.
static func _kinds_about(data: WorldData, at: StationAt) -> Array[StringName]:
	var there: Dictionary[StringName, bool] = {}
	var about: Rect2i = at.rect.grow(Config.CRAFT_CHEST_TILES)
	for y: int in range(about.position.y, about.end.y):
		for x: int in range(about.position.x, about.end.x):
			var kind: StringName = station_kind(data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))) if data.in_bounds(Vector2i(x, y)) else &""
			if kind.is_empty() or kind == at.kind or there.has(kind):
				continue
			var rect: Rect2i = data.footprint_at(Vector2i(x, y))
			if not _walled_off(data, at.rect, rect) and not _walled_off(data, rect, at.rect):
				there[kind] = true
	return STATION_ORDER.filter(func(kind: StringName) -> bool: return there.has(kind))


## chests_near's reach and order round footprint `about` (a chest's own: itself first). What a wall hides from either end is hidden from both
## (the line passes other tiles the other way round), so of two chests each reaches the other or neither does.
static func chests_about(data: WorldData, about: Rect2i) -> Array[WorldData.Chest]:
	var out: Array[WorldData.Chest] = []
	var far: Dictionary[Vector2i, int] = {}
	for key: Vector2i in data.chests:  # only those opened or filled so far: looking makes none (WorldData.chest_at does)
		if data.get_value(WorldData.Layer.PLACEABLE, key) != WorldData.PLACEABLE_CHEST:
			continue
		var rect: Rect2i = data.footprint_at(key)
		var d: int = _gap(rect, about)
		if d > Config.CRAFT_CHEST_TILES or _walled_off(data, about, rect) or _walled_off(data, rect, about):
			continue
		far[key] = d
	var keys: Array[Vector2i] = far.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] < far[b] or (far[a] == far[b] and _before(a, b)))
	for key: Vector2i in keys:
		out.append(data.chests[key])
	return out


## Tiles (Chebyshev) between footprints `a` and `b`, as tiles_to counts them.
static func _gap(a: Rect2i, b: Rect2i) -> int:
	var dx: int = maxi(maxi(a.position.x - (b.end.x - 1), b.position.x - (a.end.x - 1)), 0)
	var dy: int = maxi(maxi(a.position.y - (b.end.y - 1), b.position.y - (a.end.y - 1)), 0)
	return maxi(dx, dy)


## Whether a wall, a door or something of the village (a house, its walls) stands between the middles of footprints `a` and `b`. An open door as a
## shut one, its face below it too (Walls.blocks lets both through): what can be made does not change with it.
## Furniture does not count: the station and the chests block a line themselves (Combat.blocks_line).
static func _walled_off(data: WorldData, a: Rect2i, b: Rect2i) -> bool:
	var t: float = float(Config.TILE)
	for c: Vector2i in Combat.cells_on_line((Vector2(a.position) + Vector2(a.size) / 2.0) * t, (Vector2(b.position) + Vector2(b.size) / 2.0) * t):
		if Walls.is_wall(data, c) or Walls.is_face(data, c) or data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_VILLAGE:
			return true
	return false


## What `r` may take from `chests`: an altar's raise nothing (the relic is brought in the bag: the guide's words, Main._next_step), nor a boss's
## call (money, out of the bag), nor the tomb's (the bag's crystals, as at the tomb).
static func stores(r: Recipe, chests: Array[WorldData.Chest]) -> Array[WorldData.Chest]:
	var none: Array[WorldData.Chest] = []
	return none if r == null or r.is_upgrade() or r.sets_fight() else chests


## How many of `item` at `grade` (-1 = any) `inv` holds.
static func have(inv: Inventory, item: StringName, grade: int) -> int:
	return inv.count_of(item, grade)


## M11b: how many `inv` holds of what will do for input `i`, with what `chests` hold of it.
static func have_input(inv: Inventory, i: Ingredient, chests: Array[WorldData.Chest] = []) -> int:
	var n: int = chests_have(i, chests)
	for id: StringName in i.items():
		n += _have_for(inv, id, i)
	if i.stays:
		n += Gear.wearing(inv).filter(func(s: ItemStack) -> bool: return i.items().has(s.id)).size()
	return n


## How many `chests` hold of what will do for input `i`. Never gear: a piece to put an element on is the player's own (stays), and what wears
## is not taken out unseen.
static func chests_have(i: Ingredient, chests: Array[WorldData.Chest]) -> int:
	var n: int = 0
	if i.stays:
		return n
	for chest: WorldData.Chest in chests:
		for s: ItemStack in chest.slots:
			if _does(s, i):
				n += s.count
	return n


## The inputs of `r` (null: none) `inv` and `chests` have too little of.
static func short_of(r: Recipe, inv: Inventory, chests: Array[WorldData.Chest]) -> Array[Ingredient]:
	var out: Array[Ingredient] = []
	if r != null and inv != null:
		for i: Ingredient in r.inputs:
			if have_input(inv, i, chests) < i.count:
				out.append(i)
	return out


## The ore the bars of `short` (short_of) that are short melt from, as much as makes them good; none of it when `inv` and `chests` have that much. One
## step back, and of bars alone: a plank's log is not told of; nor of a melting the furnace does not list yet (unlocked).
static func ores_of(short: Array[Ingredient], inv: Inventory, chests: Array[WorldData.Chest]) -> Array[Ingredient]:
	var out: Array[Ingredient] = []
	for i: Ingredient in short:
		for r: Recipe in recipes():
			if r.is_repair() or r.output != i.item or r.inputs.size() != 1 or not str(r.inputs[0].item).begins_with("ore_") or not unlocked(r, inv):
				continue
			var ore: Ingredient = Ingredient.new(r.inputs[0].item, ceili(float(i.count - have_input(inv, i, chests)) / r.out_count) * r.inputs[0].count)
			if have_input(inv, ore, chests) < ore.count:
				out.append(ore)
	return out


## Whether stack `s` of a chest or the merchant's does for one of `needs` (short_of). `pieces`: a piece to be forged anew as well, which he takes out himself.
static func does_any(s: ItemStack, needs: Array[Ingredient], pieces: bool = false) -> bool:
	return needs.any(func(i: Ingredient) -> bool: return pieces and i.items().has(s.id) if i.stays else _does(s, i))


## Whether stack `s` of a chest does for input `i`.
static func _does(s: ItemStack, i: Ingredient) -> bool:
	return s != null and (s.id == i.item or i.others.has(s.id)) and s.max_durability() <= 0 \
		and (_grade_fits(i, s.grade, false) or i.or_finer and _grade_fits(i, s.grade, true))


## Which stacks input `i` is taken from: those of the exact grade in the bag, then in `chests`, then the finer ones (R83: Ingredient.or_finer) in
## the bag, then in `chests`. In each the input's items in turn, the nearest chest first, the last slot first. Short of it all: what there is.
## Counts, refusals, pictures and the taking itself all go by this.
static func plan(inv: Inventory, i: Ingredient, chests: Array[WorldData.Chest] = []) -> Array[Take]:
	var out: Array[Take] = []
	if i.stays:
		return out
	var bag: Array[WorldData.Chest] = [null]
	var need: int = i.count
	for finer: bool in [false, true]:
		if finer and not i.or_finer:
			break
		need = _plan_from(out, bag, inv, i, need, finer)
		need = _plan_from(out, chests, inv, i, need, finer)
	return out


## plan's one pass over `from` (null: the bag `inv`) for `need`, of the exact grade or the `finer`; returns what is still short.
static func _plan_from(out: Array[Take], from: Array[WorldData.Chest], inv: Inventory, i: Ingredient, need: int, finer: bool) -> int:
	if need == 0:
		return 0
	for id: StringName in i.items():
		for chest: WorldData.Chest in from:
			var slots: Array[ItemStack] = chest.slots if chest != null else inv.slots
			for slot: int in range(slots.size() - 1, -1, -1):
				var s: ItemStack = slots[slot]
				if s == null or s.id != id or not _grade_fits(i, s.grade, finer) or (chest != null and not _does(s, i)):
					continue
				var t: Take = Take.new()
				t.chest = chest
				t.slot = slot
				t.item = id
				t.grade = s.grade
				t.count = mini(need, s.count)
				out.append(t)
				need -= t.count
				if need == 0:
					return 0
	return need


## How many of input `i` come out of `chests` (plan).
static func from_chests(inv: Inventory, i: Ingredient, chests: Array[WorldData.Chest]) -> int:
	var n: int = 0
	if not chests.is_empty():
		for t: Take in plan(inv, i, chests):
			n += t.count if t.chest != null else 0
	return n


## R83: whether every input of `r` is met at its own grade (no finer one standing in: Ingredient.or_finer).
static func exact_inputs(inv: Inventory, r: Recipe, chests: Array[WorldData.Chest] = []) -> bool:
	for i: Ingredient in r.inputs:
		if i.stays:  # a piece to put an element on: the one that is worn does too, and it is of no grade
			if have_input(inv, i) < i.count:
				return false
			continue
		var n: int = 0
		for id: StringName in i.items():
			n += have(inv, id, i.grade)
		if n >= i.count:
			continue
		n = 0
		for t: Take in plan(inv, i, chests):
			n += t.count if i.grade < 0 or t.grade == i.grade else 0
		if n < i.count:
			return false
	return true


## How many of `id` at input `i`'s grade `inv` holds (R83: and finer, Ingredient.or_finer).
static func _have_for(inv: Inventory, id: StringName, i: Ingredient) -> int:
	if not i.or_finer or i.grade < 0:
		return have(inv, id, i.grade)
	var n: int = 0
	for g: int in range(i.grade, ItemDB.Grade.FINE + 1):
		n += have(inv, id, g)
	return n


## Whether a stack of grade `g` does for input `i` on the exact pass (`finer` false) or the finer one (R83, Ingredient.or_finer).
static func _grade_fits(i: Ingredient, g: int, finer: bool) -> bool:
	if i.grade < 0:
		return not finer
	return g > i.grade if finer else g == i.grade


## M11b: the item a panel shows for input `i`: the first one `inv` holds, else the first in `chests`, else the first one.
static func shown_input(inv: Inventory, i: Ingredient, chests: Array[WorldData.Chest] = []) -> StringName:
	if i.stays:
		var piece: ItemStack = Gear.to_enchant(inv, i.items())
		return piece.id if piece != null else i.item
	var takes: Array[Take] = plan(inv, i, chests)
	return takes[0].item if not takes.is_empty() else i.item


## What input `i` would take, [item, count] by item (plan's order); short of it: the whole count of the one a panel shows.
static func parts(inv: Inventory, i: Ingredient, chests: Array[WorldData.Chest] = []) -> Array[Array]:
	var of: Dictionary[StringName, int] = {}
	var need: int = i.count
	for t: Take in plan(inv, i, chests):
		of[t.item] = of.get(t.item, 0) + t.count
		need -= t.count
	if need > 0:
		return [[shown_input(inv, i, chests), i.count]] as Array[Array]
	var out: Array[Array] = []
	for id: StringName in of:
		out.append([id, of[id]])
	return out


## Why a player of `class_id` with `inv` may not craft `r` now ("" = it may). Checks the class, the inputs
## and the room for the output after the inputs are out. M7a: a repair needs a worn one of its item (no room needed).
## M12a: an upgrade needs `progress` (the world's) at the tier it raises from (no room needed: no item out). 2-3: one that cleanses also the
## altar standing on `surface` (the surface's data). `chests`: what the bag lacks may come from them (chests_near); the output goes into the bag.
## What is short but can be made here first is not (Chain).
static func refusal(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress = null, surface: WorldData = null,
		chests: Array[WorldData.Chest] = []) -> String:
	var why: String = _refusal(r, class_id, inv, progress, surface, chests)
	return _chain(r, class_id, inv, progress, surface, chests).why if why == WHY_MISSING else why


## What is made first, in the same go, for a recipe that is short of it: a bar for the sword, of the ore in the bag; a plank for the door, of a log
## (docs/design/gear.md 발굴 "광석을 들고 바로"). At the same station, or at another one beside it (Beside): the plank for the sword. `why`: why it may not be made that way either ("" = it may).
class Chain:
	extends RefCounted
	var steps: Array[Recipe] = []
	var why: String = ""


## Where what is made first (Chain) lies until the recipe takes it, the first of its chests: in no slot of the bag, or a full one would keep him from mending
## his hat with the ore in it. What is left of it then goes into the bag (_take_inputs): a plank of the two a log gives.
class Tray:
	extends WorldData.Chest

	func _init() -> void:
		super(1)
		slots.clear()

	func lay(by: Recipe, inv: Inventory) -> void:
		slots.append(ItemStack.new(by.output, by.out_count, ItemDB.normalize_grade(by.output, by.out_grade)))
		inv.note_made(by.output)

	## All of it into `inv`; whether it had room.
	func clear_into(inv: Inventory) -> bool:
		for s: ItemStack in slots:
			if s != null:
				s.count = inv.add(s.id, s.count, s.grade)
		slots = slots.filter(func(s: ItemStack) -> bool: return s != null and s.count > 0)
		return slots.is_empty()


## Makes `steps` for `r` of what `inv` and `chests` have; `on`: the chests `r` itself is made from then, the tray before them. Returns how many came out of `chests`.
static func _make_first(steps_of: Array[Recipe], inv: Inventory, chests: Array[WorldData.Chest], on: Array[WorldData.Chest]) -> int:
	var stored: int = 0
	var tray: Tray = Tray.new()
	for by: Recipe in steps_of:
		stored += _take_inputs(by, inv, chests)
		tray.lay(by, inv)
	if not steps_of.is_empty():
		on.append(tray)
	on.append_array(chests)
	return stored


## What is made first for `r` now (Chain.steps), one by one: none when nothing is short, or when `r` could not be made then.
static func steps(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress = null, surface: WorldData = null,
		chests: Array[WorldData.Chest] = []) -> Array[Recipe]:
	if _refusal(r, class_id, inv, progress, surface, chests) != WHY_MISSING:
		return []
	var c: Chain = _chain(r, class_id, inv, progress, surface, chests)
	if not c.why.is_empty():
		return []
	return c.steps


## The recipe for what `i` of `r` is made of, where that is one thing alone and made at the station `r` is made at, or at one of those `beside` it (Beside, among
## the chests there; null: there is none).
static func made_here(r: Recipe, i: Ingredient, beside: Array[WorldData.Chest] = []) -> Recipe:
	if i.stays or r.is_upgrade() or r.sets_fight():
		return null
	var by: Recipe = _made_at(r.station, i)
	for chest: WorldData.Chest in beside:
		if by == null and chest is Beside:
			by = _made_at((chest as Beside).kind, i)
	return by


static func _made_at(station: StringName, i: Ingredient) -> Recipe:
	for by: Recipe in recipes_for(station):
		if by.output == i.item and by.inputs.size() == 1 and not by.is_repair() and not by.enchants():
			return by
	return null


## All items that go into `r` (null: none), and what those of them are made of that come of one thing alone: who means to make it sells none of these (Sweep).
static func goes_into(r: Recipe) -> Array[StringName]:
	var out: Array[StringName] = []
	if r == null:
		return out
	for i: Ingredient in r.inputs:
		out.append_array(i.items())
		for by: Recipe in _recipes:
			if by.output == i.item and by.inputs.size() == 1 and not by.is_repair() and not by.enchants():
				out.append_array(by.inputs[0].items())
	return out


## How often `by` (made_here) is made for what `inv` and `chests` lack of `i`.
static func times_first(by: Recipe, i: Ingredient, inv: Inventory, chests: Array[WorldData.Chest]) -> int:
	return ceili(float(i.count - have_input(inv, i, chests)) / by.out_count)


## How many things `inv` and `chests` lack for `i` of `r`: where it can be made here first (made_here), of what it is made of. By the counts alone: neither
## the class nor the room.
static func _lacks_of(r: Recipe, i: Ingredient, inv: Inventory, chests: Array[WorldData.Chest]) -> int:
	var short: int = maxi(i.count - have_input(inv, i, chests), 0)
	var by: Recipe = made_here(r, i, chests) if short > 0 else null
	if by == null or not unlocked(by, inv):  # a friend gave him the bars, he never held the ore: not known yet
		return short
	return maxi(times_first(by, i, inv, chests) * by.inputs[0].count - have_input(inv, by.inputs[0], chests), 0)


## Of all of `r`'s inputs.
static func lacks(r: Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> int:
	chests = stores(r, chests)
	var n: int = 0
	for i: Ingredient in r.inputs:
		n += _lacks_of(r, i, inv, chests)
	return n


static func enough(r: Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> bool:
	return lacks(r, inv, chests) == 0


## What keeps `r` from being made: of short_of, not the bars there is ore enough for here. That is what he is told to go for.
static func held_up_by(r: Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> Array[Ingredient]:
	if r == null or inv == null:
		return []
	chests = stores(r, chests)
	return short_of(r, inv, chests).filter(func(i: Ingredient) -> bool: return _lacks_of(r, i, inv, chests) > 0)


## Whether `r`, which may be made now, would take what `other` (the recipe kept on the screen) then lacks.
static func takes_from(r: Recipe, other: Recipe, class_id: String, inv: Inventory, progress: WorldProgress = null, surface: WorldData = null,
		chests: Array[WorldData.Chest] = []) -> bool:
	if other == null or r == other or r.is_upgrade() or r.sets_fight():
		return false
	var bag: Inventory = copy_of(inv)
	var boxes: Array[WorldData.Chest] = _copies(chests)
	var on: Array[WorldData.Chest] = []
	_make_first(steps(r, class_id, inv, progress, surface, chests), bag, boxes, on)
	if r.is_repair() or r.enchants() or r.forges:
		_take_inputs(r, bag, on)
	else:
		_make(r, bag, on)
	return lacks(other, bag, boxes) > lacks(other, inv, chests)


## Tried on copies, for `r` that is short of something.
static func _chain(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress, surface: WorldData, chests: Array[WorldData.Chest]) -> Chain:
	var c: Chain = Chain.new()
	if not enough(r, inv, chests):
		c.why = WHY_MISSING
		return c
	chests = stores(r, chests)
	var bag: Inventory = copy_of(inv)
	var boxes: Array[WorldData.Chest] = _copies(chests)
	var tray: Tray = Tray.new()
	for i: Ingredient in short_of(r, inv, chests):
		var by: Recipe = made_here(r, i, chests)
		for n: int in times_first(by, i, inv, chests):
			c.why = _refusal(by, class_id, bag, progress, surface, boxes, false)
			if not c.why.is_empty():
				return c
			_take_inputs(by, bag, boxes)
			tray.lay(by, bag)
			c.steps.append(by)
	boxes.push_front(tray)
	c.why = _refusal(r, class_id, bag, progress, surface, boxes, false)
	if c.why.is_empty():
		_take_inputs(r, bag, boxes)
		if not tray.slots.is_empty() or not (r.is_repair() or r.enchants() or r.forges) and bag.room_for(r.output, r.out_grade) < r.out_count:
			c.why = WHY_NO_ROOM
	return c


static func _copies(chests: Array[WorldData.Chest]) -> Array[WorldData.Chest]:
	var out: Array[WorldData.Chest] = []
	for chest: WorldData.Chest in chests:
		if chest is Beside:
			out.append(chest)
			continue
		var box: WorldData.Chest = WorldData.Chest.new(chest.slots.size())
		for i: int in chest.slots.size():
			box.slots[i] = chest.slots[i].copy() if chest.slots[i] != null else null
		out.append(box)
	return out


## Of what is there as it is. `room`: whether what it gives has to go into the bag (not what a Chain makes first).
static func _refusal(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress, surface: WorldData, chests: Array[WorldData.Chest], room: bool = true) -> String:
	if r == null:
		return WHY_BAD_RECIPE
	chests = stores(r, chests)
	if r.is_repair() and not Gear.repair_on:
		return WHY_NO_REPAIR  # M7-fix: Config.GEAR_REPAIR_AT_ANVIL off
	if not r.vow.is_empty() and progress != null and progress.vow_held == r.vow:
		return WHY_VOW_HELD  # a boss's too, whose call was paid with it: of the rows of that call only this one is his
	if not r.call.is_empty():
		var no: String = progress.call_refusal(r.call, class_id) if progress != null else WHY_NO_CALL
		var price: Ingredient = as_paid(r, inv).inputs[0]
		return no if not no.is_empty() else (WHY_MISSING if have_input(inv, price) < price.count else "")
	if r.tomb or r.day:
		return ""
	if not unlocked(r, inv):
		return WHY_LOCKED
	if not r.allows(class_id):
		return r.class_refusal()
	if r.is_upgrade():
		var why: String = _upgrade_refusal(r, progress, surface)
		if not why.is_empty():
			return why  # M12a: before the inputs: a host (M12c) or a maxed altar says why whatever is held
	if r.is_repair() and Gear.most_worn(inv, r.repair) == null:
		return WHY_NOTHING_TO_REPAIR  # its row too stays after it was made
	if r.rune > 0 and Gear.to_enchant(inv, r.inputs[0].items(), r.rune) == null and Gear.to_enchant(inv, r.inputs[0].items()) != null:
		return WHY_HAS_TALENT
	if r.stone > RuneStone.NONE and piece_for(r, inv) == null and Gear.to_enchant(inv, r.inputs[0].items()) != null:
		return WHY_HAS_STONE
	if r.gleams and progress != null and progress.name_gleams:
		return WHY_GLEAMS
	if r.enchants() and Gear.to_enchant(inv, r.inputs[0].items()) == null and Gear.to_enchant(inv, [r.output] as Array[StringName]) != null:
		return WHY_HAS_ELEMENT  # the row stays after it was made
	for i: Ingredient in r.inputs:
		if have_input(inv, i, chests) < i.count:
			return WHY_MISSING
	if r.is_repair():
		return ""
	if r.enchants() and r.inputs.any(func(i: Ingredient) -> bool: return i.stays and Gear.to_enchant(inv, i.items(), r.rune, r.stone).broken()):
		return WHY_BROKEN_PIECE  # R89: no element works on it, and the crystals would be gone
	if r.is_upgrade() or r.enchants() or r.forges or not room:
		return ""  # no item out (R89: or none new): no room needed
	var trial: Inventory = copy_of(inv)
	_take_inputs(r, trial, chests, true)  # the bag's share of the same plan: what comes from a chest frees no room
	if trial.room_for(r.output, r.out_grade) < r.out_count:
		return WHY_NO_ROOM
	return ""


## Whether a Shift+click makes `r` several times (Config.CRAFT_MANY): a material, potion or piece to build with; never gear, a repair, an
## enchant, an altar's raise or a boss's call, nor what one of is enough: a tool of the hand (a slot each), what is put down once (a station, a chest).
static func makes_many(r: Recipe) -> bool:
	if r == null or r.is_upgrade() or r.is_repair() or r.enchants() or r.sets_fight() or Gear.max_durability(r.output) > 0:
		return false
	var made: ItemDB.ItemDef = ItemDB.get_def(r.output)
	if made.stack_max <= 1:
		return false
	var puts: int = made.place
	return not STATION_OF.has(puts) and puts != WorldData.PLACEABLE_CHEST


## Why upgrade `r` may not raise the altar of `progress` now ("" = it may, if the relic is there).
static func _upgrade_refusal(r: Recipe, progress: WorldProgress, surface: WorldData) -> String:
	if progress == null:
		return WHY_NO_ALTAR
	if not progress.can_raise(surface):
		return WHY_TIER_MAX
	if r.from_tier() >= WorldProgress.top_of(surface):
		return WHY_TIER_NEVER
	if progress.altar_tier < r.from_tier():
		return WHY_TIER_LOW if progress.altar_tier == 0 else WHY_TIER_LOW1
	if progress.altar_tier > r.from_tier():
		return WHY_TIER_PAST if progress.altar_tier == 1 else WHY_TIER_PAST2
	if not r.cleanses():
		return ""
	if surface == null:
		return WHY_NO_ALTAR
	return "" if surface.altar_rect.has_area() else WHY_ALTAR_CARRIED


## Crafts `r` for a player of `class_id` from `inv`, all or nothing (see the class comment). M7a: a repair takes its
## material (M7-rf: Config.GEAR_REPAIR_COST_ANYONE of it) and gives the most worn one of its item (Gear.most_worn) its
## full durability; nothing is added.
## M12a: an upgrade takes its inputs (the one relic) and raises `progress` (WorldProgress.raise_altar); `item` is what it raised. 2-3: one that
## cleanses also says which tiles of `surface` go clean and by which edits (nothing is changed on the data here).
static func craft(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress = null, surface: WorldData = null,
		chests: Array[WorldData.Chest] = []) -> Outcome:
	var o: Outcome = Outcome.new()
	o.why = refusal(r, class_id, inv, progress, surface, chests)
	if not o.ok():
		return o
	o.steps = steps(r, class_id, inv, progress, surface, chests)
	var on: Array[WorldData.Chest] = []
	o.stored += _make_first(o.steps, inv, stores(r, chests), on)
	if not r.call.is_empty():
		if progress.fight_for(r.call) == null:  # a guest's: his host has it (no refusal to him), here nothing would stand up for the money
			o.why = WHY_NO_CALL
			return o
		_take_inputs(as_paid(r, inv), inv)
		o.first = progress.pay_call(r.call, class_id)
		o.item = r.call
		o.count = 1
		return o
	if r.tomb or r.day:
		return o  # taken (Main._take_vow, _take_day): nothing goes in or comes out
	chests = on
	if r.is_upgrade():
		_take_inputs(r, inv)
		progress.raise_altar()
		o.item = r.upgrade
		o.count = 1
		if r.cleanses():
			o.cleansed = CorruptionSpread.cleanse_cells(surface, progress.altar_tier)
			o.edits = Purify.edits_for(surface, o.cleansed)
		return o
	if r.is_repair():
		var target: ItemStack = Gear.most_worn(inv, r.repair)
		o.stored += _take_inputs(r, inv, chests)
		target.durability = target.max_durability()
		inv.changed.emit()
		o.item = target.id
		o.count = 1
		o.grade = target.grade
		o.piece = target
		return o
	if r.enchants():
		var piece: ItemStack = piece_for(r, inv)
		o.stored += _take_inputs(r, inv, chests)
		if r.for_him():
			piece.stone = r.stone if r.stone > RuneStone.NONE else piece.stone
			piece.rune = r.rune if r.rune > 0 else piece.rune  # its element stays, and so does what is left of it; a gleam is the name's (Main)
			inv.changed.emit()
			o.item = piece.id
			o.count = 1
			return o
		var old: ItemStack = Gear.to_enchant(inv, r.inputs[1].items()) if r.moves() else null
		piece.id = r.output  # where it is and as worn as it is
		if old != null:
			old.id = Element.plain(old.id)
			inv.note_seen(old.id)
		inv.note_seen(r.output)
		o.item = r.output
		o.count = 1
		return o
	if r.forges:
		var of: ItemStack = piece_for(r, inv)
		o.stored += _take_inputs(r, inv, chests)
		var anew: ItemStack = forged(r, of)
		of.id = anew.id
		of.durability = anew.durability
		inv.note_seen(of.id)
		inv.changed.emit()
		o.item = of.id
		o.count = 1
		o.piece = of
		return o
	var had: Array[ItemStack] = Gear.all_of(inv)
	o.stored += _make(r, inv, chests)
	for s: ItemStack in inv.slots:
		if s != null and s.max_durability() > 0 and not had.has(s):
			o.piece = s
	o.item = r.output
	o.count = r.out_count
	o.grade = r.out_grade
	if surface != null and surface.collection != null and Potions.is_potion(r.output):
		surface.collection.did(class_id, &"brew", r.out_count)
	if surface != null and surface.collection != null and Meal.is_dish(r.output):
		surface.collection.did(class_id, &"cook", r.out_count)
	return o


## `r`'s inputs for its output, checked before. Returns how many of them came out of `chests`.
static func _make(r: Recipe, inv: Inventory, chests: Array[WorldData.Chest]) -> int:
	var stored: int = _take_inputs(r, inv, chests)
	var left: int = inv.add(r.output, r.out_count, r.out_grade)
	assert(left == 0, "refusal() checked the room")
	return stored


## Row `r` as it is paid for out of `inv` now: itself, or, a boss's call he is short of money for, one for crystals in its stead if he has those
## (Config.CALL_CRYSTALS). Short of both, the money's.
static func as_paid(r: Recipe, inv: Inventory) -> Recipe:
	if r.call.is_empty() or inv == null or have_input(inv, r.inputs[0]) >= r.inputs[0].count:
		return r
	var kinds: Array[StringName] = Element.CRYSTALS.duplicate()
	kinds.sort_custom(func(a: StringName, b: StringName) -> bool:
		var of_a: int = inv.count_of(a)
		var of_b: int = inv.count_of(b)
		return of_a > of_b or of_a == of_b and Element.CRYSTALS.find(a) < Element.CRYSTALS.find(b))
	var crystals: Ingredient = Ingredient.new(kinds[0], Config.CALL_CRYSTALS[r.call])
	crystals.others.append_array(kinds.slice(1))
	if have_input(inv, crystals) < crystals.count:
		return r
	var out: Recipe = Recipe.new()
	out.id = r.id
	out.station = r.station
	out.output = r.output
	out.call = r.call
	out.vow = r.vow
	out.inputs.append(crystals)
	return out


## Takes `r`'s inputs (checked before): each from the stacks `plan` names, read anew here. Returns how many came out of `chests`. `trial`: what
## `inv` gives goes, the chests stay as they are. What is left on a Chain's tray goes into the bag, and is not counted.
static func _take_inputs(r: Recipe, inv: Inventory, chests: Array[WorldData.Chest] = [], trial: bool = false) -> int:
	var stored: int = 0
	for i: Ingredient in r.inputs:
		var short: int = 0 if i.stays else i.count
		for t: Take in plan(inv, i, chests):
			short -= t.count
			if t.chest == null:
				inv.remove(t.slot, t.count)
				continue
			if trial:
				continue
			var s: ItemStack = t.chest.slots[t.slot]
			s.count -= t.count
			if s.count <= 0:
				t.chest.slots[t.slot] = null
			stored += 0 if t.chest is Tray else t.count
		assert(short == 0, "refusal() checked the inputs")
	for chest: WorldData.Chest in chests:
		if chest is Tray and not trial:
			(chest as Tray).clear_into(inv)
	if stored > 0:
		inv.changed.emit()  # the panels count the chests too
	return stored


## What a Shift+click would make now: how many times, and whether it leaves off before finer inputs than its first ones (goes_on).
class Batch:
	extends RefCounted
	var times: int = 0
	var spares: bool = false


## Whether a Shift+click goes on to make `r` once more (Main.craft_many), its first one made of inputs of their own grade (`exact`, exact_inputs):
## while it may be made of what is there as it is (what has to be made first is for one, Chain), and not on to the finer ones.
static func goes_on(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress, surface: WorldData, chests: Array[WorldData.Chest],
		exact: bool) -> bool:
	return _refusal(r, class_id, inv, progress, surface, chests).is_empty() and (not exact or exact_inputs(inv, r, chests))


## The Shift+click on `r` tried on copies.
static func batch(r: Recipe, class_id: String, inv: Inventory, progress: WorldProgress = null, surface: WorldData = null,
		chests: Array[WorldData.Chest] = []) -> Batch:
	var b: Batch = Batch.new()
	if not makes_many(r) or not refusal(r, class_id, inv, progress, surface, chests).is_empty():
		return b
	var bag: Inventory = copy_of(inv)
	var boxes: Array[WorldData.Chest] = _copies(chests)
	var exact: bool = exact_inputs(bag, r, boxes)
	while b.times == 0 or b.times < Config.CRAFT_MANY and goes_on(r, class_id, bag, progress, surface, boxes, exact):
		craft(r, class_id, bag, progress, surface, boxes)
		b.times += 1
	b.spares = b.times < Config.CRAFT_MANY and _refusal(r, class_id, bag, progress, surface, boxes).is_empty()
	return b


## Input `i` of `n` crafts together.
static func input_of(i: Ingredient, n: int) -> Ingredient:
	var all: Ingredient = Ingredient.new(i.item, i.count * n, i.grade)
	all.others = i.others
	all.or_finer = i.or_finer
	all.stays = i.stays
	return all


## A detached copy of `inv` (stacks, selection, what it has seen; M7a: the worn armour) to try a craft on.
static func copy_of(inv: Inventory) -> Inventory:
	var c: Inventory = Inventory.new(inv.size(), inv.hotbar_size)
	c.load_state(inv.slots, inv.selected)
	c.seen = inv.seen.duplicate()
	c.armor = inv.armor.copy() if inv.armor != null else null
	for i: int in inv.worn.size():
		c.worn[i] = inv.worn[i].copy() if inv.worn[i] != null else null  # format-29: the other parts
	c.hide_hat = inv.hide_hat
	return c


## Whether a player of `class_id` may keep `r` on the screen (Hud.can_pin; the character's file "pinned"): a thing it can make or an
## altar's raise, not a repair, an enchant or a call.
static func pinnable(r: Recipe, class_id: String) -> bool:
	return r != null and not r.is_repair() and not r.enchants() and not r.sets_fight() and r.allows(class_id)
