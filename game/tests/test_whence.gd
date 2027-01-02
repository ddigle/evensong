extends "res://tests/base_test.gd"
## docs/design/gear.md 발굴 "모자란 것은 어디서 나나" (Whence, NamesKo.whence): the card of a recipe that is short of something says where that is to be had, never
## by a way that is not open to who reads it.

## Whose card has no row left for it: it says that there is not enough, as before.
const NO_ROOM: Array[StringName] = [&"pickaxe_t2", &"hat_t2", &"snare"]
## How a sentence ends that says where a thing comes from (what it is for ends otherwise: "쓰입니다", "재료입니다").
const SOURCES: Array[String] = ["나옵니다.", "캡니다.", "기릅니다.", "얻습니다.", "남깁니다.", "녹입니다.", "켭니다.", "법니다.", "상인이 하나씩 팝니다.", "들에 나는 버섯입니다."]


func run() -> Array[String]:
	_check_every_input()
	_check_every_row()
	_check_ways()
	_check_what_first()
	await _check_main()
	return failures


static func whence(class_id: String, tier: int = 1) -> Whence:
	var w: Whence = Whence.new()
	w.class_id = class_id
	w.progress = WorldProgress.new()
	w.progress.altar_tier = tier
	if tier >= 2:  # both leaders dead, and to be called back
		w.progress.boss_defeated = true
		w.progress.boss2_defeated = true
		w.progress.heard_calls = 0
	w.shop = Shop.new()
	return w


## A bag that has seen everything and has a pickaxe and what `r` works on, and nothing else.
static func bag_for(r: Crafting.Recipe) -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in ItemDB.ids():
		inv.note_seen(id)
	inv.slots[0] = ItemStack.new(&"pickaxe", 1, 0)
	if r.is_repair():
		inv.slots[1] = ItemStack.new(r.repair, 1, 0, 1)
	for i: Crafting.Ingredient in r.inputs:
		if i.stays:
			inv.slots[inv.slots.find(null)] = ItemStack.new(i.item, 1, 0)
	return inv


## Of every input, whatever else its row is short of.
func _check_every_input() -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		for i: Crafting.Ingredient in r.inputs:
			var says: String = NamesKo.comes_from(i.item)
			check(i.stays or SOURCES.any(func(end: String) -> bool: return says.ends_with(end)), "%s: %s, where from (%s)" % [r.id, i.item, says])
			check(i.stays or NamesKo.item_does(i.item).contains(says) or NamesKo.item_note(i.item).contains(says), "%s: a sentence of its own card" % i.item)


## The card as the station's panel shows it, with others in the game (it says the most then).
static func card_of(r: Crafting.Recipe, class_id: String, inv: Inventory, w: Whence, tells: bool) -> InfoCard.Content:
	var panel: CraftingPanel = CraftingPanel.new()
	panel.station = Crafting.StationAt.new()
	panel.station.kind = r.station
	panel.class_id = class_id
	panel.inventory = inv
	panel.progress = w.progress
	panel.shared = true
	panel.whence = w if tells else null
	panel.recipes = [r] as Array[Crafting.Recipe]
	var card: InfoCard.Content = panel.card()
	panel.free()
	return card


