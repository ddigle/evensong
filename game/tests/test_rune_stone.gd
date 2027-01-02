extends "res://tests/base_test.gd"
## The merchant's rune stone (RuneStone, docs/design/gear.md "룬"): what it goes into, how it is set at the anvil, what it does, the four ways a piece goes with it (the
## bag and its messages, a chest, the ground, a session's craft), his price, the words, the window and the row that tells of it once.

const C := preload("res://tests/test_combat.gd")
const TalentsTest := preload("res://tests/test_talents.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const STEADY: int = RuneStone.STEADY
const ID: StringName = &"rune_steady"
const PIECES: Array[StringName] = [&"sword_t2", &"bow_t2", &"holy_light_t2", &"pickaxe_t2", &"sickle_t2", &"armor_rare", &"armor_t2", &"hat_t2",
	&"sword_t3", &"bow_t3", &"holy_light_t3", &"pickaxe_t3", &"sickle_t3", &"armor_t3", &"hat_t3"]

var _seq: int = 0


func run() -> Array[String]:
	_check_rows()
	_check_set()
	_check_wear()
	_check_ways()
	_check_sold()
	_check_to_buy()
	_check_suit()
	_check_words()
	_check_host()
	await _check_game()
	return failures


static func _piece(id: StringName, stone: int = STEADY, left: int = -1) -> ItemStack:
	var s: ItemStack = ItemStack.new(id, 1, 0, left)
	s.stone = stone
	return s


static func _bag(gear: Array[ItemStack], stones: int = 1) -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: int in gear.size():
		inv.slots[i] = gear[i]
		inv.note_seen(gear[i].id)
	for id: StringName in PIECES + ([ID] as Array[StringName]):
		inv.note_seen(id)
	inv.add(ID, stones)
	return inv


static func _row(item: StringName, stone: int = STEADY) -> Crafting.Recipe:
	return Crafting.recipe(StringName("stone_%d_%s" % [stone, item]))


func _check_rows() -> void:
	var rows: Array[Crafting.Recipe] = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return r.stone > RuneStone.NONE)
	var of: Array[StringName] = []
	for r: Crafting.Recipe in rows:
		of.append(r.output)
		check(r.station == Crafting.ANVIL and r.classes.is_empty() and r.enchants() and r.for_him() and not Hammer.heats(r) and not Crafting.makes_many(r), "%s: at the anvil, anyone's, no blow and one at a time" % r.id)
		check(r.inputs.size() == 2 and r.inputs[0].items().size() == 1 + Element.ALL.size() and r.inputs[1].item == ID and r.inputs[1].count == 1, "%s: the piece with any element, and one stone" % r.id)
	of.sort()
	var want: Array[StringName] = PIECES.duplicate()
	want.sort()
	check_eq(of, want, "the silver, what that is forged to, and the rare armour")
	for row: Array in [[&"axe_t2", false], [&"sword_t1", false], [&"sword", false], [&"hat_t1", false], [&"armor_t1", false], [&"sword_t2_fire", true], [&"armor_rare_ice", true], [ID, false]]:
		var of_id: StringName = row[0]
		check_eq(RuneStone.fits(of_id, STEADY), row[1], "%s" % row[0])
	check(not RuneStone.fits(&"sword_t2", RuneStone.NONE) and not RuneStone.fits(&"sword_t2", ItemStack.STONE_MAX), "none, and one this build has no rule for")
	check(RuneStone.ITEMS.size() - 1 <= ItemStack.STONE_MAX, "room in the two bits")


