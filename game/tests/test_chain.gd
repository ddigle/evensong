extends "res://tests/base_test.gd"
## docs/design/gear.md 발굴 "광석을 들고 바로": what a recipe is short of and can be made at its own station, or at another one beside it (Crafting.Beside), is made
## first, in the same go (Crafting.Chain).

const SWORD: StringName = &"sword_t1"


func run() -> Array[String]:
	_check_as_by_hand()
	_check_all_or_nothing()
	_check_whose()
	_check_beside()
	_check_left_over()
	_check_told()
	_check_cards()
	_check_view()
	await _check_main()
	return failures


## The other stations than the one `r` is made at, all of them beside it.
static func beside(r: Crafting.Recipe) -> Array[WorldData.Chest]:
	var out: Array[WorldData.Chest] = []
	for kind: StringName in Crafting.STATION_ORDER:
		if kind != r.station:
			out.append(Crafting.Beside.of(kind))
	return out


## A bag that has seen everything, with all that `r` takes; what can be made at its station (Crafting.made_here) of its raw stuff alone, but `had` of it, and
## `spare` more of that. `about`: with these beside it.
static func bag_for(r: Crafting.Recipe, had: int = 0, spare: int = 0, about: Array[WorldData.Chest] = []) -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in ItemDB.ids():
		inv.note_seen(id)
	if r.is_repair():
		inv.slots[inv.slots.find(null)] = ItemStack.new(r.repair, 1, 0, 1)
	for i: Crafting.Ingredient in r.inputs:
		var by: Crafting.Recipe = Crafting.made_here(r, i, about)
		if by == null:
			inv.add(i.item, i.count, maxi(i.grade, 0))
			continue
		if had > 0:
			inv.add(i.item, mini(had, i.count))
		var raw: int = Crafting.times_first(by, i, inv, []) * by.inputs[0].count + spare
		if raw > 0:
			inv.add(by.inputs[0].item, raw)
	return inv


static func counts(inv: Inventory) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for s: ItemStack in Gear.all_of(inv):
		if s != null:
			out[s.id] = out.get(s.id, 0) + s.count
	return out


static func text_of(inv: Inventory) -> String:
	return str(inv.slots.map(func(s: ItemStack) -> String: return "%s %d %d" % [s.id, s.count, s.durability] if s != null else "-"))


## Every recipe, every class: as when each step is made by hand, one after the other.
func _check_as_by_hand() -> void:
	var alone: Dictionary[StringName, bool] = _chained_as_by_hand(false)
	check(alone.has(SWORD) and alone.has(&"door") and alone.has(&"repair_sword_t2") and not alone.has(&"torch") and alone.size() > 25, "setup: %d of them" % alone.size())
	var all: Dictionary[StringName, bool] = _chained_as_by_hand(true)
	check(all.has(&"torch") and all.size() > alone.size() and alone.keys().all(func(id: StringName) -> bool: return all.has(id)), "setup: %d with the others beside it" % all.size())
	for r: Crafting.Recipe in Crafting.recipes():
		var raws: Array[StringName] = []
		for i: Crafting.Ingredient in r.inputs:
			var by: Crafting.Recipe = Crafting.made_here(r, i, beside(r))
			for id: StringName in by.inputs[0].items() if by != null else i.items():
				check(not raws.has(id), "%s takes %s once: the counts hold" % [r.id, id])
				raws.append(id)


func _chained_as_by_hand(near: bool) -> Dictionary[StringName, bool]:
	var chained: Dictionary[StringName, bool] = {}
	for class_id: String in Config.CLASSES:
		for r: Crafting.Recipe in Crafting.recipes():
			var about: Array[WorldData.Chest] = []
			if near:
				about = beside(r)
			for had: int in [0, 1]:
				var inv: Inventory = bag_for(r, had, 1, about)
				var steps: Array[Crafting.Recipe] = Crafting.steps(r, class_id, inv, WorldProgress.new(), null, about)
				var what: String = "%s, %s, %d there%s" % [class_id, r.id, had, ", all beside it" if near else ""]
				check_eq(Crafting.enough(r, inv, about), Crafting.short_of(r, inv, about).is_empty() or not steps.is_empty() or not r.allows(class_id), "%s: the counts alone say the same" % what)
				if steps.is_empty():
					continue
				chained[r.id] = true
				var hand: Inventory = Crafting.copy_of(inv)
				for by: Crafting.Recipe in steps:
					check((near or by.station == r.station) and Crafting.craft(by, class_id, hand).ok(), "%s: %s by hand" % [what, by.id])
				check(Crafting.craft(r, class_id, hand).ok(), "%s: then it" % what)
				var o: Crafting.Outcome = Crafting.craft(r, class_id, inv, null, null, about)
				check(o.ok() and o.stored == 0 and o.item == (r.output if not r.is_repair() else r.repair) and o.steps.size() == steps.size(), "%s: in one go (%s)" % [what, o.why])
				check_eq(counts(inv), counts(hand), "%s: the same is left" % what)
				if Crafting.makes_many(r):
					check(not Crafting.goes_on(r, class_id, inv, WorldProgress.new(), null, about, false), "%s: Shift goes no further" % what)
				if Hammer.heats(r):
					check(o.piece != null and o.piece.durability == o.piece.max_durability(), "%s: the piece itself is hot" % what)
	return chained


