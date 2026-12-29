extends "res://tests/base_test.gd"
## The one more blow after a repair at the anvil (items/hammer.gd, Main.craft_row; docs/design/gear.md "망치질"): when it counts, what it gives, that
## no press of it makes or spends anything, and where the uses that do not wear stay (the bag, the maps, a death, a chest, a save; not a drop).

const PM := preload("res://tests/test_prayer_main.gd")
const Combats := preload("res://tests/test_combat.gd")
const REPAIR: StringName = &"repair_sword_t1"


func run() -> Array[String]:
	_check_moment()
	_check_wear()
	_check_card()
	_check_every_card()
	await _check_main()
	return failures


func _check_moment() -> void:
	check(Hammer.judge(0) == Hammer.Blow.NONE and Hammer.judge(Config.HAMMER_GRACE_TICKS - 1) == Hammer.Blow.NONE, "a double click is no blow")
	check(Hammer.judge(Config.HAMMER_GRACE_TICKS) == Hammer.Blow.EARLY and Hammer.judge(Config.HAMMER_FROM_TICKS - 1) == Hammer.Blow.EARLY, "early")
	check(Hammer.judge(Config.HAMMER_FROM_TICKS) == Hammer.Blow.HIT and Hammer.judge(Config.HAMMER_UNTIL_TICKS - 1) == Hammer.Blow.HIT, "the moment")
	check_eq(Hammer.judge(Config.HAMMER_UNTIL_TICKS), Hammer.Blow.LATE, "late")
	var hits: int = 0
	for t: int in range(Config.HAMMER_GRACE_TICKS, Config.HAMMER_TICKS):
		hits += int(Hammer.judge(t) == Hammer.Blow.HIT)
	check(hits * 3 >= Config.HAMMER_TICKS - Config.HAMMER_GRACE_TICKS, "a press at any time at all meets it one time in three or more (%d ticks)" % hits)
	var h: Hammer = Hammer.new(Crafting.recipe(REPAIR), ItemStack.new(&"sword_t1", 1, 0))
	var n: int = 1
	while h.step():
		n += 1
		check(h.glow() == 1.0 or Hammer.judge(h.ticks) != Hammer.Blow.HIT, "brightest all through the moment (%d)" % h.ticks)
	check_eq(n, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS, "left alone it cools, then rests as after a blow")
	check(h.blow == Hammer.Blow.LATE and h.strike() == Hammer.Blow.NONE, "it was late: a press then does nothing")


func _check_wear() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	var s: ItemStack = inv.stack_at(0)
	s.tempered = 2
	for left: int in [120, 120, 119]:
		Gear.wear_weapon(inv, 0, &"sword_t1")
		check_eq(s.durability, left, "two uses for nothing, then as ever")
	inv.armor = ItemStack.new(&"armor_t1", 1, 0)
	inv.armor.tempered = 1
	for left: int in [100, 99]:
		Gear.wear_armor(inv)
		check_eq(inv.armor.durability, left, "a hit on the armour the same")
	s.tempered = 3
	inv.select(0)
	inv.armor.durability = 0
	check_eq(Gear.wear_on_death(inv, Gear.in_use(inv, "paladin")), 1, "a death")
	check(s.durability == 119 - Gear.death_wear_points(&"sword_t1") and s.tempered == 3, "is no use of it: it wears")
	check_eq(s.copy().tempered, 3, "a copy is the same")
	# format-29: a chest's cell holds them (Storage.moved), and so does a save (the character file's "tempered").
	var chest: WorldData.Chest = WorldData.Chest.new()
	check(Storage.store(chest, inv, 0).ok(), "into a chest")
	check(chest.slots.any(func(c: ItemStack) -> bool: return c != null and c.tempered == 3), "the chest's piece has its uses")
	check(Storage.take(chest, inv, 0).ok(), "and back")
	var left: int = 119 - Gear.death_wear_points(&"sword_t1")
	check(inv.stack_at(0).durability == left and inv.stack_at(0).tempered == 3, "the durability came back, and the uses with it")
	var read: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(CharacterSave.from_inventory("a", "paladin", inv)))
	check(read.ok() and read.character.stacks[0].durability == left and read.character.stacks[0].tempered == 3, "a save read back: the same, its uses too (%s)" % read.error)