func _check_set() -> void:
	var sword: ItemStack = ItemStack.new(&"sword_t2_fire", 1, 0, 30)
	sword.rune = Talents.LEADER
	sword.tempered = 2
	var inv: Inventory = _bag([sword] as Array[ItemStack], 2)
	check(Crafting.craft(_row(&"sword_t2"), "herbalist", inv).ok(), "set in")
	check_eq([sword.id, sword.stone, sword.rune, sword.durability, sword.tempered, inv.stack_at(0) == sword, inv.count_of(ID)], [&"sword_t2_fire", STEADY, Talents.LEADER, 30, 2, true, 1],
		"the piece itself: its element, talent, wear and tempered uses as they were; the stone is gone")
	check_eq(Crafting.craft(_row(&"sword_t2"), "herbalist", inv).why, Crafting.WHY_HAS_STONE, "not twice")
	check_eq(inv.count_of(ID), 1, "which takes none")
	check_eq(Crafting.craft(_row(&"bow_t2"), "archer", inv).why, Crafting.WHY_MISSING, "no bow")
	check_eq(Crafting.craft(_row(&"sword_t2"), "paladin", _bag([ItemStack.new(&"sword_t2", 1, 0)] as Array[ItemStack], 0)).why, Crafting.WHY_MISSING, "no stone")
	check(not Crafting.craft(_row(&"sword_t2"), "paladin", _bag([ItemStack.new(&"sword_t2", 1, 0, 0)] as Array[ItemStack])).ok(), "not into a broken one")
	# of two the one without: in hand or not
	for first: int in [0, 7] as Array[int]:
		var two: Inventory = _bag([] as Array[ItemStack])
		two.slots[first] = _piece(&"sword_t2")
		two.slots[7 - first] = ItemStack.new(&"sword_t2", 1, 0)
		two.slots[3] = ItemStack.new(ID, 1, 0)
		two.select(first)
		check(Crafting.craft(_row(&"sword_t2"), "paladin", two).ok() and two.slots[7 - first].stone == STEADY, "%d: of two the one that has it not" % first)
	var worn: Inventory = _bag([] as Array[ItemStack])
	worn.wear(ItemStack.new(&"armor_rare", 1, 0))
	check(Crafting.craft(_row(&"armor_rare"), "miner", worn).ok() and worn.piece(Gear.PART_TOP).stone == STEADY, "the armour he wears")
	# what comes after: another element, a repair, a talent
	check(Crafting.craft(TalentsTest._row(Talents.FANGS, &"sword_t2"), "paladin", TalentsTest._bag([sword] as Array[ItemStack])).ok() and sword.rune == Talents.FANGS and sword.stone == STEADY, "a talent over a talent leaves it")
	var circle: Inventory = _bag([sword] as Array[ItemStack], 0)
	circle.add(&"crystal_ice", Config.ELEMENT_CRYSTALS)
	check(Crafting.craft(Crafting.recipe(&"sword_t2_ice"), "paladin", circle).ok() and circle.stack_at(0).id == &"sword_t2_ice" and circle.stack_at(0).stone == STEADY, "so does another element (%s)" % circle.stack_at(0))
	var mends: Inventory = _bag([circle.stack_at(0)] as Array[ItemStack], 0)
	mends.add(&"ingot_silver", 1)
	var fix: Array[Crafting.Recipe] = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return r.is_repair() and r.output == &"sword_t2")
	check(fix.size() == 1 and Crafting.craft(fix[0], "paladin", mends).ok() and mends.stack_at(0).stone == STEADY and mends.stack_at(0).durability == Config.GEAR_DURABILITY[&"sword_t2"], "and a repair (%s)" % mends.stack_at(0))


func _check_wear() -> void:
	for id: StringName in PIECES:
		var with: ItemStack = _piece(id, STEADY, 20)
		var bare: ItemStack = ItemStack.new(id, 1, 0, 20)
		for i: int in 10:
			Gear.use_wear(with, 1)
			Gear.use_wear(bare, 1)
		check_eq([with.durability, bare.durability], [15, 10], "%s: half the wear" % id)
	var sword: ItemStack = _piece(&"sword_t2", STEADY, 20)
	sword.tempered = 3
	for i: int in 5:
		Gear.use_wear(sword, 1)
	check_eq([sword.tempered, sword.durability], [0, 19], "the tempered uses go first, one for one")
	sword.durability = 1
	for i: int in 4:
		Gear.use_wear(sword, 1)
	check(sword.broken() and sword.stone == STEADY and RuneStone.working(sword) == RuneStone.NONE, "it breaks in the end, the stone still in it and at rest")
	var inv: Inventory = Inventory.new()
	inv.wear(_piece(&"armor_t2", STEADY, 100))
	inv.slots[0] = _piece(&"sword_t2", STEADY, 100)
	var plain: Inventory = Inventory.new()
	plain.wear(ItemStack.new(&"armor_t2", 1, 0, 100))
	plain.slots[0] = ItemStack.new(&"sword_t2", 1, 0, 100)
	Gear.wear_on_death(inv, Gear.all_of(inv))
	Gear.wear_on_death(plain, Gear.all_of(plain))
	check(inv.slots[0].durability == plain.slots[0].durability and inv.armor.durability == plain.armor.durability and inv.armor.durability < 100, "a death costs what it did (%d)" % inv.armor.durability)
	# nothing but the wear: the blow and the defence are the plain piece's
	check(Gear.defence(inv) == Gear.defence(plain) and Gear.attack_damage(inv.slots[0], 100) == Gear.attack_damage(plain.slots[0], 100), "no damage and no defence")
	var later: ItemStack = _piece(&"sword_t2", ItemStack.STONE_MAX, 20)
	Gear.use_wear(later, 1)
	Gear.use_wear(later, 1)
	check_eq(later.durability, 18, "one of a later build does nothing here")


