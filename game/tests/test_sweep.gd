extends "res://tests/base_test.gd"
## The merchant's key that sells all that was picked up at once (items/sweep.gd, Main.shop_sweep, ui/shop_panel.gd; ○ docs/design/gear.md): what goes and
## what is kept and why; the first press shows it and sells nothing, the second sells just that, any other press between them undoes the first; the day's
## money ends it and is told; the marks of what is to stay; in a session a SELL for each stack. With it what else the windows' keys say (Shift+click on
## armour) and the held W and S of the crafting window.

const DAY: Array = [[&"axe", 1], [&"stone_a", 5], [&"wild_healing", 4], [&"log", 8], [&"wild_buff", 2], [&"mushroom_b", 3], [&"hide_worn", 2], [&"ore_iron", 3]]


func run() -> Array[String]:
	_check_look()
	_check_words()
	await _check_window()
	return failures


static func bag(what: Array) -> Inventory:
	var inv: Inventory = Inventory.new()
	for row: Array in what:
		var id: StringName = row[0]
		var n: int = row[1]
		inv.add(id, n)
	return inv


func _check_look() -> void:
	var s: Sweep = Sweep.look(bag(DAY), null)
	check_eq([s.lanes, s.money, s.cut], [{&"herb": 6, &"wood": 8, &"mushroom": 3}, 31, false], "herbs, mushrooms and logs, all of them: not the stones, the hide, the ore, the axe")
	check_eq(s.money, Main.sells_for(bag(DAY)), "what the row under the clock says he gives for it")
	check(Sweep.look(bag([]), null).why == Sweep.WHY_NONE and Sweep.look(bag([[&"stone_a", 9], [&"meat", 1]]), null).empty(), "nothing of it: nothing goes")
	# What is kept, and why all of it stays if it does.
	var kept: Dictionary[StringName, String] = {&"log": Sweep.WHY_TOWER}
	s = Sweep.look(bag(DAY), null, kept)
	check_eq([s.lanes, s.money], [{&"herb": 6, &"mushroom": 3}, 15], "the logs are kept")
	s = Sweep.look(bag([[&"log", 8]]), null, kept)
	check(s.empty() and s.why == Sweep.WHY_TOWER and not s.cut, "all of it kept: says why")
	var fine: Inventory = bag([])
	fine.slots[0] = ItemStack.new(&"wild_buff", 3, ItemDB.Grade.FINE)
	check(Sweep.look(fine, null).empty() and Sweep.look(fine, null).why == Sweep.WHY_FINE, "the finer herbs stay")
	s = Sweep.look(bag([[&"wild_healing", 5], [&"wild_buff", 2]]), null, {}, 3)
	check_eq(s.lanes, {&"herb": 2}, "a herbalist's stack with the healing herbs of his mist in it stays whole")
	var two: Inventory = bag([])
	two.slots[2] = ItemStack.new(&"wild_healing", 4, ItemDB.Grade.COMMON)
	two.slots[5] = ItemStack.new(&"wild_healing", 7, ItemDB.Grade.COMMON)
	check_eq(Sweep.look(two, null, {}, 3).slots, [5] as Array[int], "and the next goes")
	# The day's money: each lane has its own, and the thing that reaches its end is still bought at its price (Shop.takes), as by a click.
	var p: WorldProgress = WorldProgress.new()
	var all: int = Shop.day_money(p)
	p.buy(&"wood", all - 7)
	s = Sweep.look(bag(DAY), p)
	check_eq([s.lanes, s.cut, s.cut_lane, s.money], [{&"herb": 6, &"wood": 4, &"mushroom": 3}, true, &"wood", 23], "four logs more today")
	var inv: Inventory = bag(DAY)
	var got: int = 0
	var shop: Shop = Shop.new()
	for i: int in s.slots:
		got += shop.sell(inv, i, true, p).money
	check_eq([got, inv.count_of(&"log"), inv.count_of(ItemDB.MONEY)], [s.money, 4, s.money], "and as much does he pay, stack by stack")
	s = Sweep.look(bag([[&"log", 9]]), p)
	check(s.empty() and s.cut and s.cut_lane == &"wood", "his money for wood is spent")
	p = WorldProgress.new()
	p.buy(&"wood", all - 20)
	s = Sweep.look(bag([[&"log", 99], [&"wild_buff", 2], [&"log", 20]]), p)
	check_eq([s.lanes[&"wood"], s.money], [10, 24], "two stacks of one lane share what is left of it")
	check(Sweep.look(bag(DAY), null).same(Sweep.look(bag(DAY), null)) and not Sweep.look(bag(DAY), null).same(Sweep.look(bag([[&"log", 8]]), null)) and not s.same(null), "the same again, or not")
	# What the recipe on the screen is made of, and what that is made of.
	var door: Array[StringName] = Crafting.goes_into(Crafting.recipe(&"door"))
	check(door.has(&"planks") and door.has(&"log"), "a door: its planks, and the logs they are sawn from (%s)" % [door])
	check(Crafting.goes_into(null).is_empty(), "none kept: nothing")