## Which of them count as beside one: as near as a chest it takes from, and no wall between.
func _check_beside() -> void:
	var d: WorldData = WorldData.new(Vector2i(40, 40))
	d.map_id = Config.MAP_DUNGEON
	var anvil: Rect2i = Rect2i(Vector2i(20, 20), Config.ANVIL_FOOTPRINT)
	d.put_placeable(anvil, WorldData.PLACEABLE_ANVIL)
	var at: Crafting.StationAt = Crafting.station_of_kind_near(d, Arena.spawn_feet(anvil.position + Vector2i(0, 1)), Crafting.ANVIL)
	var saw: Crafting.Beside = Crafting.Beside.of(Crafting.WORKBENCH)
	if not check(at != null and Crafting.chests_near(d, at).is_empty(), "setup: an anvil alone"):
		return
	var far: int = Config.CRAFT_CHEST_TILES
	for gap: int in [far + 1, far, 1]:
		var bench: Rect2i = Rect2i(Vector2i(anvil.end.x - 1 + gap, 20), Config.WORKBENCH_FOOTPRINT)
		d.put_placeable(bench, WorldData.PLACEABLE_WORKBENCH)
		var there: Array[WorldData.Chest] = Crafting.chests_near(d, at)
		check(there.size() == int(gap <= far) and there.has(saw) == (gap <= far), "a workbench %d tiles off (%d)" % [gap, there.size()])
		if gap == far:
			for y: int in range(14, 28):
				d.set_value(WorldData.Layer.WALL, Vector2i(anvil.end.x + 1, y), Walls.pack(Walls.KIND_STONE, 0))
			check(Crafting.chests_near(d, at).is_empty(), "behind a wall")
			for y: int in range(14, 28):
				d.set_value(WorldData.Layer.WALL, Vector2i(anvil.end.x + 1, y), 0)
			check(Crafting.chests_near(d, at) == there, "the wall gone, and the list is the same one")
		d.put_placeable(bench, WorldData.PLACEABLE_NONE)
	d.put_placeable(Rect2i(Vector2i(20, 23), Config.WORKBENCH_FOOTPRINT), WorldData.PLACEABLE_WORKBENCH)
	d.put_placeable(Rect2i(Vector2i(16, 20), Config.WORKBENCH_FOOTPRINT), WorldData.PLACEABLE_WORKBENCH)
	var box: Vector2i = Vector2i(20, 17)
	d.put_placeable(Rect2i(box, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	var chest: WorldData.Chest = d.chest_at(box)
	check(Crafting.chests_near(d, at) == [chest, saw] and Crafting.chests_about(d, anvil) == [chest], "two of a kind are one, behind the chest; nothing is put away into it")
	check(Crafting.chests_near(d, Crafting.hand_station(d.map_id)).is_empty(), "by hand: none")


## The plank for the sword, of a log: what is left of the two goes into the bag, and where it has no slot there, nothing is made.
func _check_left_over() -> void:
	var sword: Crafting.Recipe = Crafting.recipe(SWORD)
	var near: Array[WorldData.Chest] = beside(sword)
	var none: Inventory = bag_for(sword, 0, 1, near)
	check(Crafting.refusal(sword, "paladin", none) == Crafting.WHY_MISSING and Crafting.refusal(sword, "paladin", none, null, null, near).is_empty(), "a log is no plank where no workbench stands")
	for logs: int in [1, 2]:  # the last log leaves its slot, one of two does not; the bars leave one each time
		var inv: Inventory = Inventory.new()
		for id: StringName in ItemDB.ids():
			inv.note_seen(id)
		inv.add(&"ingot_iron", 2)
		inv.add(&"log", logs)
		for k: int in inv.size():
			if inv.slots[k] == null:
				inv.slots[k] = ItemStack.new(&"axe", 1, 0)
		var was: String = text_of(inv)
		var o: Crafting.Outcome = Crafting.craft(sword, "paladin", inv, null, null, near)
		if logs == 1:
			check(o.ok() and inv.count_of(SWORD) == 1 and inv.count_of(&"planks") == 1 and inv.count_of(&"log") == 0 and inv.free_slots() == 0, "the sword in the one slot, the plank in the other (%s)" % o.why)
			continue
		check(o.why == Crafting.WHY_NO_ROOM and text_of(inv) == was, "no slot for the plank that is left: nothing spent (%s)" % o.why)
		check(Crafting.steps(sword, "paladin", inv, null, null, near).is_empty(), "nor offered")
		inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"axe")] = null
		check(Crafting.craft(sword, "paladin", inv, null, null, near).ok() and inv.count_of(&"planks") == 1 and inv.count_of(&"log") == 1, "one slot more: made, and the plank is there")
	# Where the bag has some planks, those left over lie with them: no slot is wanted.
	var bow: Crafting.Recipe = Crafting.recipe(&"bow_t1")
	var some: Inventory = bag_for(bow, 0, 0, near)
	some.add(&"planks", 2)
	some.remove(some.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"log"), 1)
	check(some.count_of(&"log") == 1 and bow.inputs.any(func(i: Crafting.Ingredient) -> bool: return i.item == &"planks" and i.count == 3), "setup: two planks of the three, and a log")
	check(Crafting.craft(bow, "archer", some, null, null, near).ok() and some.count_of(&"planks") == 1 and some.count_of(&"log") == 0, "the planks there are go first")
	# The card: what goes, for how much, where, and what is left.
	var inv2: Inventory = bag_for(sword, 0, 3, near)
	var card: InfoCard.Content = InfoCard.of_recipe(sword, "paladin", inv2, null, null, null, near)
	for says: String in ["철광석 2→철 주괴 2", "통나무 1→널빤지 2 (작업대)", "남는 것: 철광석 3 · 통나무 3"]:
		check(card.says(says), "the card: %s (%s)" % [says, card.blocks])
	var short: InfoCard.Content = InfoCard.of_recipe(sword, "paladin", inv2, null)
	check(not short.says("통나무 1→널빤지 2 (작업대)") and short.says(NamesKo.refusal(Crafting.WHY_MISSING, "recipe")), "no workbench beside it: short of planks, as before")