## It rides in bits 6-7 of the inscription byte: the bag's message, the sheet, the character file and a chest's cell have it; the ground has no cell for it.
func _check_ways() -> void:
	for stone: int in range(1, ItemStack.STONE_MAX + 1):
		var s: ItemStack = _piece(&"sword_t2_ice", stone, 77)
		s.rune = Talents.FANGS
		check_eq(s.inscription(), Talents.FANGS | stone << 6, "its bits")
		var inv: Inventory = Inventory.new()
		inv.slots[3] = s
		inv.wear(_piece(&"armor_t2", stone, 50))
		var back: NetProtocol.InventoryState = NetProtocol.decode_inventory(NetProtocol.encode_inventory(inv, 1))
		check(back.ok and Storage.same_stack(back.stacks[3], s) and back.stacks[3].stone == stone and back.armor.stone == stone, "%d: the bag's message" % stone)
		var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
		c.name = "Stone"
		c.class_id = "paladin"
		c.stacks.resize(Config.INVENTORY_SLOTS)
		c.stacks[3] = s
		c.armor = inv.armor
		var sheet: NetProtocol.SheetMsg = NetProtocol.decode_sheet(NetProtocol.encode_sheet(c))
		if check(sheet.ok, "%d: the sheet he joins with: %s" % [stone, sheet.why]):
			check(Storage.same_stack(sheet.to_sheet().stacks[3], s) and sheet.to_sheet().armor.stone == stone, "%d: has it" % stone)
		var file: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
		if check(file.ok() and file.fitted.is_empty(), "%d: the character file: %s %s" % [stone, file.error, file.fitted]):
			check(Storage.same_stack(file.character.stacks[3], s) and file.character.armor.stone == stone, "%d: has it" % stone)
		var put: Array = EditLog.decode_one(EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(1, 2), 0, s), 0))
		var edit: EditLog.WorldEdit = put[1]
		check(edit != null and Storage.same_stack(edit.stack, s), "%d: a chest's cell" % stone)
		var chest: WorldData.Chest = WorldData.Chest.new(4)
		chest.slots[0] = s
		var d: WorldData = C.open_world(Vector2i(20, 20))
		d.chests[Vector2i(9, 8)] = chest
		var with: String = d.content_hash()
		chest.slots[0] = s.copy()
		check_eq(d.content_hash(), with, "%d: a copy is the same" % stone)
		chest.slots[0].stone = 0
		check(d.content_hash() != with and not Storage.same_stack(chest.slots[0], s), "%d: without it another piece" % stone)
		s.durability = s.max_durability()
		s.rune = Talents.NONE
		check_eq(WorldItems.drop_refusal(d, C.feet(Vector2i(8, 8)), inv, 3, Vector2i(8, 9)), WorldItems.WHY_CUT_IN, "%d: never on the ground" % stone)
		s.stone = RuneStone.NONE
		check_eq(WorldItems.drop_refusal(d, C.feet(Vector2i(8, 8)), inv, 3, Vector2i(8, 9)), "", "%d: the same sword without it may" % stone)
	# what no piece can have
	var none: CharacterSave.Sheet = CharacterSave.Sheet.new()
	none.name = "Stone"
	none.class_id = "paladin"
	none.stacks.resize(Config.INVENTORY_SLOTS)
	none.stacks[0] = ItemStack.new(&"sword_t2", 1, 0)
	check(not CharacterSave.encode(none).get_string_from_ascii().contains("stone"), "none: no word of it in the file")
	var root: Dictionary = JSON.parse_string(CharacterSave.encode(none).get_string_from_ascii())
	for bad: Variant in [ItemStack.STONE_MAX + 1, -1, 1.5, "1"]:
		var slots: Array = root["slots"]
		var cell: Dictionary = slots[0]
		cell["stone"] = bad
		check(not CharacterSave.read(JSON.stringify(root).to_ascii_buffer()).ok(), "a file with stone %s does not open" % str(bad))
	var logs: PackedByteArray = EditLog.encode_one(EditLog.WorldEdit.chest_slot(Vector2i(1, 2), 0, ItemStack.new(&"log", 5, 0)), 0)
	logs[EditLog.HEADER_SIZE + 11] = STEADY << 6
	check((EditLog.decode_one(logs) as Array)[1] == null, "nor one in logs")