func _check_every_row() -> void:
	var said: int = 0
	var calls: int = 0
	var left: Dictionary[StringName, bool] = {}
	for class_id: String in Config.CLASSES:
		for tier: int in [0, 1, 2]:
			var w: Whence = whence(class_id, tier)
			for stock: bool in [true, false]:
				if not stock:
					for id: StringName in w.shop.stock.keys():
						w.shop.stock[id] = 0
				for r: Crafting.Recipe in Crafting.recipes():
					var inv: Inventory = bag_for(r)
					if Crafting.refusal(r, class_id, inv, w.progress) != Crafting.WHY_MISSING:
						continue
					var what: String = "%s, tier %d, %s, %s" % [class_id, tier, "stocked" if stock else "sold out", r.id]
					var i: Crafting.Ingredient = w.needed(r, inv)
					var card: InfoCard.Content = card_of(r, class_id, inv, w, true)
					var plain: InfoCard.Content = card_of(r, class_id, inv, w, false)
					if not r.vow.is_empty():
						check_eq(str(card.blocks), str(plain.blocks), "%s: a vow's terms, and all of them" % what)
						continue
					if not check(i != null and w.says(r, inv).size() > 0, "%s: something to say" % what):
						continue
					check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: the card is no taller" % what)
					check_eq(card.blocks[0], plain.blocks[0], "%s: what it does, as before" % what)
					check_eq(card.says(NamesKo.item_warns(r.output)), plain.says(NamesKo.item_warns(r.output)), "%s: the warning, as before" % what)
					var lines: Array = Array(w.says(r, inv)).filter(func(text: String) -> bool: return card.says(text))
					check_eq(lines.size() + int(card.says(NamesKo.refusal(Crafting.WHY_MISSING, "recipe"))), 1, "%s: one or the other" % what)
					check(not stock or lines.size() == 1 or NO_ROOM.has(r.id), "%s: said on the card" % what)
					said += lines.size()
					calls += lines.size() if not r.call.is_empty() else 0
					if lines.is_empty():
						left[r.id] = true
					check(stock or lines.is_empty() or not str(lines[0]).contains("닢"), "%s: nothing is bought that he has not" % what)
	check(said > 1000 and calls > 0, "setup: said %d times, %d of a call" % [said, calls])
	note("no room for it, some of the time: %s" % " ".join(left.keys()))


## Iron is the miner's, the merchant's stock runs out, and the second dungeon is shut at first.
func _check_ways() -> void:
	var inv: Inventory = Inventory.new()
	inv.slots[0] = ItemStack.new(&"pickaxe", 1, 0)
	var w: Whence = whence("paladin")
	check_eq(w.by(&"ore_iron", inv), Whence.By.MERCHANT, "iron: he buys it")
	w.shop.stock[&"ore_iron"] = 0
	w.shop.clock = w.shop.restock_ticks - 7 * 60 * Config.NET_TICK_RATE + 1
	check_eq([w.by(&"ore_iron", inv), w.minutes()], [Whence.By.MERCHANT_LATER, 7], "sold out: later")
	check(w.says(Crafting.recipe(&"ingot_iron"), inv)[0].contains("7분 뒤"), "and when (%s)" % w.says(Crafting.recipe(&"ingot_iron"), inv)[0])
	w.clock_known = false
	check(w.minutes() == -1 and w.says(Crafting.recipe(&"ingot_iron"), inv)[0].contains(NamesKo.HINT_BACK_LATER), "a guest: later")
	w.digger = true
	check_eq(w.by(&"ore_iron", inv), Whence.By.ITSELF, "sold out, a miner about: who digs it")
	w.digger = false
	w.shop = null
	check_eq(w.by(&"ore_iron", inv), Whence.By.ITSELF, "no merchant: who digs it")
	w = whence("miner")
	check_eq([w.by(&"ore_iron", inv), w.by(&"ore_copper", inv)], [Whence.By.ITSELF, Whence.By.ITSELF], "the miner digs")
	inv.slots[0] = null
	check_eq([w.by(&"ore_iron", inv), w.by(&"ore_copper", inv), w.by(&"log", inv)], [Whence.By.MERCHANT, Whence.By.MERCHANT, Whence.By.ITSELF], "not without a pickaxe")
	inv.slots[0] = ItemStack.new(&"pickaxe_t1", 1, 0)
	check_eq([whence("miner", 0).by(&"ore_silver", inv), w.by(&"ore_silver", inv)], [Whence.By.SEALED, Whence.By.ITSELF], "silver: the altar first, then the dungeon")
	check(whence("miner", 0).says(Crafting.recipe(&"ingot_silver"), inv)[0].contains("%d단계" % Config.ENTRANCE2_TIER), "and which raise")
	inv.slots[0] = null
	check_eq(w.by(&"ore_silver", inv), Whence.By.ITSELF, "the merchant has no silver yet")
	w.progress.boss2_defeated = true
	check_eq(w.by(&"ore_silver", inv), Whence.By.MERCHANT, "the saint dead: he has")


