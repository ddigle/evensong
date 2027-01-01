extends "res://tests/base_test.gd"
## docs/design/gear.md 발굴 "만드는 것이 보인다" (MadeView): what is made flies from its row to the slot it went to, once a press; nothing else that comes
## into the bag at an open window does.

var _main: Main = null


func run() -> Array[String]:
	_check_what()
	_check_answers()
	_check_specks()
	_check_flight()
	await _check_window()
	return failures


static func _bag(of: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	out.assign(of)
	return out


func _check_what() -> void:
	var had: Dictionary[StringName, int] = _bag({&"ore_iron": 3, &"sword_t1": 1, &"crystal_fire": 1})
	for row: Array in [
			[Crafting.ANVIL, {&"ore_iron": 2, &"sword_t1": 1, &"crystal_fire": 1, &"ingot_iron": 1}, &"ingot_iron", "smelted"],
			[Crafting.ANVIL, {&"ore_iron": 3, &"sword_t1": 1, &"crystal_fire": 1, &"money": 5}, &"", "paid with the window open"],
			[Crafting.ANVIL, {&"ore_iron": 4, &"sword_t1": 1, &"crystal_fire": 1}, &"", "picked up"],
			[Crafting.ANVIL, {&"ore_iron": 2, &"sword_t1": 1, &"crystal_fire": 1}, &"", "repaired: nothing came"],
			[Crafting.ANVIL, {&"ore_iron": 3, &"sword_t1": 1, &"crystal_fire": 1, &"planks": 2}, &"", "planks: not of the anvil"],
			[Crafting.WORKBENCH, {&"ore_iron": 3, &"sword_t1": 1, &"crystal_fire": 1, &"planks": 2}, &"planks", "sawn"],
			[Crafting.CIRCLE, {&"ore_iron": 3, Element.variant(&"sword_t1", &"fire"): 1}, Element.variant(&"sword_t1", &"fire"), "an element put on"]] as Array[Array]:
		var kind: StringName = row[0]
		var now: Dictionary = row[1]
		var what: String = row[3]
		check_eq(MadeView.made_at(kind, had, _bag(now)), row[2], what)


## Every row that makes something has an answer with its numbers, and each station's is its own.
func _check_answers() -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		if r.output.is_empty() or r.sets_fight():
			continue
		var how: Dictionary = MadeView.answer(r.station, r.output)
		var colours: Array = how["colours"]
		check(how.has_all(["speed", "pull", "wide"]) and not colours.is_empty() and ItemIcons.texture_for(r.output) != null, "%s at %s: an answer and a picture" % [r.output, r.station])
	check_eq(MadeView.answer(Crafting.WORKBENCH, &"mushroom_soup"), MadeView.STEAM, "cooked, not sawn")
	check_eq(MadeView.answer(Crafting.WORKBENCH, &"planks"), MadeView.CHIPS, "sawn")
	check_eq(MadeView.answer(Crafting.WORKBENCH, &"stone_wall"), MadeView.GRIT, "of stone")
	check_eq(MadeView.answer(Crafting.ANVIL, &"sword_t2"), MadeView.SPARKS, "beaten")
	var seen: Array = []
	for made: Array in [[Crafting.ALCHEMY, &"potion_healing"], [Crafting.ALCHEMY, &"potion_poison"], [Crafting.CIRCLE, &"dust_ice"], [Crafting.CIRCLE, &"dust_fire"], [Crafting.RELIC, &"torch"]]:
		var kind: StringName = made[0]
		var what: StringName = made[1]
		var colours: Array = MadeView.answer(kind, what)["colours"]
		check(not seen.has(colours), "%s: a colour of its own" % what)
		seen.append(colours)
	check_eq(MadeView.answer(Crafting.CIRCLE, &"dust_ice")["colours"], MadeView.answer(Crafting.CIRCLE, Element.variant(&"sword_t2", &"ice"))["colours"], "the element's, on dust or on a sword")


## Nothing that flies off is wider than one px: a stroke is that many, each beside the last, whichever way it flies.
func _check_specks() -> void:
	for turn: int in 32:
		for long: int in [1, MadeView.SHORT, MadeView.LONG] as Array[int]:
			var cells: PackedVector2Array = MadeView.stroke(Vector2(10.4, 9.6), Vector2.from_angle(TAU * turn / 32.0) * 40.0, long)
			var held: bool = cells.size() == long and cells[0] == Vector2(10, 10)
			for i: int in range(1, cells.size()):
				var off: Vector2 = (cells[i] - cells[i - 1]).abs()
				held = held and maxf(off.x, off.y) == 1.0
			check(held, "turn %d, %d long: one line (%s)" % [turn, long, cells])
	check_eq(MadeView.stroke(Vector2(3, 3), Vector2.ZERO, 2).size(), 2, "one that stands still: no error")
	for k: int in CraftingPanel.HAMMER_SPECKS:
		for left: float in [1.0, 0.6, 0.2, 0.0] as Array[float]:
			check(CraftingPanel.hammer_speck(k, Vector2(20, 20), left).size() in range(1, MadeView.LONG + 1), "the good blow's %d with %.1f left" % [k, left])
	var v: MadeView = add_node(MadeView.new()) as MadeView
	v.set_process(false)
	for kind: StringName in [Crafting.ANVIL, Crafting.ALCHEMY, Crafting.CIRCLE] as Array[StringName]:
		v.clear()
		v._answers(kind, &"potion_healing" if kind == Crafting.ALCHEMY else &"ingot_iron", Vector2(50, 50))
		var of: int = v.specks[0].cells().size()
		check_eq([of, v.specks[1].cells().size()], [MadeView.LONG, MadeView.SHORT] if kind == Crafting.ANVIL else [4 if kind == Crafting.ALCHEMY else 5, 1], "%s: its own shape" % kind)
		v.step(MadeView.SPECK_MS * 0.9)
		check(v.specks.all(func(s: MadeView.Speck) -> bool: return s.cells().size() == 1), "%s: a px as it goes out" % kind)


func _check_flight() -> void:
	var v: MadeView = add_node(MadeView.new()) as MadeView
	v.set_process(false)
	v.show_made(Crafting.ANVIL, &"ingot_iron", Vector2i(400, 40), Vector2i(180, 220))
	v.show_made(Crafting.ANVIL, &"ingot_iron", Vector2i(400, 40), Vector2i(180, 220))
	check(v.flights.size() == 1 and v.specks.size() == MadeView.SPECKS, "a batch that comes bit by bit: one flight")
	v.show_made(Crafting.ANVIL, &"sword_t1", Vector2i(400, 60), Vector2i(200, 220))
	check(v.flights.size() == 2 and v.flights[1].gear and not v.flights[0].gear, "another thing: its own")
	var f: MadeView.Flight = v.flights[0]
	check_eq([MadeView.place(f), f.to], [Vector2(409, 49), Vector2(189, 229)], "from the middle of its row's slot to that of its own")
	v.step(MadeView.FLY_MS / 2.0)
	check(MadeView.place(f).y < (f.from.y + f.to.y) / 2.0 - MadeView.HOP_PX * 0.9, "it hops on the way")
	v.step(MadeView.FLY_MS / 2.0)
	check(MadeView.place(f).distance_to(f.to) < 0.1 and not f.over(), "it lands, and its slot is lit")
	v.show_made(Crafting.ANVIL, &"ingot_iron", Vector2i(400, 40), Vector2i(180, 220))
	check_eq(v.flights.size(), 3, "the next press once it has landed: another")
	v.step(MadeView.LAND_MS)
	check(not v.flights.has(f) and v.flights.size() == 2, "a piece of gear's slot is lit the longer")
	v.step(MadeView.FLY_MS + MadeView.LAND_GEAR_MS)
	check(v.flights.is_empty() and v.specks.is_empty() and not v.is_processing(), "over: it does nothing any more")


## In the window itself: crafting, a batch, a pick up with it open, an element on what he wears, and the window closed.
func _check_window() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(_main)
	await await_frames(2)
	_main.set_physics_process(false)
	var hud: Hud = _main.hud
	hud.made.set_process(false)
	var inv: Inventory = _main.player.inventory
	inv.clear()
	inv.add(&"stone_a", 5)
	inv.add(&"ore_iron", 20)
	inv.add(&"planks", 5)
	inv.add(&"ingot_iron", 2)
	_opens(Crafting.ANVIL)
	_makes(&"ingot_iron")
	if check(hud.made.flights.size() == 1, "one is made: it flies"):
		var f: MadeView.Flight = hud.made.flights[0]
		var row: int = hud.crafting.recipes.find(Crafting.recipe(&"ingot_iron"))
		var slot: int = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"ingot_iron")
		check_eq([f.what, f.from, f.to], [&"ingot_iron", _middle(hud.crafting.output_slot(row)), _middle(Hud.slot_origin(slot, inv.hotbar_size, hud.view_size()))], "from its row to where it lies")
		check(hud.stack_shown(slot).count == inv.slots[slot].count - 1, "its stack shows what it held till it lands")
		hud._dirty = false
		hud.made.step(MadeView.FLY_MS)
		check(hud.stack_shown(slot) == inv.slots[slot] and hud._dirty, "and then all, drawn anew")
	hud.made.step(5000.0)
	_main.craft_many(hud.crafting.recipes.find(Crafting.recipe(&"ingot_iron")))
	hud._sounds()
	check(inv.count_of(&"ingot_iron") == 3 + Config.CRAFT_MANY and hud.made.flights.size() == 1, "five at once: one flight")
	hud.made.step(5000.0)
	inv.add(&"ore_copper", 3)
	hud._sounds()
	check(hud.made.flights.is_empty(), "picked up with the window open: none")
	# in a session: the host's whole bag comes back with it, when he is already on another row
	var host: Inventory = Inventory.new()
	host.load_state(inv.slots, inv.selected)
	host.add(&"pickaxe_t1", 1)
	hud.crafting.selected = 0
	inv.load_state(host.slots, host.selected)
	hud._sounds()
	var asked: int = hud.crafting.recipes.find(Crafting.recipe(&"pickaxe_t1"))
	if check(hud.made.flights.size() == 1, "a session's: it flies once the host has made it"):
		check(hud.made.flights[0].what == &"pickaxe_t1" and hud.made.flights[0].from == _middle(hud.crafting.output_slot(asked)), "off its row, not the one he is on")
	hud.made.step(5000.0)
	_makes(&"sword_t1")
	check(hud.made.flights.size() == 1 and hud.made.flights[0].gear, "a sword")
	var lies: int = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t1")
	check(hud.stack_shown(lies) == null, "its slot is empty till it lands")
	var sword: ItemStack = inv.slots[lies]
	inv.slots[lies] = ItemStack.new(&"log", 2, 0)
	check(hud.stack_shown(lies) == inv.slots[lies], "another thing put there meanwhile is seen")
	inv.slots[lies] = sword
	_main.close_crafting()
	hud._sounds()
	check(hud.made.flights.is_empty() and hud.made.specks.is_empty(), "closed: gone")
	check(hud.stack_shown(lies) == sword, "and the sword is there")
	inv.clear()
	inv.add(&"crystal_fire", 5)
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t2", 1, 0))
	_opens(Crafting.CIRCLE)
	var at: int = hud.crafting.recipes.find_custom(func(r: Crafting.Recipe) -> bool: return r.enchants())
	if check(at >= 0, "setup: a row for the armour he wears"):
		_main.craft_row(at)
		hud._sounds()
		check(not Element.of(inv.armor.id).is_empty() and hud.made.flights.size() == 1 and hud.made.flights[0].what == inv.armor.id
			and hud.made.flights[0].to == _middle(Hud.armor_slot_origin(inv.hotbar_size, hud.view_size())), "an element on what he wears: to the armour slot")
	inv.clear()
	inv.add(&"crystal_ice", 5)
	inv.add(&"bow_t2", 1)
	_opens(Crafting.CIRCLE)
	_main.craft_row(hud.crafting.recipes.find(Crafting.recipe(Element.variant(&"bow_t2", &"ice"))))
	hud._sounds()
	lies = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and Element.of(s.id) == &"ice")
	if check(lies >= 0 and hud.made.flights.size() == 1, "setup: an element on a bow in the bag"):
		check(hud.stack_shown(lies) == inv.slots[lies], "the bow stays where it is")
	_main.close_crafting()
	inv.clear()
	_main.player.character.class_id = Crafting.HERB_CLASS
	inv.add(&"wild_healing", 5, ItemDB.Grade.COMMON)
	inv.add(&"wild_healing", 5, ItemDB.Grade.FINE)
	_opens(Crafting.ALCHEMY)
	for id: StringName in [&"potion_healing_common", &"potion_healing_fine"] as Array[StringName]:
		var brew: int = hud.crafting.recipes.find(Crafting.recipe(id))
		if check(brew >= 0, "setup: a row for %s" % id):
			_main.craft_row(brew)
			hud._sounds()
			check(hud.made.flights.size() == 1 and hud.made.flights[0].from == _middle(hud.crafting.output_slot(brew)), "%s: off its own row" % id)
			hud.made.step(5000.0)
	_main.close_crafting()


func _opens(kind: StringName) -> void:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = kind
	_main.open_crafting(at)
	_main.hud._sounds()
	_main.hud.made.step(5000.0)


func _makes(id: StringName) -> void:
	_main.craft_row(_main.hud.crafting.recipes.find(Crafting.recipe(id)))
	_main.hud._sounds()


static func _middle(corner: Vector2i) -> Vector2:
	return Vector2(corner) + Vector2(Hud.SLOT, Hud.SLOT) / 2.0