func _check_words() -> void:
	var most: Sweep = Sweep.new()
	most.lanes = {&"herb": 88, &"mushroom": 88, &"wood": 88}
	most.money = 388
	var room: int = ShopPanel.new().panel_rect_for(Vector2i(480, 270)).size.x - 2 * ShopPanel.PAD
	check(NamesKo.SWEEP_W <= room - 2 and UiText.width(NamesKo.sweep_takes(most)) <= NamesKo.SWEEP_W, "the longest of what goes fits the strip: %d of %d px" % [UiText.width(NamesKo.sweep_takes(most)), room])
	for sure: bool in [false, true]:
		check(UiText.width(NamesKo.sweep_key(most, sure)) <= NamesKo.SWEEP_W, "the key's line: %s" % NamesKo.sweep_key(most, sure))
	check_eq(NamesKo.sweep_takes(Sweep.look(bag(DAY), null)), "약초 6, 통나무 8, 버섯 3", "what goes, in words")
	for why: String in [Sweep.WHY_NONE, Sweep.WHY_STAYS, Sweep.WHY_PINNED, Sweep.WHY_ASKED, Sweep.WHY_TOWER, Sweep.WHY_MIST, Sweep.WHY_FINE, Shop.WHY_KEPT_ANYWAY,
			Shop.WHY_ARMOR_WHOLE, Storage.WHY_ON_BAR]:
		check(NamesKo.REFUSALS.has(why) and UiText.width(NamesKo.refusal(why)) <= 240, "said in words: %s" % why)


