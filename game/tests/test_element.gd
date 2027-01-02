extends "res://tests/base_test.gd"
## R89 (docs/loop.md B): the basic enchant (items/element.gd). The item and recipe tables and what they leave room for; the crystals (by the seed
## and the tile, enough of them in a generated dungeon, one from every elite); an enchant changes the piece where it is (in the bag, in hand, on
## the body), keeps its wear, takes the crystals only, and another element takes its place; damage, defence, wear, repair and price stay the plain
## item's; each element's own part of a blow and of a hit, never a skill's, gone with the break; the magic circle put down and used; both through the save files; the
## same through a host's CRAFT request.

const PM := preload("res://tests/test_prayer_main.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const TC := preload("res://tests/test_capture.gd")
const SwordT1: StringName = &"sword_t1"


func run() -> Array[String]:
	_check_tables()
	_check_crystals()
	_check_enchant()
	_check_moves()
	_check_same_gear()
	_check_blows()
	_check_sparks()
	_check_arrows()
	_check_guard()
	_check_texts()
	_check_which()
	_check_which_others()
	_check_broken()
	_check_saved()
	_check_session()
	await _check_main()
	return failures


## Two pieces an enchant may go on: its card says that the one in hand is taken, and it is; with one alone, or the other broken, it says what becomes of the
## element instead where there is the room. Every card has it for the first.
func _check_which() -> void:
	for plain: StringName in Element.gear():
		for element: StringName in Element.ALL:
			var r: Crafting.Recipe = recipe(plain, element)
			for other: StringName in Element.ALL + ([&""] as Array[StringName]):
				if other == element:
					continue
				var inv: Inventory = bag({Element.crystal(element): 2})
				inv.slots[3] = ItemStack.new(plain if other.is_empty() else Element.variant(plain, other), 1, 0)
				inv.note_seen(inv.slots[3].id)
				inv.note_seen(plain)
				var label: String = "%s on a %s" % [r.id, inv.slots[3].id]
				inv.select(4)
				check(not _says_which(r, inv), label + ": one alone")
				inv.slots[4] = ItemStack.new(plain, 1, 0)
				check(_first(r, inv).ends_with(NamesKo.ENCHANTS_HELD), label + ": two, and one in hand")
				check(Gear.to_enchant(inv, r.inputs[0].items()) == inv.slots[4], label + ": which is the one it goes on")
				inv.select(6)
				check(_first(r, inv).ends_with(NamesKo.ENCHANTS_HOLD), label + ": two, and neither in hand")
				inv.slots[4].durability = 0
				check(not _says_which(r, inv), label + ": the other broken")


## The other rows that take a piece and leave it (an element moved, a talent, a name's gleam) say what they do with two pieces there as with one.
func _check_which_others() -> void:
	var n: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		if not r.enchants() or not r.moves() and not r.for_him():
			continue
		n += 1
		var inv: Inventory = bag()
		for i: int in r.inputs.size():
			for id: StringName in r.inputs[i].items():
				inv.note_seen(id)
		inv.slots[3] = ItemStack.new(r.inputs[0].item, 1, 0)
		inv.slots[4] = ItemStack.new(r.inputs[0].item, 1, 0)
		for hand: int in [4, 6]:
			inv.select(hand)
			check_eq(_first(r, inv), NamesKo.recipe_does(r, "paladin"), "%s, two pieces: what it does" % r.id)
	check(n > 40, "setup: %d rows" % n)


func _says_which(r: Crafting.Recipe, inv: Inventory) -> bool:
	var text: String = _first(r, inv)
	return text.ends_with(NamesKo.ENCHANTS_HELD) or text.ends_with(NamesKo.ENCHANTS_HOLD)


func _first(r: Crafting.Recipe, inv: Inventory) -> String:
	var c: InfoCard.Content = InfoCard.of_recipe(r, "paladin", inv, null)
	check(InfoCard.height_of(c, InfoCard.rows_of(c).size()) <= InfoCard.BESIDE_MAX_H, "%s: its card stands beside the rows" % r.id)
	var text: String = c.blocks[0][0][0]
	return text


static func bag(items: Dictionary[StringName, int] = {}) -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in items:
		inv.add(id, items[id])
	return inv


static func recipe(gear: StringName, element: StringName) -> Crafting.Recipe:
	return Crafting.recipe(Element.variant(gear, element))


func _check_tables() -> void:
	check(ItemDB.count() <= NetProtocol.ITEMS_MAX, "v29: an item in hand is its index + 1 in one byte, 255 never (%d items of %d)" % [ItemDB.count(), NetProtocol.ITEMS_MAX])
	check(Crafting.recipe_count() <= NetProtocol.CRAFT_BLOW and NetProtocol.OP_SIZES[NetProtocol.Op.CRAFT] == 3,
		"v29: a CRAFT request's recipe is two bytes (%d recipes)" % Crafting.recipe_count())
	var gear: Array[StringName] = Element.gear()
	check_eq(gear.size(), 22, "fifteen better weapons, four armours, three hats: %s" % [gear])
	check_eq(Crafting.index_of(&"magic_circle"), 52, "the older recipes keep their places")
	for plain: StringName in gear:
		for element: StringName in Element.ALL:
			var id: StringName = Element.variant(plain, element)
			var def: ItemDB.ItemDef = ItemDB.get_def(id)
			var was: ItemDB.ItemDef = ItemDB.get_def(plain)
			check(def != null and def.kind == was.kind and def.action == was.action and def.durability == was.durability and def.tier == was.tier
				and def.stack_max == 1 and (def.is_armor() or Gear.base(id) == Gear.base(plain)) and Element.plain(id) == plain and Element.of(id) == element, "%s is %s with it on" % [id, plain])
			var r: Crafting.Recipe = Crafting.recipe(id)
			check(r != null and r.station == Crafting.CIRCLE and r.allows("miner") and r.enchants() and r.inputs[1].item == Element.crystal(element),
				"%s: anyone's at the circle" % id)
			check(ItemIcons.texture_for(id) != null and ItemIcons.texture_for(id) != ItemIcons.texture_for(plain), "%s: its own icon" % id)
	for crystal: StringName in Element.CRYSTALS:
		check(ItemDB.get_def(crystal).kind == ItemDB.Kind.MATERIAL and ItemIcons.texture_for(crystal) != null, "%s: a material" % crystal)
	check(Element.of(&"sword").is_empty() and Element.plain(&"stone_a") == &"stone_a", "other items have none")


func _check_crystals() -> void:
	# A generated dungeon as every world has it: how many crystals its walls hold, by the rule that reads them.
	var d: WorldData = DungeonGen.generate(1)
	var from_ore: Dictionary[StringName, int] = {}
	var from_rock: int = 0
	var ore: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if not Walls.is_wall(d, c):
				continue
			var has_ore: bool = Walls.ore_at(d, c) != Walls.ORE_NONE
			ore += 1 if has_ore else 0
			var got: StringName = Element.crystal_in(d, c, has_ore)
			if got.is_empty():
				continue
			if has_ore:
				from_ore[got] = from_ore.get(got, 0) + 1
			else:
				from_rock += 1
	var n: int = 0
	for k: StringName in from_ore:
		n += from_ore[k]
	note("dungeon seed 1: %d ore tiles, %d crystals in them (%s), %d in the rock" % [ore, n, from_ore, from_rock])
	check(from_ore.size() == 3 and n >= Config.ELEMENT_CRYSTALS * 2, "its ore has all three elements")
	var again: WorldData = DungeonGen.generate(1)
	again.map_id = d.map_id
	var same: bool = true
	for i: int in d.size.x * d.size.y:
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		same = same and Element.crystal_in(d, c, true) == Element.crystal_in(again, c, true)
	check(same, "the same world again: the same crystals in the same tiles")
	# A strike gives it with the ore; a full bag drops it on the tile.
	var at: Vector2i = Walls.NO_CELL
	for y2: int in range(1, 200):
		if not Element.crystal_in(_room(), Vector2i(5, y2 % 8 + 1), true).is_empty():
			at = Vector2i(5, y2 % 8 + 1)
			break
	if at == Walls.NO_CELL:
		for x3: int in range(1, 11):
			for y3: int in range(1, 9):
				if at == Walls.NO_CELL and not Element.crystal_in(_room(), Vector2i(x3, y3), true).is_empty():
					at = Vector2i(x3, y3)
	if check(at != Walls.NO_CELL, "a tile with a crystal in the test's room"):
		var room: WorldData = _room()
		room.set_value(WorldData.Layer.WALL, at, Walls.pack(Walls.KIND_ROCK, 0))
		room.set_value(WorldData.Layer.ORE, at, Walls.ORE_COPPER)
		var want: StringName = Element.crystal_in(room, at, true)
		var inv: Inventory = Inventory.new()
		var feet: Vector2 = Vector2((at + Vector2i(0, 1)) * Config.TILE) + Vector2(8, 12)
		for i: int in 12:
			var r: Mining.Result = Mining.strike(room, feet, Mining.MINER_CLASS, inv, at)
			for e: EditLog.WorldEdit in r.edits:
				EditLog.apply_to_data(room, e)
			if not r.broken.is_empty():
				break
		check(inv.count_of(&"ore_copper") == 1 and inv.count_of(want) == 1, "the ore and its crystal: %s" % want)
	# An elite's kill takes a serial a row: however many rows, the elements come mixed.
	for rows: Array in [Config.HERETIC_ELITE_DROPS, Config.CORRUPTED_ELITE_DROPS, Config.THIRD_ELITE_DROPS]:
		var of_them: Dictionary[StringName, int] = {}
		for kill: int in 30:
			var left: StringName = Element.elite_crystal(100 + kill * rows.size())
			of_them[left] = of_them.get(left, 0) + 1
		var even: bool = of_them.size() == 3
		for left: StringName in of_them:
			even = even and of_them[left] >= 4
		check(even, "elites of %d rows leave all three: %s" % [rows.size(), of_them])
	for rows: Array in [Config.HERETIC_ELITE_DROPS, Config.CORRUPTED_ELITE_DROPS, Config.THIRD_ELITE_DROPS]:
		check(rows.any(func(row: Array) -> bool: return row[0] == Config.ANY_CRYSTAL), "every elite leaves one: a world with no ore left has them too")


## A dungeon map of floor alone.
static func _room() -> WorldData:
	var d: WorldData = WorldData.new(Vector2i(12, 10))
	d.world_seed = 1
	d.map_id = Config.MAP_DUNGEON
	return d


func _check_enchant() -> void:
	var fire: Crafting.Recipe = recipe(SwordT1, Element.FIRE)
	var ice: Crafting.Recipe = recipe(SwordT1, Element.ICE)
	var inv: Inventory = bag({SwordT1: 1, &"crystal_fire": 3, &"crystal_ice": 2})
	var slot: int = 0
	while inv.stack_at(slot).id != SwordT1:
		slot += 1
	inv.stack_at(slot).durability = 33
	check_eq(_enchants(inv), 2, "the rows of what he holds crystals of (seen) and gear for")
	var o: Crafting.Outcome = Crafting.craft(fire, "cleric", inv)
	check(o.ok() and o.item == &"sword_t1_fire", "fire on the sword (%s)" % o.why)
	check(inv.stack_at(slot).id == &"sword_t1_fire" and inv.stack_at(slot).durability == 33, "in its own slot, as worn as it was")
	check(inv.count_of(&"crystal_fire") == 1 and inv.count_of(SwordT1) == 0 and inv.has_seen(&"sword_t1_fire"), "for two crystals")
	check_eq(Crafting.craft(fire, "cleric", inv).why, Crafting.WHY_HAS_ELEMENT, "fire on fire: nothing to change")
	o = Crafting.craft(ice, "cleric", inv)
	check(o.ok() and inv.stack_at(slot).id == &"sword_t1_ice" and inv.stack_at(slot).durability == 33, "ice takes the fire's place")
	check_eq(Crafting.craft(fire, "cleric", inv).why, Crafting.WHY_MISSING, "one crystal is too few")
	check(inv.stack_at(slot).id == &"sword_t1_ice" and inv.count_of(&"crystal_fire") == 1, "and nothing is spent")
	# A full bag; the worn armour; the one in hand before the others.
	var full: Inventory = bag({&"armor_t1": 1, &"crystal_earth": 2})
	Gear.equip(full, 0)
	for i: int in full.size():
		if full.stack_at(i) == null:
			full.slots[i] = ItemStack.new(&"axe", 1, 0)
	o = Crafting.craft(recipe(&"armor_t1", Element.EARTH), "miner", full)
	check(o.ok() and full.armor.id == &"armor_t1_earth", "the armour he wears, with a full bag (%s)" % o.why)
	var two: Inventory = bag({&"crystal_fire": 2})
	two.slots[2] = ItemStack.new(SwordT1, 1, 0, 90)
	two.slots[5] = ItemStack.new(SwordT1, 1, 0, 40)
	two.note_seen(SwordT1)
	two.select(5)
	Crafting.craft(fire, "paladin", two)
	check(two.stack_at(5).id == &"sword_t1_fire" and two.stack_at(2).id == SwordT1, "of two swords the one in hand")
	check_eq(Crafting.craft(fire, "paladin", bag({&"crystal_fire": 5})).why, Crafting.WHY_LOCKED, "no gear: nothing")
	check_eq(_enchants(bag({&"crystal_fire": 5})), 0, "and no rows")


static func move(better: StringName, worse: StringName, element: StringName) -> Crafting.Recipe:
	return Crafting.recipe(StringName("%s_from_%s" % [Element.variant(better, element), worse]))


## An element goes up from a piece to the one that takes its place: no crystals, the old one plain, each as worn as it was.
func _check_moves() -> void:
	var pairs: Array[String] = []
	for r: Crafting.Recipe in Crafting.recipes().filter(func(x: Crafting.Recipe) -> bool: return x.moves()):
		var worse: StringName = r.inputs[1].item
		if Element.of(worse) == Element.FIRE:
			pairs.append("%s>%s" % [Element.plain(worse), r.inputs[0].item])
		check(r.station == Crafting.CIRCLE and r.allows("miner") and Element.of(r.output) == Element.of(worse) and r.output == Element.variant(r.inputs[0].item, Element.of(worse)), "%s: that element, anyone's, at the circle" % r.id)
	pairs.sort()
	check_eq(", ".join(pairs), "armor_t1>armor_rare, armor_t1>armor_t2, bow_t1>bow_t2, hat_t1>hat_t2, holy_light_t1>holy_light_t2, pickaxe_t1>pickaxe_t2, sickle_t1>sickle_t2, sword_t1>sword_t2",
		"up a tier only (never to one as good: ● R91), the same weapon or the same part")
	var up: Crafting.Recipe = move(&"sword_t2", SwordT1, Element.FIRE)
	var inv: Inventory = bag({&"sword_t1_fire": 1, &"sword_t2": 1, &"crystal_fire": 2})
	inv.stack_at(0).durability = 33
	inv.stack_at(1).durability = 70
	var circle: Array[Crafting.Recipe] = Crafting.shown_recipes(Crafting.CIRCLE, inv)
	check(circle[0] == up and circle.has(recipe(&"sword_t2", Element.FIRE)), "its row stands over the one that takes crystals")
	var changed: Array[int] = [0]
	inv.changed.connect(func() -> void: changed[0] += 1)
	var o: Crafting.Outcome = Crafting.craft(up, "paladin", inv)
	check(o.ok() and o.item == &"sword_t2_fire" and inv.stack_at(1).id == &"sword_t2_fire" and inv.stack_at(1).durability == 70, "the silver sword has the fire (%s)" % o.why)
	check(inv.stack_at(0).id == SwordT1 and inv.stack_at(0).durability == 33, "the iron one is plain, as worn as it was")
	check(inv.count_of(&"crystal_fire") == 2 and changed[0] > 0 and inv.has_seen(SwordT1), "no crystal went, and the panels hear of it")
	check_eq(Crafting.craft(up, "paladin", inv).why, Crafting.WHY_HAS_ELEMENT, "once more: it has it")
	for r: Crafting.Recipe in Crafting.recipes().filter(func(x: Crafting.Recipe) -> bool: return x.moves()):
		var both: Inventory = bag({r.inputs[0].item: 1, r.inputs[1].item: 1})
		var c: InfoCard.Content = InfoCard.of_recipe(r, "paladin", both, null)
		var says: String = str(c.blocks)
		check(says.contains(NamesKo.MOVE_DOES) and says.contains(NamesKo.move_costs(r)) and says.contains(NamesKo.hint("move")) and InfoCard.height_of(c, InfoCard.rows_of(c).size()) <= InfoCard.BESIDE_MAX_H,
			"%s: its whole card, nothing left out for room" % r.id)
		check(UiText.width(NamesKo.move_note(r)) <= 398, "%s: its note in one row of the smallest view" % r.id)
	# Worn pieces count, on either side.
	var on: Inventory = bag({&"hat_t2": 1, &"armor_t1_ice": 1})
	on.wear(ItemStack.new(&"hat_t1_earth", 1, 0, 20))
	on.wear(ItemStack.new(&"armor_rare", 1, 0))
	check(Crafting.craft(move(&"hat_t2", &"hat_t1", Element.EARTH), "archer", on).ok() and on.count_of(&"hat_t2_earth") == 1
		and on.piece(Gear.PART_HAT).id == &"hat_t1" and on.piece(Gear.PART_HAT).durability == 20, "off the hat he wears")
	check(Crafting.craft(move(&"armor_rare", &"armor_t1", Element.ICE), "archer", on).ok() and on.armor.id == &"armor_rare_ice" and on.count_of(&"armor_t1") == 1, "onto the coat he wears")
	# A piece with an element takes none over it (its own crystals would be lost), a broken one neither takes nor gives.
	var has: Inventory = bag({&"sword_t1_fire": 1, &"sword_t2_ice": 1})
	has.note_seen(&"sword_t2")
	check(not Crafting.shown_recipes(Crafting.CIRCLE, has).has(up) and not Crafting.craft(up, "paladin", has).ok() and has.count_of(&"sword_t2_ice") == 1, "never over another element")
	var broken: Inventory = bag({&"sword_t1_fire": 1, &"sword_t2": 1})
	broken.stack_at(1).durability = 0
	check(Crafting.craft(up, "paladin", broken).why == Crafting.WHY_BROKEN_PIECE and broken.count_of(&"sword_t1_fire") == 1, "a broken silver sword: mended first")
	broken.stack_at(1).durability = 50
	Gear.wear(broken.stack_at(0), 1000)
	check(not Crafting.shown_recipes(Crafting.CIRCLE, broken).has(up) and Crafting.craft(up, "paladin", broken).why == Crafting.WHY_MISSING, "the iron one broke: its fire is gone")
	# What the anvil's note goes by: his old piece, not one without an element.
	check(Crafting.move_to(&"sword_t2", bag({&"sword_t1_earth": 1})) == move(&"sword_t2", SwordT1, Element.EARTH), "a silver sword for the one with earth")
	check(Crafting.move_to(&"sword_t2", bag({SwordT1: 1, &"bow_t1_fire": 1})) == null, "none for a plain one or another's weapon")


## At the circle with both: it opens on the move, which says what it costs before the press; and the anvil tells of the circle.
func _check_move_shown(main: Main, station: Crafting.StationAt) -> void:
	var inv: Inventory = main.player.inventory
	var kept: Array[ItemStack] = inv.slots.duplicate()
	inv.clear()
	inv.add(&"sword_t1_fire", 1)
	inv.add(&"sword_t2", 1)
	inv.add(&"crystal_fire", 2)
	main.open_crafting(station)
	var panel: CraftingPanel = main.hud.crafting
	var row: Crafting.Recipe = panel.selected_recipe()
	check(row.moves() and panel.selected == 0, "opens on the row that takes no crystals (%s)" % row.id)
	var says: String = str(panel.card(main.player).blocks)
	check(says.contains(NamesKo.move_costs(row)) and says.contains(NamesKo.hint("move")) and NamesKo.move_costs(row).contains("되돌릴 수 없습니다"), "its card: what is lost, before the press (%s)" % says)
	panel.craft_requested.emit(0)
	check(inv.count_of(&"sword_t2_fire") == 1 and inv.count_of(&"crystal_fire") == 2 and panel.selected_recipe() == row, "moved, and the frame stays on its row")
	says = str(panel.card(main.player).blocks)
	check(not says.contains("되돌릴") and says.contains(NamesKo.refusal(Crafting.WHY_HAS_ELEMENT, "recipe")), "done: no more of that (%s)" % says)
	main.close_crafting()
	inv.clear()
	inv.add(&"sword_t1_ice", 1)
	inv.add(&"ingot_silver", 10)
	inv.add(&"planks", 4)
	var anvil: Crafting.StationAt = Crafting.StationAt.new()
	anvil.kind = Crafting.ANVIL
	anvil.rect = station.rect
	main.open_crafting(anvil)
	main.craft_row(panel.recipes.find(Crafting.recipe(&"sword_t2")))
	main.close_crafting()
	check_eq(inv.count_of(&"sword_t2"), 1, "setup: a silver sword at the anvil")
	var told: String = NamesKo.move_note(move(&"sword_t2", SwordT1, Element.ICE))
	check(main.hud.notes_or_will(told) and told == "마법진에서 철 검의 얼음 원소를 은 검으로 옮길 수 있습니다", "a silver sword made: where its element can go (%s)" % told)
	# In a session the note comes with the request; what is not there to make asks and says nothing.
	for silver: int in [10, 0]:
		inv.clear()
		inv.add(&"sword_t1_ice", 1)
		inv.note_seen(&"ingot_silver")
		if silver > 0:
			inv.add(&"ingot_silver", silver)
		inv.add(&"planks", 4)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.hud._kept_back.clear()
		main.open_crafting(anvil)
		main.net.role = NetSession.Role.CLIENT
		main.craft_row(panel.recipes.find(Crafting.recipe(&"sword_t2")))
		main.net.role = NetSession.Role.OFFLINE
		main.net.local_ops.clear()
		main.close_crafting()
		check(main.hud.notes_or_will(told) == (silver > 0) and inv.count_of(&"sword_t2") == 0, "asked of the host with %d silver: told so only if it can be made" % silver)
	inv.clear()
	for i: int in kept.size():
		inv.slots[i] = kept[i]


## A bare piece that is worn is what the circle opens on, not the dust of the crystal it takes.
func _check_worn_first(main: Main, station: Crafting.StationAt) -> void:
	var inv: Inventory = main.player.inventory
	var kept: Array[ItemStack] = inv.slots.duplicate()
	var on: ItemStack = inv.armor
	inv.clear()
	inv.add(&"armor_t1", 1)
	inv.armor = inv.stack_at(0)
	inv.slots[0] = null
	inv.add(&"crystal_ice", Crafting.recipe(&"armor_t1_ice").inputs[1].count)
	check(Crafting.exact_inputs(inv, Crafting.recipe(&"armor_t1_ice")) and not Crafting.exact_inputs(inv, Crafting.recipe(&"armor_t1_fire")), "the piece on counts, a crystal that is not there does not")
	main.open_crafting(station)
	check_eq(main.hud.crafting.selected_recipe().id, &"armor_t1_ice", "opens on the armour's row")
	main.close_crafting()
	inv.armor = null
	check(not Crafting.exact_inputs(inv, Crafting.recipe(&"armor_t1_ice")), "nor the piece that is not there")
	inv.clear()
	for i: int in kept.size():
		inv.slots[i] = kept[i]
	inv.armor = on


## A mouse at rest on a skill's or the armour's slot, and the keys: the card is the row's they pick, beside its panel. Once the pause is over it is
## where the mouse is by then.
func _check_card_of_keys(main: Main, station: Crafting.StationAt) -> void:
	var hud: Hud = main.hud
	var view: Vector2i = hud.view_size()
	var bar: int = main.player.inventory.hotbar_size
	var skill: Vector2 = Vector2(Hud.skill_slot_origin(0, bar, view)) + Vector2(5, 5)
	for at: Vector2 in [skill, Vector2(Hud.armor_slot_origin(bar, view)) + Vector2(5, 5)] as Array[Vector2]:
		main.open_crafting(station)
		hud._refresh_card()
		hud.hover_at(at)
		hud._refresh_card()
		var row: InfoCard.Content = hud.crafting.card(main.player)
		check(hud.card_now().title != row.title, "setup: the slot's card (%s)" % hud.card_now().title)
		hud.crafting.move_selection(1)
		hud._refresh_card()
		row = hud.crafting.card(main.player)
		check(hud.card_now().title == row.title and hud.card.visible and hud.card.rect.end.x <= hud.crafting.panel_rect().position.x, "a key: the row's card, beside the panel (%s)" % row.title)
		main.close_crafting()
	main.toggle_collection()
	hud.hover_at(Hud.NOWHERE)
	hud._refresh_card()
	var beside: Rect2i = hud.card.rect
	hud.hover_at(skill)
	hud._refresh_card()
	check(hud.card.visible and beside.has_area() and hud.card.rect == beside, "over the collection: its entry's card stands where it does without the mouse (%s, %s)" % [hud.card.rect, beside])
	main.close_collection()
	hud.hover_at(skill)
	hud.notification(Node.NOTIFICATION_PAUSED)
	hud.notification(Node.NOTIFICATION_UNPAUSED)
	check(hud.hover_point != skill and hud.hover_point != Hud.NOWHERE, "after the menu: where the mouse is now (%s)" % hud.hover_point)
	hud.hover_at(Hud.NOWHERE)
	hud.notification(Node.NOTIFICATION_PAUSED)
	hud.notification(Node.NOTIFICATION_UNPAUSED)
	check(hud.hover_point == Hud.NOWHERE, "and nowhere if it was the keys'")


## The enchant rows the circle shows for bag `inv` (its other rows: the dusts, test_dust).
static func _enchants(inv: Inventory) -> int:
	return Crafting.shown_recipes(Crafting.CIRCLE, inv).filter(func(r: Crafting.Recipe) -> bool: return r.enchants()).size()


## In everything else the piece is its plain item.
func _check_same_gear() -> void:
	for plain: StringName in Element.gear():
		for element: StringName in Element.ALL:
			var id: StringName = Element.variant(plain, element)
			var a: ItemStack = ItemStack.new(plain, 1, 0)
			var b: ItemStack = ItemStack.new(id, 1, 0)
			check(Gear.attack_damage(a, 20) == Gear.attack_damage(b, 20) and a.durability == b.durability and Shop.pays_for_stack(a) == Shop.pays_for_stack(b),
				"%s: the damage, durability and price of %s" % [id, plain])
			if Gear.is_armor(id):
				var wa: Inventory = Inventory.new()
				var wb: Inventory = Inventory.new()
				wa.wear(a)
				wb.wear(b)
				check(Gear.defence(wa) == Gear.defence(wb) and Gear.steady(wa) == Gear.steady(wb), "%s: its defence" % id)
			var repair: Crafting.Recipe = Crafting.recipe(StringName("repair_%s" % plain))
			var inv: Inventory = bag({repair.inputs[0].item: repair.inputs[0].count})
			b.durability = 5
			inv.add_stack(b)
			check(Crafting.shown_recipes(Crafting.ANVIL, inv).has(repair), "%s: the anvil shows its repair" % id)
			var o: Crafting.Outcome = Crafting.craft(repair, "miner", inv)
			check(o.ok() and o.item == id and inv.count_of(id) == 1 and inv.count_of(repair.inputs[0].item) == 0, "%s: repaired for the same, the element stays (%s)" % [id, o.why])
	var last: ItemStack = ItemStack.new(&"sword_t2_ice", 1, 0, 1)
	check(Gear.wear(last, 1) and last.id == &"sword_t2" and last.broken(), "it breaks: the element is gone")


func _check_blows() -> void:
	check_eq(Element.blow(21, Element.FIRE, Element.Foe.HERETIC), 24, "fire on a heretic")
	check_eq(Element.blow(21, Element.ICE, Element.Foe.BEAST), 26, "ice on a beast")
	check_eq(Element.blow(20, Element.EARTH, Element.Foe.BOSS), 23, "earth on a boss")
	# The crystals' and the circle's cards say "what the anvil makes": every piece an element goes on is made there.
	var made: Array[StringName] = []
	for rec: Crafting.Recipe in Crafting.recipes_for(Crafting.ANVIL):
		made.append(rec.output)
	for id: StringName in Element.gear():
		check(made.has(id), "%s is made at the anvil" % id)
	# Every rare kind can still be taken alive with an ice bow of tier 1, with and without the collection's benefit (Config.CAPTURE_HP_PCT).
	for kind: StringName in Config.CREATURES:
		var beast: CreatureSim = CreatureSim.new()
		beast.kind = kind
		check_eq(Element.foe_of(beast), Element.Foe.RARE if beast.rare() else Element.Foe.BEAST, "%s as a foe" % kind)
		if not beast.rare():
			continue
		for arrow: int in [18, Collection.arrow_hit(18)] as Array[int]:
			beast.hp = beast.hp_max()
			while beast.hp > 0 and not beast.can_be_taken():
				beast.hp -= Element.blow(arrow, Element.ICE, Element.foe_of(beast))
			check(beast.can_be_taken(), "%s with %d a shot comes into the snare's share (%d HP)" % [kind, arrow, beast.hp])
	check_eq(Element.blow(20, Element.EARTH, Element.Foe.SHRINE), 23, "and a shrine")
	for element: StringName in [&"", Element.FIRE, Element.ICE, Element.EARTH]:
		var more: int = 0
		for foe: Element.Foe in [Element.Foe.HERETIC, Element.Foe.BEAST, Element.Foe.BOSS]:
			more += 1 if Element.blow(20, element, foe) > 20 else 0
			check(Element.blow(20, element, foe) >= 20, "never less")
		check_eq(more, 0 if element.is_empty() else 1, "%s: one sort of enemy" % element)


## A blow whose element tells has the element's colour in its spark; another foe, another item in hand or a broken weapon: the plain one.
func _check_sparks() -> void:
	var fire: ItemStack = ItemStack.new(Element.variant(&"sword_t1", Element.FIRE), 1, 0, 90)
	check(Feel.spark_of(fire.id, fire, Element.Foe.HERETIC) == Feel.SPARK_ELEMENT[0], "fire on a heretic: a red spark")
	check(Feel.spark_of(fire.id, fire, Element.Foe.BEAST) == Feel.SPARK_FOE, "on a beast it does nothing: the plain one")
	check(Feel.spark_of(&"sword_t1", fire, Element.Foe.HERETIC) == Feel.SPARK_FOE and Feel.spark_of(fire.id, null, Element.Foe.HERETIC) == Feel.SPARK_FOE,
		"not struck with what is in hand: the plain one")
	fire.durability = 0
	check(Feel.spark_of(fire.id, fire, Element.Foe.HERETIC) == Feel.SPARK_FOE, "broken: the plain one")


## Real arrows of an ice bow (18, 15% zeal: 21): the element and the zeal land on a deer, neither on a rare one.
func _check_arrows() -> void:
	for row: Array in [[&"deer", 26], [&"lamp_fox", 18]]:
		var kind: StringName = row[0]
		var a: Arena = TC.arena_for(TC.open_world())
		var p: Player = Player.new()
		p.setup(a.data, "archer", Vector2(200, 200))
		p.skills.add_zeal(15, 600, true)
		var c: CreatureSim = TC.held_still(a, kind, Vector2(240, 200))
		a.player_attack(p, &"bow", Combat.aim_code(Creatures.aim_point(c) - Combat.aim_origin(p.sim_position)), [p] as Array[Player], 255, 18, Element.ICE)
		for t: int in 30:
			a.step([p] as Array[Player])
		check_eq(c.hp_max() - c.hp, row[1], "an ice arrow on %s" % kind)
		p.free()


func _check_guard() -> void:
	var want: Dictionary[StringName, Array] = {&"": [0, 0, 0], Element.FIRE: [0, 0, 0], Element.ICE: [0, 0, Config.ELEMENT_ICE_SHOT_DEFENCE],
		Element.EARTH: [0, Config.ELEMENT_EARTH_BLOW_DEFENCE, 0]}
	for element: StringName in want:
		var inv: Inventory = Inventory.new()
		inv.wear(ItemStack.new(&"armor_t1" if element.is_empty() else Element.variant(&"armor_t1", element), 1, 0))
		for how: int in 3:
			check_eq(Element.guard(inv, how as Element.Hit), want[element][how], "%s armour, hit %d" % [element, how])
		check_eq(Element.glows(inv), element == Element.FIRE, "%s: the light" % element)
	check(Element.guard(Inventory.new(), Element.Hit.BLOW) == 0 and not Element.glows(null), "no armour: nothing")


func _check_texts() -> void:
	for id: StringName in ItemDB.ids():
		if Element.of(id).is_empty():
			continue
		check(NamesKo.item(id).ends_with(NamesKo.ELEMENTS[Element.of(id)]) and not NamesKo.item_does(id).contains("{") and not NamesKo.element_does(id).is_empty(),
			"%s: %s, %s" % [id, NamesKo.item(id), NamesKo.item_does(id)])
	var inv: Inventory = bag({SwordT1: 1, &"crystal_fire": 1})
	var card: InfoCard.Content = InfoCard.of_recipe(recipe(SwordT1, Element.FIRE), "paladin", inv, null)
	check(card != null and InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "the enchant's card fits beside the panel")


## A host's rules on a guest's requests: the circle put down (USE), an element on the sword and on the worn armour (CRAFT), what the owner is sent,
## and the circle picked up again (DEMOLISH).
func _check_session() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var m: NetMember = s.add_member(2, 7, "archer", Arena.spawn_feet(Vector2i(60, 52)), RigData.Dir.NORTH)
	m.gate = InputGate.new()
	var inv: Inventory = m.player.inventory
	inv.clear()
	inv.add(&"magic_circle", 1)
	inv.add(&"bow_t1", 1)
	inv.add(&"crystal_ice", 4)
	inv.wear(ItemStack.new(&"armor_t1", 1, 0, 50))
	_ask(host, m, NetProtocol.Op.USE, 0, Vector2i(60, 51))
	check_eq(world.data.footprints(WorldData.PLACEABLE_CIRCLE).size(), 1, "the host puts the guest's circle down (%s)" % m.ops_refused)
	_ask(host, m, NetProtocol.Op.CRAFT, Crafting.index_of(&"bow_t1_ice"))
	_ask(host, m, NetProtocol.Op.CRAFT, Crafting.index_of(&"armor_t1_ice"))
	check(inv.count_of(&"bow_t1_ice") == 1 and inv.armor.id == &"armor_t1_ice" and inv.armor.durability == 50 and inv.count_of(&"crystal_ice") == 0,
		"and the elements on (%s)" % m.ops_refused)
	var sent: NetProtocol.InventoryState = NetProtocol.decode_inventory(NetProtocol.encode_inventory(inv, 1))
	check(sent.ok and sent.stacks.any(func(st: ItemStack) -> bool: return st != null and st.id == &"bow_t1_ice") and sent.armor != null
		and sent.armor.id == &"armor_t1_ice" and sent.seen.has(&"bow_t1_ice"), "the owner's inventory message tells it")
	inv.add(&"bow_t2", 1)
	_ask(host, m, NetProtocol.Op.CRAFT, Crafting.index_of(&"bow_t2_ice_from_bow_t1"))
	check(inv.count_of(&"bow_t2_ice") == 1 and inv.count_of(&"bow_t1") == 1 and inv.count_of(&"bow_t1_ice") == 0, "the host moves the ice onto the guest's silver bow (%s)" % m.ops_refused)
	for st: ItemStack in inv.slots:
		if st != null and st.id == &"bow_t1":
			st.id = &"bow_t1_ice"
	_ask(host, m, NetProtocol.Op.CRAFT, Crafting.index_of(&"bow_t1_fire"))
	check_eq(inv.count_of(&"bow_t1_ice"), 1, "refused without the crystals")
	_ask(host, m, NetProtocol.Op.DEMOLISH, 0, Vector2i(60, 51))
	check(world.data.footprints(WorldData.PLACEABLE_CIRCLE).is_empty() and inv.count_of(&"magic_circle") == 1, "picked up again (%s)" % m.ops_refused)


var _seq: int = 0


func _ask(host: SessionHost, m: NetMember, op: NetProtocol.Op, n: int, cell: Vector2i = Vector2i.ZERO) -> void:
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	_seq += 1
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(_seq, Vector2i.ZERO)
	f.op = op
	f.map = Config.MAP_SURFACE
	f.cell = cell
	if op == NetProtocol.Op.CRAFT:
		f.recipe = n
	else:
		f.slot = n
	m.player.begin_tick()
	host.run_frame(m, f)


## A broken piece takes no element (nothing would work on it); a whole one beside it does. What the bag's change sounds like.
func _check_broken() -> void:
	var inv: Inventory = bag({SwordT1: 1, &"crystal_fire": 4})
	var r: Crafting.Recipe = recipe(SwordT1, Element.FIRE)
	inv.stack_at(0).durability = 0
	inv.select(0)
	check_eq(Crafting.refusal(r, "miner", inv), Crafting.WHY_BROKEN_PIECE, "a broken sword in hand: refused")
	check(not Crafting.craft(r, "miner", inv).ok() and inv.count_of(&"crystal_fire") == 4, "the crystals stay")
	inv.add(Element.variant(SwordT1, Element.ICE), 1)
	check(Crafting.craft(r, "miner", inv).ok() and inv.stack_at(0).id == SwordT1 and inv.count_of(&"sword_t1_fire") == 1, "the whole one is taken instead")
	var has: Inventory = bag({&"sword_t1_fire": 1, &"crystal_fire": 8})
	check_eq(Crafting.refusal(r, "miner", has), Crafting.WHY_HAS_ELEMENT, "the row that stays after it: the sword has it already")
	check(not NamesKo.refusal(Crafting.WHY_HAS_ELEMENT).is_empty(), "with words")
	var fire: Dictionary[StringName, int] = {&"sword_t1_fire": 1, &"crystal_ice": 2}
	# Another's fire sword, never a plain one: broken and mended he may put the fire back on.
	var taken: Inventory = bag({&"sword_t1_fire": 1, &"crystal_fire": 4})
	taken.stack_at(0).id = Element.plain(taken.stack_at(0).id)
	check(not taken.has_seen(SwordT1) and Crafting.unlocked(r, taken), "it was his with this element: the row is there")
	check(Crafting.craft(r, "miner", taken).ok(), "and made")
	check_eq(Sfx.bag_event(fire, {SwordT1: 1, &"crystal_ice": 2}, &""), &"", "an element gone with the break: nothing was picked up")
	check_eq(Sfx.bag_event(fire, {&"sword_t1_ice": 1}, Crafting.CIRCLE), Sfx.CRAFT_EVENTS[Crafting.CIRCLE], "an enchant is heard as one")


## Both files keep it: a character's elements with their wear, a world's circle.
func _check_saved() -> void:
	var inv: Inventory = bag({&"sword_t1_fire": 1})
	inv.stack_at(0).durability = 11
	inv.armor = ItemStack.new(&"armor_t2_ice", 1, 0, 7)
	var read: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(CharacterSave.from_inventory("e", "miner", inv)))
	if check(read.ok(), "the character file opens"):
		var back: Inventory = Inventory.new()
		read.character.to_inventory(back)
		check(back.stack_at(0).id == &"sword_t1_fire" and back.stack_at(0).durability == 11, "the sword's fire and wear")
		check(back.armor.id == &"armor_t2_ice" and back.armor.durability == 7, "the armour's ice and wear")
	var d: WorldData = _room()
	d.map_id = Config.MAP_DUNGEON
	EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(4, 5), WorldData.PLACEABLE_CIRCLE))
	var saved: WorldSave.Saved = WorldSave.Saved.new()
	saved.world_seed = d.world_seed
	check_eq(WorldSave._read_map(WorldSave._map_bytes(d, Rect2i()), Config.MAP_DUNGEON, saved, WorldSave.FORMAT_VERSION), "", "the world file's map opens")
	check_eq(saved.maps[Config.MAP_DUNGEON].get_value(WorldData.Layer.PLACEABLE, Vector2i(4, 5)), WorldData.PLACEABLE_CIRCLE, "with its circle")


