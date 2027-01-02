extends "res://tests/base_test.gd"
## What the recipe kept on the screen is still short of, where it lies: first in the look at a shut chest (Main.peek_for, Storage.most_of), its slots
## marked in an open chest and at the merchant's (Hud.pin_needs, ChestPanel.needed, ShopPanel.needed). With none kept all is as it was.

const NONE: Array[Crafting.Ingredient] = []


func run() -> Array[String]:
	_check_first()
	_check_short()
	_check_ores()
	_check_corner()
	for what: String in ["find", "find_chest", "find_shop"]:
		await _check_show(what)
	return failures


func _chest(rows: Array[Array]) -> WorldData.Chest:
	var c: WorldData.Chest = WorldData.Chest.new()
	for i: int in rows.size():
		var id: StringName = rows[i][0]
		var n: int = rows[i][1]
		var grade: int = rows[i][2]
		c.slots[i] = ItemStack.new(id, n, grade)
	return c


## The kept recipe's first, in its order, then the most; three in all, each once, each with all the chest has of it.
func _check_first() -> void:
	var c: WorldData.Chest = _chest([[&"stone_a", 40, 0], [&"planks", 30, 0], [&"hide_fine", 20, 0], [&"ingot_silver", 2, 0], [&"ingot_silver", 1, 0], [&"log", 9, 0]])
	var plain: Array[StringName] = [&"stone_a", &"planks", &"hide_fine"]
	check_eq(Storage.most_of(c, 3).keys(), plain, "none kept: the most")
	check_eq(Storage.most_of(c, 3, NONE), Storage.most_of(c, 3), "nothing short: the same")
	var inv: Inventory = Inventory.new()
	var silver: Dictionary[StringName, int] = Storage.most_of(c, 3, Crafting.short_of(Crafting.recipe(&"armor_t2"), inv, []))
	check_eq(silver.keys(), [&"ingot_silver", &"stone_a", &"planks"] as Array[StringName], "the silver armour: silver, then the most")
	check_eq(silver[&"ingot_silver"], 3, "both stacks of it")
	var sword: Array[Crafting.Ingredient] = Crafting.short_of(Crafting.recipe(&"sword_t2"), inv, [])
	check_eq(Storage.most_of(c, 3, sword).keys(), [&"ingot_silver", &"planks", &"stone_a"] as Array[StringName], "its sword: silver, planks (once), then the most")
	check_eq(Storage.most_of(c, 1, sword).keys(), [&"ingot_silver"] as Array[StringName], "room for one")
	check_eq(Storage.most_of(c, 3, Crafting.short_of(Crafting.recipe(&"ingot_iron"), inv, [])).keys(), plain, "none of it here: the most")
	check(Storage.most_of(null, 3, sword).is_empty(), "no chest")
	# One thing for each of the needs before another that does for the same: the anvil's ten stones may be any of six.
	c = _chest([[&"log", 50, 0], [&"stone_a", 40, 0], [&"stone_b", 30, 0], [&"stone_c", 20, 0], [&"planks", 9, 0], [&"ore_iron", 5, 0]])
	var anvil: Array[Crafting.Ingredient] = Crafting.short_of(Crafting.recipe(&"anvil"), inv, [])
	check_eq(Storage.most_of(c, 3, anvil).keys(), [&"stone_a", &"ore_iron", &"planks"] as Array[StringName], "the anvil: a stone, the ore, the planks")
	check_eq(Storage.most_of(c, 5, anvil).keys(), [&"stone_a", &"ore_iron", &"planks", &"stone_b", &"stone_c"] as Array[StringName], "with more room: the other stones, before the logs")
	check_eq(Storage.most_of(c, 2, [Crafting.Ingredient.new(&"stone_a", 1), anvil[0], anvil[1]] as Array[Crafting.Ingredient]).keys(), [&"stone_a", &"ore_iron"] as Array[StringName], "one stone does for two needs")
	var kinds: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		if not Hud.can_pin(r, r.classes[0] if not r.classes.is_empty() else "paladin") or r.inputs.size() > Hud.PEEKS:
			continue
		var all: Array[Array] = [[&"holy_water", 90, 0]]
		for i: Crafting.Ingredient in r.inputs:
			for id: StringName in i.items():
				all.append([id, 40 - all.size(), maxi(i.grade, 0)])
		var short: Array[Crafting.Ingredient] = Crafting.short_of(r, inv, [])
		var shown: Dictionary[StringName, int] = Storage.most_of(_chest(all), Hud.PEEKS, short)
		check(short.all(func(i: Crafting.Ingredient) -> bool: return i.items().any(func(id: StringName) -> bool: return shown.has(id))), "%s: something for each of its needs: %s" % [r.id, shown])
		kinds += int(r.inputs.any(func(i: Crafting.Ingredient) -> bool: return i.items().size() >= Hud.PEEKS))
	check(kinds > 5, "setup: %d of them take any of three or more" % kinds)
	var fine: Array[Crafting.Ingredient] = Crafting.short_of(Crafting.recipe(&"potion_healing_fine"), inv, [])
	c = _chest([[&"planks", 30, 0], [&"wild_healing", 7, ItemDB.Grade.COMMON], [&"wild_healing", 1, ItemDB.Grade.FINE]])
	check_eq(Storage.most_of(c, 3, fine), {&"wild_healing": 1, &"planks": 30} as Dictionary[StringName, int], "the fine potion: the one fine herb, not the eight")
	c.slots[2] = null
	check_eq(Storage.most_of(c, 3, fine).keys(), [&"planks", &"wild_healing"] as Array[StringName], "common ones alone: not first")