func _check_sold() -> void:
	var day: WorldProgress = WorldProgress.new()
	check(not Shop.sells_now(ID, null) and not Shop.sells_now(ID, day), "not before the saint is dead")
	day.boss2_defeated = true
	check(Shop.sells_now(ID, day), "then he has it")
	var shop: Shop = Shop.new()
	check_eq([shop.left_of(ID), Shop.price_of(ID)], [1, 90], "one at a time")
	for r: Array in Config.CALL_RECIPES.slice(0, 2):  # of the silver days
		var price: int = r[3][0][1]
		check(Shop.price_of(ID) > price, "dearer than a boss called back (%d)" % price)


func _check_to_buy() -> void:
	var day: WorldProgress = WorldProgress.new()
	day.boss2_defeated = true
	var shop: Shop = Shop.new()
	var none: Dictionary[StringName, Array] = {}
	var inv: Inventory = _bag([ItemStack.new(&"sword_t2", 1, 0)] as Array[ItemStack], 0)
	inv.add(ItemDB.MONEY, Shop.price_of(ID) - 1)
	check_eq(Main.stone_to_buy(inv, none, shop, day), RuneStone.NONE, "a coin short")
	inv.add(ItemDB.MONEY, 1)
	check_eq(Main.stone_to_buy(inv, none, shop, day), STEADY, "he has the money")
	check_eq(Main.stone_to_buy(inv, none, shop, WorldProgress.new()), RuneStone.NONE, "the saint up")
	check_eq(Main.stone_to_buy(inv, none, null, day), RuneStone.NONE, "no merchant")
	inv.add(ID, 1)
	check_eq(Main.stone_to_buy(inv, none, shop, day), RuneStone.NONE, "he has one")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == ID), 1)
	var chest: WorldData.Chest = WorldData.Chest.new(4)
	chest.slots[0] = ItemStack.new(ID, 1, 0)
	var near: Array[WorldData.Chest] = [chest]
	check_eq(Main.stone_to_buy(inv, {Crafting.ANVIL: [near]} as Dictionary[StringName, Array], shop, day), RuneStone.NONE, "one by the anvil")
	inv.stack_at(0).stone = STEADY
	check_eq(Main.stone_to_buy(inv, none, shop, day), RuneStone.NONE, "one in his sword")
	check(UiText.width(NamesKo.hint_stone(STEADY)) <= 240, "its row fits")


## Two coats of a kind, one with a stone: he changes into that one, and is not led back to the bare one.
func _check_suit() -> void:
	var chest: WorldData.Chest = WorldData.Chest.new(8)
	chest.slots[0] = ItemStack.new(&"armor_t2", 1, 0)
	chest.slots[1] = _piece(&"armor_t2", STEADY, 90)
	chest.slots[2] = ItemStack.new(&"armor_t1", 1, 0)
	var inv: Inventory = Inventory.new()
	inv.wear(ItemStack.new(&"armor_t1", 1, 0))
	var next: Suit = Suit.in_turn(chest, inv, "paladin")
	check(next == null or next.slots[Gear.PART_TOP + 1] == 1, "the one with the stone")
	chest.slots[3] = ItemStack.new(&"armor_rare", 1, 0)
	var seen: Array[int] = []
	for i: int in 4:
		next = Suit.in_turn(chest, inv, "paladin")
		if next == null:
			break
		var at: int = next.slots[Gear.PART_TOP + 1]
		seen.append(at)
		var was: ItemStack = inv.armor
		inv.wear(chest.slots[at])
		chest.slots[at] = was
	check(not seen.is_empty() and seen.has(1) and not seen.has(0), "never the bare one (%s)" % [seen])