## Home from below with a full bag and ore for bars: what gives nothing new, a repair and a talent, needs no slot, whoever holds the ore.
func _check_mends_full() -> void:
	for row: Array in [[&"repair_hat_t2", &"hat_t2", &"ore_silver"], [&"repair_sword_t1", SWORD, &"ore_iron"]] as Array[Array]:
		var id: StringName = row[0]
		var piece: StringName = row[1]
		var ore: StringName = row[2]
		for by_chest: bool in [false, true] as Array[bool]:
			var r: Crafting.Recipe = Crafting.recipe(id)
			var inv: Inventory = Inventory.new()
			inv.add(piece, 1)
			inv.slots[0].durability = 7
			inv.seen[ore] = true
			var chest: WorldData.Chest = WorldData.Chest.new()
			if by_chest:
				chest.slots[0] = ItemStack.new(ore, 9, 0)
			else:
				inv.add(ore, 9)
			for i: int in inv.size():
				if inv.slots[i] == null:
					inv.slots[i] = ItemStack.new(&"axe", 1, 0)
			var need: int = r.inputs[0].count
			check(inv.free_slots() == 0 and Crafting.recipe(r.inputs[0].item) != null, "setup: %s, full" % r.id)
			check_eq(Crafting.steps(r, "paladin", inv, null, null, [chest]).size(), need, "%s: the card shows what is made first" % r.id)
			var o: Crafting.Outcome = Crafting.craft(r, "paladin", inv, null, null, [chest])
			check(o.ok() and inv.slots[0].durability == inv.slots[0].max_durability(), "%s, ore in the chest %s: mended (%s)" % [r.id, by_chest, o.why])
			check_eq([inv.count_of(ore) + (chest.slots[0].count if by_chest else 0), inv.count_of(r.inputs[0].item), inv.count_of(&"axe"), o.stored], [9 - need, 0, inv.size() - (1 if by_chest else 2), need if by_chest else 0],
				"%s: so much ore went, no bar lies about, and what came of the chest is counted once" % r.id)