## Short of what the line on the screen counts as short: the bag and the chests beside its station; by grade where a recipe asks for one.
func _check_short() -> void:
	var r: Crafting.Recipe = Crafting.recipe(&"sword_t2")
	var inv: Inventory = Inventory.new()
	check_eq(_short(r, inv), [&"ingot_silver", &"planks"] as Array[StringName], "an empty bag: both")
	inv.add(&"planks", 1)
	inv.add(&"ingot_silver", 3)
	check_eq(_short(r, inv), [&"ingot_silver"] as Array[StringName], "one bar short")
	check_eq(_short(r, inv, [_chest([[&"ingot_silver", 1, 0]])] as Array[WorldData.Chest]), [] as Array[StringName], "it lies beside the station: nothing")
	inv.add(&"ingot_silver", 1)
	check_eq(_short(r, inv), [] as Array[StringName], "all there")
	check(Crafting.short_of(null, inv, []).is_empty() and Crafting.short_of(r, null, []).is_empty(), "none kept, no bag")
	var graded: int = 0
	for one: Crafting.Recipe in Crafting.recipes():
		if not Hud.can_pin(one, one.classes[0] if not one.classes.is_empty() else "paladin"):
			continue
		for i: Crafting.Ingredient in one.inputs:
			check(i.stays and one.forges and not Crafting.does_any(ItemStack.new(i.item, 1, 0), [i] as Array[Crafting.Ingredient]) or not i.items().any(func(id: StringName) -> bool: return Gear.max_durability(id) > 0),
				"%s: no gear in what may be kept but what is forged anew, which has no corner: the arrow of better gear and the corner are never on one slot" % one.id)
			var needs: Array[Crafting.Ingredient] = [i]
			if i.grade == ItemDB.Grade.FINE:
				graded += 1
				check(not Crafting.does_any(ItemStack.new(i.item, 1, ItemDB.Grade.COMMON), needs), "%s: common %s does not do" % [one.id, i.item])
			check(i.items().all(func(id: StringName) -> bool: return Crafting.does_any(ItemStack.new(id, 1, maxi(i.grade, 0)), needs, true)), "%s: any of its items does" % one.id)
	check(graded > 0 and not Crafting.does_any(null, Crafting.short_of(r, Inventory.new(), [])), "setup: some ask for a grade; an empty slot is nothing")