func _check_words() -> void:
	check(UiText.width(NamesKo.item(ID)) <= 74, "its name")
	var stone: InfoCard.Content = InfoCard.of_stack(ItemStack.new(ID, 1, 0))
	check(stone.says(NamesKo.item_does(ID, 0)) and InfoCard.height_of(stone, InfoCard.rows_of(stone).size()) <= InfoCard.BAG_MAX_H, "its own card")
	for r: Crafting.Recipe in Crafting.recipes().filter(func(v: Crafting.Recipe) -> bool: return v.stone > RuneStone.NONE):
		check(UiText.width(NamesKo.recipe_label(r)) <= NamesKo.TALENT_ROW_W, "%s: its row's name" % NamesKo.recipe_label(r))
		for two: bool in [false, true]:
			for talent: bool in [false, true]:
				var has: ItemStack = ItemStack.new(StringName(String(r.output) + "_fire"), 1, 0, 40)
				has.rune = Talents.WIDE if talent and Talents.fits(r.output, Talents.WIDE) else Talents.LEADER if talent and Talents.fits(r.output, Talents.LEADER) else Talents.NONE
				var inv: Inventory = _bag([has] as Array[ItemStack])
				if two:
					inv.slots[5] = ItemStack.new(r.output, 1, 0)
				inv.note_seen(r.output)
				var card: InfoCard.Content = InfoCard.of_recipe(r, "paladin", inv, null)
				var what: String = "%s%s%s" % [r.id, ", of two" if two else "", ", over a talent" if talent else ""]
				check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, what + ": its card is no taller than the others")
				check(card.says(NamesKo.recipe_does(r, "paladin")) and card.says(NamesKo.hint("stone")), what + ": what it does, and the key")
				check(not two or card.says(NamesKo.SETS_HELD), what + ": into which")
				Crafting.craft(r, "paladin", inv)
				var again: InfoCard.Content = InfoCard.of_recipe(r, "paladin", inv, null)
				check(two or again.says(NamesKo.refusal(Crafting.WHY_HAS_STONE, "recipe")), what + ": then that it is in")
		# the piece's own card, bare and with everything, by itself and beside another
		var d: WorldData = C.open_world(Vector2i(20, 20))
		var p: Player = Player.new()
		p.setup(d, "paladin", C.feet(Vector2i(8, 8)))
		p.gear_on = true
		p.talents = Talents.new()
		for full: bool in [false, true]:
			for left: int in [60, 20, 0] as Array[int]:
				for beside: bool in [false, true]:
					var s: ItemStack = _piece(StringName(String(r.output) + "_earth"), r.stone, left)
					if full:
						s.tempered = 3
						for rune: int in range(1, Talents.LAST + 1):
							s.rune = rune if Talents.fits(s.id, rune) else s.rune
					p.inventory.clear()
					for part: int in p.inventory.worn.size():
						p.inventory.worn[part] = null
					p.inventory.slots[0] = s
					if beside:
						var other: ItemStack = ItemStack.new(r.output, 1, 0)
						if Gear.is_armor(r.output):
							p.inventory.wear(other)
						else:
							p.inventory.slots[1] = other
							p.inventory.select(1)
					var of: InfoCard.Content = InfoCard.of_gear(s, p.inventory, p)
					var which: String = "%s, %d left%s%s" % [s.id, left, ", a talent" if full else "", ", beside another" if beside else ""]
					check(of.says(NamesKo.STONE_IN[r.stone]), which + ": its card says it")
					check(InfoCard.height_of(of, InfoCard.rows_of(of).size()) <= InfoCard.BAG_MAX_H, which + ": and fits")
		p.free()