## Every piece of gear, with every element, for the five classes, beside what they may wear or fight with, uses that do not wear on it or not:
## its card in the bag, a chest, at the merchant's and in the armour's slot is no taller than there is room for, and says its uses on the row of
## its durability.
func _check_every_card() -> void:
	var data: WorldData = Combats.open_world(Vector2i(40, 20))
	var tallest: int = 0
	var cards: int = 0
	for class_id: String in ["paladin", "archer", "cleric", "miner", "herbalist"]:
		var who: Player = Player.new()
		who.setup(data, class_id, Vector2(160, 160))
		who.third_on = true
		for id: StringName in ItemDB.ids():
			var full: int = Gear.max_durability(id)
			if full <= 0:
				continue
			var line: String = "%s" % Gear.base(id)
			for beside: StringName in ([&"", &"hat_t1_earth", &"hat_t2_ice"] if Gear.part_of(id) == Gear.PART_HAT else [&"", &"armor_t1_earth", &"armor_t2_ice", &"armor_rare_fire"] if Gear.is_armor(id) else [&"", Gear.base(id), StringName(line + "_t1_earth"), StringName(line + "_t2_ice")]) as Array[StringName]:
				for uses: int in [0, 1, Config.HAMMER_KEEPS] as Array[int]:
					var s: ItemStack = ItemStack.new(id, 1, 0, full)
					s.tempered = uses
					var inv: Inventory = Inventory.new()
					if not String(beside).is_empty():
						var other: ItemStack = ItemStack.new(beside, 1, 0)
						if other.max_durability() > 0:
							other.durability = 43
						if Gear.is_armor(id):
							inv.wear(other)
						else:
							inv.slots[0] = other
					var bag: InfoCard.Content = InfoCard.of_gear(s, inv, who)
					bag.line(NamesKo.hint("swap"))
					if Gear.is_armor(id):
						bag.line(NamesKo.hint("wear"))
					var chest: InfoCard.Content = InfoCard.of_gear(s, inv, who)
					chest.line(NamesKo.hint("take"))
					var all: Array[InfoCard.Content] = [bag, chest, InfoCard.of_sale(s, inv, who)]
					if Gear.is_armor(id):
						all.append(InfoCard.of_armor(s, NamesKo.WEAR_FROM_BAG, inv))
					for c: InfoCard.Content in all:
						var h: int = InfoCard.height_of(c, InfoCard.rows_of(c).size())
						tallest = maxi(tallest, h)
						cards += 1
						check(h <= InfoCard.BAG_MAX_H, "%s (%s, beside %s, %d uses): %d px" % [id, class_id, beside, uses, h])
						check(uses == 0 or InfoCard.rows_of(c).any(func(row: Array) -> bool: return row.size() == 2 and str(row).contains("%d/%d" % [full, full]) and str(row).contains(NamesKo.tempered(uses))),
							"%s (%s, beside %s): its %d uses on the row of its durability" % [id, class_id, beside, uses])
		who.free()
	note("the tallest of %d cards of gear: %d px of %d" % [cards, tallest, InfoCard.BAG_MAX_H])


