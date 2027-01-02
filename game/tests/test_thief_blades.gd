extends "res://tests/base_test.gd"
## docs/design/combat.md "시프": his twin blades (Config.THIEF_GEAR), from the plain ones to the third dungeon's. They are in the item table of a game with
## --test-thief only (ItemDB.set_trial): nothing else sees them, every other item and recipe keeps its number, and no file is written meanwhile.

const C := preload("res://tests/test_combat.gd")
const PLAIN: Array[StringName] = [&"dagger", &"dagger_t1", &"dagger_t2", &"dagger_t3"]

var _nodes: Array[Node] = []


func run() -> Array[String]:
	ItemDB.set_trial(false)
	ItemIcons.texture_for(PLAIN[0])  # asked for while the trial is off: "no picture" must not be kept (_check_words looks for it with the trial on)
	_check_table()
	_check_rows()
	_check_none_kept()
	ItemDB.set_trial(true)
	_check_likeness()
	_check_way()
	_check_words()
	ItemDB.set_trial(false)
	await _check_games()
	for n: Node in _nodes:
		n.free()
	ItemDB.set_trial(false)
	return failures


## On and off, twice: at the end of the table while they are there, nothing of them after.
func _check_table() -> void:
	var before: Array[StringName] = ItemDB.ids()
	check(PLAIN.all(func(id: StringName) -> bool: return not ItemDB.has(id)), "in no other game")
	for again: int in 2:
		ItemDB.set_trial(true)
		ItemDB.set_trial(true)
		var now: Array[StringName] = ItemDB.ids()
		check(now.slice(0, before.size()) == before, "every other item keeps its number")
		check_eq(now.size() - before.size(), PLAIN.size() + 3 * Element.ALL.size(), "four of them, and the better three with each element")
		check(now.size() <= NetProtocol.ITEMS_MAX, "in one byte still (%d)" % now.size())
		ItemDB.set_trial(false)
		check(ItemDB.ids() == before and not ItemDB.has(&"dagger_t2_fire") and not ItemDB.trial(), "put away")
	check_eq(ItemDB._trial_from, 0, "and off is what it reads as before the table's own values are set, for the recipes may be built by then")


## The rows of the anvil and the circle: his after all the others, as the swords' are.
func _check_rows() -> void:
	var before: Array = Crafting.recipes().map(_told)
	ItemDB.set_trial(true)
	var now: Array = Crafting.recipes().map(_told)
	check(now.slice(0, before.size()) == before, "every other recipe keeps its place")
	check_eq(now.size() - before.size(), 3 + 3 + 3 * Element.ALL.size() + Element.ALL.size() + 2,
		"two made and one forged, three mended, nine enchanted, three moved from the iron one to the silver, and the gleam of the last two's name")
	for id: StringName in [&"dagger_t1", &"dagger_t2", &"dagger_t3"] as Array[StringName]:
		var sword: String = Config.THIEF_GEAR[id]
		for pattern: String in ["%s", "repair_%s", "%s_fire", "%s_ice", "%s_earth"]:
			var his: Crafting.Recipe = Crafting.recipe(StringName(pattern % id))
			var its: Crafting.Recipe = Crafting.recipe(StringName(pattern % sword))
			check(his != null and _told(his) == str(_told(its)).replace("sword", "dagger"), "%s: as the sword's (%s)" % [pattern % id, _told(his) if his != null else "none"])
	ItemDB.set_trial(false)
	check(Crafting.recipes().map(_told) == before, "put away with them")


static func _told(r: Crafting.Recipe) -> String:
	return "%s %s %d %s %s %s %s" % [r.id, r.output, r.out_count, r.station, r.repair, r.forges, r.inputs.map(func(i: Crafting.Ingredient) -> Array: return [i.items(), i.count, i.stays])]