## A step back where what it is made of is short too, no further than what he has.
func _check_what_first() -> void:
	var w: Whence = whence("miner")
	var sword: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	var inv: Inventory = Inventory.new()
	inv.add(&"planks", 5)
	check_eq(w.needed(sword, inv).item, &"ore_iron", "no bars, no ore: the ore")
	inv.add(&"ore_iron", 1)
	check_eq(w.needed(sword, inv).item, &"ore_iron", "one ore for two bars: more of it")
	inv.add(&"ore_iron", 1)
	check(w.needed(sword, inv) == null and w.says(sword, inv).is_empty(), "enough of it: made in the same go (test_chain)")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"planks"), 5)
	inv.add(&"log", 1)
	check_eq(w.needed(sword, inv).item, &"planks", "and a log, no planks: those are sawn elsewhere, at the workbench")
	inv.add(&"planks", 5)
	inv.add(&"ingot_iron", 2)
	check(w.needed(sword, inv) == null and w.says(sword, inv).is_empty(), "nothing short: nothing said")
	inv.clear()
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"ore_iron", 4, 0)
	inv.add(&"planks", 5)
	check(w.needed(sword, inv, [chest] as Array[WorldData.Chest]) == null and w.needed(sword, inv).item == &"ore_iron", "the ore in the chest beside it is as good")
	chest.slots[1] = ItemStack.new(ItemDB.MONEY, 99, 0)
	var again: Crafting.Recipe = Crafting.recipe(Config.CALL_LEADER)
	check_eq([w.needed(again, inv, [chest] as Array[WorldData.Chest]).item, w.says(again, inv).size()], [ItemDB.MONEY, 1], "a leader's call: coin out of the bag, not the chest")
	inv.clear()
	check_eq(w.needed(Crafting.recipe(&"door"), inv).item, &"log", "no planks: the log")
	inv.add(&"log", 9)
	check_eq(w.needed(Crafting.recipe(&"door"), inv).item, &"stone_a", "logs: the stone")
	inv.clear()
	inv.add(&"planks", 1)
	check_eq([w.needed(Crafting.recipe(&"snare"), inv).item, whence("archer").needed(Crafting.recipe(&"snare"), inv).item], [&"hide_worn", &"hide_fine"], "a hide: what his own hunting gives")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var inv: Inventory = main.player.inventory
	inv.clear()
	inv.add(&"pickaxe", 1)
	inv.add(&"ore_iron", 1)
	inv.add(&"ingot_iron", 1)
	inv.add(&"planks", 1)
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"ore_iron"), 1)
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	at.map = main.current_map
	main.open_crafting(at)
	var panel: CraftingPanel = main.hud.crafting
	panel.selected = panel.recipes.find(Crafting.recipe(&"sword_t1"))
	if check(panel.selected >= 0 and main.player.class_id() == "paladin", "setup: the sword's row"):
		check(panel.card(main.player).says("철광석: " + NamesKo.ore_bought(&"ore_iron")), "one bar of two: the ore, from the merchant")
		main.world_shop().stock[&"ore_iron"] = 0
		check(not panel.card(main.player).says("철광석: " + NamesKo.ore_bought(&"ore_iron")) and str(panel.card(main.player).blocks).contains("분 뒤"), "sold out while it is open: later (%s)" % str(panel.card(main.player).blocks))
		main.world_shop().refill()
		inv.add(&"ingot_iron", 1)
		check(not str(panel.card(main.player).blocks).contains("철광석"), "enough: nothing of it (%s)" % str(panel.card(main.player).blocks))
	main.close_crafting()
	var had: Array = []
	for role: NetSession.Role in [NetSession.Role.CLIENT, NetSession.Role.HOST] as Array[NetSession.Role]:
		main.net.role = role
		var here: Whence = main._whence()
		main.current_map = Config.MAP_DUNGEON
		had.append([here.shop != null, here.clock_known, main._whence().shop != null])
		main.current_map = Merchant.MAP
	main.net.role = NetSession.Role.OFFLINE
	check_eq(had, [[true, false, false], [true, true, true]], "a guest: his stock but not when, and nothing of him from below; the host both")
	var tile: Vector2i = Merchant.tile_of(main.world.data)
	check(tile != Walls.NO_CELL and main._whence().shop != null, "setup: the merchant is there")
	main.world.data.set_value(WorldData.Layer.PLACEABLE, tile, 0)
	check(Merchant.tile_of(main.world.data) == Walls.NO_CELL and main._whence().shop == null, "gone: nobody is sent to him")