func _check_all_or_nothing() -> void:
	var sword: Crafting.Recipe = Crafting.recipe(SWORD)
	# One ore short, or no planks: missing, and the ore stays.
	for id: StringName in [&"ore_iron", &"planks"] as Array[StringName]:
		var inv: Inventory = bag_for(sword)
		inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == id), 1)
		var was: String = text_of(inv)
		check(Crafting.craft(sword, "paladin", inv).why == Crafting.WHY_MISSING and text_of(inv) == was and Crafting.steps(sword, "paladin", inv).is_empty(), "short of %s: nothing spent" % id)
	# A full bag, which the planks leave a slot of: the bars lie in none on their way, and the sword goes there.
	var full: Inventory = bag_for(sword, 0, 3)
	for i: int in full.size():
		if full.slots[i] == null:
			full.slots[i] = ItemStack.new(&"axe", 1, 0)
	full.slots[full.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"planks")].count = 1
	var ore: int = full.count_of(&"ore_iron")
	full.seen.erase(&"ingot_iron")
	check(ore > 2 and full.free_slots() == 0 and Crafting.craft(sword, "paladin", full).ok(), "a full bag: made all the same")
	check_eq([full.count_of(SWORD), full.count_of(&"ore_iron"), full.count_of(&"ingot_iron"), full.has_seen(&"ingot_iron"), full.gained.has(&"ingot_iron")], [1, ore - 2, 0, true, true],
		"and no bar left of it, though he has had one now")
	# One plank more, and no slot goes free for it: refused, nothing spent.
	full.slots[full.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == SWORD)] = ItemStack.new(&"planks", 2, 0)
	var held: String = text_of(full)
	check(Crafting.craft(sword, "paladin", full).why == Crafting.WHY_NO_ROOM and text_of(full) == held, "no slot for the sword itself: nothing spent, and that is why")
	_check_mends_full()
	# One slot free: four planks go into it, the door takes three, and has no slot itself.
	var by_planks: Crafting.Recipe = Crafting.recipe(&"door")
	var tight: Inventory = bag_for(by_planks, 0, 3)
	tight.add(&"stone_a", 5)
	var free: int = tight.slots.find(null)
	for i: int in tight.size():
		if tight.slots[i] == null and i != free:
			tight.slots[i] = ItemStack.new(&"axe", 1, 0)
	var kept: String = text_of(tight)
	check(Crafting.enough(by_planks, tight) and Crafting.steps(by_planks, "paladin", tight).is_empty(), "setup: enough for a door, and no step of it offered")
	check(Crafting.craft(by_planks, "paladin", tight).why == Crafting.WHY_NO_ROOM and text_of(tight) == kept, "no room for what it is all for: no log cut")
	# Never held a bar: the ore told him of it (Crafting.knows).
	var new_here: Inventory = Inventory.new()
	new_here.add(&"ore_iron", 5)
	new_here.add(&"planks", 5)
	check_eq(Crafting.refusal(sword, "paladin", new_here), "", "a bar never held: made of the ore all the same")
	check(not Crafting.steps(sword, "paladin", new_here).is_empty(), "and melted first")
	# Bars from a friend, but never an ore in his hand: what is short is short, as before.
	var given: Inventory = bag_for(sword)
	given.seen.erase(&"ore_iron")
	check(Crafting.refusal(sword, "paladin", given) == Crafting.WHY_MISSING and not Crafting.enough(sword, given), "an ore never held: the bars are missing (%s)" % Crafting.refusal(sword, "paladin", given))
	# The chest beside the anvil gives the ore, the bag's first.
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"ore_iron", 9, 0)
	var chests: Array[WorldData.Chest] = [chest]
	var bag: Inventory = bag_for(sword)
	bag.remove(bag.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"ore_iron"), 1)
	var o: Crafting.Outcome = Crafting.craft(sword, "paladin", bag, null, null, chests)
	check(o.ok() and o.stored == 1 and chest.slots[0].count == 8 and bag.count_of(&"ore_iron") == 0 and bag.count_of(SWORD) == 1, "one of the bag's, one out of the chest (%d)" % o.stored)
	# Shift makes one: what has to be made first is not made five times over.
	var door: Crafting.Recipe = Crafting.recipe(&"door")
	var logs: Inventory = bag_for(door, 0, 20)
	logs.add(&"stone_a", 40)
	check_eq(Crafting.batch(door, "paladin", logs).times, 1, "a batch: once")
	logs.add(&"planks", 7)
	check(Crafting.batch(door, "paladin", logs).times == 2 and not Crafting.batch(door, "paladin", logs).spares, "with planks for two: two, the logs left alone")


## The recipe kept on the screen (Crafting.takes_from).
func _check_whose() -> void:
	var sword: Crafting.Recipe = Crafting.recipe(SWORD)
	var armor: Crafting.Recipe = Crafting.recipe(&"armor_t1")
	var bar: Crafting.Recipe = Crafting.recipe(&"ingot_iron")
	for row: Array in [[3, true], [4, false], [2, true]]:
		var iron: int = row[0]
		var inv: Inventory = bag_for(sword)
		inv.add(&"ore_iron", iron - 2)
		inv.add(&"ore_copper", 1)
		check_eq(Crafting.takes_from(sword, armor, "paladin", inv), row[1], "%d ore for a sword and an armour" % iron)
		check(not Crafting.takes_from(bar, armor, "paladin", inv) and not Crafting.takes_from(sword, sword, "paladin", inv) and not Crafting.takes_from(sword, null, "paladin", inv), "nor its own bar, itself, or none")
	var none: Inventory = bag_for(sword)
	check(Crafting.lacks(Crafting.recipe(&"hat_t2"), none) > 0 and not Crafting.takes_from(sword, Crafting.recipe(&"hat_t2"), "paladin", none), "one short of silver loses nothing by the iron")