## No file is written while they are in the table, whoever asks: what comes to the table next would be read in their place.
func _check_none_kept() -> void:
	var root: String = ProjectSettings.globalize_path("user://test_blades_%d" % OS.get_process_id())
	var path: String = SaveStore.new(root).world_path("a")
	ItemDB.set_trial(true)
	check(not SaveStore.write_atomic(path, PackedByteArray([1, 2, 3])).is_empty(), "refused")
	var part: SaveStore.Part = SaveStore.Part.new(path, "", false)
	part.bytes = PackedByteArray([1, 2, 3])
	check(not SaveStore.new(root).write_together([part] as Array[SaveStore.Part]).is_empty(), "and as the game saves")
	check(not DirAccess.dir_exists_absolute(root), "not so much as a folder is made")
	ItemDB.set_trial(false)
	check_eq(SaveStore.write_atomic(path, PackedByteArray([1, 2, 3])), "", "another game's goes through")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_base_dir())
	DirAccess.remove_absolute(root)


func _check_likeness() -> void:
	for id: StringName in PLAIN:
		var his: ItemDB.ItemDef = ItemDB.get_def(id)
		var its: ItemDB.ItemDef = ItemDB.get_def(Config.THIEF_GEAR[id])
		check([his.kind, his.stack_max, his.action, his.durability, his.tier] == [its.kind, its.stack_max, its.action, its.durability, its.tier], "%s is made as %s" % [id, its.id])
		check(Gear.base(id) == Config.THIEF_WEAPON and Gear.is_silver(id) == Gear.is_silver(its.id) and Gear.is_third(id) == Gear.is_third(its.id), "%s: his blades" % id)
		check(Shop.pays_for(id) == Shop.pays_for(its.id) and Shop.lane_of(id) == Shop.lane_of(its.id), "%s: the merchant pays as much" % id)
		check_eq(Gear.attack_damage(ItemStack.new(id, 1, 0), 100), Gear.attack_damage(ItemStack.new(its.id, 1, 0), 100), "%s cuts so much better" % id)
	check(Gear.base(&"dagger_t2_fire") == Config.THIEF_WEAPON and Element.plain(&"dagger_t2_fire") == &"dagger_t2" and Gear.attack_damage(ItemStack.new(&"dagger_t2_fire", 1, 0), 100) == 200,
		"with an element the same")
	check(Combat.class_weapon(Thief.ID) == Config.THIEF_WEAPON and Vow.silver(Thief.ID) == &"dagger_t2" and Vow.third(Thief.ID) == &"dagger_t3", "his weapon, and what a deed names")


## From the ore to the last, as he would: the iron ones, better than what he starts with, worn and mended, then the silver, then fire on them, then those
## forged again where they lie.
func _check_way() -> void:
	var p: Player = Player.new()
	_nodes.append(p)
	p.setup(C.open_world(), Thief.ID, Vector2(160, 160))
	p.gear_on = true
	p.skills_on = true
	var inv: Inventory = p.inventory
	Main.give_start_weapon(p, true)
	check(inv.selected_stack() != null and inv.selected_stack().id == &"dagger" and Thief.blades(p, &"dagger"), "he starts with the plain ones")
	for give: Array in [[&"ore_iron", 4], [&"ore_silver", 5], [&"planks", 2], [Element.crystal(&"fire"), Config.ELEMENT_CRYSTALS]]:
		var id: StringName = give[0]
		var many: int = give[1]
		inv.add(id, many)
	for i: int in 4:
		_make(&"ingot_iron", inv)
	for i: int in 5:
		_make(&"ingot_silver", inv)
	var best: int = Thief.damage(inv.selected_stack(), 0)
	for id: StringName in [&"dagger_t1", &"dagger_t2"] as Array[StringName]:
		_make(id, inv)
		var made: ItemStack = inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == id)]
		check(Gear.betters(inv, made, Thief.ID), "%s: better than what he has in hand" % id)
		inv.select(inv.slots.find(made))
		check(Thief.damage(made, 0) > best and Thief.blades(p, id), "%s: his, and deeper (%d after %d)" % [id, Thief.damage(made, 0), best])
		best = Thief.damage(made, 0)
		made.durability = 3
		_make(StringName("repair_%s" % id), inv)
		check_eq(made.durability, Config.GEAR_DURABILITY[Config.THIEF_GEAR[id]], "%s: mended" % id)
	_make(&"dagger_t2_fire", inv)
	check(inv.selected_stack().id == &"dagger_t2_fire" and Element.working(inv.selected_stack()) == &"fire", "fire on them, in his hand still")
	check_eq(Skills.class_damage(p, 100), 200, "and his skills go by the silver")
	inv.add(&"ingot_third", 4)
	inv.add(Element.crystal(&"earth"), 4)
	best = Thief.damage(inv.selected_stack(), 0)
	_make(&"dagger_t3", inv)
	check(inv.selected_stack().id == &"dagger_t3_fire" and inv.count_of(&"dagger_t2_fire") == 0 and Element.working(inv.selected_stack()) == &"fire", "forged again in his hand, the fire on them still")
	check(Thief.damage(inv.selected_stack(), 0) > best and Skills.class_damage(p, 100) == 250, "deeper again (%d after %d)" % [Thief.damage(inv.selected_stack(), 0), best])
	var sword: ItemStack = ItemStack.new(&"sword_t2", 1, 0)
	inv.slots[inv.slots.find(null)] = sword
	check(not Gear.betters(inv, sword, Thief.ID) and not Thief.blades(p, sword.id) and Combat.attack_of(p, sword.id).damage == 14, "a sword is no blade of his")