func _check_host() -> void:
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
	host._equip(m)
	var inv: Inventory = m.player.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"bow_t2", 1, 0, 40)
	inv.note_seen(&"bow_t2")
	var row: int = Crafting.index_of(_row(&"bow_t2").id)
	check_eq(_ask_row(host, m, row), Crafting.WHY_NO_STATION, "no anvil")
	world.data.put_placeable(Rect2i(Vector2i(60, 50), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	check_eq(_ask_row(host, m, row), Crafting.WHY_LOCKED, "he never had a stone")
	inv.note_seen(ID)
	check_eq(_ask_row(host, m, row), Crafting.WHY_MISSING, "none now")
	inv.add(ID, 1)
	check_eq(_ask_row(host, m, row), "", "a guest's bow")
	check(inv.slots[0].stone == STEADY and inv.slots[0].durability == 40 and inv.count_of(ID) == 0 and m.inventory_dirty, "set in, paid for, and his bag is sent him")
	check_eq(_ask_row(host, m, row), Crafting.WHY_HAS_STONE, "the same again")


func _ask_row(host: SessionHost, m: NetMember, n: int) -> String:
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	_seq += 1
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(_seq, Vector2i.ZERO)
	f.op = NetProtocol.Op.CRAFT
	f.map = Config.MAP_SURFACE
	f.recipe = n
	m.ops_refused.clear()
	m.player.begin_tick()
	host.run_frame(m, f)
	return "" if m.ops_refused.is_empty() else str(m.ops_refused.keys()[0])


static func _shown(main: Main) -> Array[Crafting.Recipe]:
	return main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.stone > RuneStone.NONE)


## The anvil's window has the rows while there is a stone to set, and the row that tells of the merchant's speaks for one day, in the name's own time.
func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(4)
	main.set_physics_process(false)
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var station: Crafting.StationAt = Crafting.StationAt.new()
	station.kind = Crafting.ANVIL
	station.rect = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i.RIGHT, Vector2i.ONE)
	station.map = main.current_world().data.map_id
	inv.slots[inv.selected] = ItemStack.new(&"sword_t2", 1, 0)
	inv.note_seen(&"sword_t2")
	main.open_crafting(station)
	check_eq(_shown(main).size(), 0, "no stone: no row")
	main.close_crafting()
	inv.add(ID, 1)
	inv.wear(ItemStack.new(&"armor_t2", 1, 0))
	main.open_crafting(station)
	check_eq(_shown(main).map(func(r: Crafting.Recipe) -> StringName: return r.output), [&"sword_t2", &"armor_t2"], "a stone: a row for each piece he has")
	main.craft_row(main.hud.crafting.recipes.find(_row(&"sword_t2")))
	check(inv.selected_stack().stone == STEADY and inv.count_of(ID) == 0, "a press sets it in")
	check(main.hud.crafting.recipes.has(_row(&"sword_t2")), "the row pressed is still there")
	main.close_crafting()
	main.open_crafting(station)
	check_eq(_shown(main).size(), 0, "opened again: no stone, no row")
	main.close_crafting()
	# the row
	inv.selected_stack().stone = RuneStone.NONE
	inv.wear(ItemStack.new(&"hat_t2", 1, 0))
	inv.add(ItemDB.MONEY, 100)
	var day: WorldProgress = main.world_progress()
	day.altar_tier = 2
	day.boss2_defeated = true
	main._next_done = true
	main._relic_stands = true
	main.talents.felled.clear()
	main.vow.names.assign([])
	var row: Callable = func(ticks: int) -> String:
		for i: int in ticks:
			main._row_empty = Main.TOWER_ROW_AFTER
			main._aside_looked = main._ticks_run
			main._next_name_says(Config.MAP_SURFACE)
		return main._next_name
	check_eq(row.call(1), "", "no name yet: his money is for that")
	main.vow.names.assign([&"few_wounds"])
	var says: String = NamesKo.hint_stone(STEADY)
	check_eq(row.call(1), says, "the merchant's stone, before the next name")
	main._name_told = Main.NAME_ROW_TICKS
	check_eq(row.call(1), "", "in the name's own minute and a half: then neither")
	main._name_told = 0
	main._stone_day = "a day before"
	var name_row: String = row.call(1)
	check(name_row != says, "the day after: not again (%s)" % name_row)
	main._stone_day = ""
	inv.selected_stack().stone = STEADY
	name_row = row.call(1)
	check(name_row != says, "nor to who has one")
	main.queue_free()
	await await_frames(1)