func _check_window() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	main.shop_on = true
	var panel: ShopPanel = main.hud.shop
	_fill(p, DAY)
	p.teleport(Arena.spawn_feet(Merchant.tile_of(main.world.data) + Vector2i(0, 1)))
	main.open_shop(Merchant.tile_of(main.world.data))
	await await_frames(2)
	if not check(main.shop_open(), "setup: the merchant's window is open"):
		return
	var rect: Rect2i = panel.panel_rect_for(Vector2i(480, 270))
	check(rect.position.y >= 0, "the window with the strip's second line is on the screen: %s" % rect)
	check_eq(panel.strip_told(), PackedStringArray([ShopPanel.BUYS_TOO, "G: 주운 것 팔기 +31닢"]), "the strip: how to sell one, and the key for all")
	var had: String = p.inventory.describe()
	_press(main, KEY_G)
	check(p.inventory.describe() == had and panel.armed != null, "the first press sells nothing")
	check_eq(panel.strip_told(), PackedStringArray(["약초 6, 통나무 8, 버섯 3", "한 번 더 G: 모두 팔기 +31닢"]), "it says what would go")
	await await_frames(2)  # drawn with the corners
	var sq: Rect2i = Rect2i(Hud.slot_origin(panel.armed.slots[0], p.inventory.hotbar_size, main.hud.view_size()), Vector2i(Hud.SLOT, Hud.SLOT))
	check_eq(ShopPanel.corners(sq).size(), 8, "the corners")
	_press(main, KEY_G, true)
	check(panel.armed != null and p.inventory.describe() == had, "held down: not a second press")
	for undo: Array in [[KEY_D, "a walk over the offers"], [KEY_Q, "the hotbar"], [KEY_X, "a key that does nothing here"]]:
		var key: Key = undo[0]
		_press(main, key)
		check(panel.armed == null and p.inventory.describe() == had, "%s: undone" % undo[1])
		_press(main, KEY_G)
		check(panel.armed != null, "and shown again")
	_click(main, MOUSE_BUTTON_LEFT, Vector2(panel.panel_rect().get_center().x, 2))
	check(panel.armed == null, "a click beside it: undone")
	_press(main, KEY_G)
	main.close_shop()
	check(panel.armed == null, "the window closed: undone")
	main.open_shop(Merchant.tile_of(main.world.data))
	_press(main, KEY_G)
	p.inventory.add(&"log", 2)
	_press(main, KEY_G)
	check(panel.armed != null and p.inventory.count_of(&"log") == 10 and panel.armed.lanes[&"wood"] == 10, "something came meanwhile: shown anew, not sold")
	_press(main, KEY_G)
	check_eq([p.inventory.count_of(&"log"), p.inventory.count_of(&"wild_healing"), p.inventory.count_of(&"mushroom_b"), p.inventory.count_of(ItemDB.MONEY)], [0, 0, 0, 35], "the second press sells it")
	check_eq([p.inventory.count_of(&"stone_a"), p.inventory.count_of(&"hide_worn"), p.inventory.count_of(&"ore_iron")], [5, 2, 3], "the rest stays")
	check_eq(panel.strip_told()[1], "", "nothing more of it: the strip is as it was")
	main.hud._note_texts.clear()
	_press(main, KEY_G)
	check(main.hud._note_texts.has(NamesKo.refusal(Sweep.WHY_NONE)), "and the key says why: %s" % [main.hud._note_texts])
	var keys: Array[InputEvent] = InputMap.action_get_events(&"drop")
	_fill(p, [[&"log", 99], [&"log", 99]])
	for code: Key in [KEY_SPACE, KEY_NUMLOCK, KEY_BACKSPACE] as Array[Key]:  # put on another key: its name may be long
		var other: InputEventKey = InputEventKey.new()
		other.physical_keycode = code
		InputMap.action_erase_events(&"drop")
		InputMap.action_add_event(&"drop", other)
		for sure: bool in [false, true]:
			var words: String = NamesKo.sweep_key(main._sweep_look(), sure)
			check(words.contains(GameSettings.label(other) + ": ") and UiText.width(words) <= NamesKo.SWEEP_W, "'%s' in the strip: %d px" % [words, UiText.width(words)])
	InputMap.action_erase_events(&"drop")
	for ev: InputEvent in keys:
		InputMap.action_add_event(&"drop", ev)
	# What is to stay: the chest's mark, set here with the right click.
	_fill(p, [[&"log", 8], [&"wild_buff", 2], [&"sword_t1", 1], [&"armor_t1", 1]])
	_click(main, MOUSE_BUTTON_RIGHT, _at(main, 0))
	var ribbon: bool = panel.stays.call(p.inventory.slots[0])
	check(main.hud.chest.stays == ([&"log"] as Array[StringName]) and ribbon, "a right click: the logs are to stay")
	main.hud.hover_at(_at(main, 0))
	check(main.hud.card_now().says(NamesKo.hint("unstay")), "the card says how to undo it")
	check_eq(main._sweep_look().lanes, {&"herb": 2}, "the herbs alone go")
	await await_frames(2)  # the ribbon drawn
	_click(main, MOUSE_BUTTON_RIGHT, _at(main, 2))
	check_eq(main.hud.refused_now(), NamesKo.refusal(Shop.WHY_KEPT_ANYWAY), "a sword stays anyway")
	panel.click_at(_at(main, 3), true)
	check(p.inventory.count_of(&"armor_t1") == 1 and main.hud.refused_now() == NamesKo.refusal(Shop.WHY_ARMOR_WHOLE), "a Shift+click on armour sells nothing, and says how: %s" % main.hud.refused_now())
	panel.click_at(_at(main, 0), true)
	check_eq(p.inventory.count_of(&"log"), 0, "by hand what is to stay goes all the same")
	_click(main, MOUSE_BUTTON_RIGHT, _at(main, 1))
	_press(main, KEY_G)
	check(main.hud._note_texts.has(NamesKo.refusal(Sweep.WHY_STAYS)) and p.inventory.count_of(&"wild_buff") == 2, "all of it to stay: said so")
	main.hud.chest.stays = []
	# The bell tower, a villager's wish and the recipe on the screen.
	var prog: WorldProgress = main.world_progress()
	var tale: int = prog.tale(Belfry.KEY)
	_fill(p, [[&"log", 8], [&"mushroom_b", 3]])
	prog.tales[Belfry.KEY] = Belfry.SIXTEEN
	check_eq(main._sweep_look().lanes, {&"mushroom": 3}, "while the tower waits for wood its logs stay")
	prog.tales[Belfry.KEY] = Belfry.SIXTEEN + Belfry._bit(&"farmer") + Belfry._bit(&"miller")
	check_eq(main._sweep_look().lanes, {&"wood": 8, &"mushroom": 3}, "its logs and planks given: they go")
	prog.tales[Belfry.KEY] = tale
	main.hud._pin(Crafting.recipe(&"door"))
	check_eq(main._sweep_look().lanes, {&"mushroom": 3}, "a door is on the screen: the logs stay")
	main.hud._pin(null)
	if main.visit != null:
		for who: StringName in VillagerTalk.IDS:
			var r: VillagerTalk.Request = main.visit.open_request(who, prog)
			if r == null or not Sweep.picked(r.item):
				continue
			_fill(p, [[r.item, 9]])
			check(not main._sweep_look().empty(), "%s has not told of it: %s goes" % [who, r.item])
			main.visit._told[who] = prog.day
			check(main._sweep_look().why == Sweep.WHY_ASKED and main._sweep_look().empty(), "told: it stays")
			main.visit._told.erase(who)
	# His money for the day.
	_fill(p, [[&"log", 8]])
	prog.buy(&"wood", Shop.still_buys(&"log", prog) - 6)
	main.hud._note_texts.clear()
	_press(main, KEY_G)
	_press(main, KEY_G)
	check(p.inventory.count_of(&"log") == 5 and main.hud._note_texts.has(NamesKo.SOLD_PART), "three logs more, and it says that is all today: %s" % [main.hud._note_texts])
	_press(main, KEY_G)
	check(panel.armed == null and main.hud._note_texts.has(NamesKo.still_buys(&"wood", 0)), "none more: said so")
	prog.bought.clear()
	# A session: a SELL for each stack, each with what this machine shows in the slot; and they go though the window closes, unlike a click's.
	_fill(p, DAY)
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	_press(main, KEY_G)
	check(main.net.local_ops.is_empty(), "the first press asks nothing of the host")
	var what: Sweep = panel.armed
	_press(main, KEY_G)
	check_eq(main.net.local_ops.map(func(f: NetProtocol.InputFrame) -> Array: return [f.op, f.slot, f.sell_all]), what.slots.map(func(i: int) -> Array: return [NetProtocol.Op.SELL, i, true]),
		"the second a request for each stack")
	_press(main, KEY_G)
	check(panel.armed == null, "not again while they wait")
	main.shop_sell(1, false)
	var n: int = main.net.local_ops.size()
	main.close_shop()
	check_eq([n, main.net.local_ops.size()], [what.slots.size() + 1, what.slots.size()], "the window closed: these still go, a click's does not")
	main.net.local_ops.clear()
	main.net.role = NetSession.Role.OFFLINE
	await _check_held_rows(main)
	main.queue_free()
	await await_frames(2)