## Ore enough and no planks: the planks alone are what he is sent for, by the card, the row and the line of the one kept.
func _check_told() -> void:
	var sword: Crafting.Recipe = Crafting.recipe(SWORD)
	var bars: Crafting.Ingredient = sword.inputs[0]
	var planks: Crafting.Ingredient = sword.inputs[1]
	var inv: Inventory = bag_for(sword)
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"planks"), 1)
	var whence: Whence = Whence.new()
	whence.class_id = "paladin"
	for ore: int in [2, 1]:
		var up: Array[Crafting.Ingredient] = [bars, planks]
		if ore == 2:
			up.remove_at(0)
		check_eq(Crafting.held_up_by(sword, inv), up, "%d ore, no planks" % ore)
		check_eq(CraftingPanel.short_of(sword, "paladin", inv), up, "%d ore: marked in the row" % ore)
		var first: StringName = whence.needed(sword, inv).item
		check(first == (&"ore_iron" if ore == 1 else &"log"), "%d ore: sent for %s" % [ore, first])
		var line: String = NamesKo.pin_short(sword, inv)
		check(line.contains(NamesKo.ingredient(planks)) and line.contains(NamesKo.ingredient(bars)) == (ore == 1), "%d ore: kept: %s" % [ore, line])
		var red: Array[String] = []
		for block: Array in InfoCard.of_recipe(sword, "paladin", inv, null).blocks:
			for seg: Array in block:
				if seg[1] == InfoCard.BAD and str(seg[0]).contains("/"):
					red.append(str(seg[0]))
		check_eq(red.size(), up.size(), "%d ore: in rust on the card: %s" % [ore, red])
		inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"ore_iron"), 1)


func _check_cards() -> void:
	var said: int = 0
	# Its stuff in the bag, plenty of it (the line wraps), out of the chest, and the same with the controller (the batch's sums).
	for way: Array in [[false, 0, false], [false, 12, false], [true, 0, false], [true, 12, false], [false, 0, true], [true, 12, true]]:
		var boxed: bool = way[0]
		var spare: int = way[1]
		var pad: bool = way[2]
		said += _check_cards_of(boxed, spare, pad, false)
		if boxed:  # the other stations beside it too: the longest cards
			said += _check_cards_of(boxed, spare, pad, true)
	for r: Crafting.Recipe in Crafting.recipes():
		check(UiText.width(InfoCard.pin_takes(r)) <= InfoCard.row_width(), "%s kept: one row" % r.id)
	check(said > 50, "setup: said of the kept one %d times" % said)
	check_eq(NamesKo.chain(Crafting.recipe(&"ingot_iron"), 2), "철광석 2→철 주괴 2", "in words")
	var wide: int = InfoCard.row_width()
	var words: Array[String] = []
	for n: int in [3, 99, 199]:
		var two: Dictionary[StringName, int] = {&"ore_iron": n, &"ore_copper": 1 if n == 3 else n}
		words.append(NamesKo.chain_left(two, wide))
		check(UiText.width(words[-1]) <= wide, "%s: on one row (%d of %d)" % [words[-1], UiText.width(words[-1]), wide])
	check_eq(words, ["쓰고 남는 광석: 철 3 · 구리 1", "남는 광석: 철 99 · 구리 99", "남는 광석: 철 199 · 구리 199"], "of two ores")
	for id: StringName in [&"ore_iron", &"ore_copper", &"ore_silver", &"log"] as Array[StringName]:
		var one: Dictionary[StringName, int] = {id: 199}
		check_eq(NamesKo.chain_left(one, wide), "쓰고 남는 %s 199" % NamesKo.item(id), "of one")
		check(UiText.width(NamesKo.chain_left(one, wide)) <= wide, "%s: on one row" % id)
	check(UiText.width(NamesKo.HAMMER_AFTER_MADE) <= wide, "the blow's word: on one row")
	var sword: Crafting.Recipe = Crafting.recipe(SWORD)
	var panel: CraftingPanel = CraftingPanel.new()
	panel.class_id = "paladin"
	panel.progress = WorldProgress.new()
	panel.inventory = bag_for(sword, 2)
	panel.inventory.add(&"ore_iron", 5)
	check_eq(panel.raw_of(sword, sword.inputs[0]), &"", "bars enough: none of the ore")
	panel.inventory = bag_for(sword)
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"ingot_iron", 1, 0)
	panel.chests = [chest] as Array[WorldData.Chest]
	check_eq(panel.raw_of(sword, sword.inputs[0]), &"ore_iron", "one bar in the chest beside it: the other of the ore")
	chest.slots[0].count = 2
	check_eq(panel.raw_of(sword, sword.inputs[0]), &"", "two there: none of the ore")
	panel.chests.clear()
	panel.inventory = bag_for(sword)
	panel.inventory.remove(panel.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"planks"), 1)
	check_eq(panel.raw_of(sword, sword.inputs[0]), &"", "the row is dim, short of planks: nothing is made first")
	tree.root.add_child(panel)  # where a row is hangs on the view
	_check_slots(panel, sword)
	panel.free()