func _make(id: StringName, inv: Inventory) -> void:
	var r: Crafting.Recipe = Crafting.recipe(id)
	var o: Crafting.Outcome = Crafting.craft(r, Thief.ID, inv)
	check(o.ok(), "%s: %s" % [id, o.why])


func _check_words() -> void:
	for id: StringName in ItemDB.ids().filter(func(one: StringName) -> bool: return Gear.base(one) == Config.THIEF_WEAPON):
		check(NamesKo.item(id).contains("쌍검"), "%s: %s" % [id, NamesKo.item(id)])
		for line: String in [NamesKo.item_does(id), NamesKo.item_note(id)]:
			check(not line.is_empty() and not line.contains("{") and not line.contains("dagger"), "%s: %s" % [id, line])
		check(ItemIcons.texture_for(id) != null, "%s: a picture" % id)
		if Gear.tier(id) > 0:
			var worn_out: ItemStack = ItemStack.new(id, 1, 0)
			worn_out.durability = 0
			check(str(InfoCard.of_stack(worn_out).blocks).contains(NamesKo.gear_broken(id)), "%s: broken, the card says what they do now" % id)
	check(NamesKo.item_does(&"dagger_t1").begins_with("피해가 쌍검의 150%"), NamesKo.item_does(&"dagger_t1"))


## They come with the trial's game and go with it: the next game, and the menu, have none.
func _check_games() -> void:
	for flags: Array in [["--test-thief"], [], ["--test-thief"]]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(flags))
		tree.root.add_child(main)
		main.set_physics_process(false)
		await await_frames(2)
		check(ItemDB.trial() == not flags.is_empty(), "a game with %s" % [flags])
		if ItemDB.trial():
			check(main.player.inventory.selected_stack().id == &"dagger" and main.saves == null and not main.save_writes, "his blades in hand, nothing open to be saved")
			Main.ready_kit(main.player, "silver")
			check_eq(main.player.inventory.selected_stack().id, &"dagger_t2", "the silver kit has his")
			Main.ready_kit(main.player, "third")
			check_eq(main.player.inventory.selected_stack().id, &"dagger_t3", "and the third dungeon's")
		tree.root.remove_child(main)
		main.free()
	check(ItemDB.trial(), "setup: the trial was last")
	var menu: TitleMenu = TitleMenu.new()
	menu.options_override = CliOptions.parse(PackedStringArray(["--title", "--save-dir=" + ProjectSettings.globalize_path("user://test_blades_menu")]))
	add_node(menu)
	await await_frames(2)
	check(not ItemDB.trial(), "the menu puts them away before any file is read")