func _check_card() -> void:
	for id: StringName in Config.GEAR_DURABILITY:
		var s: ItemStack = ItemStack.new(id, 1, 0)
		check(not InfoCard.of_stack(s).says(NamesKo.tempered(10)), "%s: nothing said without" % id)
		s.tempered = 10
		var c: InfoCard.Content = InfoCard.of_stack(s)
		check(c.says(NamesKo.tempered(10)), "%s's card says it" % id)
		s.durability = 0  # a death's wear may break one with uses left
		check(not InfoCard.of_stack(s).says(NamesKo.tempered(10)), "%s broken: not that it does not wear" % id)
		check(UiText.width(NamesKo.hammered(id)) <= UiText.width(NamesKo.STEADY_ARMOR_NOTE), "%s's note is a short one" % id)
		var h: Hammer = Hammer.new(Crafting.recipe(StringName("repair_%s" % id)), s)
		var beside: InfoCard.Content = InfoCard.of_hammer(h)
		check(InfoCard.height_of(beside, InfoCard.rows_of(beside).size()) <= InfoCard.BESIDE_MAX_H, "%s: the card beside the panel fits" % id)


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)  # the ticks are counted here
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	p.gear_on = true
	main.arenas[Config.MAP_SURFACE].spawning = false
	var inv: Inventory = p.inventory
	inv.clear()
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	at.map = main.current_map
	at.rect = _anvil(main, p)
	# Two worn swords: the blows meant for the first never mend the second.
	inv.add(&"ingot_iron", 20)
	for left: int in [50, 60]:
		inv.add_stack(ItemStack.new(&"sword_t1", 1, 0, left))
	var first: ItemStack = inv.stack_at(1)
	var second: ItemStack = inv.stack_at(2)
	main.open_crafting(at)
	var panel: CraftingPanel = main.hud.crafting
	var row: int = panel.recipes.find(Crafting.recipe(REPAIR))
	if not check(row >= 0, "the anvil's repair row"):
		return
	for early: int in [0, Config.HAMMER_GRACE_TICKS - 1, Config.HAMMER_FROM_TICKS - 1, Config.HAMMER_UNTIL_TICKS, Config.HAMMER_TICKS - 1,
			Config.HAMMER_TICKS, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS - 1]:
		first.durability = 50
		var iron: int = inv.count_of(&"ingot_iron")
		var told: InfoCard.Content = panel.card()
		check(told.says(NamesKo.hammer_then()) and InfoCard.height_of(told, InfoCard.rows_of(told).size()) <= InfoCard.BESIDE_MAX_H,
			"the repair's own card tells of it before, and fits")
		main.craft_row(row)
		check(first.durability == 120 and panel.hammer != null and panel.hammer.piece == first, "the worse sword mended, its metal hot")
		check(panel.card().says(NamesKo.HAMMER_MENDED), "the card says it is mended whatever comes")
		var words: Array[String] = [NamesKo.HAMMER_NOW]
		words.append_array(NamesKo.HAMMER_ENDS.values())
		for word: String in words:
			check(panel.panel_rect().size.x - 2 * CraftingPanel.PAD - CraftingPanel.NAME_PAD_RIGHT - UiText.width(word)
				> Hud.SLOT + 3 + UiText.width(NamesKo.station(Crafting.ANVIL)) + Hud.GAP, "'%s' fits the anvil's narrowest header" % word)
		PM.step_main(main, early)
		main.hud.refused_now()
		main.craft_row(row)
		check(main.hud.refused_now().is_empty(), "a poor blow (%d) is no refusal" % early)
		check(first.tempered == 0 and second.durability == 60 and inv.count_of(&"ingot_iron") == iron - 2, "nor spends or mends anything")
		for i: int in Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS:
			PM.step_main(main, 1)
		check(panel.hammer == null and main.crafting_open(), "it cooled")
	first.durability = 50
	main.craft_row(row)
	PM.step_main(main, Config.HAMMER_FROM_TICKS)
	await await_frames(1)
	main.craft_row(row)
	check(first.tempered == Config.HAMMER_KEEPS and main.hud._note_texts.has(NamesKo.hammered(&"sword_t1")), "in time: it does not wear for a while, and the note says so")
	check_eq(panel.hammer.blow, Hammer.Blow.HIT, "the panel shows it")
	PM.step_main(main, 5)
	main.craft_row(row)
	check(second.durability == 60, "a press too many right after: the second sword waits")
	PM.step_main(main, Config.HAMMER_REST_TICKS)
	check(panel.hammer == null, "then the row is the second sword's")
	main.craft_row(row)
	check(second.durability == 120 and panel.hammer != null and panel.hammer.piece == second, "mended by the next press")
	var other: int = panel.recipes.find(Crafting.recipe(&"ingot_iron"))
	if other < 0:
		inv.add(&"ore_iron", 1)
		panel.refresh()
		other = panel.recipes.find(Crafting.recipe(&"ingot_iron"))
	main.craft_row(other)
	check(panel.hammer == null, "another row pressed: that is made, the metal is left")
	first.durability = 50
	main.craft_row(panel.recipes.find(Crafting.recipe(REPAIR)))
	main.close_crafting()
	check(panel.hammer == null, "the panel closed: over")
	# The reward goes where he goes.
	first.tempered = Config.HAMMER_KEEPS
	inv.select(1)
	inv.move(1, 4)
	check(main.travel(Config.MAP_DUNGEON), "down into the dungeon")
	check_eq(inv.stack_at(4).tempered, Config.HAMMER_KEEPS, "moved in the bag and in the dungeon: still there")
	check(main.travel(Config.MAP_SURFACE), "and up")
	# Struck down with it in hand, dead, risen: it wore as ever, and the uses are still there.
	inv.select(4)
	first.durability = 120
	p.take_hit(9999)
	check(not p.vitals.alive() and p.down_gear.has(first), "down with it in hand")
	main._on_died(p)
	main._on_respawn_due(p)
	check(p.vitals.alive() and p.inventory == inv and inv.stack_at(4) == first and first.tempered == Config.HAMMER_KEEPS, "risen at the altar: still there")
	check_eq(first.durability, 120 - Gear.death_wear_points(&"sword_t1"), "and the death wore it")
	first.durability = 120
	var armor: ItemStack = ItemStack.new(&"armor_t1", 1, 0)
	armor.tempered = 4
	inv.slots[5] = armor
	check(Gear.equip(inv, 5).is_empty() and inv.armor.tempered == 4 and Gear.unequip(inv).is_empty() and inv.slots.has(armor), "armour put on and taken off")
	# The dungeon's own blow spends one.
	inv.select(4)
	Gear.wear_weapon(inv, 4, &"sword_t1")
	check(first.tempered == Config.HAMMER_KEEPS - 1 and first.durability == 120, "a use is one of them")
	# Put down and picked up it is a new stack: gone.
	main.drop_selected()
	check(inv.stack_at(4) == null and not inv.slots.has(first), "put down")
	check(main.pick_up() and not main.crafting_open(), "picked up")
	var back: int = inv.slots.find_custom(func(st: ItemStack) -> bool: return st != null and st.id == &"sword_t1" and st.durability == 120 and st.tempered == 0 and st != second)
	check(back >= 0, "the sword is back, without them")
	main.get_parent().remove_child(main)
	main.free()


## An anvil on the ground beside `p`.
func _anvil(main: Main, p: Player) -> Rect2i:
	var c: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i(1, 0)
	var r: Rect2i = Rect2i(c, Vector2i(2, 1))
	for x: int in 2:
		var cell: Vector2i = c + Vector2i(x, 0)
		for layer: int in [WorldData.Layer.WALL, WorldData.Layer.VEGETATION, WorldData.Layer.FLOOR_PIECE]:
			main.world.data.set_value(layer, cell, 0)
		main.world.data.set_value(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_ANVIL)
	return r