## What the slots of a row show is what goes as it is pressed: the ore in the bar's place, or behind the bars there are where the row has room for both.
func _check_slots(panel: CraftingPanel, sword: Crafting.Recipe) -> void:
	var bench: Crafting.Recipe = Crafting.recipe(&"relic_bench")
	panel.recipes = [sword, bench, Crafting.recipes()[Crafting.recipes().find_custom(func(r: Crafting.Recipe) -> bool: return r.repair == SWORD)]] as Array[Crafting.Recipe]
	panel.inventory = bag_for(sword)
	panel.inventory.add(&"ore_iron", 5)
	check_eq(_slots(panel, 0), [[&"ore_iron", 2], [&"planks", 1]], "no bar: the ore that goes")
	check_eq(panel.slot_of(0, 1), panel.input_slot(0, 1), "the planks behind it")
	panel.inventory.add(&"ingot_iron", 1)
	check_eq(_slots(panel, 0), [[&"ingot_iron", 1], [&"ore_iron", 1], [&"planks", 1]], "one bar: it, and one of the ore")
	check_eq(panel.slot_of(0, 1), panel.input_slot(0, 2), "the planks behind both")
	panel.inventory.add(&"ingot_iron", 1)
	check_eq(_slots(panel, 0), [[&"ingot_iron", 2], [&"planks", 1]], "bars enough")
	panel.inventory = bag_for(bench)
	for id: StringName in [&"ore_iron", &"ore_copper", &"ingot_copper"] as Array[StringName]:
		panel.inventory.add(id, 1)
	check_eq(_slots(panel, 1), [[&"planks", 4], [&"ingot_copper", 2], [&"ore_iron", 1]], "three inputs: no room for both")
	var most: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		if r.is_repair() or r.inputs.is_empty() or r.station != Crafting.ANVIL and r.station != Crafting.WORKBENCH:
			continue
		panel.recipes = [r, bench] as Array[Crafting.Recipe]
		for had: int in 3:
			panel.inventory = bag_for(r, had, 3)
			most = maxi(most, _slots(panel, 0).size())
			check(_slots(panel, 0).size() <= panel.inputs_max(), "%s with %d there: clear of the arrow" % [r.id, had])
	check_eq(most, 3, "some of them show both")


## What row `i` shows: [item, count] a slot.
func _slots(panel: CraftingPanel, i: int) -> Array:
	var r: Crafting.Recipe = panel.recipes[i]
	var free: int = panel.inputs_max() - CraftingPanel.inputs_shown(r)
	var out: Array = []
	for ing: Crafting.Ingredient in r.inputs:
		var parts: Array[Array] = panel.parts_of(r, ing, free, panel.raw_of(r, ing))
		free -= parts.size() - 1
		for part: Array in parts:
			out.append([part[0], part[1]])
	return out


## How many of them said that they take what the kept one needs.
func _check_cards_of(boxed: bool, spare: int, pad: bool, near: bool) -> int:
	var said: int = 0
	var was: bool = Pad.on
	Pad.on = pad
	for class_id: String in ["paladin", "archer"] as Array[String]:
		for r: Crafting.Recipe in Crafting.recipes():
			for had: int in [0, 1]:
				for pinned: StringName in [&"", &"armor_t1", &"armor_t2", &"storage_chest"] as Array[StringName]:
					var about: Array[WorldData.Chest] = []
					if near:
						about = beside(r)
					var inv: Inventory = bag_for(r, had, spare, about)
					var chests: Array[WorldData.Chest] = about.duplicate()
					if boxed:
						chests.push_front(WorldData.Chest.new())
						for i: Crafting.Ingredient in r.inputs:
							var from: Crafting.Recipe = Crafting.made_here(r, i, about)
							for k: int in inv.size():
								if from != null and inv.slots[k] != null and inv.slots[k].id == from.inputs[0].item:
									Storage.put_in(chests[0].slots, inv.slots[k], inv.slots[k].count)
									inv.slots[k] = null
					var steps: Array[Crafting.Recipe] = Crafting.steps(r, class_id, inv, WorldProgress.new(), null, chests)
					if steps.is_empty() or r.id == pinned:
						continue
					var panel: CraftingPanel = CraftingPanel.new()
					panel.station = Crafting.StationAt.new()
					panel.station.kind = r.station
					panel.class_id = class_id
					panel.inventory = inv
					panel.chests = chests
					panel.progress = WorldProgress.new()
					panel.recipes = [r] as Array[Crafting.Recipe]
					panel.pinned = Crafting.recipe(pinned) if not pinned.is_empty() else null
					var card: InfoCard.Content = panel.card()
					var what: String = "%s, %s, %d there, %s kept, chest %s, %d over, pad %s, others beside it %s" % [class_id, r.id, had, pinned, boxed, spare, pad, near]
					check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: no taller than a card (%d: %s)" % [what, InfoCard.height_of(card, InfoCard.rows_of(card).size()), card.blocks])
					var left: Dictionary[StringName, int] = {}
					var from: int = 0
					for by: Crafting.Recipe in steps:
						var n: int = steps.count(by)
						var goes: String = NamesKo.chain(by, n, r.station)
						check(card.says(goes) or UiText.width(goes) > InfoCard.row_width() and card.says(NamesKo.chain(by, n)), "%s: what goes, and for how much (%s)" % [what, card.blocks])
						from += n * by.inputs[0].count if not left.has(by.inputs[0].item) else 0
						left[by.inputs[0].item] = Crafting.have_input(inv, by.inputs[0], chests) - n * by.inputs[0].count
					var rows: int = 2 if left.size() > 2 else 1  # of three kinds: no row holds it
					var full: bool = (r.forges or near and boxed and r.inputs.size() > 2) and InfoCard.height_of(card, InfoCard.rows_of(card).size()) + rows * UiText.LINE > InfoCard.BESIDE_MAX_H  # of three materials and a chest's share: no row left for it
					check(card.says(NamesKo.chain_left(left, InfoCard.row_width())) or full, "%s: what is left, and of what: %s (%s)" % [what, left, card.blocks])
					for i: Crafting.Ingredient in r.inputs:
						var by: Crafting.Recipe = Crafting.made_here(r, i, about)
						check_eq(panel.raw_of(r, i), by.inputs[0].item if steps.has(by) else &"", "%s: marked in the row, and nothing else (%s)" % [what, i.item])
					check_eq(card.says(NamesKo.CHAIN_STORED % from), boxed, "%s: how many of them come out of the chest" % what)
					var takes: bool = panel.pinned != null and Crafting.takes_from(r, panel.pinned, class_id, inv, panel.progress, null, chests)
					check_eq(panel.pinned != null and card.says(InfoCard.pin_takes(panel.pinned)), takes, "%s: that it is the kept one's" % what)
					said += int(takes)
					panel.free()
	Pad.on = was
	return said