## W and S held in the crafting window: one row at once, then one each Pad.REPEAT_MS, to the end and no further.
func _check_held_rows(main: Main) -> void:
	_fill(main.player, [[&"log", 9], [&"stone_a", 20], [&"planks", 20]])
	main.open_crafting(Crafting.hand_station(main.current_map))
	await await_frames(2)
	var rows: CraftingPanel = main.hud.crafting
	if not check(main.crafting_open() and rows.recipes.size() >= 2, "setup: the hand's recipes (%d)" % rows.recipes.size()):
		return
	rows.selected = 0
	_press(main, KEY_S)
	check_eq(rows.selected, 1, "a press: one row")
	rows.selected = 0
	_press(main, KEY_S, true)
	check_eq(rows.selected, 0, "the key's own repeat at once: too fast")
	main._row_walked -= Pad.REPEAT_MS
	_press(main, KEY_S, true)
	check_eq(rows.selected, 1, "held: the next row")
	rows.selected = rows.recipes.size() - 1
	main._row_walked -= Pad.REPEAT_MS
	_press(main, KEY_S, true)
	check_eq(rows.selected, rows.recipes.size() - 1, "held at the last row: it stays")
	_press(main, KEY_S)
	check_eq(rows.selected, 0, "a press there goes round")
	main.close_crafting()


static func _fill(p: Player, what: Array) -> void:
	p.inventory.clear()
	for row: Array in what:
		var id: StringName = row[0]
		var n: int = row[1]
		p.inventory.add(id, n)


static func _at(main: Main, slot: int) -> Vector2:
	return Vector2(Hud.slot_origin(slot, main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5)


static func _press(main: Main, key: Key, echo: bool = false) -> void:
	for down: bool in ([true] if echo else [true, false]):
		var e: InputEventKey = InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		e.echo = echo
		main.get_viewport().push_input(e, true)


static func _click(main: Main, button: MouseButton, at: Vector2) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	main.get_viewport().push_input(move, true)
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		main.get_viewport().push_input(e, true)