## main.tscn alone: the circle is made and put down, its panel opens on it, a click enchants; a blow of the sword then lands harder on a heretic,
## a skill's does not; the crossbow's bolt on an ice armour.
func _check_main() -> void:
	var main: Main = add_node((load("res://scenes/main.tscn") as PackedScene).instantiate()) as Main
	await await_frames(2)
	main.arenas[Config.MAP_SURFACE].spawning = false
	var at: Vector2i = main.world.data.altar_rect.position + Vector2i(1, 5)
	var p: Player = PM.place(main, "paladin", at)
	p.inventory.clear()
	p.inventory.add(&"magic_circle", 1)
	p.inventory.add(SwordT1, 1)
	p.inventory.add(&"crystal_fire", 2)
	p.inventory.select(0)
	var put: WorldItems.Outcome = WorldItems.place(main.world.data, p.sim_position, p.inventory, 0, at + Vector2i(0, 1), [p.sim_position] as Array[Vector2])
	check(put.ok(), "the circle is put down like a station (%s)" % put.why)
	for e: EditLog.WorldEdit in put.edits:
		main.world.apply_edit(e)
	check_eq(main.world.data.footprints(WorldData.PLACEABLE_CIRCLE).size(), 1, "three tiles of it")
	await await_frames(1)
	check_eq(main.world.fixtures.verify()["mismatches"], 0, "and drawn")
	var station: Crafting.StationAt = Crafting.station_near(main.world.data, p.sim_position)
	if check(station != null and station.kind == Crafting.CIRCLE, "in reach"):
		main.open_crafting(station)
		check(main.hud.crafting.recipes.size() == 2 and main.hud.crafting.recipes[0].enchants(), "its rows: the sword and fire, then the dust")
		main.hud.crafting.craft_requested.emit(0)
		check_eq(p.inventory.count_of(&"sword_t1_fire"), 1, "made")
		check(main.hud.crafting.recipes.size() >= 1, "the row stays, dimmed")
		main.close_crafting()
		# Fire to ice, and the mouse pressed again where it is: the same row, not fire's (which can be put on again now).
		p.inventory.add(&"crystal_ice", 2)
		p.inventory.add(&"crystal_fire", 2)
		main.open_crafting(station)
		var press: Vector2 = Rect2(main.hud.crafting.row_rect(0)).get_center()
		main.hud.crafting.click_at(press)
		check_eq(p.inventory.count_of(&"sword_t1_ice"), 1, "the sword is ice now")
		main.hud.crafting.click_at(press)
		main.hud.crafting.refresh()
		main.hud.crafting.click_at(press)
		check(p.inventory.count_of(&"sword_t1_ice") == 1 and p.inventory.count_of(&"crystal_fire") == 2, "pressed twice more: still ice, no fire spent")
		var fire: int = main.hud.crafting.recipes.find(Crafting.recipe(&"sword_t1_fire"))
		main.hud.crafting.click_at(Rect2(main.hud.crafting.row_rect(fire)).get_center())
		check_eq(p.inventory.count_of(&"sword_t1_fire"), 1, "fire's row is below: fire again")
		main.close_crafting()
		_check_worn_first(main, station)
		_check_move_shown(main, station)
		_check_card_of_keys(main, station)
	var slot: int = 0
	while slot < p.inventory.size() and (p.inventory.stack_at(slot) == null or p.inventory.stack_at(slot).id != &"sword_t1_fire"):
		slot += 1
	var arena: Arena = main.arenas[Config.MAP_SURFACE]
	var foe: HereticSim = arena.spawn_heretic(p.sim_position + Vector2(14, 0))
	p.gear_on = true
	p.inventory.select(slot)
	p.action_slot = slot
	p.action_aim = 0
	var hp: int = foe.hp
	main._attack(p, &"sword_t1_fire")
	var plain: int = Gear.attack_damage(ItemStack.new(SwordT1, 1, 0), Combat.attack_for(SwordT1).damage)
	check_eq(hp - foe.hp, Element.blow(plain, Element.FIRE, Element.Foe.HERETIC), "the blow with fire on it")
	check_eq(Skills.weapon_damage(p, 20), Gear.attack_damage(ItemStack.new(SwordT1, 1, 0), 20), "a skill's is the plain sword's")
	# A bolt and an ice armour.
	p.inventory.wear(ItemStack.new(&"armor_t1_ice", 1, 0))
	p.vitals.invuln_ticks = 0
	var before: int = p.vitals.hp
	p.take_hit(16, true, false, Element.Hit.SHOT)
	var guarded: int = Config.ARMOR_T1_DEFENCE + Config.ELEMENT_ICE_SHOT_DEFENCE + Collection.defence_bonus(p.data)
	check(guarded < 8, "less than half of it, so the ice shows")
	check_eq(before - p.vitals.hp, 16 - guarded, "a bolt on ice")
	main.get_parent().remove_child(main)
	main.free()