## Two blows: what is made first at once, the thing itself after it.
func _check_view() -> void:
	var v: MadeView = MadeView.new()
	var struck: Array[int] = [0]
	v.struck.connect(func() -> void: struck[0] += 1)
	v.show_first(Crafting.ANVIL, &"ingot_iron", Vector2i(10, 10))
	v.show_made(Crafting.ANVIL, SWORD, Vector2i(40, 10), Vector2i(100, 100), 4, 0)
	var sword: MadeView.Flight = v.flights[1]
	check(v.flights.size() == 2 and v.flights[0].lands() >= 0.0 and sword.age < 0.0 and v.specks.size() == 2 * MadeView.SPECKS, "the bar's place is lit at once, the sword waits")
	check(v.specks.filter(func(s: MadeView.Speck) -> bool: return s.age < 0.0).size() == MadeView.SPECKS and v.waiting(4, ItemStack.new(SWORD, 1, 0)) == 0, "with its sparks, and its slot shows it not yet")
	var from: Vector2 = v.specks[-1].at
	v.step(MadeView.FIRST_MS - 10.0)
	check(struck[0] == 0 and v.specks[-1].at == from and sword.age < 0.0, "not yet")
	v.step(20.0)
	check(struck[0] == 1 and sword.age > 0.0, "then it sets out")
	for i: int in 40:
		v.step(50.0)
	check(struck[0] == 1 and v.flights.is_empty() and v.specks.is_empty() and not v.is_processing(), "struck once, and over")
	v.show_first(Crafting.ANVIL, &"ingot_iron", Vector2i(10, 10))
	v.clear()
	check(struck[0] == 2 and v.first_ms == 0.0, "the window closed on it: it is heard all the same")
	v.free()


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var inv: Inventory = main.player.inventory
	inv.clear()
	var stocked: Inventory = bag_for(Crafting.recipe(SWORD), 0, 6)
	stocked.add(&"planks", 4)
	inv.load_state(stocked.slots, 0)
	inv.seen = stocked.seen
	var stands: Vector2i = Aim.feet_cell(main.player.sim_position) + Vector2i(1, -1)
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, WorldData.PLACEABLE_ANVIL))
	main.open_crafting(Crafting.station_near(main.world.data, main.player.sim_position))
	var panel: CraftingPanel = main.hud.crafting
	if not check(main.crafting_open() and panel.station.kind == Crafting.ANVIL and main.player.class_id() == "paladin", "setup: at the anvil"):
		return
	var sword: Crafting.Recipe = Crafting.recipe(SWORD)
	main.hud.pin_row(panel.recipes.find(sword))
	check(main.hud.pinned == sword and main.hud.pin_needs().is_empty(), "kept: the ore is all it takes")
	await _hud_looks(main)
	main.set_physics_process(false)
	OS.delay_msec(SfxTable.gap_ms(&"craft_anvil") + 5)
	var clangs: int = Sfx._live.played.get(&"craft_anvil", 0)
	# Pressed three times, Shift with it: one sword, the rest are for its hammer.
	main.craft_row(panel.recipes.find(sword))
	check(main.hud.made.first_ms > 0.0, "the first blow")
	main.craft_many(panel.recipes.find(sword))
	main.craft_row(panel.recipes.find(sword))
	check(main._pieces(SWORD) == 1 and inv.count_of(&"ore_iron") == 6 and inv.count_of(&"ingot_iron") == 0, "one sword of two ore (%s)" % counts(inv))
	check(panel.hammer != null and panel.hammer.recipe == sword, "hot")
	var goes_on: int = main._up_soon.get(SWORD, 0)
	check(goes_on > main._ticks_run + Main.UP_AFTER_TICKS, "it goes to his hand as much later as it sets out")
	main.hud._watch_pin()
	check(main.hud.pinned == null, "made: kept no longer")
	# In a session the host made none of it: said, and only once it has had the time to.
	main.net.role = NetSession.Role.CLIENT
	for came: bool in [false, true]:
		main._chain_asked = sword
		main._chain_had = main._made_of(sword) - int(came)
		main._chain_waits = main._ticks_run + 1
		main._watch_chain()
		check(main._chain_asked == null if came else main._chain_asked == sword, "%s: waited for" % ("it came" if came else "nothing came"))
		main._ticks_run += 1
		main.hud._refused = ""
		main._watch_chain()
		check(main._chain_asked == null and main.hud._refused == ("" if came else NamesKo.CHAIN_NONE), "told: %s" % main.hud._refused)
	# A door onto the one he has is seen to have come, and the hammer's press waits for nothing.
	var door: Crafting.Recipe = Crafting.recipe(&"door")
	inv.add(&"door", 1)
	var doors: int = main._made_of(door)
	inv.add(&"door", 1)
	check_eq(main._made_of(door), doors + 1, "a second door counts")
	panel.hammer = Hammer.new(sword, ItemStack.new(SWORD, 1, 0))
	panel.hammer.ticks = Config.HAMMER_FROM_TICKS + 4
	main.craft_row(panel.recipes.find(sword))
	check(main._chain_asked == null, "a guest's blow: no chain asked for")
	main.net.role = NetSession.Role.OFFLINE
	main.set_physics_process(true)
	for i: int in 60:
		await main.get_tree().physics_frame
	check(main._pieces(SWORD) == 1 and main.hud.made.first_ms == 0.0, "and one it stays")
	check_eq(Sfx._live.played.get(&"craft_anvil", 0), clangs + 2, "the anvil rang twice")
	# The hammer's own press, ore enough for another in the bag: a blow, and nothing made first for it.
	var held: int = Gear.all_of(inv).find_custom(func(s: ItemStack) -> bool: return s != null and s.id == SWORD)
	panel.hammer = Hammer.new(sword, Gear.all_of(inv)[held])
	panel.hammer.ticks = Config.HAMMER_FROM_TICKS + 4
	var ore: int = inv.count_of(&"ore_iron")
	check(not Crafting.steps(sword, "paladin", inv).is_empty(), "setup: another could be made")
	main.craft_row(panel.recipes.find(sword))
	check(main.hud.made.first_ms == 0.0 and main._pieces(SWORD) == 1 and inv.count_of(&"ore_iron") == ore, "the hammer's press is a blow alone")
	main.close_crafting()
	await _check_by_the_saw(main, stands)


