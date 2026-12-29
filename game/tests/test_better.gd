extends "res://tests/base_test.gd"
## The merchant's arrow (gear better than one's own) in the open bag and an open chest (Gear.bettering, Hud.better_slots, ChestPanel.better).

const CLASSES: Array[String] = ["paladin", "archer", "cleric", "miner", "herbalist"]


func run() -> Array[String]:
	_check_rule()
	_check_every_piece()
	_check_corner()
	for what: String in ["better", "better_chest", "better_pad", "better_sell"]:
		await _check_show(what)
	return failures


func _bag(ids: Array[StringName], armor: StringName = &"") -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: int in ids.size():
		if not ids[i].is_empty():
			inv.slots[i] = ItemStack.new(ids[i], 1, 0)
	if not armor.is_empty():
		inv.wear(ItemStack.new(armor, 1, 0))
	return inv


func _marks(inv: Inventory, who: String = "paladin") -> Array[int]:
	return Gear.bettering(inv, who, Main.weapon_slot(inv, who))


## In words: against the weapon in hand, or the one X takes with another thing in hand.
func _check_rule() -> void:
	var none: Array[int] = []
	var inv: Inventory = _bag([&"sword", &"sword_t1", &"sword_t2", &"bow_t2", &"pickaxe", &"armor_t1", &"planks"])
	check_eq(_marks(inv), [1, 2, 5] as Array[int], "the first sword in hand: iron, silver, an armour with none on; no bow")
	inv.select(1)
	check_eq(_marks(inv), [2, 5] as Array[int], "iron in hand: silver alone")
	inv.select(2)
	check_eq(_marks(inv), [5] as Array[int], "silver in hand: no sword")
	inv.select(4)
	check_eq(_marks(inv), [1, 2, 5] as Array[int], "the pickaxe in hand: against the one X takes, the first")
	check_eq(_marks(inv, "archer"), [5] as Array[int], "an archer's bow is the one X takes")
	for tool: int in [0, 1, 3]:
		var one: Inventory = _bag([&"sword_t1", &"pickaxe", &"sword", &""])
		one.select(tool)
		check_eq(_marks(one), none if tool != 2 else [0] as Array[int], "slot %d in hand: the only good sword is what one fights with" % tool)
	inv = _bag([&"sword_t2", &"sword_t1"], &"armor_t2")
	inv.slots[3] = ItemStack.new(&"armor_t1", 1, 0)
	check_eq(_marks(inv), none, "nothing under silver")
	inv.slots[0].durability = 0
	inv.armor.durability = 0
	check_eq(_marks(inv), [1, 3] as Array[int], "over broken silver it is")
	inv = Inventory.new()
	inv.slots[Config.HOTBAR_SLOTS + 2] = ItemStack.new(&"sword", 1, 0)
	check_eq(_marks(inv), [Config.HOTBAR_SLOTS + 2] as Array[int], "no weapon on the hotbar: the one behind it")
	inv.slots[0] = ItemStack.new(&"bow_t2", 1, 0)
	inv.select(3)
	check_eq(_marks(inv), [Config.HOTBAR_SLOTS + 2] as Array[int], "X takes another class's there, which is not what one fights with")
	check(Gear.bettering(null, "paladin", -1).is_empty(), "no bag")


## Any two pieces, one in hand or on and one in the bag: the merchant's own rule for the same piece (Gear.betters), with every class.
func _check_every_piece() -> void:
	var ids: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if Gear.is_armor(id) or Config.WEAPON_ATTACKS.has(Gear.base(id)):
			ids.append(id)
	var marked: int = 0
	for who: String in CLASSES:
		for mine: StringName in ids:
			if not Gear.is_armor(mine) and Gear.base(mine) != Combat.class_weapon(who):
				continue
			for other: StringName in ids:
				var inv: Inventory = _bag([] as Array[StringName], mine) if Gear.is_armor(mine) else _bag([mine] as Array[StringName])
				var s: ItemStack = ItemStack.new(other, 1, 0)
				var want: bool = Gear.betters(inv, s, who)
				inv.slots[Config.HOTBAR_SLOTS + 1] = s  # off the hotbar: on it X might take it
				if _marks(inv, who).has(Config.HOTBAR_SLOTS + 1) != want:
					check(false, "%s, %s with %s in the bag: %s wanted" % [who, mine, other, want])
				marked += int(want)
	check(marked > 100, "setup: some are better: %d" % marked)


## The arrow's place is no other mark's: a FINE dot stands there, which no gear has.
func _check_corner() -> void:
	var arrow: Rect2i = Rect2i(Vector2i(2, 2), Vector2i(str(ShopPanel.BETTER[0]).length(), ShopPanel.BETTER.size()))
	check(not arrow.intersects(Rect2i(Hud.DUR_AT, Hud.DUR_SIZE)), "clear of the durability")
	var stone: int = ItemIcons.ELEMENT_MARK.size()
	check(not arrow.intersects(Rect2i(Vector2i(17 - stone, 17 - stone), Vector2i(stone, stone))), "clear of an element's stone")
	for id: StringName in ItemDB.ids():
		if Gear.max_durability(id) <= 0:
			continue
		var each: int = Shop.pays_for_stack(ItemStack.new(id, 1, 0))
		check(arrow.end.x <= Hud.SLOT - 3 - (str(each).length() * 4 - 1), "%s: clear of its price, %d" % [id, each])
	for r: Crafting.Recipe in Crafting.recipes():
		check(Gear.max_durability(r.output) <= 0 or r.out_grade != ItemDB.Grade.FINE, "%s: no gear is FINE" % r.id)


func _check_show(what: String) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
	await await_frames(GearShow.AFTER + 3)
	var inv: Inventory = main.player.inventory
	var marked: Array[StringName] = []
	for slot: int in main.hud.better_slots():
		marked.append(inv.stack_at(slot).id)
	marked.sort()
	var want: Array[StringName] = [&"armor_t2", &"sword_t1", &"sword_t2_fire"]
	want.sort()
	check_eq(marked, want, "%s: marked in the bag" % what)
	check(main.hud.open and main.chest_open() == (what == "better_chest") and main.shop_open() == (what == "better_sell") and Pad.on == (what == "better_pad"), "%s: where" % what)
	if what == "better_chest":
		var there: Array[StringName] = []
		for i: int in main.hud.chest.chest.slots.size():
			if main.hud.chest.better(i):
				there.append(main.hud.chest.chest.slots[i].id)
		check_eq(there, [&"sword_t2", &"armor_t2_fire"] as Array[StringName], "marked in the chest: no bow, nor the first sword")
		main.close_chest()
	elif what == "better_sell":
		main.close_shop()
	main.hud.set_open(false)
	check(main.hud.better_slots().is_empty(), "%s: the bag shut: none on the hotbar" % what)
	main.queue_free()
	await await_frames(2)
	check(not Pad.on, "%s: the controller is put down after it" % what)