func _short(r: Crafting.Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: Crafting.Ingredient in Crafting.short_of(r, inv, chests):
		out.append(i.item)
	return out


## One step back from a bar: its ore, while bars and ore together are too few; nothing further back, nor for what is no bar.
func _check_ores() -> void:
	var r: Crafting.Recipe = Crafting.recipe(&"sword_t2")  # four silver bars, a plank
	var inv: Inventory = _all_seen()
	check_eq(_ores(r, inv), [&"ore_silver:4"] as Array[StringName], "four bars short: four ore; no log for the plank")
	inv.add(&"ingot_silver", 1)
	inv.add(&"ore_silver", 2)
	check_eq(_ores(r, inv), [&"ore_silver:3"] as Array[StringName], "three short, two ore: not enough yet")
	check_eq(_ores(r, inv, [_chest([[&"ore_silver", 1, 0]])] as Array[WorldData.Chest]), [] as Array[StringName], "the third beside the anvil: enough ore")
	inv.add(&"ingot_silver", 3)
	check_eq(_ores(r, inv), [] as Array[StringName], "bars enough: no ore")
	check_eq(_ores(Crafting.recipe(&"armor_t1"), _all_seen()), [&"ore_iron:2", &"ore_copper:1"] as Array[StringName], "two kinds of bars, in the recipe's order")
	check_eq(_ores(Crafting.recipe(&"ingot_iron"), _all_seen()), [] as Array[StringName], "a bar itself kept: its ore is short, nothing behind it")
	inv = Inventory.new()
	inv.seen[&"ingot_silver"] = true
	inv.seen[&"planks"] = true
	check_eq(_ores(r, inv), [] as Array[StringName], "never had silver ore: the furnace does not list its melting yet")
	var bars: int = 0
	for one: Crafting.Recipe in Crafting.recipes():
		for i: Crafting.Ingredient in one.inputs:
			if str(i.item).begins_with("ingot_") and not one.is_repair():
				bars += 1
				check(Crafting.ores_of([i] as Array[Crafting.Ingredient], _all_seen(), []).size() == 1, "%s: the ore of its %s" % [one.id, i.item])
	check(bars > 10, "setup: %d take bars" % bars)


func _all_seen() -> Inventory:
	var inv: Inventory = Inventory.new()
	for id: StringName in ItemDB.ids():
		inv.seen[id] = true
	return inv


func _ores(r: Crafting.Recipe, inv: Inventory, chests: Array[WorldData.Chest] = []) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: Crafting.Ingredient in Crafting.ores_of(Crafting.short_of(r, inv, chests), inv, chests):
		out.append(StringName("%s:%d" % [i.item, i.count]))
	return out


func _check_corner() -> void:
	var corner: Rect2i = Rect2i(Vector2i(Hud.SLOT - 2 - Hud.NEEDED, 2), Vector2i(Hud.NEEDED, Hud.NEEDED))
	var arrow: Rect2i = Rect2i(ShopPanel.BETTER_AT, Vector2i(str(ShopPanel.BETTER[0]).length(), ShopPanel.BETTER.size()))
	check(not corner.intersects(arrow) and corner.end.x <= Hud.SLOT - 2, "clear of the arrow, inside the frame")
	check(corner.end.y <= Hud.SLOT - 3 - 5 + 1, "and of the count under it")


## `chest` has too little for the armour kept, its ore counted too.
func _one_ore(chest: WorldData.Chest) -> void:
	for s: ItemStack in chest.slots:
		if s != null and s.id == &"ore_silver":
			s.count = 1


func _check_show(what: String) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
	await await_frames(GearShow.AFTER + 3)
	var hud: Hud = main.hud
	check(hud.pinned != null and main.chest_open() == (what == "find_chest") and main.shop_open() == (what == "find_shop"), "%s: where" % what)
	if what == "find":
		main._show_prompt()
		check(hud.peeking and hud.peek.keys() == ([&"ingot_silver", &"ore_silver", &"stone_a"] as Array[StringName]), "aimed at: the silver first, its ore, then the most: %s" % [hud.peek])
		var most: Array[StringName] = [&"stone_a", &"planks", &"hide_fine"]
		var p: Player = main.player
		hud.pin_chests = [p.data.chests[p.data.footprint_at(Aim.target_cell(p.sim_position, p.aim_sector)).position]] as Array[WorldData.Chest]
		check(hud._pin_full(), "its silver and its ore are enough (test_chain)")
		_one_ore(hud.pin_chests[0])
		main._show_prompt()
		check(hud.peek.keys() == most and not hud._pin_full(), "beside the anvil it was kept at: the line has counted it: %s" % [hud.peek])
		hud.pin_chests = []
		main._show_prompt()
		check(hud.peek.keys() != most, "setup: found again")
		hud._pin(null)
		main._show_prompt()
		check_eq(hud.peek.keys(), most, "no longer kept: the most")
	elif what == "find_chest":
		check_eq(_found(hud.chest), [&"ore_silver", &"ingot_silver"] as Array[StringName], "open: the silver's slot and its ore's")
		var arrows: Array[StringName] = []
		for i: int in hud.chest.chest.slots.size():
			if hud.chest.better(i):
				arrows.append(hud.chest.chest.slots[i].id)
		check_eq(arrows, [&"sword_t2"] as Array[StringName], "and the arrow on the sword's")
		await _check_drawn(hud, hud.chest)
		hud.pin_chests = [hud.chest.chest] as Array[WorldData.Chest]
		_one_ore(hud.chest.chest)
		check(_found(hud.chest).is_empty() and not hud._pin_full(), "this chest beside the anvil it was kept at: the line has counted it")
		hud.pin_chests = []
		main.player.inventory.add(&"ingot_silver", 6)
		check(_found(hud.chest).is_empty(), "six in the bag: no more")
		for slot: int in main.player.inventory.size():
			if main.player.inventory.stack_at(slot) != null and main.player.inventory.stack_at(slot).id == &"ingot_silver":
				main.player.inventory.remove(slot, 99)
		check(not _found(hud.chest).is_empty(), "gone again: marked again")
		hud.pin_chests = [_chest([[&"ingot_silver", 6, 0]])] as Array[WorldData.Chest]
		check(_found(hud.chest).is_empty() and hud._pin_full(), "six beside the anvil: none, as the line on the screen says")
		hud._pin(null)
		check(_found(hud.chest).is_empty(), "none kept: none")
	else:
		check_eq(_offers(hud.shop), [&"ore_copper", &"ore_iron"] as Array[StringName], "the merchant's ore, of both bars")
		await _check_drawn(hud, hud.shop)
		hud.shop.shop.stock[&"ore_copper"] = 0
		hud.shop.shop.stock[&"ore_iron"] = 0
		check(_offers(hud.shop).is_empty(), "sold out: no mark")
		hud._pin(null)
		check(_offers(hud.shop).is_empty(), "none kept: none")
	main.queue_free()
	await await_frames(2)


## Open panel `panel` is drawn again when another recipe is kept, and asks for the needs once a drawing.
func _check_drawn(hud: Hud, panel: Node2D) -> void:
	var kept: Crafting.Recipe = hud.pinned
	var draws: Array[int] = [0, 0]
	var count: Callable = func() -> void: draws[0] += 1
	panel.draw.connect(count)
	var asked: Callable = panel.get("needs")
	panel.set("needs", func(at: WorldData.Chest = null) -> Array[Crafting.Ingredient]:
		draws[1] += 1
		return asked.call(at))
	await await_frames(3)
	draws.fill(0)
	await await_frames(3)
	check_eq(draws, [0, 0] as Array[int], "%s: nothing changed: not drawn" % panel.name)
	hud._pin(null)
	await await_frames(2)
	check_eq(draws, [1, 1] as Array[int], "%s: no longer kept: drawn again, asked once" % panel.name)
	hud._pin(kept)
	await await_frames(2)
	check_eq(draws, [2, 2] as Array[int], "%s: kept again: the same" % panel.name)
	panel.draw.disconnect(count)
	panel.set("needs", asked)


func _found(panel: ChestPanel) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in panel.needed():
		out.append(panel.chest.slots[i].id)
	return out


func _offers(panel: ShopPanel) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in panel.needed():
		out.append(Shop.offers()[i].item)
	return out