## A workbench put down beside the anvil, and a log for the bow's planks: the saw is heard first, then the anvil.
func _check_by_the_saw(main: Main, anvil: Vector2i) -> void:
	var inv: Inventory = main.player.inventory
	inv.clear()
	inv.add(&"ingot_iron", 2)
	inv.add(&"log", 1)
	for wood: bool in [false, true]:
		if wood:
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, anvil + Vector2i(0, -3), WorldData.PLACEABLE_WORKBENCH))
		main.open_crafting(Crafting.station_of_kind_near(main.world.data, main.player.sim_position, Crafting.ANVIL))
		var panel: CraftingPanel = main.hud.crafting
		var row: int = panel.recipes.find(Crafting.recipe(SWORD))
		await await_frames(2)
		var saws: int = Sfx._live.played.get(&"craft_wood", 0)
		main.set_physics_process(false)
		main.craft_row(row)
		check_eq([inv.count_of(SWORD), inv.count_of(&"planks"), inv.count_of(&"log")], [1, 1, 0] if wood else [0, 0, 1], "a workbench beside it %s" % wood)
		check_eq(Sfx._live.played.get(&"craft_wood", 0), saws + int(wood), "the saw %s" % wood)
		main.set_physics_process(true)
		main.close_crafting()


func _hud_looks(main: Main) -> void:
	await await_frames(2)
	main.hud._watch_pin()
